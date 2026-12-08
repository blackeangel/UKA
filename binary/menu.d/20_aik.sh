# ============================================================================
# menu.d/20_aik.sh
# Main menu item 2: boot/recovery image repack (AIK-mobile)
#
# This file is sourced by `menu`; it only defines functions (nothing runs on load).
# Functions: my_aik, my_sel_boot, aik_avb, aik_pack, rr, clear_dm, ker_path, del_aik
# ============================================================================

my_aik() {
  if [ -d /data/local/AIK-mobile ]; then
    cd /data/local/AIK-mobile
    echo
    echo "         Меню: AIK-mobile"
    echo
    echo "    Положите boot.img в папку: /data/local/AIK-mobile"
    echo
    select img in "Распаковать boot(recovery)" "Упаковать boot(recovery)" "Удалить AVB/dm-verity" "Патч boot.img(32bit, SAR) для magisk" "Очистка рабочей папки: /data/local/AIK-mobile" "Полное удаление AIK-mobile с телефона" "Выход в главное меню" "Завершение работы"; do
      case $REPLY in
        1)
          clear
          aik_mob="1"
          my_sel_boot() {
            aik_avb() {
              avb_file="$1"
              avb_dir=/data/local/AIK-mobile/split_img
              if [ -d "$avb_dir" ]; then

                avb_full="$(avbtool info_image --image "$avb_file" 2>"$avb_dir"/avb.log)"
                if [ ! -z "$(echo "$avb_full" | busybox grep -o "Image size:")" ]; then

                  #echo "$avb_full" | busybox awk '/Partition Name:/ { print $3 }' > "$avb_dir"/part_name.txt
                  echo "$avb_full" | busybox awk '/Footer version:/,/Chain Partition descriptor:/ {if ($1=="Partition") print $3 }' >"$avb_dir"/part_name.txt
                  echo "$avb_full" >"$avb_dir"/avb.img
                  echo "$avb_full" | busybox awk '/Image size:/ { print $3 }' | busybox head -1 >"$avb_dir"/avb_size.txt

                  if [ ! -s "$avb_dir"/part_name.txt ]; then
                    if [ ! -z "$(ls "$avb_dir" | busybox grep -Eoi 'init_boot' | busybox head -1)" ]; then
                      echo "init_boot" >"$avb_dir"/part_name.txt
                    elif [ ! -z "$(ls "$avb_dir" | busybox grep -Eoi "vendor_'boot" | busybox head -1)" ]; then
                      echo "vendor_boot" >"$avb_dir"/part_name.txt
                    elif [ ! -z "$(ls "$avb_dir" | busybox grep -Eoi "twrp|recovery" | busybox head -1)" ]; then
                      echo "recovery" >"$avb_dir"/part_name.txt
                    else
                      echo "boot" >"$avb_dir"/part_name.txt
                    fi
                  fi

                  echo
                  echo ".....Обнаружена структура AVB!"
                fi
              fi
              return
            }
            cd /data/local/AIK-mobile
            b=$(busybox find . -maxdepth 1 -name '*.img' -o -name '*.sin' -o -name '*.elf' -o -name '*.bin' -o -name '*.win' -o -name '*.lz4' -o -name '*.PARTITION' -type f | busybox sort -f)

            set -- $b

            if [ ! -z "$b" ]; then
              echo
              echo ".....Выберите файл для распаковки:"
              echo
              select menu in $b "Выход в Меню: AIK-mobile"; do
                case $REPLY in
                  [1-9]*)
                    i="$#"
                    let i=i+1
                    file=$(echo "$@" | busybox cut -d' ' -f"$REPLY")
                    if [ ! -z "$file" -a "$REPLY" -lt "$i" ]; then
                      clear
                      outfile=$(echo "$file" | busybox awk -F".lz4" '{ print $1 }')
                      if [ ! -z "$(echo "$file" | busybox grep -o '.lz4$')" ]; then
                        lz4 -df "$file"
                        ./unpackimg.sh "$outfile" && aik_avb "$outfile" && . /data/local/binary/extract_key "$outfile"
                        busybox hexdump -C -n 2000 "$outfile" | busybox grep -o "56 4e 44 52 42 4f 4f 54" >./split_img/name_vndr.txt
                        echo "$outfile" | busybox grep -o "init_boot" >./split_img/name_init.txt

                      elif [ ! -z "$(echo "$file" | busybox grep ".sin$")" ]; then
                        name_sin="$(echo "$file" | busybox sed 's!\.sin$!!')"
                        sony_dump "$PWD" "$file" | tee "$name_sin"_sin.log

                        if [ $(echo $?) -eq 0 ]; then
                          [ -f "$name_sin"_sin.log ] && u="$(busybox cat "$name_sin"_sin.log | busybox awk '/Extracting file/ { print $3 }' | busybox tail -1)"
                          num=${u##*/}
                          busybox mv -f "$num" "$name_sin"_sin.img && ./unpackimg.sh "$name_sin"_sin.img && aik_avb "$name_sin"_sin.img && . /data/local/binary/extract_key "$name_sin"_sin.img
                          busybox hexdump -C -n 2000 "$name_sin"_sin.img | busybox grep -o "56 4e 44 52 42 4f 4f 54" >./split_img/name_vndr.txt
                          echo "$name_sin"_sin.img | busybox grep -o "init_boot" >./split_img/name_init.txt
                        fi

                      else

                        ./unpackimg.sh "$file" && aik_avb "$file" && . /data/local/binary/extract_key "$file"
                        busybox hexdump -C -n 2000 "$file" | busybox grep -o "56 4e 44 52 42 4f 4f 54" >./split_img/name_vndr.txt
                        echo "$file" | busybox grep -o "init_boot" >./split_img/name_init.txt
                      fi
                      main_menu
                      return
                      break
                    elif [ "$REPLY" == "$i" ]; then
                      clear
                      my_aik
                      return
                      break
                    else
                      clear
                      echo
                      echo "      Вводите цифры, соответствующие меню."
                      my_sel_boot
                      return
                      break
                    fi
                    break
                    ;;
                  *)
                    clear
                    echo
                    echo "      Вводите цифры, соответствующие меню."
                    my_sel_boot
                    return
                    break
                    ;;
                esac
              done
            else
              echo
              echo ....."В папке нет файлов для распаковки."
              echo
              my_aik
              return
            fi
            return
          }
          my_sel_boot
          break
          my_aik
          break
          ;;
        2)
          clear
          aik_pack() {
            unset sign_file
            unset sign_print
            unset hash_alg
            pack_file="$(echo "$1" | busybox sed 's!./!!')"
            #pack_file="$1"
            avb_dir=/data/local/AIK-mobile/split_img
            if busybox test -s "$avb_dir"/avb.img; then
              size_orig="$(busybox cat "$avb_dir"/avb_size.txt)"
              check_part_name="$(busybox cat "$avb_dir"/part_name.txt)"
              [ ! -z "$check_part_name" ] && part_name="$check_part_name" || part_name="\" \""
              prop_avb="$(busybox cat "$avb_dir"/avb.img | busybox awk '/    Prop:/ { print "--prop"" "$2":"$4 }' | tr '\n' ' ')"

              check_alg="$(busybox cat "$avb_dir"/avb.img | busybox awk '/^Algorithm:/ { print $2 }')"
              check_hash_alg="$(busybox cat "$avb_dir"/avb.img | busybox awk '/Hash Algorithm:/ { print $3 }')"
              [ ! -z "$check_hash_alg" ] && hash_alg="--hash_algorithm $check_hash_alg"

              #if [ "$check_alg" != "NONE" -a ! -z "$check_alg" ]; then
              # if [ "$check_alg" == "SHA256_RSA2048" ]; then
              # sign_file="--key /data/local/binary/testkey_rsa2048.pem"
              # sign_print="--algorithm $check_alg"
              # elif [ "$check_alg" == "SHA256_RSA4096" ]; then
              #sign_file="--key /data/local/binary/testkey_rsa4096.pem"
              # sign_print="--algorithm $check_alg"

              #elif [ "$check_alg" == "SHA256_RSA8192" ]; then
              #sign_file="--key /data/local/binary/testkey_rsa8192.pem"
              # sign_print="--algorithm $check_alg"
              # fi
              #fi

              if [ "$check_alg" != "NONE" -a ! -z "$check_alg" ]; then
                case "$check_alg" in
                  "SHA256_RSA2048")
                    sign_file="--key /data/local/binary/testkey_rsa2048.pem"
                    sign_print="--algorithm $check_alg"
                    ;;
                  "SHA256_RSA4096")
                    sign_file="--key /data/local/binary/testkey_rsa4096.pem"
                    sign_print="--algorithm $check_alg"
                    ;;

                  "SHA256_RSA8192")
                    sign_file="--key /data/local/binary/testkey_rsa8192.pem"
                    sign_print="--algorithm $check_alg"
                    ;;
                esac
              fi

              echo "avbtool add_hash_footer --image "$pack_file" --partition_size "$size_orig" "$prop_avb"--partition_name "$part_name" "$hash_alg" "$sign_print" "$sign_file"" >"$avb_dir"/avb.sh
              #chmod 755 "$avb_dir"/avb.sh && "$avb_dir"/avb.sh && busybox rm -f "$avb_dir"/avb.sh
              chmod 755 "$avb_dir"/avb.sh && "$avb_dir"/avb.sh
              if [ $(echo $?) -eq 0 ]; then
                echo
                echo ".....Создана минимальная структура AVB!"

                r="$(busybox realpath "$pack_file")"
                nd=${r%/*}

                . /data/local/binary/remove_key "$pack_file" "$avb_dir"/*_pubkey.pem
              else
                echo
                echo ".....Ошибка при создании структуры AVB!"
              fi
            else
              size_img="$(busybox cat "$avb_dir"/*-origsize 2>/dev/null)"
              if [ ! -z "$size_img" ]; then

                size_mb="$(busybox expr "$size_img" / 1024 / 1024)"
              fi
              if [ ! -z "$(echo "$size_mb" | busybox grep -Eow "6|16|24|32|35|40|54|64|96|100|128|192")" ]; then
                size_orig="$(busybox expr "$size_mb" \* 1024 \* 1024)"
                if busybox test "$size_img" -eq "$size_orig"; then
                  busybox truncate -s "$size_orig" "$pack_file" 2>/dev/null
                fi
              fi
            fi
            return
          }
          ./repackimg.sh
          if [ -d ./split_img ]; then
            cd /data/local/AIK-mobile/split_img

            #if [ -s ./part_name.txt ]; then
            #n_part="$(busybox cat ./part_name.txt)"
            #cd ..
            #busybox mv -f ./image-new.img ./"${n_part}"-output.img && aik_pack ./"${n_part}"-output.img
            #else
            check_name_obraz="$(ls | busybox grep -Eoi 'boot|twrp|recovery|magisk|cwm' | busybox head -1)"
            case "$check_name_obraz" in
              "boot") if [ ! -z "$(busybox cat name_vndr.txt | busybox grep -o "56 4e 44 52 42 4f 4f 54")" ]; then
                cd ..
                busybox mv -f ./image-new.img ./vendor_boot-output.img && aik_pack ./vendor_boot-output.img
              elif [ ! -z "$(busybox cat name_init.txt | busybox grep -o "init_boot")" ]; then
                cd ..
                busybox mv -f ./image-new.img ./init_boot-output.img && aik_pack ./init_boot-output.img
              else
                cd ..
                busybox mv -f ./image-new.img ./boot-output.img && aik_pack ./boot-output.img
              fi ;;
              twrp | recovery | cwm)
                cd ..
                busybox mv -f ./image-new.img ./recovery-output.img && aik_pack ./recovery-output.img
                ;;
              "magisk")
                cd ..
                busybox mv -f ./image-new.img ./magisk-output.img && aik_pack ./magisk-output.img
                ;;
              *)
                cd ..
                busybox mv -f ./image-new.img ./unknown-output.img && aik_pack ./unknown-output.img
                ;;
            esac
          #fi
          fi

          my_aik
          break
          ;;

        3)
          clear
          rr() {
            file="$1"
            busybox rm -rf path
            mkdir path && cd path
            bootpatch unpack ../$file 2>../path_dtb.txt
            if [ "$?" -eq "0" ]; then
              echo >>../path_dtb.txt

              #echo
              #echo "...Ищем значения для патча..."
              clear
              for file_path in $(busybox find -maxdepth 1 -name "*dtb"); do
                [ -f $file_path ] && echo
                echo "...Поиск значений для патча в файле: $(echo $file_path | busybox sed "s!./!!")..." && /data/local/binary/bootpatch dtb $file_path patch &>>../path_dtb.txt
              done
              if [ ! -z "$(busybox cat ../path_dtb.txt | busybox grep ".*,avb")" ]; then
                echo >>../path_dtb.txt
                bootpatch repack ../$file 2>>../path_dtb.txt && busybox cp new-boot.img ../boot_noavb.img && busybox rm -rf ../path
                #echo >> ../path_dtb.txt
                echo
                echo "...Успешно завершено, получен файл: \"boot_noavb.img\"!"
                echo
                main_menu
                return
              else
                echo
                echo "...Нет значений для патча!"
                echo
                busybox rm -rf ../path
                main_menu
                return
              fi
            else
              echo
              echo "...Ошибка при распаковке!"
              busybox rm -rf ../path
              main_menu
              return
            fi
          }

          clear_dm() {

            cd /data/local/AIK-mobile
            b=$(busybox find . -maxdepth 1 -name '*.img' -o -name '*.sin' -o -name '*.elf' -o -name '*.bin' -o -name '*.lz4' -type f)

            set -- $b

            if [ ! -z "$b" ]; then
              echo
              echo ".....Выберите файл:"
              echo
              select menu in $b "Выход в Меню: AIK-mobile"; do
                case $REPLY in
                  [1-9]*)
                    i="$#"
                    let i=i+1
                    file=$(echo "$@" | busybox cut -d' ' -f"$REPLY")
                    if [ ! -z "$file" -a "$REPLY" -lt "$i" ]; then
                      clear
                      outfile=$(echo "$file" | busybox awk -F".lz4" '{ print $1 }')
                      if [ ! -z "$(echo "$file" | busybox grep -o '.lz4$')" ]; then
                        lz4 -df "$file"
                        rr "$outfile"
                        return
                      else
                        rr "$file"
                        return
                      fi
                      main_menu
                      return
                      break
                    elif [ "$REPLY" == "$i" ]; then
                      clear
                      my_aik
                      return
                      break
                    else
                      clear
                      echo
                      echo "      Вводите цифры, соответствующие меню."
                      clear_dm
                      return
                      break
                    fi
                    break
                    ;;
                  *)
                    clear
                    echo
                    echo "      Вводите цифры, соответствующие меню."
                    clear_dm
                    return
                    break
                    ;;
                esac
              done
            else
              echo
              echo ....."В папке нет файлов для патчинга."
              echo
              my_aik
              return
            fi
            return
          }
          clear_dm
          break

          my_aik
          break
          ;;
        4)
          clear
          ker_path() {

            cd /data/local/AIK-mobile
            b=$(busybox find . -maxdepth 1 -name '*.img' -type f)

            set -- $b

            if [ ! -z "$b" ]; then
              echo
              echo ".....Выберите файл:"
              echo
              select menu in $b "Выход в Меню: AIK-mobile"; do
                case $REPLY in
                  [1-9]*)
                    i="$#"
                    let i=i+1
                    file=$(echo "$@" | busybox cut -d' ' -f"$REPLY")
                    if [ ! -z "$file" -a "$REPLY" -lt "$i" ]; then
                      clear
                      ker_name="$(echo "$file" | busybox sed 's!^./!!' | busybox awk -F".img" '{ print $1 }')"
                      file="$ker_name".img
                      file1="$ker_name"_path.img
                      busybox cp -f "$file" "$file1"
                      echo
                      python31 /data/local/binary/bin_system/main.py "$file1" 2>ker.txt
                      if [ $(echo $?) -eq 0 ]; then
                        echo
                        echo ".....Успешно пропатчен $file -> $file1"
                        echo
                      else
                        echo
                        busybox cat ker.txt | busybox grep "Exception:"
                        busybox rm -f "$file1"
                        echo
                      fi
                      busybox rm -f ker.txt
                      my_aik
                      return
                      break
                    elif [ "$REPLY" == "$i" ]; then
                      clear
                      my_aik
                      return
                      break
                    else
                      clear
                      echo
                      echo "      Вводите цифры, соответствующие меню."
                      ker_path
                      return
                      break
                    fi
                    break
                    ;;
                  *)
                    clear
                    echo
                    echo "      Вводите цифры, соответствующие меню."
                    ker_path
                    return
                    break
                    ;;
                esac
              done
            else
              echo
              echo ....."В папке нет файлов для патчинга."
              echo
              my_aik
              return
            fi
            return
          }
          ker_path
          break
          my_aik
          break
          ;;
        5)
          clear
          ./cleanup.sh
          my_aik
          break
          ;;
        6)
          clear
          del_aik() {
            echo
            echo -en "\E[31;47;1m"
            echo "     Удалить AIK-mobile с телефона?     "
            echo
            echo -en "\E[37;0m"
            echo -en "\E[37;1m"
            select img in "Да" "Нет" "Выход в главное меню"; do
              case $REPLY in
                1)
                  clear
                  /data/local/AIK-mobile/cleanup.sh
                  /data/local/AIK-mobile/bin/aik --uninstall
                  busybox mount -o rw,remount / 2>/dev/null
                  busybox mount -o rw,remount /system 2>/dev/null
                  busybox find $(echo $PATH | busybox sed 's!:! !g') -name 'aik' -type f | xargs busybox rm -f 2>/dev/null
                  busybox rm -rf /data/local/AIK-mobile /data/adb/modules/aik-mobile 2>/dev/null

                  if [ $(echo $?) -eq 0 ]; then
                    echo
                    echo "     AIK-mobile успешно удалён!"
                    echo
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
                  main_menu
                  break
                  ;;
                *)
                  clear
                  echo
                  echo "      Вводите цифры, соответствующие этому меню."
                  del_aik
                  break
                  ;;
              esac
            done
            return
          }
          del_aik
          break
          ;;
        7)
          clear
          main_menu
          break
          ;;
        8)
          clear
          break
          ;;
        *)
          echo
          echo "     Вводите цифру, соответствующую пунктам Меню: AIK-mobile"
          ;;
      esac
    done
  else
    echo
    #echo -en "\E[31;47;1m"
    echo ".....AIK-mobile не установлен!"
    echo
    #echo -en "\E[37;0m"
    #echo -en "\E[37;1m"

    main_menu
    return
  fi
  return
}
