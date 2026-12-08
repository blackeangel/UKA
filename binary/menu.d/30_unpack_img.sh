# ============================================================================
# menu.d/30_unpack_img.sh
# Main menu item 3: unpack .img
#
# This file is sourced by `menu`; it only defines functions (nothing runs on load).
# Functions: my_system, my_sin, qqq, se_img, my_super, unpack_my_d, my_new
# ============================================================================

my_system() {
  cd /data/local/UnpackerSystem

  #clear
  dir_dat=/data/local/binary
  #b=/data/local/UnpackerSuper
  #nd=$(echo $b | busybox awk '{ print $2 }' | busybox sed 's!^/!!')
  v=$(for a in $(busybox find . -maxdepth 1 -name '*.img' -type f | busybox sed 's!./!!'); do

    ext_check "$a"

    if [ $(echo $?) -eq 0 ]; then
      echo "$a"
    fi
  done | busybox sort -f)

  set -- $v

  if [ ! -z "$v" ]; then
    echo
    echo ".....Находимся в папке: /$nd"
    echo ".....Выберите файл для распаковки:"
    echo
    select menu in $v "Выход в главное меню"; do
      case $REPLY in
        [1-9]*)
          i="$#"
          let i=i+1
          file=$(echo "$@" | busybox cut -d' ' -f"$REPLY")
          if [ ! -z "$file" -a "$REPLY" -lt "$i" ]; then
            clear
            file=/"$nd"/"$file"
            . ${dir_dat}/unpack_img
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
            my_system
            return
            break
          fi
          break
          ;;
        *)
          clear
          echo
          echo "      Вводите цифры, соответствующие меню."
          my_system
          return
          break
          ;;
      esac
    done
  else
    echo
    echo ".....В папке: /$nd нет образов \".img\" для распаковки."
    echo
    main_menu
    return
  fi
  return
}

my_sin() {
  if [ ! -z "$(echo "$file" | busybox grep ".sin$")" ]; then

    name_sin="$(busybox basename ${file%.*})"

    sony_dump "$PWD" "$file"
    if [ $(echo $?) -eq 0 ]; then
      num="$(busybox find -maxdepth 1 | busybox grep -Ev ".sin$|.crt$|.img$|.log$" | busybox grep "$name_sin")"
      busybox mv -f "$num" "$name_sin"_sin.img && file=/"$nd"/"$name_sin"_sin.img

      ext_check "$file"

      if [ "$(echo $?)" -eq "0" ]; then

        . ${dir_dat}/unpack_img
      else
        echo
        echo ".....Успешно завершена конвертация!"
        echo ".....Получен файл $file"
        echo
        echo "...Файл имеет нулевой размер или неподдерживаемый формат, дальнейшая распаковка невозможна!"
        echo
      fi
    fi
  else
    ext_check "$file"
    if [ "$(echo $?)" -eq "0" ]; then
      . ${dir_dat}/unpack_img
    else
      echo
      echo "...Файл имеет нулевой размер или неподдерживаемый формат, дальнейшая распаковка невозможна!"
      echo
    fi
  fi
  return
}

qqq() {
  free_space="$(busybox df -h "$PWD" | busybox tail -1 | busybox awk '{ print $(NF-2) }')"
  free_data="$(busybox df -h /data | busybox tail -1 | busybox awk '{ print $(NF-2) }')"
  #echo "...В /${nd} свободно: $free_space"
  echo -e "\033[33;1m...В /${nd} свободно: $free_space \033[0m"
  if [ "$free_space" != "$free_data" ]; then
    #echo "...В /data свободно: $free_data"
    echo -e "\033[33;1m...В /data свободно: $free_data \033[0m"
  fi
  return
}

