#!/system/bin/sh
# ============================================================================
# UKA installer: one customize.sh for Magisk, KernelSU and APatch
#
# The manager's installer (Magisk util_functions, ksud, apd) sources this file
# with MODPATH, ZIPFILE and TMPDIR set and with ui_print, abort, set_perm and
# set_perm_recursive defined. SKIPUNZIP=1 below means that nothing is unpacked
# for us, so this script does all of it.
#
# ZIP layout (tools/build-zip.sh):
#   binary/                 menu, menu.d/, lang/ and every tool, as plain files;
#                           binary/variant.conf, when there is one, names this build (below)
#   payload/pyroot.tar.xz   the python runtime, unpacked to binary/pyroot
#   module.prop, uninstall.sh, customize.sh, META-INF/
#
# Result of the plain build (no variant.conf, or one without home=):
#   <module>/binary/              everything UKA runs; never written to later
#   <module>/system/bin/menu      absolute symlink to <module>/binary/menu,
#                                 made here because busybox unzip drops symlinks
#   /data/adb/uka/                settings; created by the menu itself
# Nothing goes to /data/local. What UKA 5.39 and older left there is migrated
# and removed at the very end, after everything else has succeeded.
#
# Result of a build that lives next to another UKA (variant.conf: id=uka-dev cmd=menu-dev
# home=/data/local/uka-dev state=/data/adb/uka-dev tmp=uka-dev legacy=no):
#   <home>/binary/                everything UKA runs; it replaces an older one with two
#                                 renames at the very end, so a failed install changes nothing
#   <home>/module.prop            a copy, for the version the menu shows
#   <module>/system/bin/<cmd>     absolute symlink to <home>/binary/menu
#   <module>/variant.conf         a copy, for uninstall.sh
#   /data/adb/uka-dev/            settings; created by the menu itself
# The work folders appear in <home> too, next to binary/. Nothing of another UKA is read,
# migrated or removed: not /data/local/binary, not /data/adb/uka, not its work folders.
#
# POSIX sh only: it runs in the managers' busybox ash, in mksh and in recovery.
# The texts come from binary/lang/<code>.lang inside the ZIP (keys inst_*).
# UKA_DATA is "/data"; only the test (tests/test-installer.sh) sets it otherwise.
# ============================================================================

# shellcheck disable=SC2034  # read by the manager's installer
SKIPUNZIP=1

UKA_DATA=${UKA_DATA:-/data}
UKA_NEED_MB=260
UKA_STEPS=4

# ---------------------------------------------------------------- texts ----

# inst_t KEY -> the text of KEY, as it is
inst_t() { eval "printf '%s' \"\${M_$1}\""; }

# inst_s KEY [ARG...] -> the text of KEY with %s filled in (no newline)
inst_s() {
  _is_f=$(inst_t "$1")
  shift
  # shellcheck disable=SC2059
  printf "$_is_f" "$@"
}

# inst_say KEY [ARG...] -> shows the text of KEY
inst_say() { ui_print "      $(inst_s "$@")"; }

# inst_step N KEY [ARG...] -> the heading of step N
inst_step() {
  _st_n=$1
  _st_k=$2
  shift 2
  ui_print " "
  ui_print "  [$_st_n/$UKA_STEPS] $(inst_s "$_st_k" "$@")"
}

# inst_cleanup -> removes what an unfinished install leaves outside of the module folder:
# the temp file and, for a build with a home folder, the staging folder (the home folder
# itself only if it is empty, so an older install and the work folders stay)
inst_cleanup() {
  rm -f "$UKA_ERR"
  [ -n "$UKA_HOME" ] || return 0
  rm -rf "${UKA_HOME:?}/.stage.$$" "${UKA_HOME:?}/.uka_write_test"
  rmdir "$UKA_HOME" 2>/dev/null || :
}

# inst_die KEY [ARG...] -> shows the reason and stops; the manager deletes the
# half-built module folder, and inst_cleanup the rest, so nothing is left behind
inst_die() {
  ui_print " "
  ui_print "  !! $(inst_s "$@")"
  inst_cleanup
  abort "  !! $(inst_t inst_abort)"
}

