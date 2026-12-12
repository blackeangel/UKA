# ============================================================================
# menu.d/54_tools_vendor.sh
# Other tools: Rockchip, OPPO ofp/ops, Spreadtrum pac
#
# This file is sourced by `menu`; it only defines functions (nothing runs on load).
# Functions: rokchip_extract, rokchip_pack, menu_rok, ofp_choose_region, ofp, ofp_extract, menu_ofp, pac_extract, menu_pac
# ============================================================================

rokchip_extract() {
  echo
  echo "         $M_ot_fw_img     "

  rok_dir="$UKA_WORK/UnpackerSystem"

  echo
  echo "..$M_cd_hint_fw_img"
  read b && $b
  if [ $(echo $?) -eq 0 ]; then
    clear
    nd=$(echo $b | busybox awk '{ print $2 }' | busybox sed 's!^/!!')
    echo
    echo ".....$M_searching_files"

    v=$(for a in $(busybox find . -maxdepth 1 -name '*.img' -type f | busybox sed 's!./!!'); do

      if [ "$(busybox hexdump -C -n 300 "$a" | busybox grep -Eo "52 4b 46 57 66|52 4b 41 46|49 4d 41 47 45 57 54 59|56 19 b5 27")" ]; then
        echo "$a"
      fi
    done | busybox sort -f)

    set -- $v

    if [ ! -z "$v" ]; then
      clear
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
              name_rok="$(echo "$file" | busybox sed 's!.img$!!')"

              if [ -d "$rok_dir"/"$name_rok" -a "$rok_dir"/"$name_rok" != "$rok_dir"/ ]; then
                echo
                printf ".....$M_removing_old_dir\n" "$rok_dir" "$name_rok"
                busybox rm -rf "$rok_dir"/"$name_rok"

              fi

              if [ "$(busybox hexdump -C -n 20 /"$nd"/"$file" | busybox grep -Eo "52 4b 46 57 66|52 4b 41 46")" ]; then

                echo
                echo ".....$M_fw_magic_rockchip"
                echo
                printf ".....$M_extracting_from\n" "$nd" "$file"
                echo
                if [ ! -z "$(busybox hexdump -C -n 20 /"$nd"/"$file" | busybox grep -o "52 4b 46 57 66")" ]; then
                  busybox mkdir "$rok_dir"/"$name_rok" 2>/dev/null
                  echo "rkfwf" >"$rok_dir"/"$name_rok"/conf

                  busybox dd if="$file" of="$rok_dir"/"$name_rok"/tmpt bs=3000000 count=1 >/dev/null 2>&1
                  VER="$(busybox strings "$rok_dir"/"$name_rok"/tmpt | busybox awk -F"\:" '/FIRMWARE_VER/ { print $2 }' | busybox awk -F"\." '{!$3} {$(NF+1)=0;} { print $1"."$2"."$3 }')"
                  printf "$M_fw_rom_version\n" "$VER"
                  busybox rm -f "$rok_dir"/"$name_rok"/tmpt
                  img_unpack "$file" "$rok_dir"/"$name_rok"
                  if busybox test -s "$rok_dir"/"$name_rok"/update.img; then
                    cd "$rok_dir"/"$name_rok"
                    afptool -unpack update.img .
                    if busybox test -s "$(busybox find "$rok_dir"/"$name_rok" -name "parameter*" | busybox head -1)"; then
                      echo
                      echo ".....$M_images_extracted"
                      printf ".....$M_saved_to\n" "$rok_dir" "$name_rok"
                      echo
                    else
                      echo
                      echo ".....$M_err_extract_en"
                      echo
                    fi
                  #fi
                  else
                    echo
                    echo ".....$M_err_no_update_img"
                    echo
                  fi

                elif [ ! -z "$(busybox hexdump -C -n 20 /"$nd"/"$file" | busybox grep -o "52 4b 41 46")" ]; then
                  busybox mkdir "$rok_dir"/"$name_rok" 2>/dev/null
                  echo "rkaf" >"$rok_dir"/"$name_rok"/conf

                  busybox cp -f /"$nd"/"$file" "$rok_dir"/"$name_rok"/update.img
                  cd "$rok_dir"/"$name_rok"
                  afptool -unpack update.img .
                  if busybox test -s "$(busybox find "$rok_dir"/"$name_rok" -name "parameter*" | busybox head -1)"; then
                    echo
                    echo ".....$M_images_extracted"
                    printf ".....$M_saved_to\n" "$rok_dir" "$name_rok"
                    echo
                  else
                    echo
                    echo ".....$M_err_extract_en"
                    echo
                  fi
                fi

                busybox rm -f update.img
              elif [ "$(busybox hexdump -C -n 3000 /"$nd"/"$file" | busybox grep -o "49 4d 41 47 45 57 54 59")" ]; then
                clear
                echo
                echo ".....$M_fw_magic_alwinner"
                echo
                printf ".....$M_extracting_from\n" "$nd" "$file"
                echo
                busybox cp -f /"$nd"/"$file" "$rok_dir"/"$file"
                cd "$rok_dir"
                awimage "$file"
                if [ $(echo $?) -eq 0 ]; then
                  busybox mv -f /"$rok_dir"/"$name_rok".img.dump /"$rok_dir"/"$name_rok"
                  echo
                  echo ".....$M_images_extracted"
                  printf ".....$M_saved_to\n" "$rok_dir" "$name_rok"
                  echo
                  busybox rm -f "$file"
                else
                  echo
                  echo ".....$M_err_extract_en"
                  echo
                fi

              elif [ "$(busybox hexdump -C -n 3000 /"$nd"/"$file" | busybox grep -o "56 19 b5 27")" ]; then
                clear
                echo
                echo ".....$M_fw_magic_amlogic"
                echo
                printf ".....$M_extracting_from\n" "$nd" "$file"
                echo
                busybox mkdir "$rok_dir"/"$name_rok" 2>/dev/null
                ampack unpack /"$nd"/"$file" "$rok_dir"/"$name_rok"
                if [ $(echo $?) -eq 0 ]; then
                  echo "amlogic" >"$rok_dir"/"$name_rok"/type_img.txt
                  echo
                  echo ".....$M_images_extracted"
                  printf ".....$M_saved_to\n" "$rok_dir" "$name_rok"
                  echo
                else
                  echo
                  echo ".....$M_err_extract_en"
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
              rokchip_extract
              return
              break
            fi
            break
            ;;
          *)
            clear
            echo
            echo "      $M_enter_menu_digits"
            rokchip_extract
            return
            break
            ;;
        esac
      done
    else
      clear
      echo
      printf ".....$M_fw_no_img\n" "$nd"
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
    rokchip_extract
    return
  fi
  return
}

