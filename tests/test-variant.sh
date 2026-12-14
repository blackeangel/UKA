#!/bin/sh
# ============================================================================
# tests/test-variant.sh - checks how the menu finds its folders (menu.d/00_env.sh), for the
# plain build and for a build with a binary/variant.conf, such as the one that installs
# next to the original UKA. No phone and no root are needed: UKA_DATA points into a temp
# folder instead of /data, so nothing outside of it is touched.
#
#   tests/test-variant.sh                    prints only what fails and a summary
#   SHELLS="dash bash" tests/test-variant.sh
#   VERBOSE=1 tests/test-variant.sh          also prints the passed checks
# ============================================================================
set -u

here=$(cd "$(dirname "$0")/.." && pwd)
# no space in the name: the menu does not accept work folders with spaces (uka_path_ok)
W=$(mktemp -d "${TMPDIR:-/tmp}/uka-variant.XXXXXX")
trap 'rm -rf "$W"' EXIT INT TERM
SHELLS=${SHELLS:-"dash bash"}
VERBOSE=${VERBOSE:-}
pass=0
fail=0

t() { # t DESCRIPTION COMMAND... : the command has to succeed
  _d=$1
  shift
  if "$@" >/dev/null 2>&1; then
    pass=$((pass + 1))
    [ -z "$VERBOSE" ] || printf '  ok    %s\n' "$_d"
  else
    fail=$((fail + 1))
    printf '  FAIL  %s\n' "$_d"
  fi
}
group() { printf '%s\n' "$1"; }

# the commands the menu calls through busybox are the host's own here
mkdir -p "$W/shim"
printf '#!/bin/sh\nexec "$@"\n' >"$W/shim/busybox"
chmod +x "$W/shim/busybox"

# new_world -> empty $W/data (the device's /data), $W/home, $W/tmp
new_world() {
  rm -rf "${W:?}/data" "${W:?}/home" "${W:?}/tmp" "${W:?}/termux" "${W:?}/elsewhere"
  mkdir -p "$W/data/adb" "$W/data/local" "$W/home" "$W/tmp"
}

