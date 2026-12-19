#!/bin/bash
# tests/linux/partition-search.sh - menu 3 "Search for partitions" (becap in binary/mmm).
#
# becap asks `bin_utils block_finder` for the list of the partitions (one native process) and falls
# back to the shell loops (becap_shell) when bin_utils cannot do it. Both write $UKA_TMP/ddd.txt, the
# file the partition menus read (bek, inf: name = path = size). This script puts both on a fake
# Android block layout and checks:
#   - the fast way gives the exact list that is expected (by-name sorted, userdata and a dangling
#     link left out, the logical partitions of super as NAME(super) after them);
#   - the shell loops give the same names and sizes (the paths of the logical partitions differ:
#     /dev/block/mapper/NAME there, /dev/block/dm-N here);
#   - when bin_utils has no block_finder (an older build) becap uses the shell loops;
#   - the fields bek reads (name = $1, device = $3) work on the file, and every device exists;
#   - (with qemu-user) the real aarch64 binary/bin_utils of the module does the same as the x86_64 one.
#
# Needs: root (chroot), bash, $UKA_LX_TOOLS with the static x86_64 busybox and bin_utils (see
# README.md), /system/bin/sh = mksh (as for the other scripts). The fake root is made in
# $UKA_LX_WORK; the repository and the real /dev, /sys are not touched. Exit 77: cannot run here.

set -u
HERE=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
REPO=$(cd "$HERE/../.." && pwd)
: "${UKA_LX_WORK:=${TMPDIR:-/tmp}/uka-linux}"
lx_pass=0
lx_fail=0
lx_ok() { if [ "$2" -eq 0 ]; then lx_pass=$((lx_pass + 1)); echo "PASS  $1"; else lx_fail=$((lx_fail + 1)); echo "FAIL  $1"; fi; }
skip() { echo "SKIP: $*" >&2; exit 77; }

[ "$(id -u)" -eq 0 ] || skip "needs root (chroot into a fake /dev/block and /sys/class/block)"
[ -d "${UKA_LX_TOOLS:-}" ] || skip "UKA_LX_TOOLS must be a folder with the static x86_64 busybox and bin_utils"
for t in busybox bin_utils; do [ -x "$UKA_LX_TOOLS/$t" ] || skip "missing in UKA_LX_TOOLS: $t"; done
[ -x /system/bin/sh ] || skip "/system/bin/sh (mksh) is missing, see tests/linux/env.sh"
command -v ldd > /dev/null 2>&1 || skip "ldd is missing"

R=$UKA_LX_WORK/fakedev
rm -rf "${R:?}"
mkdir -p "$R"/{bin,dev/block/platform/soc/1d84000.ufshc/by-name,dev/block/mapper,sys/class/block,tmp,uka/bin,proc}

# --- the shell and its libraries (the real shell of the menu is mksh) -------------------------
cp /system/bin/sh "$R/bin/sh"
for l in $(ldd /system/bin/sh | awk '{ for (i = 1; i <= NF; i++) if ($i ~ /^\//) print $i }'); do
  mkdir -p "$R$(dirname "$l")"
  cp -L "$l" "$R$l"
done
(cd "$R" && ln -sf /bin/sh bin/ash)
chroot "$R" /bin/sh -c 'echo ok' > /dev/null 2>&1 || skip "chroot does not work here"

# --- busybox: the real one, behind a small script that gives sizes to the fake devices -----------
# (blockdev needs a real block device; the fake ones are empty files, their size is in sysfs)
cp "$UKA_LX_TOOLS/busybox" "$R/bin/busybox.real"
cat > "$R/bin/busybox" << 'EOF'
#!/bin/sh
if [ "$1" = blockdev ] && [ "$2" = --getsize64 ]; then
  d=$(/bin/busybox.real readlink -f "$3") || exit 1
  [ -e "$d" ] || exit 1
  s=$(/bin/busybox.real cat "/sys/class/block/${d##*/}/size" 2> /dev/null) || exit 1
  echo "$s" | /bin/busybox.real awk '{ printf "%.0f\n", $1 * 512 }'   # mksh counts in 32 bits
  exit 0
fi
exec /bin/busybox.real "$@"
EOF
chmod 755 "$R/bin/busybox"
# every applet under its own name too (the menu calls `busybox NAME`, the checks below call NAME)
for a in $("$R/bin/busybox.real" --list); do
  case $a in busybox|sh|ash) continue ;; esac
  ln -sf busybox.real "$R/bin/$a"
done