rokchip_pack() {

  rok_dir="$UKA_WORK/UnpackerSystem"
  cd "$rok_dir"
  b=$(for a in $(busybox find -maxdepth 1 ! -name "." -type d | busybox sed 's!./!!'); do
    if busybox test -s "$a"/platform.conf; then
      echo "$a"
    fi
  done | busybox sort -f)

  set -- $b

  if [ ! -z "$b" ]; then
    echo
    echo ".....$M_choose_build_dir"
    echo
    select menu in $b "$M_exit_main" "$M_menu_exit"; do
      case $REPLY in
        [1-9]*)
          i="$#"
          j="$#"
          let i=i+1
          let j=j+2
          file=$(echo "$@" | busybox cut -d' ' -f"$REPLY")
          if [ ! -z "$file" -a "$REPLY" -lt "$i" ]; then
            clear
            name_rok=$file
            if busybox test -s "$name_rok"/Image/parameter*; then
              busybox cp -f "$name_rok"/Image/parameter.txt "$name_rok"/parameter
              load="$(busybox grep "bootloader" "$name_rok"/package-file | busybox awk '{ print $2}')"
              for r in "29" "30" "31" "32" "33"; do
                rk_tmp="$(busybox cat "$name_rok"/parameter | busybox awk '/MACHINE:/ { print $2 }' | busybox grep -Eo '[0-9]{1,2}' | busybox head -1)"

                if [ "$rk_tmp" == "$r" ]; then
                  rk_v="-rk$rk_tmp "
                fi
              done
              if [ ! -z "$load" ]; then
                clear
                echo
                echo ".....$M_building_fw_img"
                echo
                busybox sleep 2

                afptool -pack "$name_rok" update.new.img
                if [ $(echo $?) -eq 0 ]; then
                  echo "img_maker "$rk_v""$name_rok"/"$load" update.new.img "$outdir"/"$name_rok"_new.img" >pack.sh
                  chmod 755 ./pack.sh && ./pack.sh
                  if [ $(echo $?) -eq 0 ]; then
                    echo
                    printf ".....$M_fw_built_ok\n" "$outdir" "$name_rok"
                    echo
                  else
                    echo
                    echo ".....$M_fw_err_common"
                    echo
                  fi
                else
                  echo
                  echo ".....$M_fw_err_primary"
                  echo
                fi
              else
                echo ".....$M_fw_err_config"
              fi
              busybox rm -f update.new.img pack.sh

            elif busybox test ! -z "$(busybox cat "$name_rok"/type_img.txt | busybox grep -o "amlogic")"; then
              echo
              echo ".....$M_building_fw_img"
              echo
              busybox sleep 2
              ampack pack --verify "$rok_dir"/"$name_rok" "$rok_dir"/"$name_rok".new.img
              if [ $(echo $?) -eq 0 ]; then
                echo
                printf ".....$M_fw_built_ok\n" "$rok_dir" "$name_rok"
                echo
                main_menu
                return
              else
                echo
                echo ".....$M_fw_err_common"
                echo
                main_menu
                return
              fi
            fi
            main_menu
            return
            break
          elif [ "$REPLY" -eq "$i" ]; then
            clear
            main_menu
            return
            break
          elif [ "$REPLY" -eq "$j" ]; then
            clear
            return
            break
          else
            clear
            echo
            echo "      $M_enter_menu_digits"
            rokchip_pack
            return
            break
          fi
          break
          ;;
        *)
          clear
          echo
          echo "      $M_enter_menu_digits"
          rokchip_pack
          return
          break
          ;;
      esac
    done
  else
    echo
    printf ".....$M_build_no_dirs_short\n" "$PWD"
    echo
    main_menu
    return
  fi
  return
}

