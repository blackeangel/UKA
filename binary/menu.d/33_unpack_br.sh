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
  echo -e "\033[33;1m...В /${nb} свободно: $free_space \033[0m"
  if [ "$free_space" != "$free_data" ]; then
    echo -e "\033[33;1m...В /data свободно: $free_data \033[0m"
  fi
  return
}

menu_unpack_br() {
  echo
  echo "      Меню: Распаковка .br"
  echo
  select img in "Распаковать .br" "Распаковка .br из последней использованной папки" "Выход в главное меню" "Завершение работы"; do
    case $REPLY in
      1)
        clear
        cd
        echo
        echo "...Перейдите в папку где находятся файлы: \".br\" и \".transfer.list\", например: cd /sdcard"
        unpack_br_in_custom_dir() {
          read b && $b
          if [ $(echo $?) -eq 0 ]; then
            clear
            dir_dat=/data/local/binary
            nb=$(echo $b | busybox awk '{ print $2 }' | busybox sed 's!^/!!') && echo "$nb" >"$dir_dat"/last.txt
            v=$(busybox find . -maxdepth 1 -name '*.new.dat.br' -type f 2>/dev/null | busybox sed 's!./!!')

            set -- $v

            if [ ! -z "$v" ]; then
              free_space="$(busybox df -h "$PWD" | busybox tail -1 | busybox awk '{ print $(NF-2) }')"
              free_data="$(busybox df -h /data | busybox tail -1 | busybox awk '{ print $(NF-2) }')"
              echo
              echo "...Находимся в папке: /$nb"
              echo "...В /${nb} свободно: $free_space"
              if [ "$free_space" != "$free_data" ]; then
                echo "...В /data свободно: $free_data"
              fi
              echo
              echo ".....Выберите файл для распаковки:"
              echo
              select menu in $v "Распаковать все образы" "Выход в главное меню" "Завершение работы"; do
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
                      echo "      Вводите цифры, соответствующие меню."
                      menu_unpack_br
                      return
                      break
                    fi
                    break
                    ;;
                  *)
                    clear
                    echo
                    echo "      Вводите цифры, соответствующие меню."
                    menu_unpack_br
                    return
                    break
                    ;;
                esac
              done
            else
              echo
              echo ....."В папке \"/$nb\" нет образов \".br\" для распаковки."
              echo
              main_menu
              return
            fi
            echo
          else
            echo
            echo .....error: Ошибка перехода в директорию!
            echo
            echo Введите директорию правильно!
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
            echo "...Находимся в папке: /$nb"
            echo "...В /${nb} свободно: $free_space"
            if [ "$free_space" != "$free_data" ]; then
              echo "...В /data свободно: $free_data"
            fi
            echo
            echo ".....Выберите файл для распаковки:"
            echo
            select menu in $v "Распаковать все образы" "Выход в главное меню" "Завершение работы"; do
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
                    #nd=data/local/UnpackerSystem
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
                    echo "      Вводите цифры, соответствующие меню."
                    menu_unpack_br
                    return
                    break
                  fi
                  break
                  ;;
                *)
                  clear
                  echo
                  echo "      Вводите цифры, соответствующие меню."
                  menu_unpack_br
                  return
                  break
                  ;;
              esac
            done
          else
            echo
            echo ....."В папке \"/$nb\" нет образов \".br\" для распаковки."
            echo
            main_menu
            return
          fi
        }

        dir_dat=/data/local/binary
        last_dir="$(busybox cat /data/local/binary/last.txt 2>/dev/null | busybox sed 's!^/!!')"
        if [ ! -z "$last_dir" -a -d /"$last_dir" ]; then
          nb="$last_dir"
          cd /"$nb"
          unpack_br_in_last_dir
          return
        else
          echo
          echo ".....Последняя использованная папка ещё не была определена!"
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
        echo ".....Вводите цифру, соответствующую этому меню."
        menu_unpack_br
        break
        ;;
    esac
  done
  return
}
