# ============================================================================
# menu.d/30_unpack_img.sh
# Main menu item 3: unpack .img
#
# This file is sourced by `menu`; it only defines functions (nothing runs on load).
# Functions: unpack_sin, show_free_space, select_img_to_unpack, unpack_images_in_dir, unpack_images_in_custom_dir, menu_unpack_img
# ============================================================================

unpack_sin() {
  if [ ! -z "$(echo "$file" | busybox grep ".sin$")" ]; then

    name_sin="$(busybox basename ${file%.*})"

    sony_dump "$PWD" "$file"
    if [ $(echo $?) -eq 0 ]; then
      num="$(busybox find -maxdepth 1 | busybox grep -Ev ".sin$|.crt$|.img$|.log$" | busybox grep "$name_sin")"
      busybox mv -f "$num" "$name_sin"_sin.img && file=/"$nd"/"$name_sin"_sin.img

      is_image_file "$file"

      if [ "$(echo $?)" -eq "0" ]; then

        . ${dir_dat}/unpack_img
      else
        echo
        echo ".....$M_unpack_convert_ok"
        printf ".....$M_got_file\n" "$file"
        echo
        echo "...$M_unpack_empty_or_unsupported"
        echo
      fi
    fi
  else
    is_image_file "$file"
    if [ "$(echo $?)" -eq "0" ]; then
      . ${dir_dat}/unpack_img
    else
      echo
      echo "...$M_unpack_empty_or_unsupported"
      echo
    fi
  fi
  return
}

show_free_space() {
  free_space="$(busybox df -h "$PWD" | busybox tail -1 | busybox awk '{ print $(NF-2) }')"
  free_data="$(busybox df -h /data | busybox tail -1 | busybox awk '{ print $(NF-2) }')"
  #echo "...В /${nd} свободно: $free_space"
  printf "\033[33;1m...$M_free_in \033[0m\n" "${nd}" "$free_space"
  if [ "$free_space" != "$free_data" ]; then
    #echo "...В /data свободно: $free_data"
    printf "\033[33;1m...$M_free_in_data \033[0m\n" "$free_data"
  fi
  return
}

select_img_to_unpack() {
  #clear
  #echo
  #echo ".....Поиск..."

  v=$(for a in $(busybox cat "$UKA_TMP"/sel.txt); do
    if [ -z "$(busybox cat "$UKA_TMP"/sel1.txt | busybox grep "$a" 2>/dev/null)" ]; then
      echo "$a"
    fi
  done)

  set -- $v

  if [ ! -z "$v" -o -z "$(busybox diff "$UKA_TMP"/sel.txt "$UKA_TMP"/sel1.txt)" ]; then
    #clear
    if [ -s "$UKA_TMP"/sel1.txt ]; then
      echo
      printf "\033[33;1m.....$M_unpack_selected \033[0m\n"
      echo
    else
      echo
      printf "\033[33;1m.....$M_unpack_none_selected \033[0m\n"
    #echo
    fi
    busybox cat "$UKA_TMP"/sel1.txt | while read s; do
      echo -e "\033[33;1m  $s \033[0m"
    done
    if [ -z "$(busybox diff "$UKA_TMP"/sel.txt "$UKA_TMP"/sel1.txt)" ]; then
      echo
      echo ".....$M_unpack_all_selected"
      echo
    else
      echo
      echo ".....$M_choose_file"
      echo
    fi
    select menu in $v "$M_unpack_clear_selection" "$M_unpack_selected_go" "$M_exit_main" "$M_menu_exit"; do
      case $REPLY in
        [1-9]*)
          i="$#"
          j="$#"
          k="$#"
          e="$#"
          let k=k+1
          let i=i+2
          let j=j+3
          let e=e+4
          file=$(echo "$@" | busybox cut -d' ' -f"$REPLY")
          if [ ! -z "$file" -a "$REPLY" -lt "$k" ]; then
            clear
            echo "$file" >>"$UKA_TMP"/sel1.txt
            busybox sort -f "$UKA_TMP"/sel1.txt >"$UKA_TMP"/sel1.tmp
            busybox mv -f "$UKA_TMP"/sel1.tmp "$UKA_TMP"/sel1.txt

            select_img_to_unpack
            return
            break
          elif [ "$REPLY" == "$k" ]; then
            clear
            >"$UKA_TMP"/sel1.txt
            select_img_to_unpack
            return
            break
          elif [ "$REPLY" == "$i" ]; then
            clear

            busybox cat "$UKA_TMP"/sel1.txt | while read bin; do
              if [ ! -z "$(busybox hexdump -C -n 20000 /"$nd"/"$bin" | busybox grep -o "30 50 4c 41")" -a "$nd" == "${UKA_WORK#/}/UnpackerSuper" ]; then
                echo
                printf "\033[33;1m.....$M_unpack_skipped \033[0m\n" "$bin"
                unset file
                continue
              else
                file=/"$nd"/"$bin"
              fi
              unpack_sin
              show_free_space
            done
            >"$UKA_TMP"/sel1.txt
            select_img_to_unpack
            #main_menu
            return
            break
          elif [ "$REPLY" == "$j" ]; then
            clear
            main_menu
            return
            break
          elif [ "$REPLY" == "$e" ]; then
            clear
            return
            break
          else
            clear
            echo
            echo "      $M_enter_menu_digits"
            select_img_to_unpack
            return
            break
          fi
          break
          ;;
        *)
          clear
          echo
          echo "      $M_enter_menu_digits"
          select_img_to_unpack
          return
          break
          ;;
      esac
    done
  else
    clear
    echo
    echo ".....$M_unpack_no_images"
    echo
    main_menu
    return
  fi
  return
}

