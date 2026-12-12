#!/bin/sh
# ============================================================================
# tools/build-zip.sh - build the flashable module ZIP from this checkout
#
#   tools/build-zip.sh [OUT.zip]          default: dist/UKA_<version>.zip
#
# ZIP contents (customize.sh describes how they are installed):
#   META-INF/  customize.sh  uninstall.sh  module.prop
#   binary/                  plain files, deflated (no pyroot, no *.md)
#   payload/pyroot.tar.xz    stored as it is: it is compressed already
#
# Needs: sh, zip, find, grep, sed. The ZIP is not signed; Magisk, KernelSU and
# APatch do not ask for a signature.
# ============================================================================
set -eu
cd "$(dirname "$0")/.."

ver=$(sed -n 's/^version=//p' module.prop | head -n 1 | tr -d '\r')
code=$(sed -n 's/^versionCode=//p' module.prop | head -n 1 | tr -d '\r')
[ -n "$ver" ] && [ -n "$code" ] || {
  echo "module.prop has no version or versionCode" >&2
  exit 1
}
out=${1:-dist/UKA_$ver.zip}

for f in META-INF/com/google/android/update-binary \
  META-INF/com/google/android/updater-script customize.sh uninstall.sh module.prop \
  binary/menu binary/menu.d/00_env.sh binary/lang/en.lang payload/pyroot.tar.xz; do
  [ -f "$f" ] || {
    echo "missing: $f" >&2
    exit 1
  }
done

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
  case $f in *.sh | *.lang | */module.prop | */update.json) want=1 ;; esac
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
