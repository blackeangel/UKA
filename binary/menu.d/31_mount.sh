# ============================================================================
# menu.d/31_mount.sh
# Main menu item 4: mount / unmount raw images
#
# This file is sourced by `menu`; it only defines functions (nothing runs on load).
# Functions: mount_images_in_dir, mount_images_in_custom_dir, menu_mount, select_mount_to_umount, umount_mounted_images
# ============================================================================

mount_images_in_dir() {

  #check_mount
  #if [ $(echo $?) -eq 0 ] ; then
  #busybox rm -f /data/local/binary/papka.txt
  #fi
  #home_dir="/data/local/UnpackerSystem"
  cd $home_dir
  my_dir="/data/local/binary"
  >$my_dir/mm
  >$my_dir/mm1
  >$my_dir/spars
  #> $my_dir/fs_ext
  echo
  echo ".....Поиск образов..."

  obraz=$(
    a=$(busybox find "$home_dir" -maxdepth 1 -name '*.img' -type f | busybox sed "s!$home_dir!!")
    set -- $a

    for v in $a; do

      if [ "$(echo $v | busybox awk '{ print $3 }' | busybox grep "$v")" != "$(for i in 0 1 2 3 4 5 6 7 8 9 10 11 12 13 14 15 16 17 18 19 20 21 22 23 24 25 26 27 28 29 30 31 32 33 34 35 36 37 38 39 40 41 42 43 44 45 46 47 48 49 50; do
        loop=/dev/block/loop$i

        busybox losetup $loop 2>/dev/null | busybox grep "$v" | busybox awk '{ print $3 }'
      done)" ]; then

        zik=$(echo $v)
        zik1=$(echo $v | busybox sed "s!$home_dir!!" | busybox sed 's!.img!!')
        if [ "$home_dir" != /data/local/UnpackerSystem/ ]; then
          echo "$zik смонтирован в папку: /data/local/$zik1" >>$my_dir/mm1
        else
          echo "$zik смонтирован в папку: /data/local/$zik1" >>$my_dir/mm
        fi
      else
        if [ -z "$(busybox hexdump -C -n 20000 "$v" | busybox grep '3a ff 26 ed')" ]; then
          if [ ! -z "$(busybox hexdump -C -n 2000 "$v" | busybox awk '/00000430/ { print $10$11 }' | busybox grep "53ef")" ]; then
            echo $v
          else
            echo $v >/dev/null
          fi
        else
          echo $v >>$my_dir/spars
        fi
      fi
    done
  )
  set -- $obraz

  if busybox test -s "$my_dir/mm" -o -s "$my_dir/mm1"; then
    clear
    echo
    echo
    echo "   Уже смонтированные образы в папке: \"/$print_dir\""
    busybox cat $my_dir/mm
    busybox cat $my_dir/mm1

  else
    clear
    echo
    echo "   Отсутствуют смонтированные образы в папке: \"/$print_dir\""
    echo
  fi

  if busybox test -s "$my_dir/spars"; then
    echo
    echo "   Образы sparse в папке /$print_dir:"
    busybox cat $my_dir/spars
  fi

  if [ ! -z "$obraz" ]; then
    echo
    echo "   Доступные raw-образы для монтирования. Выберите файл:"
    echo " --------------------------------------------------------"
    echo
    select menu in $obraz "Выход в главное меню"; do
      case $REPLY in
        [1-9]*)
          i="$#"
          let i=i+1
          file=$(echo "$@" | busybox cut -d' ' -f"$REPLY")
          if [ ! -z "$file" -a "$REPLY" -lt "$i" ]; then
            clear
            if [ -z "$(busybox hexdump -C -n 20000 "$file" | busybox grep '3a ff 26 ed')" ]; then
              if [ ! -z "$(busybox hexdump -C -n 2000 "$file" | busybox awk '/00000430/ { print $10$11 }' | busybox grep "53ef")" ]; then
                a=$(echo $file | busybox sed -e 's!./!!; s!.img!!')

                . /data/local/binary/my_mounting

                busybox echo -ne "/data/local/$a|" >>/data/local/binary/papka.txt

                main_menu
                return
              else
                echo
                echo
                echo "   $file не является образом ext4."
                main_menu
                return
                break
              fi
            else
              echo
              echo
              echo "   $file является sparse-образом. Чтобы смонтировать, конвертируйте в raw.img."
              main_menu
              return
            fi
            main_menu
            return
            break
          elif [ "$REPLY" -eq "$i" ]; then
            clear
            main_menu
            return
            break
          else
            clear
            echo
            echo "      Вводите цифры, соответствующие меню."
            mount_images_in_dir
            return
            break
          fi
          break
          ;;
        *)
          clear
          echo
          echo "      Вводите цифры, соответствующие меню."
          mount_images_in_dir
          return
          break
          ;;
      esac
    done

  else
    echo
    echo "   В папке: \"/$print_dir\" нет файлов *.img, доступных для монтирования."
    echo
    main_menu
    return
  fi
  return
}