unpack_images_in_dir() {

  dir_dat=$UKA_BIN

  if [ "$nd" == "${UKA_WORK#/}/UnpackerSystem" ]; then
    cd /"$nd" && echo "$nd" >"$UKA_STATE"/last.txt
  elif [ "$nd" == "${UKA_WORK#/}/UnpackerSuper" ]; then
    cd /"$nd" && echo "$nd" >"$UKA_STATE"/last.txt
  elif [ "$nd" == "${UKA_WORK#/}/UnpackerPayload" ]; then
    cd /"$nd" && echo "$nd" >"$UKA_STATE"/last.txt
  elif [ "$nd" == "${UKA_WORK#/}/UnpackerSystem/uka_backup" -a -d /"$nd" ]; then
    cd /"$nd" && echo "$nd" >"$UKA_STATE"/last.txt
  elif [ "$nd" == "${UKA_WORK#/}/UnpackerQfil" -a -d /"$nd" ]; then
    cd /"$nd" && echo "$nd" >"$UKA_STATE"/last.txt
  elif [ "$nd" == "$(busybox cat "$UKA_STATE"/last.txt 2>/dev/null)" -a -d /"$nd" ]; then
    cd /"$nd" && echo "$nd" >"$UKA_STATE"/last.txt
  fi

  #dir_dat=$UKA_BIN
  #b=$UKA_WORK/UnpackerSuper
  #nd=$(echo $b | busybox awk '{ print $2 }' | busybox sed 's!^/!!')

  echo
  echo ".....$M_searching_images"
  v=$(busybox find . -maxdepth 1 -name '*.img' -o -name '*.zst' -o -name '*.PARTITION' -type f -o -name '*.sin' -o -name '*.win' -o -name "*.ubi" -o -name "*.ubifs" -type f | busybox sed 's!./!!' | while read a; do

    is_image_file $a

    if [ $(echo $?) -eq 0 ]; then
      echo "$a"
    fi
  done | busybox sort -f | tee "$UKA_TMP"/sel.txt)

  set -- $v

  if [ ! -z "$v" -a "$PWD" == "/$nd" -a "$PWD" != "/" ]; then
    clear
    free_space="$(busybox df -h "$PWD" | busybox tail -1 | busybox awk '{ print $(NF-2) }')"
    free_data="$(busybox df -h /data | busybox tail -1 | busybox awk '{ print $(NF-2) }')"
    echo
    printf "...$M_current_dir\n" "$nd"
    printf "...$M_free_in\n" "${nd}" "$free_space"
    if [ "$free_space" != "$free_data" ]; then
      printf "...$M_free_in_data\n" "$free_data"
    fi

    >"$UKA_TMP"/sel1.txt
    echo
    echo ".....$M_choose_file_unpack"
    echo
    select menu in $v "$M_unpack_select_several" "$M_unpack_all" "$M_exit_main" "$M_menu_exit"; do
      case $REPLY in
        [1-9]*)
          i="$#"
          j="$#"
          e="$#"
          p="$#"
          let p=p+1
          let i=i+2
          let j=j+3
          let e=e+4
          #let i=i+1
          file=$(echo "$@" | busybox cut -d' ' -f"$REPLY")
          if [ ! -z "$file" -a "$REPLY" -lt "$p" ]; then
            clear
            file=/"$nd"/"$file"
            unpack_sin
            main_menu
            return
            break
          elif [ "$REPLY" -eq "$p" ]; then
            clear
            select_img_to_unpack
            return
            break
          elif [ "$REPLY" -eq "$i" ]; then
            clear
            for bin in "$@"; do
              if [ ! -z "$(busybox hexdump -C -n 20000 /"$nd"/"$bin" | busybox grep -o "30 50 4c 41")" -a "$nd" == "${UKA_WORK#/}/UnpackerSuper" ]; then
                echo
                printf "\033[33;1m.....$M_unpack_skipped \033[0m\n" "$bin"
                unset file
                continue
              else
                file=/"$nd"/"$bin"
              fi
              unpack_sin
              show_free_space
            done
            main_menu
            return
            break
          elif [ "$REPLY" -eq "$j" ]; then
            clear
            main_menu
            return
            break
          elif [ "$REPLY" -eq "$e" ]; then
            clear
            return
            break
          else
            clear
            echo
            echo "      $M_enter_menu_digits"
            unpack_images_in_dir
            return
            break
          fi
          break
          ;;
        *)
          clear
          echo
          echo "      $M_enter_menu_digits"
          unpack_images_in_dir
          return
          break
          ;;
      esac
    done
  else
    echo
    printf ".....$M_unpack_no_img\n" "$nd"
    echo
    main_menu
    return
  fi
  return
}

