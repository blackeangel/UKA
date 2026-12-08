# ============================================================================
# menu.d/50_tools.sh
# Main menu item 11: other tools (the sub-menu itself)
#
# This file is sourced by `menu`; it only defines functions (nothing runs on load).
# Functions: my2
# ============================================================================

my2() {
  echo
  echo "      Меню: Прочие инструменты"
  echo

  select img in "Действия со структурой AVB" "Конвертация .sin -> .img" "Конвертация .lz4|.zst|.xz|.lzma" "Склеить образ из прошивки под Qfil" "Разделение super.img на части" "Извлечение образов из payload.bin" "Извлечение образов из UPDATE.APP" "Создание образа из блока памяти текущей прошивки" "Распаковка(конвертация) .ozip" "Создание tar.md5" "Распаковка прошивок .img" "Распаковка прошивок .ofp|.ops" "Распаковка прошивок .pac" "Выход в главное меню" "Завершение работы"; do
    case $REPLY in
      1)
        clear
        read_avb
        break
        ;;

      2)
        clear

        sin_img
        break
        ;;

      3)
        clear
        echo
        echo "      Меню: Конвертация .lz4|.zst|.xz|.lzma"
        echo
        select img in "Извлечение из .lz4|.zst|.xz|.lzma" "Сжатие .img в .lz4|.zst|.xz|.lzma" "Выход в главное меню" "Завершение работы"; do
          case $REPLY in
            1)
              clear

              decomp_lz4
              break
              ;;
            2)
              clear

              comp_lz4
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

        qfil_img
        break
        ;;
      5)
        clear

        split_selekt
        break
        ;;
      6)
        clear
        payload
        break
        ;;

      7)
        clear
        update_app
        break
        ;;
      8)
        clear
        . /data/local/binary/mmm
        return
        main_menu
        return
        break
        ;;
      9)
        clear
        my_ozip
        break
        ;;
      10)
        clear

        comp_md5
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
      *) echo "Вводите цифру, соответствующую пунктам Меню: Прочие инструменты" ;;
    esac
  done
  return
}
