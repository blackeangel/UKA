# ============================================================================
# menu.d/60_clean.sh
# Main menu item 12: clean the work folders
#
# Empties (deletes and re-creates) one of $UKA_WORK/Unpacker* or all of them.
#
# This file is sourced by `menu`; it only defines functions (nothing runs on load).
# Functions: clean_folder, menu_clean
# ============================================================================

# clean_folder DIR -> empties DIR; only folders named Unpacker* are accepted
clean_folder() {
  case ${1##*/} in
    Unpacker?*) ;;
    *) return 1 ;;
  esac
  rm -rf "$1"
  mkdir "$1"
  chmod 755 "$1"
  echo
  printf "$M_clean_done\n" "$1"
  echo
}

menu_clean() {
  echo
  echo "      $M_clean_title"
  echo
  c_alert
  echo " $M_clean_warning "
  c_reset
  c_white
  _mc_names="System Qfil Contexts Payload Super UpdateApp Preloader Boot"
  set --
  for _mc_n in $_mc_names; do
    set -- "$@" "$UKA_WORK/Unpacker$_mc_n"
  done
  if uka_pick "$M_clean_choose" "$@" "$M_clean_all"; then
    clear
    if [ "$UKA_PICK" = "$M_clean_all" ]; then
      for _mc_n in $_mc_names; do
        clean_folder "$UKA_WORK/Unpacker$_mc_n"
      done
    else
      clean_folder "$UKA_PICK"
    fi
  fi
  clear
  main_menu
}
