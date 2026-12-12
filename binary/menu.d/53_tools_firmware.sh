# ============================================================================
# menu.d/53_tools_firmware.sh
# Other tools: qfil, super split, payload.bin, update.app, ozip, md5
#
# This file is sourced by `menu`; it only defines functions (nothing runs on load).
# Functions: menu_qfil_merge, split_super_img, menu_split_super, menu_payload_extract, menu_update_app, menu_ozip, ozip_decrypt_in_dir, menu_md5
# ============================================================================

menu_qfil_merge() {

  free_space="$(busybox df -h $UKA_WORK/UnpackerQfil | busybox tail -1 | busybox awk '{ print $(NF-2) }')"
  echo
  printf "     $M_qfil_hint\n" "$UKA_WORK"
  echo
  printf "...$M_qfil_free\n" "$UKA_WORK" "$free_space"
  echo
  select img in "$M_qfil_merge" "$M_exit_main" "$M_menu_exit"; do
    case $REPLY in
      1)
        clear
        cd $UKA_WORK/UnpackerQfil
        >qfil.log
        #name_qfil="system_|vendor_|userdata_|.xml"
        if [ ! -z "$(busybox ls | busybox grep -E "super.img.*[0-9]|system_|vendor_|userdata_|.xml|chunk")" ]; then

          if [ ! -z "$(busybox ls *chunk* 2>/dev/null)" ]; then

            echo
            echo ".....$M_qfil_found_chunks"
            echo
            for name in "super" "system" "vendor" "product"; do
              #name1=$(busybox find . -name "${name}*sparsechunk.*[0-9]" -a ! -name "${name}*sparsechunk.*[0-9][0-9]" | sort -n)
              name1=$(find . -maxdepth 1 -name "${name}*chunk*" | sort -n | busybox grep -v "[0-9][0-9]")
              #name2=$(busybox find . -name "${name}*sparsechunk.*[0-9][0-9]" | sort -n)
              name2=$(find . -maxdepth 1 -name "${name}*chunk*" | sort -n | busybox grep "[0-9][0-9]")
              if [ ! -z "${name1}" ]; then
                mkdir ./output 2>/dev/null

                #name_out=$(echo $name1 | busybox sed 's!./!!' | busybox awk -F"img" '{ print $1 }')
                printf ".....$M_qfil_merging\n" "${name}"
                simg2img ${name1} ${name2} ./output/${name}_chunk.raw.img
                if [ "$?" -eq "0" ]; then
                  #echo
                  printf ".....$M_qfil_merge_ok\n" "${name}"
                  printf ".....$M_saved_qfil_output\n" "$UKA_WORK"
                  echo
                else
                  echo
                  printf ".....$M_qfil_merge_fail\n" "${name}"
                  echo
                fi
              fi
            done

          elif [ ! -z "$(busybox ls super.img*[0-9] 2>/dev/null)" ]; then

            echo
            echo ".....$M_qfil_found_chunks"
            echo
            for name in "super"; do

              name1=$(find . -maxdepth 1 -name "super.img*[0-9]" | sort -n | busybox grep -v "[0-9][0-9]")

              name2=$(find . -maxdepth 1 -name "super.img*[0-9]" | sort -n | busybox grep "[0-9][0-9]")
              if [ ! -z "${name1}" ]; then
                mkdir ./output 2>/dev/null

                printf ".....$M_qfil_merging\n" "${name}"
                simg2img ${name1} ${name2} ./output/${name}_chunk.raw.img
                if [ "$?" -eq "0" ]; then
                  #echo
                  printf ".....$M_qfil_merge_ok\n" "${name}"
                  printf ".....$M_saved_qfil_output\n" "$UKA_WORK"
                  echo
                else
                  echo
                  printf ".....$M_qfil_merge_fail\n" "${name}"
                  echo
                fi
              fi
            done
          fi

          #new str

          for name in "super" "system" "vendor" "userdata"; do
            obraz=$name.raw.img
            #rab_file=$(busybox find -name "rawprogram*" -exec busybox grep -rl "$name" {} \; | busybox sed 's!./!!' | busybox tail -1)

            busybox find -name "rawprogram*.xml" -exec busybox grep -rl "$name" {} \; | busybox sed 's!./!!' | while read a; do
              if [ "$(busybox cat "$a" | busybox grep "$name" | busybox wc -l)" -ge "3" ]; then
                echo "$a" >rab_file.txt
              fi
            done
            rab_file="$(busybox cat rab_file.txt 2>/dev/null)"

            #check_name="$(busybox cat $rab_file | busybox grep -o "${name}.*" | busybox head -1 | busybox awk '{print $1}' | busybox sed 's!"!!g')"

            #check_name="$(busybox cat $rab_file | busybox awk -v var="$name" -F"filename=" '$2 ~ var { print $2}' | busybox cut -d" " -f1 | busybox sed '1!d; s!"!!g')"

            if [ ! -z $rab_file ]; then
              check_name="$(busybox cat $rab_file | busybox awk -v var="$name" -F"filename=" '$2 ~ var { print $2}' | busybox cut -d" " -f1 | busybox sed '1!d; s!"!!g')"
              if [ -f ./$check_name ]; then
                echo
                printf ".....$M_found_file\n" "${rab_file}"
                printf ".....$M_qfil_merging_with\n" "$obraz" "$rab_file"
                python31 $UKA_BIN/bin_system/qfil1.py $UKA_WORK/UnpackerQfil/"$rab_file" "$name"
                if [ "$?" -eq "0" ]; then
                  obraz_real="$UKA_WORK/UnpackerQfil/$obraz"
                  opla_r=$(busybox hexdump -C -n 20000 "$obraz_real" | busybox grep -o "30 50 4c 41")
                  sparse_super_r=$(busybox hexdump -C -n 20000 "$obraz_real" | busybox grep -o "3a ff 26 ed")
                  size_obraz_r="$(lpdump --slot=0 "$obraz_real" | busybox awk '/Size: / { print $2 }')"
                  if [ ! -z "$opla_r" -a -z "$sparse_super_r" ]; then
                    busybox truncate -s "$size_obraz_r" "$obraz_real"
                    if [ "$?" -eq "0" ]; then
                      echo
                      printf " .....$M_got_image_size\n" "$obraz" "$size_obraz_r"
                      printf ".....$M_saved_qfil\n" "$UKA_WORK"
                    else
                      echo
                      printf "$M_qfil_size_fix_fail\n" "$obraz"
                      echo
                    fi
                  else
                    resize_ext4_to_blockcount
                  fi
                else
                  echo ".....$M_error_occurred"
                  echo
                fi
              else
                echo
                printf ".....$M_qfil_no_file\n" "$check_name" "$UKA_WORK" >>qfil.log
              fi
            else
              #clear
              echo
              printf ".....$M_qfil_no_xml\n" "$UKA_WORK" >>qfil.log
            fi
          done
        else
          echo
          printf ".....$M_qfil_nothing_to_merge\n" "$UKA_WORK"
        fi
        main_menu
        break
        ;;
      2)
        clear
        main_menu
        break
        ;;
      3)
        clear
        break
        ;;
      *)
        clear
        echo
        echo "      $M_enter_this_menu_digits"
        menu_qfil_merge
        break
        ;;
    esac
  done
  return
}