menu_rok() {
  echo
  echo "         $M_ot_fw_img     "
  echo
  select img in "$M_fw_unpack_img" "$M_fw_build_img" "$M_exit_main" "$M_menu_exit"; do
    case $REPLY in
      1)
        clear
        rokchip_extract
        break
        ;;
      2)
        clear
        rokchip_pack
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
      *)
        clear
        echo
        echo "      $M_enter_menu_digits"
        echo
        menu_rok
        break
        ;;
    esac
  done
  return
}

ofp_choose_region() {
  #m_name="$(busybox basename "$file" | busybox sed 's!.ofp$!!')"
  cd $UKA_WORK/UnpackerSystem
  if busybox test -s "$m_name"/super_map.csv; then
    v="$(busybox cat "$m_name"/super_map.csv | busybox awk -F"," '! /nv_text/ { print $1"-"$2 }')"
  elif busybox test -s "$m_name"/ProFile.xml; then
    v="$(busybox cat "$m_name"/ProFile.xml | busybox awk -F'"' '/<nv id/ { print $2"-"$4 }')"
  fi
  set -- $v
  echo
  echo ".....$M_fw_choose_region"
  echo
  select menu in $v "$M_exit_main"; do
    case $REPLY in
      [1-9]*)
        i="$#"
        let i=i+1
        file=$(echo "$@" | busybox cut -d' ' -f"$REPLY")
        if [ ! -z "$file" -a "$REPLY" -lt "$i" ]; then
          if busybox test -s "$m_name"/super_map.csv; then
            ddd="$(echo "$file" | busybox sed 's!-!,!')"
            f_ext="$(busybox cat "$m_name"/super_map.csv | busybox grep "$ddd" | busybox awk -v a="$m_name" -F"," '! /nv_text/ { print a"/"$3" "a"/"$4" "a"/"$5 }')"

          elif busybox test -s "$m_name"/ProFile.xml; then
            f_ext="$(busybox cat "$m_name"/ProFile.xml | busybox awk -F'"' '/<nv id/ { print $2"-"$4" "$6" "$8" "$10 }' | busybox grep "$file" | busybox awk -v a="$m_name" '{ print a"/"$2" "a"/"$3" "a"/"$4 }')"
          fi
          f_out="super_"${file}".raw.img"
          echo "simg2img "$f_ext" "$m_name"/"$f_out"" >pack.sh

          clear
          echo
          printf ".....$M_merging_wait\n" "$f_out"
          chmod 755 ./pack.sh && ./pack.sh
          if [ $(echo $?) -eq 0 ]; then
            echo
            echo ".....$M_done_ok"
            echo
            return
          else
            echo
            echo ".....$M_fw_merge_super_fail"
            echo
            return
          fi
          return
          break
        elif [ "$REPLY" -eq "$i" ]; then
          clear
          return
          break
        else
          clear
          echo
          echo "      $M_enter_menu_digits"
          ofp_choose_region
          return
          break
        fi
        break
        ;;
      *)
        clear
        echo
        echo "      $M_enter_menu_digits"
        ofp_choose_region
        return
        break
        ;;
    esac
  done
  return
}

