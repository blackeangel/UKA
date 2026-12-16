# ============================================================================
# tests/linux/env.sh - source it from bash. Runs the real UKA menu (binary/menu and menu.d/*.sh)
# on a PC with x86_64 builds of the tools, so that a flow can be run end to end: unpack an image,
# build it again, look at the result with tools that are not UKA's.
#
#   UKA_LX_TOOLS   folder with x86_64 builds of the tools UKA calls, under the names binary/ uses
#                  (README.md lists them and says where each one comes from)             [required]
#   UKA_LX_WORK    scratch folder: the mirror of binary/, the work folders, the logs
#                  (a few hundred MB for the images)               [default $TMPDIR/uka-linux]
#   UKA_LX_PYROOT  a folder with usr/bin/python3.11 (and ubi_reader for the UBIFS flow)      [default: a
#                  folder made from the python3 of this machine]
#
# The scripts of UKA start with #!/system/bin/sh and the menu is written for mksh (select, let).
# On a PC:  sudo mkdir -p /system/bin && sudo ln -sf "$(command -v mksh)" /system/bin/sh
#
# Nothing here changes the repository: the scripts are copied to $UKA_LX_WORK/binary, the ELF
# files of the repository (aarch64) are left out and $UKA_LX_TOOLS is copied over them.
# ============================================================================

LX_HERE=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
LX_REPO=$(cd "$LX_HERE/../.." && pwd)
: "${UKA_LX_WORK:=${TMPDIR:-/tmp}/uka-linux}"
LX_BIN=$UKA_LX_WORK/binary
export LX_HERE LX_REPO LX_BIN UKA_LX_WORK

lx_strip_ansi() { sed 's/\x1b\[[0-9;]*[a-zA-Z]//g'; }
lx_indent() { sed 's/^/        /'; }

# lx_check TOOL...   all of them must be in $UKA_LX_TOOLS (or on the PATH for the host tools below)
lx_check() {
  local t bad=0
  [ -d "${UKA_LX_TOOLS:-}" ] || { echo "UKA_LX_TOOLS must be a folder with the x86_64 tools" >&2; return 2; }
  [ -x /system/bin/sh ] || { echo "/system/bin/sh is missing (a link to mksh, see tests/linux/env.sh)" >&2; bad=1; }
  for t in "$@"; do
    [ -x "$UKA_LX_TOOLS/$t" ] || { echo "missing in UKA_LX_TOOLS: $t" >&2; bad=1; }
  done
  for t in python3 debugfs timeout; do
    command -v "$t" > /dev/null 2>&1 || { echo "missing on the host: $t" >&2; bad=1; }
  done
  return $bad
}

# lx_sync   rebuilds $UKA_LX_WORK/binary from the repository and $UKA_LX_TOOLS
lx_sync() {
  local n p
  mkdir -p "$LX_BIN"
  find "$LX_BIN" -mindepth 1 -maxdepth 1 -exec rm -rf {} +
  for p in "$LX_REPO"/binary/* "$LX_REPO"/binary/.[!.]*; do
    [ -e "$p" ] || [ -L "$p" ] || continue
    n=${p##*/}
    # the tools in the repository are aarch64 ELF files: not for this machine
    if [ -f "$p" ] && [ ! -L "$p" ] && [ "$(head -c4 "$p" | od -An -c | tr -d ' ')" = '177ELF' ]; then
      continue
    fi
    cp -a "$p" "$LX_BIN/$n"
  done
  for p in "$UKA_LX_TOOLS"/*; do
    [ -e "$p" ] || continue
    cp -aL "$p" "$LX_BIN/${p##*/}"
  done
  # the installer unpacks payload/pyroot.tar.xz to binary/pyroot; binary/python31 starts
  # pyroot/usr/bin/python3.11. Without UKA_LX_PYROOT the python3 of this machine is used under that
  # name: enough for unpacking ext4 (bin_system/imgextractor1.py); the UBIFS flow needs ubi_reader
  if [ -z "${UKA_LX_PYROOT:-}" ]; then
    mkdir -p "$UKA_LX_WORK/pyroot/usr/bin"
    ln -sf "$(command -v python3)" "$UKA_LX_WORK/pyroot/usr/bin/python3.11"
    UKA_LX_PYROOT=$UKA_LX_WORK/pyroot
  fi
  ln -sfn "$UKA_LX_PYROOT" "$LX_BIN/pyroot"
}

# lx_fresh NAME IMAGE [NAME_IN_FOLDER] [SUBFOLDER]
#   a new work folder $UKA_LX_WORK/w_NAME with IMAGE in UnpackerSystem (or SUBFOLDER)
lx_fresh() {
  local n=$1 img=$2 dn=${3:-$(basename "$2")} sub=${4:-UnpackerSystem}
  rm -rf "${UKA_LX_WORK:?}/w_$n"
  mkdir -p "$UKA_LX_WORK/w_$n/$sub"
  cp "$img" "$UKA_LX_WORK/w_$n/$sub/$dn"
}

# lx_menu NAME 'INPUT' [SECONDS]
#   runs the menu in the work folder w_NAME and answers its questions from INPUT (printf %b, so
#   \n is Enter). The menu ends when the input ends. Log: log_NAME.txt (log_NAME.raw has the colours)
lx_menu() {
  local n=$1 inp=$2 log=$UKA_LX_WORK/log_$1
  mkdir -p "$UKA_LX_WORK/in" "$UKA_LX_WORK/tmp" "$UKA_LX_WORK/w_$n"
  printf '%b' "$inp" > "$UKA_LX_WORK/in/$n.in"
  (
    cd / || exit 1
    export UKA_WORK=$UKA_LX_WORK/w_$n TMPDIR=$UKA_LX_WORK/tmp TERM=dumb LANG=C.UTF-8
    timeout "${3:-300}" "$LX_BIN/menu" < "$UKA_LX_WORK/in/$n.in" > "$log.raw" 2>&1
    echo "menu exit code: $?" >> "$log.raw"
  )
  lx_strip_ansi < "$log.raw" > "$log.txt"
  tail -1 "$log.txt"
}

