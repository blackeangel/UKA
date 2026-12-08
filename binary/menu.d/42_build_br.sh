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
  echo "      Меню: Сборка и конвертация в .br"
  echo
  select img in "Собрать .img -> .br" "Собрать .img с вводом размера -> .br" "Собрать .img с размером папки для сборки -> .br" "Конвертировать .img в .br" "Конвертировать .dat в .br" "Выход в главное меню" "Завершение работы"; do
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
          echo "..Перейдите в папку где находится файл \".img\", например: cd /sdcard"
          read b && $b
          if [ $(echo $?) -eq 0 ]; then
            clear
            dir_dat=/data/local/binary
            nd=$(echo $b | busybox awk '{ print $2 }')
            v=$(for sparse in $(busybox find . -maxdepth 1 -name '*.img' -type f 2>/dev/null); do
              if [ ! -z "$(busybox hexdump -C -n 20000 "$sparse" | busybox grep -Eo '3a ff 26 ed|30 50 4c 41')" -o ! -z "$(busybox hexdump -C -n 2000 "$sparse" | busybox awk '/00000430/ { print $10$11 }' | busybox grep -o "53ef")" -o ! -z "$(busybox hexdump -C -n 2000 "$sparse" | busybox awk '/00000400/ { print $2$3$4$5 }' | busybox grep -o "e2e1f5e0")" ]; then
                echo "$sparse"
              fi
            done | busybox sort -f)

            set -- $v

            if [ ! -z "$v" ]; then
              echo
              echo ".....Выберите файл для конвертации:"
              echo
              select menu in $v "Выход в главное меню"; do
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
                      echo "      Вводите цифры, соответствующие меню."
                      pack_br_from_img_dir
                      return
                      break
                    fi
                    break
                    ;;
                  *)
                    clear
                    echo
                    echo "      Вводите цифры, соответствующие меню."
                    pack_br_from_img_dir
                    return
                    break
                    ;;
                esac
              done
            else
              echo
              echo ....."В папке \"$nd\" нет образов \".img\" для конвертации."
              echo
              main_menu
              return
            fi
            echo
          else
            echo
            echo ".....error: Ошибка перехода в директорию!"
            echo
            echo ".....Введите директорию правильно!"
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
          echo "..Перейдите в папку где находится файл \".dat\", например: cd /sdcard"
          read b && $b
          if [ $(echo $?) -eq 0 ]; then
            clear
            dir_dat=/data/local/binary
            nd=$(echo $b | busybox awk '{ print $2 }')
            v=$(busybox find . -maxdepth 1 -name '*.new.dat' -type f 2>/dev/null | busybox sed 's!./!!')

            set -- $v

            if [ ! -z "$v" ]; then
              echo
              echo ".....Выберите файл для конвертации:"
              echo
              select menu in $v "Выход в главное меню"; do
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
                      echo "      Вводите цифры, соответствующие меню."
                      pack_br_from_dat_dir
                      return
                      break
                    fi
                    break
                    ;;
                  *)
                    clear
                    echo
                    echo "      Вводите цифры, соответствующие меню."
                    pack_br_from_dat_dir
                    return
                    break
                    ;;
                esac
              done
            else
              echo
              echo ....."В папке \"$nd\" нет образов \".dat\" для конвертации."
              echo
              main_menu
              return
            fi
            echo
          else
            echo
            echo ".....error: Ошибка перехода в директорию!"
            echo
            echo ".....Введите директорию правильно!"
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
      *) echo "Вводите цифру, соответствующую пунктам Меню: Конвертация new.dat в .br" ;;
    esac
  done
  return
}
