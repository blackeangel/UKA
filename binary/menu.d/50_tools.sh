# ============================================================================
# menu.d/50_tools.sh
# Main menu item 11: other tools (the sub-menu itself)
#
# This file is sourced by `menu`; it only defines functions (nothing runs on load).
# Functions: menu_tools
# ============================================================================

menu_tools() {
  echo
  echo "      Меню: Прочие инструменты"
  echo

  select img in "Действия со структурой AVB" "Конвертация .sin -> .img" "Конвертация .lz4|.zst|.xz|.lzma" "Склеить образ из прошивки под Qfil" "Разделение super.img на части" "Извлечение образов из payload.bin" "Извлечение образов из UPDATE.APP" "Создание образа из блока памяти текущей прошивки" "Распаковка(конвертация) .ozip" "Создание tar.md5" "Распаковка прошивок .img" "Распаковка прошивок .ofp|.ops" "Распаковка прошивок .pac" "Выход в главное меню" "Завершение работы"; do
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
        echo "      Меню: Конвертация .lz4|.zst|.xz|.lzma"
        echo
        select img in "Извлечение из .lz4|.zst|.xz|.lzma" "Сжатие .img в .lz4|.zst|.xz|.lzma" "Выход в главное меню" "Завершение работы"; do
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
        . /data/local/binary/mmm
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
      *) echo "Вводите цифру, соответствующую пунктам Меню: Прочие инструменты" ;;
    esac
  done
  return
}
