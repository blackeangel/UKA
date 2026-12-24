# ============================================================================
# menu.d/34_sdat.sh
# Helpers for .new.dat / .new.dat.br (Android block OTA) on top of sdat-tools
#
# This file is sourced by `menu`; it only defines functions (nothing runs on load).
# Used by unpack_dat, unpack_br, pack_img_dat, pack_img_br, konvert_img_dat.
#
# sdat-tools and brotli are functions of bin_utils (blackeangel/utils): one static binary
# instead of two more that each carry their own brotli, one of them dynamic. A bin_utils without
# them (an older build) answers "Wrong function name is specified!", and then the separate
# binaries sdat-tools and brotli do the job. Both take the same arguments either way:
#   sdat_tools sdat2img -f -t LIST -o OUT.img  IN.new.dat[.br]    (.br is detected by name)
#   sdat_tools img2sdat -f --format=N [--brotli=L] -o DIR  RAW.img
#   sdat_brotli -L -f FILE                                         (FILE.br, FILE is kept)
# img2sdat wants a RAW image whose size is a multiple of 4096 and writes
#   <name>.new.dat[.br]  <name>.transfer.list  <name>.patch.dat   into DIR,
# where <name> is the image file name up to its first dot. A sparse image therefore goes
# through simg2img first (sdat_convert_image does it). sdat_brotli is for konvert_dat_br only
# (recompress an existing .new.dat into .new.dat.br): sdat-tools has no such mode.
#
# Functions: sdat_in_bin_utils, sdat_tools, sdat_brotli, sdat_prop, sdat_api_version,
#            sdat_detect_version, sdat_ask_version, sdat_ask_brotli, sdat_image_kind,
#            sdat_raw_stats, sdat_show_sizes, sdat_to_img, sdat_convert_image
# ============================================================================

# sdat_in_bin_utils -> succeeds if bin_utils has sdat-tools and brotli. The probe (--version)
# changes nothing; its answer is kept for the rest of the session.
sdat_in_bin_utils() {
  if [ -z "${sdat_native:-}" ]; then
    if "$UKA_BIN"/bin_utils sdat-tools --version > /dev/null 2>&1; then
      sdat_native=1
    else
      sdat_native=0
    fi
  fi
  [ "$sdat_native" = 1 ]
}

# sdat_tools sdat2img|img2sdat ARGS...
sdat_tools() {
  if sdat_in_bin_utils; then
    "$UKA_BIN"/bin_utils sdat-tools "$@"
  else
    sdat-tools "$@"
  fi
}

# sdat_brotli ARGS... (those of the brotli program)
sdat_brotli() {
  if sdat_in_bin_utils; then
    "$UKA_BIN"/bin_utils brotli "$@"
  else
    brotli "$@"
  fi
}

# sdat_prop KEY FOLDER -> prints KEY's value from FOLDER/build.prop, else from
# FOLDER/system/build.prop (system-as-root layout); returns 1 if it is nowhere
sdat_prop() {
  for _sp_f in "$2/build.prop" "$2/system/build.prop"; do
    [ -r "$_sp_f" ] || continue
    _sp_v=$(busybox sed -n "s/^$1=//p" "$_sp_f" | busybox tr -d '\r' | busybox head -1)
    if [ -n "$_sp_v" ]; then
      printf '%s\n' "$_sp_v"
      return 0
    fi
  done
  return 1
}

# sdat_api_version API_LEVEL -> prints the transfer list format for that Android
# API level (21 -> 1, 22 -> 2, 23 -> 3, 24 and newer -> 4); returns 1 if unknown
sdat_api_version() {
  case $1 in
    '' | *[!0-9]*) return 1 ;;
  esac
  if [ "$1" -ge 24 ]; then
    echo 4
  elif [ "$1" -ge 21 ]; then
    echo $(($1 - 20))
  else
    return 1
  fi
}

# sdat_detect_version FOLDER -> sets dat_ver (1..4) from ro.build.version.sdk of the
# unpacked system in FOLDER; asks the user when that cannot be found
sdat_detect_version() {
  dat_ver=
  if _sd_g=$(sdat_prop ro.build.version.sdk "$1"); then
    dat_ver=$(sdat_api_version "$_sd_g")
    if [ -n "$dat_ver" ]; then
      printf ".....$M_dat_api_found\n" "$_sd_g" "$(sdat_prop ro.build.version.release "$1")"
      return 0
    fi
    printf ".....$M_dat_sdk_unknown\n" "$_sd_g"
  else
    echo ".....$M_dat_no_sdk"
  fi
  sdat_ask_version
}

# sdat_ask_version -> sets dat_ver (1..4); Enter or end of input = 4
sdat_ask_version() {
  dat_ver=4
  echo
  echo ".....$M_dat_ask_version"
  echo
  echo "   1) Android 5.0   (Lollipop)"
  echo "   2) Android 5.1   (Lollipop)"
  echo "   3) Android 6.0   (Marshmallow)"
  echo "   4) Android 7.0+  (Nougat and newer)"
  echo
  while :; do
    printf '%s' "[4] => "
    read -r _sv_r || break
    case $_sv_r in
      '') break ;;
      1 | 2 | 3 | 4)
        dat_ver=$_sv_r
        break
        ;;
      *) echo ".....$M_dat_version_bad" ;;
    esac
  done
  return 0
}

