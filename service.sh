#!/system/bin/sh

MODDIR="${0%/*}"
export MODDIR
PATH=/system/bin:/system/xbin:/vendor/bin:/vendor/xbin:/data/adb/ap/bin:$PATH
export PATH

. "$MODDIR/common.sh"

# 读取安装时的选择；如果配置不存在，保守起见全部关闭
if [ -f "$CONFIG_FILE" ]; then
    . "$CONFIG_FILE"
else
    SCAN_ALL=no
    WATCH_NEW=no
fi

if [ "$WATCH_NEW" != "yes" ]; then
    log_msg "WATCH_NEW=no, watcher and boot scan skipped"
    exit 0
fi

# 等待包管理器和SystemUI的ContentProvider可用。
sleep 20
scan_all

handle_inotifywait() {
    inotifywait -m -q -e close_write,moved_to,create --format '%w%f' \
        /data/system /data/system/packages.xml 2>/dev/null |
    while IFS= read -r _file; do
        if [ "$_file" = "/data/system/packages.xml" ]; then
            sleep 3
            scan_new_packages
        fi
    done
}

handle_inotifyd() {
    if command -v inotifyd >/dev/null 2>&1; then
        inotifyd "$MODDIR/inotify-handler.sh" /data/system/packages.xml:cw /data/system:ny
    elif command -v busybox >/dev/null 2>&1 && busybox --list 2>/dev/null | grep -x -q inotifyd; then
        busybox inotifyd "$MODDIR/inotify-handler.sh" /data/system/packages.xml:cw /data/system:ny
    else
        return 1
    fi
}

# 优先使用inotify
if command -v inotifywait >/dev/null 2>&1; then
    log_msg "Watching /data/system with inotifywait"
    handle_inotifywait

# 次选inotifyd
elif command -v inotifyd >/dev/null 2>&1 || \
   { command -v busybox >/dev/null 2>&1 && busybox --list 2>/dev/null | grep -x -q inotifyd; }; then
    log_msg "Watching /data/system with inotifyd"
    handle_inotifyd

# 使用轮询
else
    log_msg "No usable inotify watcher; falling back to 30-second polling"
    while true; do
        sleep 30
        scan_new_packages
    done
fi
