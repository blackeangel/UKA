# ============================================================================
# menu.d/32_unpack_dat.sh
# Main menu item 5: unpack .new.dat
#
# This file is sourced by `menu`; it only defines functions (nothing runs on load).
# Functions: menu_unpack_dat, unpack_dat_in_custom_dir, unpack_dat_in_last_dir
# ============================================================================

menu_unpack_dat() {
  echo
  echo "      Меню: Распаковка .dat"
  echo
  select img in "Распаковка.dat" "Распаковка .dat из последней использованной папки" "Выход в главное меню" "Завершение работы"; do
    case $REPLY in
      1)
        clear
        cd
        echo
        echo "..Перейдите в папку где находятся файлы: \".dat\" и \".transfer.list\", например: cd /sdcard"
        unpack_dat_in_custom_dir() {
          read b && $b
          if [ $(echo $?) -eq 0 ]; then
            clear
            dir_dat=/data/local/binary
            ndd=$(echo $b | busybox awk '{ print $2 }' | busybox sed 's!^/!!') && echo "$ndd" >"$dir_dat"/last.txt
            v=$(busybox find . -maxdepth 1 -name '*.new.dat' 2>/dev/null | busybox sed 's!./!!')

            set -- $v

            if [ ! -z "$v" ]; then
              free_space="$(busybox df -h "$PWD" | busybox tail -1 | busybox awk '{ print $(NF-2) }')"
              free_data="$(busybox df -h /data | busybox tail -1 | busybox awk '{ print $(NF-2) }')"
              echo
              echo "...Находимся в папке: /$ndd"
              echo "...В /${ndd} свободно: $free_space"
              if [ "$free_space" != "$free_data" ]; then
                echo "...В /data свободно: $free_data"
              fi
              echo
              echo ".....Выберите файл для распаковки:"
              echo
              select menu in $v "Выход в главное меню" "Завершение работы"; do
                case $REPLY in
                  [1-9]*)
                    i="$#"
                    j="$#"
                    let i=i+1
                    let j=j+2
                    file=$(echo "$@" | busybox cut -d' ' -f"$REPLY")
                    if [ ! -z "$file" -a "$REPLY" -lt "$i" ]; then
                      clear
                      #nd=data/local/UnpackerSystem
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
                      echo "      Вводите цифры, соответствующие меню."
                      menu_unpack_dat
                      return
                      break
                    fi
                    break
                    ;;
                  *)
                    clear
                    echo
                    echo "      Вводите цифры, соответствующие меню."
                    menu_unpack_dat
                    return
                    break
                    ;;
                esac
              done
            else
              echo
              echo ".....В папке \"/$ndd\" нет образов \".dat\" для распаковки."
              echo
              main_menu
              return
            fi
            echo
          else
            echo
            echo ".....error: Ошибка перехода в директорию!"
            echo
            echo "Введите директорию правильно!"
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
            echo "...Находимся в папке: /$ndd"
            echo "...В /${ndd} свободно: $free_space"
            if [ "$free_space" != "$free_data" ]; then
              echo "...В /data свободно: $free_data"
            fi
            echo
            echo ".....Выберите файл для распаковки:"
            echo
            select menu in $v "Выход в главное меню" "Завершение работы"; do
              case $REPLY in
                [1-9]*)
                  i="$#"
                  j="$#"
                  let i=i+1
                  let j=j+2
                  file=$(echo "$@" | busybox cut -d' ' -f"$REPLY")
                  if [ ! -z "$file" -a "$REPLY" -lt "$i" ]; then
                    clear
                    #nd=data/local/UnpackerSystem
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
                    echo "      Вводите цифры, соответствующие меню."
                    menu_unpack_dat
                    return
                    break
                  fi
                  break
                  ;;
                *)
                  clear
                  echo
                  echo "      Вводите цифры, соответствующие меню."
                  menu_unpack_dat
                  return
                  break
                  ;;
              esac
            done
          else
            echo
            echo ".....В папке \"/$ndd\" нет образов \".dat\" для распаковки."
            echo
            main_menu
            return
          fi
          return
        }

        dir_dat=/data/local/binary
        last_dir="$(busybox cat /data/local/binary/last.txt 2>/dev/null | busybox sed 's!^/!!')"
        if [ ! -z "$last_dir" -a -d /"$last_dir" ]; then
          ndd="$last_dir"
          cd /"$ndd"
          unpack_dat_in_last_dir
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
        menu_unpack_dat
        break
        ;;
    esac
  done
  return
}
