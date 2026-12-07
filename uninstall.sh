#!/system/bin/sh
# Remove UKA-owned files. The module directory is supplied by the active manager.
MODDIR="${0%/*}"
[ -x /data/local/AIK-mobile/bin/aik ] && /data/local/AIK-mobile/bin/aik --uninstall >/dev/null 2>&1
rm -rf /data/local/binary
rm -rf /data/local/python31
rm -rf /data/local/python39
rm -rf /data/local/UnpackerContexts
rm -rf /data/local/UnpackerPayload
rm -rf /data/local/UnpackerPreloader
rm -rf /data/local/UnpackerQfil
rm -rf /data/local/UnpackerSystem
rm -rf /data/local/UnpackerSuper
rm -rf /data/local/UnpackerUpdateApp
rm -rf "$MODDIR"
