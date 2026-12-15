#!/system/bin/sh

MODDIR="${MODDIR:-${MODPATH:-/data/adb/modules/disable-hyperisland}}"
STATE_DIR="$MODDIR/state"
PACKAGE_SNAPSHOT="$STATE_DIR/packages.list"
LOG_FILE="$MODDIR/module.log"
PROVIDER_URI="content://com.miui.notification.notificationUsage"

mkdir -p "$STATE_DIR" 2>/dev/null

log_msg() {
    _msg="[$(date '+%F %T' 2>/dev/null)] $*"
    echo "$_msg" >> "$LOG_FILE" 2>/dev/null
    log -t Disable HyperIsland "$*" 2>/dev/null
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

    case "$_result" in
        *"canShowFocus=true"*)
            _set_result="$(content call --uri "$PROVIDER_URI" --method setShowFocus \
                --extra "package:s:$_pkg" --extra 'canShowFocus:b:false' 2>/dev/null)"
            # 验证是否写入
            _verify="$(get_focus_state "$_pkg")"
            case "$_verify" in
                *"canShowFocus=false"*)
                    log_msg "Disabled: $_pkg"
                    return 0
                    ;;
                *)
                    log_msg "WARN: setShowFocus did not verify for $_pkg; result=$_set_result verify=$_verify"
                    return 1
                    ;;
            esac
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

scan_all() {
    _lock="$STATE_DIR/scan.lock"
    if ! mkdir "$_lock" 2>/dev/null; then
        return 0
    fi

    _list="$STATE_DIR/packages.current"
    list_packages > "$_list"
    _total=0
    _changed=0
    while IFS= read -r _pkg; do
        [ -n "$_pkg" ] || continue
        _total=$((_total + 1))
        if set_focus_disabled "$_pkg"; then
            :
        else
            _changed=$((_changed + 1))
        fi
    done < "$_list"

    cp "$_list" "$PACKAGE_SNAPSHOT" 2>/dev/null
    rm -f "$_list"
    rmdir "$_lock" 2>/dev/null
    log_msg "Full scan finished: packages=$_total errors=$_changed"
}

scan_new_packages() {
    _lock="$STATE_DIR/scan.lock"
    if ! mkdir "$_lock" 2>/dev/null; then
        return 0
    fi

    _list="$STATE_DIR/packages.current"
    list_packages > "$_list"
    _new=0
    _failed=0

    # 如果快照丢失，则将其视为完整扫描。
    if [ ! -f "$PACKAGE_SNAPSHOT" ]; then
        cp "$_list" "$PACKAGE_SNAPSHOT" 2>/dev/null
        while IFS= read -r _pkg; do
            [ -n "$_pkg" ] || continue
            _new=$((_new + 1))
            set_focus_disabled "$_pkg" || _failed=$((_failed + 1))
        done < "$_list"
    else
        while IFS= read -r _pkg; do
            [ -n "$_pkg" ] || continue
            if ! grep -F -x -q "$_pkg" "$PACKAGE_SNAPSHOT" 2>/dev/null; then
                _new=$((_new + 1))
                set_focus_disabled "$_pkg" || _failed=$((_failed + 1))
            fi
        done < "$_list"
        cp "$_list" "$PACKAGE_SNAPSHOT" 2>/dev/null
    fi

    rm -f "$_list"
    rmdir "$_lock" 2>/dev/null
    [ "$_new" -eq 0 ] || log_msg "Package change scan: new=$_new errors=$_failed"
}
