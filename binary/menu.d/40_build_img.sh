# ============================================================================
# menu.d/40_build_img.sh
# Main menu item 7: build .img
#
# This file is sourced by `menu`; it only defines functions (nothing runs on load).
# Functions: has_file_contexts, show_free_space_outdir, pack_img_custom_size, pack_img_orig_size, pack_img_raw_orig_size, pack_img_raw_custom_size, pack_img_raw_auto_size, pack_img_auto_size, pack_img_erofs, pack_img_e2fs, menu_build_img, menu_size_sparse, menu_size_raw, pick_folder_to_pack, menu_symlinks
# ============================================================================

has_file_contexts() {
  #cd /data/local/UnpackerSystem
  for a in $(busybox find -maxdepth 1 ! -name "." -type d | busybox sed 's!./!!'); do
    if [ -f "config/"$a"/"$a"_file_contexts" ]; then
      return 0
    fi
  done
  return
}

show_free_space_outdir() {
  free_space="$(busybox df -h "$outdir" | busybox tail -1 | busybox awk '{ print $(NF-2) }')"
  free_data="$(busybox df -h /data | busybox tail -1 | busybox awk '{ print $(NF-2) }')"
  echo -e "\033[33;1m...В $outdir свободно: $free_space \033[0m"
  if [ "$free_space" != "$free_data" ]; then
    echo -e "\033[33;1m...В /data свободно: $free_data \033[0m"
  fi
  return
}

pack_img_custom_size() {
  b=$(for a in $(busybox find -maxdepth 1 ! -name "." -type d | busybox sed 's!./!!'); do
    if [ -f "config/"$a"/"$a"_file_contexts" ]; then
      echo "$a"
    fi
  done | busybox sort -f)

  set -- $b

  if [ ! -z "$b" ]; then
    echo
    echo ".....Выберите папку для сборки:"
    echo
    select menu in $b "Выход в главное меню"; do
      case $REPLY in
        [1-9]*)
          i="$#"

          let i=i+1

          file=$(echo "$@" | busybox cut -d' ' -f"$REPLY")
          if [ ! -z "$file" -a "$REPLY" -lt "$i" ]; then
            clear
            #nd=data/local/UnpackerSystem
            pack_d="$file"
            config="config/$pack_d"

            size=111
            set -- $size
            file_size=${dir}/pack_img
            if [ -f ./"$config"/"$pack_d"*_avb.img ]; then
              file_sh=./"$config"/"$pack_d"*_pack_avb_sparse.sh
            else
              file_sh=./"$config"/"$pack_d"*_pack_sparse.sh
            fi
            if [ "$size_add" == "1" ]; then
              ask_size_to_add
            else
              ask_size_bytes
            fi
            return
            break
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
            echo " Вводите цифры, соответствующие меню."
            pack_img_custom_size
            return
            break
          fi
          break
          ;;
        *)
          clear
          echo
          echo " Вводите цифры, соответствующие меню."
          pack_img_custom_size
          return
          break
          ;;
      esac
    done
  else
    clear
    echo
    echo ....."В \"$PWD\" нет доступных папок для сборки."
    echo
    main_menu
    return
  fi
  return
}

pack_img_orig_size() {
  b=$(for a in $(busybox find -maxdepth 1 ! -name "." -type d | busybox sed 's!./!!'); do
    if [ -f "config/"$a"/"$a"_file_contexts" ]; then
      echo "$a"
    fi
  done | busybox sort -f)

  set -- $b

  if [ ! -z "$b" ]; then
    echo
    echo ".....Выберите папку для сборки:"
    echo
    select menu in $b "Выход в главное меню"; do
      case $REPLY in
        [1-9]*)
          i="$#"

          let i=i+1

          file=$(echo "$@" | busybox cut -d' ' -f"$REPLY")
          if [ ! -z "$file" -a "$REPLY" -lt "$i" ]; then
            clear
            #nd=data/local/UnpackerSystem
            pack_d="$file"
            config="config/$pack_d"

            size=100
            . ${dir}/pack_img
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
            echo " Вводите цифры, соответствующие меню."
            pack_img_orig_size
            return
            break
          fi
          break
          ;;
        *)
          clear
          echo
          echo " Вводите цифры, соответствующие меню."
          pack_img_orig_size
          return
          break
          ;;
      esac
    done
  else
    clear
    echo
    echo ....."В \"$PWD\" нет папок для сборки."
    echo
    main_menu
    return
  fi
  return
}

