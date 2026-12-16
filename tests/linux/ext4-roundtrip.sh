#!/bin/bash
# ============================================================================
# tests/linux/ext4-roundtrip.sh - the ext4 flows of the real menu, on a PC
#
#   a tree (gen_tree.py)  ->  make_ext4fs  ->  system.img
#   menu 3 "Unpack .img"  ->  menu 7 "Build .img": sparse, raw, e2fsdroid
#   the image that comes out is read by e2fsck and debugfs and must hold the tree that went in.
#
# Second run with a file name that is not ASCII (etc/uni-éü.txt): make_ext4fs takes it, the
# e2fsdroid of UKL does not ("Non-ASCII characters found" in file_contexts). A build that fails
# must say so and must not leave a half written system.new.img in the folder.
#
# usage: UKA_LX_TOOLS=/path/to/x86_64/tools tests/linux/ext4-roundtrip.sh
# ============================================================================
set -u
# shellcheck source=tests/linux/env.sh
. "$(dirname "${BASH_SOURCE[0]}")/env.sh"
lx_check make_ext4fs e2fsdroid mke2fs tune2fs e2fsck simg2img img2simg busybox || exit 2
lx_sync

D=$UKA_LX_WORK/data/ext4
UUID=57f8f4bc-abf4-655f-bf67-946fc0f9f25b
rm -rf "$D"
mkdir -p "$D"

# make_source NAME [VAR=value for gen_tree.py ...]  ->  $D/NAME/system.img and $D/NAME/src.sig
make_source() {
  local n=$1
  shift
  mkdir -p "$D/$n"
  env "$@" python3 -I "$LX_HERE/gen_tree.py" "$D/$n/src" system 1 > /dev/null || return 1
  "$UKA_LX_TOOLS/make_ext4fs" -J -T 1230768000 -S "$D/$n/src/system.file_contexts" \
    -C "$D/$n/src/system.fs_config" -l 67108864 -a /system "$D/$n/system.img" "$D/$n/src/system" > /dev/null 2>&1 || return 1
  "$UKA_LX_TOOLS/tune2fs" -U "$UUID" "$D/$n/system.img" > /dev/null || return 1
  python3 -I "$LX_HERE/treesig.py" "$D/$n/src/system" > "$D/$n/src.sig"
}

# run_flow NAME MENU_INPUT: build in the work folder of NAME, check the image against its tree.
# Returns 3 if the menu said that the build failed, 4 if it did not say that it worked
run_flow() {
  local n=$1 inp=$2 W=$UKA_LX_WORK/w_$1/UnpackerSystem
  rm -f "$W/system.new.img"
  lx_menu "$n" "$inp" 300 > /dev/null
  if grep -q 'the build failed' "$UKA_LX_WORK/log_$n.txt"; then
    return 3
  fi
  grep -q 'created successfully' "$UKA_LX_WORK/log_$n.txt" || return 4
  lx_chk_ext4 "$W/system.new.img" "$D/$n/src.sig" > "$UKA_LX_WORK/chk_$n.txt" 2>&1
  local rc=$?
  lx_indent < "$UKA_LX_WORK/chk_$n.txt"
  return $rc
}

# --- 1. ASCII names: the three builds must work --------------------------------------------
echo "== names are ASCII"
make_source ascii NOUNI=1 || { echo "FAIL  the source image could not be made"; exit 1; }
lx_fresh ascii "$D/ascii/system.img" system.img
lx_menu ascii '3\n1\n1\n' 300 > /dev/null
W=$UKA_LX_WORK/w_ascii/UnpackerSystem
[ -s "$W/config/system/system_fs_config" ] && [ -d "$W/system" ]
lx_ok "unpack: system/ and config/system/system_fs_config are there" $?

run_flow ascii '7\n1\n1\n\n1\n14\n'
lx_ok "build sparse with the original size: image is valid, tree is identical" $?
run_flow ascii '7\n2\n1\n\n1\n14\n'
lx_ok "build raw with the original size: image is valid, tree is identical" $?
run_flow ascii '7\n1\n4\n\n1\n14\n'
lx_ok "build with e2fsdroid (read-only, shared_blocks): image is valid, tree is identical" $?

# --- 2. a name that is not ASCII ------------------------------------------------------------
echo "== a name that is not ASCII"
make_source uni || { echo "FAIL  the source image could not be made"; exit 1; }
lx_fresh uni "$D/uni/system.img" system.img
lx_menu uni '3\n1\n1\n' 300 > /dev/null
run_flow uni '7\n1\n1\n\n1\n14\n'
lx_ok "build sparse: image is valid, tree is identical" $?

W=$UKA_LX_WORK/w_uni/UnpackerSystem
run_flow uni '7\n1\n4\n\n1\n14\n'
rc=$?
if [ "$rc" -eq 3 ]; then
  # failed: the message is shown and no image is left behind
  [ ! -e "$W/system.new.img" ]
  lx_ok "e2fsdroid failed on the name: 'the build failed', and no system.new.img is left" $?
else
  lx_ok "e2fsdroid took the name: image is valid, tree is identical" $rc
fi

lx_summary "ext4 round trip"
