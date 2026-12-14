# ============================================================================
# menu.d/00_env.sh
# Environment: where UKA lives, where it works, where it keeps its settings
#
# Sourced first by `menu`; it only defines functions, `menu` then calls uka_init.
# POSIX sh only (this file also runs under Android's mksh and busybox ash).
#
#   UKA_BIN    folder with `menu` and all tools. Read-only at run time: UKA never
#              writes into it, so it can sit inside a Magisk/KernelSU/APatch module.
#   UKA_WORK   work root; UnpackerSystem, UnpackerSuper, ... are created here
#   UKA_STATE  settings and small state files (uka.conf, last.txt, path_list.txt)
#   UKA_PY     bundled python (unpacked by the installer)
#   UKA_TMP    scratch space
#   UKA_DATA   "/data"; only tests/test-variant.sh sets it to a folder of its own
#
# Work root, first match wins:
#   1. $UKA_WORK from the environment
#   2. "work=" saved by Settings -> Work folder (uka.conf)
#   3. portable mode: the parent of $UKA_BIN, when $UKA_BIN is not inside /data/adb
#      (copy the UKA folder anywhere and its work folders appear next to it)
#   4. /data/local/UKA (a variant with a home folder: that folder)
#   5. $UKA_TMP/UKA
# A candidate is used only if it supports symlinks and permission bits (so not
# /sdcard, FAT, FUSE or sdcardfs): firmware images must be unpacked on a real
# Linux filesystem or ownership, modes and links are lost.
#
# Variant (binary/variant.conf, optional) lets a build live next to another UKA on the
# same device. One key=value per line, "#" starts a comment:
#   id      module id (module.prop)           default UKA
#   cmd     the command the installer links   default menu
#   home    folder the installer puts binary/ into, empty = inside the module
#   state   settings folder                   default /data/adb/uka
#   tmp     sub-folder of the temp folder     default none
#   legacy  yes = the installer imports and removes what UKA 5.39 left in /data/local
# Without the file the defaults apply. A file with a wrong line stops the menu: falling
# back to the names of another UKA could write into its folders.
#
# Functions: uka_conf_get, uka_conf_set, uka_path_ok, uka_dir_ok, uka_data_path,
#            uka_v_name, uka_v_dir, uka_variant, uka_module_dir, uka_pick_state,
#            uka_pick_work, uka_workdirs, uka_init
# ============================================================================

# uka_conf_get KEY  -> prints the value of the last "KEY=value" line of uka.conf
uka_conf_get() {
  [ -r "$UKA_STATE/uka.conf" ] || return 1
  _cg_v=
  while IFS= read -r _cg_l || [ -n "$_cg_l" ]; do
    case $_cg_l in
      "$1="*) _cg_v=${_cg_l#*=} ;;
    esac
  done <"$UKA_STATE/uka.conf"
  [ -n "$_cg_v" ] || return 1
  printf '%s\n' "$_cg_v"
}

# uka_conf_set KEY VALUE  -> replaces (or adds) one line of uka.conf
uka_conf_set() {
  _cs_f="$UKA_STATE/uka.conf"
  _cs_t="$_cs_f.tmp.$$"
  {
    if [ -r "$_cs_f" ]; then
      while IFS= read -r _cs_l || [ -n "$_cs_l" ]; do
        case $_cs_l in
          "$1="*) ;;
          *) printf '%s\n' "$_cs_l" ;;
        esac
      done <"$_cs_f"
    fi
    printf '%s=%s\n' "$1" "$2"
  } >"$_cs_t" && mv -f "$_cs_t" "$_cs_f"
}

# uka_path_ok PATH -> 0 if PATH is absolute and holds only characters that the
# (unquoted) path expansions all over the scripts can survive: no spaces, no globs
uka_path_ok() {
  case $1 in
    /*) ;;
    *) return 1 ;;
  esac
  case $1 in
    *[!A-Za-z0-9._/@+=,:-]*) return 1 ;;
  esac
  return 0
}

# uka_dir_ok DIR -> 0 if DIR is writable and keeps symlinks and permission bits
uka_dir_ok() {
  [ -d "$1" ] && [ -w "$1" ] || return 1
  _do_t="$1/.uka_probe.$$"
  rm -rf "$_do_t" 2>/dev/null
  mkdir "$_do_t" 2>/dev/null || return 1
  _do_ok=1
  if : >"$_do_t/f" 2>/dev/null && chmod 751 "$_do_t/f" 2>/dev/null && ln -s f "$_do_t/l" 2>/dev/null; then
    if [ -h "$_do_t/l" ]; then
      case $(ls -ld "$_do_t/f" 2>/dev/null) in
        -rwxr-x--x*) _do_ok=0 ;;
      esac
    fi
  fi
  rm -rf "$_do_t" 2>/dev/null
  return $_do_ok
}

# uka_data_path PATH -> PATH of the device ("/data/...") below $UKA_DATA
uka_data_path() { printf '%s\n' "$UKA_DATA${1#/data}"; }

# uka_v_name VALUE -> 0 if VALUE is a plain name: a letter, then letters, digits . _ -
uka_v_name() {
  case $1 in
    [A-Za-z]*) ;;
    *) return 1 ;;
  esac
  case $1 in
    *[!A-Za-z0-9._-]*) return 1 ;;
  esac
  return 0
}

# uka_v_dir VALUE -> 0 if VALUE is /data/adb/uka* or /data/local/uka* with nothing below it
uka_v_dir() {
  case $1 in
    /data/adb/[uU][kK][aA]* | /data/local/[uU][kK][aA]*) uka_v_name "${1#/data/*/}" ;;
    *) return 1 ;;
  esac
}

