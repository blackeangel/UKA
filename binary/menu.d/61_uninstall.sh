# ============================================================================
# menu.d/61_uninstall.sh
# Main menu item 13: remove UKA
#
# This file is sourced by `menu`; it only defines functions (nothing runs on load).
# Functions: reboot_device, menu_uninstall
# ============================================================================

reboot_device() {
  echo
  echo -ne "        Перезагрузка через 5 сек      \r"
  sleep 1
  echo -ne "         ..... 5 .....                \r"
  sleep 1
  echo -ne "          .... 4 ....                 \r"
  sleep 1
  echo -ne "           ... 3 ...                  \r"
  sleep 1
  echo -ne "            .. 2 ..                   \r"
  sleep 1
  echo -ne "             . 1 .                    \r"
  sleep 1
  echo -ne "                                      \r"
}

menu_uninstall() {
  echo
  echo -en "\E[31;47;1m"
  echo "     Удалить \"Unpacker Kitchen for Android\" с телефона?     "
  echo -en "\E[37;0m"
  echo -en "\E[37;1m"
  echo
  select img in "Да" "Нет,выйти в главное меню"; do
    case $REPLY in
      1)
        clear
        if busybox test -d /data/local/AIK-mobile; then

          echo
          echo ".....Удаление AIK-mobile..."
          /data/local/AIK-mobile/cleanup.sh
          /data/local/AIK-mobile/bin/aik --uninstall 2>/dev/null
          #busybox mount -o rw,remount / 2> /dev/null
          #busybox mount -o rw,remount /system 2> /dev/null
          #busybox find $(echo $PATH | busybox sed 's!:! !g') -name 'aik' -type f -o -iname 'aik-mobile' -type d | busybox xargs busybox rm -rf 2> /dev/null
          busybox rm -rf /data/local/AIK-mobile /data/adb/modules/aik-mobile 2>/dev/null
          #if [ $(echo $?) -eq 0 ]; then
          echo
          echo ".....AIK-mobile удалён!"
          echo
        #fi
        fi
        delit_uka="/data/adb/modules/UKA/uninstall.sh"
        if busybox test -s "$delit_uka"; then
          busybox chmod 755 "$delit_uka" && "$delit_uka"
          #if [ $(echo $?) -eq 0 ]; then

          reboot_device
          reboot

        #else
        elif busybox test -f /data/local/binary/UninstallerUnpack.zip -a ! -f "$delit_uka"; then
          busybox mkdir /cache/recovery 2>/dev/null
          busybox chmod 755 /cache/recovery 2>/dev/null
          busybox cp -f /data/local/binary/UninstallerUnpack.zip /cache/recovery/UninstallerUnpack.zip
          echo "install /cache/recovery/UninstallerUnpack.zip" >/cache/recovery/openrecoveryscript
          busybox chmod 755 /cache/recovery/openrecoveryscript 2>/dev/null

          reboot_device
          reboot recovery
        fi
        #fi
        #fi
        main_menu
        break
        ;;
      2)
        clear
        main_menu
        break
        ;;
      *)
        clear
        echo
        echo "      Вводите цифры, соответствующие этому меню."
        menu_uninstall
        break
        ;;
    esac
  done
  return
}
