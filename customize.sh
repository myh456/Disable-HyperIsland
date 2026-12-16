#!/system/bin/sh

ui_print "+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+"
ui_print "       Disable HyperIsland"
ui_print "+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+-+"

MODPATH="${MODPATH:-/data/adb/modules/disable-hyperisland}"
MODDIR="$MODPATH"

. "$MODPATH/common.sh"

ui_print ""
ui_print "是否关闭所有已安装软件的小米超级岛专属通知？"
ui_print "  音量加 = 是，音量减 = 否（默认）"
if keycheck 1 10; then
    SCAN_ALL=yes
else
    SCAN_ALL=no
fi
ui_print "  选择：$SCAN_ALL"
ui_print ""

ui_print "是否监听新安装软件，并关闭其小米超级岛专属通知？"
ui_print "  音量加 = 是，音量减 = 否（默认）"
if keycheck 1 10; then
    WATCH_NEW=yes
else
    WATCH_NEW=no
fi
ui_print "  选择：$WATCH_NEW"
ui_print ""

cat > "$CONFIG_FILE" <<EOF
SCAN_ALL=$SCAN_ALL
WATCH_NEW=$WATCH_NEW
EOF

if [ "$SCAN_ALL" = "yes" ]; then
    ui_print "[*] Scanning installed packages..."
    scan_all
    ui_print "[*] Initial scan completed."
else
    ui_print "[*] Skipping initial scan (SCAN_ALL=no)."
fi

if [ "$WATCH_NEW" = "yes" ]; then
    ui_print "[*] A boot-time scan and package-install watcher will run automatically."
else
    ui_print "[*] New-package watcher disabled (WATCH_NEW=no)."
fi