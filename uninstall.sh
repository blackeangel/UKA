#!/system/bin/sh
# Runs once when the module manager removes UKA (at the next boot), just before it
# deletes the module folder. What is in that folder needs no cleaning here: module.prop,
# this script, variant.conf, the menu link and, for a plain build, the tools and python.
# This removes what UKA keeps outside of it: its settings, its temp folder and, for a
# build with a home folder (variant.conf: home=), the tools in <home>/binary. The work
# folders with unpacked firmware belong to the user and are never deleted from here (the
# menu item "Remove UKA" asks about them first); so the home folder itself goes only if
# nothing else is left in it.
#
# variant.conf names the folders. A file that is there is the only truth: a value that is
# not one of the safe forms (/data/adb/uka* or /data/local/uka*, one level) is ignored, so
# a damaged file cannot make this script delete something that belongs to another UKA.
# Without the file the plain names are used. The rules are those of uka_variant in
# binary/menu.d/00_env.sh.

case $0 in
  */*) MODDIR=${0%/*} ;;
  *) MODDIR=. ;;
esac
# "/data"; only tests/test-installer.sh gives UKA_DATA another value
D=/data
case ${UKA_DATA:-} in
  /*) D=$UKA_DATA ;;
esac

# is_name VALUE -> 0 if VALUE is a plain name: a letter, then letters, digits . _ -
is_name() {
  case $1 in
    [A-Za-z]*) ;;
    *) return 1 ;;
  esac
  case $1 in
    *[!A-Za-z0-9._-]*) return 1 ;;
  esac
  return 0
}

# is_dir VALUE -> 0 if VALUE is /data/adb/uka* or /data/local/uka* with nothing below it
is_dir() {
  case $1 in
    /data/adb/[uU][kK][aA]* | /data/local/[uU][kK][aA]*) is_name "${1#/data/*/}" ;;
    *) return 1 ;;
  esac
}

state=/data/adb/uka
home=
tmp=
if [ -e "$MODDIR/variant.conf" ]; then
  state=
  while IFS= read -r l || [ -n "$l" ]; do
    v=${l#*=}
    case $l in
      state=*)
        # a variant may name the folder of the plain build as its own (it then shares the
        # settings); removing the variant must not remove them
        if is_dir "$v" && [ "$v" != /data/adb/uka ]; then state=$v; fi
        ;;
      home=*)
        if [ -n "$v" ] && is_dir "$v"; then home=$v; fi
        ;;
      tmp=*)
        if [ -n "$v" ] && is_name "$v"; then tmp=$v; fi
        ;;
    esac
  done <"$MODDIR/variant.conf"
fi

[ -z "$state" ] || rm -rf "$D${state#/data}"
[ -z "$tmp" ] || rm -rf "$D/local/tmp/$tmp"
if [ -n "$home" ]; then
  h=$D${home#/data}
  rm -rf "$h/binary" "$h/module.prop"
  rmdir "$h" 2>/dev/null
fi
exit 0
