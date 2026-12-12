# ============================================================================
# menu.d/52_tools_images.sh
# Other tools: sparse/zstd/lz4 images, resize
#
# This file is sourced by `menu`; it only defines functions (nothing runs on load).
# Functions: menu_sin_convert, convert_sin_in_dir, menu_decompress, decompress_in_dir, menu_compress, compress_in_dir, choose_compression_format, resize_ext4_to_blockcount
# ============================================================================

menu_sin_convert() {
  echo
  echo "..$M_cd_hint_sin"
  read b && $b
  if [ $(echo $?) -eq 0 ]; then
    clear
    dir_dat=$UKA_BIN
    nd=$(echo $b | busybox awk '{ print $2 }' | busybox sed 's!^/!!')
    v=$(busybox find . -maxdepth 1 -name '*.sin' 2>/dev/null | busybox sed 's!./!!')

    convert_sin_in_dir() {
      echo
      echo ".....$M_converting"
      echo
      if [ ! -z "$(echo "$file" | busybox grep ".sin$")" ]; then

        name_sin="$(busybox basename ${file%%.*})"

        sony_dump "$PWD" "$file"
        if [ $(echo $?) -eq 0 ]; then
          num="$(busybox find -maxdepth 1 | busybox grep -Ev ".sin$|.crt$|.img$|.log$|.txt$" | busybox grep "$name_sin")"
          busybox mv -f "$num" "$name_sin"_sin.img && file=/"$nd"/"$name_sin"_sin.img
          echo
          echo ".....$M_done_ok"
          printf ".....$M_got_file\n" "$file"
          echo
        else
          echo
          echo ".....$M_sin_err_convert"
          echo
        fi
      fi
      return
    }

    set -- $v

    if [ ! -z "$v" ]; then
      echo
      echo ".....$M_choose_file"
      echo
      select menu in $v "$M_exit_main"; do
        case $REPLY in
          [1-9]*)
            i="$#"
            let i=i+1
            file=$(echo "$@" | busybox cut -d' ' -f"$REPLY")
            if [ ! -z "$file" -a "$REPLY" -lt "$i" ]; then
              clear
              convert_sin_in_dir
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
              echo "      $M_enter_menu_digits"
              menu_sin_convert
              return
              break
            fi
            break
            ;;
          *)
            clear
            echo
            echo "      $M_enter_menu_digits"
            menu_sin_convert
            return
            break
            ;;
        esac
      done
    else
      echo
      printf ".....$M_sin_no_files\n" "$nd"
      echo
      main_menu
      return
    fi
    echo
  else
    echo
    echo ".....$M_err_cd"
    echo
    echo "$M_err_dir_retype"
    echo
    menu_sin_convert
    return
  fi
  return
}

menu_decompress() {
  echo
  echo "..$M_cd_hint_lz4"
  read b && $b
  if [ $(echo $?) -eq 0 ]; then
    clear
    dir_dat=$UKA_BIN
    nd=$(echo $b | busybox awk '{ print $2 }' | busybox sed 's!^/!!')

    #v=$(busybox find . -maxdepth 1 -name '*.lz4' 2> /dev/null | busybox sed 's!./!!')

    v=$(for fol in $(busybox find . -maxdepth 1 -name "*.lz4" -o -name "*.lzma" -o -name "*.zst" -o -name "*.xz" -type f); do
      mag="$($UKA_BIN/file -m $UKA_BIN/magic "$fol" 2>/dev/null | busybox awk '{ print $2 }')"
      if [ "$mag" == "lzma" -o "$mag" == "lz4" -o "$mag" == "xz" -o ! -z "$(busybox hexdump -C -n 2000 "$fol" 2>/dev/null | busybox grep -o "28 b5 2f fd" 2>/dev/null)" ]; then
        echo "$fol"
      fi
    done | busybox sort -f)

    decompress_in_dir() {
      o="$(busybox basename $file)"
      o_name=${o%.*}
      file_or="$(echo "$file" | busybox sed 's!^./!!')"
      file_print="$(echo "$o_name" | busybox sed 's!^./!!')"
      echo
      printf ".....$M_extracting_from\n" "$nd" "$file_or"
      echo
      #lz4 -df --no-sparse "$file"

      zstd64 -df "$file"

      if [ "$?" -eq "0" ]; then
        echo
        echo ".....$M_done_ok"
        printf ".....$M_got_file_path\n" "$nd" "${file_print}"
        echo
        return
      else
        echo
        echo ".....$M_extract_fail"
        echo
        return
      fi
      return
    }

    set -- $v

    if [ ! -z "$v" ]; then
      echo
      echo ".....$M_choose_file_convert"
      echo
      select menu in $v "$M_exit_main"; do
        case $REPLY in
          [1-9]*)
            i="$#"
            let i=i+1
            file=$(echo "$@" | busybox cut -d' ' -f"$REPLY")
            if [ ! -z "$file" -a "$REPLY" -lt "$i" ]; then
              clear
              decompress_in_dir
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
              echo "      $M_enter_menu_digits"
              menu_decompress
              return
              break
            fi
            break
            ;;
          *)
            clear
            echo
            echo "      $M_enter_menu_digits"
            menu_decompress
            return
            break
            ;;
        esac
      done
    else
      echo
      printf ".....$M_lz4_no_files\n" "$nd"
      echo
      main_menu
      return
    fi
    echo
  else
    echo
    echo ".....$M_err_cd"
    echo
    echo "$M_err_dir_retype"
    echo
    menu_decompress
    return
  fi
  return
}