# --- the fake device: a UFS disk, A/B, super with four logical partitions --------------------------
BYN=$R/dev/block/platform/soc/1d84000.ufshc/by-name
mk_part() { # NAME BLOCK SECTORS
  : > "$R/dev/block/$2"
  mkdir -p "$R/sys/class/block/$2"
  echo "$3" > "$R/sys/class/block/$2/size"
  ln -s "/dev/block/$2" "$BYN/$1"
}
mk_part modem_a sda1 262144
mk_part boot_a sda5 196608
mk_part boot_b sda6 196608
mk_part vendor_boot_a sda7 65536
mk_part dtbo_a sda8 49152
mk_part vbmeta_a sda9 16
mk_part persist sda10 65536
mk_part misc sda11 2048
mk_part super sda17 12582912
mk_part userdata sda20 100000000
ln -s /dev/block/sda99 "$BYN/dangling"                 # the target is gone: must be left out
ln -s platform/soc/1d84000.ufshc "$R/dev/block/bootdevice"
mkdir -p "$R/sys/class/block/sda17/holders"
i=0
for n in system_a:8388608 vendor_a:2097152 product_a:1048576 odm_a:8192; do
  : > "$R/dev/block/dm-$i"
  mkdir -p "$R/sys/class/block/dm-$i/dm"
  : > "$R/sys/class/block/sda17/holders/dm-$i"
  echo "${n%%:*}" > "$R/sys/class/block/dm-$i/dm/name"
  echo "${n##*:}" > "$R/sys/class/block/dm-$i/size"
  ln -s "/dev/block/dm-$i" "$R/dev/block/mapper/${n%%:*}"
  i=$((i + 1))
done

# lpdump of the module is an aarch64 program: a stand-in that prints the partition table
cat > "$R/uka/bin/lpdump" << 'EOF'
#!/bin/sh
echo "Partition table:"
for n in system_a vendor_a product_a odm_a; do
  echo "------------------------"
  echo "  Name: $n"
  echo "  Group: group_a"
  echo "  Attributes: readonly"
done
echo "------------------------"
echo "Super partition layout:"
EOF
chmod 755 "$R/uka/bin/lpdump"

# --- the real becap and becap_shell, cut out of binary/mmm -------------------------------------
fn() { sed -n "/^ $1()\$/,/^}\$/p" "$REPO/binary/mmm"; }
{ fn becap; fn becap_shell; } > "$R/uka/becap.sh"
grep -q 'block_finder' "$R/uka/becap.sh" && grep -q 'busybox find /dev/block' "$R/uka/becap.sh"
lx_ok "becap and becap_shell were found in binary/mmm" $?

# --- the expected list -------------------------------------------------------------------------
cat > "$R/uka/expected.txt" << 'EOF'
boot_a = /dev/block/sda5 = 100663296
boot_b = /dev/block/sda6 = 100663296
dtbo_a = /dev/block/sda8 = 25165824
misc = /dev/block/sda11 = 1048576
modem_a = /dev/block/sda1 = 134217728
persist = /dev/block/sda10 = 33554432
super = /dev/block/sda17 = 6442450944
vbmeta_a = /dev/block/sda9 = 8192
vendor_boot_a = /dev/block/sda7 = 33554432
odm_a(super) = /dev/block/dm-3 = 4194304
product_a(super) = /dev/block/dm-2 = 536870912
system_a(super) = /dev/block/dm-0 = 4294967296
vendor_a(super) = /dev/block/dm-1 = 1073741824
EOF

# run FUNCTION BIN_UTILS_FOLDER OUT   runs a function of becap.sh in the fake root, the file goes to OUT
cat > "$R/uka/run.sh" << 'EOF'
#!/bin/sh
# $1 function, $2 UKA_BIN, $3 output file name in /tmp
export PATH=/bin
UKA_BIN=$2
UKA_TMP=/tmp
M_mb_finding_parts="Searching for partitions"
. /uka/becap.sh
$1 > /tmp/$3.log 2>&1
echo $? > /tmp/$3.rc
mv /tmp/ddd.txt /tmp/$3 2> /dev/null
EOF
chmod 755 "$R/uka/run.sh"
runfn() { chroot "$R" /bin/sh /uka/run.sh "$@"; }

# bin_utils folders: the real build, and a build that does not know block_finder
mkdir -p "$R/uka/binold"
cp "$UKA_LX_TOOLS/bin_utils" "$R/uka/bin/bin_utils"
cp "$R/uka/bin/lpdump" "$R/uka/binold/lpdump"
cat > "$R/uka/binold/bin_utils" << 'EOF'
#!/bin/sh
echo "Wrong function name is specified!" >&2
exit 1
EOF
chmod 755 "$R/uka/binold/bin_utils"

# 1. the fast way
runfn becap /uka/bin fast
[ -s "$R/tmp/fast" ] && cmp -s "$R/tmp/fast" "$R/uka/expected.txt"
rc=$?
lx_ok "becap: the list from bin_utils block_finder is the expected one" $rc
if [ $rc -ne 0 ]; then
  diff "$R/uka/expected.txt" "$R/tmp/fast" 2>&1 | head -10
  head -5 "$R/tmp/fast.log" 2> /dev/null
