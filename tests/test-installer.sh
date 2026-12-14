#!/bin/sh
# ============================================================================
# tests/test-installer.sh - runs customize.sh against a pretend Magisk, KernelSU
# and APatch, on a PC. No phone and no root are needed, and nothing outside the
# temp folder is touched: the installer's UKA_DATA points into it instead of /data.
#
#   tests/test-installer.sh [ZIP]            ZIP defaults to a fresh build
#   SHELLS="dash bash" tests/test-installer.sh
#   VERBOSE=1 tests/test-installer.sh        also print the passed checks
#   KEEP=1 tests/test-installer.sh           keep the temp folder (logs are in <NAME>/log)
#
# Needs what tools/build-zip.sh needs, plus unzip (Info-ZIP), tar, xz, find (GNU).
# The temp folder name contains a space on purpose: it checks the quoting.
# ============================================================================
set -u

here=$(cd "$(dirname "$0")/.." && pwd)
W=$(mktemp -d "${TMPDIR:-/tmp}/uka test.XXXXXX")
trap '[ -n "${KEEP:-}" ] || rm -rf "$W"' EXIT INT TERM
SHELLS=${SHELLS:-"dash bash"}
VERBOSE=${VERBOSE:-}
REALDF=$(command -v df)

ZIP=${1:-}
case $ZIP in
  '' | /*) ;;
  *) ZIP=$PWD/$ZIP ;;
esac
if [ -z "$ZIP" ]; then
  ZIP=$W/UKA.zip
  sh "$here/tools/build-zip.sh" "$ZIP" >/dev/null || {
    echo "tools/build-zip.sh failed" >&2
    exit 1
  }
fi

# ---------------------------------------------------------------- the pretend manager
# What Magisk's util_functions, ksud and apd provide to customize.sh
cat >"$W/prelude.sh" <<'EOF'
ui_print() { echo "$1"; }
abort() {
  ui_print "$1"
  rm -rf "$MODPATH"
  exit 1
}
set_perm() { chown "$2:$3" "$1" 2>/dev/null; chmod "$4" "$1"; }
set_perm_recursive() {
  find "$1" -type d | while IFS= read -r _d; do set_perm "$_d" "$2" "$3" "$4"; done
  find "$1" \( -type f -o -type l \) | while IFS= read -r _f; do set_perm "$_f" "$2" "$3" "$5"; done
}
EOF

# ---------------------------------------------------------------- small helpers
pass=0
fail=0
t() { # t DESCRIPTION COMMAND... : the command has to succeed
  _d=$1
  shift
  if "$@" >/dev/null 2>&1; then
    pass=$((pass + 1))
    [ -z "$VERBOSE" ] || printf '  ok    %s\n' "$_d"
  else
    fail=$((fail + 1))
    printf '  FAIL  %s\n' "$_d"
  fi
}
has() { grep -Fq -- "$1" "$E/log"; }
hasnt() { ! grep -Fq -- "$1" "$E/log"; }
is_link_to() { [ -L "$1" ] && [ "$(readlink "$1")" = "$2" ]; }
is_rel_link() { [ -L "$1" ] && case $(readlink "$1") in /*) false ;; *) [ -e "$1" ] ;; esac; }
no_files() { [ -z "$(find "$@" 2>/dev/null)" ]; }
group() { printf '%s\n' "$1"; }

# new_env NAME -> a fresh sandbox
#   $D data root (UKA_DATA)   $MP staging module folder   $T temp   $B fake commands
new_env() {
  E=$W/$1
  D=$E/data
  MP=$D/adb/modules_update/UKA
  T=$E/tmp
  B=$E/bin
  rm -rf "$E"
  mkdir -p "$MP" "$T" "$B"
  cat >"$B/getprop" <<'EOF'
#!/bin/sh
case $1 in
  persist.sys.locale) printf '%s\n' "${T_LOCALE-}" ;;
  ro.product.locale) printf '%s\n' "${T_LOCALE2-}" ;;
  ro.product.locale.language) printf '%s\n' "${T_LOCALE3-}" ;;
  ro.product.cpu.abi) printf '%s\n' "${T_ABI-arm64-v8a}" ;;
esac
EOF
  cat >"$B/df" <<EOF
#!/bin/sh
case \${T_DF-} in
  low) printf 'Filesystem 1024-blocks Used Available Capacity Mounted on\n/dev/fake 100000 90000 10240 90%% /data\n' ;;
  junk) echo "df: not supported" >&2; exit 1 ;;
  *) exec "$REALDF" "\$@" ;;
esac
EOF
  chmod +x "$B/getprop" "$B/df"
}

# run_inst SHELL [NAME=VALUE ...] [-z ZIP] -> runs customize.sh; log in $E/log, status in $RC
run_inst() {
  _sh=$1
  shift
  _zip=$ZIP
  if [ "${1:-}" = -z ]; then
    _zip=$2
    shift 2
  fi
  (
    cd "$E" || exit 1
    # the single quotes are meant: $0 and $1 belong to the inner shell, not to this one
    # shellcheck disable=SC2016
    env -i PATH="$B:$PATH" HOME="$E" UKA_DATA="$D" MODPATH="$MP" ZIPFILE="$_zip" TMPDIR="$T" \
      "$@" "$_sh" -c '. "$0"; . "$1"' "$W/prelude.sh" "$here/customize.sh" </dev/null
  ) >"$E/log" 2>"$E/err"
  RC=$?
  # the managers show stderr too: the installer must not leak shell errors into it
  t "[$(basename "$E")] nothing on stderr" test ! -s "$E/err"
}

# ZIP variants for the failure cases
zip_without() { # zip_without OUT ENTRY
  cp "$ZIP" "$1" && zip -q -d "$1" "$2" >/dev/null
}
zip_with_junk_python() {
  cp "$ZIP" "$1" && zip -q -d "$1" payload/pyroot.tar.xz >/dev/null || return 1
  mkdir -p "$W/junk/payload" && printf 'this is not an xz file\n' >"$W/junk/payload/pyroot.tar.xz"
  (cd "$W/junk" && zip -q -0 "$1" payload/pyroot.tar.xz)
}

# what a successful install has to leave in the staging folder
installed_ok() {
  t "installer finished with status 0" test "$RC" = 0
  t "menu is there" test -f "$MP/binary/menu"
  t "tools are executable" test -x "$MP/binary/busybox"
  t "menu.d is there" test -f "$MP/binary/menu.d/00_env.sh"
  t "all four language files" test -f "$MP/binary/lang/de.lang" -a -f "$MP/binary/lang/uk.lang"
  t "python is there and executable" test -x "$MP/binary/pyroot/usr/bin/python3.11"
  t "python library tree is there" test -f "$MP/binary/pyroot/usr/lib/python3.11/os.py"
  t "python lib links are relative" is_rel_link "$MP/binary/pyroot/usr/lib/libz.so"
  t "no absolute symlink in python" no_files "$MP/binary/pyroot" -type l -lname '/*'
  t "no dangling symlink in python" no_files "$MP/binary/pyroot" -xtype l
  t "menu command links to the final module folder" \
    is_link_to "$MP/system/bin/menu" "$D/adb/modules/UKA/binary/menu"
  t "module.prop and uninstall.sh are in the module" test -f "$MP/module.prop" -a -f "$MP/uninstall.sh"
  t "customize.sh was not copied into the module" test ! -e "$MP/customize.sh"
  t "no pyroot tarball inside the module" test ! -e "$MP/payload"
  t "no temp files left" no_files "$MP" -maxdepth 1 \( -name '.uka_*' -o -name 'uka_*' \)
  t "the log has no 'not found' shell error" hasnt ': not found'
  t "the log has no 'command not found'" hasnt 'command not found'
  t "the log has no 'syntax error'" hasnt 'syntax error'
  # what the module folder looks like after the reboot, when the manager has moved it
  mkdir -p "$D/adb/modules" && mv "$MP" "$D/adb/modules/UKA"
  t "after the reboot the command resolves to the menu script" \
    test -f "$D/adb/modules/UKA/system/bin/menu"
  t "after the reboot menu.d is next to it" \
    test -f "$(dirname "$(readlink "$D/adb/modules/UKA/system/bin/menu")")/menu.d/00_env.sh"
}

# ============================================================================
group "ZIP contents"
t "no markdown, pycache or pyroot folder in the ZIP" \
  test -z "$(unzip -Z1 "$ZIP" | grep -E '\.md$|__pycache__|\.pyc$|^binary/pyroot/')"
# shellcheck disable=SC2016  # $1 is for the inner sh, so the single quotes are meant
t "python tarball is stored, not deflated again" sh -c 'unzip -v "$1" payload/pyroot.tar.xz | grep -q Stored' _ "$ZIP"
t "ZIP holds module.prop, uninstall.sh, customize.sh, update-binary, updater-script" \
  test "$(unzip -Z1 "$ZIP" | grep -cxE 'module.prop|uninstall.sh|customize.sh|META-INF/com/google/android/(update-binary|updater-script)')" = 5
t "the ZIP has no old lang/*.sh installer files" test -z "$(unzip -Z1 "$ZIP" | grep -E '^lang/')"

group "language files: same installer keys and the same %s count everywhere"
# the keys are [A-Za-z0-9_] words, so splitting the sed output into words is exact
# shellcheck disable=SC2013
for k in $(sed -n 's/^\(inst_[A-Za-z0-9_]*\)=.*/\1/p' "$here/binary/lang/en.lang"); do
  n=$(grep "^$k=" "$here/binary/lang/en.lang" | grep -o '%s' | wc -l)
  for l in ru de uk; do
    f=$here/binary/lang/$l.lang
    t "$l has $k" grep -q "^$k=" "$f"
    t "$l $k has $n x %s" test "$(grep "^$k=" "$f" | grep -o '%s' | wc -l)" = "$n"
  done