# inst_load_lang CODE -> reads the inst_* texts of binary/lang/CODE.lang from the ZIP
inst_load_lang() {
  _ll_f=$TMPDIR/uka_lang.$$
  unzip -p "$ZIPFILE" "binary/lang/$1.lang" >"$_ll_f" 2>/dev/null
  [ -s "$_ll_f" ] || {
    rm -f "$_ll_f"
    return 1
  }
  while IFS= read -r _ll_l || [ -n "$_ll_l" ]; do
    _ll_l=${_ll_l%"$UKA_CR"}
    case $_ll_l in
      inst_*=* | LANG_NAME=*)
        _ll_k=${_ll_l%%=*}
        _ll_v=${_ll_l#*=}
        case $_ll_k in *[!A-Za-z0-9_]*) continue ;; esac
        eval "M_$_ll_k=\$_ll_v"
        ;;
    esac
  done <"$_ll_f"
  rm -f "$_ll_f"
  return 0
}

# inst_pick_lang -> English first (fallback for missing texts), then the first
# language that has a file in the ZIP:
#   lang= in uka.conf, the old /data/adb/uka-language (only when the build takes over
#   what UKA 5.39 left: legacy=yes), then the Android locale
inst_pick_lang() {
  inst_load_lang en || {
    ui_print "  !! UKA: binary/lang/en.lang is missing in the ZIP"
    abort "  !! UKA: installation stopped"
  }
  _pl_old=
  [ "$UKA_V_LEGACY" != yes ] || _pl_old=$(tr -d '\r\n ' 2>/dev/null <"$UKA_DATA/adb/uka-language")
  for _pl_c in \
    "$(sed -n 's/^lang=//p' "$UKA_STATE/uka.conf" 2>/dev/null | tail -n 1)" \
    "$_pl_old" \
    "$(getprop persist.sys.locale 2>/dev/null)" \
    "$(getprop ro.product.locale 2>/dev/null)" \
    "$(getprop ro.product.locale.language 2>/dev/null)"; do
    # ru-RU, ru_RU.UTF-8, zh-Hans-CN -> ru, ru, zh
    _pl_c=${_pl_c%%[-_.@]*}
    case $_pl_c in
      en) break ;;
      [a-z][a-z] | [a-z][a-z][a-z]) ;;
      *) continue ;;
    esac
    inst_load_lang "$_pl_c" && break
  done
}

# -------------------------------------------------------------- checks ----

# inst_detect_manager -> UKA_MGR_KIND (magisk | ksu | apatch | other), UKA_MGR (shown)
# KernelSU and APatch also set MAGISK_VER(_CODE) to fixed values, so they go first.
inst_detect_manager() {
  if [ "$KSU" = true ]; then
    UKA_MGR_KIND=ksu
    UKA_MGR="KernelSU ${KSU_VER:-?} (${KSU_VER_CODE:-?})"
  elif [ "$APATCH" = true ]; then
    UKA_MGR_KIND=apatch
    UKA_MGR="APatch ${APATCH_VER:-?} (${APATCH_VER_CODE:-?})"
  elif [ -n "$MAGISK_VER_CODE" ]; then
    UKA_MGR_KIND=magisk
    UKA_MGR="Magisk ${MAGISK_VER:-?} ($MAGISK_VER_CODE)"
  elif [ -d "$UKA_DATA/adb/ksu" ]; then
    UKA_MGR_KIND=ksu
    UKA_MGR=KernelSU
  elif [ -d "$UKA_DATA/adb/ap" ]; then
    UKA_MGR_KIND=apatch
    UKA_MGR=APatch
  elif [ -d "$UKA_DATA/adb/magisk" ]; then
    UKA_MGR_KIND=magisk
    UKA_MGR=Magisk
  else
    UKA_MGR_KIND=other
    UKA_MGR=$(inst_t inst_manager_unknown)
  fi
}

# inst_arch -> 0 for a 64-bit ARM device; UKA_ARCH holds what was found
inst_arch() {
  UKA_ARCH=${ARCH:-}
  [ -n "$UKA_ARCH" ] || UKA_ARCH=$(getprop ro.product.cpu.abi 2>/dev/null)
  [ -n "$UKA_ARCH" ] || UKA_ARCH=$(uname -m 2>/dev/null)
  case $UKA_ARCH in
    arm64 | arm64-v8a | aarch64) return 0 ;;
  esac
  return 1
}

# inst_free_mb DIR -> prints the free space of the filesystem of DIR, in MB
inst_free_mb() {
  # shellcheck disable=SC2046
  set -- $(df -Pk "$1" 2>/dev/null | tail -n 1)
  case $4 in
    '' | *[!0-9]*) return 1 ;;
  esac
  printf '%s\n' $(($4 / 1024))
}

