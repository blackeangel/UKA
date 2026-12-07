#!/system/bin/sh
# UKA 5.39 - universal Magisk / KernelSU / APatch module installer
# Localization files are trusted package resources in lang/*.sh.

SKIPUNZIP=1

# ---------- UI helpers ----------
line() { ui_print "  ----------------------------------------"; }
section() { ui_print " "; line; ui_print "  $1"; line; }
ok() { ui_print "  [$(tr_text T_OK)] $1"; }
info() { ui_print "  [$(tr_text T_INFO)] $1"; }
fail() { ui_print "  [$(tr_text T_FAIL_TAG)] $1"; }

# ---------- Language selection ----------
LANG_ID=""
if [ -r /data/adb/uka-language ]; then
    LANG_ID="$(tr -d '\r\n ' < /data/adb/uka-language 2>/dev/null | cut -c1-2)"
fi
if [ -z "$LANG_ID" ]; then
    SYS_LANG="$(getprop persist.sys.locale 2>/dev/null)"
    [ -n "$SYS_LANG" ] || SYS_LANG="$(getprop ro.product.locale 2>/dev/null)"
    [ -n "$SYS_LANG" ] || SYS_LANG="$(getprop ro.product.locale.language 2>/dev/null)"
    case "$SYS_LANG" in
        ru*|RU*) LANG_ID=ru ;;
        de*|DE*) LANG_ID=de ;;
        uk*|UK*) LANG_ID=uk ;;
        *) LANG_ID=en ;;
    esac
fi
case "$LANG_ID" in ru|en|de|uk) ;; *) LANG_ID=en ;; esac
# customize.sh is sourced by the manager, so $0 is not a reliable script path.
# Read the selected language resource directly from the installation ZIP.
LANG_TMP="$MODPATH/.uka_lang"
mkdir -p "$LANG_TMP" || abort "UKA: cannot prepare localization"
LANG_FILE="$LANG_TMP/${LANG_ID}.sh"
if ! unzip -p "$ZIPFILE" "lang/${LANG_ID}.sh" > "$LANG_FILE" 2>/dev/null || [ ! -s "$LANG_FILE" ]; then
    LANG_ID=en
    LANG_FILE="$LANG_TMP/en.sh"
    unzip -p "$ZIPFILE" "lang/en.sh" > "$LANG_FILE" 2>/dev/null || abort "UKA: localization file not found"
fi
. "$LANG_FILE"
rm -rf "$LANG_TMP"
tr_text() { eval "printf '%s' \"\${$1}\""; }
tr_fmt() { _fmt="$(tr_text "$1")"; shift; printf "$_fmt\n" "$@"; }

# ---------- Environment ----------
ABI="$(getprop ro.product.cpu.abi 2>/dev/null)"
MANAGER="$(tr_text T_MAN_OTHER)"
if [ -d /data/adb/ksu ] || [ -x /data/adb/ksu/bin/ksud ]; then
    MANAGER="$(tr_text T_MAN_KSU)"
elif [ -d /data/adb/ap ] || [ -x /data/adb/ap/bin/apd ]; then
    MANAGER="$(tr_text T_MAN_APATCH)"
elif [ -f /data/adb/magisk/util_functions.sh ] || [ -d /data/adb/magisk ]; then
    MANAGER="$(tr_text T_MAN_MAGISK)"
fi

ui_print " "
ui_print "  ╔════════════════════════════════════════╗"
ui_print "  ║              UKA 5.39                  ║"
ui_print "  ║       UNPACKER KITCHEN FOR ANDROID      ║"
ui_print "  ╚════════════════════════════════════════╝"
ui_print "  $(tr_text T_SUBTITLE)"
ui_print "  $(tr_text T_LANG)"
ui_print "  $(tr_fmt T_ROOT_MANAGER "$MANAGER")"

section "$(tr_text T_PRECHECK)"
info "$(tr_text T_STAGE_ARCH)"
case "$ABI" in
    arm64-v8a|arm64) ok "$(tr_text T_ARCH_OK)" ;;
    *) fail "$(tr_fmt T_ARCH_BAD "$ABI")"; fail "$(tr_text T_ARCH_ONLY)"; abort "$(tr_text T_ABORT)" ;;
esac

info "$(tr_text T_STAGE_DATA)"
WRITE_TEST="/data/.uka_write_test_$$"
if ! ( : > "$WRITE_TEST" ) 2>/dev/null; then
    fail "$(tr_text T_DATA_BAD)"
    abort "$(tr_text T_ABORT)"
fi
rm -f "$WRITE_TEST"
ok "$(tr_text T_DATA_OK)"

info "$(tr_text T_STAGE_DIR)"
if [ ! -d /data/local ] && ! mkdir -p /data/local; then
    fail "$(tr_fmt T_DIR_BAD /data/local)"
    abort "$(tr_text T_ABORT)"
fi
if ! mkdir -p "$MODPATH/system"; then
    fail "$(tr_fmt T_DIR_BAD "$MODPATH/system")"
    abort "$(tr_text T_ABORT)"
fi
ok "$(tr_text T_STAGE_DIR)"

# Check all payload entries before changing shared /data/local content.
section "$(tr_text T_STAGE_PAYLOAD)"
for payload in bin64.tar.xz binary64.tar.xz python31_64.tar.xz aik64.tar.xz; do
    if ! unzip -l "$ZIPFILE" "$payload" 2>/dev/null | grep -Fq "$payload"; then
        fail "$(tr_fmt T_PAYLOAD_MISSING "$payload")"
        abort "$(tr_text T_ABORT)"
    fi
done
ok "$(tr_text T_STAGE_PAYLOAD)"

# Clear only the manager-created module directory, never shared payload paths.
rm -rf "$MODPATH"/*
mkdir -p "$MODPATH/system" || { fail "$(tr_fmt T_DIR_BAD "$MODPATH/system")"; abort "$(tr_text T_ABORT)"; }
unzip -o "$ZIPFILE" "uninstall.sh" -d "$MODPATH" >/dev/null 2>&1 || { fail "$(tr_text T_META_FAIL)"; abort "$(tr_text T_ABORT)"; }
unzip -o "$ZIPFILE" "module.prop" -d "$MODPATH" >/dev/null 2>&1 || { fail "$(tr_text T_META_FAIL)"; abort "$(tr_text T_ABORT)"; }

section "$(tr_text T_STAGE_EXTRACT)"
extract_payload() {
    _archive="$1"
    _dest="$2"
    info "$(tr_fmt T_EXTRACTING "$_archive")"
    if ! unzip -p "$ZIPFILE" "$_archive" | tar xJ -C "$_dest"; then
        fail "$(tr_fmt T_EXTRACT_FAIL "$_archive")"
        abort "$(tr_text T_ABORT)"
    fi
    ok "$_archive"
}
extract_payload bin64.tar.xz "$MODPATH/system"
extract_payload binary64.tar.xz /data
extract_payload python31_64.tar.xz /data/local
extract_payload aik64.tar.xz /data/local

section "$(tr_text T_STAGE_PERM)"
set_perm_recursive "$MODPATH" 0 0 0755 0644
set_perm_recursive "$MODPATH/system/bin" 0 0 0755 0755
set_perm_recursive /data/local/binary 0 0 0755 0755
ok "$(tr_text T_STAGE_PERM)"

ui_print " "
ui_print "  ╔════════════════════════════════════════╗"
ui_print "  ║          $(tr_text T_DONE)          ║"
ui_print "  ╚════════════════════════════════════════╝"
info "$(tr_text T_COMPLETE_NOTE)"
info "$(tr_text T_HINT_LANG)"
ui_print " "