unpack_images_in_custom_dir() {

  cd
  echo
  echo "...$M_cd_hint_img_files"
  read b && $b
  if [ $(echo $?) -eq 0 ]; then
    clear
    echo
    echo ".....$M_searching_images"

    dir_dat=$UKA_BIN
    nd=$(echo $b | busybox awk '{ print $2 }' | busybox sed 's!^/!!') && echo "$nd" >$UKA_STATE/last.txt
    v=$(for a in $(busybox find . -maxdepth 1 -name '*.img' -o -name '*.zst' -o -name '*.sin' -o -name '*.win' -o -name "*.ubi" -o -name "*.ubifs" -o -name '*.PARTITION' -type f -o -iname "*super" -type l | busybox sed 's!./!!'); do

      is_image_file $a

      if [ $(echo $?) -eq 0 ]; then
        echo "$a"
      fi
    done | busybox sort -f | tee "$UKA_TMP"/sel.txt)

    set -- $v

    if [ ! -z "$v" ]; then
      clear
      free_space="$(busybox df -h "$PWD" | busybox tail -1 | busybox awk '{ print $(NF-2) }')"
      free_data="$(busybox df -h /data | busybox tail -1 | busybox awk '{ print $(NF-2) }')"
      echo
      printf "...$M_current_dir\n" "$nd"
      printf "...$M_free_in\n" "${nd}" "$free_space"
      if [ "$free_space" != "$free_data" ]; then
        printf "...$M_free_in_data\n" "$free_data"
      fi

      >"$UKA_TMP"/sel1.txt

      echo
      echo ".....$M_choose_file_unpack"
      echo
      select menu in $v "$M_unpack_select_several" "$M_unpack_all" "$M_exit_main" "$M_menu_exit"; do
        case $REPLY in
          [1-9]*)
            i="$#"
            j="$#"
            e="$#"
            p="$#"
            let p=p+1
            let i=i+2
            let j=j+3
            let e=e+4
            #let i=i+1
            file=$(echo "$@" | busybox cut -d' ' -f"$REPLY")
            if [ ! -z "$file" -a "$REPLY" -lt "$p" ]; then
              clear
              #if [ "$(echo "$file" | busybox grep "*..PARTITION$")" ]; then
              #file=/"$nd"/"$(busybox mv "$file" "$file".img)"
              #else
              file=/"$nd"/"$file"
              #fi

              unpack_sin
              main_menu
              return
              break
            elif [ "$REPLY" -eq "$p" ]; then
              clear
              select_img_to_unpack
              return
              break
            elif [ "$REPLY" -eq "$i" ]; then
              clear
              for bin in "$@"; do
                if [ ! -z "$(busybox hexdump -C -n 20000 /"$nd"/"$bin" | busybox grep -o "30 50 4c 41")" -a "$nd" == "${UKA_WORK#/}/UnpackerSuper" ]; then
                  echo
                  printf "\033[33;1m.....$M_unpack_skipped \033[0m\n" "$bin"
                  unset file
                  continue
                else
                  file=/"$nd"/"$bin"
                fi
                unpack_sin
                show_free_space
              done
              main_menu
              return
              break
            elif [ "$REPLY" -eq "$j" ]; then
              clear
              main_menu
              return
              break
            elif [ "$REPLY" -eq "$e" ]; then
              clear
              return
              break
            else
              clear
              echo
              echo "      $M_enter_menu_digits"
              unpack_images_in_custom_dir
              return
              break
            fi
            break
            ;;
          *)
            clear
            echo
            echo "      $M_enter_menu_digits"
            unpack_images_in_custom_dir
            return
            break
            ;;
        esac
      done
    else
      echo
      printf ".....$M_unpack_no_img\n" "$nd"
      echo
      main_menu
      return
    fi
    echo
  else
    echo
    echo ".....$M_err_cd"
    echo
    echo "$M_err_dir_retype"
    echo
    unpack_images_in_custom_dir
    return
  fi
  return
}