pack_img_raw_orig_size() {
  b=$(for a in $(busybox find -maxdepth 1 ! -name "." -type d | busybox sed 's!./!!'); do
    if [ -f "config/"$a"/"$a"_file_contexts" ]; then
      echo "$a"
    fi
  done | busybox sort -f)

  set -- $b

  if [ ! -z "$b" ]; then
    echo
    echo ".....Выберите папку для сборки:"
    echo
    select menu in $b "Выход в главное меню"; do
      case $REPLY in
        [1-9]*)
          i="$#"

          let i=i+1

          file=$(echo "$@" | busybox cut -d' ' -f"$REPLY")
          if [ ! -z "$file" -a "$REPLY" -lt "$i" ]; then
            clear
            #nd=data/local/UnpackerSystem
            pack_d="$file"
            config="config/$pack_d"

            size=100
            . ${dir}/pack_img_raw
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
            echo " Вводите цифры, соответствующие меню."
            pack_img_raw_orig_size
            return
            break
          fi
          break
          ;;
        *)
          clear
          echo
          echo " Вводите цифры, соответствующие меню."
          pack_img_raw_orig_size
          return
          break
          ;;
      esac
    done
  else
    clear
    echo
    echo ....."В \"$PWD\" нет папок для сборки."
    echo
    main_menu
    return
  fi
  return
}

pack_img_raw_custom_size() {
  b=$(for a in $(busybox find -maxdepth 1 ! -name "." -type d | busybox sed 's!./!!'); do
    if [ -f "config/"$a"/"$a"_file_contexts" ]; then
      echo "$a"
    fi
  done | busybox sort -f)

  set -- $b

  if [ ! -z "$b" ]; then
    echo
    echo ".....Выберите папку для сборки:"
    echo
    select menu in $b "Выход в главное меню"; do
      case $REPLY in
        [1-9]*)
          i="$#"

          let i=i+1

          file=$(echo "$@" | busybox cut -d' ' -f"$REPLY")
          if [ ! -z "$file" -a "$REPLY" -lt "$i" ]; then
            clear
            #nd=data/local/UnpackerSystem
            pack_d="$file"
            config="config/$pack_d"

            size=111
            set -- $size
            file_size=${dir}/pack_img_raw
            if [ -f ./"$config"/"$pack_d"_avb.img ]; then
              file_sh=./"$config"/"$pack_d"_pack_avb.sh
            else
              file_sh=./"$config"/"$pack_d"_pack.sh
            fi
            #my_size
            if [ "$size_add" == "1" ]; then
              ask_size_to_add
            else
              ask_size_bytes
            fi
            return
            break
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
            echo " Вводите цифры, соответствующие меню."
            pack_img_raw_custom_size
            return
            break
          fi
          break
          ;;
        *)
          clear
          echo
          echo " Вводите цифры, соответствующие меню."
          pack_img_raw_custom_size
          return
          break
          ;;
      esac
    done
  else
    clear
    echo
    echo ....."В \"$PWD\" нет доступных папок для сборки."
    echo
    main_menu
    return
  fi
  return
}