ofp() {

  m_name="$(busybox basename "$file" | busybox sed -e 's!.ofp$!!; s!.ops$!!')"

  cd $UKA_WORK/UnpackerSystem
  mkdir "$m_name" 2>/dev/null
  >super_simg
  echo
  printf ".....$M_extracting_images_from\n" "$file"
  echo ".....$M_wait"
  echo
  #busybox cp -f log.txt "$m_name"/log.txt

  python31 $UKA_BIN/OppoDecrypt-main -c mtk "$file" /"$ofp_dir"/"$m_name" 1>log.txt
  if [ -z "$(busybox cat log.txt | busybox tail -3 | busybox grep "ERROR")" -a -s log.txt ]; then
    echo
    printf ".....$M_fw_extracted_to\n" "$UKA_WORK" "$m_name"
    echo
    ofp_exit="10"
  else
    python31 $UKA_BIN/OppoDecrypt-main -c qualcomm "$file" /"$ofp_dir"/"$m_name" 1>log.txt
    if [ -z "$(busybox cat log.txt | busybox tail -3 | busybox grep "ERROR")" -a -s log.txt ]; then
      echo
      printf ".....$M_fw_extracted_to\n" "$UKA_WORK" "$m_name"
      echo
      ofp_exit="10"
    else
      echo
      echo ".....$M_extract_fail"
      echo
    fi
  fi

  busybox cp -f log.txt "$m_name"/log.txt

  #if [ ! -z "$(busybox cat log.txt | busybox grep -E "Files successfully|Done. Extracted")" ]; then
  #echo
  #echo ".....Образы успешно извлечены в $UKA_WORK/UnpackerSystem/$m_name"
  #echo
  #ofp_exit="10"
  #else
  #echo
  #echo ".....Ошибка при извлечении!"
  #echo
  #fi

  check_sup="$(busybox cat log.txt | busybox awk '/super.[0-9]/ { print $5 }' | busybox sed 's!"!!g')"
  if [ "$ofp_exit" == "10" -a ! -z "$check_sup" ]; then
    #>super_simg
    echo
    echo ".....$M_fw_split_super_found"
    if [ "$check_pack" == "0" ]; then
      #i=0
      echo "$check_sup" | while read a; do
        #let i=i+1
        #f="$m_name/super."$i".img"
        f="$m_name/${a}"
        #echo -ne "$f " >> super_simg
        if [ ! -z "$(echo "$a" | busybox grep ".img")" ]; then
          echo -ne "$f " >>super_simg
        #busybox mv "$m_name"/"$a" "$f"
        else
          #busybox mv "$m_name"/"$a".img "$f"
          echo -ne "${f}.img " >>super_simg
        fi
      done

      echo
      echo ".....$M_fw_merging_super"

      echo "simg2img "$(busybox cat super_simg)"$m_name/super.raw.img" >super.sh
      if [ ! -z "$(busybox cat super.sh | busybox awk '/super/ { print $2 }')" ]; then
        chmod 755 super.sh && ./super.sh

        if [ $(echo $?) -eq 0 ]; then
          echo
          echo ".....$M_done_ok"
          echo
        else
          echo
          echo ".....$M_fw_merge_super_fail"
          echo
        fi
      fi
    elif [ "$check_pack" == "1" -a -s "$m_name"/super_map.csv -o "$check_pack" == "1" -a -s "$m_name"/ProFile.xml ]; then
      ofp_choose_region
    else
      echo
      echo ".....$M_fw_no_region_file"
      echo
    fi
  fi
  busybox rm -f super_simg super.sh log.txt pack.sh
  main_menu
  return
}

ofp_extract() {
  echo
  echo "         $M_ot_fw_ofp     "

  ofp_dir="$UKA_WORK/UnpackerSystem"

  echo
  echo "..$M_cd_hint_ofp"
  read b && $b
  if [ $(echo $?) -eq 0 ]; then
    clear
    nd=$(echo $b | busybox awk '{ print $2 }' | busybox sed 's!^/!!')
    echo
    echo ".....$M_searching_files"

    v=$(for a in $(busybox find . -maxdepth 1 -name '*.ofp' -o -name '*.ops' -type f | busybox sed 's!./!!'); do
      echo "$a"
    done | busybox sort -f)

    set -- $v

    if [ ! -z "$v" ]; then
      clear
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
              name_ofp="$(echo "$file" | busybox sed 's!.ofp$!!')"
              file=/"$nd"/"$file"

              if [ -d "$ofp_dir"/"$name_ofp" -a "$ofp_dir"/"$name_ofp" != "$ofp_dir"/ ]; then
                echo
                printf ".....$M_removing_old_dir\n" "$ofp_dir" "$name_ofp"
                busybox rm -rf "$ofp_dir"/"$name_ofp"
              fi
              ofp
              return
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
              ofp_extract
              return
              break
            fi
            break
            ;;
          *)
            clear
            echo
            echo "      $M_enter_menu_digits"
            ofp_extract
            return
            break
            ;;
        esac
      done
    else
      clear
      echo
      printf ".....$M_fw_no_ofp\n" "$nd"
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
    ofp_extract
    return
  fi
  return
}

