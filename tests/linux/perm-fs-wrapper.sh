#!/bin/bash
# tests/linux/perm-fs-wrapper.sh - binary/perm_fs, the "checking fs_config" step that pack_img,
# pack_img_raw, pack_img_e2fsdroid and pack_img_erofs source before they build an image.
#
# The wrapper runs `bin_utils perm_fs` (the C++26 port of perm-fs in blackeangel/utils) and falls
# back to the old Go tool perm-fs.android when bin_utils does not have the function (an older
# build answers "Wrong function name is specified!"). This script sources the real wrapper under
# the shells it has (the real shell of the menu, mksh, is /system/bin/sh) and checks:
#   - with stubs (always): the probe `perm_fs --license` decides which tool runs; the tool gets the
#     folder and the fs_config path; the fs_config of the e2fsdroid build is config_e2fs=1; the probe
#     runs once per session; a failing tool makes the wrapper return 1 and leaves the screen alone
#     (no second `clear`); a path with a space in UKA_BIN works;
#   - with the real bin_utils of UKA_LX_TOOLS (when it has perm_fs): the fs_config is rewritten the
#     way perm-fs does it, the log and the cache are written, a second run changes nothing, the
#     e2fsdroid config is the one that changes;
#   - with the real perm-fs.android of UKA_LX_TOOLS behind an old bin_utils: the same fs_config.
#
# Needs: bash, /system/bin/sh = mksh (as for the other scripts); the cases with real tools also need
# $UKA_LX_TOOLS with x86_64 builds. No root, no chroot. The scratch folder is in $UKA_LX_WORK; the
# repository is not touched. Exit 77: cannot run here.

set -u
HERE=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
REPO=$(cd "$HERE/../.." && pwd)
: "${UKA_LX_WORK:=${TMPDIR:-/tmp}/uka-linux}"
lx_pass=0
lx_fail=0
lx_ok() { if [ "$2" -eq 0 ]; then lx_pass=$((lx_pass + 1)); echo "PASS  $1"; else lx_fail=$((lx_fail + 1)); echo "FAIL  $1"; fi; }
skip() { echo "SKIP: $*" >&2; exit 77; }

WRAPPER=$REPO/binary/perm_fs
[ -f "$WRAPPER" ] || skip "binary/perm_fs is missing"
[ -x /system/bin/sh ] || skip "/system/bin/sh (mksh) is missing, see tests/linux/env.sh"

SHELLS=(/system/bin/sh)
for s in bash dash; do
  p=$(command -v "$s" 2> /dev/null) && [ "$p" != /system/bin/sh ] && SHELLS+=("$p")
done

W=$UKA_LX_WORK/perm-fs-wrapper
rm -rf "${W:?}"
mkdir -p "$W/stubs-new" "$W/stubs-old" "$W/UKA BIN"

# --- stubs: every call is written to $STUB_LOG --------------------------------------------------
cat > "$W/stubs-new/bin_utils" << 'EOF'
#!/bin/sh
echo "bin_utils $*" >> "$STUB_LOG"
if [ "$1" = perm_fs ]; then
  [ "$2" = --license ] && exit 0
  exit "${STUB_RC:-0}"