# mkbin DIR [LINE...] -> DIR with variant.conf holding the lines (none: no file at all)
mkbin() {
  _mb=$1
  shift
  mkdir -p "$_mb"
  cp "$here/binary/path_list.txt" "$_mb/path_list.txt"
  [ $# -gt 0 ] || return 0
  : >"$_mb/variant.conf"
  for _l in "$@"; do printf '%s\n' "$_l" >>"$_mb/variant.conf"; done
}

DEV_ID='id=uka-dev'
DEV_CMD='cmd=menu-dev'
DEV_HOME='home=/data/local/uka-dev'
DEV_STATE='state=/data/adb/uka-dev'
DEV_TMP='tmp=uka-dev'
DEV_LEGACY='legacy=no'

# init_in SHELL BIN [NAME=VALUE ...] -> runs uka_init; $W/out has KEY=value lines, $W/err the
# messages, $RC the status
init_in() {
  _sh=$1
  _bin=$2
  shift 2
  # the single quotes are meant: the variables belong to the inner shell
  # shellcheck disable=SC2016
  env -i PATH="$W/shim:$PATH" HOME="$W/home" TMPDIR="$W/tmp" UKA_DATA="$W/data" UKA_BIN="$_bin" \
    SRC="$here" pack_d=x "$@" "$_sh" -c '
    . "$SRC/binary/menu.d/00_env.sh"
    uka_init
    echo "rc=$?"
    echo "state=$UKA_STATE"
    echo "tmp=$UKA_TMP"
    echo "work=$UKA_WORK"
    echo "version=$UKA_VERSION"
    echo "id=$UKA_V_ID"
    echo "cmd=$UKA_V_CMD"
    echo "home=$UKA_V_HOME"
    echo "legacy=$UKA_V_LEGACY"
  ' </dev/null >"$W/out" 2>"$W/err"
}
got() { sed -n "s/^$1=//p" "$W/out"; }
is() { [ "$(got "$1")" = "$2" ]; }

# modir_in SHELL BIN -> prints what uka_module_dir says; $RC is its status
modir_in() {
  _sh=$1
  _bin=$2
  # shellcheck disable=SC2016
  env -i PATH="$W/shim:$PATH" HOME="$W/home" TMPDIR="$W/tmp" UKA_DATA="$W/data" UKA_BIN="$_bin" \
    SRC="$here" "$_sh" -c '
    . "$SRC/binary/menu.d/00_env.sh"
    uka_variant || exit 9
    uka_module_dir
  ' </dev/null >"$W/out" 2>"$W/err"
  RC=$?
}

empty_dir() { [ -z "$(find "$1" -mindepth 1 2>/dev/null)" ]; }
# after a start that was refused: no settings, no work folders, no temp files, no fallbacks
nothing_created() {
  empty_dir "$W/data/adb" && empty_dir "$W/data/local" && empty_dir "$W/tmp" && empty_dir "$W/home"
}

for sh in $SHELLS; do
  command -v "$sh" >/dev/null 2>&1 || {
    echo "skipping $sh (not installed)"
    continue
  }

  group "[$sh] the plain build, installed as a module (no variant.conf)"
  new_world
  M=$W/data/adb/modules/UKA
  mkbin "$M/binary"
  printf 'id=UKA\nversion=5.40\n' >"$M/module.prop"
  init_in "$sh" "$M/binary"
  t "starts" is rc 0
  t "settings in /data/adb/uka" is state "$W/data/adb/uka"
  t "temp folder is the system one, without a sub-folder" is tmp "$W/tmp"
  t "work root is /data/local/UKA" is work "$W/data/local/UKA"
  t "the version comes from the module.prop next to binary/" is version 5.40
  t "id, command and home are the plain ones" test "$(got id) $(got cmd) [$(got home)] $(got legacy)" = "UKA menu [] yes"
  t "the settings folder exists" test -d "$W/data/adb/uka"
  t "nothing of a variant is created" test ! -e "$W/data/adb/uka-dev"
  t "no sub-folder in the temp folder" empty_dir "$W/tmp"
  t "the standard work folders are created" test -d "$W/data/local/UKA/UnpackerSystem"

  group "[$sh] the build that installs next to the original (variant.conf, in its home folder)"
  new_world
  H=$W/data/local/uka-dev
  mkbin "$H/binary" "$DEV_ID" "$DEV_CMD" "$DEV_HOME" "$DEV_STATE" "$DEV_TMP" "$DEV_LEGACY"
  printf 'id=uka-dev\nversion=5.40-dev\n' >"$H/module.prop"
  init_in "$sh" "$H/binary"
  t "starts" is rc 0
  t "settings in /data/adb/uka-dev" is state "$W/data/adb/uka-dev"
  t "temp files in a folder of its own" is tmp "$W/tmp/uka-dev"
  t "that folder exists" test -d "$W/tmp/uka-dev"
  t "work root is the home folder, next to binary/" is work "$H"
  t "the version comes from the module.prop in the home folder" is version 5.40-dev
  t "id, command, home and legacy come from variant.conf" \
    test "$(got id) $(got cmd) $(got home) $(got legacy)" = "uka-dev menu-dev /data/local/uka-dev no"
  t "work folders are made in the home folder" test -d "$H/UnpackerSystem"
  t "the original's settings folder is not created" test ! -e "$W/data/adb/uka"
  t "the original's work root is not created" test ! -e "$W/data/local/UKA"
  t "path_list.txt goes to the settings folder" test -f "$W/data/adb/uka-dev/path_list.txt"
  t "nothing else in /data/local" test "$(ls "$W/data/local")" = uka-dev
  t "nothing else in /data/adb" test "$(ls "$W/data/adb")" = uka-dev

  group "[$sh] the same build run from a copy in another folder (portable)"
  new_world
  mkbin "$W/termux/binary" "$DEV_ID" "$DEV_CMD" "$DEV_HOME" "$DEV_STATE" "$DEV_TMP" "$DEV_LEGACY"
  init_in "$sh" "$W/termux/binary"
  t "starts" is rc 0
  t "it still keeps its own settings" is state "$W/data/adb/uka-dev"
  t "work folders appear next to binary/" is work "$W/termux"
  t "and the original's folders are not made" test ! -e "$W/data/adb/uka"

  group "[$sh] a variant without a home folder (inside the module)"
  new_world
  M=$W/data/adb/modules/uka-x
  mkbin "$M/binary" 'id=uka-x' 'cmd=menu-x' 'home=' 'state=/data/adb/uka-x' 'tmp=' 'legacy=yes'
  init_in "$sh" "$M/binary"
  t "starts" is rc 0
  t "own settings folder" is state "$W/data/adb/uka-x"
  t "the system temp folder" is tmp "$W/tmp"
  t "default work root of a module install" is work "$W/data/local/UKA"

  group "[$sh] where the settings go when /data/adb cannot be written"
  new_world
  rm -rf "$W/data/adb" && : >"$W/data/adb"
  H=$W/data/local/uka-dev
  mkbin "$H/binary" "$DEV_ID" "$DEV_CMD" "$DEV_HOME" "$DEV_STATE" "$DEV_TMP" "$DEV_LEGACY"
  init_in "$sh" "$H/binary"
  t "the fallback folder carries the name of the build" is state "$W/home/.uka-dev"
  new_world
  rm -rf "$W/data/adb" && : >"$W/data/adb"
  M=$W/data/local/plain
  mkbin "$M/binary"
  init_in "$sh" "$M/binary"
  t "plain build: the old fallback name" is state "$W/home/.uka"

  group "[$sh] values from the environment still win"
  new_world
  H=$W/data/local/uka-dev
  mkbin "$H/binary" "$DEV_ID" "$DEV_CMD" "$DEV_HOME" "$DEV_STATE" "$DEV_TMP" "$DEV_LEGACY"
  init_in "$sh" "$H/binary" UKA_STATE="$W/mystate" UKA_WORK="$W/mywork"
  t "UKA_STATE" is state "$W/mystate"
  t "UKA_WORK" is work "$W/mywork"
  t "so the build's own settings folder is not made" test ! -e "$W/data/adb/uka-dev"

  group "[$sh] which module folder belongs to this UKA (uka_module_dir)"
  new_world
  mkbin "$W/data/adb/modules/UKA/binary"
  modir_in "$sh" "$W/data/adb/modules/UKA/binary"
  t "plain build in modules/: that module" test "$RC" = 0 -a "$(cat "$W/out")" = "$W/data/adb/modules/UKA"
  mkbin "$W/data/adb/modules_update/UKA/binary"
  modir_in "$sh" "$W/data/adb/modules_update/UKA/binary"
  t "plain build in modules_update/ (before the reboot): that module" \
    test "$RC" = 0 -a "$(cat "$W/out")" = "$W/data/adb/modules_update/UKA"
  mkbin "$W/elsewhere/binary"
  modir_in "$sh" "$W/elsewhere/binary"
  t "plain build run from a plain folder: not installed" test "$RC" = 1
  H=$W/data/local/uka-dev
  mkbin "$H/binary" "$DEV_ID" "$DEV_CMD" "$DEV_HOME" "$DEV_STATE" "$DEV_TMP" "$DEV_LEGACY"
  modir_in "$sh" "$H/binary"
  t "home build, module folder missing: not installed" test "$RC" = 1
  mkdir -p "$W/data/adb/modules_update/uka-dev"
  modir_in "$sh" "$H/binary"
  t "home build, only modules_update/uka-dev there (before the reboot)" \
    test "$RC" = 0 -a "$(cat "$W/out")" = "$W/data/adb/modules_update/uka-dev"
  mkdir -p "$W/data/adb/modules/uka-dev"
  modir_in "$sh" "$H/binary"
  t "home build, modules/uka-dev there: that one is preferred" \
    test "$RC" = 0 -a "$(cat "$W/out")" = "$W/data/adb/modules/uka-dev"
  mkbin "$W/termux/binary" "$DEV_ID" "$DEV_CMD" "$DEV_HOME" "$DEV_STATE" "$DEV_TMP" "$DEV_LEGACY"
  modir_in "$sh" "$W/termux/binary"
  t "a copy of the home build elsewhere is not the installed one" test "$RC" = 1
  mkdir -p "$W/data/adb/modules/UKA"
  modir_in "$sh" "$H/binary"
  t "the module of the original (UKA) is never taken for it" \
    test "$RC" = 0 -a "$(cat "$W/out")" = "$W/data/adb/modules/uka-dev"

  group "[$sh] lines that are fine"
  new_world
  mkbin "$W/elsewhere/binary" '# a comment' '' "$DEV_ID" "$DEV_CMD" "$DEV_HOME" "$DEV_STATE" "$DEV_TMP" "$DEV_LEGACY"
  printf 'legacy=yes' >>"$W/elsewhere/binary/variant.conf" # the last line has no newline
  init_in "$sh" "$W/elsewhere/binary"
  t "comments, blank lines and a last line without newline" is rc 0
  t "the last value wins" is legacy yes
  t "id" is id uka-dev
  new_world
  mkbin "$W/elsewhere/binary" "$DEV_ID" "$DEV_CMD" 'home=' "$DEV_STATE" 'tmp='
  init_in "$sh" "$W/elsewhere/binary"
  t "empty home and tmp are fine" is rc 0
  t "and mean none" test "[$(got home)] [$(got tmp)]" = "[] [$W/tmp]"

  group "[$sh] lines that stop the menu, and nothing is created then"
  for bad in 'state=/data/adb' 'state=/data/adb/modules' 'state=/data/adb/uka/x' 'state=/sdcard/uka' \
    'state=/data/adb/uka dev' 'state=/data/adb/uka/..' 'state=uka-dev' 'state=' \
    'home=/data/local' 'home=/data/local/uka-dev/../x' 'home=/data/local/uka dev' 'home=/data/local/binary' \
    'home=/' 'home=/data/adb/uka-dev/binary' 'cmd=menu dev' 'cmd=/bin/menu' 'cmd=1menu' 'cmd=' \
    'cmd=menu;reboot' 'id=' 'id=a/b' 'tmp=../x' 'tmp=a b' 'tmp=/x' 'legacy=maybe' 'legacy=' \
    'foo=bar' 'nonsense' ' id=uka-dev' '   '; do
    new_world
    mkbin "$W/elsewhere/binary" "$DEV_ID" "$DEV_CMD" "$bad"
    init_in "$sh" "$W/elsewhere/binary"
    t "'$bad' is refused" is rc 1
    t "'$bad': the message names the line" grep -qF "bad line in $W/elsewhere/binary/variant.conf: $bad" "$W/err"
    t "'$bad': nothing is created" nothing_created
  done
  new_world
  mkbin "$W/elsewhere/binary" "$DEV_ID" "$DEV_CMD"
  printf '%s\r\n' "$DEV_STATE" >>"$W/elsewhere/binary/variant.conf"
  init_in "$sh" "$W/elsewhere/binary"
  t "a Windows line end (CR) is refused" is rc 1
  new_world
  mkbin "$W/elsewhere/binary" "$DEV_ID" "$DEV_CMD" "$DEV_STATE" 'state=/data/adb/uka*'
  init_in "$sh" "$W/elsewhere/binary"
  t "a glob character is refused" is rc 1
  modir_in "$sh" "$W/elsewhere/binary"
  t "uka_module_dir does not run on a bad variant" test "$RC" = 9
done

printf '\n%s passed, %s failed\n' "$pass" "$fail"
[ "$fail" = 0 ]