menu_compress() {
  echo
  echo "..$M_cd_hint_img_file"
  read b && $b
  if [ $(echo $?) -eq 0 ]; then
    clear
    dir_dat=$UKA_BIN
    nd=$(echo $b | busybox awk '{ print $2 }' | busybox sed 's!^/!!')
    v=$(busybox find . -maxdepth 1 -name '*.img' 2>/dev/null | busybox sed 's!./!!')

    compress_in_dir() {
      clear
      if [ "$part_name" == "zst" ]; then
        part_name="zstd"
        part_print="zst"
      else
        part_name="$part_name"
        part_print="$part_name"
      fi
      echo
      printf ".....$M_compressing_to\n" "$part_print"
      echo
      zstd64 --adapt --format="$part_name" -f "$file_conv"
      if [ "$?" -eq "0" ]; then
        echo
        echo ".....$M_done_ok"
        printf ".....$M_got_file_ext\n" "$nd" "${file_conv}" "${part_print}"
        echo
        return
      else
        echo
        echo ".....$M_convert_fail_plain"
        echo
        return
      fi
      return
    }

    choose_compression_format() {
      clear
      v=$(echo "lz4" "zst" "xz" lzma)

      set -- $v
      echo
      echo ".....$M_lz4_choose_fmt"
      echo
      select menu in $v "$M_exit_main"; do
        case $REPLY in
          [1-9]*)
            i="$#"
            let i=i+1
            file=$(echo "$@" | busybox cut -d' ' -f"$REPLY")
            if [ ! -z "$file" -a "$REPLY" -lt "$i" ]; then

              part_name="$file"

              compress_in_dir
              return
              break
            elif [ "$REPLY" == "$i" ]; then
              clear
              #main_menu
              return
              break
            else
              clear
              echo
              echo "      $M_enter_menu_digits"
              choose_compression_format
              return
              break
            fi
            break
            ;;
          *)
            clear
            echo
            echo "      $M_enter_menu_digits"
            choose_compression_format
            return
            break
            ;;
        esac
      done
      return
    }

    set -- $v

    if [ ! -z "$v" ]; then
      #if [ "$#" -le "10" ]; then
      echo
      echo ".....$M_choose_file_convert"
      echo
      select menu in $v "$M_exit_main"; do
        case $REPLY in
          [1-9]*)
            i="$#"
            let i=i+1
            file=$(echo "$@" | busybox cut -d' ' -f"$REPLY")
            if [ ! -z "$file" -a "$REPLY" -lt "$i" ]; then
              clear
              file_conv="$file"
              choose_compression_format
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
              echo "      $M_enter_menu_digits"
              menu_compress
              return
              break
            fi
            break
            ;;
          *)
            clear
            echo
            echo "      $M_enter_menu_digits"
            menu_compress
            return
            break
            ;;
        esac
      done
    else
      echo
      printf ".....$M_lz4_no_img\n" "$nd"
      echo
      main_menu
      return
    fi
    echo
  else
    echo
    echo ".....$M_err_cd"
    echo
    echo "$M_err_dir_retype"
    echo
    menu_compress
    return
  fi
  return
}

resize_ext4_to_blockcount() {
  blockcount=$(tune2fs -l ./$obraz | busybox awk '/Block count/ { print $3 }')
  size=$(stat -c %s ./$obraz)
  size_obraz=$(busybox expr $blockcount \* 4096)
  if [ -f ./$obraz ]; then
    busybox test "$size" -lt "$size_obraz"
    if [ "$?" -eq "0" ]; then
      busybox truncate -s $size_obraz ./$obraz
      printf " .....$M_got_image_size\n" "$obraz" "$size_obraz"
      printf ".....$M_saved_qfil\n" "$UKA_WORK"
    else
      printf " .....$M_got_image_size\n" "$obraz" "$size"
      printf ".....$M_saved_qfil\n" "$UKA_WORK"
    fi
  fi
}
