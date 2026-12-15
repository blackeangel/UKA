#!/bin/sh
# ============================================================================
# tools/build-zip.sh - build the flashable module ZIP from this checkout
#
#   tools/build-zip.sh [OUT.zip]          default: dist/<id>_<version>.zip (module.prop)
#
# ZIP contents (customize.sh describes how they are installed):
#   META-INF/  customize.sh  uninstall.sh  module.prop
#   binary/                  plain files, deflated (no pyroot, no *.md); variant.conf, if
#                            there is one, is checked here with the menu's own parser
#   payload/pyroot.tar.xz    stored as it is: it is compressed already
#
# Needs: sh, zip, find, grep, sed. The ZIP is not signed; Magisk, KernelSU and
# APatch do not ask for a signature.
# ============================================================================
set -eu
cd "$(dirname "$0")/.."

id=$(sed -n 's/^id=//p' module.prop | head -n 1 | tr -d '\r ')
ver=$(sed -n 's/^version=//p' module.prop | head -n 1 | tr -d '\r')
code=$(sed -n 's/^versionCode=//p' module.prop | head -n 1 | tr -d '\r')
[ -n "$id" ] && [ -n "$ver" ] && [ -n "$code" ] || {
  echo "module.prop has no id, version or versionCode" >&2
  exit 1
}
out=${1:-dist/${id}_$ver.zip}

for f in META-INF/com/google/android/update-binary \
  META-INF/com/google/android/updater-script customize.sh uninstall.sh module.prop \
  binary/menu binary/menu.d/00_env.sh binary/lang/en.lang payload/pyroot.tar.xz; do
  [ -f "$f" ] || {
    echo "missing: $f" >&2
    exit 1
  }
done

# binary/variant.conf names the module, the command and the folders of a build that lives next
# to another UKA. The menu's own parser judges it, so what is shipped is what will start; the
# id in it has to be the id the manager sees (the menu looks the module folder up by it)
if [ -e binary/variant.conf ]; then
  vid=$(UKA_BIN=$PWD/binary sh -c '. binary/menu.d/00_env.sh; uka_variant && printf "%s\n" "$UKA_V_ID"') || {
    echo "binary/variant.conf is wrong (the line is named above)" >&2
    exit 1
  }
  [ "$vid" = "$id" ] || {
    echo "binary/variant.conf says id=$vid, module.prop says id=$id" >&2
    exit 1
  }
fi

# update.json must describe this very build
grep -q "\"versionCode\": *${code}[,}]*" update.json || {
  echo "update.json does not say versionCode $code (module.prop)" >&2
  exit 1
}

# A script saved with Windows line endings fails on Android ("sh\r: not found").
# Look at everything that starts with #! and at the text files that are read as data.
cr=$(printf '\r')
files=$(
  {
    find META-INF binary/menu.d binary/lang -type f
    find . -maxdepth 1 -type f \( -name '*.sh' -o -name module.prop -o -name update.json \)
    find binary -maxdepth 1 -type f
  } | sort -u
)
bad=
for f in $files; do
  want=
  case $(head -c 2 "$f" 2>/dev/null) in '#!') want=1 ;; esac
  case $f in *.sh | *.lang | */module.prop | */update.json | */variant.conf) want=1 ;; esac
  [ -z "$want" ] || ! grep -q "$cr" "$f" || bad="$bad $f"
done
[ -z "$bad" ] || {
  echo "Windows line endings (CR) found in:$bad" >&2
  exit 1
}

# the installer is sourced by three different managers: it has to parse everywhere
for f in customize.sh uninstall.sh META-INF/com/google/android/update-binary; do
  sh -n "$f" || exit 1
done

mkdir -p "$(dirname "$out")"
rm -f "$out"
zip -X -q -r -9 "$out" META-INF customize.sh uninstall.sh module.prop binary \
  -x 'binary/pyroot/*' '*.md' '*/__pycache__/*' '*.pyc' '*.orig' '*.rej' '*~' '.git*'
zip -X -q -0 "$out" payload/pyroot.tar.xz

echo "built $out"
ls -l "$out"
echo "sha256 $(sha256sum "$out" | cut -d' ' -f1)"