fi
echo "Wrong function name is specified!" >&2
exit 1
EOF
cat > "$W/stubs-old/bin_utils" << 'EOF'
#!/bin/sh
echo "bin_utils $*" >> "$STUB_LOG"
echo "Wrong function name is specified!" >&2
exit 1
EOF
cat > "$W/stubs-new/perm-fs.android" << 'EOF'
#!/bin/sh
echo "perm-fs.android $*" >> "$STUB_LOG"
exit "${STUB_RC:-0}"
EOF
cp "$W/stubs-new/perm-fs.android" "$W/stubs-old/perm-fs.android"
cp "$W/stubs-new/bin_utils" "$W/UKA BIN/bin_utils"
cp "$W/stubs-new/perm-fs.android" "$W/UKA BIN/perm-fs.android"
chmod 755 "$W"/stubs-new/* "$W"/stubs-old/* "$W/UKA BIN"/*

# run_wrapper SHELL UKA_BIN N: sources the wrapper N times in one shell session, the way the menu
# does it (pack_d and the lang string are set by the caller, clear is a marker, not a screen wipe).
# Prints the return value of every run and what is left of config_e2fs.
run_wrapper() {
  local sh=$1 ukabin=$2 n=${3:-1}
  UKA_BIN=$ukabin PATH="$ukabin:$PATH" WRAPPER=$WRAPPER N=$n \
    M_perm_checking='checking %s' "$sh" -c '
      clear() { echo clear >> "$STUB_LOG"; }
      i=0
      while [ "$i" -lt "$N" ]; do
        . "$WRAPPER"
        echo "rc=$?"
        i=$((i + 1))
      done
      echo "config_e2fs=${config_e2fs-UNSET}"
    '
}

# ---------------------------------------------------------------------------------------------
# 1. stubs, in every shell
# ---------------------------------------------------------------------------------------------
for sh in "${SHELLS[@]}"; do
  n=${sh##*/}; [ "$sh" = /system/bin/sh ] && n=mksh
  export STUB_LOG=$W/calls.log pack_d=system
  unset config_e2fs STUB_RC

  # a new bin_utils: it does the work, perm-fs.android is not called
  : > "$STUB_LOG"
  out=$(run_wrapper "$sh" "$W/stubs-new" 1)
  [ "$(grep -c '^rc=' <<< "$out")" = 1 ] && grep -q '^rc=0$' <<< "$out"
  lx_ok "[$n] new bin_utils: the wrapper returns 0" $?
  grep -q '^bin_utils perm_fs system config/system/system_fs_config$' "$STUB_LOG"
  lx_ok "[$n] new bin_utils: perm_fs gets the folder and config/<name>/<name>_fs_config" $?
  ! grep -q '^perm-fs.android' "$STUB_LOG"
  lx_ok "[$n] new bin_utils: the old tool is not called" $?
  grep -q 'checking system' <<< "$out"
  lx_ok "[$n] the message M_perm_checking is printed with the folder name" $?
  grep -q '^config_e2fs=UNSET$' <<< "$out"
  lx_ok "[$n] config_e2fs is unset afterwards" $?
  [ "$(grep -c '^clear$' "$STUB_LOG")" = 2 ]
  lx_ok "[$n] the screen is cleared before and after" $?

  # config_e2fs=1: the fs_config of the e2fsdroid build
  : > "$STUB_LOG"
  out=$(config_e2fs=1 run_wrapper "$sh" "$W/stubs-new" 1)
  grep -q '^bin_utils perm_fs system config/system/system_fs_config_e2fsdroid$' "$STUB_LOG"
  lx_ok "[$n] config_e2fs=1: the _fs_config_e2fsdroid file is the one that is checked" $?
  grep -q '^config_e2fs=UNSET$' <<< "$out"
  lx_ok "[$n] config_e2fs=1: and it is unset afterwards" $?

  # an old bin_utils: the probe fails, perm-fs.android gets the same arguments
  : > "$STUB_LOG"
  out=$(run_wrapper "$sh" "$W/stubs-old" 1)
  grep -q '^rc=0$' <<< "$out"
  lx_ok "[$n] old bin_utils: the wrapper returns 0" $?
  grep -q '^perm-fs.android system config/system/system_fs_config$' "$STUB_LOG"
  lx_ok "[$n] old bin_utils: perm-fs.android gets the folder and the fs_config" $?
  ! grep -q '^bin_utils perm_fs system' "$STUB_LOG"
  lx_ok "[$n] old bin_utils: perm_fs of bin_utils is not run on the real job" $?

  # the probe runs once in a session, the job every time
  : > "$STUB_LOG"
  out=$(run_wrapper "$sh" "$W/stubs-new" 3)
  [ "$(grep -c '^bin_utils perm_fs --license$' "$STUB_LOG")" = 1 ] &&
    [ "$(grep -c '^bin_utils perm_fs system ' "$STUB_LOG")" = 3 ] &&
    [ "$(grep -c '^rc=0$' <<< "$out")" = 3 ]
  lx_ok "[$n] three runs in one session: one probe, three jobs" $?
  : > "$STUB_LOG"
  out=$(run_wrapper "$sh" "$W/stubs-old" 3)
  [ "$(grep -c '^bin_utils' "$STUB_LOG")" = 1 ] && [ "$(grep -c '^perm-fs.android system ' "$STUB_LOG")" = 3 ]
  lx_ok "[$n] old bin_utils, three runs: still one probe, three jobs of the old tool" $?

  # failures: the return value is 1, the screen is not cleared again (the message stays readable)
  : > "$STUB_LOG"
  out=$(STUB_RC=3 run_wrapper "$sh" "$W/stubs-new" 1)
  grep -q '^rc=1$' <<< "$out" && [ "$(grep -c '^clear$' "$STUB_LOG")" = 1 ]
  lx_ok "[$n] new bin_utils fails: the wrapper returns 1 and does not clear the screen" $?
  : > "$STUB_LOG"
  out=$(STUB_RC=3 run_wrapper "$sh" "$W/stubs-old" 1)
  grep -q '^rc=1$' <<< "$out" && [ "$(grep -c '^clear$' "$STUB_LOG")" = 1 ]
  lx_ok "[$n] the old tool fails: the wrapper returns 1 and does not clear the screen" $?

  # UKA_BIN with a space in it
  : > "$STUB_LOG"
  out=$(run_wrapper "$sh" "$W/UKA BIN" 1)
  grep -q '^rc=0$' <<< "$out" && grep -q '^bin_utils perm_fs system config/system/system_fs_config$' "$STUB_LOG"
  lx_ok "[$n] UKA_BIN with a space in the path" $?

  # no bin_utils at all: the old tool takes over (the probe fails with "not found")
  mkdir -p "$W/stubs-none"
  cp "$W/stubs-new/perm-fs.android" "$W/stubs-none/"
  : > "$STUB_LOG"
  out=$(run_wrapper "$sh" "$W/stubs-none" 1)
  grep -q '^rc=0$' <<< "$out" && grep -q '^perm-fs.android system config/system/system_fs_config$' "$STUB_LOG"
  lx_ok "[$n] no bin_utils in UKA_BIN: perm-fs.android runs" $?
