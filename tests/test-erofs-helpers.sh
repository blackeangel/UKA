#!/bin/sh
# ============================================================================
# tests/test-erofs-helpers.sh - the helpers of binary/unpack_img_erofs that repair what
# extract.erofs reports
#
#   erofs_fix_special_bits  setuid / setgid / sticky bits back into fs_config. erofs-tools
#                           writes the low nine bits of the mode there, so a 4755 file came
#                           back from a repack as 0755.
#
# The functions are cut out of the script (it does a lot when it is sourced), the tools they
# call are the ones of the machine: `busybox X` runs X, dump.erofs is a stub that prints what
# a test case says. Needs find with -perm /mode, stat -c and awk (GNU or busybox).
# ============================================================================
set -u
here=$(cd "$(dirname "$0")/.." && pwd)
script=$here/binary/unpack_img_erofs
tmp=$(mktemp -d "${TMPDIR:-/tmp}/uka-erofs-test.XXXXXX") || exit 1
trap 'rm -rf "$tmp"' EXIT HUP INT TERM

eval "$(sed -n '/^ erofs_to_uka_config()/,/^ gg()/p' "$script" | sed '$d')"
command -v erofs_fix_special_bits >/dev/null 2>&1 || type erofs_fix_special_bits >/dev/null 2>&1 || {
  echo "FAIL  erofs_fix_special_bits is not in $script"
  exit 1
}

# `busybox X ...` runs X of this machine (find -exec needs a program, not a shell function);
# dump.erofs is a stub that prints $tmp/dump.out
mkdir "$tmp/bin"
cat > "$tmp/bin/busybox" <<'WRAPPER'
#!/bin/sh
cmd=$1
shift
exec "$cmd" "$@"
WRAPPER
chmod +x "$tmp/bin/busybox"
cat > "$tmp/bin/dump.erofs" <<STUB
#!/bin/sh
cat "$tmp/dump.out" 2>/dev/null
STUB
chmod +x "$tmp/bin/dump.erofs"
PATH=$tmp/bin:$PATH

pass=0
fail=0
check() { # NAME GOT WANT
  if [ "$2" = "$3" ]; then
    pass=$((pass + 1))
  else
    fail=$((fail + 1))
    printf 'FAIL  %s\n   got:    %s\n   wanted: %s\n' "$1" "$2" "$3"
  fi
}

# --- erofs_fix_special_bits -------------------------------------------------
work=$tmp/work
mkdir -p "$work/system/etc" "$work/system/bin" "$work/system/tmp"
: > "$work/system/etc/su"
: > "$work/system/bin/sgid"
: > "$work/system/etc/plain"
: > "$work/system/etc/a b"
chmod 4755 "$work/system/etc/su"
chmod 2755 "$work/system/bin/sgid"
chmod 644 "$work/system/etc/plain"
chmod 4755 "$work/system/etc/a b"
chmod 1777 "$work/system/tmp"
cat > "$work/fs_config" <<'CONFIG'
/ 0 0 0755
system/etc 0 0 0755
system/etc/su 0 0 0755
system/bin 0 0 0755
system/bin/sgid 0 2000 0755 capabilities=0x0
system/tmp 0 0 0777
system/etc/plain 0 0 0644
system/etc/a b 0 0 0755
CONFIG
(cd "$work" && erofs_fix_special_bits system fs_config)
got=$(cat "$work/fs_config")
want='/ 0 0 0755
system/etc 0 0 0755
system/etc/su 0 0 4755
system/bin 0 0 0755
system/bin/sgid 0 2000 2755 capabilities=0x0
system/tmp 0 0 1777
system/etc/plain 0 0 0644
system/etc/a b 0 0 0755'
check "special bits: setuid, setgid with capabilities, sticky; a path with a space stays" "$got" "$want"
(cd "$work" && erofs_fix_special_bits system fs_config)
check "special bits: a second run changes nothing" "$(cat "$work/fs_config")" "$want"
left=0
[ -e "$work/fs_config.modes" ] && left=1
[ -e "$work/fs_config.fix" ] && left=1
check "special bits: no helper files are left" "$left" "0"

# a folder without such bits does not touch the file
mkdir -p "$tmp/w2/system"
printf '/ 0 0 0755\nsystem/x 0 0 0644\n' > "$tmp/w2/fs_config"
cp "$tmp/w2/fs_config" "$tmp/w2/fs_config.before"
: > "$tmp/w2/system/x"
(cd "$tmp/w2" && erofs_fix_special_bits system fs_config)
cmp -s "$tmp/w2/fs_config" "$tmp/w2/fs_config.before"
check "special bits: nothing to do, nothing changed" "$?" "0"

# root directory with the sticky bit
mkdir -p "$tmp/w3/system"
chmod 1755 "$tmp/w3/system"
printf '/ 0 0 0755\n' > "$tmp/w3/fs_config"
(cd "$tmp/w3" && erofs_fix_special_bits system fs_config)
check "special bits: the root entry" "$(cat "$tmp/w3/fs_config")" "/ 0 0 1755"

echo
echo "$pass checks passed, $fail failed"
[ "$fail" -eq 0 ]
