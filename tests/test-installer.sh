#!/bin/sh
# ============================================================================
# tests/test-installer.sh - runs customize.sh and uninstall.sh against a pretend Magisk,
# KernelSU and APatch, on a PC. No phone and no root are needed, and nothing outside the
# temp folder is touched: UKA_DATA points into it instead of /data.
#
# There are two kinds of builds. The plain build has no binary/variant.conf: module id UKA,
# command menu, everything inside the module folder. A build with a variant.conf (the dev
# branch: module uka-dev, command menu-dev, program in /data/local/uka-dev) installs next to
# another UKA. The ZIP of tools/build-zip.sh goes through the manager matrix whichever kind
# it is, and a plain and a dev ZIP are made from it for the checks that need one kind in
# particular, so that both kinds are tested on every branch.
#
#   tests/test-installer.sh [ZIP]            ZIP defaults to a fresh build
#   SHELLS="dash bash" tests/test-installer.sh
#   VERBOSE=1 tests/test-installer.sh        also print the passed checks
#   KEEP=1 tests/test-installer.sh           keep the temp folder (logs are in <NAME>/log)
#
# Needs what tools/build-zip.sh needs, plus unzip (Info-ZIP), tar, xz, diff, cksum and a
# find that has -printf (GNU).
# The temp folder name contains a space on purpose: it checks the quoting.
# ============================================================================
set -u
umask 022

here=$(cd "$(dirname "$0")/.." && pwd)
W=$(mktemp -d "${TMPDIR:-/tmp}/uka test.XXXXXX")
trap '[ -n "${KEEP:-}" ] || rm -rf "$W"' EXIT INT TERM
SHELLS=${SHELLS:-"dash bash"}
VERBOSE=${VERBOSE:-}
REALDF=$(command -v df)
REALMV=$(command -v mv)

ZIP=${1:-}
case $ZIP in
  '' | /*) ;;
  *) ZIP=$PWD/$ZIP ;;
esac
if [ -z "$ZIP" ]; then
  ZIP=$W/shipped.zip
  sh "$here/tools/build-zip.sh" "$ZIP" >/dev/null || {
    echo "tools/build-zip.sh failed" >&2
    exit 1
  }
fi

# ---------------------------------------------------------------- the pretend manager
# What Magisk's util_functions, ksud and apd provide to customize.sh
cat >"$W/prelude.sh" <<'EOF'
ui_print() { echo "$1"; }
abort() {
  ui_print "$1"
  rm -rf "$MODPATH"
  exit 1
}
set_perm() { chown "$2:$3" "$1" 2>/dev/null; chmod "$4" "$1"; }
set_perm_recursive() {
  find "$1" -type d | while IFS= read -r _d; do set_perm "$_d" "$2" "$3" "$4"; done
  find "$1" \( -type f -o -type l \) | while IFS= read -r _f; do set_perm "$_f" "$2" "$3" "$5"; done
}
EOF

# ---------------------------------------------------------------- small helpers
pass=0
fail=0
t() { # t DESCRIPTION COMMAND... : the command has to succeed
  _d=$1
  shift
  # stdin is closed: a check that reads it must not eat the list of a loop
  if "$@" >/dev/null 2>&1 </dev/null; then
    pass=$((pass + 1))
    [ -z "$VERBOSE" ] || printf '  ok    %s\n' "$_d"
  else
    fail=$((fail + 1))
    printf '  FAIL  %s\n' "$_d"
  fi
}
has() { grep -Fq -- "$1" "$E/log"; }
hasnt() { ! grep -Fq -- "$1" "$E/log"; }
is_link_to() { [ -L "$1" ] && [ "$(readlink "$1")" = "$2" ]; }
is_rel_link() { [ -L "$1" ] && case $(readlink "$1") in /*) false ;; *) [ -e "$1" ] ;; esac; }
no_files() { [ -z "$(find "$@" 2>/dev/null)" ]; }
same_as_zip() { unzip -p "$CUR_ZIP" "$1" 2>/dev/null | cmp -s - "$2"; }
group() { printf '%s\n' "$1"; }

# conf_get FILE KEY DEFAULT -> the value of the last KEY= line, DEFAULT if there is none
conf_get() {
  if grep -q "^$2=" "$1"; then sed -n "s/^$2=//p" "$1" | tail -n 1; else printf '%s\n' "$3"; fi
}

# use_zip ZIP -> what the ZIP says about its build: V_ID (module.prop); V_FILE (yes when it has a
# binary/variant.conf), V_VID (the id in it), V_CMD, V_HOME, V_STATE, V_TMP, V_LEGACY. Without
# a variant.conf these are the values of the plain build.
use_zip() {
  V_ID=$(unzip -p "$1" module.prop | sed -n 's/^id=//p' | head -n 1 | tr -d '\r ')
  V_FILE=no
  V_VID=''
  V_CMD=menu
  V_HOME=''
  V_STATE=/data/adb/uka
  V_TMP=''
  V_LEGACY=yes
  if unzip -p "$1" binary/variant.conf >"$W/uz.conf" 2>/dev/null && [ -s "$W/uz.conf" ]; then
    V_FILE=yes
    V_VID=$(conf_get "$W/uz.conf" id "")
    V_CMD=$(conf_get "$W/uz.conf" cmd menu)
    V_HOME=$(conf_get "$W/uz.conf" home "")
    V_STATE=$(conf_get "$W/uz.conf" state /data/adb/uka)
    V_TMP=$(conf_get "$W/uz.conf" tmp "")
    V_LEGACY=$(conf_get "$W/uz.conf" legacy yes)
  fi
}

# ---------------------------------------------------------------- the sandbox
# new_env NAME -> a fresh sandbox
#   $D data root (UKA_DATA)   $T temp   $B fake commands   $E the folder of it all
new_env() {
  E=$W/$1
  D=$E/data
  T=$E/tmp
  B=$E/bin
  rm -rf "$E"
  mkdir -p "$D/adb/modules_update" "$T" "$B"
  cat >"$B/getprop" <<'EOF'
#!/bin/sh
case $1 in
  persist.sys.locale) printf '%s\n' "${T_LOCALE-}" ;;
  ro.product.locale) printf '%s\n' "${T_LOCALE2-}" ;;
  ro.product.locale.language) printf '%s\n' "${T_LOCALE3-}" ;;
  ro.product.cpu.abi) printf '%s\n' "${T_ABI-arm64-v8a}" ;;
esac
EOF
  cat >"$B/df" <<EOF
#!/bin/sh
case \${T_DF-} in
  low) printf 'Filesystem 1024-blocks Used Available Capacity Mounted on\n/dev/fake 100000 90000 10240 90%% /data\n' ;;
  junk) echo "df: not supported" >&2; exit 1 ;;
  *) exec "$REALDF" "\$@" ;;
esac
EOF
  # T_MVFAIL=new: moving the new program into place fails; T_MVFAIL=old: moving the old one away fails
  cat >"$B/mv" <<EOF
#!/bin/sh
case \${T_MVFAIL-} in
  new) case \$1 in */.stage.*/binary) exit 1 ;; esac ;;
  old) case \$2 in */.old.*) exit 1 ;; esac ;;
esac
exec "$REALMV" "\$@"
EOF
  chmod +x "$B/getprop" "$B/df" "$B/mv"
}

# run_inst SHELL [-z ZIP] [NAME=VALUE ...] -> runs customize.sh the way the manager does (MODPATH is
# the staging folder of the module id in the ZIP); log in $E/log, status in $RC
run_inst() {
  _sh=$1
  shift
  CUR_ZIP=$ZIP
  if [ "${1:-}" = -z ]; then
    CUR_ZIP=$2
    shift 2
  fi
  use_zip "$CUR_ZIP"
  MP=$D/adb/modules_update/$V_ID
  mkdir -p "$MP"
  (
    cd "$E" || exit 1
    # the single quotes are meant: $0 and $1 belong to the inner shell, not to this one
    # shellcheck disable=SC2016
    env -i PATH="$B:$PATH" HOME="$E" UKA_DATA="$D" MODPATH="$MP" ZIPFILE="$CUR_ZIP" TMPDIR="$T" \
      "$@" "$_sh" -c '. "$0"; . "$1"' "$W/prelude.sh" "$here/customize.sh" </dev/null
  ) >"$E/log" 2>"$E/err"
  RC=$?
  # the managers show stderr too: the installer must not leak shell errors into it
  t "[$(basename "$E")] nothing on stderr" test ! -s "$E/err"
}