pack_img_raw_auto_size() {

  ask_free_space
  #if [ "$erof" == "1" ]; then
  #cd /data/local/UnpackerSystem/erofs
  #elif [ "$erof" == "0" ]; then
  #cd /data/local/UnpackerSystem
  #fi

  b=$(for a in $(busybox find -maxdepth 1 ! -name "." -type d | busybox sed 's!./!!'); do
    if [ -f "config/"$a"/"$a"_file_contexts" ]; then
      echo "$a"
    fi
  done | busybox sort -f)

  set -- $b

  if [ ! -z "$b" ]; then
    echo
    echo ".....Выберите папку для сборки:"
    echo
    select menu in $b "Собрать все образы" "Выход в главное меню" "Завершение работы"; do
      case $REPLY in
        [1-9]*)
          i="$#"
          j="$#"
          e="$#"
          let i=i+1
          let j=j+2
          let e=e+3

          file=$(echo "$@" | busybox cut -d' ' -f"$REPLY")
          if [ ! -z "$file" -a "$REPLY" -lt "$i" ]; then
            clear
            #nd=data/local/UnpackerSystem
            pack_d="$file"
            config="config/$pack_d"

            size_orig="$(busybox expr $(busybox du -s "$pack_d" | busybox awk '{ print $1 }') \* 1024)"
            size_real="$(busybox cat "$config"/"$pack_d"_size.txt)"
            if busybox test "$size_orig" -le "10485760"; then
              get_add="8192"
              calc_image_size
              #size_new="$(busybox expr "$size_orig" \* 109 / 105 / 4096 \* 4096)"
            else
              get_add="1048576"
              calc_image_size
              #size_new="$(busybox expr "$size_orig" \* 12 / 11 / 4096 \* 4096)"
            fi
            size=111
            set -- $size
            r_size="$size_new"
            set -- $r_size
            file_size=${dir}/pack_img_raw
            if busybox test -s ./"$config"/"$pack_d"*_avb.img; then
              file_sh=./"$config"/"$pack_d"*_pack_avb.sh
            else
              file_sh=./"$config"/"$pack_d"*_pack.sh
              busybox sed -e "s!-l [0-9]*!-l "$r_size"!" $file_sh >"$config"/"$pack_d"_gsize.sh
            fi
            . $file_size
            main_menu
            return
            break
          elif [ "$REPLY" -eq "$i" ]; then
            clear
            for papka in "$@"; do
              if [ "$erof" == "0" ]; then
                erof="0"
              elif [ "$erof" == "1" ]; then
                erof="1"
              fi
              pack_d="$papka"
              config="config/$pack_d"

              size_orig="$(busybox expr $(busybox du -s "$pack_d" | busybox awk '{ print $1 }') \* 1024)"
              size_real="$(busybox cat "$config"/"$pack_d"_size.txt)"
              if busybox test "$size_orig" -le "10485760"; then
                get_add="8192"
                calc_image_size
              else
                get_add="1048576"
                calc_image_size
              fi
              size=111
              set -- $size
              r_size="$size_new"
              set -- $r_size
              file_size=${dir}/pack_img_raw
              if busybox test -s ./"$config"/"$pack_d"*_avb.img; then
                file_sh=./"$config"/"$pack_d"*_pack_avb.sh
              else
                file_sh=./"$config"/"$pack_d"*_pack.sh
                busybox sed -e "s!-l [0-9]*!-l "$r_size"!" $file_sh >"$config"/"$pack_d"_gsize.sh
              fi
              . $file_size
              show_free_space_outdir
              sleep 2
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
            echo " Вводите цифры, соответствующие меню."
            pack_img_raw_auto_size
            return
            break
          fi
          break
          ;;
        *)
          clear
          echo
          echo " Вводите цифры, соответствующие меню."
          pack_img_raw_auto_size
          return
          break
          ;;
      esac
    done
  else
    clear
    echo
    echo ....."В \"$PWD\" нет доступных папок для сборки."
    echo
    main_menu
    return
  fi
  return
}