split_super_img() {

  v=$(for a in $(busybox find . -maxdepth 1 -name '*.img' -type f | busybox sed 's!./!!'); do

    if [ ! -z "$(busybox hexdump -C -n 20000 "$a" | busybox grep -o "30 50 4c 41")" -o ! -z "$(busybox hexdump -C -n 2000 "$a" | grep -o "3a ff 26 ed")" ]; then
      echo "$a"
    fi
  done | busybox sort -f)

  set -- $v

  if [ ! -z "$v" ]; then
    echo
    echo ".....$M_choose_file"
    echo
    select menu in $v "$M_exit_main"; do
      case $REPLY in
        [1-9]*)
          i="$#"
          let i=i+1
          file=$(echo "$@" | busybox cut -d' ' -f"$REPLY")
          if [ ! -z "$file" -a "$REPLY" -lt "$i" ]; then
            clear

            if [ ! -z "$(busybox hexdump -C -n 2000 "$file" | grep -o "3a ff 26 ed")" ]; then

              echo
              printf "......$M_qfil_convert_super\n" "$file"
              echo
              simg2img "$file" $UKA_WORK/UnpackerQfil/super.raw.img
              if [ "$?" -eq "0" ]; then
                file="super.raw.img"
                . $UKA_BIN/ai
              else
                echo
                printf ".....$M_convert_fail\n" "$file"
                echo
              fi
            else
              . $UKA_BIN/ai
            fi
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
            echo "      $M_enter_menu_digits"
            split_super_img
            return
            break
          fi
          break
          ;;
        *)
          clear
          echo
          echo "      $M_enter_menu_digits"
          split_super_img
          return
          break
          ;;
      esac
    done
  else
    echo
    printf ".....$M_split_no_super\n" "$UKA_WORK"
    echo
    main_menu
    return
  fi
  return
}

