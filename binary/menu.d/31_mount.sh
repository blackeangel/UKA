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
  #busybox rm -f $UKA_STATE/papka.txt
  #fi
  #home_dir="$UKA_WORK/UnpackerSystem"
  cd $home_dir
  my_dir="$UKA_BIN"
  >$my_dir/mm
  >$my_dir/mm1
  >$my_dir/spars
  #> $my_dir/fs_ext
  echo
  echo ".....$M_searching_images"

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
        if [ "$home_dir" != $UKA_WORK/UnpackerSystem/ ]; then
          printf "$M_mount_done\n" "$zik" "$UKA_WORK" "$zik1" >>$my_dir/mm1
        else
          printf "$M_mount_done\n" "$zik" "$UKA_WORK" "$zik1" >>$my_dir/mm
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
    printf "   $M_mount_already\n" "$print_dir"
    busybox cat $my_dir/mm
    busybox cat $my_dir/mm1

  else
    clear
    echo
    printf "   $M_mount_none_mounted\n" "$print_dir"
    echo
  fi

  if busybox test -s "$my_dir/spars"; then
    echo
    printf "   $M_mount_sparse_list\n" "$print_dir"
    busybox cat $my_dir/spars
  fi

  if [ ! -z "$obraz" ]; then
    echo
    echo "   $M_mount_choose_raw"
    echo " --------------------------------------------------------"
    echo
    select menu in $obraz "$M_exit_main"; do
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

                . $UKA_BIN/my_mounting

                busybox echo -ne "$UKA_WORK/$a|" >>$UKA_STATE/papka.txt

                main_menu
                return
              else
                echo
                echo
                printf "   $M_mount_not_ext4\n" "$file"
                main_menu
                return
                break
              fi
            else
              echo
              echo
              printf "   $M_mount_is_sparse\n" "$file"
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
            echo "      $M_enter_menu_digits"
            mount_images_in_dir
            return
            break
          fi
          break
          ;;
        *)
          clear
          echo
          echo "      $M_enter_menu_digits"
          mount_images_in_dir
          return
          break
          ;;
      esac
    done

  else
    echo
    printf "   $M_mount_no_img\n" "$print_dir"
    echo
    main_menu
    return
  fi
  return
}

mount_images_in_custom_dir() {
  cd
  echo
  echo "...$M_cd_hint_img_files"
  read b && $b
  if [ $(echo $?) -eq 0 ]; then
    clear

    home_dir="$PWD/"
    print_dir="$(echo "$PWD" | busybox sed 's!^/!!')"

    mount_images_in_dir
    return
  else
    echo
    echo ".....$M_err_cd"
    echo
    echo "$M_err_dir_retype"
    echo
    mount_images_in_custom_dir
    return
  fi
  return
}

menu_mount() {
  echo
  echo "      $M_menu_mount"
  echo "     --------------------------------------"
  echo
  select img in "$(printf "$M_mount_from_system" "$UKA_WORK")" "$M_mount_enter_path" "$M_mount_unmount" "$M_exit_main" "$M_menu_exit"; do
    case $REPLY in
      1)
        clear
        home_dir="$UKA_WORK/UnpackerSystem/"
        print_dir="${UKA_WORK#/}/UnpackerSystem"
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
            . $UKA_BIN/my_unmounting
            no_uka_mounts
            if [ $(echo $?) -eq 0 ]; then
              busybox rm -f $UKA_STATE/papka.txt
            fi
            main_menu
            return
          fi
          return
        }

        umount_mounted_images() {
          if busybox test -s $UKA_STATE/papka.txt; then
            p="$(busybox cat $UKA_STATE/papka.txt 2>/dev/null | busybox sed -e 's!|$!!; s!\+!\\+!')"

            b=$(busybox mount | busybox cut -d" " -f3 | busybox grep -E "$p") 2>/dev/null
          else
            unset b
          fi

          set -- $b

          if [ ! -z "$b" ]; then
            echo
            echo "     $M_mount_choose_umount"
            echo
            select menu in $b "$M_exit_main_cap"; do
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
            echo "     $M_mount_no_umount"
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
      *) echo "$M_mount_bad_choice" ;;
    esac
  done
  return
}
