# ============================================================================
# menu.d/10_common.sh
# Shared helpers: free space, output folder, size questions, filesystem checks
#
# This file is sourced by `menu`; it only defines functions (nothing runs on load).
# Functions: c_green, c_white, c_yellow, c_alert, c_reset, uka_pick, ask_free_space, show_outdir_free_space, choose_outdir_from_list, choose_outdir, try_make_ext4, calc_image_size, is_image_file, no_uka_mounts, ask_size_to_add, confirm_size_to_add, ask_size_bytes, confirm_size_bytes
# ============================================================================

# Terminal colours. printf, not `echo -e`: the escape syntax of echo differs between
# mksh, busybox ash and bash, printf '\033' is the same everywhere.
c_green() { printf '\033[32;1m'; }  # menu titles
c_white() { printf '\033[37;1m'; }  # normal bold text
c_yellow() { printf '\033[33;1m'; } # sizes and other figures
c_alert() { printf '\033[31;47;1m'; } # warnings: bold red on white
c_reset() { printf '\033[37;0m'; }  # back to the terminal default

# uka_pick TITLE ITEM... -> numbered list; sets UKA_PICK to the chosen item.
# Returns 1 when the user chooses 0 / back or types something else.
# (Item names must not contain spaces; the same limit as everywhere in UKA.)
uka_pick() {
  _pk_title=$1
  shift
  echo
  echo "$_pk_title"
  echo
  _pk_i=0
  for _pk_x in "$@"; do
    _pk_i=$((_pk_i + 1))
    echo "   $_pk_i) $_pk_x"
  done
  echo "   0) $M_back"
  echo
  printf '%s' "=> "
  read -r _pk_r
  case $_pk_r in
    '' | 0 | *[!0-9]*) return 1 ;;
  esac
  [ "$_pk_r" -le "$#" ] || return 1
  eval "UKA_PICK=\${$_pk_r}"
  return 0
}

ask_free_space() {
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

show_outdir_free_space() {
  free_space="$(busybox df -h "$outdir" | busybox tail -1 | busybox awk '{ print $(NF-2) }')"
  echo "    В папке свободно: "$free_space""
  return
}

choose_outdir_from_list() {
  if [ -f $UKA_STATE/path_list.txt ]; then
    v=$(for a in $(busybox cat $UKA_STATE/path_list.txt); do

      echo "$a"
    done | busybox sort -f)

    set -- $v

    if [ ! -z "$v" ]; then
      clear
      echo
      echo ".....Выберите выходную папку из списка в файле $UKA_STATE/path_list.txt: "
      echo
      select menu in $v "$UKA_WORK/UnpackerSystem"; do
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
                outdir="$UKA_WORK/UnpackerSystem"
                set -- $outdir
                echo
                echo ".....Папки $file не существует!"
              fi
              return
              break
            elif [ "$REPLY" == "$i" ]; then
              clear
              #main_menu
              outdir="$UKA_WORK/UnpackerSystem"
              set -- $outdir
              return
              break
            else
              clear
              #echo
              #echo "      Вводите цифры, соответствующие меню."
              outdir="$UKA_WORK/UnpackerSystem"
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
            outdir="$UKA_WORK/UnpackerSystem"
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
      outdir="$UKA_WORK/UnpackerSystem"
      set -- $outdir
      return
    fi
  else
    clear
    echo
    echo ....."Нет файла $UKA_STATE/path_list.txt!"
    echo
    outdir="$UKA_WORK/UnpackerSystem"
    set -- $outdir
    return
  fi
  return
}

choose_outdir() {

  echo
  echo "     Выбор папки сохранения образа    "
  echo "     -----------------------------    "
  echo
  #echo ".....При вводе 0, папка сохранения: $UKA_WORK/UnpackerSystem"
  echo ".....При нажатии \"Enter\", папка сохранения $UKA_WORK/UnpackerSystem..."
  echo ".....При вводе 0, выбор папки из списка в файле $UKA_STATE/path_list.txt..."
  echo
  echo ".....Нажмите \"Enter\", введите 0 или свой путь к папке сохранения образа..."
  echo
  read h && if [ "$h" = "0" ]; then

    choose_outdir_from_list #функция выбора папки из списка.
    #set -- $outdir
    #mkdir "$outdir" 2> /dev/null

    #clear
    echo
    echo "    Установлена папка сохранения выходного образа:"
    echo "    $outdir"
    show_outdir_free_space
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
      show_outdir_free_space
      busybox rm -f "$outdir"/testuka 2>/dev/null
    else
      clear
      echo
      echo "    \"$outdir\" недоступен для сохранения образа!"
      echo
      echo "    Установлена папка сохранения выходного образа:"
      outdir=$UKA_WORK/UnpackerSystem
      set -- $outdir
      mkdir "$outdir" 2>/dev/null
      echo "    $outdir"
      show_outdir_free_space
      busybox rm -f "$outdir"/testuka 2>/dev/null
    fi
  else
    clear
    echo
    echo "....Внимание! Папки сохранения не существует!"
    echo
    echo "    Установлена папка сохранения выходного образа:"
    outdir=$UKA_WORK/UnpackerSystem
    set -- $outdir
    mkdir "$outdir" 2>/dev/null
    echo "    $outdir"
    show_outdir_free_space
    return
  fi
  return
}

try_make_ext4() {

  make_ext4fs -s -J -T -1 -l "$i" -a /"$pack_d" tmp.img "$pack_d" >/dev/null 2>&1
  if [ $(echo $?) -eq 0 ]; then
    gg=1
    return
  else
    gg=0
    return
  fi
  return
}

calc_image_size() {
  #cd $UKA_WORK/UnpackerSystem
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

  while try_make_ext4 >/dev/null 2>&1; do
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

is_image_file() {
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

no_uka_mounts() {
  [ -z "$(busybox mount | busybox grep " on $UKA_WORK/")" ] && return 0 || return 1
}

ask_size_to_add() {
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

    confirm_size_to_add
    return
    echo
  else
    echo
    echo ".....Ошибка!"
    echo
    ask_size_to_add
    return
  fi
  return
}

confirm_size_to_add() {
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
        ask_size_to_add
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
        confirm_size_to_add
        return
        break
        ;;
    esac
  done
  return
}

ask_size_bytes() {
  clear
  echo
  echo ".....Введите размер в байтах:"
  echo
  read a && set -- "$a"
  if [ $(echo $?) -eq 0 ]; then
    r_size=$(busybox expr "$a" / 4096 \* 4096)
    set -- "$r_size"

    confirm_size_bytes
    return
    echo
  else
    echo
    echo ".....Ошибка!"
    echo
    ask_size_bytes
    return
  fi
  return
}

confirm_size_bytes() {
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
        ask_size_bytes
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
        confirm_size_bytes
        return
        break
        ;;
    esac
  done
  return
}
