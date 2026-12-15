#!/system/bin/sh

MODDIR="${MODDIR:-${MODPATH:-/data/adb/modules/disable-hyperisland}}"
STATE_DIR="$MODDIR/state"
PACKAGE_SNAPSHOT="$STATE_DIR/packages.list"
LOG_FILE="$MODDIR/module.log"
PROVIDER_URI="content://com.miui.notification.notificationUsage"
WORKERS=8

mkdir -p "$STATE_DIR" 2>/dev/null

log_msg() {
    _msg="[$(date '+%F %T' 2>/dev/null)] $*"
    echo "$_msg" >> "$LOG_FILE" 2>/dev/null
    log -t Disable HyperIsland "$*" 2>/dev/null
    if [ "${FOCUS_CONSOLE:-0}" = "1" ] && command -v ui_print >/dev/null 2>&1; then
        ui_print "$_msg"
    fi
}

list_packages() {
    pm list packages 2>/dev/null | sed -n 's/^package://p' | sort -u
}

get_focus_state() {
    _pkg="$1"
    content call --uri "$PROVIDER_URI" --method canShowFocus \
        --extra "package:s:$_pkg" 2>/dev/null
}

set_focus_disabled() {
    _pkg="$1"
    _result="$(get_focus_state "$_pkg")"
    log_msg "Checking: $_pkg"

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
            log_msg "Checked: $_pkg"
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
    _label="${2:-Scan}"
    _work="$STATE_DIR/work.$$"
    mkdir -p "$_work" || return 1
    _total=$(wc -l < "$_list" | tr -d ' ')
    _done=0
    _errors=0
    _batch=0

    while [ "$_done" -lt "$_total" ]; do
        _pids=""
        _batch_count=0
        while [ "$_batch_count" -lt "$WORKERS" ] && [ "$_done" -lt "$_total" ]; do
            _index=$((_done + 1))
            _pkg=$(sed -n "${_index}p" "$_list")
            _done=$_index
            _batch_count=$((_batch_count + 1))
            (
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
        _batch=$((_batch + 1))
        _batch_errors=0
        _start=$((_done - _batch_count + 1))
        _end="$_done"
        _i="$_start"
        while [ "$_i" -le "$_end" ]; do
            if [ "$(cat "$_work/$_i.status" 2>/dev/null)" != "0" ]; then
                _batch_errors=$((_batch_errors + 1))
            fi
            _i=$((_i + 1))
        done
        _errors=$((_errors + _batch_errors))
        log_msg "$_label progress: $_done/$_total packages; errors=$_errors"
    done

    rm -rf "$_work"
    log_msg "$_label finished: packages=$_total errors=$_errors workers=$WORKERS"
    return 0
}

scan_all() {
    _lock="$STATE_DIR/scan.lock"
    if ! mkdir "$_lock" 2>/dev/null; then
        log_msg "Scan skipped: another scan is running"
        return 0
    fi

    _list="$STATE_DIR/packages.current.$$"
    list_packages > "$_list"
    scan_list_parallel "$_list" "Full scan"
    cp "$_list" "$PACKAGE_SNAPSHOT" 2>/dev/null
    rm -f "$_list"
    rmdir "$_lock" 2>/dev/null
}

scan_new_packages() {
    _lock="$STATE_DIR/scan.lock"
    if ! mkdir "$_lock" 2>/dev/null; then
        return 0
    fi

    _list="$STATE_DIR/packages.current.$$"
    _newlist="$STATE_DIR/packages.new.$$"
    list_packages > "$_list"
    : > "$_newlist"

    if [ ! -f "$PACKAGE_SNAPSHOT" ]; then
        cp "$_list" "$PACKAGE_SNAPSHOT" 2>/dev/null
        cp "$_list" "$_newlist"
    else
        while IFS= read -r _pkg; do
            [ -n "$_pkg" ] || continue
            if ! grep -F -x -q "$_pkg" "$PACKAGE_SNAPSHOT" 2>/dev/null; then
                echo "$_pkg" >> "$_newlist"
            fi
        done < "$_list"
        cp "$_list" "$PACKAGE_SNAPSHOT" 2>/dev/null
    fi

    _new=$(wc -l < "$_newlist" | tr -d ' ')
    if [ "$_new" -gt 0 ]; then
        scan_list_parallel "$_newlist" "New-package scan"
    fi
    rm -f "$_list" "$_newlist"
    rmdir "$_lock" 2>/dev/null
}