# inst_zip_has ENTRY -> 0 if the ZIP holds ENTRY
inst_zip_has() { unzip -l "$ZIPFILE" 2>/dev/null | grep -q " $1\$"; }

# -------------------------------------------------------------- unpack ----

# inst_unpack_zip PATTERN -> unpacks matching ZIP entries into $UKA_PROG (the module
# folder, or the staging folder inside the home folder)
inst_unpack_zip() {
  unzip -o "$ZIPFILE" "$1" -d "$UKA_PROG" >/dev/null 2>"$UKA_ERR"
}

# inst_unpack_xz ENTRY DIR -> unpacks a .tar.xz entry of the ZIP into DIR.
# Which program decompresses xz differs between managers, so look for one.
# A pipeline only reports its last command; the caller checks the result.
inst_unpack_xz() {
  if command -v xz >/dev/null 2>&1; then
    unzip -p "$ZIPFILE" "$1" 2>"$UKA_ERR" | xz -dc 2>>"$UKA_ERR" | tar -x -f - -C "$2" 2>>"$UKA_ERR"
  elif command -v xzcat >/dev/null 2>&1; then
    unzip -p "$ZIPFILE" "$1" 2>"$UKA_ERR" | xzcat 2>>"$UKA_ERR" | tar -x -f - -C "$2" 2>>"$UKA_ERR"
  else
    unzip -p "$ZIPFILE" "$1" 2>"$UKA_ERR" | tar -xJ -f - -C "$2" 2>>"$UKA_ERR"
  fi
}

# inst_need FILE... -> stops unless every FILE exists in $UKA_PROG
inst_need() {
  for _in_f in "$@"; do
    [ -f "$UKA_PROG/$_in_f" ] || inst_die inst_files_bad "$_in_f"
  done
}

# --------------------------------------------------------------- variant ----
# The names of this build. The same keys and rules as uka_variant in
# binary/menu.d/00_env.sh (tests/test-installer.sh runs both against the same wrong lines).

# inst_v_name VALUE -> 0 if VALUE is a plain name: a letter, then letters, digits . _ -
inst_v_name() {
  case $1 in
    [A-Za-z]*) ;;
    *) return 1 ;;
  esac
  case $1 in
    *[!A-Za-z0-9._-]*) return 1 ;;
  esac
  return 0
}

# inst_v_dir VALUE -> 0 if VALUE is /data/adb/uka* or /data/local/uka* with nothing below it
inst_v_dir() {
  case $1 in
    /data/adb/[uU][kK][aA]* | /data/local/[uU][kK][aA]*) inst_v_name "${1#/data/*/}" ;;
    *) return 1 ;;
  esac
}

# inst_v_defaults -> the plain build: command "menu", inside the module, /data/adb/uka
inst_v_defaults() {
  UKA_V_ID=UKA
  UKA_V_CMD=menu
  UKA_V_HOME=
  UKA_V_STATE=/data/adb/uka
  UKA_V_TMP=
  UKA_V_LEGACY=yes
}

# inst_variant -> UKA_V_* from binary/variant.conf of the ZIP, UKA_V_FILE=yes if it has one.
# A line that is wrong is kept in UKA_V_ERR (it is shown once the texts are loaded) and the
# plain values are put back, so that nothing is made of a half-read file.
inst_variant() {
  inst_v_defaults
  UKA_V_FILE=no
  UKA_V_ERR=
  _iv_f=$TMPDIR/uka_variant.$$
  unzip -p "$ZIPFILE" binary/variant.conf >"$_iv_f" 2>/dev/null
  if [ ! -s "$_iv_f" ]; then
    rm -f "$_iv_f"
    return 0
  fi
  UKA_V_FILE=yes
  while IFS= read -r _iv_l || [ -n "$_iv_l" ]; do
    case $_iv_l in '' | '#'*) continue ;; esac
    _iv_v=${_iv_l#*=}
    case $_iv_l in
      id=*)
        UKA_V_ID=$_iv_v
        inst_v_name "$_iv_v" || UKA_V_ERR=$_iv_l
        ;;
      cmd=*)
        UKA_V_CMD=$_iv_v
        inst_v_name "$_iv_v" || UKA_V_ERR=$_iv_l
        ;;
      home=*)
        UKA_V_HOME=$_iv_v
        [ -z "$_iv_v" ] || inst_v_dir "$_iv_v" || UKA_V_ERR=$_iv_l
        ;;
      state=*)
        UKA_V_STATE=$_iv_v
        inst_v_dir "$_iv_v" || UKA_V_ERR=$_iv_l
        ;;
      tmp=*)
        UKA_V_TMP=$_iv_v
        [ -z "$_iv_v" ] || inst_v_name "$_iv_v" || UKA_V_ERR=$_iv_l
        ;;
      legacy=*)
        UKA_V_LEGACY=$_iv_v
        case $_iv_v in yes | no) ;; *) UKA_V_ERR=$_iv_l ;; esac
        ;;
      *) UKA_V_ERR=$_iv_l ;;
    esac
    [ -z "$UKA_V_ERR" ] || break
  done <"$_iv_f"
  rm -f "$_iv_f"
  [ -z "$UKA_V_ERR" ] || inst_v_defaults
  return 0
}

