# ============================================================================
# menu.d/51_tools_avb.sh
# Other tools: AVB / vbmeta (read, patch, keys)
#
# This file is sourced by `menu`; it only defines functions (nothing runs on load).
# Functions: menu_avb, apply_vbmeta_patch, read_vbmeta_flags, patch_vbmeta_in_dir, choose_vbmeta_file, show_avb_info, extract_avb_key, generate_avb_key
# ============================================================================

menu_avb() {
  echo
  select img in "Патч vbmeta" "Просмотр структуры AVB файла" "Извлечение публичного ключа подписи AVB" "Создание своего ключа подписи AVB" "Замена публичного ключа в образе" "Подпись boot(recovery).img с выбором ключа" "Выход в главное меню" "Завершение работы"; do
    case $REPLY in
      1)
        clear

        apply_vbmeta_patch() {
          clear
          echo
          echo ".....Ищем значения для патча..."

          read_vbmeta_flags() {
            tru="$(avbtool info_image --image "$file" | busybox awk '/Flags:/ NR == 1 {if($2 == 3) { print $2 }}')"
            rolbak="$(avbtool info_image --image "$file" | busybox awk '/Rollback Index:/ NR == 1 {if($3 == 0) { print $3 }}')"
            return
          }
          #true_vb

          #if [ "$tru" != 3 -o "$rolbak" != 0 ]; then
          real_nd="$(echo /"$nd" | busybox grep -o "/dev/block")"
          if [ -z "$real_nd" ]; then

            file_name="$(echo "$file" | busybox sed 's!.img$!!')"
            file_orig="$file"
            file_path="${file_name}_path.img"
            busybox cp -f "$file_orig" "$file_path"
          #python39 /data/local/binary/bin_system/int.py "$file" "7b" "03"
          #echo '7b: 03' | xxd -r - "$file"
          else
            file_orig="$file"
            file_path="$file"
          fi

          #for vb in "78: $num_path" "74: 00000000" "7c: 00000000"; do

          echo "78: $num_path" | /data/local/binary/xxd -r - "$file_path"

          #done

          if [ $(echo $?) -eq 0 ]; then
            file="$file_path"
            read_vbmeta_flags

            #if [ "$tru" == 3 -a "$rolbak" == 0 ]; then
            if [ -z "$real_nd" ]; then
              echo
              echo ".....Успешно пропатчен /"$nd"/"$file_orig" -> /"$nd"/"$file_path""
              echo ".....Статус патча:  $file_vbm"
              echo
            else
              echo
              echo ".....Успешно пропатчен /"$nd"/"$file_orig""
              echo ".....Статус патча:  $file_vbm"
              echo
            fi
          else
            echo
            echo ".....Ошибка при патче /"$nd"/"$file""
            echo
          #fi
          fi
          #else
          #echo
          #$echo ".....Файл /"$nd"/"$file" уже пропатчен!"
          #echo
          #fi
        }
        patch_vbmeta_in_dir() {
          echo
          echo "..Перейдите в папку где находится файл \"vbmeta.img\", например: cd /sdcard"
          read b && $b
          if [ $(echo $?) -eq 0 ]; then
            clear
            nd=$(echo $b | busybox awk '{ print $2 }' | busybox sed 's!^/!!')

            v=$(for a in $(busybox find . -maxdepth 1 -name "*.img" -type f -o -name "vbmeta*" | busybox sed 's!./!!'); do

              if [ ! -z "$(busybox hexdump -C -n 20 "$a" 2>/dev/null | busybox grep -o "41 56 42 30")" ]; then
                echo "$a"
              fi
            done | busybox sort -f)

            set -- $v

            if [ ! -z "$v" ]; then
              echo
              echo ".....Выберите файл для патча:"
              echo
              select menu in $v "Выход в главное меню"; do
                case $REPLY in
                  [1-9]*)
                    i="$#"
                    let i=i+1
                    file=$(echo "$@" | busybox cut -d' ' -f"$REPLY")
                    if [ ! -z "$file" -a "$REPLY" -lt "$i" ]; then
                      #clear

                      choose_vbmeta_file() {
                        clear
                        v=$(echo "Disable_dm_verity" "Disable_dm_verification" "Disable_dm_verity+Disable_dm_verification")

                        set -- $v
                        echo
                        echo ".....Выберите патч для vbmeta:"
                        echo
                        select menu in $v "Выход в главное меню"; do
                          case $REPLY in
                            [1-9]*)
                              i="$#"
                              let i=i+1
                              file_vbm=$(echo "$@" | busybox cut -d' ' -f"$REPLY")
                              if [ ! -z "$file_vbm" -a "$REPLY" -lt "$i" ]; then
                                if [ "$file_vbm" == "Disable_dm_verity" ]; then
                                  num_path="00000001"
                                  apply_vbmeta_patch
                                elif [ "$file_vbm" == "Disable_dm_verification" ]; then
                                  num_path="00000002"
                                  apply_vbmeta_patch
                                elif [ "$file_vbm" == "Disable_dm_verity+Disable_dm_verification" ]; then
                                  num_path="00000003"
                                  apply_vbmeta_patch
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
                                echo "      Вводите цифры, соответствующие меню."
                                choose_vbmeta_file
                                return
                                break
                              fi
                              break
                              ;;
                            *)
                              clear
                              echo
                              echo "      Вводите цифры, соответствующие меню."
                              choose_vbmeta_file
                              return
                              break
                              ;;
                          esac
                        done
                        return
                      }
                      choose_vbmeta_file
                      #main_menu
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
                      echo "      Вводите цифры, соответствующие меню."
                      patch_vbmeta_in_dir
                      return
                      break
                    fi
                    break
                    ;;
                  *)
                    clear
                    echo
                    echo "      Вводите цифры, соответствующие меню."
                    patch_vbmeta_in_dir
                    return
                    break
                    ;;
                esac
              done
            else
              echo
              echo ....."В папке \"/$nd\" нет файлов \"vbmeta\" для патча."
              echo
              main_menu
              return
            fi
            echo
          else
            echo
            echo .....error: Ошибка перехода в директорию!
            echo
            echo Введите директорию правильно!
            echo
            patch_vbmeta_in_dir
            return
          fi
          return
        }
        patch_vbmeta_in_dir
        break
        ;;
      2)
        clear
        show_avb_info() {
          echo
          echo "..Перейдите в папку где находится файл \"*.img\", например: cd /sdcard"
          read b && $b
          if [ $(echo $?) -eq 0 ]; then
            clear
            echo
            echo ".....Поиск файлов..."
            nd=$(echo $b | busybox awk '{ print $2 }' | busybox sed 's!^/!!')

            v=$(for a in $(busybox find -maxdepth 1 -name "*.img" -o -name '*.win' -type f -o -name "vbmeta*" -a -type l | busybox sed 's!./!!'); do

              #if [ ! -z "$(busybox hexdump -C -n 20 "$a" 2> /dev/null | busybox grep -o "41 56 42 30")" -o ! -z "$(busybox hexdump -C -n 2000 "$a" 2> /dev/null | busybox grep '3a ff 26 ed')" -o ! -z "$(busybox hexdump -C -n 2000 "$a" 2> /dev/null | busybox awk '/00000430/ { print $10$11 }' | busybox grep "53ef")" -o ! -z "$(busybox hexdump -C -n 2000 "$a" 2> /dev/null | busybox grep -o '41 4e 44 52 4f 49 44 21')" -o ! -z "$(busybox hexdump -C -n 2000 "$a" 2> /dev/null | busybox grep -o 'e2 e1 f5 e0')" -o ! -z "$(busybox hexdump -C -n 2000 "$a" 2> /dev/null | busybox grep -o '10 20 f5 f2 ')" ]; then
              echo "$a"
              #fi
            done | busybox sort -f)

            set -- $v

            if [ ! -z "$v" ]; then
              clear
              echo
              echo ".....Выберите файл:"
              echo
              select menu in $v "Выход в главное меню"; do
                case $REPLY in
                  [1-9]*)
                    i="$#"
                    let i=i+1
                    file=$(echo "$@" | busybox cut -d' ' -f"$REPLY")
                    if [ ! -z "$file" -a "$REPLY" -lt "$i" ]; then

                      t="     Файл: /$nd/$file"
                      g=${#t}
                      ggg="$(busybox expr "$g" - 6)"
                      gg="$(busybox seq -s- "$ggg" | busybox tr -d '[:digit:]')"
                      #gg1="$(busybox seq -s- 28 | busybox tr -d '[:digit:]')"
                      clear
                      echo
                      echo
                      echo "    $gg"
                      echo "$t"
                      echo "    $gg"
                      #echo "     ------------------------------"
                      #echo "     Файл: /"$nd"/"$file""
                      #echo "     ------------------------------"
                      echo
                      f_avb=/data/local/binary/avb.txt
                      avbtool info_image --image "$file" &>"$f_avb"
                      if [ ! -z "$(busybox cat "$f_avb" | busybox grep -o "Minimum libavb version:")" ]; then
                        busybox cat "$f_avb"
                      else
                        echo "     Структура AVB не найдена!"
                      fi
                      echo
                      echo "    $gg"
                      echo
                      busybox rm -f "$f_avb"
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
                      echo "      Вводите цифры, соответствующие меню."
                      show_avb_info
                      return
                      break
                    fi
                    break
                    ;;
                  *)
                    clear
                    echo
                    echo "      Вводите цифры, соответствующие меню."
                    show_avb_info
                    return
                    break
                    ;;
                esac
              done
            else
              echo
              echo ....."В папке \"/$nd\" нет файлов \"*.img\""
              echo
              main_menu
              return
            fi
            echo
          else
            echo
            echo .....error: Ошибка перехода в директорию!
            echo
            echo Введите директорию правильно!
            echo
            show_avb_info
            return
          fi
          return
        }
        show_avb_info
        break
        ;;

      3)
        clear
        unset aik_mob
        extract_avb_key() {
          echo
          echo "..Перейдите в папку где находится файл \"*.img\", например: cd /sdcard"
          read b && $b
          if [ $(echo $?) -eq 0 ]; then
            clear
            echo
            echo ".....Поиск файлов..."
            nd=$(echo $b | busybox awk '{ print $2 }' | busybox sed 's!^/!!')

            v=$(for a in $(busybox find . -maxdepth 1 -name "*.img" -o -name "*.win" -type f | busybox sed 's!./!!'); do

              #if [ ! -z "$(busybox hexdump -C -n 20 "$a" 2> /dev/null | busybox grep -o "41 56 42 30")" -o ! -z "$(busybox hexdump -C -n 2000 "$a" 2> /dev/null | busybox grep '3a ff 26 ed')" -o ! -z "$(busybox hexdump -C -n 2000 "$a" 2> /dev/null | busybox awk '/00000430/ { print $10$11 }' | busybox grep "53ef")" -o ! -z "$(busybox hexdump -C -n 2000 "$a" 2> /dev/null | busybox grep -o '41 4e 44 52 4f 49 44 21')" -o ! -z "$(busybox hexdump -C -n 2000 "$a" | busybox grep -o 'e2 e1 f5 e0')" -o ! -z "$(busybox hexdump -C -n 2000 "$a" | busybox grep -o '10 20 f5 f2 ')" ]; then
              echo "$a"
              #fi
            done | busybox sort -f)

            set -- $v

            if [ ! -z "$v" ]; then
              clear
              echo
              echo ".....Выберите файл:"
              echo
              select menu in $v "Выход в главное меню"; do
                case $REPLY in
                  [1-9]*)
                    i="$#"
                    let i=i+1
                    file=$(echo "$@" | busybox cut -d' ' -f"$REPLY")
                    if [ ! -z "$file" -a "$REPLY" -lt "$i" ]; then
                      clear
                      . /data/local/binary/extract_key "$file"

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
                      echo "      Вводите цифры, соответствующие меню."
                      extract_avb_key
                      return
                      break
                    fi
                    break
                    ;;
                  *)
                    clear
                    echo
                    echo "      Вводите цифры, соответствующие меню."
                    extract_avb_key
                    return
                    break
                    ;;
                esac
              done
            else
              echo
              echo ....."В папке \"/$nd\" нет файлов \"*.img\""
              echo
              main_menu
              return
            fi
            echo
          else
            echo
            echo .....error: Ошибка перехода в директорию!
            echo
            echo Введите директорию правильно!
            echo
            extract_avb_key
            return
          fi
          return
        }
        extract_avb_key
        break
        ;;
      4)
        clear
        generate_avb_key() {
          v=$(echo "RSA2048" "RSA4096" "RSA8192")

          set -- $v
          echo
          echo ".....Выберите алгоритм для создания ключа:"
          echo
          select menu in $v "Выход в главное меню"; do
            case $REPLY in
              [1-9]*)
                i="$#"
                let i=i+1
                file=$(echo "$@" | busybox cut -d' ' -f"$REPLY")
                if [ ! -z "$file" -a "$REPLY" -lt "$i" ]; then
                  rs="$(echo "$file" | busybox sed 's!RSA!!')"
                  out_gen_key=/data/local/UnpackerSystem/gen_keys
                  mkdir "$out_gen_key" 2>/dev/null
                  time="$(busybox date +%H_%M_%S)"
                  clear
                  echo
                  echo ".....Создание ключей ${file}_${time}_private.pem и ${file}_${time}_pubkey.pem..."

                  openssl genpkey -algorithm RSA -pkeyopt rsa_keygen_bits:"$rs" -outform PEM -out "$out_gen_key"/"$file"_${time}_private.pem &>/dev/null
                  if [ $(echo $?) -eq 0 ]; then

                    echo
                    echo ".....Успешно создан "$file"_${time}_private.pem "
                    echo ".....Сохранено: "$out_gen_key"/"$file"_${time}_private.pem"

                    avbtool extract_public_key --key "$out_gen_key"/"$file"_${time}_private.pem --output "$out_gen_key"/"$file"_${time}_pubkey.pem
                    if [ $(echo $?) -eq 0 ]; then
                      sleep 1
                      echo
                      echo ".....Успешно создан "$file"_${time}_pubkey.pem"
                      echo ".....Сохранено: "$out_gen_key"/"$file"_${time}_pubkey.pem"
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
                  echo "      Вводите цифры, соответствующие меню."
                  generate_avb_key
                  return
                  break
                fi
                break
                ;;
              *)
                clear
                echo
                echo "      Вводите цифры, соответствующие меню."
                generate_avb_key
                return
                break
                ;;
            esac
          done
          return
        }
        generate_avb_key
        break
        ;;
      5)
        clear
        . /data/local/binary/rem_key
        break
        ;;
      6)
        clear
        . image_sign
        #main_menu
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
        clear
        echo
        echo "      Вводите цифры, соответствующие этому меню."
        menu_avb
        return
        break
        ;;
    esac
  done
  return
}
