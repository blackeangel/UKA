# ============================================================================
# menu.d/11_settings.sh
# Main menu item 1: settings (language, work folder, tool check, paths)
#
# This file is sourced by `menu`; it only defines functions (nothing runs on load).
# Functions: menu_settings, settings_work_folder, settings_check_tools, settings_about
# ============================================================================

# Tools every flow depends on. A missing one means a wrong or incomplete install.
UKA_CORE_TOOLS="busybox abr sdat2img img2sdat mkfs.erofs extract.erofs fsck.erofs dump.erofs avbtool lpmake lpunpack make_ext4fs simg2img img2simg e2fsdroid"

settings_work_folder() {
  echo
  echo "$M_work_prompt"
  printf '%s' "=> "
  read -r _sw_p
  case $_sw_p in
    '') # automatic choice
      uka_conf_set work ''
      unset UKA_WORK
      uka_pick_work
      ;;
    0) return 0 ;;
    *)
      if ! uka_path_ok "$_sw_p"; then
        echo "$M_work_bad_chars"
        return 1
      fi
      mkdir -p "$_sw_p" 2>/dev/null
      if ! uka_dir_ok "$_sw_p"; then
        echo "$M_work_bad_fs"
        return 1
      fi
      UKA_WORK=$_sw_p
      uka_conf_set work "$_sw_p"
      ;;
  esac
  export UKA_WORK
  uka_workdirs
  printf "$M_work_set\n" "$UKA_WORK"
  return 0
}

settings_check_tools() {
  echo
  printf "$M_tools_title\n" "$UKA_BIN"
  echo
  for _sc_t in $UKA_CORE_TOOLS; do
    if [ ! -e "$UKA_BIN/$_sc_t" ]; then
      printf '   %-16s %s\n' "$_sc_t" "$M_tools_missing"
    elif [ ! -x "$UKA_BIN/$_sc_t" ]; then
      printf '   %-16s %s\n' "$_sc_t" "$M_tools_noexec"
    else
      printf '   %-16s %s\n' "$_sc_t" "$M_tools_ok"
    fi
  done
  echo
}

settings_about() {
  echo
  printf "$M_about_version\n" "$UKA_VERSION"
  printf "$M_about_bin\n" "$UKA_BIN"
  printf "$M_about_work\n" "$UKA_WORK"
  printf "$M_about_state\n" "$UKA_STATE"
  printf "$M_about_tmp\n" "$UKA_TMP"
  printf "$M_about_lang\n" "$UKA_LANG"
  echo
}

menu_settings() {
  echo
  echo "      $M_settings_title"
  echo
  _ms_lang=$(printf "$M_settings_lang" "$UKA_LANG")
  _ms_work=$(printf "$M_settings_work" "$UKA_WORK")
  select _ms_item in "$_ms_lang" "$_ms_work" "$M_settings_tools" "$M_settings_about" "$M_back_main"; do
    case $REPLY in
      1)
        clear
        uka_lang_menu
        clear
        menu_settings
        return
        ;;
      2)
        clear
        settings_work_folder
        menu_settings
        return
        ;;
      3)
        clear
        settings_check_tools
        menu_settings
        return
        ;;
      4)
        clear
        settings_about
        menu_settings
        return
        ;;
      5)
        clear
        main_menu
        return
        ;;
      *)
        clear
        echo
        echo "      $M_enter_menu_digits"
        menu_settings
        return
        ;;
    esac
  done
  return
}
