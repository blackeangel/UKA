# ============================================================================
# menu.d/41_build_dat.sh
# Main menu item 8: build and convert to .new.dat
#
# This file is sourced by `menu`; it only defines functions (nothing runs on load).
# Functions: pack_dat_orig_size, pack_dat_custom_size, pack_dat_auto_size, menu_build_dat, pack_dat_from_custom_dir
# ============================================================================

pack_dat_orig_size() {
  cd /data/local/UnpackerSystem
  dir=/data/local/binary
  d=$(for a in $(busybox find -maxdepth 1 ! -name "." -type d | sed 's!./!!'); do
    if [ -f "config/"$a"/"$a"_file_contexts" ]; then
      echo "$a"
    fi
  done | busybox sort -f)

  set -- $d

  if [ ! -z "$d" ]; then
    echo
    echo ".....Выберите папку для сборки:"
    echo
    select menu in $d "Выход в главное меню"; do
      case $REPLY in
        [1-9]*)
          i="$#"

          let i=i+1

          file=$(echo "$@" | busybox cut -d' ' -f"$REPLY")
          if [ ! -z "$file" -a "$REPLY" -lt "$i" ]; then
            clear
            pack_d="$file"
            config="config/$pack_d"

            size=100
            #. ${dir}/pack_img_dat
            . $file_size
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
            pack_dat_orig_size
            return
            break
          fi
          break
          ;;
        *)
          clear
          echo
          echo " Вводите цифры, соответствующие меню."
          pack_dat_orig_size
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

pack_dat_custom_size() {
  cd /data/local/UnpackerSystem
  dir=/data/local/binary
  d=$(for a in $(busybox find -maxdepth 1 ! -name "." -type d | busybox sed 's!./!!'); do
    if [ -f "config/"$a"/"$a"_file_contexts" ]; then
      echo "$a"
    fi
  done | busybox sort -f)

  set -- $d

  if [ ! -z "$d" ]; then
    echo
    echo ".....Выберите папку для сборки:"
    echo
    select menu in $d "Выход в главное меню"; do
      case $REPLY in
        [1-9]*)
          i="$#"

          let i=i+1

          file=$(echo "$@" | busybox cut -d' ' -f"$REPLY")
          if [ ! -z "$file" -a "$REPLY" -lt "$i" ]; then
            clear
            pack_d="$file"
            config="config/$pack_d"

            size=111
            set -- $size
            if [ -f ./"$config"/"$pack_d"*_avb.img ]; then
              file_sh=./"$config"/"$pack_d"*_pack_avb_sparse.sh
            else
              file_sh=./"$config"/"$pack_d"*_pack_sparse.sh
            fi
            #file_size=${dir}/pack_img_dat
            if [ "$size_add" == "1" ]; then
              ask_size_to_add
            else
              ask_size_bytes
            fi
            return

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
            pack_dat_custom_size
            return
            break
          fi
          break
          ;;
        *)
          clear
          echo
          echo " Вводите цифры, соответствующие меню."
          pack_dat_custom_size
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

pack_dat_auto_size() {

  ask_free_space

  cd /data/local/UnpackerSystem
  dir=/data/local/binary
  d=$(for a in $(busybox find -maxdepth 1 ! -name "." -type d | busybox sed 's!./!!'); do
    if [ -f "config/"$a"/"$a"_file_contexts" ]; then
      echo "$a"
    fi
  done | busybox sort -f)

  set -- $d

  if [ ! -z "$d" ]; then
    echo
    echo ".....Выберите папку для сборки:"
    echo
    select menu in $d "Собрать все образы" "Выход в главное меню" "Завершение работы"; do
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
            #file_size=${dir}/pack_img_dat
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

            clear
            for br_pack in "$@"; do
              check_dat="222"
              pack_d="$br_pack"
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
              #file_size=${dir}/pack_img_dat
              if busybox test -s ./"$config"/"$pack_d"*_avb.img; then
                file_sh=./"$config"/"$pack_d"*_pack_avb_sparse.sh
              else
                file_sh=./"$config"/"$pack_d"*_pack_sparse.sh
                busybox sed -e "s!-l [0-9]*!-l "$r_size"!" $file_sh >"$config"/"$pack_d"_gsize.sh
              fi
              . $file_size
              sleep 3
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
            pack_dat_auto_size
            return
            break
          fi
          break
          ;;
        *)
          clear
          echo
          echo " Вводите цифры, соответствующие меню."
          pack_dat_auto_size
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

menu_build_dat() {
  file_size=${dir}/pack_img_dat
  check_dat="222"
  echo
  echo "      Меню: Сборка и конвертация в .dat"
  echo
  select img in "Собрать .img -> .dat" "Собрать .img с вводом размера -> .dat" "Собрать .img с размером папки для сборки -> .dat" "Конвертировать \".img\" в \".dat\"" "Выход в главное меню" "Завершение работы"; do
    case $REPLY in
      1)
        clear
        erof="0"
        set -- $erof
        choose_outdir
        pack_dat_orig_size
        break
        ;;
      2)
        clear
        erof="0"
        set -- $erof
        choose_outdir
        pack_dat_custom_size
        break
        ;;
      3)
        clear
        erof="0"
        set -- $erof
        choose_outdir
        pack_dat_auto_size
        break
        ;;
      4)
        clear
        pack_dat_from_custom_dir() {
          echo
          echo "..Перейдите в папку где находится файл \".img\", например: cd /sdcard"
          read b && $b
          if [ $(echo $?) -eq 0 ]; then
            clear
            dir_dat=/data/local/binary
            nd=$(echo $b | busybox awk '{ print $2 }')
            v=$(for sparse in $(busybox find . -maxdepth 1 -name '*.img' -type f 2>/dev/null); do
              if [ ! -z "$(busybox hexdump -C -n 20000 "$sparse" | busybox grep -Eo '3a ff 26 ed|30 50 4c 41')" -o ! -z "$(busybox hexdump -C -n 2000 "$sparse" | busybox awk '/00000430/ { print $10$11 }' | busybox grep -o "53ef")" -o ! -z "$(busybox hexdump -C -n 2000 "$sparse" | busybox awk '/00000400/ { print $2$3$4$5 }' | busybox grep -o "e2e1f5e0")" ]; then
                echo "$sparse"
              fi
            done | busybox sort -f)

            set -- $v

            if [ ! -z "$v" ]; then
              echo
              echo ".....Выберите файл для конвертации в \".dat\":"
              echo
              select menu in $v "Выход в главное меню"; do
                case $REPLY in
                  [1-9]*)
                    i="$#"
                    let i=i+1
                    file=$(echo "$@" | busybox cut -d' ' -f"$REPLY")
                    if [ ! -z "$file" -a "$REPLY" -lt "$i" ]; then
                      clear
                      br_check="false"
                      . ${dir_dat}/konvert_img_dat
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
                      pack_dat_from_custom_dir
                      return
                      break
                    fi
                    break
                    ;;
                  *)
                    clear
                    echo
                    echo "      Вводите цифры, соответствующие меню."
                    pack_dat_from_custom_dir
                    return
                    break
                    ;;
                esac
              done
            else
              echo
              echo ....."В папке \"$nd\" нет образов \".img\" для конвертации."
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
            pack_dat_from_custom_dir
            return
          fi
          return
        }
        pack_dat_from_custom_dir
        break
        ;;
      5)
        clear
        main_menu
        break
        ;;
      6)
        clear
        break
        ;;
      *) echo "Вводите цифру, соответствующую пунктам Меню: Сборка и конвертация в .dat." ;;
    esac
  done
  return
}
