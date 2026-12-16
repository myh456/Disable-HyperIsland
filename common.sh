#!/system/bin/sh

MODDIR="${MODDIR:-${MODPATH:-/data/adb/modules/disable-hyperisland}}"
STATE_DIR="$MODDIR/state"
PACKAGE_SNAPSHOT="$STATE_DIR/packages.list"
LOG_FILE="$MODDIR/module.log"
CONFIG_FILE="$STATE_DIR/config"
PROVIDER_URI="content://com.miui.notification.notificationUsage"
WORKERS=16
_SCAN_LOCK="$STATE_DIR/scan.lock"

mkdir -p "$STATE_DIR" 2>/dev/null

# 获取锁：mkdir 原子性 + PID 存活检测
acquire_scan_lock() {
    if mkdir "$_SCAN_LOCK" 2>/dev/null; then
        echo $$ > "$_SCAN_LOCK/pid" 2>/dev/null
        return 0
    fi

    # 锁已存在：检查持有者是否还活着
    _owner=$(cat "$_SCAN_LOCK/pid" 2>/dev/null)
    if [ -n "$_owner" ] && ! kill -0 "$_owner" 2>/dev/null; then
        # 持有者已死（SIGKILL/崩溃），清理残留锁后重试
        rm -rf "$_SCAN_LOCK" 2>/dev/null
        if mkdir "$_SCAN_LOCK" 2>/dev/null; then
            echo $$ > "$_SCAN_LOCK/pid" 2>/dev/null
            return 0
        fi
    fi
    return 1
}

# 释放锁：只删自己的锁
release_scan_lock() {
    [ "$(cat "$_SCAN_LOCK/pid" 2>/dev/null)" = "$$" ] || return 0
    rm -rf "$_SCAN_LOCK" 2>/dev/null
}

log_msg() {
    _msg="[$(date '+%F %T' 2>/dev/null)] $*"
    echo "$_msg" >> "$LOG_FILE" 2>/dev/null
    log -t Disable HyperIsland "$*" 2>/dev/null
    if command -v ui_print >/dev/null 2>&1; then
        ui_print "$*"
    fi
}

# 音量键选择：返回 0=音量加（是），1=音量减（否）
keycheck() {
    _default="${1:-1}"
    _timeout="${2:-5}"
    _start=$(date +%s 2>/dev/null)

    while true; do
        _now=$(date +%s 2>/dev/null)
        _remaining=$((_timeout - (_now - _start)))
        [ "$_remaining" -le 0 ] && return "$_default"

        _key=$(timeout 1 getevent -lc 1 2>/dev/null |
            awk '/EV_KEY/ && /KEY_VOLUME(UP|DOWN)/ && /DOWN/ {
                if ($0 ~ /KEY_VOLUMEUP/) print "KEY_VOLUMEUP"
                else print "KEY_VOLUMEDOWN"
                exit
            }')

        case "$_key" in
            KEY_VOLUMEUP)
                _result=0
                ;;
            KEY_VOLUMEDOWN)
                _result=1
                ;;
            *)
                continue
                ;;
        esac

        # 等待当前按键释放
        while true; do
            _event=$(timeout 1 getevent -lc 1 2>/dev/null |
                awk '/EV_KEY/ && /KEY_VOLUME(UP|DOWN)/ && /UP/ {
                    print "UP"
                    exit
                }')

            [ "$_event" = "UP" ] && break
        done

        return "$_result"
    done
}

list_packages() {
    pm list packages 2>/dev/null | sed -n 's/^package://p' | LC_ALL=C sort -u
}

get_focus_state() {
    _pkg="$1"
    content call --uri "$PROVIDER_URI" --method canShowFocus \
        --extra "package:s:$_pkg" 2>/dev/null
}