# sdat_ask_brotli -> sets br_level (0..7); Enter or text = 0
sdat_ask_brotli() {
  br_level=0
  echo
  echo ".....$M_br_ask_level"
  while :; do
    read -r _sb_n || break
    case $_sb_n in
      '' | *[!0-9]*)
        echo ".....$M_br_level_default"
        break
        ;;
    esac
    if [ "$_sb_n" -le 7 ]; then
      br_level=$((_sb_n + 0))
      break
    fi
    echo ".....$M_br_level_range"
  done
  return 0
}

# sdat_image_kind FILE -> prints sparse | ext4 | erofs | super (what UKA can turn
# into .dat); returns 1 for anything else. Offsets: ext4 magic 53ef at 0x438, erofs
# magic e2e1f5e0 at 0x400, the LP (super) metadata header "0PLA" near the start.
sdat_image_kind() {
  [ -f "$1" ] || return 1
  if [ "$(xxd -p -l 4 "$1" 2>/dev/null)" = 3aff26ed ]; then
    echo sparse
  elif [ "$(xxd -p -s 0x438 -l 2 "$1" 2>/dev/null)" = 53ef ]; then
    echo ext4
  elif [ "$(xxd -p -s 0x400 -l 4 "$1" 2>/dev/null)" = e2e1f5e0 ]; then
    echo erofs
  elif busybox hexdump -C -n 20000 "$1" 2>/dev/null | busybox grep -q '30 50 4c 41'; then
    echo super
  else
    return 1
  fi
}

# sdat_raw_stats RAW -> sets size_out (bytes) and size_free (MB of free space inside an
# ext4 image; empty when the image is not ext4 or tune2fs cannot read it)
sdat_raw_stats() {
  size_out=$(busybox stat -c %s "$1")
  size_free=$(tune2fs -l "$1" 2>/dev/null |
    busybox awk '/^Block size:/ { b = $3 } /^Free blocks:/ { f = $3 } END { if (b && f) print int(f * b / 1048576) }')
}

# sdat_show_sizes -> prints size_out / size_free (set by sdat_raw_stats) in yellow
sdat_show_sizes() {
  c_yellow
  [ -n "$size_out" ] && printf ".....$M_dat_size_raw\n" "$size_out"
  if [ -n "$size_free" ]; then
    printf ".....$M_dat_size_free\n" "$size_free"
  else
    echo ".....$M_dat_size_free_unknown"
  fi
  c_reset
}

# sdat_to_img IN.new.dat[.br] LIST OUT.img -> raw image; no half-written file is left
sdat_to_img() {
  if sdat_tools sdat2img -f -t "$2" -o "$3" "$1"; then
    return 0
  fi
  rm -f "$3"
  return 1
}

# sdat_convert_image IMG DEST [BROTLI_LEVEL] -> DEST.new.dat[.br] DEST.transfer.list DEST.patch.dat
#   IMG    sparse or raw image (a sparse one is unpacked to a temporary raw image first)
#   DEST   path of the result without the extension, e.g. /sdcard/out/system
#   level  given -> DEST.new.dat.br (compressed by img2sdat itself); empty -> DEST.new.dat
# The transfer list format is $dat_ver (default 4). Also sets size_out / size_free
# (sdat_raw_stats). All work happens in a private folder next to DEST and the finished
# files are moved out at the end, so a failure leaves nothing half-done behind.
sdat_convert_image() {
  case $2 in
    */*) _sc_dir=${2%/*} ;;
    *) _sc_dir=. ;;
  esac
  _sc_t="$_sc_dir/.sdat.$$"
  rm -rf "$_sc_t"
  mkdir -p "$_sc_t" || return 1

  _sc_raw=$1
  if [ "$(xxd -p -l 4 "$1" 2>/dev/null)" = 3aff26ed ]; then
    echo ".....$M_dat_sparse_to_raw"
    if ! simg2img "$1" "$_sc_t/raw.img"; then
      echo ".....$M_dat_sparse_fail"
      rm -rf "$_sc_t"
      return 1
    fi
    _sc_raw="$_sc_t/raw.img"
  fi
  sdat_raw_stats "$_sc_raw"

  if [ -n "$3" ]; then
    sdat_tools img2sdat -f --format="${dat_ver:-4}" --brotli="$3" -o "$_sc_t" "$_sc_raw"
  else
    sdat_tools img2sdat -f --format="${dat_ver:-4}" -o "$_sc_t" "$_sc_raw"
  fi
  _sc_rc=$?

  # img2sdat names its files after the input; find out how instead of guessing
  if [ "$_sc_rc" -eq 0 ]; then
    _sc_p=
    for _sc_f in "$_sc_t"/*.transfer.list; do
      [ -f "$_sc_f" ] && _sc_p=${_sc_f%.transfer.list}
    done
    [ -n "$_sc_p" ] || _sc_rc=1
  fi
  if [ "$_sc_rc" -eq 0 ]; then
    for _sc_e in new.dat new.dat.br transfer.list patch.dat; do
      if [ -e "$_sc_p.$_sc_e" ]; then
        busybox mv -f "$_sc_p.$_sc_e" "$2.$_sc_e" || _sc_rc=1
      fi
    done
  fi
  rm -rf "$_sc_t"
  return "$_sc_rc"
}
