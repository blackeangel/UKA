# ============================================================================
# menu.d/51_tools_avb.sh
# Other tools: AVB / vbmeta (read, patch, keys)
#
# This file is sourced by `menu`; it only defines functions (nothing runs on load).
# Functions: menu_avb, apply_vbmeta_patch, read_vbmeta_flags, patch_vbmeta_in_dir, choose_vbmeta_file, show_avb_info, extract_avb_key, generate_avb_key
# ============================================================================

menu_avb() {
  echo
  select img in "$M_avb_patch_vbmeta" "$M_avb_view" "$M_avb_extract_pubkey" "$M_avb_make_key" "$M_avb_replace_pubkey" "$M_avb_sign_boot" "$M_exit_main" "$M_menu_exit"; do
    case $REPLY in
      1)
        clear

        apply_vbmeta_patch() {
          clear
          echo
          echo ".....$M_avb_search_values"

          read_vbmeta_flags() {
            tru="$(avbtool info_image --image "$file" | busybox awk '/Flags:/ NR == 1 {if($2 == 3) { print $2 }}')"
            rolbak="$(avbtool info_image --image "$file" | busybox awk '/Rollback Index:/ NR == 1 {if($3 == 0) { print $3 }}')"
            return
          }
          #true_vb

          #if [ "$tru" != 3 -o "$rolbak" != 0 ]; then
          real_nd="$(echo /"$nd" | busybox grep -o "/dev/block")"
          if [ -z "$real_nd" ]; then

            file_name="$(echo "$file" | busybox sed 's!.img$!!')"
            file_orig="$file"
            file_path="${file_name}_path.img"
            busybox cp -f "$file_orig" "$file_path"
          #python39 $UKA_BIN/bin_system/int.py "$file" "7b" "03"
          #echo '7b: 03' | xxd -r - "$file"
          else
            file_orig="$file"
            file_path="$file"
          fi

          #for vb in "78: $num_path" "74: 00000000" "7c: 00000000"; do

          echo "78: $num_path" | $UKA_BIN/xxd -r - "$file_path"

          #done

          if [ $(echo $?) -eq 0 ]; then
            file="$file_path"
            read_vbmeta_flags

            #if [ "$tru" == 3 -a "$rolbak" == 0 ]; then
            if [ -z "$real_nd" ]; then
              echo
              printf ".....$M_avb_patched_to\n" "$nd" "$file_orig" "$nd" "$file_path"
              printf ".....$M_avb_patch_status\n" "$file_vbm"
              echo
            else
              echo
              printf ".....$M_avb_patched\n" "$nd" "$file_orig"
              printf ".....$M_avb_patch_status\n" "$file_vbm"
              echo
            fi
          else
            echo
            printf ".....$M_avb_patch_fail\n" "$nd" "$file"
            echo
          #fi
          fi
          #else
          #echo
          #$echo ".....Файл /"$nd"/"$file" уже пропатчен!"
          #echo
          #fi
        }
        patch_vbmeta_in_dir() {
          echo
          echo "..$M_cd_hint_vbmeta"
          read b && $b
          if [ $(echo $?) -eq 0 ]; then
            clear
            nd=$(echo $b | busybox awk '{ print $2 }' | busybox sed 's!^/!!')

            v=$(for a in $(busybox find . -maxdepth 1 -name "*.img" -type f -o -name "vbmeta*" | busybox sed 's!./!!'); do

              if [ ! -z "$(busybox hexdump -C -n 20 "$a" 2>/dev/null | busybox grep -o "41 56 42 30")" ]; then
                echo "$a"
              fi
            done | busybox sort -f)

            set -- $v

            if [ ! -z "$v" ]; then
              echo
              echo ".....$M_avb_choose_patch_file"
              echo
              select menu in $v "$M_exit_main"; do
                case $REPLY in
                  [1-9]*)
                    i="$#"
                    let i=i+1
                    file=$(echo "$@" | busybox cut -d' ' -f"$REPLY")
                    if [ ! -z "$file" -a "$REPLY" -lt "$i" ]; then
                      #clear

                      choose_vbmeta_file() {
                        clear
                        v=$(echo "Disable_dm_verity" "Disable_dm_verification" "Disable_dm_verity+Disable_dm_verification")

                        set -- $v
                        echo
                        echo ".....$M_avb_choose_patch"
                        echo
                        select menu in $v "$M_exit_main"; do
                          case $REPLY in
                            [1-9]*)
                              i="$#"
                              let i=i+1
                              file_vbm=$(echo "$@" | busybox cut -d' ' -f"$REPLY")
                              if [ ! -z "$file_vbm" -a "$REPLY" -lt "$i" ]; then
                                if [ "$file_vbm" == "Disable_dm_verity" ]; then
                                  num_path="00000001"
                                  apply_vbmeta_patch
                                elif [ "$file_vbm" == "Disable_dm_verification" ]; then
                                  num_path="00000002"
                                  apply_vbmeta_patch
                                elif [ "$file_vbm" == "Disable_dm_verity+Disable_dm_verification" ]; then
                                  num_path="00000003"
                                  apply_vbmeta_patch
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
                                echo "      $M_enter_menu_digits"
                                choose_vbmeta_file
                                return
                                break
                              fi
                              break
                              ;;
                            *)
                              clear
                              echo
                              echo "      $M_enter_menu_digits"
                              choose_vbmeta_file
                              return
                              break
                              ;;
                          esac
                        done
                        return
                      }
                      choose_vbmeta_file
                      #main_menu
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
                      patch_vbmeta_in_dir
                      return
                      break
                    fi
                    break
                    ;;
                  *)
                    clear
                    echo
                    echo "      $M_enter_menu_digits"
                    patch_vbmeta_in_dir
                    return
                    break
                    ;;
                esac
              done
            else
              echo
              printf ".....$M_avb_no_vbmeta\n" "$nd"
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
            patch_vbmeta_in_dir
            return
          fi
          return
        }
        patch_vbmeta_in_dir
        break
        ;;
      2)
        clear
        show_avb_info() {
          echo
          echo "..$M_cd_hint_any_img"
          read b && $b
          if [ $(echo $?) -eq 0 ]; then
            clear
            echo
            echo ".....$M_searching_files"
            nd=$(echo $b | busybox awk '{ print $2 }' | busybox sed 's!^/!!')

            v=$(for a in $(busybox find -maxdepth 1 -name "*.img" -o -name '*.win' -type f -o -name "vbmeta*" -a -type l | busybox sed 's!./!!'); do

              #if [ ! -z "$(busybox hexdump -C -n 20 "$a" 2> /dev/null | busybox grep -o "41 56 42 30")" -o ! -z "$(busybox hexdump -C -n 2000 "$a" 2> /dev/null | busybox grep '3a ff 26 ed')" -o ! -z "$(busybox hexdump -C -n 2000 "$a" 2> /dev/null | busybox awk '/00000430/ { print $10$11 }' | busybox grep "53ef")" -o ! -z "$(busybox hexdump -C -n 2000 "$a" 2> /dev/null | busybox grep -o '41 4e 44 52 4f 49 44 21')" -o ! -z "$(busybox hexdump -C -n 2000 "$a" 2> /dev/null | busybox grep -o 'e2 e1 f5 e0')" -o ! -z "$(busybox hexdump -C -n 2000 "$a" 2> /dev/null | busybox grep -o '10 20 f5 f2 ')" ]; then
              echo "$a"
              #fi
            done | busybox sort -f)

            set -- $v

            if [ ! -z "$v" ]; then
              clear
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

                      t=$(printf "     $M_file_path" "$nd" "$file")
                      g=${#t}
                      ggg="$(busybox expr "$g" - 6)"
                      gg="$(busybox seq -s- "$ggg" | busybox tr -d '[:digit:]')"
                      #gg1="$(busybox seq -s- 28 | busybox tr -d '[:digit:]')"
                      clear
                      echo
                      echo
                      echo "    $gg"
                      echo "$t"
                      echo "    $gg"
                      #echo "     ------------------------------"
                      #echo "     Файл: /"$nd"/"$file""
                      #echo "     ------------------------------"
                      echo
                      f_avb=$UKA_TMP/avb.txt
                      avbtool info_image --image "$file" >"$f_avb" 2>&1
                      if [ ! -z "$(busybox cat "$f_avb" | busybox grep -o "Minimum libavb version:")" ]; then
                        busybox cat "$f_avb"
                      else
                        echo "     $M_avb_not_found"
                      fi
                      echo
                      echo "    $gg"
                      echo
                      busybox rm -f "$f_avb"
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
                      show_avb_info
                      return
                      break
                    fi
                    break
                    ;;
                  *)
                    clear
                    echo
                    echo "      $M_enter_menu_digits"
                    show_avb_info
                    return
                    break
                    ;;
                esac
              done
            else
              echo
              printf ".....$M_no_img_files\n" "$nd"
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
            show_avb_info
            return
          fi
          return
        }
        show_avb_info
        break
        ;;

      3)
        clear
        unset key_extract_dir
        extract_avb_key() {
          echo
          echo "..$M_cd_hint_any_img"
          read b && $b
          if [ $(echo $?) -eq 0 ]; then
            clear
            echo
            echo ".....$M_searching_files"
            nd=$(echo $b | busybox awk '{ print $2 }' | busybox sed 's!^/!!')

            v=$(for a in $(busybox find . -maxdepth 1 -name "*.img" -o -name "*.win" -type f | busybox sed 's!./!!'); do

              #if [ ! -z "$(busybox hexdump -C -n 20 "$a" 2> /dev/null | busybox grep -o "41 56 42 30")" -o ! -z "$(busybox hexdump -C -n 2000 "$a" 2> /dev/null | busybox grep '3a ff 26 ed')" -o ! -z "$(busybox hexdump -C -n 2000 "$a" 2> /dev/null | busybox awk '/00000430/ { print $10$11 }' | busybox grep "53ef")" -o ! -z "$(busybox hexdump -C -n 2000 "$a" 2> /dev/null | busybox grep -o '41 4e 44 52 4f 49 44 21')" -o ! -z "$(busybox hexdump -C -n 2000 "$a" | busybox grep -o 'e2 e1 f5 e0')" -o ! -z "$(busybox hexdump -C -n 2000 "$a" | busybox grep -o '10 20 f5 f2 ')" ]; then
              echo "$a"
              #fi
            done | busybox sort -f)

            set -- $v

            if [ ! -z "$v" ]; then
              clear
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
                      . $UKA_BIN/extract_key "$file"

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
                      extract_avb_key
                      return
                      break
                    fi
                    break
                    ;;
                  *)
                    clear
                    echo
                    echo "      $M_enter_menu_digits"
                    extract_avb_key
                    return
                    break
                    ;;
                esac
              done
            else
              echo
              printf ".....$M_no_img_files\n" "$nd"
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
            extract_avb_key
            return
          fi
          return
        }
        extract_avb_key
        break
        ;;
      4)
        clear
        generate_avb_key() {
          v=$(echo "RSA2048" "RSA4096" "RSA8192")

          set -- $v
          echo
          echo ".....$M_avb_choose_algo"
          echo
          select menu in $v "$M_exit_main"; do
            case $REPLY in
              [1-9]*)
                i="$#"
                let i=i+1
                file=$(echo "$@" | busybox cut -d' ' -f"$REPLY")
                if [ ! -z "$file" -a "$REPLY" -lt "$i" ]; then
                  rs="$(echo "$file" | busybox sed 's!RSA!!')"
                  out_gen_key=$UKA_WORK/UnpackerSystem/gen_keys
                  mkdir "$out_gen_key" 2>/dev/null
                  time="$(busybox date +%H_%M_%S)"
                  clear
                  echo
                  printf ".....$M_avb_making_keys\n" "${file}" "${time}" "${file}" "${time}"

                  openssl genpkey -algorithm RSA -pkeyopt rsa_keygen_bits:"$rs" -outform PEM -out "$out_gen_key"/"$file"_${time}_private.pem >/dev/null 2>&1
                  if [ $(echo $?) -eq 0 ]; then

                    echo
                    printf ".....$M_avb_private_ok \n" "$file" "${time}"
                    printf ".....$M_avb_private_saved\n" "$out_gen_key" "$file" "${time}"

                    avbtool extract_public_key --key "$out_gen_key"/"$file"_${time}_private.pem --output "$out_gen_key"/"$file"_${time}_pubkey.pem
                    if [ $(echo $?) -eq 0 ]; then
                      sleep 1
                      echo
                      printf ".....$M_avb_pubkey_ok\n" "$file" "${time}"
                      printf ".....$M_avb_pubkey_saved\n" "$out_gen_key" "$file" "${time}"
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
                  echo "      $M_enter_menu_digits"
                  generate_avb_key
                  return
                  break
                fi
                break
                ;;
              *)
                clear
                echo
                echo "      $M_enter_menu_digits"
                generate_avb_key
                return
                break
                ;;
            esac
          done
          return
        }
        generate_avb_key
        break
        ;;
      5)
        clear
        . $UKA_BIN/rem_key
        break
        ;;
      6)
        clear
        . image_sign
        #main_menu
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

      *)
        clear
        echo
        echo "      $M_enter_this_menu_digits"
        menu_avb
        return
        break
        ;;
    esac
  done
  return
}
