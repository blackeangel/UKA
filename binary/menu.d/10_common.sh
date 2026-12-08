# ============================================================================
# menu.d/10_common.sh
# Shared helpers: free space, output folder, size questions, filesystem checks
#
# This file is sourced by `menu`; it only defines functions (nothing runs on load).
# Functions: free_place, nn1, inf_space_menu, qsn, nn, nnnnn, check_status, check_size_img, ext_check, ext_checkkk, ext_check_super, check_mount, my_size_add, fff_add, my_size, fff
# ============================================================================

free_place() {
  unset get_size
  unset get_size_print

  echo
  echo
  echo ".....Введите желаемый размер свободного места для собираемого образа в мегабайтах:"
  echo
  read a && set -- "$a"
  if [ $(echo $?) -eq 0 ]; then
    if busybox test "$(busybox expr "$a" \* "1" 2>/dev/null)"; then
      get_size="$(busybox expr "$a" \* 1024 \* 1024 / 4096 \* 4096)"
      get_size_print="$a"
      set -- "$get_size"
    else
      get_size="0"
      get_size_print="0"
      set -- "$get_size"
    fi
  else
    echo
    echo ".....Ошибка!"
    echo
  fi
  clear
  echo
  echo ".....Установлен желаемый размер свободного места для собираемого образа ~ "$get_size_print" mb"
  echo
  return
}

nn1() {

  echo
  echo "     Выбор папки сохранения образа    "
  echo "     -----------------------------    "
  echo
  echo ".....При вводе 0, папка сохранения: /data/local/UnpackerSuper/output"
  echo ".....При вводе 1, папка сохранения: /data/local/UnpackerSuper"
  echo ".....Введите 0, 1, или свой путь к папке сохранения образа..."
  #echo "  например: 0"
  #echo "  например: /sdcard/test"
  #echo "  пример ввода: /storage/F960-18E7"
  echo
  read h && if [ "$h" = "0" ]; then
    outdir=/data/local/UnpackerSystem
    set -- $outdir

    clear
    echo
    echo "     Установлена папка сохранения выходного образа:"
    echo "     $outdir"
  elif [ "$h" = "1" ]; then
    outdir=/data/local/UnpackerSuper
    set -- $outdir

    clear
    echo
    echo "     Установлена папка сохранения выходного образа:"
    echo "     $outdir"
  elif [ -d "$h" ]; then
    outdir=$h
    set -- $outdir

    clear
    echo
    echo "     Установлена папка сохранения выходного образа:"
    echo "     $outdir"
  else
    clear
    echo
    echo ".....Папки сохранения не существует!"
    nn
    return
  fi
  return
}

inf_space_menu() {
  free_space="$(busybox df -h "$outdir" | busybox tail -1 | busybox awk '{ print $(NF-2) }')"
  echo "    В папке свободно: "$free_space""
  return
}

qsn() {
  if [ -f /data/local/binary/path_list.txt ]; then
    v=$(for a in $(busybox cat /data/local/binary/path_list.txt); do

      echo "$a"
    done | busybox sort -f)

    set -- $v

    if [ ! -z "$v" ]; then
      clear
      echo
      echo ".....Выберите выходную папку из списка в файле /data/local/binary/path_list.txt: "
      echo
      select menu in $v "/data/local/UnpackerSystem"; do
        case $REPLY in
          [1-9]*)
            i="$#"
            #j="$#"
            let i=i+1
            #let j=j+2
            file=$(echo "$@" | busybox cut -d' ' -f"$REPLY")
            if [ ! -z "$file" -a "$REPLY" -lt "$i" ]; then
              if [ -d "$file" ]; then
                clear
                outdir="$file"
                set -- $outdir

              else
                clear
                outdir="/data/local/UnpackerSystem"
                set -- $outdir
                echo
                echo ".....Папки $file не существует!"
              fi
              return
              break
            elif [ "$REPLY" == "$i" ]; then
              clear
              #main_menu
              outdir="/data/local/UnpackerSystem"
              set -- $outdir
              return
              break
            else
              clear
              #echo
              #echo "      Вводите цифры, соответствующие меню."
              outdir="/data/local/UnpackerSystem"
              set -- $outdir
              return
              break
            fi
            break
            ;;
          *)
            clear
            #echo
            #echo "      Вводите цифры, соответствующие меню."
            outdir="/data/local/UnpackerSystem"
            set -- $outdir
            return
            break
            ;;
        esac
      done
    else
      clear
      echo
      echo ....."В файле path_list.txt нет записанных путей."
      echo
      outdir="/data/local/UnpackerSystem"
      set -- $outdir
      return
    fi
  else
    clear
    echo
    echo ....."Нет файла /data/local/binary/path_list.txt!"
    echo
    outdir="/data/local/UnpackerSystem"
    set -- $outdir
    return
  fi
  return
}