# ---------------------------------------------------------------- the ZIPs
# The dev build's variant.conf, as the ZIPs of this test have it
DEV_CONF=$W/dev.conf
cat >"$DEV_CONF" <<'EOF'
# the build that lives next to the original UKA
id=uka-dev
cmd=menu-dev
home=/data/local/uka-dev
state=/data/adb/uka-dev
tmp=uka-dev
legacy=no
EOF

# zip_variant OUT SRC ID [CONFFILE] -> a copy of SRC with module id ID and, with CONFFILE, that
# file as binary/variant.conf (without it: no variant.conf at all)
zip_variant() {
  _zv=$W/zv
  rm -rf "$_zv" && mkdir -p "$_zv/binary" || return 1
  cp "$2" "$1" || return 1
  # zip -d says "nothing to do" (12) for a name that is not there
  zip -q -d "$1" module.prop binary/variant.conf >/dev/null 2>&1 || :
  unzip -p "$2" module.prop | sed "s/^id=.*/id=$3/" >"$_zv/module.prop" || return 1
  [ -z "${4:-}" ] || cp "$4" "$_zv/binary/variant.conf" || return 1
  (
    cd "$_zv" || exit 1
    zip -q "$1" module.prop || exit 1
    [ -z "${4:-}" ] || zip -q "$1" binary/variant.conf
  )
}

# mini_zip OUT ID CONFFILE|- KIND -> a small ZIP with what the installer looks at before it
# unpacks anything: for the checks that stop early, and for the ones that need only a few files
#   KIND: good (a python tarball that has the two files the installer looks for), nopy (none),
#   junkpy (one that is not xz), nomenu (without binary/menu), noen (without en.lang)
mini_zip() {
  _mz=$W/mini
  rm -rf "$_mz" && mkdir -p "$_mz/binary/menu.d" "$_mz/binary/lang" "$_mz/payload" || return 1
  cp "$here"/binary/lang/*.lang "$_mz/binary/lang/"
  cp "$here/binary/menu" "$_mz/binary/menu"
  cp "$here/binary/menu.d/00_env.sh" "$_mz/binary/menu.d/00_env.sh"
  printf '#!/bin/sh\n' >"$_mz/binary/busybox"
  cp "$here/uninstall.sh" "$_mz/uninstall.sh"
  sed "s/^id=.*/id=$2/" "$here/module.prop" >"$_mz/module.prop"
  [ "$3" = - ] || cp "$3" "$_mz/binary/variant.conf"
  case $4 in
    nopy) ;;
    junkpy) printf 'this is not an xz file\n' >"$_mz/payload/pyroot.tar.xz" ;;
    *)
      mkdir -p "$_mz/py/usr/bin" "$_mz/py/usr/lib/python3.11"
      echo x >"$_mz/py/usr/bin/python3.11"
      echo x >"$_mz/py/usr/lib/python3.11/os.py"
      tar -C "$_mz/py" -cf - usr | xz -c >"$_mz/payload/pyroot.tar.xz"
      rm -rf "$_mz/py"
      ;;
  esac
  case $4 in
    nomenu) rm -f "$_mz/binary/menu" ;;
    noen) rm -f "$_mz/binary/lang/en.lang" ;;
  esac
  rm -f "$1"
  # for nopy the payload folder is empty: the ZIP then has no payload/pyroot.tar.xz
  (cd "$_mz" && zip -q -r "$1" module.prop uninstall.sh binary payload)
}

# the ZIP of this branch goes through the matrix. PLAIN and DEV are made from it.
zip_variant "$W/plain.zip" "$ZIP" UKA || exit 1
zip_variant "$W/dev.zip" "$ZIP" uka-dev "$DEV_CONF" || exit 1
PLAIN=$W/plain.zip
DEV=$W/dev.zip
mini_zip "$W/plain_nopy.zip" UKA - nopy || exit 1
mini_zip "$W/plain_nomenu.zip" UKA - nomenu || exit 1
mini_zip "$W/plain_noen.zip" UKA - noen || exit 1
mini_zip "$W/plain_junkpy.zip" UKA - junkpy || exit 1
mini_zip "$W/dev_nopy.zip" uka-dev "$DEV_CONF" nopy || exit 1
mini_zip "$W/dev_nomenu.zip" uka-dev "$DEV_CONF" nomenu || exit 1
mini_zip "$W/dev_junkpy.zip" uka-dev "$DEV_CONF" junkpy || exit 1
mini_zip "$W/dev_good.zip" uka-dev "$DEV_CONF" good || exit 1
mini_zip "$W/plain_good.zip" UKA - good || exit 1

# the build to put next to the original: this branch's own, when it is one that has a home folder
use_zip "$ZIP"
SHIPPED_ID=$V_ID
SHIPPED_FILE=$V_FILE
if [ "$V_FILE" = yes ] && [ -n "$V_HOME" ]; then PAR=$ZIP; else PAR=$DEV; fi

# ---------------------------------------------------------------- the pretend phone
# make_original [nomodule] -> UKA 5.39 as it is on a phone: the module, tools and python in
# /data/local, settings, work folders and a file of the menu in /data/local/tmp. Nothing
# of it may change when another build is installed next to it, fails to install, or is removed.
make_original() {
  mkdir -p "$D/adb/uka" "$D/local/binary" "$D/local/python31/usr/bin" "$D/local/python39" \
    "$D/local/AIK-mobile/bin" "$D/local/UnpackerSystem" "$D/local/UnpackerSuper" "$D/local/MyStuff" \
    "$D/local/tmp"
  printf '#!/bin/sh\necho original\n' >"$D/local/binary/menu"
  chmod +x "$D/local/binary/menu"
  echo "original busybox" >"$D/local/binary/busybox"
  printf '/data/local/out1\n' >"$D/local/binary/path_list.txt"
  echo "original python" >"$D/local/python31/usr/bin/python3.11"
  printf '#!/bin/sh\necho "$@" >"%s/aik.called"\n' "$E" >"$D/local/AIK-mobile/bin/aik"
  chmod +x "$D/local/AIK-mobile/bin/aik"
  echo firmware >"$D/local/UnpackerSystem/system.img"
  echo mine >"$D/local/MyStuff/file.txt"
  printf 'lang=ru\nwork=/data/local\n' >"$D/adb/uka/uka.conf"
  echo ru >"$D/adb/uka-language"
  echo scratch >"$D/local/tmp/sel.txt"
  [ "${1:-}" != nomodule ] || return 0
  mkdir -p "$D/adb/modules/UKA/system/bin"
  printf 'id=UKA\nversion=5.39\nversionCode=539\n' >"$D/adb/modules/UKA/module.prop"
  ln -s "$D/local/binary/menu" "$D/adb/modules/UKA/system/bin/menu"
}

# old_dev -> a dev build that was installed earlier, with a work folder and settings of its own
old_dev() {
  mkdir -p "$D/local/uka-dev/binary/menu.d" "$D/local/uka-dev/UnpackerSystem" "$D/adb/uka-dev" \
    "$D/adb/modules/uka-dev/system/bin" "$D/local/tmp/uka-dev"
  echo old >"$D/local/uka-dev/binary/menu"
  echo old >"$D/local/uka-dev/binary/oldtool"
  echo old >"$D/local/uka-dev/binary/menu.d/00_env.sh"
  printf 'id=uka-dev\nversion=5.38-dev\n' >"$D/local/uka-dev/module.prop"
  echo fw >"$D/local/uka-dev/UnpackerSystem/system.img"
  printf 'lang=de\nwork=%s\n' "$D/local/uka-dev" >"$D/adb/uka-dev/uka.conf"
  echo scratch >"$D/local/tmp/uka-dev/sel.txt"
  printf 'id=uka-dev\nversion=5.38-dev\n' >"$D/adb/modules/uka-dev/module.prop"
  cp "$DEV_CONF" "$D/adb/modules/uka-dev/variant.conf"
  ln -s "$D/local/uka-dev/binary/menu" "$D/adb/modules/uka-dev/system/bin/menu-dev"
}

