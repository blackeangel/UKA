# ============================================================================
# menu.d/40_build_img.sh
# Main menu item 7: build .img
#
# This file is sourced by `menu`; it only defines functions (nothing runs on load).
# Functions: check_d, qqq_space, pack_img_my, pack_img_orig, pack_img_raw_orig, pack_img_raw_my, pack_img_raw_new, pack_img_new, pack_img_erofs, pack_img_e2fs, my5
# ============================================================================

check_d() {
  #cd /data/local/UnpackerSystem
  for a in $(busybox find -maxdepth 1 ! -name "." -type d | busybox sed 's!./!!'); do
    if [ -f "config/"$a"/"$a"_file_contexts" ]; then
      return 0
    fi
  done
  return
}

qqq_space() {
  free_space="$(busybox df -h "$outdir" | busybox tail -1 | busybox awk '{ print $(NF-2) }')"
  free_data="$(busybox df -h /data | busybox tail -1 | busybox awk '{ print $(NF-2) }')"
  echo -e "\033[33;1m...В $outdir свободно: $free_space \033[0m"
  if [ "$free_space" != "$free_data" ]; then
    echo -e "\033[33;1m...В /data свободно: $free_data \033[0m"
  fi
  return
}

pack_img_my() {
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
              my_size_add
            else
              my_size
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
            pack_img_my
            return
            break
          fi
          break
          ;;
        *)
          clear
          echo
          echo " Вводите цифры, соответствующие меню."
          pack_img_my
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

pack_img_orig() {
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
            pack_img_orig
            return
            break
          fi
          break
          ;;
        *)
          clear
          echo
          echo " Вводите цифры, соответствующие меню."
          pack_img_orig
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

pack_img_raw_orig() {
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
            pack_img_raw_orig
            return
            break
          fi
          break
          ;;
        *)
          clear
          echo
          echo " Вводите цифры, соответствующие меню."
          pack_img_raw_orig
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

pack_img_raw_my() {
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
              my_size_add
            else
              my_size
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
            pack_img_raw_my
            return
            break
          fi
          break
          ;;
        *)
          clear
          echo
          echo " Вводите цифры, соответствующие меню."
          pack_img_raw_my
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

pack_img_raw_new() {

  free_place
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
              check_size_img
              #size_new="$(busybox expr "$size_orig" \* 109 / 105 / 4096 \* 4096)"
            else
              get_add="1048576"
              check_size_img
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
                check_size_img
              else
                get_add="1048576"
                check_size_img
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
              qqq_space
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
            pack_img_raw_new
            return
            break
          fi
          break
          ;;
        *)
          clear
          echo
          echo " Вводите цифры, соответствующие меню."
          pack_img_raw_new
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

pack_img_new() {
  free_place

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
              check_size_img
              #size_new="$(busybox expr "$size_orig" \* 109 / 105 / 4096 \* 4096)"
            else
              get_add="1048576"
              check_size_img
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
                check_size_img
                #size_new="$(busybox expr "$size_orig" \* 109 / 105 / 4096 \* 4096)"
              else
                get_add="1048576"
                check_size_img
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
              qqq_space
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
            pack_img_new
            return
            break
          fi
          break
          ;;
        *)
          clear
          echo
          echo " Вводите цифры, соответствующие меню."
          pack_img_new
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
              qqq_space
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
              qqq_space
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

