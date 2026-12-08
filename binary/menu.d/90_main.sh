# ============================================================================
# menu.d/90_main.sh
# Main menu (item list and dispatch)
#
# This file is sourced by `menu`; it only defines functions (nothing runs on load).
# Functions: main_menu
# ============================================================================

main_menu() {
  echo -en "\E[32;1m"
  MENU=("Меню: Извлечение file_contexts"
    "Меню: AIK-mobile Перепаковка boot(recovery).img"
    "Меню: Распаковка .img"
    "Меню: Монтирование raw-образов *.img"
    "Меню: Распаковка .dat"
    "Меню: Распаковка .br"
    "Меню: Сборка .img"
    "Меню: Сборка и конвертация в .dat"
    "Меню: Сборка и конвертация в .br"
    "Меню: Конвертация sparse > raw; raw > sparse"
    "Меню: Прочие инструменты"
    "Меню: Очистка рабочих папок"
    "Меню: Удаление \"Unpacker Kitchen for Android\""
    "Завершение работы"
  )
  echo
  echo "               Главное МЕНЮ:"
  echo "           версия 5.39 64-bit only"
  echo "              --------------"
  echo
  echo "   Введите цифру, соответствующую нужному действию:"
  echo
  echo -en "\E[37;1m"

  select menu in "${MENU[@]}"; do
    case $REPLY in
      1)
        clear
        my1
        break
        ;;
      2)
        clear
        my_aik
        break
        ;;
      3)
        clear

        menu_unpack_img
        break
        ;;
      4)
        clear

        menu_mount
        break
        ;;
      5)
        clear
        menu_unpack_dat
        break
        ;;
      6)
        clear

        menu_unpack_br
        break
        ;;
      7) #Сборка .img начало +++++++++++++++++

        dir=/data/local/binary
        cd /data/local/UnpackerSystem

        menu_build_img
        break
        ;;
        #Конец функции сборка .img

      8)
        clear
        menu_build_dat
        break
        ;;
      9)
        clear
        menu_build_br
        break
        ;;
      10)
        clear
        menu_convert
        break
        ;;
      11)
        clear
        menu_tools
        break
        ;;
      12)
        clear
        menu_clean
        break
        ;;
      13)
        clear

        menu_uninstall
        break
        ;;

      14)
        clear
        break
        ;;
      *) echo "Вводите цифру, соответствующую пунктам меню." ;;
    esac
  done
  return
}
