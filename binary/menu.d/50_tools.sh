# ============================================================================
# menu.d/50_tools.sh
# Main menu item 11: other tools (the sub-menu itself)
#
# This file is sourced by `menu`; it only defines functions (nothing runs on load).
# Functions: menu_tools
# ============================================================================

menu_tools() {
  echo
  echo "      $M_menu_tools"
  echo

  select img in "$M_ot_avb" "$M_ot_sin" "$M_ot_lz4" "$M_ot_qfil" "$M_ot_super_split" "$M_ot_payload" "$M_ot_update_app" "$M_ot_memblock" "$M_ot_ozip" "$M_ot_tar_md5" "$M_ot_fw_img" "$M_ot_fw_ofp" "$M_ot_fw_pac" "$M_exit_main" "$M_menu_exit"; do
    case $REPLY in
      1)
        clear
        menu_avb
        break
        ;;

      2)
        clear

        menu_sin_convert
        break
        ;;

      3)
        clear
        echo
        echo "      $M_lz4_title"
        echo
        select img in "$M_lz4_extract" "$M_lz4_compress" "$M_exit_main" "$M_menu_exit"; do
          case $REPLY in
            1)
              clear

              menu_decompress
              break
              ;;
            2)
              clear

              menu_compress
              break
              ;;
            3)
              clear
              main_menu
              break
              ;;
            4)
              clear
              break
              ;;
          esac
        done
        break
        ;;
      4)
        clear

        menu_qfil_merge
        break
        ;;
      5)
        clear

        menu_split_super
        break
        ;;
      6)
        clear
        menu_payload_extract
        break
        ;;

      7)
        clear
        menu_update_app
        break
        ;;
      8)
        clear
        . $UKA_BIN/mmm
        return
        main_menu
        return
        break
        ;;
      9)
        clear
        menu_ozip
        break
        ;;
      10)
        clear

        menu_md5
        break
        ;;
      11)
        clear

        menu_rok
        break
        main_menu
        break
        ;;

      12)
        clear

        menu_ofp
        break
        main_menu
        break
        ;;
      13)
        clear

        menu_pac
        break
        main_menu
        break
        ;;
      14)
        clear
        main_menu
        break
        ;;
      15)
        clear
        break
        ;;
      *) echo "$M_ot_bad_choice" ;;
    esac
  done
  return
}