# ------------------------------------------------------- earlier versions ----

# inst_conf_default KEY VALUE -> adds KEY=VALUE to uka.conf unless KEY is there
inst_conf_default() {
  mkdir -p "$UKA_STATE" 2>/dev/null
  grep -q "^$1=" "$UKA_STATE/uka.conf" 2>/dev/null && return 0
  printf '%s=%s\n' "$1" "$2" >>"$UKA_STATE/uka.conf"
}

# inst_legacy_say KEY [ARG...] -> like inst_say, under a heading that is shown once
inst_legacy_say() {
  if [ -z "$_m_head" ]; then
    _m_head=1
    ui_print " "
    ui_print "  $(inst_t inst_step_legacy)"
  fi
  inst_say "$@"
}

# inst_migrate -> UKA 5.39 and older lived in /data/local. Settings are imported,
# the user's work folders are never touched, the old tools and python are removed.
# Nothing is printed when there is nothing to migrate.
inst_migrate() {
  _m_loc=$UKA_DATA/local
  _m_found=
  _m_head=

  # the language, once chosen by writing a code into /data/adb/uka-language
  if [ -f "$UKA_DATA/adb/uka-language" ]; then
    _m_code=$(tr -d '\r\n ' 2>/dev/null <"$UKA_DATA/adb/uka-language")
    _m_code=${_m_code%"${_m_code#??}"}
    case $_m_code in
      [a-z][a-z])
        inst_conf_default lang "$_m_code"
        inst_legacy_say inst_legacy_lang
        ;;
    esac
    rm -f "$UKA_DATA/adb/uka-language"
  fi

  # saved output folders
  if [ -s "$_m_loc/binary/path_list.txt" ] && [ ! -e "$UKA_STATE/path_list.txt" ]; then
    mkdir -p "$UKA_STATE" 2>/dev/null
    if cp "$_m_loc/binary/path_list.txt" "$UKA_STATE/path_list.txt" 2>/dev/null; then
      inst_legacy_say inst_legacy_paths
    fi
  fi

  # Unpacker* folders next to the old tools hold firmware the user unpacked: the
  # new UKA keeps working in /data/local instead of starting a new, empty work root
  for _m_d in "$_m_loc"/Unpacker*; do
    if [ -d "$_m_d" ]; then
      _m_found=1
      break
    fi
  done
  if [ -n "$_m_found" ] && ! grep -q '^work=' "$UKA_STATE/uka.conf" 2>/dev/null; then
    inst_conf_default work "$_m_loc"
    inst_legacy_say inst_legacy_work "$_m_loc"
  fi

  # The old payload. A folder holding menu.d/ is a portable copy of the new UKA
  # that somebody put there on purpose: leave it alone.
  _m_gone=
  if [ -x "$_m_loc/AIK-mobile/bin/aik" ]; then
    "$_m_loc/AIK-mobile/bin/aik" --uninstall >/dev/null 2>&1 || :
  fi
  for _m_n in binary python31 python39 AIK-mobile; do
    [ -d "$_m_loc/$_m_n" ] || continue
    [ -d "$_m_loc/$_m_n/menu.d" ] && continue
    rm -rf "${_m_loc:?}/$_m_n" && _m_gone="$_m_gone $_m_loc/$_m_n"
  done
  [ -z "$_m_gone" ] || inst_legacy_say inst_legacy_removed "${_m_gone# }"
}

# ===================================================================== main ====

