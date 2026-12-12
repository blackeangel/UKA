# ============================================================================
# menu.d/43_convert.sh
# Main menu item 10: convert sparse <-> raw
#
# This file is sourced by `menu`; it only defines functions (nothing runs on load).
# Functions: menu_convert, convert_raw_to_sparse_in_dir, convert_sparse_to_raw_in_dir
# ============================================================================

menu_convert() {
  echo
  echo "      $M_menu_convert"
  echo
  select img in "$M_conv_raw_to_sparse" "$M_conv_sparse_to_raw" "$M_exit_main" "$M_menu_exit"; do
    case $REPLY in
      1)
        clear
        convert_raw_to_sparse_in_dir() {
          echo
          echo "..$M_cd_hint_raw_file"
          read b && $b
          if [ $(echo $?) -eq 0 ]; then
            clear
            dir_dat=$UKA_BIN
            nd=$(echo $b | busybox awk '{ print $2 }' | busybox sed 's!^/!!')
            #v=$(busybox find . -maxdepth 1 -name 'vendor*.img' -type f -o -name 'system*.img' -type f | busybox sed 's!./!!')

            #v=$(for raw in $(busybox find . -maxdepth 1 -name 'vendor*.img' -type f -o -name 'system*.img' -type f 2> /dev/null); do
            #if [ -z "$(busybox hexdump -C -n 4 "$raw" | busybox grep '3a ff 26 ed')" ]; then
            #echo "$raw"
            #fi
            #done)

            v=$(for raw in $(busybox find -maxdepth 1 -name '*.img' -type f | busybox sed 's!./!!'); do
              if [ -z "$(busybox hexdump -C -n 2000 "$raw" | busybox grep -E '3a ff 26 ed')" -a ! -z "$(busybox hexdump -C -n 2000 "$raw" | busybox awk '/00000430/ { print $10$11 }' | busybox grep "53ef")" ]; then

                echo "$raw"
              elif [ -z "$(busybox hexdump -C -n 2000 "$raw" | busybox grep '3a ff 26 ed')" -a ! -z "$(busybox hexdump -C -n 20000 "$raw" | busybox grep "30 50 4c 41")" ]; then
                echo "$raw"
              elif [ -z "$(busybox hexdump -C -n 2000 "$raw" | busybox grep '3a ff 26 ed')" -a ! -z "$(busybox hexdump -C -n 2000 "$raw" | busybox grep -o "e2 e1 f5 e0")" ]; then
                echo "$raw"
              elif [ -z "$(busybox hexdump -C -n 2000 "$raw" | busybox grep '3a ff 26 ed')" -a ! -z "$(busybox hexdump -C -n 2000 "$raw" | busybox grep -o "10 20 f5 f2")" ]; then
                echo "$raw"
              fi
            done | busybox sort -f)

            set -- $v

            if [ ! -z "$v" ]; then
              echo
              printf "...$M_current_dir\n" "$nd"
              echo "...$M_conv_only_raw"
              free_space="$(busybox df -h "$PWD" | busybox tail -1 | busybox awk '{ print $(NF-2) }')"
              printf "...$M_free_in\n" "${nd}" "$free_space"
              echo

              echo ".....$M_conv_choose_to_sparse"
              echo
              select menu in $v "$M_exit_main"; do
                case $REPLY in
                  [1-9]*)
                    i="$#"
                    let i=i+1
                    file=$(echo "$@" | busybox cut -d' ' -f"$REPLY")
                    if [ ! -z "$file" -a "$REPLY" -lt "$i" ]; then
                      clear
                      . ${dir_dat}/konvert_raw_sparse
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
                      convert_raw_to_sparse_in_dir
                      return
                      break
                    fi
                    break
                    ;;
                  *)
                    clear
                    echo
                    echo "      $M_enter_menu_digits"
                    convert_raw_to_sparse_in_dir
                    return
                    break
                    ;;
                esac
              done
            else
              echo
              printf "...$M_conv_no_raw\n" "$nd"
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
            convert_raw_to_sparse_in_dir
            return
          fi
          return
        }
        convert_raw_to_sparse_in_dir
        break
        ;;
      2)
        clear
        convert_sparse_to_raw_in_dir() {
          echo
          echo "..$M_cd_hint_sparse_file"
          read b && $b
          if [ $(echo $?) -eq 0 ]; then
            clear
            dir_dat=$UKA_BIN
            nd=$(echo $b | busybox awk '{ print $2 }' | busybox sed 's!^/!!')
            v=$(for sparse in $(busybox find . -maxdepth 1 -name '*.img' -type f 2>/dev/null); do
              if [ ! -z "$(busybox hexdump -C -n 2000 "$sparse" | busybox grep '3a ff 26 ed')" ]; then
                echo "$sparse"
              fi
            done | busybox sort -f)

            set -- $v

            if [ ! -z "$v" ]; then
              echo
              printf "...$M_current_dir\n" "$nd"
              echo "...$M_conv_only_sparse"
              free_space="$(busybox df -h "$PWD" | busybox tail -1 | busybox awk '{ print $(NF-2) }')"
              printf "...$M_free_in\n" "${nd}" "$free_space"
              echo
              echo ".....$M_conv_choose_to_raw"
              echo
              select menu in $v "$M_exit_main"; do
                case $REPLY in
                  [1-9]*)
                    i="$#"
                    let i=i+1
                    file=$(echo "$@" | busybox cut -d' ' -f"$REPLY")
                    if [ ! -z "$file" -a "$REPLY" -lt "$i" ]; then
                      clear
                      . ${dir_dat}/konvert_sparse_raw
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
                      convert_sparse_to_raw_in_dir
                      return
                      break
                    fi
                    break
                    ;;
                  *)
                    clear
                    echo
                    echo "      $M_enter_menu_digits"
                    convert_sparse_to_raw_in_dir
                    return
                    break
                    ;;
                esac
              done
            else
              echo
              printf "...$M_conv_no_sparse\n" "$nd"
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
            convert_sparse_to_raw_in_dir
            return
          fi
          return
        }
        convert_sparse_to_raw_in_dir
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
      *) echo "$M_conv_bad_choice" ;;
    esac
  done
  return
}
