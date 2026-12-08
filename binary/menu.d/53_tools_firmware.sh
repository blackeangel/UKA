# ============================================================================
# menu.d/53_tools_firmware.sh
# Other tools: qfil, super split, payload.bin, update.app, ozip, md5
#
# This file is sourced by `menu`; it only defines functions (nothing runs on load).
# Functions: menu_qfil_merge, split_super_img, menu_split_super, menu_payload_extract, menu_update_app, menu_ozip, ozip_decrypt_in_dir, menu_md5
# ============================================================================

menu_qfil_merge() {

  free_space="$(busybox df -h /data/local/UnpackerQfil | busybox tail -1 | busybox awk '{ print $(NF-2) }')"
  echo
  echo "     Положите в папку: /data/local/UnpackerQfil все файлы \"super_xx|system_xx|vendor_xx|userdata_xx\" и все файлы \".xml\", начинающиеся на \"rawprogram*\", либо файлы  \"super|system|vendor.img_sparsechunk.*\"."
  echo
  echo "...В /data/local/UnpackerQfil свободно: $free_space"
  echo
  select img in "Склеить" "Выход в главное меню" "Завершение работы"; do
    case $REPLY in
      1)
        clear
        cd /data/local/UnpackerQfil
        >qfil.log
        #name_qfil="system_|vendor_|userdata_|.xml"
        if [ ! -z "$(busybox ls | busybox grep -E "super.img.*[0-9]|system_|vendor_|userdata_|.xml|chunk")" ]; then

          if [ ! -z "$(busybox ls *chunk* 2>/dev/null)" ]; then

            echo
            echo ".....Найдены файлы \"*sparsechunk*\""
            echo
            for name in "super" "system" "vendor" "product"; do
              #name1=$(busybox find . -name "${name}*sparsechunk.*[0-9]" -a ! -name "${name}*sparsechunk.*[0-9][0-9]" | sort -n)
              name1=$(find . -maxdepth 1 -name "${name}*chunk*" | sort -n | busybox grep -v "[0-9][0-9]")
              #name2=$(busybox find . -name "${name}*sparsechunk.*[0-9][0-9]" | sort -n)
              name2=$(find . -maxdepth 1 -name "${name}*chunk*" | sort -n | busybox grep "[0-9][0-9]")
              if [ ! -z "${name1}" ]; then
                mkdir ./output 2>/dev/null

                #name_out=$(echo $name1 | busybox sed 's!./!!' | busybox awk -F"img" '{ print $1 }')
                echo ".....Склейка ${name}_chunk.raw.img..."
                simg2img ${name1} ${name2} ./output/${name}_chunk.raw.img
                if [ "$?" -eq "0" ]; then
                  #echo
                  echo ".....Успешно создан файл ${name}_chunk.raw.img"
                  echo ".....Сохранено в /data/local/UnpackerQfil/output"
                  echo
                else
                  echo
                  echo ".....Ошибка при склейке ${name}_chunk.raw.img!"
                  echo
                fi
              fi
            done

          elif [ ! -z "$(busybox ls super.img*[0-9] 2>/dev/null)" ]; then

            echo
            echo ".....Найдены файлы \"*sparsechunk*\""
            echo
            for name in "super"; do

              name1=$(find . -maxdepth 1 -name "super.img*[0-9]" | sort -n | busybox grep -v "[0-9][0-9]")

              name2=$(find . -maxdepth 1 -name "super.img*[0-9]" | sort -n | busybox grep "[0-9][0-9]")
              if [ ! -z "${name1}" ]; then
                mkdir ./output 2>/dev/null

                echo ".....Склейка ${name}_chunk.raw.img..."
                simg2img ${name1} ${name2} ./output/${name}_chunk.raw.img
                if [ "$?" -eq "0" ]; then
                  #echo
                  echo ".....Успешно создан файл ${name}_chunk.raw.img"
                  echo ".....Сохранено в /data/local/UnpackerQfil/output"
                  echo
                else
                  echo
                  echo ".....Ошибка при склейке ${name}_chunk.raw.img!"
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
                echo ".....Найден файл ${rab_file}"
                echo ".....Склейка $obraz c использованием файла $rab_file..."
                python31 /data/local/binary/bin_system/qfil1.py /data/local/UnpackerQfil/"$rab_file" "$name"
                if [ "$?" -eq "0" ]; then
                  obraz_real="/data/local/UnpackerQfil/$obraz"
                  opla_r=$(busybox hexdump -C -n 20000 "$obraz_real" | busybox grep -o "30 50 4c 41")
                  sparse_super_r=$(busybox hexdump -C -n 20000 "$obraz_real" | busybox grep -o "3a ff 26 ed")
                  size_obraz_r="$(lpdump --slot=0 "$obraz_real" | busybox awk '/Size: / { print $2 }')"
                  if [ ! -z "$opla_r" -a -z "$sparse_super_r" ]; then
                    busybox truncate -s "$size_obraz_r" "$obraz_real"
                    if [ "$?" -eq "0" ]; then
                      echo
                      echo " .....Получен образ \"$obraz\" с размером: $size_obraz_r байт."
                      echo ".....Сохранено в /data/local/UnpackerQfil"
                    else
                      echo
                      echo "Ошибка при корректировке размера $obraz"
                      echo
                    fi
                  else
                    resize_ext4_to_blockcount
                  fi
                else
                  echo ".....Возникла ошибка"
                  echo
                fi
              else
                echo
                echo ".....Нет файла \"$check_name\" в /data/local/UnpackerQfil" >>qfil.log
              fi
            else
              #clear
              echo
              echo ".....Нет нужного файла .xml в /data/local/UnpackerQfil" >>qfil.log
            fi
          done
        else
          echo
          echo ".....Нет файлов для склейки в /data/local/UnpackerQfil"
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
        echo "      Вводите цифры, соответствующие этому меню."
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

            if [ ! -z "$(getprop ro.product.cpu.abilist64)" ]; then
              if [ ! -z "$(busybox hexdump -C -n 2000 "$file" | grep -o "3a ff 26 ed")" ]; then

                echo
                echo "......Конвертация $file -> super.raw.img..."
                echo
                simg2img "$file" /data/local/UnpackerQfil/super.raw.img
                if [ "$?" -eq "0" ]; then
                  file="super.raw.img"
                  . /data/local/binary/ai
                else
                  echo
                  echo ".....Ошибка при конвертации $file"
                  echo
                fi
              else
                . /data/local/binary/ai
              fi
            else
              echo
              echo ".....Разделение super.img не поддерживается на 32-битных прошивках!"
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
            echo "      Вводите цифры, соответствующие меню."
            split_super_img
            return
            break
          fi
          break
          ;;
        *)
          clear
          echo
          echo "      Вводите цифры, соответствующие меню."
          split_super_img
          return
          break
          ;;
      esac
    done
  else
    echo
    echo ....."В папке \"/data/local/UnpackerQfil\" нет подходящего super.img для разделения."
    echo
    main_menu
    return
  fi
  return
}