done
t "no other % than %s and %% in the installer texts" \
  test -z "$(grep -hE '^inst_' "$here"/binary/lang/*.lang | sed 's/%s//g; s/%%//g' | grep '%')"
t "no keys in de/uk that en does not have" \
  test -z "$(for l in de uk ru; do sed -n 's/^\(inst_[A-Za-z0-9_]*\)=.*/\1/p' "$here/binary/lang/$l.lang"; done | sort -u |
    while read -r k; do grep -q "^$k=" "$here/binary/lang/en.lang" || echo "$k"; done)"

for sh in $SHELLS; do
  command -v "$sh" >/dev/null 2>&1 || {
    echo "skipping $sh (not installed)"
    continue
  }

  group "[$sh] Magisk, English"
  new_env magisk
  run_inst "$sh" MAGISK_VER=27.0 MAGISK_VER_CODE=27000 T_LOCALE=en-US
  installed_ok
  t "names the manager" has "Magisk 27.0 (27000)"
  t "says it is done" has "INSTALLATION COMPLETE"
  t "prints the full path of menu" has "sh $D/adb/modules/UKA/binary/menu"
  t "no metamodule hint for Magisk" hasnt "metamodule"
  t "does not create /data/local" test ! -e "$D/local"
t "no heading for earlier versions when there are none" hasnt "Files of earlier UKA versions"
  t "does not write settings by itself" test ! -e "$D/adb/uka/uka.conf"

  group "[$sh] KernelSU, Russian"
  new_env ksu
  run_inst "$sh" KSU=true KSU_VER=v1.0.5 KSU_VER_CODE=11986 MAGISK_VER=25.2 MAGISK_VER_CODE=25200 T_LOCALE=ru-RU
  installed_ok
  t "names KernelSU, not Magisk" has "KernelSU v1.0.5 (11986)"
  t "Russian texts" has "УСТАНОВКА ЗАВЕРШЕНА"
  t "metamodule hint is shown" has "метамодуле"

  group "[$sh] APatch, German"
  new_env apatch
  run_inst "$sh" APATCH=true APATCH_VER=11039 APATCH_VER_CODE=11039 MAGISK_VER_CODE=27000 T_LOCALE=de-DE
  installed_ok
  t "names APatch" has "APatch 11039 (11039)"
  t "German texts" has "INSTALLATION ABGESCHLOSSEN"
  t "metamodule hint is shown" has "Metamodul"

  group "[$sh] unknown manager, Ukrainian, found by folder"
  new_env other
  mkdir -p "$D/adb/ap"
  run_inst "$sh" T_LOCALE=uk-UA
  installed_ok
  t "APatch found by /data/adb/ap" has "APatch"
  t "Ukrainian texts" has "ВСТАНОВЛЕННЯ ЗАВЕРШЕНО"

  group "[$sh] nothing tells which manager it is"
  new_env nomgr
  run_inst "$sh" T_LOCALE=en-US
  t "installs anyway" test "$RC" = 0
  t "says the manager was not detected" has "not detected"
