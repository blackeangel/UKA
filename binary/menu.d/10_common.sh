# ============================================================================
# menu.d/10_common.sh
# Shared helpers: free space, output folder, size questions, filesystem checks
#
# This file is sourced by `menu`; it only defines functions (nothing runs on load).
# Functions: c_green, c_white, c_yellow, c_alert, c_reset, uka_pick, ask_free_space, show_outdir_free_space, choose_outdir_from_list, choose_outdir, try_make_ext4, calc_image_size, is_image_file, no_uka_mounts, ask_size_to_add, confirm_size_to_add, ask_size_bytes, confirm_size_bytes, note_image_state, drop_partial_image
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
  echo ".....$M_size_free_ask"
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
    echo ".....$M_error"
    echo
  fi
  clear
  echo
  printf ".....$M_size_free_set\n" "$get_size_print"
  echo
  return
}

show_outdir_free_space() {
  free_space="$(busybox df -h "$outdir" | busybox tail -1 | busybox awk '{ print $(NF-2) }')"
  printf "    $M_dir_free_here\n" "$free_space"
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
      printf ".....$M_outdir_choose_list \n" "$UKA_STATE"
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
                printf ".....$M_outdir_listed_missing\n" "$file"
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
      echo ".....$M_outdir_list_empty"
      echo
      outdir="$UKA_WORK/UnpackerSystem"
      set -- $outdir
      return
    fi
  else
    clear
    echo
    printf ".....$M_outdir_no_list\n" "$UKA_STATE"
    echo
    outdir="$UKA_WORK/UnpackerSystem"
    set -- $outdir
    return
  fi
  return
}

choose_outdir() {

  echo
  echo "     $M_outdir_title    "
  echo "     -----------------------------    "
  echo
  #echo ".....При вводе 0, папка сохранения: $UKA_WORK/UnpackerSystem"
  printf ".....$M_outdir_hint_enter\n" "$UKA_WORK"
  printf ".....$M_outdir_hint_zero\n" "$UKA_STATE"
  echo
  echo ".....$M_outdir_hint_path"
  echo
  read h && if [ "$h" = "0" ]; then

    choose_outdir_from_list # asks for a folder from the saved list
    #set -- $outdir
    #mkdir "$outdir" 2> /dev/null

    #clear
    echo
    echo "    $M_outdir_set"
    echo "    $outdir"
    show_outdir_free_space
  elif [ -d "$h" -o -d /"$h" -a ! -z "$h" ]; then
    outdir=/"$(echo "$h" | busybox sed 's!^/!!')"
    set -- $outdir
    make_ext4fs -l 10485760 "$outdir"/testuka >/dev/null
    if busybox test -s "$outdir"/testuka; then

      clear
      echo
      echo "    $M_outdir_set"
      set -- $outdir
      echo "    $outdir"
      show_outdir_free_space
      busybox rm -f "$outdir"/testuka 2>/dev/null
    else
      clear
      echo
      printf "    $M_outdir_not_writable\n" "$outdir"
      echo
      echo "    $M_outdir_set"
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
    # Enter alone is the way the hint offers to take the default folder: no warning for it
    if [ -n "$h" ]; then
      echo "....$M_outdir_warn_missing"
      echo
    fi
    echo "    $M_outdir_set"
    outdir=$UKA_WORK/UnpackerSystem
    set -- $outdir
    mkdir "$outdir" 2>/dev/null
    echo "    $outdir"
    show_outdir_free_space
    return
  fi
  return
}

# note_image_state / drop_partial_image: a build tool that failed leaves a half written (or empty)
# $pack_d.new.img in the save folder. It looks like a result and can be flashed, so it is removed.
# note_image_state is called when a build starts and remembers an image of the same name that is
# already there (inode, time, size); drop_partial_image removes the image only if the failed build
# touched it. A tool that stopped before it opened its output leaves the earlier image alone.
note_image_state() {
  img_state_before="$(busybox stat -c '%i %Y %s' "$outdir/$pack_d.new.img" 2> /dev/null)"
}

drop_partial_image() {
  [ -n "$outdir" ] && [ -n "$pack_d" ] || return 0
  [ "$(busybox stat -c '%i %Y %s' "$outdir/$pack_d.new.img" 2> /dev/null)" = "$img_state_before" ] && return 0
  busybox rm -f "$outdir/$pack_d.new.img" 2> /dev/null
  return 0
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
  echo ".....$M_size_detecting"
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
  printf ".....$M_size_orig\n" "$real_size_orig_mb"
  echo ".....$M_size_add_ask"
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
    echo ".....$M_error"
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
    printf "...$M_size_orig\n" "$real_size_orig_mb"
    printf "...$M_size_build_with\n" "${real_size}"
    echo
  #else
  #echo
  #echo "...Введённый размер не кратен \"4096\", собрать образ с размером: $r_size байт?"
  #echo
  fi
  select img in "$M_yes" "$M_no_other_size" "$M_exit_main"; do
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
        echo "      $M_enter_this_menu_digits"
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
  echo ".....$M_size_bytes_ask"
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
    echo ".....$M_error"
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
    printf "...$M_size_build_bytes\n" "$r_size"
    echo
  else
    echo
    printf "...$M_size_not_aligned\n" "$r_size"
    echo
  fi
  select img in "$M_yes" "$M_no_other_size" "$M_exit_main"; do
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
        echo "      $M_enter_this_menu_digits"
        confirm_size_bytes
        return
        break
        ;;
    esac
  done
  return
}
