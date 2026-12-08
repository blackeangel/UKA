# ============================================================================
# menu.d/20_boot.sh
# Main menu item 2: boot / recovery / vendor_boot / init_boot / dtbo / vbmeta ... images
#
# Unpacking and packing is done by `abr` (Android Boot Repacker, one static binary).
# It finds out by itself what the image is, unpacks kernel, ramdisk (as a folder you
# can edit), dtb (as .dts), keeps AVB footers and signs again with keys/avb_key.pem
# when the unpacked folder has one. Nothing else is needed (the old AIK-mobile is gone).
#
# Work folder: $UKA_WORK/UnpackerBoot
#   boot.img            you put the image here
#   boot/               `abr unpack` writes it (manifest.txt, kernel, ramdisk/, ...)
#   boot_new.img        `abr pack` writes it
#
# Two helpers that never depended on AIK live here too:
#   boot_patch_dtb_avb  removes ",avb" from the fstab of the device tree (bootpatch)
#   boot_patch_kernel   Magisk patch for 32-bit / system-as-root kernels (bin_system/main.py)
#
# This file is sourced by `menu`; it only defines functions (nothing runs on load).
# Functions: boot_pick_image, boot_pick_folder, boot_unpack, boot_pack, boot_info,
#            boot_patch_dtb_avb, boot_patch_kernel, menu_boot
# ============================================================================

# boot_pick_image -> asks for an image of $boot_dir, sets $file
boot_pick_image() {
  cd "$boot_dir" || return 1
  _bp_list=$(busybox find . -maxdepth 1 -type f \( -name '*.img' -o -name '*.sin' -o -name '*.elf' -o -name '*.bin' -o -name '*.win' -o -name '*.lz4' -o -name '*.PARTITION' -o -name '*.itb' -o -name '*.fit' \) | busybox sed 's!^\./!!' | busybox sort -f)
  if [ -z "$_bp_list" ]; then
    echo
    printf "$M_boot_no_images\n" "$boot_dir"
    echo
    return 1
  fi
  # shellcheck disable=SC2086  # names without spaces; one word per file
  set -- $_bp_list
  uka_pick "$M_boot_choose_image" "$@" || return 1
  file=$UKA_PICK
  return 0
}

# boot_pick_folder -> asks for an unpacked folder (has manifest.txt), sets $file
boot_pick_folder() {
  cd "$boot_dir" || return 1
  _bf_list=
  for _bf_d in */; do
    [ -f "${_bf_d}manifest.txt" ] && _bf_list="$_bf_list ${_bf_d%/}"
  done
  if [ -z "$_bf_list" ]; then
    echo
    printf "$M_boot_no_folders\n" "$boot_dir"
    echo
    return 1
  fi
  # shellcheck disable=SC2086
  set -- $_bf_list
  uka_pick "$M_boot_choose_folder" "$@" || return 1
  file=$UKA_PICK
  return 0
}

boot_unpack() {
  boot_pick_image || return 1
  case $file in
    *.lz4)
      lz4 -df "$file" || return 1
      file=${file%.lz4}
      ;;
  esac
  _bu_out="$boot_dir/${file%.*}"
  clear
  echo
  if abr unpack -i "$boot_dir/$file" -o "$_bu_out"; then
    echo
    printf "$M_boot_unpack_done\n" "$_bu_out"
  else
    echo
    printf "$M_boot_unpack_fail\n" "$file"
  fi
  echo
}

boot_pack() {
  boot_pick_folder || return 1
  _bk_out="$boot_dir/${file}_new.img"
  clear
  echo
  if abr pack -i "$boot_dir/$file" -o "$_bk_out"; then
    echo
    printf "$M_boot_pack_done\n" "$_bk_out"
  else
    echo
    printf "$M_boot_pack_fail\n" "$file"
  fi
  echo
}

boot_info() {
  boot_pick_image || return 1
  clear
  echo
  abr info -i "$boot_dir/$file"
  echo
}

# boot_patch_dtb_avb IMAGE -> boot_noavb.img without ",avb" in the device-tree fstab
boot_patch_dtb_avb() {
  cd "$boot_dir" || return 1
  busybox rm -rf path
  mkdir path && cd path || return 1
  if bootpatch unpack "../$1" 2>../path_dtb.txt; then
    echo >>../path_dtb.txt
    clear
    for _pd_f in $(busybox find . -maxdepth 1 -name "*dtb"); do
      echo
      printf "$M_boot_patch_search\n" "${_pd_f#./}"
      "$UKA_BIN/bootpatch" dtb "$_pd_f" patch >>../path_dtb.txt 2>&1
    done
    if busybox grep -q ".*,avb" ../path_dtb.txt; then
      echo >>../path_dtb.txt
      bootpatch repack "../$1" 2>>../path_dtb.txt && busybox cp new-boot.img ../boot_noavb.img
      echo
      printf "$M_boot_patch_done\n" "$boot_dir/boot_noavb.img"
      echo
    else
      echo
      echo "$M_boot_patch_none"
      echo
    fi
  else
    echo
    echo "$M_boot_patch_unpack_fail"
    echo
  fi
  cd "$boot_dir" && busybox rm -rf path
}

# boot_patch_kernel IMAGE -> <name>_path.img with the Magisk kernel patch
boot_patch_kernel() {
  cd "$boot_dir" || return 1
  _pk_new="${1%.img}_path.img"
  busybox cp -f "$1" "$_pk_new"
  echo
  if python31 "$UKA_BIN/bin_system/main.py" "$_pk_new" 2>ker.txt; then
    echo
    printf "$M_boot_kpatch_done\n" "$1" "$_pk_new"
    echo
  else
    echo
    busybox grep "Exception:" ker.txt
    busybox rm -f "$_pk_new"
    echo
  fi
  busybox rm -f ker.txt
}

menu_boot() {
  boot_dir=$UKA_WORK/UnpackerBoot
  mkdir -p "$boot_dir" 2>/dev/null
  if [ ! -x "$UKA_BIN/abr" ]; then
    echo
    printf "$M_boot_abr_missing\n" "$UKA_BIN/abr"
    echo
    main_menu
    return
  fi
  echo
  echo "         $M_boot_title"
  echo
  printf "    $M_boot_hint\n" "$boot_dir"
  echo
  select _mb_item in "$M_boot_unpack" "$M_boot_pack" "$M_boot_info" "$M_boot_noverity" "$M_boot_kpatch" "$M_back_main"; do
    case $REPLY in
      1)
        clear
        boot_unpack
        menu_boot
        return
        ;;
      2)
        clear
        boot_pack
        menu_boot
        return
        ;;
      3)
        clear
        boot_info
        menu_boot
        return
        ;;
      4)
        clear
        boot_pick_image && boot_patch_dtb_avb "$file"
        menu_boot
        return
        ;;
      5)
        clear
        boot_pick_image && boot_patch_kernel "$file"
        menu_boot
        return
        ;;
      6)
        clear
        main_menu
        return
        ;;
      *)
        clear
        echo
        echo "      $M_enter_menu_digits"
        menu_boot
        return
        ;;
    esac
  done
  return
}
