# ============================================================================
# menu.d/11_contexts.sh
# Main menu item 1: extract file_contexts (disabled in 5.39)
#
# This file is sourced by `menu`; it only defines functions (nothing runs on load).
# Functions: my1
# ============================================================================

my1() {
  echo
  echo ".....Пункт 1 неактуален(отключён)"
  main_menu
  return
  echo
  echo "      Меню: Извлечение file_contexts"
  echo
  echo "     Положите boot.img в папку: /data/local/UnpackerContexts"
  echo
  select img in "Извлечь file_contexts" "Конвертация file_contexts(txt) -> file_contexts(bin)(версия:8.38)" "Установка конфигурации" "Выход в главное меню" "Завершение работы"; do
    case $REPLY in
      1)
        clear
        bootext
        main_menu
        break
        ;;
      2)
        clear
        cd /data/local/UnpackerContexts
        if [ -f ./file_contexts ]; then
          $dir/sefcontext_compile -o ./file_contexts_new.bin ./file_contexts
          if [ $(echo $?) -eq 0 ]; then
            echo
            echo ".....Успешно создан file_contexts_new.bin!"
            echo
          else
            echo
            echo ".....error: Ошибка при конвертации!"
            echo
          fi
        else
          echo
          echo ".....В папке нет файла: file_contexts!"
          echo
        fi
        cd
        main_menu
        break
        ;;
      3)
        clear
        /data/local/binary/install_sef.sh
        main_menu
        break
        ;;
      4)
        clear
        main_menu
        break
        ;;
      5)
        clear
        break
        ;;
      *) echo "Вводите цифру, соответствующую пунктам Меню: Извлечение file_contexts." ;;
    esac
  done
}