# snap [RELPATH...] -> one line for every path under $D (type, mode, link target) and one for
# every file (checksum), sorted. The RELPATHs, like ./local/uka-dev, and all below them are left out.
snap() {
  (
    cd "$D" || exit 1
    _n=$#
    while [ "$_n" -gt 0 ]; do
      set -- "$@" ! -path "$1" ! -path "$1/*"
      shift
      _n=$((_n - 1))
    done
    { find . "$@" -printf '%p\t%y\t%m\t%l\n'; find . "$@" -type f -exec cksum {} +; } | LC_ALL=C sort
  )
}

# snap_of RELPATH... -> like snap, but of these paths only (what a build owns, to see that
# another install did not change it)
snap_of() {
  (
    cd "$D" || exit 1
    { find "$@" -printf '%p\t%y\t%m\t%l\n'; find "$@" -type f -exec cksum {} +; } | LC_ALL=C sort
  )
}
DEV_OWN="./adb/modules/uka-dev ./local/uka-dev ./adb/uka-dev ./local/tmp/uka-dev"
snap_dev_own() {
  # the words of DEV_OWN are meant to be separate arguments
  # shellcheck disable=SC2086
  snap_of $DEV_OWN
}

# snap_own -> snap without what the build of $V_* owns: its module, home, settings and temp folder
# (the names are below /data, so ./local/uka-dev for /data/local/uka-dev)
snap_own() {
  # a build without a home folder or a temp folder owns a name that does not exist
  _so_h=${V_HOME:-/data/none}
  _so_s=${V_STATE:-/data/none}
  snap "./adb/modules/$V_ID" "./adb/modules_update/$V_ID" ".${_so_h#/data}" ".${_so_s#/data}" \
    "./local/tmp/${V_TMP:-.none}"
}
# the same for the dev build of this test, with its names written out
snap_dev() {
  snap ./adb/modules/uka-dev ./adb/modules_update/uka-dev ./local/uka-dev ./adb/uka-dev ./local/tmp/uka-dev
}

# t_tree DESCRIPTION BEFOREFILE [SNAPFUNCTION] -> ok when $D looks like it did in BEFOREFILE
# (SNAPFUNCTION: snap, snap_own, snap_dev or snap_dev_own, the one that made BEFOREFILE; default snap)
t_tree() {
  _td=$1
  _tb=$2
  "${3:-snap}" >"$E/after.snap"
  if diff "$_tb" "$E/after.snap" >"$E/snap.diff"; then
    pass=$((pass + 1))
    [ -z "$VERBOSE" ] || printf '  ok    %s\n' "$_td"
  else
    fail=$((fail + 1))
    printf '  FAIL  %s\n' "$_td"
    head -n 6 "$E/snap.diff" | sed 's/^/          /'
  fi
}

# what a successful install has to leave: in the staging module folder $MP and, for a build
# with a home folder, in the home folder; then the manager's move to adb/modules after the reboot
# (sets P: where the program is, FIN: the module folder after the move, MOD: where it ends up)
installed_ok() {
  t "installer finished with status 0" test "$RC" = 0
  if [ -n "$V_HOME" ]; then
    P=$D${V_HOME#/data}
    FIN=$P
  else
    P=$MP
    FIN=$D/adb/modules/$V_ID
  fi
  MOD=$D/adb/modules/$V_ID
  t "menu is there and executable" test -x "$P/binary/menu"
  t "tools are executable" test -x "$P/binary/busybox"
  t "menu.d is there" test -f "$P/binary/menu.d/00_env.sh"
  t "all four language files" test -f "$P/binary/lang/de.lang" -a -f "$P/binary/lang/uk.lang"
  t "python is there and executable" test -x "$P/binary/pyroot/usr/bin/python3.11"
  t "python library tree is there" test -f "$P/binary/pyroot/usr/lib/python3.11/os.py"
  t "python lib links are relative" is_rel_link "$P/binary/pyroot/usr/lib/libz.so"
  t "no absolute symlink in python" no_files "$P/binary/pyroot" -type l -lname '/*'
  t "no dangling symlink in python" no_files "$P/binary/pyroot" -xtype l
  t "the command ($V_CMD) links to the final place of menu" \
    is_link_to "$MP/system/bin/$V_CMD" "$FIN/binary/menu"
  t "module.prop and uninstall.sh are in the module" test -f "$MP/module.prop" -a -f "$MP/uninstall.sh"
  t "customize.sh was not copied into the module" test ! -e "$MP/customize.sh"
  t "no pyroot tarball inside the module" test ! -e "$MP/payload"
  t "no temp files left in the module" no_files "$MP" -maxdepth 1 \( -name '.uka_*' -o -name 'uka_*' \)
  t "no temp files left in the temp folder" no_files "$T" -mindepth 1
  t "the log has no 'not found' shell error" hasnt ': not found'
  t "the log has no 'command not found'" hasnt 'command not found'
  t "the log has no 'syntax error'" hasnt 'syntax error'
  if [ -n "$V_HOME" ]; then
    t "the module folder holds no binary/ and no python" test ! -e "$MP/binary"
    t "module.prop in the home folder is the module's" cmp -s "$MP/module.prop" "$P/module.prop"
    t "no staging or temp files left in the home folder" \
      no_files "$P" -maxdepth 1 \( -name '.stage.*' -o -name '.old.*' -o -name '.uka_*' \)
  fi
  if [ "$V_FILE" = yes ]; then
    t "variant.conf is in the module, for uninstall.sh" same_as_zip binary/variant.conf "$MP/variant.conf"
    t "variant.conf is in the program folder, for the menu" same_as_zip binary/variant.conf "$P/binary/variant.conf"
  else
    t "no variant.conf anywhere" test ! -e "$MP/variant.conf" -a ! -e "$P/binary/variant.conf"
  fi
  # what the module folder looks like after the reboot, when the manager has moved it
  mkdir -p "$D/adb/modules" && rm -rf "${MOD:?}" && mv "$MP" "$MOD"
  t "after the reboot the command resolves to the menu script" test -f "$MOD/system/bin/$V_CMD"
  t "after the reboot menu.d is next to it" \
    test -f "$(dirname "$(readlink "$MOD/system/bin/$V_CMD")")/menu.d/00_env.sh"
}

# ============================================================================
group "ZIP contents"
t "no markdown, pycache or pyroot folder in the ZIP" \
  test -z "$(unzip -Z1 "$ZIP" | grep -E '\.md$|__pycache__|\.pyc$|^binary/pyroot/')"
# shellcheck disable=SC2016  # $1 is for the inner sh, so the single quotes are meant
t "python tarball is stored, not deflated again" sh -c 'unzip -v "$1" payload/pyroot.tar.xz | grep -q Stored' _ "$ZIP"
t "ZIP holds module.prop, uninstall.sh, customize.sh, update-binary, updater-script" \
  test "$(unzip -Z1 "$ZIP" | grep -cxE 'module.prop|uninstall.sh|customize.sh|META-INF/com/google/android/(update-binary|updater-script)')" = 5
t "the ZIP has no old lang/*.sh installer files" test -z "$(unzip -Z1 "$ZIP" | grep -E '^lang/')"
t "the ZIP of this branch: the id in variant.conf (if there is one) is the module id" \
  test -z "$V_VID" -o "$V_VID" = "$SHIPPED_ID"
if [ "$SHIPPED_FILE" = yes ]; then
  # a build with its own names must not use the original's
  t "it does not use the original's module id" test "$SHIPPED_ID" != UKA
  t "it does not use the original's command" test "$V_CMD" != menu
  t "it does not use the original's settings folder" test "$V_STATE" != /data/adb/uka
  t "it keeps its own temp folder when it has a home folder" test -z "$V_HOME" -o -n "$V_TMP"
  t "its home folder is not the work folder of the original" \
    test "$(printf '%s' "$V_HOME" | tr '[:upper:]' '[:lower:]')" != /data/local/uka
  t "it does not migrate what UKA 5.39 left, when it lives next to it" \
    test -z "$V_HOME" -o "$V_LEGACY" = no
fi

group "language files: same installer keys and the same %s count everywhere"
# the keys are [A-Za-z0-9_] words, so splitting the sed output into words is exact
# shellcheck disable=SC2013
for k in $(sed -n 's/^\(inst_[A-Za-z0-9_]*\)=.*/\1/p' "$here/binary/lang/en.lang"); do
  n=$(grep "^$k=" "$here/binary/lang/en.lang" | grep -o '%s' | wc -l)
  for l in ru de uk; do
    f=$here/binary/lang/$l.lang
    t "$l has $k" grep -q "^$k=" "$f"
    t "$l $k has $n x %s" test "$(grep "^$k=" "$f" | grep -o '%s' | wc -l)" = "$n"
  done
done
t "no other % than %s and %% in the installer texts" \
  test -z "$(grep -hE '^inst_' "$here"/binary/lang/*.lang | sed 's/%s//g; s/%%//g' | grep '%')"
t "no keys in de/uk that en does not have" \
  test -z "$(for l in de uk ru; do sed -n 's/^\(inst_[A-Za-z0-9_]*\)=.*/\1/p' "$here/binary/lang/$l.lang"; done | sort -u |
    while read -r k; do grep -q "^$k=" "$here/binary/lang/en.lang" || echo "$k"; done)"