nn() {

  echo
  echo "     Выбор папки сохранения образа    "
  echo "     -----------------------------    "
  echo
  #echo ".....При вводе 0, папка сохранения: /data/local/UnpackerSystem"
  echo ".....При нажатии \"Enter\", папка сохранения /data/local/UnpackerSystem..."
  echo ".....При вводе 0, выбор папки из списка в файле /data/local/binary/path_list.txt..."
  echo
  echo ".....Нажмите \"Enter\", введите 0 или свой путь к папке сохранения образа..."
  echo
  read h && if [ "$h" = "0" ]; then

    qsn #функция выбора папки из списка.
    #set -- $outdir
    #mkdir "$outdir" 2> /dev/null

    #clear
    echo
    echo "    Установлена папка сохранения выходного образа:"
    echo "    $outdir"
    inf_space_menu
  elif [ -d "$h" -o -d /"$h" -a ! -z "$h" ]; then
    outdir=/"$(echo "$h" | busybox sed 's!^/!!')"
    set -- $outdir
    make_ext4fs -l 10485760 "$outdir"/testuka >/dev/null
    if busybox test -s "$outdir"/testuka; then

      clear
      echo
      echo "    Установлена папка сохранения выходного образа:"
      set -- $outdir
      echo "    $outdir"
      inf_space_menu
      busybox rm -f "$outdir"/testuka 2>/dev/null
    else
      clear
      echo
      echo "    \"$outdir\" недоступен для сохранения образа!"
      echo
      echo "    Установлена папка сохранения выходного образа:"
      outdir=/data/local/UnpackerSystem
      set -- $outdir
      mkdir "$outdir" 2>/dev/null
      echo "    $outdir"
      inf_space_menu
      busybox rm -f "$outdir"/testuka 2>/dev/null
    fi
  else
    clear
    echo
    echo "....Внимание! Папки сохранения не существует!"
    echo
    echo "    Установлена папка сохранения выходного образа:"
    outdir=/data/local/UnpackerSystem
    set -- $outdir
    mkdir "$outdir" 2>/dev/null
    echo "    $outdir"
    inf_space_menu
    return
  fi
  return
}

nnnnn() {

  echo
  echo "     Выбор папки сохранения образа    "
  echo "     -----------------------------    "
  echo
  echo ".....При вводе 0, папка сохранения: /data/local/UnpackerSystem"
  echo ".....Введите 0, или свой путь к папке сохранения образа..."
  echo
  read h && if [ "$h" = "0" ]; then
    outdir=/data/local/UnpackerSystem
    set -- $outdir

    clear
    echo
    echo "     Установлена папка сохранения выходного образа:"
    echo "     $outdir"
  elif [ -d "$h" -o -d /"$h" ]; then
    outdir=/"$(echo "$h" | busybox sed 's!^/!!')"
    set -- $outdir
    make_ext4fs -l 10485760 "$outdir"/testuka >/dev/null
    #if [ $(echo $?) -eq 0 ]; then
    if busybox test -s "$outdir"/testuka; then

      clear
      echo
      echo "     Установлена папка сохранения выходного образа:"
      set -- $outdir
      echo "     $outdir"
      busybox rm -f "$outdir"/testuka 2>/dev/null
    else
      clear
      echo
      echo "    \"$outdir\" недоступен для сохранения образа!"
      echo
      echo "    Установлена папка сохранения выходного образа:"
      outdir=/data/local/UnpackerSystem
      set -- $outdir
      echo "    $outdir"
      busybox rm -f "$outdir"/testuka 2>/dev/null
    fi
  else
    outdir="$h"
    set -- $outdir

    clear
    echo
    echo ".....Error! Папки сохранения не существует!"
    nnnnn
    return
  fi
  return
}