pack_img_auto_size() {
  ask_free_space

  #if [ "$erof" == "1" ]; then
  #cd /data/local/UnpackerSystem/erofs
  #elif [ "$erof" == "0" ]; then
  #cd /data/local/UnpackerSystem
  #fi

  b=$(for a in $(busybox find -maxdepth 1 ! -name "." -type d | busybox sed 's!./!!'); do
    if [ -f "config/"$a"/"$a"_file_contexts" ]; then
      echo "$a"
    fi
  done | busybox sort -f)

  set -- $b

  if [ ! -z "$b" ]; then
    echo
    echo ".....Выберите папку для сборки:"
    echo
    select menu in $b "Собрать все образы" "Выход в главное меню" "Завершение работы"; do
      case $REPLY in
        [1-9]*)
          i="$#"
          j="$#"
          e="$#"
          let i=i+1
          let j=j+2
          let e=e+3

          file=$(echo "$@" | busybox cut -d' ' -f"$REPLY")
          if [ ! -z "$file" -a "$REPLY" -lt "$i" ]; then
            clear
            #nd=data/local/UnpackerSystem
            pack_d="$file"
            config="config/$pack_d"

            size_orig="$(busybox expr $(busybox du -s "$pack_d" | busybox awk '{ print $1 }') \* 1024)"
            size_real="$(busybox cat "$config"/"$pack_d"_size.txt)"
            if busybox test "$size_orig" -le "10485760"; then
              get_add="8192"
              calc_image_size
              #size_new="$(busybox expr "$size_orig" \* 109 / 105 / 4096 \* 4096)"
            else
              get_add="1048576"
              calc_image_size
              #size_new="$(busybox expr "$size_orig" \* 12 / 11 / 4096 \* 4096)"
            fi
            size=111
            set -- $size
            r_size="$size_new"
            set -- $r_size
            file_size=${dir}/pack_img
            if busybox test -s ./"$config"/"$pack_d"*_avb.img; then
              file_sh=./"$config"/"$pack_d"*_pack_avb_sparse.sh
            else
              file_sh=./"$config"/"$pack_d"*_pack_sparse.sh
              busybox sed -e "s!-l [0-9]*!-l "$r_size"!" $file_sh >"$config"/"$pack_d"_gsize.sh
            fi
            . $file_size
            main_menu
            return
            break
          elif [ "$REPLY" -eq "$i" ]; then
            for papka in "$@"; do
              clear
              if [ "$erof" == "0" ]; then
                erof="0"
              elif [ "$erof" == "1" ]; then
                erof="1"
              fi

              pack_d="$papka"
              config="config/$pack_d"

              size_orig="$(busybox expr $(busybox du -s "$pack_d" | busybox awk '{ print $1 }') \* 1024)"
              size_real="$(busybox cat "$config"/"$pack_d"_size.txt)"
              if busybox test "$size_orig" -le "10485760"; then
                get_add="8192"
                calc_image_size
                #size_new="$(busybox expr "$size_orig" \* 109 / 105 / 4096 \* 4096)"
              else
                get_add="1048576"
                calc_image_size
                #size_new="$(busybox expr "$size_orig" \* 12 / 11 / 4096 \* 4096)"
              fi
              size=111
              set -- $size
              r_size="$size_new"
              set -- $r_size
              file_size=${dir}/pack_img
              if busybox test -s ./"$config"/"$pack_d"*_avb.img; then
                file_sh=./"$config"/"$pack_d"*_pack_avb_sparse.sh
              else
                file_sh=./"$config"/"$pack_d"*_pack_sparse.sh
                busybox sed -e "s!-l [0-9]*!-l "$r_size"!" $file_sh >"$config"/"$pack_d"_gsize.sh
              fi
              . $file_size
              show_free_space_outdir
              sleep 2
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
            echo " Вводите цифры, соответствующие меню."
            pack_img_auto_size
            return
            break
          fi
          break
          ;;
        *)
          clear
          echo
          echo " Вводите цифры, соответствующие меню."
          pack_img_auto_size
          return
          break
          ;;
      esac
    done
  else
    clear
    echo
    echo ....."В \"$PWD\" нет доступных папок для сборки."
    echo
    main_menu
    return
  fi
  return
}

pack_img_erofs() {

  b=$(for a in $(busybox find -maxdepth 1 ! -name "." -type d | busybox sed 's!./!!'); do
    if [ -f "config/"$a"/"$a"_file_contexts" ]; then
      echo "$a"
    fi
  done | busybox sort -f)

  set -- $b

  if [ ! -z "$b" ]; then
    echo
    echo ".....Выберите папку для сборки:"
    echo
    select menu in $b "Собрать все образы" "Выход в главное меню" "Завершение работы"; do
      case $REPLY in
        [1-9]*)
          i="$#"
          j="$#"
          e="$#"
          let i=i+1
          let j=j+2
          let e=e+3

          file=$(echo "$@" | busybox cut -d' ' -f"$REPLY")
          if [ ! -z "$file" -a "$REPLY" -lt "$i" ]; then
            clear
            pack_d="$file"
            config="config/$pack_d"
            . ${dir}/pack_img_erofs
            unset ext_erof
            main_menu
            return
            break
          elif [ "$REPLY" -eq "$i" ]; then
            for papka in "$@"; do
              clear
              if [ "$erof" == "0" ]; then
                erof="0"
              elif [ "$erof" == "1" ]; then
                erof="1"
              fi

              pack_d="$papka"
              config="config/$pack_d"

              . ${dir}/pack_img_erofs
              unset ext_erof
              show_free_space_outdir
              sleep 2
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
            echo " Вводите цифры, соответствующие меню."
            pack_img_erofs
            return
            break
          fi
          break
          ;;
        *)
          clear
          echo
          echo " Вводите цифры, соответствующие меню."
          pack_img_erofs
          return
          break
          ;;
      esac
    done
  else
    clear
    echo
    echo ....."В \"$PWD\" нет доступных папок для сборки."
    echo
    main_menu
    return
  fi
  return
}

