#!/bin/sh
# ============================================================================
# tools/make-pyroot.sh - build payload/pyroot.tar.xz
#
# Input : python31_64.tar.xz, the python runtime shipped with UKA <= 5.39
#         (an Android python 3.11 tree that unpacks into python31/)
# Output: pyroot.tar.xz that unpacks straight into binary/pyroot/ (no top folder)
#
# What changes, and why:
#   * 16 symlinks pointed at /data/local/python31/...; they are rewritten as
#     relative links, so the tree works wherever the module folder is
#     (item 8: nothing is tied to /data/local any more)
#   * build-time leftovers that no script can use at run time are dropped:
#     C headers, static libraries (*.a, *.la), pkg-config files, the python
#     "config" folder (holds a 33 MB libpython3.11.a), the lldb debugger
#     (liblldb.so and its python package), pip bootstrap wheels,
#     get-pip.py and the old python sdat2img.py
#   * folder modes are normalised (755), files are 755 when they were
#     executable and 644 otherwise, owner root:root
# Nothing else is touched. In particular file times are kept, because the
# shipped __pycache__/*.pyc files are valid only for the original .py times.
#
# Needs: sh, GNU tar, xz, find, readlink; readelf for the library self-check.
# Usage: tools/make-pyroot.sh ORIGINAL.tar.xz [payload/pyroot.tar.xz]
# ============================================================================
set -eu

SRC=${1:-}
OUT=${2:-payload/pyroot.tar.xz}
[ -n "$SRC" ] && [ -f "$SRC" ] || {
  echo "usage: $0 python31_64.tar.xz [payload/pyroot.tar.xz]" >&2
  exit 2
}

WORK=$(mktemp -d "${TMPDIR:-/tmp}/pyroot.XXXXXX")
trap 'rm -rf "$WORK"' EXIT INT TERM
R=$WORK/python31

mb() { du -sk "$1" | { read -r k _; echo $((k / 1024)); }; }

# relpath FROMDIR TO -> relative path from folder FROMDIR to file TO.
# Both are relative to the same root, without leading or trailing slash.
relpath() {
  _f=$1
  _t=$2
  while [ -n "$_f" ]; do
    _fh=${_f%%/*}
    _th=${_t%%/*}
    # never strip the last component of the target
    [ "$_th" != "$_t" ] && [ "$_fh" = "$_th" ] || break
    _f=${_f#"$_fh"}
    _f=${_f#/}
    _t=${_t#"$_th"/}
  done
  _up=
  while [ -n "$_f" ]; do
    _up=../$_up
    case $_f in
      */*) _f=${_f#*/} ;;
      *) _f= ;;
    esac
  done
  printf '%s%s\n' "$_up" "$_t"
}

echo "== unpacking $SRC"
xz -dc "$SRC" | tar -x --no-same-owner -C "$WORK"
[ -f "$R/usr/bin/python3.11" ] || {
  echo "not the UKA python tree: $R/usr/bin/python3.11 is missing" >&2
  exit 1
}
before=$(mb "$R")

echo "== removing build-time leftovers"
for p in get-pip.py sdat2img.py usr/include usr/lib/pkgconfig \
  usr/lib/python3.11/config-3.11; do
  [ -e "$R/$p" ] && {
    echo "  - $p"
    rm -rf "${R:?}/$p"
  }
done
find "$R/usr" -type f \( -name '*.a' -o -name '*.la' \) -print | sed "s|^$R/|  - |"
find "$R/usr" -type f \( -name '*.a' -o -name '*.la' \) -exec rm -f {} +
find "$R/usr" -iname '*lldb*' -print | sed "s|^$R/|  - |" | grep -v '/lldb/.' || true
find "$R/usr" -iname '*lldb*' -prune -exec rm -rf {} +
find "$R/usr/lib/python3.11/ensurepip/_bundled" -name '*.whl' -print | sed "s|^$R/|  - |"
find "$R/usr/lib/python3.11/ensurepip/_bundled" -name '*.whl' -exec rm -f {} +