menu_unpack_img() {

  echo
  echo "      $M_menu_unpack_img"
  echo
  select menu in "$(printf "$M_unpack_from_system" "$UKA_WORK")" "$(printf "$M_unpack_from_super" "$UKA_WORK")" "$(printf "$M_unpack_from_payload" "$UKA_WORK")" "$(printf "$M_unpack_from_backup" "$UKA_WORK")" "$(printf "$M_unpack_from_qfil" "$UKA_WORK")" "$M_unpack_from_last" "$M_unpack_enter_path" "$M_exit_main" "$M_menu_exit"; do
    case $REPLY in
      1)
        clear
        nd=${UKA_WORK#/}/UnpackerSystem
        unpack_images_in_dir
        return
        main_menu
        return
        break
        ;;
      2)
        clear
        nd=${UKA_WORK#/}/UnpackerSuper
        unpack_images_in_dir
        return
        main_menu
        return
        break
        ;;
      3)
        clear
        nd=${UKA_WORK#/}/UnpackerPayload
        unpack_images_in_dir
        return
        main_menu
        return
        break
        ;;
      4)
        clear
        nd=${UKA_WORK#/}/UnpackerSystem/uka_backup
        unpack_images_in_dir
        return
        main_menu
        return
        break
        ;;
      5)
        clear
        nd=${UKA_WORK#/}/UnpackerQfil
        unpack_images_in_dir
        return
        main_menu
        return
        break
        ;;
      6)
        clear
        last_dir="$(busybox cat $UKA_STATE/last.txt 2>/dev/null | busybox sed 's!^/!!')"
        if [ ! -z "$last_dir" -a -d /"$last_dir" ]; then
          nd="$last_dir"
          unpack_images_in_dir
          return
          main_menu
          return
        else
          echo
          echo ".....$M_last_dir_unknown"
          echo
          main_menu
          return
        fi

        #my_super
        #return
        #main_menu
        #return
        break
        ;;
      7)
        clear

        unpack_images_in_custom_dir
        return
        main_menu
        return
        break
        ;;
      8)
        clear
        main_menu
        break
        ;;
      9)
        clear
        return
        break
        ;;
      *)
        clear
        echo
        echo "      $M_enter_menu_digits"
        menu_unpack_img
        break
        ;;
    esac
  done
  return
}