done

# ---- the checks below stop before python is unpacked: a few seconds each, dash is enough
sh=${SHELLS%% *}
zip_without "$W/nopy.zip" payload/pyroot.tar.xz
zip_without "$W/nomenu.zip" binary/menu
zip_without "$W/noen.zip" binary/lang/en.lang
zip_with_junk_python "$W/junkpy.zip"

group "language choice (the ZIP is without python, so each run stops after the banner)"
lang_is() { # lang_is TEXT: the abort message is in the language that has TEXT
  has "$1"
}
new_env l1; run_inst "$sh" -z "$W/nopy.zip" MAGISK_VER_CODE=27000 T_LOCALE=ru-RU
t "locale ru-RU -> Russian" lang_is "Установка остановлена"
t "and it stopped" test "$RC" = 1
new_env l2; run_inst "$sh" -z "$W/nopy.zip" MAGISK_VER_CODE=27000 T_LOCALE=fr-FR T_LOCALE2=de-DE
t "second locale property is tried when the first has no language file" lang_is "Installation abgebrochen"
new_env l3; run_inst "$sh" -z "$W/nopy.zip" MAGISK_VER_CODE=27000 T_LOCALE=fr-FR
t "no language file for the locale -> English" lang_is "Installation stopped"
new_env l4; mkdir -p "$D/adb/uka"; echo "lang=de" >"$D/adb/uka/uka.conf"
run_inst "$sh" -z "$W/nopy.zip" MAGISK_VER_CODE=27000 T_LOCALE=ru-RU
t "lang= in uka.conf wins over the locale" lang_is "Installation abgebrochen"
new_env l5; mkdir -p "$D/adb/uka"; echo "lang=xx" >"$D/adb/uka/uka.conf"
run_inst "$sh" -z "$W/nopy.zip" MAGISK_VER_CODE=27000 T_LOCALE=ru-RU
t "unknown lang= in uka.conf -> the locale" lang_is "Установка остановлена"
new_env l6; echo "uk" >"$D/adb/uka-language"
run_inst "$sh" -z "$W/nopy.zip" MAGISK_VER_CODE=27000 T_LOCALE=ru-RU
t "the old /data/adb/uka-language is honoured" lang_is "Встановлення зупинено"
new_env l7; mkdir -p "$D/adb/uka"; printf 'lang=de\r\n' >"$D/adb/uka/uka.conf"
run_inst "$sh" -z "$W/nopy.zip" MAGISK_VER_CODE=27000 T_LOCALE=ru-RU
t "a CR in the lang= line makes it unusable, the locale decides" lang_is "Установка остановлена"
new_env l8; run_inst "$sh" -z "$W/noen.zip" MAGISK_VER_CODE=27000
t "no English file in the ZIP: plain message and stop" has "binary/lang/en.lang is missing"
t "and the staging folder is gone" test ! -e "$MP"