menu_split_super() {
  echo
  echo "...Положите super.img(raw), который надо разделить, в папку: /data/local/UnpackerQfil"

  free_space="$(busybox df -h /data/local/UnpackerQfil | busybox tail -1 | busybox awk '{ print $(NF-2) }')"
  echo
  echo "...В /data/local/UnpackerQfil свободно: $free_space"
  echo
  select img in "Разделить super.img" "Выход в главное меню" "Завершение работы"; do
    case $REPLY in
      1)
        clear
        cd /data/local/UnpackerQfil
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
        echo "      Вводите цифры, соответствующие этому меню."
        menu_split_super
        break
        ;;
    esac
  done
  return
}

menu_payload_extract() {
  echo
  echo "         Извлечение из payload.bin     "
  echo
  echo "..Перейдите в папку где находится файл \"payload.bin\", например: cd /sdcard"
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
              echo
              echo ".....Очистка /data/local/UnpackerPayload..."
              #echo
              busybox find /data/local/UnpackerPayload/* -maxdepth 1 ! -name "*.bin" -type f -exec busybox rm -f {} \; 2>/dev/null
              echo
              echo ".....Извлечение из /$nd/$file..."
              echo

              if [ -z "$(getprop ro.product.cpu.abilist64)" ]; then
                otadump="otadump7x32"
              else
                otadump="otadump7x64"
              fi

              "$otadump" -c 8 -o /data/local/UnpackerPayload "$file"
              if [ $(echo $?) -eq 0 ]; then
                clear
                echo
                echo ".....Образы успешно извлечены!"
                echo ".....Сохранено в /data/local/UnpackerPayload!"
                echo
              else
                echo
                echo ".....Ошибка при извлечении!"
                echo
                echo ".....Используем старый метод извлечения"
                echo ".....Извлечение из /$nd/$file..."
                echo

                busybox find /data/local/UnpackerPayload/* -maxdepth 1 ! -name "*.bin" -type f -exec busybox rm -f {} \; 2>/dev/null
                payload-dumper -c 8 -o /data/local/UnpackerPayload "$file"
                if [ $(echo $?) -eq 0 ]; then
                  clear
                  echo
                  echo ".....Образы успешно извлечены!"
                  echo ".....Сохранено в /data/local/UnpackerPayload!"
                  echo
                else
                  echo
                  echo ".....Ошибка при извлечении!"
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
              menu_payload_extract
              return
              break
            fi
            break
            ;;
          *)
            clear
            echo
            echo "      Вводите цифры, соответствующие меню."
            menu_payload_extract
            return
            break
            ;;
        esac
      done
    else
      echo
      echo ....."В папке \"/$nd\" нет файлов \".bin\" для извлечения образов."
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
    menu_payload_extract
    return
  fi
  return
}

menu_update_app() {
  echo
  echo "         Извлечение из UPDATE.APP     "
  echo
  echo "..Перейдите в папку где находится файл \"*.app\", например: cd /sdcard"
  read b && $b
  if [ $(echo $?) -eq 0 ]; then
    clear
    #dir_dat=/data/local/binary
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
              echo
              echo ".....Извлечение из /$nd/$file..."
              echo
              python31 /data/local/binary/bin_system/splitapp_v2.py -f "$file" -o /data/local/UnpackerUpdateApp

              if [ $(echo $?) -eq 0 ]; then
                cd /data/local/UnpackerUpdateApp
                napp=$(busybox find -name "super_[0-9].img" -type f | sort -n)
                if [ ! -z "$napp" ]; then
                  echo
                  echo ".....Склеиваем разбитый на части super.img..."
                  simg2img ${napp} super.raw.img
                  if [ $(echo $?) -eq 0 ]; then
                    echo
                    echo ".....Образы успешно извлечены!"
                    echo ".....Сохранено в /data/local/UnpackerUpdateApp!"
                    echo
                  else
                    echo
                    echo ".....Ошибка при склеивании!"
                    echo
                  fi
                else
                  echo
                  echo ".....Образы успешно извлечены!"
                  echo ".....Сохранено в /data/local/UnpackerUpdateApp!"
                  echo
                fi
              else
                echo
                echo ".....Ошибка при извлечении!"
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
              echo "      Вводите цифры, соответствующие меню."
              menu_update_app
              return
              break
            fi
            break
            ;;
          *)
            clear
            echo
            echo "      Вводите цифры, соответствующие меню."
            menu_update_app
            return
            break
            ;;
        esac
      done
    else
      echo
      echo ....."В папке \"/$nd\" нет файлов \".app\" для извлечения образов."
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
    menu_update_app
    return
  fi
  return
}

menu_ozip() {
  cd
  echo
  echo "...Перейдите в папку где находятся файлы: \".ozip\", например: cd /sdcard"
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
                echo
                python31 /data/local/binary/bin_system/ozipdecrypt.py "$file"
                if [ $(echo $?) -eq 0 ]; then
                  echo
                  echo ".....Успешно завершено!"
                  echo
                else
                  echo
                  echo ".....error: Возникла ошибка!"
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
                echo "      Вводите цифры, соответствующие меню."
                ozip_decrypt_in_dir
                return
                break
              fi
              break
              ;;
            *)
              clear
              echo
              echo "      Вводите цифры, соответствующие меню."
              ozip_decrypt_in_dir
              return
              break
              ;;
          esac
        done
      else
        echo
        echo ".....В папке \"$nd\" нет файлов \".ozip\"."
        echo
        main_menu
        return
      fi
      return
    }
    ozip_decrypt_in_dir
  else
    echo
    echo ".....error: Ошибка перехода в директорию!"
    echo
    echo "Введите директорию правильно!"
    echo
    menu_ozip
    return
  fi
  return
}

menu_md5() {
  echo
  echo "         Создание tar.md5     "
  echo
  echo "..Перейдите в папку где находится файл \"*.img\" или \"*.zip\", например: cd /sdcard"
  read b && $b
  if [ $(echo $?) -eq 0 ]; then
    clear
    dir_dat=/data/local/binary
    nd=$(echo $b | busybox awk '{ print $2 }')
    v=$(busybox find . -maxdepth 1 -name '*.img' -o -name '*.lz4' 2>/dev/null | busybox sed 's!./!!')

    set -- $v

    if [ ! -z "$v" ]; then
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
              file_tar="$file".tar
              file_name="$(echo "$file" | busybox sed 's!\.[^.]*$!!')"
              busybox tar -cf "$file".tar "$file" && busybox md5sum "$file_tar" >>"$file_tar" && busybox mv "$file_tar" "$file_tar".md5
              if [ $(echo $?) -eq 0 ]; then
                echo
                echo ".....Успешно создан файл: "$file_tar".md5"
                echo
              else
                echo
                echo ".....Ошибка при создании "$file_tar".md5!"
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
              echo "      Вводите цифры, соответствующие меню."
              menu_md5
              return
              break
            fi
            break
            ;;
          *)
            clear
            echo
            echo "      Вводите цифры, соответствующие меню."
            menu_md5
            return
            break
            ;;
        esac
      done
    else
      echo
      echo ....."В папке \"$nd\" нет файлов \".img\" для конвертации."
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
    menu_md5
    return
  fi
  return
}
