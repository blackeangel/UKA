# ============================================================================
# menu.d/32_unpack_dat.sh
# Main menu item 5: unpack .new.dat
#
# This file is sourced by `menu`; it only defines functions (nothing runs on load).
# Functions: menu_unpack_dat, unpack_dat_in_custom_dir, unpack_dat_in_last_dir
# ============================================================================

menu_unpack_dat() {
  echo
  echo "      $M_menu_unpack_dat"
  echo
  select img in "$M_dat_unpack_item" "$M_dat_unpack_last" "$M_exit_main" "$M_menu_exit"; do
    case $REPLY in
      1)
        clear
        cd
        echo
        echo "..$M_cd_hint_dat_list"
        unpack_dat_in_custom_dir() {
          read b && $b
          if [ $(echo $?) -eq 0 ]; then
            clear
            dir_dat=$UKA_BIN
            ndd=$(echo $b | busybox awk '{ print $2 }' | busybox sed 's!^/!!') && echo "$ndd" >"$UKA_STATE"/last.txt
            v=$(busybox find . -maxdepth 1 -name '*.new.dat' 2>/dev/null | busybox sed 's!./!!')

            set -- $v

            if [ ! -z "$v" ]; then
              free_space="$(busybox df -h "$PWD" | busybox tail -1 | busybox awk '{ print $(NF-2) }')"
              free_data="$(busybox df -h /data | busybox tail -1 | busybox awk '{ print $(NF-2) }')"
              echo
              printf "...$M_current_dir\n" "$ndd"
              printf "...$M_free_in\n" "${ndd}" "$free_space"
              if [ "$free_space" != "$free_data" ]; then
                printf "...$M_free_in_data\n" "$free_data"
              fi
              echo
              echo ".....$M_choose_file_unpack"
              echo
              select menu in $v "$M_exit_main" "$M_menu_exit"; do
                case $REPLY in
                  [1-9]*)
                    i="$#"
                    j="$#"
                    let i=i+1
                    let j=j+2
                    file=$(echo "$@" | busybox cut -d' ' -f"$REPLY")
                    if [ ! -z "$file" -a "$REPLY" -lt "$i" ]; then
                      clear
                      #nd=${UKA_WORK#/}/UnpackerSystem
                      . ${dir}/unpack_dat
                      main_menu
                      return
                      break
                    elif [ "$REPLY" -eq "$i" ]; then
                      clear
                      main_menu
                      return
                      break
                    elif [ "$REPLY" -eq "$j" ]; then
                      clear
                      return
                      break
                    else
                      clear
                      echo
                      echo "      $M_enter_menu_digits"
                      menu_unpack_dat
                      return
                      break
                    fi
                    break
                    ;;
                  *)
                    clear
                    echo
                    echo "      $M_enter_menu_digits"
                    menu_unpack_dat
                    return
                    break
                    ;;
                esac
              done
            else
              echo
              printf ".....$M_dat_no_images\n" "$ndd"
              echo
              main_menu
              return
            fi
            echo
          else
            echo
            echo ".....$M_err_cd"
            echo
            echo "$M_err_dir_retype"
            echo
            unpack_dat_in_custom_dir
            return
          fi
          return
        }
        unpack_dat_in_custom_dir
        break
        ;;
      2)
        clear
        unpack_dat_in_last_dir() {
          v=$(busybox find . -maxdepth 1 -name '*.new.dat' 2>/dev/null | busybox sed 's!./!!')

          set -- $v

          if [ ! -z "$v" ]; then
            free_space="$(busybox df -h "$PWD" | busybox tail -1 | busybox awk '{ print $(NF-2) }')"
            free_data="$(busybox df -h /data | busybox tail -1 | busybox awk '{ print $(NF-2) }')"
            echo
            printf "...$M_current_dir\n" "$ndd"
            printf "...$M_free_in\n" "${ndd}" "$free_space"
            if [ "$free_space" != "$free_data" ]; then
              printf "...$M_free_in_data\n" "$free_data"
            fi
            echo
            echo ".....$M_choose_file_unpack"
            echo
            select menu in $v "$M_exit_main" "$M_menu_exit"; do
              case $REPLY in
                [1-9]*)
                  i="$#"
                  j="$#"
                  let i=i+1
                  let j=j+2
                  file=$(echo "$@" | busybox cut -d' ' -f"$REPLY")
                  if [ ! -z "$file" -a "$REPLY" -lt "$i" ]; then
                    clear
                    #nd=${UKA_WORK#/}/UnpackerSystem
                    . ${dir}/unpack_dat
                    main_menu
                    return
                    break
                  elif [ "$REPLY" -eq "$i" ]; then
                    clear
                    main_menu
                    return
                    break
                  elif [ "$REPLY" -eq "$j" ]; then
                    clear
                    return
                    break
                  else
                    clear
                    echo
                    echo "      $M_enter_menu_digits"
                    menu_unpack_dat
                    return
                    break
                  fi
                  break
                  ;;
                *)
                  clear
                  echo
                  echo "      $M_enter_menu_digits"
                  menu_unpack_dat
                  return
                  break
                  ;;
              esac
            done
          else
            echo
            printf ".....$M_dat_no_images\n" "$ndd"
            echo
            main_menu
            return
          fi
          return
        }

        dir_dat=$UKA_BIN
        last_dir="$(busybox cat $UKA_STATE/last.txt 2>/dev/null | busybox sed 's!^/!!')"
        if [ ! -z "$last_dir" -a -d /"$last_dir" ]; then
          ndd="$last_dir"
          cd /"$ndd"
          unpack_dat_in_last_dir
          return
        else
          echo
          echo ".....$M_last_used_dir_unknown"
          echo
          main_menu
        fi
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
      *)
        clear
        echo
        echo ".....$M_enter_this_item_digit"
        menu_unpack_dat
        break
        ;;
    esac
  done
  return
}
