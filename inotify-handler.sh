#!/system/bin/sh

case "${1:-}" in
    */packages.xml) ;;
    *) exit 0 ;;
esac
sleep 3
. "${MODDIR:-/data/adb/modules/disable-hyperisland}/common.sh"
scan_new_packages