menu_split_super() {
  echo
  printf "...$M_split_put_super\n" "$UKA_WORK"

  free_space="$(busybox df -h $UKA_WORK/UnpackerQfil | busybox tail -1 | busybox awk '{ print $(NF-2) }')"
  echo
  printf "...$M_qfil_free\n" "$UKA_WORK" "$free_space"
  echo
  select img in "$M_split_super" "$M_exit_main" "$M_menu_exit"; do
    case $REPLY in
      1)
        clear
        cd $UKA_WORK/UnpackerQfil
        split_super_img
        #main_menu
        break
        ;;
      2)
        clear
        main_menu
        break
        ;;
      3)
        clear
        break
        ;;
      *)
        clear
        echo
        echo "      $M_enter_this_menu_digits"
        menu_split_super
        break
        ;;
    esac
  done
  return
}

menu_payload_extract() {
  echo
  echo "         $M_payload_extract     "
  echo
  echo "..$M_cd_hint_payload"
  read b && $b
  if [ $(echo $?) -eq 0 ]; then
    clear
    nd=$(echo $b | busybox awk '{ print $2 }' | busybox sed 's!^/!!')

    v=$(for a in $(busybox find . -maxdepth 1 -name '*.bin' -type f | busybox sed 's!./!!'); do

      if [ ! -z "$(busybox hexdump -C -n 20 "$a" | busybox grep -o "43 72 41 55")" ]; then
        echo "$a"
      fi
    done | busybox sort -f)

    set -- $v

    if [ ! -z "$v" ]; then
      echo
      echo ".....$M_choose_file"
      echo
      select menu in $v "$M_exit_main"; do
        case $REPLY in
          [1-9]*)
            i="$#"
            let i=i+1
            file=$(echo "$@" | busybox cut -d' ' -f"$REPLY")
            if [ ! -z "$file" -a "$REPLY" -lt "$i" ]; then
              clear
              echo
              printf ".....$M_payload_cleaning\n" "$UKA_WORK"
              #echo
              busybox find $UKA_WORK/UnpackerPayload/* -maxdepth 1 ! -name "*.bin" -type f -exec busybox rm -f {} \; 2>/dev/null
              echo
              printf ".....$M_extracting_from\n" "$nd" "$file"
              echo

              otadump7x64 -c 8 -o $UKA_WORK/UnpackerPayload "$file"
              if [ $(echo $?) -eq 0 ]; then
                clear
                echo
                echo ".....$M_images_extracted"
                printf ".....$M_saved_payload\n" "$UKA_WORK"
                echo
              else
                echo
                echo ".....$M_extract_fail"
                echo
                echo ".....$M_payload_old_method"
                printf ".....$M_extracting_from\n" "$nd" "$file"
                echo

                busybox find $UKA_WORK/UnpackerPayload/* -maxdepth 1 ! -name "*.bin" -type f -exec busybox rm -f {} \; 2>/dev/null
                payload-dumper -c 8 -o $UKA_WORK/UnpackerPayload "$file"
                if [ $(echo $?) -eq 0 ]; then
                  clear
                  echo
                  echo ".....$M_images_extracted"
                  printf ".....$M_saved_payload\n" "$UKA_WORK"
                  echo
                else
                  echo
                  echo ".....$M_extract_fail"
                  echo
                fi
              fi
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
              echo "      $M_enter_menu_digits"
              menu_payload_extract
              return
              break
            fi
            break
            ;;
          *)
            clear
            echo
            echo "      $M_enter_menu_digits"
            menu_payload_extract
            return
            break
            ;;
        esac
      done
    else
      echo
      printf ".....$M_payload_no_bin\n" "$nd"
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
    menu_payload_extract
    return
  fi
  return
}

menu_update_app() {
  echo
  echo "         $M_app_extract     "
  echo
  echo "..$M_cd_hint_app"
  read b && $b
  if [ $(echo $?) -eq 0 ]; then
    clear
    #dir_dat=$UKA_BIN
    nd=$(echo $b | busybox awk '{ print $2 }' | busybox sed 's!^/!!')
    #v=$(busybox find . -maxdepth 1 -iname '*.app' 2> /dev/null | busybox sed 's!./!!')

    v=$(for a in $(busybox find . -maxdepth 1 -iname '*.app' -type f | busybox sed 's!./!!'); do

      if [ ! -z "$(busybox hexdump -C -n 100 "$a" | busybox grep -o "55 aa 5a a5")" ]; then
        echo "$a"
      fi
    done | busybox sort -f)

    set -- $v

    if [ ! -z "$v" ]; then
      echo
      echo ".....$M_choose_file"
      echo
      select menu in $v "$M_exit_main"; do
        case $REPLY in
          [1-9]*)
            i="$#"
            let i=i+1
            file=$(echo "$@" | busybox cut -d' ' -f"$REPLY")
            if [ ! -z "$file" -a "$REPLY" -lt "$i" ]; then
              clear
              echo
              printf ".....$M_extracting_from\n" "$nd" "$file"
              echo
              python31 $UKA_BIN/bin_system/splitapp_v2.py -f "$file" -o $UKA_WORK/UnpackerUpdateApp

              if [ $(echo $?) -eq 0 ]; then
                cd $UKA_WORK/UnpackerUpdateApp
                napp=$(busybox find -name "super_[0-9].img" -type f | sort -n)
                if [ ! -z "$napp" ]; then
                  echo
                  echo ".....$M_app_merging_super"
                  simg2img ${napp} super.raw.img
                  if [ $(echo $?) -eq 0 ]; then
                    echo
                    echo ".....$M_images_extracted"
                    printf ".....$M_saved_updateapp\n" "$UKA_WORK"
                    echo
                  else
                    echo
                    echo ".....$M_merge_fail"
                    echo
                  fi
                else
                  echo
                  echo ".....$M_images_extracted"
                  printf ".....$M_saved_updateapp\n" "$UKA_WORK"
                  echo
                fi
              else
                echo
                echo ".....$M_extract_fail"
                echo
              fi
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
              echo "      $M_enter_menu_digits"
              menu_update_app
              return
              break
            fi
            break
            ;;
          *)
            clear
            echo
            echo "      $M_enter_menu_digits"
            menu_update_app
            return
            break
            ;;
        esac
      done
    else
      echo
      printf ".....$M_app_no_files\n" "$nd"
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
    menu_update_app
    return
  fi
  return
}

menu_ozip() {
  cd
  echo
  echo "...$M_cd_hint_ozip"
  read b && $b
  if [ $(echo $?) -eq 0 ]; then
    nd=$(echo $b | busybox awk '{ print $2 }')
    clear
    ozip_decrypt_in_dir() {

      v=$(for a in $(busybox find . -maxdepth 1 -name '*.ozip' -type f | busybox sed 's!./!!'); do
        echo "$a"
      done | busybox sort -f)

      set -- $v
      if [ ! -z "$v" ]; then
        echo
        echo ".....$M_choose_file"
        echo
        select menu in $v "$M_exit_main"; do
          case $REPLY in
            [1-9]*)
              i="$#"
              let i=i+1
              file=$(echo "$@" | busybox cut -d' ' -f"$REPLY")
              if [ ! -z "$file" -a "$REPLY" -lt "$i" ]; then
                clear
                echo
                python31 $UKA_BIN/bin_system/ozipdecrypt.py "$file"
                if [ $(echo $?) -eq 0 ]; then
                  echo
                  echo ".....$M_done_ok"
                  echo
                else
                  echo
                  echo ".....$M_err_occurred"
                  echo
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
                ozip_decrypt_in_dir
                return
                break
              fi
              break
              ;;
            *)
              clear
              echo
              echo "      $M_enter_menu_digits"
              ozip_decrypt_in_dir
              return
              break
              ;;
          esac
        done
      else
        echo
        printf ".....$M_ozip_none\n" "$nd"
        echo
        main_menu
        return
      fi
      return
    }
    ozip_decrypt_in_dir
  else
    echo
    echo ".....$M_err_cd"
    echo
    echo "$M_err_dir_retype"
    echo
    menu_ozip
    return
  fi
  return
}

menu_md5() {
  echo
  echo "         $M_ot_tar_md5     "
  echo
  echo "..$M_cd_hint_img_zip"
  read b && $b
  if [ $(echo $?) -eq 0 ]; then
    clear
    dir_dat=$UKA_BIN
    nd=$(echo $b | busybox awk '{ print $2 }')
    v=$(busybox find . -maxdepth 1 -name '*.img' -o -name '*.lz4' 2>/dev/null | busybox sed 's!./!!')

    set -- $v

    if [ ! -z "$v" ]; then
      echo
      echo ".....$M_choose_file"
      echo
      select menu in $v "$M_exit_main"; do
        case $REPLY in
          [1-9]*)
            i="$#"
            let i=i+1
            file=$(echo "$@" | busybox cut -d' ' -f"$REPLY")
            if [ ! -z "$file" -a "$REPLY" -lt "$i" ]; then
              clear
              file_tar="$file".tar
              file_name="$(echo "$file" | busybox sed 's!\.[^.]*$!!')"
              busybox tar -cf "$file".tar "$file" && busybox md5sum "$file_tar" >>"$file_tar" && busybox mv "$file_tar" "$file_tar".md5
              if [ $(echo $?) -eq 0 ]; then
                echo
                printf ".....$M_md5_ok\n" "$file_tar"
                echo
              else
                echo
                printf ".....$M_md5_fail\n" "$file_tar"
                echo
              fi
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
              echo "      $M_enter_menu_digits"
              menu_md5
              return
              break
            fi
            break
            ;;
          *)
            clear
            echo
            echo "      $M_enter_menu_digits"
            menu_md5
            return
            break
            ;;
        esac
      done
    else
      echo
      printf ".....$M_convert_no_img_dir\n" "$nd"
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
    menu_md5
    return
  fi
  return
}