done

# ---------------------------------------------------------------------------------------------
# 2. the real tools of UKA_LX_TOOLS
# ---------------------------------------------------------------------------------------------
# The tree and what perm-fs makes of it (the same case as tests/perm_fs/smoke.sh in blackeangel/utils;
# a folder without sub-folders, system/bin, takes over the defaults of its parent, as in the original).
make_tree() {   # DIR
  mkdir -p "$1"/system/app "$1"/system/bin "$1"/system/etc "$1"/config/system
  : > "$1"/system/app/Calc.apk
  : > "$1"/system/app/Clock.apk
  : > "$1"/system/app/New.apk
  : > "$1"/system/bin/sh
  : > "$1"/system/bin/toybox
  : > "$1"/system/etc/hosts
  cat > "$1"/config/system/system_fs_config << 'CFG'
/ 0 0 0755
system/app 0 0 0755
system/app/Calc.apk 0 0 0644
system/app/Clock.apk 0 0 0644
system/app/Gone.apk 0 0 0644
system/bin 0 2000 0755
system/bin/sh 0 2000 0755
CFG
  cp "$1"/config/system/system_fs_config "$1"/config/system/system_fs_config_e2fsdroid
}
cat > "$W/expected.cfg" << 'EOF'
/ 0 0 0755
system/app 0 0 0755
system/app/Calc.apk 0 0 0644
system/app/Clock.apk 0 0 0644
system/app/New.apk 0 0 0644
system/bin 0 2000 0755
system/bin/sh 0 2000 0755
system/bin/toybox 0 0 0644
system/etc 0 0 0755
system/etc/hosts 0 0 0644
EOF
cat > "$W/expected.log" << 'EOF'
"system/app/Gone.apk": removed from config
"system/app/New.apk": added to config with permissions 0-0-0644
"system/bin/toybox": added to config with permissions 0-0-0644
"system/etc": added to config with permissions 0-0-0755
"system/etc/hosts": added to config with permissions 0-0-0644
EOF
untime() { sed 's/^[0-9][0-9]:[0-9][0-9]:[0-9][0-9] //' "$1" | tr -d '\r'; }

