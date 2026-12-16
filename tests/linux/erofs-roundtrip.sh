#!/bin/bash
# ============================================================================
# tests/linux/erofs-roundtrip.sh - the erofs flows of the real menu, on a PC
#
#   a tree (gen_tree.py)  ->  mkfs.erofs (lz4hc, and not compressed)  ->  system.img
#   menu 3 "Unpack .img"  ->  menu 7 "Build .img":
#       erofs to erofs   the image that comes out must be the image that went in, byte for byte
#                        (after simg2img: the menu builds a sparse image)
#       erofs to ext4    e2fsck and debugfs must find the tree in it
#   and the other way round: ext4 (make_ext4fs) -> menu 7 "ext4 to erofs" -> dump.erofs and
#   extract.erofs must find the tree in it.
#
# What this found: the setuid bit of etc/setuid-test (4755) came back as 0755 after the repack,
# and an image that was not compressed was repacked with -zlz4hc (extract.erofs prints it as the
# "historical default"). Both are fixed in binary/unpack_img_erofs; here they are kept fixed.
#
# usage: UKA_LX_TOOLS=/path/to/x86_64/tools tests/linux/erofs-roundtrip.sh
# ============================================================================
set -u
# shellcheck source=tests/linux/env.sh
. "$(dirname "${BASH_SOURCE[0]}")/env.sh"
lx_check make_ext4fs mke2fs tune2fs e2fsck simg2img img2simg busybox mkfs.erofs dump.erofs extract.erofs || exit 2
lx_sync

E=$UKA_LX_WORK/data/erofs
UUID=57f8f4bc-abf4-655f-bf67-946fc0f9f25b
rm -rf "$E"
mkdir -p "$E"

# the tree: no non-ASCII name and no hard link (28 entries); setuid file, capabilities, symlinks,
# an empty file, a sparse file, an empty directory are in it
NOUNI=1 NOHL=1 python3 -I "$LX_HERE/gen_tree.py" "$E/src" system 1 > /dev/null || exit 1
python3 -I "$LX_HERE/treesig.py" "$E/src/system" > "$E/src.sig"
# mkfs.erofs takes the root as "/" and the labels without the partition name
sed '1s#^system #/ #' "$E/src/system.fs_config" > "$E/src/system.fs_config.erofs"
sed 's#^/system(/\.\*)?#/(.*)?#; s#^/system/#/#' "$E/src/system.file_contexts" > "$E/src/fc_root.txt"

mk_erofs() { # OUT [mkfs.erofs options for the compression]
  local out=$1
  shift
  "$UKA_LX_TOOLS/mkfs.erofs" "$@" -T 1230768000 -U "$UUID" --mount-point=/system \
    --fs-config-file="$E/src/system.fs_config.erofs" --file-contexts="$E/src/fc_root.txt" \
    "$out" "$E/src/system" > /dev/null 2>&1
}

# built_ext4 NAME / built_erofs NAME: the menu said "created successfully" for the work folder w_NAME,
# and a tool that is not UKA's finds the source tree in system.new.img
built_ext4() {
  local out rc
  grep -q 'created successfully' "$UKA_LX_WORK/log_$1.txt" || { echo "        no 'created successfully' in the log"; return 1; }
  out=$(lx_chk_ext4 "$UKA_LX_WORK/w_$1/UnpackerSystem/system.new.img" "$E/src.sig")
  rc=$?
  printf '%s\n' "$out" | lx_indent
  return $rc
}
built_erofs() {
  local out rc
  grep -q 'created successfully' "$UKA_LX_WORK/log_$1.txt" || { echo "        no 'created successfully' in the log"; return 1; }
  out=$(lx_chk_erofs "$UKA_LX_WORK/w_$1/UnpackerSystem/system.new.img" "$E/src.sig")
  rc=$?
  printf '%s\n' "$out" | lx_indent
  return $rc
}

# erofs_to_erofs NAME: the work folder w_NAME has the unpacked image of $E/NAME.img; build it again
# (menu 7 > 1 > 6) and compare it with the source
erofs_to_erofs() {
  local n=$1 W=$UKA_LX_WORK/w_$1/UnpackerSystem
  rm -f "$W/system.new.img"
  lx_menu "$n" '7\n1\n6\n\n1\n14\n' 300 > /dev/null
  grep -q 'created successfully' "$UKA_LX_WORK/log_$n.txt" || return 1
  lx_raw "$W/system.new.img" "$UKA_LX_WORK/$n.raw" || return 1
  cmp -s "$UKA_LX_WORK/$n.raw" "$E/$n.img" || { echo "        $(cmp "$UKA_LX_WORK/$n.raw" "$E/$n.img" 2>&1 | head -1)"; return 1; }
  built_erofs "$n"
}

for variant in lz4hc plain; do
  echo "== erofs, $variant"
  case $variant in
    lz4hc) mk_erofs "$E/$variant.img" -zlz4hc -C 16384 ;;
    plain) mk_erofs "$E/$variant.img" ;;
  esac
  [ -s "$E/$variant.img" ]
  lx_ok "the source image is made" $?
  lx_fresh "$variant" "$E/$variant.img" system.img
  lx_menu "$variant" '3\n1\n1\n' 300 > /dev/null
  W=$UKA_LX_WORK/w_$variant/UnpackerSystem
  [ -d "$W/erofs/system" ] && [ -s "$W/erofs/config/system/system_fs_config" ]
  lx_ok "unpack: erofs/system and erofs/config/system/system_fs_config are there" $?

  # the setuid bit has to be in the fs_config that was written
  grep -q '^system/etc/setuid-test 0 0 4755' "$W/erofs/config/system/system_fs_config"
  lx_ok "unpack: system/etc/setuid-test is 4755 in fs_config" $?

  erofs_to_erofs "$variant"
  lx_ok "erofs to erofs: byte for byte the image that went in, tree identical" $?

  if [ "$variant" = lz4hc ]; then
    rm -f "$W/system.new.img"
    lx_menu "$variant" '7\n1\n5\n\n10\n1\n14\n' 300 > /dev/null
    built_ext4 "$variant"
    lx_ok "erofs to ext4: image is valid, tree is identical" $?
  fi
done

echo "== ext4 to erofs"
"$UKA_LX_TOOLS/make_ext4fs" -J -T 1230768000 -S "$E/src/system.file_contexts" -C "$E/src/system.fs_config" \
  -l 67108864 -a /system "$E/ext4.img" "$E/src/system" > /dev/null 2>&1 && "$UKA_LX_TOOLS/tune2fs" -U "$UUID" "$E/ext4.img" > /dev/null
[ -s "$E/ext4.img" ]
lx_ok "the ext4 source image is made" $?
lx_fresh ext4 "$E/ext4.img" system.img
lx_menu ext4 '3\n1\n1\n' 300 > /dev/null
W=$UKA_LX_WORK/w_ext4/UnpackerSystem
rm -f "$W/system.new.img"
lx_menu ext4 '7\n1\n7\n\n1\n14\n' 300 > /dev/null
built_erofs ext4
lx_ok "ext4 to erofs: image is valid, tree is identical" $?

lx_summary "erofs round trip"