set_focus_disabled() {
    _pkg="$1"
    _result="$(get_focus_state "$_pkg")"

    case "$_result" in
        *"canShowFocus=true"*)
            _set_result="$(content call --uri "$PROVIDER_URI" --method setShowFocus \
                --extra "package:s:$_pkg" --extra 'canShowFocus:b:false' 2>&1)"
            _rc=$?
            if [ "$_rc" -eq 0 ]; then
                log_msg "Disabled: $_pkg"
                return 0
            fi
            log_msg "WARN: setShowFocus failed for $_pkg (exit=$_rc): $_set_result"
            return 1
            ;;
        *"canShowFocus=false"*)
            return 0
            ;;
        *)
            log_msg "WARN: cannot read canShowFocus for $_pkg; result=$_result"
            return 1
            ;;
    esac
}

scan_list_parallel() {
    _list="$1"
    _work="$STATE_DIR/work.$$"
    mkdir -p "$_work" || return 1

    # 过滤空行
    _clean="$STATE_DIR/packages.clean.$$"
    grep -v '^[[:space:]]*$' "$_list" > "$_clean" 2>/dev/null
    _total=$(wc -l < "$_clean" | tr -d ' ')
    if [ "$_total" -le 0 ]; then
        rm -rf "$_work" "$_clean"
        log_msg "finished: packages=0 errors=0"
        return 0
    fi

    _done=0
    _errors=0
    _last_pct=-1

    exec 3< "$_clean"
    while [ "$_done" -lt "$_total" ]; do
        _pids=""
        _batch_count=0
        while [ "$_batch_count" -lt "$WORKERS" ] && [ "$_done" -lt "$_total" ]; do
            IFS= read -r _pkg <&3 || break
            _done=$((_done + 1))
            _index=$_done
            _batch_count=$((_batch_count + 1))
            (
                trap - 0 HUP INT TERM
                if set_focus_disabled "$_pkg"; then
                    echo 0 > "$_work/$_index.status"
                else
                    echo 1 > "$_work/$_index.status"
                fi
            ) &
            _pids="$_pids $!"
        done

        for _pid in $_pids; do
            wait "$_pid" 2>/dev/null
        done

        _batch_errors=0
        _start=$((_done - _batch_count + 1))
        _i=$_start
        while [ "$_i" -le "$_done" ]; do
            [ "$(cat "$_work/$_i.status" 2>/dev/null)" = "0" ] || \
                _batch_errors=$((_batch_errors + 1))
            _i=$((_i + 1))
        done
        _errors=$((_errors + _batch_errors))

        _pct=$((_done * 100 / _total))
        if [ "$_pct" -ne "$_last_pct" ]; then
            log_msg "progress: ${_pct}% ($_done/$_total, errors=$_errors)"
            _last_pct=$_pct
        fi
    done
    exec 3<&-

    rm -rf "$_work" "$_clean"
    log_msg "finished: packages=$_total errors=$_errors"
    return 0
}

scan_all() {
    if ! acquire_scan_lock; then
        log_msg "Scan skipped: another scan is running"
        return 0
    fi

    _list="$STATE_DIR/packages.current.$$"
    list_packages > "$_list"
    scan_list_parallel "$_list"
    cp "$_list" "$PACKAGE_SNAPSHOT" 2>/dev/null
    rm -f "$_list"
    release_scan_lock
}

scan_new_packages() {
    acquire_scan_lock || return 0

    _list="$STATE_DIR/packages.current.$$"
    _newlist="$STATE_DIR/packages.new.$$"
    list_packages > "$_list"

    if [ -f "$PACKAGE_SNAPSHOT" ]; then
        LC_ALL=C comm -13 "$PACKAGE_SNAPSHOT" "$_list" > "$_newlist"
    else
        cp "$_list" "$_newlist"
    fi

    if [ -s "$_newlist" ]; then
        scan_list_parallel "$_newlist" "New-package scan"
    fi

    cp "$_list" "$PACKAGE_SNAPSHOT" 2>/dev/null
    rm -f "$_list" "$_newlist"
    rmdir "$_lock" 2>/dev/null
    release_scan_lock
}

# 全局 trap
cleanup_on_exit() {
    release_scan_lock
}
trap cleanup_on_exit 0 HUP INT TERM