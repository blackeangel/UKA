# ============================================================================
# menu.d/60_clean.sh
# Main menu item 12: clean the work folders
#
# This file is sourced by `menu`; it only defines functions (nothing runs on load).
# Functions: clean_folder, menu_clean
# ============================================================================

clean_folder() {
  rm -rf $del
  mkdir $del
  chmod 755 $del

  echo
  echo " .....Выполнена очистка папки: $del"
  echo
  return
}

menu_clean() {
  echo
  echo "      Меню: Очистка рабочих папок"
  echo
  echo -en "\E[31;47;1m"
  echo " Перед очисткой, переместите нужные файлы в другую папку! "
  echo -en "\E[37;0m"
  echo -en "\E[37;1m"
  echo
  select img in "Очистить папку: /data/local/UnpackerSystem" "Очистить папку: /data/local/UnpackerQfil" "Очистить папку: /data/local/UnpackerContexts" "Очистить папку: /data/local/UnpackerPayload" "Очистить папку: /data/local/UnpackerSuper" "Очистить папку: /data/local/UnpackerUpdateApp" "Очистить папку: /data/local/UnpackerPreloader" "Очистить сразу все папки" "Выход в главное меню" "Завершение работы"; do
    case $REPLY in
      1)
        clear
        del=/data/local/UnpackerSystem
        clean_folder
        main_menu
        break
        ;;
      2)
        clear
        del=/data/local/UnpackerQfil
        clean_folder
        main_menu
        break
        ;;
      3)
        clear
        del=/data/local/UnpackerContexts
        clean_folder
        main_menu
        break
        ;;
      4)
        clear
        del=/data/local/UnpackerPayload
        clean_folder
        main_menu
        break
        ;;
      5)
        clear
        del=/data/local/UnpackerSuper
        clean_folder
        main_menu
        break
        ;;
      6)
        clear
        del=/data/local/UnpackerUpdateApp
        clean_folder
        main_menu
        break
        ;;
      7)
        clear
        del=/data/local/UnpackerPreloader
        clean_folder
        main_menu
        break
        ;;
      8)
        clear
        del_dir=/data/local/Unpacker
        for del_all in "$del_dir"Contexts "$del_dir"System "$del_dir"Qfil "$del_dir"Payload "$del_dir"Super "$del_dir"UpdateApp "$del_dir"Preloader; do
          rm -rf $del_all
          mkdir $del_all
          chmod 755 $del_all
        done
        echo
        echo " .....Выполнена очистка всех рабочих папок."
        echo
        main_menu
        break
        ;;
      9)
        clear
        main_menu
        break
        ;;
      10)
        clear
        break
        ;;
      *) echo "Вводите цифру, соответствующую пунктам меню: Очистка рабочих папок" ;;
    esac
  done
  return
}