group "device checks"
new_env a1; run_inst "$sh" -z "$W/nopy.zip" MAGISK_VER_CODE=27000 ARCH=arm T_ABI=armeabi-v7a
t "32-bit ARM is refused" has "ARM64 devices only"
t "the architecture is named" has "Unsupported architecture: arm"
t "refusal is a failure" test "$RC" = 1
t "refusal removes the staging folder" test ! -e "$MP"
new_env a2; run_inst "$sh" -z "$W/nopy.zip" MAGISK_VER_CODE=27000 ARCH=x64
t "x86_64 is refused" has "ARM64 devices only"
new_env a3; run_inst "$sh" -z "$W/nopy.zip" MAGISK_VER_CODE=27000 T_ABI=arm64-v8a
t "ARCH unset: getprop says arm64-v8a, accepted" has "ARM64 device"
new_env a4; run_inst "$sh" -z "$W/nopy.zip" MAGISK_VER_CODE=27000 ARCH=arm64
t "ARCH=arm64 is accepted" has "ARM64 device"
new_env a5; run_inst "$sh" -z "$W/nopy.zip" MAGISK_VER_CODE=27000 T_DF=low
t "10 MB free is refused" has "Not enough free space on /data: 10 MB free"
t "refusal changes no old files" test ! -e "$D/local"
new_env a6; run_inst "$sh" -z "$W/nopy.zip" MAGISK_VER_CODE=27000 T_DF=junk
t "unreadable df output only warns" has "Could not read the free space"
t "and the run goes on to the next check" has "payload/pyroot.tar.xz is missing"