# lx_msgs NAME [N]   the "....." lines of the log and everything that looks like an error
lx_msgs() {
  grep -nE '^\.\.\.|[Ee]rror|[Ff]ail|not found|No such|cannot|denied|Permission|unexpected|syntax|bad substitution' \
    "$UKA_LX_WORK/log_$1.txt" |
    grep -vE 'Searching for images|Choose a file|Choose the folder|Press "Enter"|Enter 0 to choose' | head -"${2:-40}"
}

# lx_raw IMAGE OUT   a raw copy of a sparse image (the file itself if it is raw already)
lx_raw() {
  if [ "$(head -c4 "$1" | od -An -tx1 | tr -d ' ')" = "3aff26ed" ]; then
    "$UKA_LX_TOOLS/simg2img" "$1" "$2"
  else
    cp "$1" "$2"
  fi
}

# lx_sig_cmp REF GOT   the trees must be the same except for mode and link count (debugfs rdump
#                      and extract.erofs do not bring every mode bit back; the modes are
#                      compared through fs_config where the flow needs it)
lx_sig_cmp() {
  diff <(sed -E 's/ nlink=[0-9]+//; s/ mode=[0-7]+//' "$1") <(sed -E 's/ nlink=[0-9]+//; s/ mode=[0-7]+//' "$2")
}

# lx_chk_ext4 IMAGE REF_SIG
#   e2fsck and debugfs (not UKA's) look at the image; the tree in it must be the one of REF_SIG
#   (made by treesig.py). Prints a summary, returns 1 if something is wrong.
lx_chk_ext4() {
  local img=$1 ref=$2 t raw issues rc=0
  [ -s "$img" ] || { echo "no image: $img"; return 1; }
  t=$(mktemp -d "$UKA_LX_WORK/.chk.XXXXXX")
  raw=$t/raw.img
  lx_raw "$img" "$raw" || { echo "simg2img failed"; rm -rf "$t"; return 1; }
  echo "size=$(stat -c %s "$raw") $("$UKA_LX_TOOLS/tune2fs" -l "$raw" 2> /dev/null | awk -F: '/Filesystem UUID/ {gsub(/ /,"",$2); print "uuid="$2}')"
  # "Padding at end of inode bitmap is not set" is what e2fsck of AOSP says about the images of
  # make_ext4fs and e2fsdroid
  issues=$("$UKA_LX_TOOLS/e2fsck" -fn "$raw" 2>&1 |
    grep -vE '^e2fsck |^Pass |Padding at end of inode bitmap|^$|WARNING: Filesystem still has errors|: [0-9]+/[0-9]+ files ' | head -5)
  [ -z "$issues" ] || { echo "e2fsck:"; echo "$issues"; rc=1; }
  mkdir "$t/tree"
  debugfs -R "rdump / $t/tree" "$raw" > /dev/null 2>&1
  rm -rf "$t/tree/lost+found"
  python3 -I "$LX_HERE/treesig.py" "$t/tree" > "$t/got.sig"
  if lx_sig_cmp "$ref" "$t/got.sig" > "$t/d.txt"; then
    echo "tree: identical to the reference ($(wc -l < "$t/got.sig") entries)"
  else
    echo "tree: DIFFERS"; head -8 "$t/d.txt"; rc=1
  fi
  rm -rf "$t"
  return $rc
}

# lx_chk_erofs IMAGE REF_SIG
#   dump.erofs and extract.erofs look at the image; the tree must be the one of REF_SIG
lx_chk_erofs() {
  local img=$1 ref=$2 t raw d rc=0
  [ -s "$img" ] || { echo "no image: $img"; return 1; }
  t=$(mktemp -d "$UKA_LX_WORK/.chk.XXXXXX")
  raw=$t/raw.img
  lx_raw "$img" "$raw" || { echo "simg2img failed"; rm -rf "$t"; return 1; }
  "$UKA_LX_TOOLS/dump.erofs" -s "$raw" 2>&1 |
    grep -E 'UUID|compr_algs|incompatible|compatible features|inode count' | sed 's/  */ /g'
  mkdir "$t/x"
  ( cd "$t/x" && "$UKA_LX_TOOLS/extract.erofs" -x -f -s -i "$raw" -o . > /dev/null 2>&1 )
  d=$(find "$t/x" -mindepth 1 -maxdepth 1 -type d ! -name config | head -1)
  python3 -I "$LX_HERE/treesig.py" "$d" | grep -v ' lost+found' > "$t/got.sig"
  grep -v ' lost+found' "$ref" > "$t/ref.sig"
  if lx_sig_cmp "$t/ref.sig" "$t/got.sig" > "$t/d.txt"; then
    echo "tree: identical to the reference ($(wc -l < "$t/got.sig") entries)"
  else
    echo "tree: DIFFERS"; head -8 "$t/d.txt"; rc=1
  fi
  rm -rf "$t"
  return $rc
}

# the small test framework of the flow scripts
lx_pass=0
lx_fail=0
lx_ok() { # NAME CONDITION-RESULT(0 = good)
  if [ "$2" -eq 0 ]; then
    lx_pass=$((lx_pass + 1)); echo "PASS  $1"
  else
    lx_fail=$((lx_fail + 1)); echo "FAIL  $1"
  fi
}
lx_summary() { echo; echo "$1: $lx_pass passed, $lx_fail failed"; [ "$lx_fail" -eq 0 ]; }