mount_images_in_custom_dir() {
  cd
  echo
  echo "...Перейдите в папку где находятся файлы: \".img\", например: cd /sdcard"
  read b && $b
  if [ $(echo $?) -eq 0 ]; then
    clear

    home_dir="$PWD/"
    print_dir="$(echo "$PWD" | busybox sed 's!^/!!')"

    mount_images_in_dir
    return
  else
    echo
    echo ".....error: Ошибка перехода в директорию!"
    echo
    echo "Введите директорию правильно!"
    echo
    mount_images_in_custom_dir
    return
  fi
  return
}

menu_mount() {
  echo
  echo "      Меню: Монтирование raw-образов *.img"
  echo "     --------------------------------------"
  echo
  select img in "Монтировать образ из папки: /data/local/UnpackerSystem" "Ввести путь к папке с образом .img для монтирования" "Размонтировать образ" "Выход в главное меню" "Завершение работы"; do
    case $REPLY in
      1)
        clear
        home_dir="/data/local/UnpackerSystem/"
        print_dir="data/local/UnpackerSystem"
        mount_images_in_dir
        break
        ;;
      2)
        clear
        mount_images_in_custom_dir
        break
        ;;
      3)
        clear
        select_mount_to_umount() {
          if [ -z "$file" ]; then
            clear
            main_menu
            return
          else
            clear
            . /data/local/binary/my_unmounting
            no_uka_mounts
            if [ $(echo $?) -eq 0 ]; then
              busybox rm -f /data/local/binary/papka.txt
            fi
            main_menu
            return
          fi
          return
        }

        umount_mounted_images() {
          if busybox test -s /data/local/binary/papka.txt; then
            p="$(busybox cat /data/local/binary/papka.txt 2>/dev/null | busybox sed -e 's!|$!!; s!\+!\\+!')"

            b=$(busybox mount | busybox cut -d" " -f3 | busybox grep -E "$p") 2>/dev/null
          else
            unset b
          fi

          set -- $b

          if [ ! -z "$b" ]; then
            echo
            echo "     Выберите папку для размонтирования:"
            echo
            select menu in $b "Выход в Главное меню"; do
              case $REPLY in
                1)
                  file="$1"
                  clear
                  select_mount_to_umount
                  break
                  ;;
                2)
                  file="$2"
                  clear
                  select_mount_to_umount
                  break
                  ;;
                3)
                  file="$3"
                  clear
                  select_mount_to_umount
                  break
                  ;;
                4)
                  file="$4"
                  clear
                  select_mount_to_umount
                  break
                  ;;
                5)
                  file="$5"
                  clear
                  select_mount_to_umount
                  break
                  ;;
                6)
                  file="$6"
                  clear
                  select_mount_to_umount
                  break
                  ;;
                *)
                  clear
                  main_menu
                  break
                  ;;
              esac
            done
          else
            echo
            echo "     Нет папок для размонтирования."
            main_menu
            return
          fi
          return
        }
        umount_mounted_images
        break
        menu_mount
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
      *) echo "Вводите цифру, соответствующую пунктам Меню: Монтирование образов" ;;
    esac
  done
  return
}