UKA_CR=$(printf '\r')
[ -d "${TMPDIR:-}" ] || TMPDIR=$MODPATH
UKA_ERR=$TMPDIR/uka_err.$$
UKA_HOME=

# module.prop and uninstall.sh go first: they give the module id, and the language
# files are read from the ZIP before anything else is unpacked
unzip -o "$ZIPFILE" module.prop uninstall.sh -d "$MODPATH" >/dev/null 2>&1 || :
UKA_ID=$(sed -n 's/^id=//p' "$MODPATH/module.prop" 2>/dev/null | head -n 1 | tr -d '\r ')
UKA_VER=$(sed -n 's/^version=//p' "$MODPATH/module.prop" 2>/dev/null | head -n 1 | tr -d '\r')
[ -n "$UKA_ID" ] || UKA_ID=UKA
# MODPATH is a staging folder (modules_update); the module ends up here after the reboot
UKA_FINAL=$UKA_DATA/adb/modules/$UKA_ID

# the names of this build: binary/variant.conf of the ZIP, else the plain ones
inst_variant
UKA_STATE=$UKA_DATA${UKA_V_STATE#/data}
if [ -n "$UKA_V_HOME" ]; then
  # binary/ is built in a staging folder inside the home folder and renamed into place
  UKA_HOME=$UKA_DATA${UKA_V_HOME#/data}
  UKA_PROG=$UKA_HOME/.stage.$$
  UKA_PROG_FINAL=$UKA_HOME
else
  UKA_PROG=$MODPATH
  UKA_PROG_FINAL=$UKA_FINAL
fi

inst_pick_lang
[ -z "$UKA_V_ERR" ] || inst_die inst_variant_bad "$UKA_V_ERR"
[ "$UKA_V_FILE" = no ] || [ "$UKA_V_ID" = "$UKA_ID" ] ||
  inst_die inst_variant_bad "id=$UKA_V_ID (module.prop: id=$UKA_ID)"
inst_detect_manager

ui_print " "
ui_print "  ========================================"
ui_print "   UKA ${UKA_VER:-?}"
ui_print "   Unpacker Kitchen for Android"
ui_print "  ========================================"
ui_print "  $(inst_s inst_manager "$UKA_MGR")"
ui_print "  $(inst_s inst_language "$(inst_t LANG_NAME)")"

# ---- 1. the device ----
inst_step 1 inst_step_check
inst_arch || {
  ui_print "  !! $(inst_s inst_arch_bad "$UKA_ARCH")"
  inst_die inst_arch_only
}
inst_say inst_arch_ok

if ! ( : >"$MODPATH/.uka_write_test" ) 2>/dev/null; then
  inst_die inst_write_bad "$MODPATH"
fi
rm -f "$MODPATH/.uka_write_test"

if _free=$(inst_free_mb "$UKA_DATA"); then
  [ "$_free" -ge "$UKA_NEED_MB" ] || inst_die inst_space_bad "$_free" "$UKA_NEED_MB"
  inst_say inst_space_ok "$_free" "$UKA_NEED_MB"
else
  inst_say inst_space_unknown
fi

for _e in binary/menu binary/menu.d/00_env.sh payload/pyroot.tar.xz; do
  inst_zip_has "$_e" || inst_die inst_zip_bad "$_e"
done

# the home folder is made last of the checks: a refusal above leaves nothing behind
if [ -n "$UKA_HOME" ]; then
  if ! { mkdir -p "$UKA_HOME" && : >"$UKA_HOME/.uka_write_test"; } 2>/dev/null; then
    inst_die inst_write_bad "$UKA_HOME"
  fi
  rm -f "$UKA_HOME/.uka_write_test"
  chmod 0755 "$UKA_HOME" 2>/dev/null || :
fi

# ---- 2. the tools ----
inst_step 2 inst_step_tools
inst_say inst_unpacking binary/
mkdir -p "$UKA_PROG" 2>/dev/null || inst_die inst_write_bad "$UKA_PROG"
inst_unpack_zip 'binary/*' || {
  [ ! -s "$UKA_ERR" ] || ui_print "      $(tail -n 2 "$UKA_ERR")"
  inst_die inst_unpack_bad binary/
}
inst_need binary/menu binary/menu.d/00_env.sh binary/lang/en.lang \
  binary/busybox
# uninstall.sh reads the names of the build from the module folder
if [ -f "$UKA_PROG/binary/variant.conf" ]; then
  cp "$UKA_PROG/binary/variant.conf" "$MODPATH/variant.conf" || inst_die inst_write_bad "$MODPATH/variant.conf"
fi

# modes and the SELinux context now, while binary/ is small; python is unpacked
# after this and brings its own modes
set_perm_recursive "$MODPATH" 0 0 0755 0644
if [ -n "$UKA_HOME" ]; then
  # a folder in /data/local keeps the label of its parent, so only owner and modes are set
  chown -R 0:0 "$UKA_PROG/binary" 2>/dev/null || :
  chmod -R 0755 "$UKA_PROG/binary" || inst_die inst_write_bad "$UKA_PROG/binary"
else
  set_perm_recursive "$MODPATH/binary" 0 0 0755 0755
fi

# ---- 3. python ----
inst_step 3 inst_step_python
inst_say inst_python_wait
mkdir -p "$UKA_PROG/binary/pyroot" || inst_die inst_write_bad "$UKA_PROG/binary/pyroot"
# the result is judged by the file check below, not by the pipeline status
inst_unpack_xz payload/pyroot.tar.xz "$UKA_PROG/binary/pyroot" || :
if [ ! -f "$UKA_PROG/binary/pyroot/usr/bin/python3.11" ]; then
  [ ! -s "$UKA_ERR" ] || ui_print "      $(tail -n 2 "$UKA_ERR")"
  inst_die inst_unpack_bad payload/pyroot.tar.xz
fi
inst_need binary/pyroot/usr/lib/python3.11/os.py
rm -f "$UKA_ERR"

# ---- 4. the command ("menu", or what variant.conf says) ----
inst_step 4 inst_step_finish "$UKA_V_CMD"
if [ -n "$UKA_HOME" ]; then
  # Everything is unpacked and checked, so the new tree can take the place of the old one.
  # Two renames inside one folder; the old tree is deleted only after the new one is there.
  if [ -e "$UKA_HOME/binary" ]; then
    mv "$UKA_HOME/binary" "$UKA_HOME/.old.$$" || inst_die inst_write_bad "$UKA_HOME/binary"
  fi
  if ! mv "$UKA_PROG/binary" "$UKA_HOME/binary"; then
    [ ! -e "$UKA_HOME/.old.$$" ] || mv "$UKA_HOME/.old.$$" "$UKA_HOME/binary"
    inst_die inst_write_bad "$UKA_HOME/binary"
  fi
  cp "$MODPATH/module.prop" "$UKA_HOME/module.prop" 2>/dev/null || :
  rm -rf "${UKA_HOME:?}/.old.$$" "${UKA_HOME:?}/.stage.$$"
  inst_say inst_home_ok "$UKA_HOME"
fi
mkdir -p "$MODPATH/system/bin" || inst_die inst_write_bad "$MODPATH/system/bin"
rm -f "$MODPATH/system/bin/$UKA_V_CMD"
ln -s "$UKA_PROG_FINAL/binary/menu" "$MODPATH/system/bin/$UKA_V_CMD" ||
  inst_die inst_write_bad "$MODPATH/system/bin/$UKA_V_CMD"
# set_perm would follow the link into a folder that does not exist yet
chown -h 0:0 "$MODPATH/system/bin/$UKA_V_CMD" 2>/dev/null || :
chcon -h u:object_r:system_file:s0 "$MODPATH/system/bin/$UKA_V_CMD" 2>/dev/null || :
inst_say inst_link_ok "$UKA_V_CMD" "$UKA_PROG_FINAL/binary/menu"

# ---- earlier versions (prints only when it finds something) ----
# A build that lives next to another UKA (legacy=no) must not touch what that one left
[ "$UKA_V_LEGACY" != yes ] || inst_migrate

# ---- done ----
ui_print " "
ui_print "  ========================================"
ui_print "   $(inst_t inst_done)"
ui_print "  ========================================"
ui_print "  $(inst_s inst_next "$UKA_V_CMD")"
if [ -n "$UKA_HOME" ]; then
  # the files are in place already; only the command needs the reboot
  ui_print "  $(inst_s inst_hint_now "$UKA_PROG_FINAL/binary/menu")"
else
  ui_print "  $(inst_s inst_hint_full "$UKA_V_CMD" "$UKA_PROG_FINAL/binary/menu")"
fi
case $UKA_MGR_KIND in
  magisk) ;;
  *) ui_print "  $(inst_t inst_hint_meta)" ;;
esac
ui_print " "