for sh in $SHELLS; do
  command -v "$sh" >/dev/null 2>&1 || {
    echo "skipping $sh (not installed)"
    continue
  }

  group "[$sh] Magisk, English (the ZIP of this branch)"
  new_env magisk
  run_inst "$sh" MAGISK_VER=27.0 MAGISK_VER_CODE=27000 T_LOCALE=en-US
  installed_ok
  t "names the manager" has "Magisk 27.0 (27000)"
  t "says it is done" has "INSTALLATION COMPLETE"
  t "prints the full path of menu" has "sh $FIN/binary/menu"
  t "names the command to type" has "type: $V_CMD"
  t "no metamodule hint for Magisk" hasnt "metamodule"
  t "no heading for earlier versions when there are none" hasnt "Files of earlier UKA versions"
  t "does not write settings by itself" test ! -e "$D${V_STATE#/data}/uka.conf"
  if [ -n "$V_HOME" ]; then
    t "says where it is installed" has "Installed in $P"
    t "says that it starts without a reboot" has "without a reboot"
    t "does not make the folders of the original" test ! -e "$D/local/binary" -a ! -e "$D/local/python31"
  else
    t "does not create /data/local" test ! -e "$D/local"
  fi

  group "[$sh] KernelSU, Russian"
  new_env ksu
  run_inst "$sh" KSU=true KSU_VER=v1.0.5 KSU_VER_CODE=11986 MAGISK_VER=25.2 MAGISK_VER_CODE=25200 T_LOCALE=ru-RU
  installed_ok
  t "names KernelSU, not Magisk" has "KernelSU v1.0.5 (11986)"
  t "Russian texts" has "УСТАНОВКА ЗАВЕРШЕНА"
  t "metamodule hint is shown" has "метамодуле"

  group "[$sh] APatch, German"
  new_env apatch
  run_inst "$sh" APATCH=true APATCH_VER=11039 APATCH_VER_CODE=11039 MAGISK_VER_CODE=27000 T_LOCALE=de-DE
  installed_ok
  t "names APatch" has "APatch 11039 (11039)"
  t "German texts" has "INSTALLATION ABGESCHLOSSEN"
  t "metamodule hint is shown" has "Metamodul"

  group "[$sh] unknown manager, Ukrainian, found by folder"
  new_env other
  mkdir -p "$D/adb/ap"
  run_inst "$sh" T_LOCALE=uk-UA
  installed_ok
  t "APatch found by /data/adb/ap" has "APatch"
  t "Ukrainian texts" has "ВСТАНОВЛЕННЯ ЗАВЕРШЕНО"

  group "[$sh] nothing tells which manager it is"
  new_env nomgr
  run_inst "$sh" T_LOCALE=en-US
  t "installs anyway" test "$RC" = 0
  t "says the manager was not detected" has "not detected"

  # ---------------------------------------------------------------- next to the original
  group "[$sh] a build with its own names, installed next to the original, leaves it alone"
  new_env par
  # the original: this branch's plain build, then everything UKA 5.39 could have left
  run_inst "$sh" -z "$PLAIN" MAGISK_VER_CODE=27000 T_LOCALE=en-US
  installed_ok
  ORIG_MOD=$MOD
  make_original nomodule
  use_zip "$PAR"
  snap_own >"$E/before.snap"
  run_inst "$sh" -z "$PAR" MAGISK_VER_CODE=27000 T_LOCALE=en-US
  installed_ok
  t "it was made in a home folder" test -n "$V_HOME"
  t "it does not take the module id of the original" test "$V_ID" != UKA
  t "it does not take the command of the original" test "$V_CMD" != menu
  t "it has a module folder of its own" test -d "$MOD" -a "$MOD" != "$ORIG_MOD"
  t_tree "nothing of the original changed: its module, tools, python, settings, work folders" "$E/before.snap" snap_own
  t "the command of the original still points where it did" \
    is_link_to "$ORIG_MOD/system/bin/menu" "$ORIG_MOD/binary/menu"
  t "so both commands exist side by side" test -L "$ORIG_MOD/system/bin/menu" -a -L "$MOD/system/bin/$V_CMD"
  t "AIK-mobile of the original was not asked to uninstall itself" test ! -e "$E/aik.called"
  t "the old language settings are not read: English, not Russian" has "INSTALLATION COMPLETE"
  t "and the old language file is still there" test "$(cat "$D/adb/uka-language")" = ru
  t "no word about earlier versions" hasnt "Files of earlier UKA versions"
  t "no 'Removed old UKA files' line" hasnt "Removed old UKA files"
  # the user works with it for a while ...
  mkdir -p "$P/UnpackerSystem" "$D${V_STATE#/data}"
  echo fw >"$P/UnpackerSystem/system.img"
  echo "lang=en" >"$D${V_STATE#/data}/uka.conf"
  [ -z "$V_TMP" ] || mkdir -p "$D/local/tmp/$V_TMP"
  [ -z "$V_TMP" ] || echo scratch >"$D/local/tmp/$V_TMP/sel.txt"
  # ... and removes the module: the manager runs uninstall.sh of the module folder at the next boot
  env -i PATH="$PATH" UKA_DATA="$D" sh "$MOD/uninstall.sh" >"$E/un.log" 2>&1
  t "uninstall.sh finished with status 0" test "$?" = 0
  t "uninstall: its settings are gone" test ! -e "$D${V_STATE#/data}"
  t "uninstall: its temp folder is gone" test -z "$V_TMP" -o ! -e "$D/local/tmp/$V_TMP"
  t "uninstall: its program is gone" test ! -e "$P/binary" -a ! -e "$P/module.prop"
  t "uninstall: the work folder stays, so does the home folder" test "$(cat "$P/UnpackerSystem/system.img")" = fw
  t_tree "uninstall: the original is still untouched" "$E/before.snap" snap_own

  group "[$sh] dev: an update replaces the program, the work folders and settings stay"
  new_env upd
  make_original
  old_dev
  run_inst "$sh" -z "$DEV" MAGISK_VER_CODE=27000 T_LOCALE=en-US
  installed_ok
  t "the program is in /data/local/uka-dev" test -f "$D/local/uka-dev/binary/menu.d/00_env.sh"
  t "the command is menu-dev" is_link_to "$MOD/system/bin/menu-dev" "$D/local/uka-dev/binary/menu"
  t "there is no command named menu in this module" test ! -e "$MOD/system/bin/menu" -a ! -L "$MOD/system/bin/menu"
  t "the module is uka-dev" grep -qx 'id=uka-dev' "$MOD/module.prop"
  t "the new menu replaced the old one" same_as_zip binary/menu "$D/local/uka-dev/binary/menu"
  t "a tool that is not in the new tree is gone" test ! -e "$D/local/uka-dev/binary/oldtool"
  t "module.prop in the home folder is the new one" cmp -s "$MOD/module.prop" "$D/local/uka-dev/module.prop"
  t "the work folder is untouched" test "$(cat "$D/local/uka-dev/UnpackerSystem/system.img")" = fw
  t "the settings are untouched" test "$(cat "$D/adb/uka-dev/uka.conf")" = "$(printf 'lang=de\nwork=%s' "$D/local/uka-dev")"
  t "its scratch file in the temp folder is untouched" test -f "$D/local/tmp/uka-dev/sel.txt"
  t "lang=de of the dev settings decides: German" has "INSTALLATION ABGESCHLOSSEN"
  t "the original is left alone: its tools" test -f "$D/local/binary/busybox" -a -d "$D/local/python31"
  t "the original is left alone: its settings" test "$(cat "$D/adb/uka/uka.conf")" = "$(printf 'lang=ru\nwork=/data/local')"
  t "the original is left alone: its language file" test -f "$D/adb/uka-language"

  group "[$sh] dev: when the last step fails, the old program is exactly where it was"
  for mvfail in old new; do
    new_env "mv_$mvfail"
    make_original
    old_dev
    snap >"$E/before.snap"
    run_inst "$sh" -z "$W/dev_good.zip" MAGISK_VER_CODE=27000 T_LOCALE=en-US T_MVFAIL=$mvfail
    t "[$mvfail] the install fails" test "$RC" = 1
    t "[$mvfail] it names the folder it could not write (lang=de of the dev settings: German text)" \
      has "$D/local/uka-dev/binary"
    t "[$mvfail] the staging folder of the module is removed" test ! -e "$MP"
    t "[$mvfail] the temp folder is empty" no_files "$T" -mindepth 1
    t_tree "[$mvfail] not one file of the older install, the original or the work folders changed" "$E/before.snap"
  done

  group "[$sh] upgrade from UKA 5.39: settings are imported, user data is kept, the old payload goes"
  new_env mig
  mkdir -p "$D/local/binary" "$D/local/python31/usr/bin" "$D/local/python39" "$D/local/AIK-mobile/bin" \
    "$D/local/UnpackerSystem" "$D/local/UnpackerSuper" "$D/local/MyStuff" "$D/adb/uka"
  echo "old busybox" >"$D/local/binary/busybox"
  printf '/data/local/out1\n/data/local/out2\n' >"$D/local/binary/path_list.txt"
  echo x >"$D/local/python31/usr/bin/python3.11"
  echo "firmware" >"$D/local/UnpackerSystem/system.img"
  echo "mine" >"$D/local/MyStuff/file.txt"
  echo ru >"$D/adb/uka-language"
  printf '#!/bin/sh\necho "$@" >"%s/aik.called"\n' "$E" >"$D/local/AIK-mobile/bin/aik"
  chmod +x "$D/local/AIK-mobile/bin/aik"
  run_inst "$sh" -z "$PLAIN" MAGISK_VER_CODE=27000 T_LOCALE=en-US
  installed_ok
  t "old tools are removed" test ! -e "$D/local/binary"
  t "old python31 is removed" test ! -e "$D/local/python31"
  t "old python39 is removed" test ! -e "$D/local/python39"
  t "AIK-mobile is removed" test ! -e "$D/local/AIK-mobile"
  t "AIK-mobile was asked to uninstall itself first" test "$(cat "$E/aik.called" 2>/dev/null)" = "--uninstall"
  t "work folder UnpackerSystem is untouched" test "$(cat "$D/local/UnpackerSystem/system.img")" = firmware
  t "work folder UnpackerSuper is untouched" test -d "$D/local/UnpackerSuper"
  t "unrelated folder in /data/local is untouched" test "$(cat "$D/local/MyStuff/file.txt")" = mine
  t "language is imported" grep -qx 'lang=ru' "$D/adb/uka/uka.conf"
  t "old language file is removed" test ! -e "$D/adb/uka-language"
  printf '/data/local/out1\n/data/local/out2\n' >"$E/expect.txt"
  t "saved output folders are imported" cmp -s "$D/adb/uka/path_list.txt" "$E/expect.txt"
  t "the new UKA keeps working in /data/local" grep -qx "work=$D/local" "$D/adb/uka/uka.conf"
  t "uka.conf has exactly one lang= and one work=" test "$(grep -c '^lang=\|^work=' "$D/adb/uka/uka.conf")" = 2
  t "the install ran in Russian (old uka-language)" has "УСТАНОВКА ЗАВЕРШЕНА"
  t "the heading for earlier versions is shown" has "Файлы прежних версий UKA"
  t "the log lists what was removed" has "Удалены старые файлы UKA:"
  t "the log says the work folders stay" has "Рабочие папки в $D/local остаются на месте"

  group "[$sh] upgrade when the user already has settings"
  new_env mig2
  mkdir -p "$D/local/binary" "$D/local/UnpackerSystem" "$D/adb/uka"
  printf 'lang=de\nwork=/data/local/mine\n' >"$D/adb/uka/uka.conf"
  echo "saved" >"$D/adb/uka/path_list.txt"
  echo ru >"$D/adb/uka-language"
  echo "old" >"$D/local/binary/path_list.txt"
  run_inst "$sh" -z "$PLAIN" MAGISK_VER_CODE=27000 T_LOCALE=en-US
  t "installer finished" test "$RC" = 0
  t "German stays (lang= was set)" test "$(grep -c '^lang=' "$D/adb/uka/uka.conf")" = 1
  t "lang=de is not overwritten" grep -qx 'lang=de' "$D/adb/uka/uka.conf"
  t "work=/data/local/mine is not overwritten" grep -qx 'work=/data/local/mine' "$D/adb/uka/uka.conf"
  t "the saved path_list.txt is not overwritten" test "$(cat "$D/adb/uka/path_list.txt")" = saved
  t "install ran in German (lang=)" has "INSTALLATION ABGESCHLOSSEN"

  group "[$sh] a portable copy of the new UKA in /data/local/binary is left alone"
  new_env mig3
  mkdir -p "$D/local/binary/menu.d" "$D/local/python31"
  echo keep >"$D/local/binary/menu.d/00_env.sh"
  run_inst "$sh" -z "$PLAIN" MAGISK_VER_CODE=27000 T_LOCALE=en-US
  t "installer finished" test "$RC" = 0
  t "folder with menu.d stays" test -f "$D/local/binary/menu.d/00_env.sh"
  t "old python31 beside it still goes" test ! -e "$D/local/python31"

  group "[$sh] a clean device: nothing to migrate, nothing written"
  new_env clean
  run_inst "$sh" -z "$PLAIN" KSU=true KSU_VER=v1.0.5 KSU_VER_CODE=11986 T_LOCALE=en-US
  t "installer finished" test "$RC" = 0
  t "no /data/local" test ! -e "$D/local"
  t "no 'Removed' line" hasnt "Removed old UKA files"
  t "no heading for earlier versions" hasnt "Files of earlier UKA versions"
  t "no settings written" test ! -e "$D/adb/uka"