fi
[ "$(cat "$R/tmp/fast.rc" 2> /dev/null)" = 0 ]
lx_ok "becap: returns 0" $?
grep -q '^\.\.\.\.\.Searching for partitions' "$R/tmp/fast.log" && [ "$(wc -l < "$R/tmp/fast.log")" -le 3 ]
lx_ok "becap: prints only the 'Searching' line (block_finder is silent)" $?
[ -s "$R/tmp/fast" ] && ! grep -qE '^(userdata|dangling) ' "$R/tmp/fast"
lx_ok "becap: userdata and the dangling link are not in the list" $?

# 2. the shell loops
runfn becap_shell /uka/bin slow
names() { awk '{ print $1 " " $NF }' "$1"; }
[ -s "$R/tmp/fast" ] && [ -s "$R/tmp/slow" ] && diff <(names "$R/tmp/fast") <(names "$R/tmp/slow") > "$R/tmp/d.txt"
rc=$?
lx_ok "becap_shell: the same names and sizes as the fast way" $rc
[ $rc -eq 0 ] || { head -5 "$R/tmp/d.txt" 2> /dev/null; head -5 "$R/tmp/slow.log" 2> /dev/null; }
[ -s "$R/tmp/fast" ] && [ -s "$R/tmp/slow" ] &&
  diff <(grep -v '(super)' "$R/tmp/fast") <(grep -v '(super)' "$R/tmp/slow") > /dev/null
lx_ok "becap_shell: the lines of the by-name partitions are the same, byte for byte" $?
[ -s "$R/tmp/slow" ] && grep -q '^system_a(super) = /dev/block/mapper/system_a = 4294967296$' "$R/tmp/slow"
lx_ok "becap_shell: the logical partitions are /dev/block/mapper/NAME" $?

# 3. an older bin_utils (no block_finder): the shell loops
runfn becap /uka/binold fallback
[ -s "$R/tmp/fallback" ] && [ -s "$R/tmp/slow" ] && cmp -s "$R/tmp/fallback" "$R/tmp/slow"
lx_ok "becap: bin_utils without block_finder -> the shell loops give the list" $?

# 4. what bek and inf read
bad=0
[ -s "$R/tmp/fast" ] || bad=1
while read -r n e dev e2 size; do
  [ -e "$R$dev" ] || { echo "no such device: $dev"; bad=1; }
  [ "$e" = "=" ] && [ "$e2" = "=" ] && [ -n "$size" ] || { echo "bad line: $n $e $dev $e2 $size"; bad=1; }
done < "$R/tmp/fast"
lx_ok "every line is 'name = device = size' and the device exists" $bad
# bek: ext=$(grep "^$file " ddd.txt | awk '{ print $3 }');  inf, bek: names=$(awk '{ print $1 }' ddd.txt)
got=$(chroot "$R" /bin/sh -c 'export PATH=/bin; grep "^system_a(super) " /tmp/fast | awk "{ print \$3 }"' 2> /dev/null)
[ "$got" = "/dev/block/dm-0" ]
lx_ok "bek: the device of system_a(super) is the third field of its line" $?
n=$(chroot "$R" /bin/sh -c 'export PATH=/bin; awk "{ print \$1 }" /tmp/fast | wc -l' 2> /dev/null)
[ "${n:-0}" -eq 13 ]
lx_ok "inf, bek: 13 names for the menu" $?

# 5. the real aarch64 bin_utils of the module (a bionic build: realpath needs /proc)
if QEMU=$(command -v qemu-aarch64-static || command -v qemu-aarch64) && [ -f "$REPO/binary/bin_utils" ] &&
   [ "$(head -c4 "$REPO/binary/bin_utils" | od -An -c | tr -d ' ')" = '177ELF' ] && command -v unshare > /dev/null 2>&1; then
  cp "$QEMU" "$R/bin/qemu-arm"
  cp "$REPO/binary/bin_utils" "$R/uka/bin_utils.aarch64"
  rm -f "$R/tmp/arm"
  unshare -m sh -c "mount -t proc proc '$R/proc' && chroot '$R' /bin/qemu-arm /uka/bin_utils.aarch64 block_finder /tmp/arm" > /dev/null 2>&1
  if [ -s "$R/tmp/arm" ]; then
    cmp -s "$R/tmp/arm" "$R/uka/expected.txt"
    lx_ok "the aarch64 bin_utils of the module (qemu-user) gives the expected list too" $?
  else
    echo "SKIP  aarch64 bin_utils under qemu: could not run it (no mount namespace?)"
  fi
else
  echo "SKIP  aarch64 bin_utils under qemu: qemu-user is not installed"
fi

echo
echo "partition-search: $lx_pass passed, $lx_fail failed"
[ "$lx_fail" -eq 0 ]
