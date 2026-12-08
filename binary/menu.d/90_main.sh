# ============================================================================
# menu.d/90_main.sh
# Main menu: the list of items and where each one goes
#
#   1  Settings .............. 11_settings.sh     (language, work folder, checks)
#   2  Boot/recovery (abr) ... 20_boot.sh
#   3  Unpack .img ........... 30_unpack_img.sh
#   4  Mount raw images ...... 31_mount.sh
#   5  Unpack .dat ........... 32_unpack_dat.sh
#   6  Unpack .br ............ 33_unpack_br.sh
#   7  Build .img ............ 40_build_img.sh
#   8  Build / convert .dat .. 41_build_dat.sh
#   9  Build / convert .br ... 42_build_br.sh
#  10  Convert sparse <> raw . 43_convert.sh
#  11  Other tools ........... 50_tools.sh (+ 51_tools_avb, 52_tools_images,
#                                            53_tools_firmware, 54_tools_vendor)
#  12  Clean work folders .... 60_clean.sh
#  13  Remove UKA ............ 61_uninstall.sh
#
# This file is sourced by `menu`; it only defines functions (nothing runs on load).
# Functions: main_menu
# ============================================================================

main_menu() {
  c_green
  MENU=("$M_menu_settings"
    "$M_menu_boot"
    "$M_menu_unpack_img"
    "$M_menu_mount"
    "$M_menu_unpack_dat"
    "$M_menu_unpack_br"
    "$M_menu_build_img"
    "$M_menu_build_dat"
    "$M_menu_build_br"
    "$M_menu_convert"
    "$M_menu_tools"
    "$M_menu_clean"
    "$M_menu_uninstall"
    "$M_menu_exit"
  )
  echo
  echo "               $M_main_title"
  printf "           $M_main_version\n" "$UKA_VERSION"
  echo "              --------------"
  echo
  echo "   $M_main_prompt"
  echo
  c_white

  select menu in "${MENU[@]}"; do
    case $REPLY in
      1)
        clear
        menu_settings
        break
        ;;
      2)
        clear
        menu_boot
        break
        ;;
      3)
        clear
        menu_unpack_img
        break
        ;;
      4)
        clear
        menu_mount
        break
        ;;
      5)
        clear
        menu_unpack_dat
        break
        ;;
      6)
        clear
        menu_unpack_br
        break
        ;;
      7)
        clear
        dir=$UKA_BIN
        cd "$UKA_WORK/UnpackerSystem"
        menu_build_img
        break
        ;;
      8)
        clear
        menu_build_dat
        break
        ;;
      9)
        clear
        menu_build_br
        break
        ;;
      10)
        clear
        menu_convert
        break
        ;;
      11)
        clear
        menu_tools
        break
        ;;
      12)
        clear
        menu_clean
        break
        ;;
      13)
        clear
        menu_uninstall
        break
        ;;
      14)
        clear
        break
        ;;
      *) echo "$M_enter_menu_digits" ;;
    esac
  done
  return
}