done

# ---- the checks below stop before python is unpacked, or do not need the real one:
# a few seconds each, one shell is enough
sh=${SHELLS%% *}

group "the other order: the dev build first, then the plain build (with what UKA 5.39 left)"
new_env rev
make_original nomodule
run_inst "$sh" -z "$W/dev_good.zip" MAGISK_VER_CODE=27000 T_LOCALE=en-US
t "dev installs" test "$RC" = 0
mkdir -p "$D/adb/modules" && mv "$MP" "$D/adb/modules/uka-dev"
mkdir -p "$D/local/uka-dev/UnpackerSystem" "$D/adb/uka-dev" "$D/local/tmp/uka-dev"
echo fw >"$D/local/uka-dev/UnpackerSystem/system.img"
echo "lang=en" >"$D/adb/uka-dev/uka.conf"
echo scratch >"$D/local/tmp/uka-dev/sel.txt"
snap_dev_own >"$E/before.snap"
run_inst "$sh" -z "$W/plain_good.zip" MAGISK_VER_CODE=27000 T_LOCALE=en-US
t "the plain build installs after it" test "$RC" = 0
t "and takes over what UKA 5.39 left, which is what it is for (lang=ru of its settings: Russian text)" \
  has "Удалены старые файлы UKA:"
t "UKA 5.39's tools are gone" test ! -e "$D/local/binary" -a ! -e "$D/local/python31"
t_tree "but not one path of the dev build changed: program, work folder, settings, temp" "$E/before.snap" snap_dev_own
t "the plain build reads its own settings, not the dev ones" has "УСТАНОВКА ЗАВЕРШЕНА"