my5() {
  clear
  check_d
  if [ $(echo $?) -eq 0 ]; then
    echo
    echo "      Меню: Сборка .img"
    echo
    select img in "Собрать .img(sparse)" "Собрать .img(raw)" "Сборка super.img" "Запись в fs_config" "Информация о размере папки для сборки" "Восстановление симлинков" "Выход в главное меню" "Завершение работы"; do
      case $REPLY in
        1)
          clear

          sparse_s() {
            echo
            select img in "Собрать .img(sparse) с оригинальным размером" "Собрать .img(sparse) с вводом размера образа" "Собрать .img(sparse) с размером папки для сборки" "Собрать .img(sparse) в ro с shared_blocks" "Собрать .img(sparse)(erofs в ext4)" "Собрать .img(sparse)(erofs в erofs)" "Собрать .img(sparse)(ext4 в erofs)" "Собрать .img(sparse)(f2fs в ext4)" "Собрать .img(sparse)(ubifs)" "Выход в главное меню" "Завершение работы"; do
              case $REPLY in
                1)
                  clear
                  erof="0"
                  set -- $erof
                  nn
                  pack_img_orig
                  break
                  ;;
                2)
                  clear
                  erof="0"
                  set -- $erof
                  nn
                  pack_img_my
                  break
                  ;;
                3)
                  clear
                  erof="0"
                  set -- $erof
                  nn
                  pack_img_new
                  break
                  ;;
                4)
                  clear
                  nn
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
                  nn
                  mkdir /data/local/UnpackerSystem/erofs 2>/dev/null
                  cd /data/local/UnpackerSystem/erofs
                  pack_img_new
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
                  nn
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
                  nn
                  mkdir /data/local/UnpackerSystem 2>/dev/null
                  cd /data/local/UnpackerSystem
                  pack_img_erofs
                  break
                  ;;
                8)
                  clear
                  erof="2"
                  set -- $erof
                  nn
                  mkdir /data/local/UnpackerSystem/f2fs 2>/dev/null
                  cd /data/local/UnpackerSystem/f2fs
                  pack_img_new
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
                  sparse_s
                  break
                  ;;
              esac
            done
            return
          }
          sparse_s
          break
          ;;
        2)
          clear
          raw_s() {
            echo
            select img in "Собрать .img(raw) с оригинальным размером" "Собрать .img(raw) с вводом размера образа" "Собрать .img(raw) с размером папки для сборки" "Собрать .img(raw) в ro с shared_blocks" "Собрать .img(raw)(erofs в ext4)" "Собрать .img(raw)(erofs в erofs)" "Собрать .img(raw)(ext4 в erofs)" "Собрать .img(raw)(f2fs в ext4)" "Собрать .img(raw)(ubifs)" "Выход в главное меню" "Завершение работы"; do
              case $REPLY in
                1)
                  clear
                  nn
                  erof="0"
                  set -- $erof
                  pack_img_raw_orig
                  break
                  ;;
                2)
                  clear
                  nn
                  erof="0"
                  set -- $erof
                  pack_img_raw_my
                  break
                  ;;
                3)
                  clear
                  nn

                  erof="0"
                  set -- $erof
                  pack_img_raw_new
                  break
                  ;;
                4)
                  clear
                  nn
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
                  nn
                  mkdir /data/local/UnpackerSystem/erofs 2>/dev/null
                  cd /data/local/UnpackerSystem/erofs
                  pack_img_raw_new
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
                  nn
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
                  nn
                  mkdir /data/local/UnpackerSystem 2>/dev/null
                  cd /data/local/UnpackerSystem
                  pack_img_erofs
                  break
                  ;;
                8)
                  clear
                  erof="2"
                  set -- $erof
                  nn
                  mkdir /data/local/UnpackerSystem/f2fs 2>/dev/null
                  cd /data/local/UnpackerSystem/f2fs
                  pack_img_raw_new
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
                  raw_s
                  break
                  ;;
              esac
            done
            return
          }
          raw_s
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
          size_papka() {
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
                        check_size_img
                      else
                        get_size="0"
                        get_add="1048576"
                        check_size_img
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
                      size_papka
                      return
                      break
                    fi
                    break
                    ;;
                  *)
                    clear
                    echo
                    echo "      Вводите цифры, соответствующие меню."
                    size_papka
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
          size_papka
          break
          ;;

        6)
          clear
          cd /data/local/UnpackerSystem
          symlink() {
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
                      symlink
                      return
                      break
                    fi
                    break
                    ;;
                  *)
                    clear
                    echo
                    echo " Вводите цифры, соответствующие меню."
                    symlink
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
          symlink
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