group "damaged ZIPs leave the old installation alone"
for case_ in nopy nomenu junkpy; do
  new_env "z_$case_"
  mkdir -p "$D/local/binary" "$D/local/python31" "$D/local/UnpackerSystem"
  echo old >"$D/local/binary/busybox"
  run_inst "$sh" -z "$W/$case_.zip" MAGISK_VER_CODE=27000 T_LOCALE=en-US
  t "$case_: install fails" test "$RC" = 1
  t "$case_: the staging folder is removed" test ! -e "$MP"
  t "$case_: old /data/local/binary stays" test -f "$D/local/binary/busybox"
  t "$case_: old /data/local/python31 stays" test -d "$D/local/python31"
  t "$case_: no settings are written" test ! -e "$D/adb/uka/uka.conf"
done
new_env z_msgs; run_inst "$sh" -z "$W/nopy.zip" MAGISK_VER_CODE=27000
t "missing python tarball is named" has "payload/pyroot.tar.xz is missing"
new_env z_msgs2; run_inst "$sh" -z "$W/nomenu.zip" MAGISK_VER_CODE=27000
t "missing menu is named" has "binary/menu is missing"
new_env z_msgs3; run_inst "$sh" -z "$W/junkpy.zip" MAGISK_VER_CODE=27000
t "unusable python tarball is reported" has "Could not unpack payload/pyroot.tar.xz"

group "[$sh] upgrade from UKA 5.39: settings are imported, user data is kept, the old payload goes"
new_env mig
mkdir -p "$D/local/binary" "$D/local/python31/usr/bin" "$D/local/python39" "$D/local/AIK-mobile/bin" \
  "$D/local/UnpackerSystem" "$D/local/UnpackerSuper" "$D/local/MyStuff" "$D/adb/uka"
echo "old busybox" >"$D/local/binary/busybox"
printf '/data/local/out1\n/data/local/out2\n' >"$D/local/binary/path_list.txt"
echo x >"$D/local/python31/usr/bin/python3.11"
echo "firmware" >"$D/local/UnpackerSystem/system.img"
echo "mine" >"$D/local/MyStuff/file.txt"
echo ru >"$D/adb/uka-language"
printf '#!/bin/sh\necho "$@" >"%s/aik.called"\n' "$E" >"$D/local/AIK-mobile/bin/aik"
chmod +x "$D/local/AIK-mobile/bin/aik"
run_inst "$sh" MAGISK_VER_CODE=27000 T_LOCALE=en-US
installed_ok
t "old tools are removed" test ! -e "$D/local/binary"
t "old python31 is removed" test ! -e "$D/local/python31"
t "old python39 is removed" test ! -e "$D/local/python39"
t "AIK-mobile is removed" test ! -e "$D/local/AIK-mobile"
t "AIK-mobile was asked to uninstall itself first" test "$(cat "$E/aik.called" 2>/dev/null)" = "--uninstall"
t "work folder UnpackerSystem is untouched" test "$(cat "$D/local/UnpackerSystem/system.img")" = firmware
t "work folder UnpackerSuper is untouched" test -d "$D/local/UnpackerSuper"
t "unrelated folder in /data/local is untouched" test "$(cat "$D/local/MyStuff/file.txt")" = mine
t "language is imported" grep -qx 'lang=ru' "$D/adb/uka/uka.conf"
t "old language file is removed" test ! -e "$D/adb/uka-language"
t "saved output folders are imported" cmp -s "$D/adb/uka/path_list.txt" /dev/stdin <<EOF
/data/local/out1
/data/local/out2
EOF
t "the new UKA keeps working in /data/local" grep -qx "work=$D/local" "$D/adb/uka/uka.conf"
t "uka.conf has exactly one lang= and one work=" test "$(grep -c '^lang=\|^work=' "$D/adb/uka/uka.conf")" = 2
t "the install ran in Russian (old uka-language)" has "УСТАНОВКА ЗАВЕРШЕНА"
t "the heading for earlier versions is shown" has "Файлы прежних версий UKA"
t "the log lists what was removed" has "Удалены старые файлы UKA:"
t "the log says the work folders stay" has "Рабочие папки в $D/local остаются на месте"