check_status() {

  make_ext4fs -s -J -T -1 -l "$i" -a /"$pack_d" tmp.img "$pack_d" &>/dev/null
  if [ $(echo $?) -eq 0 ]; then
    gg=1
    return
  else
    gg=0
    return
  fi
  return
}

check_size_img() {
  #cd /data/local/UnpackerSystem
  echo
  echo ".....Определение размера для сборки..."
  echo

  #i="$(avbtool add_hashtree_footer --partition_size "$(busybox expr $(busybox du -s "$pack_d" | busybox awk '{ print $1 }') \* 1024)" --do_not_generate_fec --calc_max_image_size)"

  if [ "$erof" == "2" ]; then

    i=$(busybox cat "$config"/"$pack_d"_size.txt)
  else
    i="$(busybox expr $(busybox du -s "$pack_d" | busybox awk '{ print $1 }') \* 1024)"
  fi

  #i=$(busybox cat "$config"/"$pack_d"_size.txt)

  while check_status &>/dev/null; do
    if [ "$gg" -eq 1 ]; then
      if busybox test -s "$config"/"$pack_d"_avb.img; then
        c="$(avbtool add_hashtree_footer --partition_size "$i" --do_not_generate_fec --calc_max_image_size)"
        v="$(avbtool add_hashtree_footer --partition_size "$c" --do_not_generate_fec --calc_max_image_size)"

        until busybox test "$i" -lt "$v"; do
          v="$(busybox expr "$v" \+ "$get_add")"
          c="$(busybox expr "$c" \+ "$get_add")"
        done
        size_new="$(busybox expr "$c" / 4096 \* 4096 \+ "$get_size")"
      else
        size_new="$(busybox expr "$i" / 4096 \* 4096 \+ "$get_size")"
      fi
      busybox rm -f tmp.img
      break
    else
      i="$(busybox expr "$i" \+ "$get_add")"
    fi
  done
  return
}

ext_check() {
  file_ext="$1"

  if [ ! -z "$(busybox hexdump -C -n 20000 "$file_ext" | busybox grep -Eo '3a ff 26 ed|30 50 4c 41|4d 4f 54 4f|e2 e1 f5 e0|28 b5 2f fd|55 42 49 23|10 20 f5 f2' 2>/dev/null)" -o ! -z "$(busybox hexdump -C -n 2000 "$file_ext" | busybox awk '/00000430/ { print $10$11 }' | busybox grep "53ef")" -o ! -z "$(busybox hexdump -C -n 2000 "$file_ext" | busybox grep -o "[.]cms" 2>/dev/null)" ]; then
    if [ -z "$(echo "$file_ext" | busybox grep -o "\-cow.img")" ]; then
      return 0
    else
      return 1
    fi
    return 0
  else
    return 1
  fi
  return
}

ext_checkkk() {
  file_ext="$1"

  if [ ! -z "$(busybox hexdump -C -n 2000 "$file_ext" | busybox grep '3a ff 26 ed')" -o ! -z "$(busybox hexdump -C -n 2000 "$file_ext" | busybox awk '/00000430/ { print $10$11 }' | busybox grep "53ef")" -o ! -z "$(busybox hexdump -C -n 20000 "$file_ext" | busybox grep -o "30 50 4c 41")" -o ! -z "$(busybox hexdump -C -n 20000 "$file_ext" | busybox grep -o "4d 4f 54 4f" 2>/dev/null)" -o ! -z "$(busybox hexdump -C -n 2000 "$file_ext" | busybox grep -o "[.]cms" 2>/dev/null)" ]; then
    return 0
  else
    return 1
  fi
  return
}

ext_check_super() {
  file_ext="$1"
  if [ ! -z "$(busybox hexdump -C -n 2000 "$file_ext" | busybox grep '3a ff 26 ed')" -o ! -z "$(busybox hexdump -C -n 2000 "$file_ext" | busybox awk '/00000430/ { print $10$11 }' | busybox grep "53ef")" ]; then
    return 0
  else
    return 1
  fi
  return
}