se_img() {
  #clear
  #echo
  #echo ".....Поиск..."

  v=$(for a in $(busybox cat "$dir_dat"/sel.txt); do
    if [ -z "$(busybox cat "$dir_dat"/sel1.txt | busybox grep "$a" 2>/dev/null)" ]; then
      echo "$a"
    fi
  done)

  set -- $v

  if [ ! -z "$v" -o -z "$(busybox diff "$dir_dat"/sel.txt "$dir_dat"/sel1.txt)" ]; then
    #clear
    if [ -s "$dir_dat"/sel1.txt ]; then
      echo
      echo -e "\033[33;1m.....Выбранные файлы: \033[0m"
      echo
    else
      echo
      echo -e "\033[33;1m.....Нет выбранных файлов \033[0m"
    #echo
    fi
    busybox cat "$dir_dat"/sel1.txt | while read s; do
      echo -e "\033[33;1m  $s \033[0m"
    done
    if [ -z "$(busybox diff "$dir_dat"/sel.txt "$dir_dat"/sel1.txt)" ]; then
      echo
      echo ".....Выбраны все возможные файлы"
      echo
    else
      echo
      echo ".....Выберите файл:"
      echo
    fi
    select menu in $v "Очистить выбор" "Распаковать выбранные образы" "Выход в главное меню" "Завершение работы"; do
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
            echo "$file" >>"$dir_dat"/sel1.txt
            busybox sort -f "$dir_dat"/sel1.txt >"$dir_dat"/sel1.tmp
            busybox mv -f "$dir_dat"/sel1.tmp "$dir_dat"/sel1.txt

            se_img
            return
            break
          elif [ "$REPLY" == "$k" ]; then
            clear
            >"$dir_dat"/sel1.txt
            se_img
            return
            break
          elif [ "$REPLY" == "$i" ]; then
            clear

            busybox cat "$dir_dat"/sel1.txt | while read bin; do
              if [ ! -z "$(busybox hexdump -C -n 20000 /"$nd"/"$bin" | busybox grep -o "30 50 4c 41")" -a "$nd" == "data/local/UnpackerSuper" ]; then
                echo
                echo -e "\033[33;1m.....Пропущена распаковка "$bin" \033[0m"
                unset file
                continue
              else
                file=/"$nd"/"$bin"
              fi
              my_sin
              qqq
            done
            >"$dir_dat"/sel1.txt
            se_img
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
            echo "      Вводите цифры, соответствующие меню."
            se_img
            return
            break
          fi
          break
          ;;
        *)
          clear
          echo
          echo "      Вводите цифры, соответствующие меню."
          se_img
          return
          break
          ;;
      esac
    done
  else
    clear
    echo
    echo ....."Нет образов для выбора!"
    echo
    main_menu
    return
  fi
  return
}

my_super() {

  dir_dat=/data/local/binary

  if [ "$nd" == "data/local/UnpackerSystem" ]; then
    cd /"$nd" && echo "$nd" >"$dir_dat"/last.txt
  elif [ "$nd" == "data/local/UnpackerSuper" ]; then
    cd /"$nd" && echo "$nd" >"$dir_dat"/last.txt
  elif [ "$nd" == "data/local/UnpackerPayload" ]; then
    cd /"$nd" && echo "$nd" >"$dir_dat"/last.txt
  elif [ "$nd" == "data/local/UnpackerSystem/uka_backup" -a -d /"$nd" ]; then
    cd /"$nd" && echo "$nd" >"$dir_dat"/last.txt
  elif [ "$nd" == "data/local/UnpackerQfil" -a -d /"$nd" ]; then
    cd /"$nd" && echo "$nd" >"$dir_dat"/last.txt
  elif [ "$nd" == "$(busybox cat "$dir_dat"/last.txt 2>/dev/null)" -a -d /"$nd" ]; then
    cd /"$nd" && echo "$nd" >"$dir_dat"/last.txt
  fi

  #dir_dat=/data/local/binary
  #b=/data/local/UnpackerSuper
  #nd=$(echo $b | busybox awk '{ print $2 }' | busybox sed 's!^/!!')

  echo
  echo ".....Поиск образов..."
  v=$(busybox find . -maxdepth 1 -name '*.img' -o -name '*.zst' -o -name '*.PARTITION' -type f -o -name '*.sin' -o -name '*.win' -o -name "*.ubi" -o -name "*.ubifs" -type f | busybox sed 's!./!!' | while read a; do

    ext_check $a

    if [ $(echo $?) -eq 0 ]; then
      echo "$a"
    fi
  done | busybox sort -f | tee "$dir_dat"/sel.txt)

  set -- $v

  if [ ! -z "$v" -a "$PWD" == "/$nd" -a "$PWD" != "/" ]; then
    clear
    free_space="$(busybox df -h "$PWD" | busybox tail -1 | busybox awk '{ print $(NF-2) }')"
    free_data="$(busybox df -h /data | busybox tail -1 | busybox awk '{ print $(NF-2) }')"
    echo
    echo "...Находимся в папке: /$nd"
    echo "...В /${nd} свободно: $free_space"
    if [ "$free_space" != "$free_data" ]; then
      echo "...В /data свободно: $free_data"
    fi

    >"$dir_dat"/sel1.txt
    echo
    echo ".....Выберите файл для распаковки:"
    echo
    select menu in $v "Выбрать несколько образов для распаковки" "Распаковать все образы" "Выход в главное меню" "Завершение работы"; do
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
            my_sin
            main_menu
            return
            break
          elif [ "$REPLY" -eq "$p" ]; then
            clear
            se_img
            return
            break
          elif [ "$REPLY" -eq "$i" ]; then
            clear
            for bin in "$@"; do
              if [ ! -z "$(busybox hexdump -C -n 20000 /"$nd"/"$bin" | busybox grep -o "30 50 4c 41")" -a "$nd" == "data/local/UnpackerSuper" ]; then
                echo
                echo -e "\033[33;1m.....Пропущена распаковка "$bin" \033[0m"
                unset file
                continue
              else
                file=/"$nd"/"$bin"
              fi
              my_sin
              qqq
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
            echo "      Вводите цифры, соответствующие меню."
            my_super
            return
            break
          fi
          break
          ;;
        *)
          clear
          echo
          echo "      Вводите цифры, соответствующие меню."
          my_super
          return
          break
          ;;
      esac
    done
  else
    echo
    echo ".....В папке: /$nd нет поддерживаемых образов \".img\" для распаковки."
    echo
    main_menu
    return
  fi
  return
}

