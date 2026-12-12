# ============================================================================
# menu.d/33_unpack_br.sh
# Main menu item 6: unpack .new.dat.br
#
# This file is sourced by `menu`; it only defines functions (nothing runs on load).
# Functions: show_free_space_br, menu_unpack_br, unpack_br_in_custom_dir, unpack_br_in_last_dir
# ============================================================================

show_free_space_br() {
  free_space="$(busybox df -h "$PWD" | busybox tail -1 | busybox awk '{ print $(NF-2) }')"
  free_data="$(busybox df -h /data | busybox tail -1 | busybox awk '{ print $(NF-2) }')"
  printf "\033[33;1m...$M_free_in \033[0m\n" "${nb}" "$free_space"
  if [ "$free_space" != "$free_data" ]; then
    printf "\033[33;1m...$M_free_in_data \033[0m\n" "$free_data"
  fi
  return
}

menu_unpack_br() {
  echo
  echo "      $M_menu_unpack_br"
  echo
  select img in "$M_br_unpack_item" "$M_br_unpack_last" "$M_exit_main" "$M_menu_exit"; do
    case $REPLY in
      1)
        clear
        cd
        echo
        echo "...$M_cd_hint_br_list"
        unpack_br_in_custom_dir() {
          read b && $b
          if [ $(echo $?) -eq 0 ]; then
            clear
            dir_dat=$UKA_BIN
            nb=$(echo $b | busybox awk '{ print $2 }' | busybox sed 's!^/!!') && echo "$nb" >"$UKA_STATE"/last.txt
            v=$(busybox find . -maxdepth 1 -name '*.new.dat.br' -type f 2>/dev/null | busybox sed 's!./!!')

            set -- $v

            if [ ! -z "$v" ]; then
              free_space="$(busybox df -h "$PWD" | busybox tail -1 | busybox awk '{ print $(NF-2) }')"
              free_data="$(busybox df -h /data | busybox tail -1 | busybox awk '{ print $(NF-2) }')"
              echo
              printf "...$M_current_dir\n" "$nb"
              printf "...$M_free_in\n" "${nb}" "$free_space"
              if [ "$free_space" != "$free_data" ]; then
                printf "...$M_free_in_data\n" "$free_data"
              fi
              echo
              echo ".....$M_choose_file_unpack"
              echo
              select menu in $v "$M_unpack_all" "$M_exit_main" "$M_menu_exit"; do
                case $REPLY in
                  [1-9]*)
                    i="$#"
                    j="$#"
                    e="$#"
                    let i=i+1
                    let j=j+2
                    let e=e+3
                    file=$(echo "$@" | busybox cut -d' ' -f"$REPLY")
                    if [ ! -z "$file" -a "$REPLY" -lt "$i" ]; then
                      clear
                      . ${dir}/unpack_br
                      main_menu
                      return
                      break
                    elif [ "$REPLY" -eq "$i" ]; then
                      clear
                      for br in "$@"; do
                        file=/"$nb"/"$br"
                        . ${dir}/unpack_br
                        show_free_space_br
                      done
                      main_menu
                      return
                      break
                    elif [ "$REPLY" -eq "$j" ]; then
                      clear
                      main_menu
                      return
                      break
                    elif [ "$REPLY" -eq "$e" ]; then
                      clear
                      return
                      break
                    else
                      clear
                      echo
                      echo "      $M_enter_menu_digits"
                      menu_unpack_br
                      return
                      break
                    fi
                    break
                    ;;
                  *)
                    clear
                    echo
                    echo "      $M_enter_menu_digits"
                    menu_unpack_br
                    return
                    break
                    ;;
                esac
              done
            else
              echo
              printf ".....$M_br_no_images\n" "$nb"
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
            unpack_br_in_custom_dir
            return
          fi
          return
        }
        unpack_br_in_custom_dir
        break
        ;;
      2)
        clear
        unpack_br_in_last_dir() {

          v=$(busybox find . -maxdepth 1 -name '*.new.dat.br' -type f 2>/dev/null | busybox sed 's!./!!')

          set -- $v

          if [ ! -z "$v" ]; then
            free_space="$(busybox df -h "$PWD" | busybox tail -1 | busybox awk '{ print $(NF-2) }')"
            free_data="$(busybox df -h /data | busybox tail -1 | busybox awk '{ print $(NF-2) }')"
            echo
            printf "...$M_current_dir\n" "$nb"
            printf "...$M_free_in\n" "${nb}" "$free_space"
            if [ "$free_space" != "$free_data" ]; then
              printf "...$M_free_in_data\n" "$free_data"
            fi
            echo
            echo ".....$M_choose_file_unpack"
            echo
            select menu in $v "$M_unpack_all" "$M_exit_main" "$M_menu_exit"; do
              case $REPLY in
                [1-9]*)
                  i="$#"
                  j="$#"
                  e="$#"
                  let i=i+1
                  let j=j+2
                  let e=e+3
                  file=$(echo "$@" | busybox cut -d' ' -f"$REPLY")
                  if [ ! -z "$file" -a "$REPLY" -lt "$i" ]; then
                    clear
                    #nd=${UKA_WORK#/}/UnpackerSystem
                    . ${dir}/unpack_br
                    main_menu
                    return
                    break
                  elif [ "$REPLY" -eq "$i" ]; then
                    clear
                    for br in "$@"; do
                      file=/"$nb"/"$br"
                      . ${dir}/unpack_br
                      show_free_space_br
                    done
                    main_menu
                    return
                    break
                  elif [ "$REPLY" -eq "$j" ]; then
                    clear
                    main_menu
                    return
                    break
                  elif [ "$REPLY" -eq "$e" ]; then
                    clear
                    return
                    break
                  else
                    clear
                    echo
                    echo "      $M_enter_menu_digits"
                    menu_unpack_br
                    return
                    break
                  fi
                  break
                  ;;
                *)
                  clear
                  echo
                  echo "      $M_enter_menu_digits"
                  menu_unpack_br
                  return
                  break
                  ;;
              esac
            done
          else
            echo
            printf ".....$M_br_no_images\n" "$nb"
            echo
            main_menu
            return
          fi
        }

        dir_dat=$UKA_BIN
        last_dir="$(busybox cat $UKA_STATE/last.txt 2>/dev/null | busybox sed 's!^/!!')"
        if [ ! -z "$last_dir" -a -d /"$last_dir" ]; then
          nb="$last_dir"
          cd /"$nb"
          unpack_br_in_last_dir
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
        menu_unpack_br
        break
        ;;
    esac
  done
  return
}