check_mount() {
  [ -z "$(busybox mount | busybox grep "/data/local" | busybox grep -vi "AIK")" ] && return 0 || return 1
}

my_size_add() {
  clear
  real_size_orig="$(cat "$config"/"$pack_d"_size.txt)"
  real_size_orig_mb=$(busybox expr "$real_size_orig" / 1024 / 1024)
  echo
  echo ".....Оригинальный размер образа ~ "$real_size_orig_mb" mb"
  echo ".....Введите размер в mb, который хотите добавить к образу:"
  echo
  read a && set -- "$a"
  if [ $(echo $?) -eq 0 ]; then
    #real_size_orig="$(cat "$config"/"$pack_d"_size.txt)"
    #real_size_orig_mb=$(busybox expr "$real_size_orig" / 1024 / 1024)
    size_add=$(busybox expr "$a" \* 1024 \* 1024 / 4096 \* 4096)
    r_size=$(busybox expr "$real_size_orig" + "$size_add")
    real_size=$(busybox expr "$r_size" / 1024 / 1024)
    set -- "$r_size"

    fff_add
    return
    echo
  else
    echo
    echo ".....Ошибка!"
    echo
    my_size_add
    return
  fi
  return
}

fff_add() {
  clear
  if [ "$r_size" != 0 ]; then
    echo
    echo "...Оригинальный размер образа ~ "$real_size_orig_mb" mb"
    echo "...Собрать образ с размером ~ ${real_size} mb?"
    echo
  #else
  #echo
  #echo "...Введённый размер не кратен \"4096\", собрать образ с размером: $r_size байт?"
  #echo
  fi
  select img in "Да" "Нет, ввести другой размер" "Выход в главное меню"; do
    case $REPLY in
      1)
        set -- "$r_size"
        if [ ! -s "$config"/"$pack_d"*_avb.img ]; then
          #set -- "$b"
          #busybox cp -f "$config"/"$pack_d"*_avb.img "$config"/"$pack_d"_myavb.img
          #cat $file_sh > "$config"/"$pack_d"_gsize.sh
          #else
          busybox sed -e "s!-l [0-9]*!-l "$r_size"!" $file_sh >"$config"/"$pack_d"_gsize.sh
        fi
        . $file_size
        main_menu
        break
        ;;
      2)
        clear
        my_size_add
        return
        break
        ;;
      3)
        clear
        main_menu
        return
        break
        ;;
      *)
        clear
        echo
        echo "      Вводите цифры, соответствующие этому меню."
        fff_add
        return
        break
        ;;
    esac
  done
  return
}

my_size() {
  clear
  echo
  echo ".....Введите размер в байтах:"
  echo
  read a && set -- "$a"
  if [ $(echo $?) -eq 0 ]; then
    r_size=$(busybox expr "$a" / 4096 \* 4096)
    set -- "$r_size"

    fff
    return
    echo
  else
    echo
    echo ".....Ошибка!"
    echo
    my_size
    return
  fi
  return
}

fff() {
  clear
  if [ "$a" = "$r_size" ]; then
    echo
    echo "...Собрать образ с размером: $r_size байт?"
    echo
  else
    echo
    echo "...Введённый размер не кратен \"4096\", собрать образ с размером: $r_size байт?"
    echo
  fi
  select img in "Да" "Нет, ввести другой размер" "Выход в главное меню"; do
    case $REPLY in
      1)
        set -- "$r_size"
        if [ ! -s "$config"/"$pack_d"*_avb.img ]; then
          #set -- "$b"
          #busybox cp -f "$config"/"$pack_d"*_avb.img "$config"/"$pack_d"_myavb.img
          #cat $file_sh > "$config"/"$pack_d"_gsize.sh
          #else
          busybox sed -e "s!-l [0-9]*!-l "$r_size"!" $file_sh >"$config"/"$pack_d"_gsize.sh
        fi
        . $file_size
        main_menu
        break
        ;;
      2)
        clear
        my_size
        return
        break
        ;;
      3)
        clear
        main_menu
        return
        break
        ;;
      *)
        clear
        echo
        echo "      Вводите цифры, соответствующие этому меню."
        fff
        return
        break
        ;;
    esac
  done
  return
}