unpack_my_d() {

  cd
  echo
  echo "...Перейдите в папку где находятся файлы: \".img\", например: cd /sdcard"
  read b && $b
  if [ $(echo $?) -eq 0 ]; then
    clear
    echo
    echo ".....Поиск образов..."

    dir_dat=/data/local/binary
    nd=$(echo $b | busybox awk '{ print $2 }' | busybox sed 's!^/!!') && echo "$nd" >/data/local/binary/last.txt
    v=$(for a in $(busybox find . -maxdepth 1 -name '*.img' -o -name '*.zst' -o -name '*.sin' -o -name '*.win' -o -name "*.ubi" -o -name "*.ubifs" -o -name '*.PARTITION' -type f -o -iname "*super" -type l | busybox sed 's!./!!'); do

      ext_check $a

      if [ $(echo $?) -eq 0 ]; then
        echo "$a"
      fi
    done | busybox sort -f | tee "$dir_dat"/sel.txt)

    set -- $v

    if [ ! -z "$v" ]; then
      clear
      free_space="$(busybox df -h "$PWD" | busybox tail -1 | busybox awk '{ print $(NF-2) }')"
      free_data="$(busybox df -h /data | busybox tail -1 | busybox awk '{ print $(NF-2) }')"
      echo
      echo "...Находимся в папке: /$nd"
      echo "...В /${nd} свободно: $free_space"
      if [ "$free_space" != "$free_data" ]; then
        echo "...В /data свободно: $free_data"
      fi

      >"$dir_dat"/sel1.txt

      echo
      echo ".....Выберите файл для распаковки:"
      echo
      select menu in $v "Выбрать несколько образов для распаковки" "Распаковать все образы" "Выход в главное меню" "Завершение работы"; do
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

              my_sin
              main_menu
              return
              break
            elif [ "$REPLY" -eq "$p" ]; then
              clear
              se_img
              return
              break
            elif [ "$REPLY" -eq "$i" ]; then
              clear
              for bin in "$@"; do
                if [ ! -z "$(busybox hexdump -C -n 20000 /"$nd"/"$bin" | busybox grep -o "30 50 4c 41")" -a "$nd" == "data/local/UnpackerSuper" ]; then
                  echo
                  echo -e "\033[33;1m.....Пропущена распаковка "$bin" \033[0m"
                  unset file
                  continue
                else
                  file=/"$nd"/"$bin"
                fi
                my_sin
                qqq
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
              echo "      Вводите цифры, соответствующие меню."
              unpack_my_d
              return
              break
            fi
            break
            ;;
          *)
            clear
            echo
            echo "      Вводите цифры, соответствующие меню."
            unpack_my_d
            return
            break
            ;;
        esac
      done
    else
      echo
      echo ".....В папке: /$nd нет поддерживаемых образов \".img\" для распаковки."
      echo
      main_menu
      return
    fi
    echo
  else
    echo
    echo ".....error: Ошибка перехода в директорию!"
    echo
    echo "Введите директорию правильно!"
    echo
    unpack_my_d
    return
  fi
  return
}

my_new() {

  echo
  echo "      Меню: Распаковка .img"
  echo
  select menu in "Распаковка .img из папки: /data/local/UnpackerSystem" "Распаковка .img из папки: /data/local/UnpackerSuper" "Распаковка .img из папки: /data/local/UnpackerPayload" "Распаковка .img из папки: /data/local/UnpackerSystem/uka_backup" "Распаковка .img из папки: /data/local/UnpackerQfil" "Распаковка .img из последней использованной папки" "Ввести путь к папке с образом .img" "Выход в главное меню" "Завершение работы"; do
    case $REPLY in
      1)
        clear
        nd=data/local/UnpackerSystem
        #my_system
        my_super
        return
        main_menu
        return
        break
        ;;
      2)
        clear
        nd=data/local/UnpackerSuper
        my_super
        return
        main_menu
        return
        break
        ;;
      3)
        clear
        nd=data/local/UnpackerPayload
        my_super
        return
        main_menu
        return
        break
        ;;
      4)
        clear
        nd=data/local/UnpackerSystem/uka_backup
        my_super
        return
        main_menu
        return
        break
        ;;
      5)
        clear
        nd=data/local/UnpackerQfil
        my_super
        return
        main_menu
        return
        break
        ;;
      6)
        clear
        last_dir="$(busybox cat /data/local/binary/last.txt 2>/dev/null | busybox sed 's!^/!!')"
        if [ ! -z "$last_dir" -a -d /"$last_dir" ]; then
          nd="$last_dir"
          my_super
          return
          main_menu
          return
        else
          echo
          echo ".....Последняя папка ещё не была определена!"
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

        unpack_my_d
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
        echo "      Вводите цифры, соответствующие меню."
        my_new
        break
        ;;
    esac
  done
  return
}
