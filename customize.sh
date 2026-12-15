#!/system/bin/sh

ui_print "░█▀▄░▀█▀░█▀▀░█▀█░█▀▄░█░░░█▀▀"
ui_print "░█░█░░█░░▀▀█░█▀█░█▀▄░█░░░█▀▀"
ui_print "░▀▀░░▀▀▀░▀▀▀░▀░▀░▀▀░░▀▀▀░▀▀▀"
ui_print "░█░█░█░█░█▀█░█▀▀░█▀▄░▀█▀░█▀▀░█░░░█▀█░█▀█░█▀▄"
ui_print "░█▀█░░█░░█▀▀░█▀▀░█▀▄░░█░░▀▀█░█░░░█▀█░█░█░█░█"
ui_print "░▀░▀░░▀░░▀░░░▀▀▀░▀░▀░▀▀▀░▀▀▀░▀▀▀░▀░▀░▀░▀░▀▀░"

MODPATH="${MODPATH:-/data/adb/modules/disable-hyperisland}"
MODDIR="$MODPATH"
export MODDIR

if [ ! -f "$MODPATH/common.sh" ]; then
    ui_print "[!] common.sh not found; installation cannot continue."
    exit 1
fi

. "$MODPATH/common.sh"

ui_print "[*] Scanning installed packages..."
scan_all
ui_print "[*] Initial scan completed."
ui_print "[*] A boot-time scan and package-install watcher will run automatically."