pack_img_e2fs() {

  b=$(for a in $(busybox find -maxdepth 1 ! -name "." -type d | busybox sed 's!./!!'); do
    if [ -f "config/"$a"/"$a"_file_contexts" ]; then
      echo "$a"
    fi
  done | busybox sort -f)

  set -- $b

  if [ ! -z "$b" ]; then
    echo
    echo ".....Выберите папку для сборки:"
    echo
    select menu in $b "Собрать все образы" "Выход в главное меню" "Завершение работы"; do
      case $REPLY in
        [1-9]*)
          i="$#"
          j="$#"
          e="$#"
          let i=i+1
          let j=j+2
          let e=e+3

          file=$(echo "$@" | busybox cut -d' ' -f"$REPLY")
          if [ ! -z "$file" -a "$REPLY" -lt "$i" ]; then
            clear
            config_e2fs="1"
            set -- $config_e2fs
            pack_d="$file"
            config="config/$pack_d"
            . ${dir}/pack_img_e2fsdroid
            unset config_e2fs
            main_menu
            return
            break
          elif [ "$REPLY" -eq "$i" ]; then
            for papka in "$@"; do
              clear
              #if [ "$erof" == "0" ]; then
              #erof="0"
              #elif [ "$erof" == "1" ]; then
              #erof="1"
              #fi
              config_e2fs="1"
              set -- $config_e2fs
              pack_d="$papka"
              config="config/$pack_d"

              . ${dir}/pack_img_e2fsdroid
              unset config_e2fs
              show_free_space_outdir
              sleep 2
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
            echo " Вводите цифры, соответствующие меню."
            pack_img_e2fs
            return
            break
          fi
          break
          ;;
        *)
          clear
          echo
          echo " Вводите цифры, соответствующие меню."
          pack_img_e2fs
          return
          break
          ;;
      esac
    done
  else
    clear
    echo
    echo ....."В \"$PWD\" нет доступных папок для сборки."
    echo
    main_menu
    return
  fi
  return
}