# uka_variant -> sets UKA_DATA and UKA_V_ID, UKA_V_CMD, UKA_V_HOME, UKA_V_STATE, UKA_V_TMP,
# UKA_V_LEGACY from $UKA_BIN/variant.conf (the list is at the top of this file)
uka_variant() {
  UKA_DATA=${UKA_DATA:-/data}
  UKA_V_ID=UKA
  UKA_V_CMD=menu
  UKA_V_HOME=
  UKA_V_STATE=/data/adb/uka
  UKA_V_TMP=
  UKA_V_LEGACY=yes
  [ -e "$UKA_BIN/variant.conf" ] || return 0
  _uv_bad=
  while IFS= read -r _uv_l || [ -n "$_uv_l" ]; do
    case $_uv_l in '' | '#'*) continue ;; esac
    _uv_v=${_uv_l#*=}
    case $_uv_l in
      id=*)
        UKA_V_ID=$_uv_v
        uka_v_name "$_uv_v" || _uv_bad=$_uv_l
        ;;
      cmd=*)
        # shellcheck disable=SC2034  # the command is the installer's business; the tests read it
        UKA_V_CMD=$_uv_v
        uka_v_name "$_uv_v" || _uv_bad=$_uv_l
        ;;
      home=*)
        UKA_V_HOME=$_uv_v
        [ -z "$_uv_v" ] || uka_v_dir "$_uv_v" || _uv_bad=$_uv_l
        ;;
      state=*)
        UKA_V_STATE=$_uv_v
        uka_v_dir "$_uv_v" || _uv_bad=$_uv_l
        ;;
      tmp=*)
        UKA_V_TMP=$_uv_v
        [ -z "$_uv_v" ] || uka_v_name "$_uv_v" || _uv_bad=$_uv_l
        ;;
      legacy=*)
        # shellcheck disable=SC2034  # the installer's business as well; the tests read it
        UKA_V_LEGACY=$_uv_v
        case $_uv_v in yes | no) ;; *) _uv_bad=$_uv_l ;; esac
        ;;
      *) _uv_bad=$_uv_l ;;
    esac
    [ -z "$_uv_bad" ] || break
  done <"$UKA_BIN/variant.conf"
  [ -z "$_uv_bad" ] && return 0
  echo "UKA: bad line in $UKA_BIN/variant.conf: $_uv_bad" >&2
  return 1
}

# uka_module_dir -> prints the folder of the module that this UKA is installed as; 1 if it is not
#   plain build:          UKA_BIN is <module>/binary
#   build with a home:    UKA_BIN is <home>/binary; the module folder (modules/<id>, or
#                         modules_update/<id> before the first reboot) only holds the link
uka_module_dir() {
  case $UKA_BIN in
    "$UKA_DATA"/adb/modules/*/* | "$UKA_DATA"/adb/modules_update/*/*)
      printf '%s\n' "${UKA_BIN%/*}"
      return 0
      ;;
  esac
  [ -n "$UKA_V_HOME" ] || return 1
  [ "$UKA_BIN" = "$(uka_data_path "$UKA_V_HOME")/binary" ] || return 1
  for _md_d in "$UKA_DATA/adb/modules/$UKA_V_ID" "$UKA_DATA/adb/modules_update/$UKA_V_ID"; do
    if [ -d "$_md_d" ]; then
      printf '%s\n' "$_md_d"
      return 0
    fi
  done
  return 1
}

