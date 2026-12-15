#!/system/bin/sh

ui_print "╔╦╗╦╔═╗╔═╗╔╗ ╦  ╔═╗"
ui_print " ║║║╚═╗╠═╣╠╩╗║  ╠═ "
ui_print "═╩╝╩╚═╝╩ ╩╚═╝╩═╝╚═╝"
ui_print "╦ ╦╦ ╦╔═╗╔═╗╦═╗╦╔═╗╦  ╔═╗╔╗╔╔╦╗"
ui_print "╠═╣╚╦╝╠═╝╠═ ╠╦╝║╚═╗║  ╠═╣║║║ ║║"
ui_print "╩ ╩ ╩ ╩  ╚═╝╩╚═╩╚═╝╩═╝╩ ╩╝╚╝═╩╝"

MODPATH="${MODPATH:-/data/adb/modules/disable-hyperisland}"
MODDIR="$MODPATH"

. "$MODPATH/common.sh"

ui_print "[*] Scanning installed packages..."
scan_all
ui_print "[*] Initial scan completed."
ui_print "[*] A boot-time scan and package-install watcher will run automatically."