group "language choice, plain build (the ZIP is without python, so each run stops after the banner)"
lang_is() { # lang_is TEXT: the abort message is in the language that has TEXT
  has "$1"
}
new_env l1; run_inst "$sh" -z "$W/plain_nopy.zip" MAGISK_VER_CODE=27000 T_LOCALE=ru-RU
t "locale ru-RU -> Russian" lang_is "Установка остановлена"
t "and it stopped" test "$RC" = 1
new_env l2; run_inst "$sh" -z "$W/plain_nopy.zip" MAGISK_VER_CODE=27000 T_LOCALE=fr-FR T_LOCALE2=de-DE
t "second locale property is tried when the first has no language file" lang_is "Installation abgebrochen"
new_env l3; run_inst "$sh" -z "$W/plain_nopy.zip" MAGISK_VER_CODE=27000 T_LOCALE=fr-FR
t "no language file for the locale -> English" lang_is "Installation stopped"
new_env l4; mkdir -p "$D/adb/uka"; echo "lang=de" >"$D/adb/uka/uka.conf"
run_inst "$sh" -z "$W/plain_nopy.zip" MAGISK_VER_CODE=27000 T_LOCALE=ru-RU
t "lang= in uka.conf wins over the locale" lang_is "Installation abgebrochen"
new_env l5; mkdir -p "$D/adb/uka"; echo "lang=xx" >"$D/adb/uka/uka.conf"
run_inst "$sh" -z "$W/plain_nopy.zip" MAGISK_VER_CODE=27000 T_LOCALE=ru-RU
t "unknown lang= in uka.conf -> the locale" lang_is "Установка остановлена"
new_env l6; echo "uk" >"$D/adb/uka-language"
run_inst "$sh" -z "$W/plain_nopy.zip" MAGISK_VER_CODE=27000 T_LOCALE=ru-RU
t "the old /data/adb/uka-language is honoured" lang_is "Встановлення зупинено"
new_env l7; mkdir -p "$D/adb/uka"; printf 'lang=de\r\n' >"$D/adb/uka/uka.conf"
run_inst "$sh" -z "$W/plain_nopy.zip" MAGISK_VER_CODE=27000 T_LOCALE=ru-RU
t "a CR in the lang= line makes it unusable, the locale decides" lang_is "Установка остановлена"
new_env l8; run_inst "$sh" -z "$W/plain_noen.zip" MAGISK_VER_CODE=27000
t "no English file in the ZIP: plain message and stop" has "binary/lang/en.lang is missing"
t "and the staging folder is gone" test ! -e "$MP"

group "language choice, dev build: its own settings, not the original's"
new_env dl1; mkdir -p "$D/adb/uka-dev"; echo "lang=de" >"$D/adb/uka-dev/uka.conf"
run_inst "$sh" -z "$W/dev_nopy.zip" MAGISK_VER_CODE=27000 T_LOCALE=ru-RU
t "lang= in /data/adb/uka-dev/uka.conf wins over the locale" lang_is "Installation abgebrochen"
new_env dl2; mkdir -p "$D/adb/uka"; echo "lang=de" >"$D/adb/uka/uka.conf"
run_inst "$sh" -z "$W/dev_nopy.zip" MAGISK_VER_CODE=27000 T_LOCALE=ru-RU
t "lang= in the original's /data/adb/uka/uka.conf is not read" lang_is "Установка остановлена"
new_env dl3; echo "uk" >"$D/adb/uka-language"
run_inst "$sh" -z "$W/dev_nopy.zip" MAGISK_VER_CODE=27000 T_LOCALE=ru-RU
t "the old /data/adb/uka-language is not read" lang_is "Установка остановлена"
t "and it is not removed" test -f "$D/adb/uka-language"

group "device checks"
new_env a1; run_inst "$sh" -z "$W/plain_nopy.zip" MAGISK_VER_CODE=27000 ARCH=arm T_ABI=armeabi-v7a
t "32-bit ARM is refused" has "ARM64 devices only"
t "the architecture is named" has "Unsupported architecture: arm"
t "refusal is a failure" test "$RC" = 1
t "refusal removes the staging folder" test ! -e "$MP"
new_env a2; run_inst "$sh" -z "$W/plain_nopy.zip" MAGISK_VER_CODE=27000 ARCH=x64
t "x86_64 is refused" has "ARM64 devices only"
new_env a3; run_inst "$sh" -z "$W/plain_nopy.zip" MAGISK_VER_CODE=27000 T_ABI=arm64-v8a
t "ARCH unset: getprop says arm64-v8a, accepted" has "ARM64 device"
new_env a4; run_inst "$sh" -z "$W/plain_nopy.zip" MAGISK_VER_CODE=27000 ARCH=arm64
t "ARCH=arm64 is accepted" has "ARM64 device"
new_env a5; run_inst "$sh" -z "$W/plain_nopy.zip" MAGISK_VER_CODE=27000 T_DF=low
t "10 MB free is refused" has "Not enough free space on /data: 10 MB free"
t "refusal changes no old files" test ! -e "$D/local"
new_env a6; run_inst "$sh" -z "$W/plain_nopy.zip" MAGISK_VER_CODE=27000 T_DF=junk
t "unreadable df output only warns" has "Could not read the free space"
t "and the run goes on to the next check" has "payload/pyroot.tar.xz is missing"
new_env a7; run_inst "$sh" -z "$W/dev_nopy.zip" MAGISK_VER_CODE=27000 T_DF=low
t "dev: 10 MB free is refused too" has "Not enough free space on /data: 10 MB free"
t "dev: and the home folder is not made" test ! -e "$D/local"

group "damaged ZIPs leave the old installation alone"
for case_ in nopy nomenu junkpy; do
  new_env "z_$case_"
  mkdir -p "$D/local/binary" "$D/local/python31" "$D/local/UnpackerSystem"
  echo old >"$D/local/binary/busybox"
  run_inst "$sh" -z "$W/plain_$case_.zip" MAGISK_VER_CODE=27000 T_LOCALE=en-US
  t "$case_: install fails" test "$RC" = 1
  t "$case_: the staging folder is removed" test ! -e "$MP"
  t "$case_: old /data/local/binary stays" test -f "$D/local/binary/busybox"
  t "$case_: old /data/local/python31 stays" test -d "$D/local/python31"
  t "$case_: no settings are written" test ! -e "$D/adb/uka/uka.conf"
  t "$case_: the temp folder is empty" no_files "$T" -mindepth 1
done
new_env z_msgs; run_inst "$sh" -z "$W/plain_nopy.zip" MAGISK_VER_CODE=27000
t "missing python tarball is named" has "payload/pyroot.tar.xz is missing"
new_env z_msgs2; run_inst "$sh" -z "$W/plain_nomenu.zip" MAGISK_VER_CODE=27000
t "missing menu is named" has "binary/menu is missing"
new_env z_msgs3; run_inst "$sh" -z "$W/plain_junkpy.zip" MAGISK_VER_CODE=27000
t "unusable python tarball is reported" has "Could not unpack payload/pyroot.tar.xz"

group "dev: a damaged ZIP or a failed install changes nothing, with or without an older dev install"
for case_ in nopy nomenu junkpy; do
  for older in none older; do
    new_env "d_${case_}_$older"
    make_original
    [ "$older" = none ] || old_dev
    snap >"$E/before.snap"
    run_inst "$sh" -z "$W/dev_$case_.zip" MAGISK_VER_CODE=27000 T_LOCALE=en-US
    t "$case_/$older: install fails" test "$RC" = 1
    t "$case_/$older: the staging folder of the module is removed" test ! -e "$MP"
    t "$case_/$older: the temp folder is empty" no_files "$T" -mindepth 1
    t_tree "$case_/$older: not one path of the original or of the older dev install changed" "$E/before.snap"
  done
