# ============================================================================
# menu.d/61_uninstall.sh
# Main menu item 13: remove UKA
#
# UKA is a Magisk / KernelSU / APatch module, so removing it means: leave the
# "remove" marker in the module folder (the manager deletes the module and runs its
# uninstall.sh at the next boot, which also deletes what lives outside of the module:
# the settings and, for a build with a home folder, its binary/). Unpacked firmware in
# the work folders is deleted only if the user says so.
#
# This file is sourced by `menu`; it only defines functions (nothing runs on load).
# Functions: uka_ask_yn, reboot_device, menu_uninstall
# ============================================================================

# uka_ask_yn QUESTION -> 0 when the answer is yes, default no.
# The words that mean yes come from the language file (key yes_words), so every
# language can add its own ("д да" in Russian); English y/yes is always listed there.
uka_ask_yn() {
  echo
  printf '%s (y/N) ' "$1"
  read -r _ay_a
  # shellcheck disable=SC2086  # a list of single words
  for _ay_w in $M_yes_words; do
    [ "$_ay_a" = "$_ay_w" ] && return 0
  done
  return 1
}

reboot_device() {
  echo
  for _rd_n in 5 4 3 2 1; do
    printf "\r$M_reboot_in   " "$_rd_n"
    sleep 1
  done
  echo
}

menu_uninstall() {
  # the module folder (00_env.sh: uka_module_dir knows the builds that live in a home folder)
  _mu_moddir=$(uka_module_dir) || _mu_moddir=
  echo
  if [ -z "$_mu_moddir" ]; then
    # started from a plain folder: nothing is installed, nothing to unregister
    printf "$M_uninstall_portable\n" "$UKA_BIN"
    echo
    main_menu
    return
  fi
  c_alert
  echo "     $M_uninstall_question     "
  c_reset
  c_white
  if uka_ask_yn "$M_uninstall_confirm"; then
    if uka_ask_yn "$(printf "$M_uninstall_work" "$UKA_WORK")"; then
      for _mu_n in System Qfil Contexts Payload Super UpdateApp Preloader Boot; do
        rm -rf "$UKA_WORK/Unpacker$_mu_n"
      done
    fi
    rm -rf "$UKA_STATE"
    : >"$_mu_moddir/remove"
    clear
    echo
    echo "$M_uninstall_done"
    reboot_device
    reboot
    return
  fi
  clear
  main_menu
}
