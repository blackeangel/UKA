# ============================================================================
# menu.d/42_build_br.sh
# Main menu item 9: build and convert to .new.dat.br
#
# This file is sourced by `menu`; it only defines functions (nothing runs on load).
# Functions: menu_build_br, pack_br_from_img_dir, pack_br_from_dat_dir
# ============================================================================

menu_build_br() {
  file_size=${dir}/pack_img_br
  check_dat="222"
  echo
  echo "      $M_menu_build_br"
  echo
  select img in "$M_bbr_img" "$M_bbr_img_ask" "$M_bbr_img_dir" "$M_bbr_img_to_br" "$M_bbr_dat_to_br" "$M_exit_main" "$M_menu_exit"; do
    case $REPLY in
      1)
        clear
        erof="0"
        set -- $erof
        choose_outdir

        pack_dat_orig_size
        break
        ;;
      2)
        clear
        erof="0"
        set -- $erof
        choose_outdir
        pack_dat_custom_size
        break
        ;;
      3)
        clear
        erof="0"
        set -- $erof
        choose_outdir
        pack_dat_auto_size
        break
        ;;
      4)
        clear
        pack_br_from_img_dir() {
          echo
          echo "..$M_cd_hint_img_file"
          read b && $b
          if [ $(echo $?) -eq 0 ]; then
            clear
            dir_dat=$UKA_BIN
            nd=$(echo $b | busybox awk '{ print $2 }')
            v=$(for sparse in $(busybox find . -maxdepth 1 -name '*.img' -type f 2>/dev/null); do
              sdat_image_kind "$sparse" >/dev/null && echo "$sparse"
            done | busybox sort -f)

            set -- $v

            if [ ! -z "$v" ]; then
              echo
              echo ".....$M_choose_file_convert"
              echo
              select menu in $v "$M_exit_main"; do
                case $REPLY in
                  [1-9]*)
                    i="$#"
                    let i=i+1
                    file=$(echo "$@" | busybox cut -d' ' -f"$REPLY")
                    if [ ! -z "$file" -a "$REPLY" -lt "$i" ]; then
                      clear
                      br_check="true"
                      . ${dir_dat}/konvert_img_dat
                      main_menu
                      return
                      break
                    elif [ "$REPLY" == "$i" ]; then
                      clear
                      main_menu
                      return
                      break
                    else
                      clear
                      echo
                      echo "      $M_enter_menu_digits"
                      pack_br_from_img_dir
                      return
                      break
                    fi
                    break
                    ;;
                  *)
                    clear
                    echo
                    echo "      $M_enter_menu_digits"
                    pack_br_from_img_dir
                    return
                    break
                    ;;
                esac
              done
            else
              echo
              printf ".....$M_convert_no_img\n" "$nd"
              echo
              main_menu
              return
            fi
            echo
          else
            echo
            echo ".....$M_err_cd"
            echo
            echo ".....$M_err_dir_retype"
            echo
            pack_br_from_img_dir
            return
          fi
          return
        }
        pack_br_from_img_dir
        break
        ;;

      5)
        clear
        pack_br_from_dat_dir() {

          echo
          echo "..$M_cd_hint_dat_file"
          read b && $b
          if [ $(echo $?) -eq 0 ]; then
            clear
            dir_dat=$UKA_BIN
            nd=$(echo $b | busybox awk '{ print $2 }')
            v=$(busybox find . -maxdepth 1 -name '*.new.dat' -type f 2>/dev/null | busybox sed 's!./!!')

            set -- $v

            if [ ! -z "$v" ]; then
              echo
              echo ".....$M_choose_file_convert"
              echo
              select menu in $v "$M_exit_main"; do
                case $REPLY in
                  [1-9]*)
                    i="$#"
                    let i=i+1
                    file=$(echo "$@" | busybox cut -d' ' -f"$REPLY")
                    if [ ! -z "$file" -a "$REPLY" -lt "$i" ]; then
                      clear
                      . ${dir_dat}/konvert_dat_br
                      main_menu
                      return
                      break
                    elif [ "$REPLY" == "$i" ]; then
                      clear
                      main_menu
                      return
                      break
                    else
                      clear
                      echo
                      echo "      $M_enter_menu_digits"
                      pack_br_from_dat_dir
                      return
                      break
                    fi
                    break
                    ;;
                  *)
                    clear
                    echo
                    echo "      $M_enter_menu_digits"
                    pack_br_from_dat_dir
                    return
                    break
                    ;;
                esac
              done
            else
              echo
              printf ".....$M_convert_no_dat\n" "$nd"
              echo
              main_menu
              return
            fi
            echo
          else
            echo
            echo ".....$M_err_cd"
            echo
            echo ".....$M_err_dir_retype"
            echo
            pack_br_from_dat_dir
            return
          fi
          return
        }
        pack_br_from_dat_dir
        break
        ;;
      6)
        clear
        main_menu
        break
        ;;
      7)
        clear
        break
        ;;
      *) echo "$M_bbr_bad_choice" ;;
    esac
  done
  return
}