done
new_env d_msg; run_inst "$sh" -z "$W/dev_junkpy.zip" MAGISK_VER_CODE=27000 T_LOCALE=en-US
t "junk python: the step that failed is named" has "Could not unpack payload/pyroot.tar.xz"
t "junk python: and no home folder is left (it was made, so it has to be removed)" test ! -e "$D/local/uka-dev"

# ---------------------------------------------------------------- variant.conf
# the lines both the installer and the menu have to refuse (the menu's list is in tests/test-variant.sh)
bad_lines() {
  cat <<'EOF'
state=/data/adb
state=/data/adb/modules
state=/data/adb/uka/x
state=/sdcard/uka
state=/data/adb/uka dev
state=/data/adb/uka/..
state=uka-dev
state=
home=/data/local
home=/data/local/uka-dev/../x
home=/data/local/uka dev
home=/data/local/binary
home=/
home=/data/adb/uka-dev/binary
cmd=menu dev
cmd=/bin/menu
cmd=1menu
cmd=
cmd=menu;reboot
id=
id=a/b
tmp=../x
tmp=a b
tmp=/x
legacy=maybe
legacy=
foo=bar
nonsense
state=/data/adb/uka*
EOF
  printf '%s\n' ' id=uka-dev' '   '
}

# menu_accepts FILE -> 0 if uka_variant of the menu takes FILE as variant.conf
menu_accepts() {
  rm -rf "$W/mb" && mkdir -p "$W/mb" && cp "$1" "$W/mb/variant.conf" || return 1
  # the single quotes are meant: $1 belongs to the inner shell
  # shellcheck disable=SC2016
  env -i PATH="$PATH" UKA_BIN="$W/mb" "$sh" -c '. "$1"; uka_variant' _ "$here/binary/menu.d/00_env.sh" \
    >/dev/null 2>&1
}

group "variant.conf: the installer and the menu refuse the same lines, and nothing is made then"
bad_lines >"$W/bad.lst"
while IFS= read -r bad <&3; do
  { cat "$DEV_CONF"; printf '%s\n' "$bad"; } >"$W/bad.conf"
  new_env vb
  mini_zip "$W/vb.zip" uka-dev "$W/bad.conf" nopy
  snap >"$E/before.snap"
  run_inst "$sh" -z "$W/vb.zip" MAGISK_VER_CODE=27000 T_LOCALE=en-US
  t "'$bad': the installer stops" test "$RC" = 1
  t "'$bad': it names the line" has "binary/variant.conf is wrong: $bad"
  t "'$bad': it says that nothing was changed" has "Nothing was changed"
  t_tree "'$bad': nothing is made" "$E/before.snap"
  t "'$bad': the menu refuses it too" test "$(menu_accepts "$W/bad.conf" && echo yes || echo no)" = no
done 3<"$W/bad.lst"
{ cat "$DEV_CONF"; printf 'state=/data/adb/uka-dev\r\n'; } >"$W/bad.conf"
new_env vb_cr
mini_zip "$W/vb.zip" uka-dev "$W/bad.conf" nopy
run_inst "$sh" -z "$W/vb.zip" MAGISK_VER_CODE=27000 T_LOCALE=en-US
t "a Windows line end (CR): the installer stops" test "$RC" = 1
t "a Windows line end (CR): and says the file is wrong" has "binary/variant.conf is wrong"
t "a Windows line end (CR): the menu refuses it too" test "$(menu_accepts "$W/bad.conf" && echo yes || echo no)" = no
new_env vb_id
mini_zip "$W/vb.zip" UKA "$DEV_CONF" nopy
run_inst "$sh" -z "$W/vb.zip" MAGISK_VER_CODE=27000 T_LOCALE=en-US
t "variant.conf and module.prop disagree on the id: the installer stops" test "$RC" = 1
t "and both ids are named" has "id=uka-dev (module.prop: id=UKA)"
t "and nothing is made" test ! -e "$D/local" -a ! -e "$D/adb/uka-dev" -a ! -e "$MP"

group "variant.conf: lines that are fine, for the installer and the menu"
good_conf() { # good_conf LINE... -> $W/good.conf
  : >"$W/good.conf"
  for _gl in "$@"; do printf '%s\n' "$_gl" >>"$W/good.conf"; done
}
good_conf '# a comment' '' 'id=uka-dev' 'cmd=menu-dev' 'home=/data/local/uka-dev' 'state=/data/adb/uka-dev' \
  'tmp=uka-dev' 'legacy=no'
printf 'legacy=yes' >>"$W/good.conf" # the last line has no newline
new_env g1
mini_zip "$W/g.zip" uka-dev "$W/good.conf" nopy
run_inst "$sh" -z "$W/g.zip" MAGISK_VER_CODE=27000 T_LOCALE=en-US
t "comments, blank lines and a last line without a newline: not refused" hasnt "variant.conf is wrong"
t "and the run goes on to the next check" has "payload/pyroot.tar.xz is missing"
t "the menu takes the same file" menu_accepts "$W/good.conf"
good_conf 'id=uka-dev' 'cmd=menu-dev' 'home=' 'state=/data/adb/uka-dev' 'tmp='
new_env g2
mini_zip "$W/g.zip" uka-dev "$W/good.conf" nopy
run_inst "$sh" -z "$W/g.zip" MAGISK_VER_CODE=27000 T_LOCALE=en-US
t "empty home and tmp: not refused" hasnt "variant.conf is wrong"
t "empty home and tmp: the menu takes them too" menu_accepts "$W/good.conf"
good_conf 'id=UKA-Dev2' 'cmd=Menu_dev.2' 'state=/data/adb/UKA-x' 'home=/data/local/Uka_y'
new_env g3
mini_zip "$W/g.zip" UKA-Dev2 "$W/good.conf" nopy
run_inst "$sh" -z "$W/g.zip" MAGISK_VER_CODE=27000 T_LOCALE=en-US
t "letters, digits, dot, underscore, dash in names: not refused" hasnt "variant.conf is wrong"
t "letters, digits, dot, underscore, dash in names: the menu takes them too" menu_accepts "$W/good.conf"

group "variant.conf without a home folder: the module folder holds the program, only the names differ"
good_conf 'id=uka-b' 'cmd=menu-b' 'state=/data/adb/uka-b' 'legacy=no'
new_env nh
mini_zip "$W/nh.zip" uka-b "$W/good.conf" good
run_inst "$sh" -z "$W/nh.zip" MAGISK_VER_CODE=27000 T_LOCALE=en-US
t "installer finished" test "$RC" = 0
t "the program is in the module folder" test -f "$MP/binary/menu" -a -f "$MP/binary/pyroot/usr/bin/python3.11"
t "the command is menu-b" is_link_to "$MP/system/bin/menu-b" "$D/adb/modules/uka-b/binary/menu"
t "variant.conf is in the module" test -f "$MP/variant.conf"
t "nothing in /data/local" test ! -e "$D/local"
t "legacy=no: no migration text" hasnt "Files of earlier UKA versions"
t "prints the full path of menu" has "sh $D/adb/modules/uka-b/binary/menu"
t "the temp folder is empty" no_files "$T" -mindepth 1