echo "== making symlinks relative"
# The archive listing names every link and its target. Links that point at
# /data/local/python31/... are rewritten as relative links. (A tar that refuses to
# unpack such links leaves a plain file holding the target text; the entry is
# replaced either way. Absolute links are never created here.)
xz -dc "$SRC" | tar -t -v >"$WORK/list"
tab=$(printf '\t')
sed -n 's|^l[^ ]* \+[^ ]\+ \+[0-9]\+ [0-9-]\+ [0-9:]\+ python31/\(.*\) -> \(.*\)$|\1\t\2|p' \
  "$WORK/list" >"$WORK/links"
nlinks=$(grep -c '^l' "$WORK/list" || true)
[ "$(wc -l <"$WORK/links")" -eq "$nlinks" ] || {
  echo "cannot parse every link line of the archive listing" >&2
  exit 1
}
bad=0
while IFS=$tab read -r link target; do
  # removed above (lldb, pkg-config, ...)
  [ -e "$R/$link" ] || [ -L "$R/$link" ] || continue
  case $target in
    /data/local/python31/*)
      target=${target#/data/local/python31/}
      case $link in
        */*) dir=${link%/*} ;;
        *) dir= ;;
      esac
      new=$(relpath "$dir" "$target")
      rm -f "${R:?}/$link"
      ln -s "$new" "$R/$link"
      echo "  $link -> $new"
      ;;
    /*)
      echo "  absolute link that this script does not know: $link -> $target" >&2
      bad=1
      ;;
    *)
      [ -L "$R/$link" ] || {
        echo "  link was unpacked as a plain file: $link -> $target" >&2
        bad=1
      }
      ;;
  esac
done <"$WORK/links"
[ "$bad" = 0 ] || exit 1

echo "== checking links"
find "$R" -type l >"$WORK/real"
dangling=0
while IFS= read -r l; do
  case $(readlink "$l") in
    /*)
      echo "  absolute link left: ${l#"$R"/}" >&2
      exit 1
      ;;
  esac
  [ -e "$l" ] || {
    echo "  dangling: ${l#"$R"/} -> $(readlink "$l")"
    dangling=$((dangling + 1))
  }
done <"$WORK/real"
echo "  links: $(wc -l <"$WORK/real"), dangling: $dangling"

if command -v readelf >/dev/null 2>&1; then
  echo "== checking shared libraries"
  # Android provides these itself
  sys='libc.so libm.so libdl.so liblog.so libstdc++.so libandroid.so libz.so libGLESv2.so libEGL.so'
  missing=0
  find "$R" -type f \( -name '*.so' -o -name '*.so.*' -o -path '*/usr/bin/*' \) >"$WORK/elf"
  while IFS= read -r f; do
    [ "$(head -c4 "$f" | od -An -c | tr -d ' ')" = '177ELF' ] || continue
    for n in $(readelf -d "$f" 2>/dev/null | sed -n 's/.*(NEEDED).*\[\(.*\)\]/\1/p'); do
      case " $sys " in *" $n "*) continue ;; esac
      [ -e "$R/usr/lib/$n" ] && continue
      echo "  ${f#"$R"/} needs $n (not in usr/lib)"
      missing=$((missing + 1))
    done
  done <"$WORK/elf"
  echo "  unresolved needs: $missing"
else
  echo "== readelf not found: library check skipped"
fi

echo "== normalising modes"
find "$R" -type d -exec chmod 755 {} +
find "$R" -type f -perm /111 -exec chmod 755 {} +
find "$R" -type f ! -perm /111 -exec chmod 644 {} +

after=$(mb "$R")
echo "== packing $OUT (${before} MB -> ${after} MB unpacked)"
mkdir -p "$(dirname "$OUT")"
tar -C "$R" --format=gnu --sort=name --owner=0 --group=0 --numeric-owner -cf - usr |
  xz -6e >"$OUT.tmp"
mv -f "$OUT.tmp" "$OUT"
ls -l "$OUT"