group "[$sh] upgrade when the user already has settings"
new_env mig2
mkdir -p "$D/local/binary" "$D/local/UnpackerSystem" "$D/adb/uka"
printf 'lang=de\nwork=/data/local/mine\n' >"$D/adb/uka/uka.conf"
echo "saved" >"$D/adb/uka/path_list.txt"
echo ru >"$D/adb/uka-language"
echo "old" >"$D/local/binary/path_list.txt"
run_inst "$sh" MAGISK_VER_CODE=27000 T_LOCALE=en-US
t "installer finished" test "$RC" = 0
t "German stays (lang= was set)" test "$(grep -c '^lang=' "$D/adb/uka/uka.conf")" = 1
t "lang=de is not overwritten" grep -qx 'lang=de' "$D/adb/uka/uka.conf"
t "work=/data/local/mine is not overwritten" grep -qx 'work=/data/local/mine' "$D/adb/uka/uka.conf"
t "the saved path_list.txt is not overwritten" test "$(cat "$D/adb/uka/path_list.txt")" = saved
t "install ran in German (lang=)" has "INSTALLATION ABGESCHLOSSEN"

group "[$sh] a portable copy of the new UKA in /data/local/binary is left alone"
new_env mig3
mkdir -p "$D/local/binary/menu.d" "$D/local/python31"
echo keep >"$D/local/binary/menu.d/00_env.sh"
run_inst "$sh" MAGISK_VER_CODE=27000 T_LOCALE=en-US
t "installer finished" test "$RC" = 0
t "folder with menu.d stays" test -f "$D/local/binary/menu.d/00_env.sh"
t "old python31 beside it still goes" test ! -e "$D/local/python31"

group "[$sh] a clean device: nothing to migrate, nothing written"
new_env clean
run_inst "$sh" KSU=true KSU_VER=v1.0.5 KSU_VER_CODE=11986 T_LOCALE=en-US
t "installer finished" test "$RC" = 0
t "no /data/local" test ! -e "$D/local"
t "no 'Removed' line" hasnt "Removed old UKA files"
t "no heading for earlier versions" hasnt "Files of earlier UKA versions"
t "no settings written" test ! -e "$D/adb/uka"

group "uninstall.sh"
new_env un
mkdir -p "$D/adb/uka" "$D/local/UnpackerSystem"
echo x >"$D/adb/uka/uka.conf"
echo fw >"$D/local/UnpackerSystem/system.img"
sed "s#rm -rf /data/adb/uka#rm -rf \"$D/adb/uka\"#" "$here/uninstall.sh" >"$E/uninstall-test.sh"
t "the rewritten copy really points into the sandbox" grep -q "$D/adb/uka" "$E/uninstall-test.sh"
sh "$E/uninstall-test.sh"
t "settings are removed" test ! -e "$D/adb/uka"
t "work folders are kept" test -f "$D/local/UnpackerSystem/system.img"

printf '\n%s passed, %s failed\n' "$pass" "$fail"
[ -z "${KEEP:-}" ] || echo "kept: $W"
[ "$fail" = 0 ]