# uka_pick_state -> sets UKA_STATE (a writable folder outside of the module)
uka_pick_state() {
  if [ -n "$UKA_STATE" ]; then
    mkdir -p "$UKA_STATE" 2>/dev/null
    [ -w "$UKA_STATE" ] && return 0
  fi
  UKA_STATE=
  _ps_n=${UKA_V_STATE##*/}
  for _ps_d in "$(uka_data_path "$UKA_V_STATE")" "${HOME:+$HOME/.$_ps_n}" "$UKA_DATA/local/tmp/.$_ps_n" "${TMPDIR:+$TMPDIR/.$_ps_n}"; do
    [ -n "$_ps_d" ] || continue
    mkdir -p "$_ps_d" 2>/dev/null
    if [ -d "$_ps_d" ] && [ -w "$_ps_d" ]; then
      UKA_STATE=$_ps_d
      return 0
    fi
  done
  return 1
}

# uka_pick_work -> sets UKA_WORK (see the list at the top of this file)
uka_pick_work() {
  _pw_saved=$(uka_conf_get work)
  _pw_portable=
  case $UKA_BIN in
    "$UKA_DATA"/adb/*) ;;
    *) _pw_portable=${UKA_BIN%/*} ;;
  esac
  _pw_def=$UKA_DATA/local/UKA
  [ -z "$UKA_V_HOME" ] || _pw_def=$(uka_data_path "$UKA_V_HOME")
  for _pw_c in "$UKA_WORK" "$_pw_saved" "$_pw_portable" "$_pw_def" "$UKA_TMP/UKA"; do
    [ -n "$_pw_c" ] || continue
    uka_path_ok "$_pw_c" || continue
    mkdir -p "$_pw_c" 2>/dev/null
    if uka_dir_ok "$_pw_c"; then
      UKA_WORK=$_pw_c
      return 0
    fi
  done
  return 1
}

# uka_workdirs -> creates the standard work folders and the output-folder list
uka_workdirs() {
  for _wd_n in System Qfil Payload UpdateApp Super Contexts Preloader Boot; do
    [ -d "$UKA_WORK/Unpacker$_wd_n" ] || {
      mkdir -p "$UKA_WORK/Unpacker$_wd_n" && chmod 755 "$UKA_WORK/Unpacker$_wd_n"
    }
  done 2>/dev/null
  # empty folders left over from earlier runs
  busybox find "$UKA_WORK/UnpackerSystem/gen_keys" -maxdepth 1 -empty -exec busybox rm -rf {} \; 2>/dev/null
  busybox find "$UKA_WORK/UnpackerSystem/extract_keys" -maxdepth 1 -empty -exec busybox rm -rf {} \; 2>/dev/null
  [ -f "$UKA_STATE/path_list.txt" ] || cp "$UKA_BIN/path_list.txt" "$UKA_STATE/path_list.txt" 2>/dev/null
  return 0
}

# uka_init -> called by `menu` once all modules are loaded
uka_init() {
  UKA_VERSION=dev
  for _in_p in "$UKA_BIN/../module.prop" "$UKA_BIN/module.prop"; do
    if [ -r "$_in_p" ]; then
      while IFS= read -r _in_l || [ -n "$_in_l" ]; do
        case $_in_l in
          version=*) UKA_VERSION=${_in_l#version=} ;;
        esac
      done <"$_in_p"
      break
    fi
  done

  uka_variant || return 1

  uka_pick_state || {
    echo "UKA: no writable folder for settings (tried $UKA_V_STATE, \$HOME/.${UKA_V_STATE##*/}, /data/local/tmp/.${UKA_V_STATE##*/})" >&2
    return 1
  }

  # scratch space: the usual Android place (a variant adds a folder of its own, so that two
  # UKA builds do not meet in the same ddd.txt), else inside the state folder
  _in_base=${TMPDIR:-$UKA_DATA/local/tmp}
  UKA_TMP=$_in_base
  if [ -n "$UKA_V_TMP" ] && [ -d "$_in_base" ] && [ -w "$_in_base" ]; then
    UKA_TMP=$_in_base/$UKA_V_TMP
    mkdir -p "$UKA_TMP" 2>/dev/null
  fi
  if [ ! -d "$UKA_TMP" ] || [ ! -w "$UKA_TMP" ]; then
    UKA_TMP=$UKA_STATE/tmp
    mkdir -p "$UKA_TMP" 2>/dev/null
  fi

  uka_pick_work || {
    echo "UKA: no suitable work folder (needs symlinks and permission bits; /sdcard is not one)." >&2
    echo "     Set UKA_WORK=/some/linux/folder and start again." >&2
    return 1
  }

  UKA_PY=$UKA_BIN/pyroot
  dir=$UKA_BIN
  TMPDIR=$UKA_TMP
  export UKA_BIN UKA_WORK UKA_STATE UKA_TMP UKA_PY UKA_VERSION TMPDIR
  case ":$PATH:" in
    *":$UKA_BIN:"*) ;;
    *) PATH=$UKA_BIN:$PATH ;;
  esac
  export PATH

  uka_workdirs
  config="config/$pack_d"
  return 0
}