REAL_NEW=
REAL_OLD=
if [ -d "${UKA_LX_TOOLS:-}" ]; then
  if [ -x "$UKA_LX_TOOLS/bin_utils" ]; then
    if "$UKA_LX_TOOLS/bin_utils" perm_fs --license > /dev/null 2>&1; then
      REAL_NEW=$UKA_LX_TOOLS
    else
      echo "SKIP  real bin_utils: the one in UKA_LX_TOOLS has no perm_fs (an old build)"
    fi
  fi
  [ -x "$UKA_LX_TOOLS/perm-fs.android" ] || echo "SKIP  real perm-fs.android: not in UKA_LX_TOOLS"
else
  echo "SKIP  real tools: UKA_LX_TOOLS is not a folder"
fi

if [ -n "$REAL_NEW" ]; then
  for sh in "${SHELLS[@]}"; do
    n=${sh##*/}; [ "$sh" = /system/bin/sh ] && n=mksh
    D=$W/real-$n
    make_tree "$D"
    # the wrapper works with relative paths, in the folder of the project
    export STUB_LOG=$W/real-calls.log pack_d=system
    : > "$STUB_LOG"
    out=$(cd "$D" && run_wrapper "$sh" "$REAL_NEW" 1)
    grep -q '^rc=0$' <<< "$out"
    lx_ok "[$n] real bin_utils: the wrapper returns 0" $?
    cmp -s "$D/config/system/system_fs_config" "$W/expected.cfg"
    lx_ok "[$n] real bin_utils: fs_config is rewritten the way perm-fs does it" $?
    cmp -s <(untime "$D/config/system/system_perm-fs.log") "$W/expected.log"
    lx_ok "[$n] real bin_utils: the log lists what was removed and added" $?
    [ -s "$D/config/system/system_perm-fs.cache" ]
    lx_ok "[$n] real bin_utils: the cache of the defaults is written" $?
    grep -q 'Gone.apk' "$D/config/system/system_fs_config_e2fsdroid"
    lx_ok "[$n] real bin_utils: the e2fsdroid config is left alone by the normal run" $?

    # second run: nothing to do
    : > "$D/config/system/system_perm-fs.log"
    before=$(cat "$D/config/system/system_fs_config")
    out=$(cd "$D" && run_wrapper "$sh" "$REAL_NEW" 1)
    [ "$before" = "$(cat "$D/config/system/system_fs_config")" ] && [ ! -s "$D/config/system/system_perm-fs.log" ] &&
      grep -q '^rc=0$' <<< "$out"
    lx_ok "[$n] real bin_utils: the second run (cache) changes nothing and logs nothing" $?

    # config_e2fs=1: the e2fsdroid config is the one that is rewritten
    out=$(cd "$D" && config_e2fs=1 run_wrapper "$sh" "$REAL_NEW" 1)
    cmp -s "$D/config/system/system_fs_config_e2fsdroid" "$W/expected.cfg" && grep -q '^rc=0$' <<< "$out"
    lx_ok "[$n] real bin_utils, config_e2fs=1: system_fs_config_e2fsdroid is rewritten" $?

    # a missing config: exit code 1 reaches the caller (pack_img stops there)
    mkdir -p "$D/empty/system"
    out=$(cd "$D/empty" && run_wrapper "$sh" "$REAL_NEW" 1 2> /dev/null)
    grep -q '^rc=1$' <<< "$out"
    lx_ok "[$n] real bin_utils: a missing fs_config makes the wrapper return 1" $?
  done

  # an old bin_utils (stub) in front of the real Go tool: the same result
  if [ -x "$UKA_LX_TOOLS/perm-fs.android" ]; then
    mkdir -p "$W/old-real"
    cp "$W/stubs-old/bin_utils" "$W/old-real/bin_utils"
    cp "$UKA_LX_TOOLS/perm-fs.android" "$W/old-real/perm-fs.android"
    D=$W/real-old
    make_tree "$D"
    export STUB_LOG=$W/old-calls.log pack_d=system
    : > "$STUB_LOG"
    out=$(cd "$D" && run_wrapper /system/bin/sh "$W/old-real" 1)
    grep -q '^rc=0$' <<< "$out" && cmp -s "$D/config/system/system_fs_config" "$W/expected.cfg"
    lx_ok "[mksh] old bin_utils + the real perm-fs.android: fs_config is the same as with perm_fs" $?
  fi
fi

echo
echo "perm-fs-wrapper: $lx_pass passed, $lx_fail failed"
[ "$lx_fail" -eq 0 ]