menu_build_img() {
  clear
  has_file_contexts
  if [ $(echo $?) -eq 0 ]; then
    echo
    echo "      Меню: Сборка .img"
    echo
    select img in "Собрать .img(sparse)" "Собрать .img(raw)" "Сборка super.img" "Запись в fs_config" "Информация о размере папки для сборки" "Восстановление симлинков" "Выход в главное меню" "Завершение работы"; do
      case $REPLY in
        1)
          clear

          menu_size_sparse() {
            echo
            select img in "Собрать .img(sparse) с оригинальным размером" "Собрать .img(sparse) с вводом размера образа" "Собрать .img(sparse) с размером папки для сборки" "Собрать .img(sparse) в ro с shared_blocks" "Собрать .img(sparse)(erofs в ext4)" "Собрать .img(sparse)(erofs в erofs)" "Собрать .img(sparse)(ext4 в erofs)" "Собрать .img(sparse)(f2fs в ext4)" "Собрать .img(sparse)(ubifs)" "Выход в главное меню" "Завершение работы"; do
              case $REPLY in
                1)
                  clear
                  erof="0"
                  set -- $erof
                  choose_outdir
                  pack_img_orig_size
                  break
                  ;;
                2)
                  clear
                  erof="0"
                  set -- $erof
                  choose_outdir
                  pack_img_custom_size
                  break
                  ;;
                3)
                  clear
                  erof="0"
                  set -- $erof
                  choose_outdir
                  pack_img_auto_size
                  break
                  ;;
                4)
                  clear
                  choose_outdir
                  sparse_e2fs="1"
                  set -- $sparse_e2fs
                  #config_e2fs="1"
                  #set -- $config_e2fs
                  erof="0"
                  set -- $erof
                  pack_img_e2fs
                  break
                  ;;
                5)
                  clear
                  erof="1"
                  set -- $erof
                  choose_outdir
                  mkdir /data/local/UnpackerSystem/erofs 2>/dev/null
                  cd /data/local/UnpackerSystem/erofs
                  pack_img_auto_size
                  break
                  ;;
                6)
                  clear
                  erof="0"
                  set -- $erof
                  sparse_erof="1"
                  set -- $sparse_erof
                  ext_erof="0"
                  set -- $ext_erof
                  choose_outdir
                  mkdir /data/local/UnpackerSystem/erofs 2>/dev/null
                  cd /data/local/UnpackerSystem/erofs
                  pack_img_erofs
                  break
                  ;;
                7)
                  clear
                  erof="0"
                  set -- $erof
                  sparse_erof="1"
                  set -- $sparse_erof
                  ext_erof="1"
                  set -- $ext_erof
                  choose_outdir
                  mkdir /data/local/UnpackerSystem 2>/dev/null
                  cd /data/local/UnpackerSystem
                  pack_img_erofs
                  break
                  ;;
                8)
                  clear
                  erof="2"
                  set -- $erof
                  choose_outdir
                  mkdir /data/local/UnpackerSystem/f2fs 2>/dev/null
                  cd /data/local/UnpackerSystem/f2fs
                  pack_img_auto_size
                  break
                  ;;
                9)
                  clear
                  [ -d /data/local/UnpackerSystem/ubifs-root ] && cd /data/local/UnpackerSystem/ubifs-root
                  file_build="$(find -maxdepth 1 -name "*.sh" -type f)"
                  file_ini="$(find -maxdepth 1 -name "*.ini" -type f)"
                  pap_raw="$(busybox cat ubi_name.txt)"
                  part_exten="$(busybox cat part_exten.txt)"

                  if [ -s "$file_build" -a -s "$file_ini" ]; then
                    echo
                    echo ".....Сборка ubifs(sparse): ${pap_raw}.sparse.${part_exten}..."
                    #echo
                    "$file_build"
                    if [ $(echo $?) -eq 0 ]; then

                      cd ../
                      if [ -s "${pap_raw}.new.${part_exten}" ]; then
                        img2simg "${pap_raw}.new.${part_exten}" "${pap_raw}.sparse.${part_exten}" && busybox rm -f "${pap_raw}.new.${part_exten}"
                        if [ $(echo $?) -eq 0 ]; then
                          echo
                          echo ".....Успешно завершено!"
                          echo
                        else
                          echo
                          echo ".....Error, ошибка при сборке!"
                          echo
                        fi
                      else
                        echo
                        echo ".....Error, нет файла для конвертации!"
                        echo
                      fi
                    else
                      echo
                      echo ".....Error, ошибка при сборке!"
                      echo
                    fi
                  else
                    echo
                    echo ".....Error, нет файлов для сборки!"
                    echo
                  fi
                  main_menu
                  break
                  ;;
                10)
                  clear
                  main_menu
                  break
                  ;;
                11)
                  clear
                  break
                  ;;
                *)
                  clear
                  echo
                  echo "      Вводите цифры, соответствующие меню."
                  echo
                  menu_size_sparse
                  break
                  ;;
              esac
            done
            return
          }
          menu_size_sparse
          break
          ;;
        2)
          clear
          menu_size_raw() {
            echo
            select img in "Собрать .img(raw) с оригинальным размером" "Собрать .img(raw) с вводом размера образа" "Собрать .img(raw) с размером папки для сборки" "Собрать .img(raw) в ro с shared_blocks" "Собрать .img(raw)(erofs в ext4)" "Собрать .img(raw)(erofs в erofs)" "Собрать .img(raw)(ext4 в erofs)" "Собрать .img(raw)(f2fs в ext4)" "Собрать .img(raw)(ubifs)" "Выход в главное меню" "Завершение работы"; do
              case $REPLY in
                1)
                  clear
                  choose_outdir
                  erof="0"
                  set -- $erof
                  pack_img_raw_orig_size
                  break
                  ;;
                2)
                  clear
                  choose_outdir
                  erof="0"
                  set -- $erof
                  pack_img_raw_custom_size
                  break
                  ;;
                3)
                  clear
                  choose_outdir

                  erof="0"
                  set -- $erof
                  pack_img_raw_auto_size
                  break
                  ;;
                4)
                  clear
                  choose_outdir
                  sparse_e2fs="0"
                  set -- $sparse_e2fs
                  #config_e2fs="1"
                  #set -- $config_e2fs
                  erof="0"
                  set -- $erof
                  pack_img_e2fs
                  break
                  ;;
                5)
                  clear
                  erof="1"
                  set -- $erof
                  choose_outdir
                  mkdir /data/local/UnpackerSystem/erofs 2>/dev/null
                  cd /data/local/UnpackerSystem/erofs
                  pack_img_raw_auto_size
                  break
                  ;;
                6)
                  clear
                  erof="0"
                  set -- $erof
                  sparse_erof="0"
                  set -- $sparse_erof
                  ext_erof="0"
                  set -- $ext_erof
                  choose_outdir
                  mkdir /data/local/UnpackerSystem/erofs 2>/dev/null
                  cd /data/local/UnpackerSystem/erofs
                  pack_img_erofs
                  break
                  ;;
                7)
                  clear
                  erof="0"
                  set -- $erof
                  sparse_erof="0"
                  set -- $sparse_erof
                  ext_erof="1"
                  set -- $ext_erof
                  choose_outdir
                  mkdir /data/local/UnpackerSystem 2>/dev/null
                  cd /data/local/UnpackerSystem
                  pack_img_erofs
                  break
                  ;;
                8)
                  clear
                  erof="2"
                  set -- $erof
                  choose_outdir
                  mkdir /data/local/UnpackerSystem/f2fs 2>/dev/null
                  cd /data/local/UnpackerSystem/f2fs
                  pack_img_raw_auto_size
                  #pack_img_raw_orig
                  break
                  ;;
                9)
                  clear
                  [ -d /data/local/UnpackerSystem/ubifs-root ] && cd /data/local/UnpackerSystem/ubifs-root
                  file_build="$(find -maxdepth 1 -name "*.sh" -type f)"
                  file_ini="$(find -maxdepth 1 -name "*.ini" -type f)"
                  pap_raw="$(busybox cat ubi_name.txt)"
                  part_exten="$(busybox cat part_exten.txt)"
                  if [ -s "$file_build" -a -s "$file_ini" ]; then
                    echo
                    echo
                    echo ".....Сборка ubifs(raw): ${pap_raw}.new.${part_exten}..."
                    "$file_build"
                    if [ $(echo $?) -eq 0 ]; then
                      echo
                      echo ".....Успешно завершено!"
                      echo
                    else
                      echo
                      echo ".....Error, ошибка при сборке!"
                      echo
                    fi
                  else
                    echo
                    echo ".....Error, нет файлов для сборки!"
                    echo
                  fi
                  main_menu
                  break
                  ;;
                10)
                  clear
                  main_menu
                  break
                  ;;
                11)
                  clear
                  break
                  ;;
                *)
                  clear
                  echo
                  echo "      Вводите цифры, соответствующие меню."
                  menu_size_raw
                  break
                  ;;
              esac
            done
            return
          }
          menu_size_raw
          break
          ;;
        3)
          clear
          echo
          echo ".....Проверьте наличие нужных образов в папке /data/local/UnpackerSuper"
          echo
          select img in "Собрать super.img(sparse)" "Собрать super.img(raw)" "Выход в главное меню" "Завершение работы"; do
            case $REPLY in
              1)
                clear
                spars=1
                . /data/local/binary/pack_super_img
                main_menu
                break
                ;;
              2)
                clear
                spars=0
                . /data/local/binary/pack_super_img
                main_menu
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
              *) echo "Вводите цифру, соответствующую пунктам этого меню." ;;
            esac
          done
          break
          ;;
        4)
          clear
          echo
          echo ".....Добавьте папки или файлы в распакованный образ..."
          echo
          select img in "Запись" "Выход в главное меню"; do
            case $REPLY in
              1)
                clear
                . /data/local/binary/a_atr
                break
                ;;
              2)
                clear
                main_menu
                break
                ;;
              *) echo "Вводите цифру, соответствующую пунктам этого меню." ;;
            esac
          done
          break
          ;;
        5)
          clear
          cd /data/local/UnpackerSystem
          pick_folder_to_pack() {
            b=$(for a in $(busybox find -maxdepth 1 ! -name "." -type d | busybox sed 's!./!!'); do
              if [ -f "config/"$a"/"$a"_file_contexts" ]; then
                echo "$a"
              fi
            done | busybox sort -f)

            set -- $b

            if [ ! -z "$b" ]; then
              echo
              echo ".....Выберите папку:"
              echo
              select menu in $b "Выход в главное меню" "Завершение работы"; do
                case $REPLY in
                  [1-9]*)
                    i="$#"
                    j="$#"
                    let i=i+1
                    let j=j+2
                    file=$(echo "$@" | busybox cut -d' ' -f"$REPLY")
                    if [ ! -z "$file" -a "$REPLY" -lt "$i" ]; then
                      clear
                      pack_d="$file"
                      config="config/$pack_d"

                      size_orig="$(busybox expr $(busybox du -s "$pack_d" | busybox awk '{ print $1 }') \* 1024)"
                      size_real="$(busybox cat "$config"/"$pack_d"_size.txt)"
                      if busybox test "$size_orig" -le "10485760"; then
                        get_size="0"
                        get_add="8192"
                        calc_image_size
                      else
                        get_size="0"
                        get_add="1048576"
                        calc_image_size
                      fi

                      size_real="$(busybox cat "$config"/"$pack_d"_size.txt)"
                      echo
                      echo "       -----------------------------"
                      echo "       -----------------------------"
                      echo
                      echo ".....Текущий размер для сборки образа:"
                      echo "     $size_real байт"
                      echo
                      echo ".....Размер папки \"$pack_d\":"
                      echo "     $size_orig байт"
                      echo
                      echo ".....Примерный минимальный размер с которым соберётся образ:"
                      echo "     $size_new байт"
                      echo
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
                      echo "      Вводите цифры, соответствующие меню."
                      pick_folder_to_pack
                      return
                      break
                    fi
                    break
                    ;;
                  *)
                    clear
                    echo
                    echo "      Вводите цифры, соответствующие меню."
                    pick_folder_to_pack
                    return
                    break
                    ;;
                esac
              done
            else
              echo
              echo ....."В \"$PWD\" нет папок для сборки."
              echo
              main_menu
              return
            fi
            return
          }
          pick_folder_to_pack
          break
          ;;

        6)
          clear
          cd /data/local/UnpackerSystem
          menu_symlinks() {
            b=$(for a in $(busybox find -maxdepth 1 ! -name "." -type d | busybox sed 's!./!!'); do
              if [ -f "config/"$a"/"$a"_file_contexts" ]; then
                echo "$a"
              fi
            done | busybox sort -f)

            set -- $b

            if [ ! -z "$b" ]; then
              echo
              echo ".....Выберите папку для восстановления:"
              echo
              select menu in $b "Выход в главное меню"; do
                case $REPLY in
                  [1-9]*)
                    i="$#"

                    let i=i+1

                    file=$(echo "$@" | busybox cut -d' ' -f"$REPLY")
                    if [ ! -z "$file" -a "$REPLY" -lt "$i" ]; then
                      clear
                      pack_d="$file"
                      config="config/$pack_d"
                      if busybox test -s "$config"/"$pack_d"_sim.tar; then
                        busybox tar -xf "$config"/"$pack_d"_sim.tar
                        if [ $(echo $?) -eq 0 ]; then
                          echo
                          echo ".....Успешно восстановлено!"
                          echo
                        else
                          echo
                          echo ".....Ошибка при восстановлении!"
                          echo
                        fi
                      else
                        echo
                        echo ".....Нет сохранённого архива для восстановления!"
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
                      echo " Вводите цифры, соответствующие меню."
                      menu_symlinks
                      return
                      break
                    fi
                    break
                    ;;
                  *)
                    clear
                    echo
                    echo " Вводите цифры, соответствующие меню."
                    menu_symlinks
                    return
                    break
                    ;;
                esac
              done
            else
              clear
              echo
              echo ....."В \"$PWD\" нет папок для восстановления."
              echo
              main_menu
              return
            fi
            return
          }
          menu_symlinks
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
        *) echo "Вводите цифру, соответствующую пунктам Меню: Сборка sparse.img." ;;
      esac
    done
  else
    echo
    echo ....."В \"$PWD\" нет папок для сборки."
    echo
    main_menu
    return
  fi
  return
}