menu_ofp() {
  echo
  echo "         $M_ot_fw_ofp     "
  echo
  select img in "$M_fw_unpack_ofp" "$M_exit_main" "$M_menu_exit"; do
    case $REPLY in
      #1 ) #clear
      #check_pack=0
      #ofp_extract
      #break ;;
      1)
        clear
        check_pack=1
        ofp_extract
        #aa
        break
        ;;
      2)
        clear
        main_menu
        return
        break
        ;;
      3)
        clear
        break
        ;;
      *)
        clear
        echo
        echo "      $M_enter_menu_digits"
        echo
        menu_ofp
        break
        ;;
    esac
  done
  return
}

pac_extract() {
  echo
  echo "         $M_ot_fw_pac     "

  pac_dir="$UKA_WORK/UnpackerSystem"

  echo
  echo "..$M_cd_hint_pac"
  read b && $b
  if [ $(echo $?) -eq 0 ]; then
    clear
    nd=$(echo $b | busybox awk '{ print $2 }' | busybox sed 's!^/!!')
    echo
    echo ".....$M_searching_files"

    v=$(for a in $(busybox find . -maxdepth 1 -name '*.pac' -type f | busybox sed 's!./!!'); do
      echo "$a"
    done | busybox sort -f)

    set -- $v

    if [ ! -z "$v" ]; then
      clear
      echo
      echo ".....$M_choose_file"
      echo
      select menu in $v "$M_exit_main" "$M_menu_exit"; do
        case $REPLY in
          [1-9]*)
            i="$#"
            j="$#"
            let i=i+1
            let j=j+2
            file=$(echo "$@" | busybox cut -d' ' -f"$REPLY")
            if [ ! -z "$file" -a "$REPLY" -lt "$i" ]; then
              clear
              name_pac="$(echo "$file" | busybox sed 's!.pac$!!')"
              file=/"$nd"/"$file"

              if [ -d "$pac_dir"/"$name_pac" -a "$pac_dir"/"$name_pac" != "$pac_dir"/ ]; then
                echo
                printf ".....$M_removing_old_dir\n" "$pac_dir" "$name_pac"
                busybox rm -rf "$pac_dir"/"$name_pac"
              fi
              echo
              echo "....$M_extracting_images"
              echo
              $UKA_BIN/pacextractor -c "$file" "$pac_dir"/"$name_pac"
              if [ $(echo $?) -eq 0 ]; then
                echo
                echo ".....$M_images_extracted"
                printf ".....$M_saved_to\n" "$pac_dir" "$name_pac"
                echo
              #main_menu
              #return
              else
                echo
                echo "......$M_err_extract_images"
                echo
              #main_menu
              #return
              fi
              #return
              main_menu
              return
              break
            elif [ "$REPLY" == "$i" ]; then
              clear
              main_menu
              return
              break
            elif [ "$REPLY" -eq "$j" ]; then
              clear
              return
              break
            else
              clear
              echo
              echo "      $M_enter_menu_digits"
              pac_extract
              return
              break
            fi
            break
            ;;
          *)
            clear
            echo
            echo "      $M_enter_menu_digits"
            pac_extract
            return
            break
            ;;
        esac
      done
    else
      clear
      echo
      printf ".....$M_fw_no_pac\n" "$nd"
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
    pac_extract
    return
  fi
  return
}

menu_pac() {
  echo
  echo "         $M_ot_fw_pac     "
  echo
  select img in "$M_fw_unpack_pac" "$M_exit_main" "$M_menu_exit"; do
    case $REPLY in
      1)
        clear
        pac_extract
        break
        ;;
      2)
        clear
        main_menu
        return
        break
        ;;
      3)
        clear
        break
        ;;
      *)
        clear
        echo
        echo "      $M_enter_menu_digits"
        echo
        menu_pac
        break
        ;;
    esac
  done
  return
}
