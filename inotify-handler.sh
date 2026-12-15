#!/system/bin/sh

if [ "${2:-}" != "/data/system/packages.xml" ] && [ "${3:-}" != "packages.xml" ]; then
    exit 0
fi
sleep 3
. "${MODDIR:-/data/adb/modules/disable-hyperisland}/common.sh"
scan_new_packages