# ---------------------------------------------------------------- uninstall.sh
group "uninstall.sh"
# un_mod ID [LINE...] -> $MD, a module folder with uninstall.sh and, with LINEs, a variant.conf
un_mod() {
  MD=$D/adb/modules/$1
  shift
  mkdir -p "$MD"
  cp "$here/uninstall.sh" "$MD/uninstall.sh"
  [ $# -gt 0 ] || return 0
  : >"$MD/variant.conf"
  for _ul in "$@"; do printf '%s\n' "$_ul" >>"$MD/variant.conf"; done
}
# un_run -> runs the uninstall.sh of $MD the way the manager does, with the sandbox as /data
un_run() {
  env -i PATH="$PATH" UKA_DATA="$D" sh "$MD/uninstall.sh" >"$E/un.log" 2>&1
  UN_RC=$?
}
# dev_files -> what a dev build has outside of its module folder
dev_files() {
  mkdir -p "$D/local/uka-dev/binary" "$D/local/uka-dev/UnpackerSystem" "$D/adb/uka-dev" "$D/local/tmp/uka-dev"
  echo menu >"$D/local/uka-dev/binary/menu"
  echo prop >"$D/local/uka-dev/module.prop"
  echo fw >"$D/local/uka-dev/UnpackerSystem/system.img"
  echo conf >"$D/adb/uka-dev/uka.conf"
  echo scratch >"$D/local/tmp/uka-dev/sel.txt"
}

new_env un1
make_original
dev_files
un_mod UKA
snap_dev_own >"$E/before.snap"
un_run
t "plain: finished with status 0" test "$UN_RC" = 0
t "plain: the settings are removed" test ! -e "$D/adb/uka"
t "plain: the work folders are kept" test -f "$D/local/UnpackerSystem/system.img"
t "plain: /data/local is not touched" test -d "$D/local/binary" -a -d "$D/local/python31" -a -d "$D/local/MyStuff"
t "plain: the old language file is not touched" test -f "$D/adb/uka-language"
t_tree "plain: a dev build beside it is not touched either" "$E/before.snap" snap_dev_own

new_env un2
make_original
dev_files
un_mod uka-dev "$(cat "$DEV_CONF")"
snap_dev >"$E/before.snap"
un_run
t "dev: finished with status 0" test "$UN_RC" = 0
t "dev: its settings are removed" test ! -e "$D/adb/uka-dev"
t "dev: its temp folder is removed" test ! -e "$D/local/tmp/uka-dev"
t "dev: its program and module.prop are removed" test ! -e "$D/local/uka-dev/binary" -a ! -e "$D/local/uka-dev/module.prop"
t "dev: the work folder stays, so the home folder stays" test "$(cat "$D/local/uka-dev/UnpackerSystem/system.img")" = fw
t "dev: the settings of the original stay" test -f "$D/adb/uka/uka.conf"
t_tree "dev: the original is untouched" "$E/before.snap" snap_dev

new_env un3
dev_files
rm -rf "$D/local/uka-dev/UnpackerSystem"
un_mod uka-dev "$(cat "$DEV_CONF")"
un_run
t "dev, no work folder: the home folder goes too" test ! -e "$D/local/uka-dev"
t "dev, no work folder: /data/local itself stays" test -d "$D/local"

new_env un4
make_original
dev_files
printf 'id=uka-dev\nstate=/data/adb/uka-dev' >"$E/noeol.conf"
un_mod uka-dev
cp "$E/noeol.conf" "$MD/variant.conf"
un_run
t "dev, last line without a newline: still read" test ! -e "$D/adb/uka-dev"
t "dev: and the settings of the original stay" test -f "$D/adb/uka/uka.conf"

new_env un5
make_original
dev_files
un_mod uka-dev 'id=uka-dev' 'cmd=menu-dev' 'state=/data/adb/uka'
un_run
t "a variant that shares the settings of the original does not remove them" test -f "$D/adb/uka/uka.conf"
new_env un6
make_original
dev_files
un_mod uka-dev 'id=uka-dev' 'cmd=menu-dev'
un_run
t "a variant.conf with no state= line leaves the settings of the original alone" test -f "$D/adb/uka/uka.conf"
t "and removes nothing else either" test -f "$D/adb/uka-dev/uka.conf" -a -f "$D/local/uka-dev/binary/menu"

group "uninstall.sh: values that are not safe are ignored, so nothing else can be removed"
for bad in 'state=/data/adb' 'state=/data/adb/modules' 'state=/data/adb/uka/x' 'state=/data/adb/uka/..' \
  'state=/data/adb/uka*' 'state=/data/local/binary' 'state=/' 'state=uka-dev' \
  'home=/data/local' 'home=/data/local/binary' 'home=/data/local/uka-dev/..' 'home=/data/local/uka*' \
  'home=/data/local/uka dev' 'home=/' 'tmp=..' 'tmp=../binary' 'tmp=a/b' 'tmp=/data' 'tmp=-x'; do
  new_env un_bad
  make_original
  dev_files
  un_mod uka-dev "$bad"
  snap >"$E/before.snap"
  un_run
  t "'$bad': finished with status 0" test "$UN_RC" = 0
  t_tree "'$bad': not one path was removed" "$E/before.snap"
done
new_env un_cr
make_original
dev_files
un_mod uka-dev
printf 'id=uka-dev\r\nstate=/data/adb/uka-dev\r\nhome=/data/local/uka-dev\r\n' >"$MD/variant.conf"
snap >"$E/before.snap"
un_run
t_tree "a file with Windows line ends is not obeyed: nothing is removed" "$E/before.snap"

# ---------------------------------------------------------------- tools/build-zip.sh
group "tools/build-zip.sh: the name of the ZIP and the checks of variant.conf"
R=$W/repo
# mini_repo ID VERSION [LINE...] -> a tiny repository around the real build-zip.sh, customize.sh,
# uninstall.sh and menu.d/00_env.sh; LINEs make its binary/variant.conf
mini_repo() {
  rm -rf "$R"
  mkdir -p "$R/tools" "$R/META-INF/com/google/android" "$R/binary/menu.d" "$R/binary/lang" "$R/payload"
  cp "$here/tools/build-zip.sh" "$R/tools/"
  cp "$here/customize.sh" "$here/uninstall.sh" "$R/"
  cp "$here"/META-INF/com/google/android/* "$R/META-INF/com/google/android/"
  cp "$here/binary/menu" "$R/binary/"
  cp "$here/binary/menu.d/00_env.sh" "$R/binary/menu.d/"
  cp "$here/binary/lang/en.lang" "$R/binary/lang/"
  printf 'id=%s\nname=x\nversion=%s\nversionCode=540\nauthor=x\ndescription=x\n' "$1" "$2" >"$R/module.prop"
  printf '{"versionCode": 540}\n' >"$R/update.json"
  printf 'x' >"$R/payload/pyroot.tar.xz"
  shift 2
  [ $# -gt 0 ] || return 0
  : >"$R/binary/variant.conf"
  for _rl in "$@"; do printf '%s\n' "$_rl" >>"$R/binary/variant.conf"; done
}
build_in_repo() { (cd "$R" && sh tools/build-zip.sh) >"$E/build.log" 2>&1; }

new_env bz
mini_repo UKA 5.40
build_in_repo
t "plain: builds" test "$?" = 0
t "plain: dist/UKA_5.40.zip, named by the module id and the version" test -f "$R/dist/UKA_5.40.zip"
t "plain: no variant.conf in it" test -z "$(unzip -Z1 "$R/dist/UKA_5.40.zip" | grep variant)"
mini_repo uka-dev 5.40-dev id=uka-dev cmd=menu-dev home=/data/local/uka-dev state=/data/adb/uka-dev tmp=uka-dev legacy=no
build_in_repo
t "dev: builds" test "$?" = 0
t "dev: dist/uka-dev_5.40-dev.zip" test -f "$R/dist/uka-dev_5.40-dev.zip"
# shellcheck disable=SC2016  # $1 and $2 are for the inner sh, so the single quotes are meant
t "dev: variant.conf is in it, as it was" sh -c 'unzip -p "$1" binary/variant.conf | cmp -s - "$2"' _ "$R/dist/uka-dev_5.40-dev.zip" "$R/binary/variant.conf"
mini_repo UKA 5.40 id=uka-dev cmd=menu-dev
build_in_repo
t "variant.conf id differs from module.prop: refused" test "$?" != 0
t "and the message names both ids" grep -q 'id=uka-dev.*id=UKA' "$E/build.log"
t "and no ZIP is made" test ! -e "$R/dist"
for bad in 'cmd=menu dev' 'home=/data/local/binary' 'foo=bar' 'state=/data/adb'; do
  mini_repo uka-dev 5.40-dev id=uka-dev "$bad"
  build_in_repo
  t "'$bad': refused" test "$?" != 0
  t "'$bad': the line is named" grep -qF "$bad" "$E/build.log"
done
mini_repo uka-dev 5.40-dev id=uka-dev
printf 'cmd=menu-dev\r\n' >>"$R/binary/variant.conf"
build_in_repo
t "a variant.conf with Windows line ends is refused" test "$?" != 0
t "and no ZIP is made" test ! -e "$R/dist"

printf '\n%s passed, %s failed\n' "$pass" "$fail"
[ -z "${KEEP:-}" ] || echo "kept: $W"
[ "$fail" = 0 ]
