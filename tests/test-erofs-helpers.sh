#!/bin/sh
# ============================================================================
# tests/test-erofs-helpers.sh - the helpers of binary/unpack_img_erofs that repair what
# extract.erofs reports
#
#   erofs_fix_special_bits  setuid / setgid / sticky bits back into fs_config. erofs-tools
#                           writes the low nine bits of the mode there, so a 4755 file came
#                           back from a repack as 0755.
#   erofs_pack_options      the mkfs.erofs options of the repack command. An image that is not
#                           compressed must not get -z / -C (extract.erofs prints -zlz4hc for
#                           it as the "historical default"); the xattr name filter is switched
#                           off again for an image that was made without it.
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

# --- erofs_pack_options -----------------------------------------------------
opts() { # "options on the line"
  printf 'Filesystem created:    Thu Jan  1 00:00:00 2009\nmkfs.erofs options:    %s --fs-config-file=./config/system_fs_config --file-contexts=./config/system_file_contexts system_repack.img ./system\n' "$1" > "$tmp/mkfs_options"
}
U=57f8f4bc-abf4-655f-bf67-946fc0f9f25b

# compressed, with the xattr filter (new erofs-utils)
printf 'Filesystem magic number: 0xE0F5E1E2\nFilesystem compr_algs: lz4\nFilesystem compatible features: sb_csum mtime xattr_filter \nFilesystem incompatible features: lz4_0padding compr_cfgs big_pcluster \n' > "$tmp/dump.out"
opts "-zlz4hc -C 16384 -T 1230768000 -U $U"
check "compressed image keeps -z and -C" "$(erofs_pack_options "$tmp/mkfs_options" x.img)" "-zlz4hc -C 16384 -T 1230768000 -U $U"

# compressed with the old flag only, no name filter
printf 'Filesystem magic number: 0xE0F5E1E2\nFilesystem compatible features: sb_csum mtime \nFilesystem incompatible features: lz4_0padding \n' > "$tmp/dump.out"
opts "-zlz4hc -T 1230768000 -U $U"
check "old lz4 image: filter switched off, -z kept" "$(erofs_pack_options "$tmp/mkfs_options" x.img)" "-E^xattr-name-filter -zlz4hc -T 1230768000 -U $U"

# not compressed: neither compr_algs nor lz4_0padding
printf 'Filesystem magic number: 0xE0F5E1E2\nFilesystem compatible features: sb_csum mtime \nFilesystem incompatible features: \n' > "$tmp/dump.out"
opts "-zlz4hc -T 1230768000 -U $U"
check "plain image: no -z" "$(erofs_pack_options "$tmp/mkfs_options" x.img)" "-E^xattr-name-filter -T 1230768000 -U $U"
opts "-zlz4hc -C 65536 -T 1230768000 -U $U"
check "plain image: no -z, no -C" "$(erofs_pack_options "$tmp/mkfs_options" x.img)" "-E^xattr-name-filter -T 1230768000 -U $U"
opts "-z lz4hc -C 65536 -T 1230768000 -U $U"
check "plain image: options with a separate argument go with it" "$(erofs_pack_options "$tmp/mkfs_options" x.img)" "-E^xattr-name-filter -T 1230768000 -U $U"

# the image cannot be read: what UKA always did (compression kept, filter off)
rm -f "$tmp/dump.out"
opts "-zlz4hc -T 1230768000 -U $U"
check "unreadable image: as before" "$(erofs_pack_options "$tmp/mkfs_options" x.img)" "-E^xattr-name-filter -zlz4hc -T 1230768000 -U $U"

echo
echo "$pass checks passed, $fail failed"
[ "$fail" -eq 0 ]
