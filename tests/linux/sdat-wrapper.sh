#!/bin/bash
# tests/linux/sdat-wrapper.sh - the helpers of menu.d/34_sdat.sh and binary/konvert_dat_br (menus 5,
# 6, 8 and 9: .new.dat and .new.dat.br) under the shells it has (the real shell of the menu, mksh, is
# /system/bin/sh).
#
# sdat-tools and brotli are functions of bin_utils (blackeangel/utils). A bin_utils without them (an
# older build answers "Wrong function name is specified!") sends the work to the separate binaries
# sdat-tools and brotli. Checked:
#   - with stubs (always): the probe `bin_utils sdat-tools --version` decides which programs run and
#     runs once per session; they get the same arguments either way; a failing tool makes the helper
#     return 1 and leave no half-written image; a path with a space in UKA_BIN works;
#   - with the real tools of UKA_LX_TOOLS (when bin_utils has the functions): images go through
#     .new.dat[.br] and back unchanged, sparse ones too, the uncompressed files are read by
#     sdat_py.py; the separate binaries behind an old bin_utils give the same files.
#
# Needs: bash, /system/bin/sh = mksh (as for the other scripts); the cases with real tools also need
# $UKA_LX_TOOLS with x86_64 builds and python3. No root, no chroot. The scratch folder is in
# $UKA_LX_WORK; the repository is not touched. Exit 77: cannot run here.

set -u
HERE=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
REPO=$(cd "$HERE/../.." && pwd)
: "${UKA_LX_WORK:=${TMPDIR:-/tmp}/uka-linux}"
lx_pass=0
lx_fail=0
lx_ok() { if [ "$2" -eq 0 ]; then lx_pass=$((lx_pass + 1)); echo "PASS  $1"; else lx_fail=$((lx_fail + 1)); echo "FAIL  $1"; fi; }
skip() { echo "SKIP: $*" >&2; exit 77; }

SDAT=$REPO/binary/menu.d/34_sdat.sh
KONVERT=$REPO/binary/konvert_dat_br
[ -f "$SDAT" ] && [ -f "$KONVERT" ] || skip "binary/menu.d/34_sdat.sh or binary/konvert_dat_br is missing"
[ -x /system/bin/sh ] || skip "/system/bin/sh (mksh) is missing, see tests/linux/env.sh"

SHELLS=(/system/bin/sh)
for s in bash dash; do
  p=$(command -v "$s" 2> /dev/null) && [ "$p" != /system/bin/sh ] && SHELLS+=("$p")
done

W=$UKA_LX_WORK/sdat-wrapper
rm -rf "${W:?}"
mkdir -p "$W/stubs-new" "$W/stubs-old" "$W/stubs-none" "$W/UKA BIN"

# --- stubs: every call is written to $STUB_LOG --------------------------------------------------
# what a stub of either program does: img2sdat creates its three files, sdat2img its image and
# brotli FILE.br; the exit code is $STUB_RC
cat > "$W/fake" << 'EOF'
out= br= last= prev=
for a in "$@"; do
  case $a in --brotli=*) br=.br ;; esac
  [ "$prev" = -o ] && out=$a
  prev=$a
  last=$a
done
case $1 in
  img2sdat)
    n=${last##*/}
    n=${n%%.*}
    : > "$out/$n.new.dat$br"
    : > "$out/$n.transfer.list"
    : > "$out/$n.patch.dat"
    ;;
  sdat2img) : > "$out" ;;
  *) : > "$last.br" ;;
esac
exit "${STUB_RC:-0}"
EOF
cat > "$W/stubs-new/bin_utils" << 'EOF'
#!/bin/sh
echo "bin_utils $*" >> "$STUB_LOG"
case $1 in
  sdat-tools | brotli)
    [ "$2" = --version ] && exit 0
    shift
    exec sh "$FAKE" "$@"
    ;;
esac
echo "Wrong function name is specified!" >&2
exit 1
EOF
cat > "$W/stubs-old/bin_utils" << 'EOF'
#!/bin/sh
echo "bin_utils $*" >> "$STUB_LOG"
echo "Wrong function name is specified!" >&2
exit 1
EOF
for t in sdat-tools brotli; do
  printf '#!/bin/sh\necho "%s $*" >> "$STUB_LOG"\nexec sh "$FAKE" "$@"\n' "$t" > "$W/stubs-new/$t"
  cp "$W/stubs-new/$t" "$W/stubs-old/$t"
  cp "$W/stubs-new/$t" "$W/stubs-none/$t"
done
printf '#!/bin/sh\nexec "$@"\n' > "$W/stubs-new/busybox"
cp "$W/stubs-new/busybox" "$W/stubs-old/"
cp "$W/stubs-new/busybox" "$W/stubs-none/"
cp "$W/stubs-new/"* "$W/UKA BIN/"
chmod 755 "$W"/stubs-*/* "$W/UKA BIN"/*

# the steps of a session: unpack, build (with and without brotli), convert .dat to .br
cat > "$W/session.sh" << 'EOF'
. "$SDAT"
c_yellow() { :; }
c_reset() { :; }
sdat_to_img in.new.dat.br in.transfer.list out.img
echo "to_img=$? $([ -e out.img ] && echo there || echo gone)"
dat_ver=3
sdat_convert_image raw.img out/system 5
echo "convert_br=$?"
sdat_convert_image raw.img out/system ""
echo "convert=$?"
file=x.new.dat
printf '7\n' > level
. "$KONVERT" < level
EOF

# run_session SHELL UKA_BIN: a fresh folder, one shell session
run_session() {
  rm -rf "$W/run"
  mkdir -p "$W/run/out"
  : > "$W/run/raw.img"
  : > "$W/run/x.new.dat"
  : > "$STUB_LOG"
  (cd "$W/run" && UKA_BIN=$2 PATH="$2:$PATH" SDAT=$SDAT KONVERT=$KONVERT FAKE=$W/fake \
    M_br_ask_level=level M_br_level_default=default M_br_level_range=range M_br_dat_to_br='%s' \
    M_br_done=done M_dat_error_convert=failed M_br_no_dat='no %s' "$1" "$W/session.sh")
}
logged() { grep -qx -- "$1" "$STUB_LOG"; }
count() { grep -c -- "$1" "$STUB_LOG"; }

# ---------------------------------------------------------------------------------------------
# 1. stubs, in every shell
# ---------------------------------------------------------------------------------------------
T='[^ ]*/\.sdat\.[0-9]*'   # the private folder of sdat_convert_image
for sh in "${SHELLS[@]}"; do
  n=${sh##*/}; [ "$sh" = /system/bin/sh ] && n=mksh
  export STUB_LOG=$W/calls.log
  unset STUB_RC

  # a new bin_utils does all the work
  out=$(run_session "$sh" "$W/stubs-new")
  logged 'bin_utils sdat-tools sdat2img -f -t in.transfer.list -o out.img in.new.dat.br'
  lx_ok "[$n] new bin_utils: sdat2img gets the list, the output and the input" $?
  [ "$(count "^bin_utils sdat-tools img2sdat -f --format=3 --brotli=5 -o $T raw.img\$")" = 1 ] &&
    grep -q '^convert_br=0$' <<< "$out" && [ -e "$W/run/out/system.new.dat.br" ]
  lx_ok "[$n] new bin_utils: img2sdat with brotli, the files are moved into place" $?
  [ "$(count "^bin_utils sdat-tools img2sdat -f --format=3 -o $T raw.img\$")" = 1 ] &&
    grep -q '^convert=0$' <<< "$out" && [ -e "$W/run/out/system.new.dat" ]
  lx_ok "[$n] new bin_utils: img2sdat without brotli" $?
  logged 'bin_utils brotli -7 -f ./x.new.dat' && [ -e "$W/run/x.new.dat.br" ] && grep -q done <<< "$out"
  lx_ok "[$n] new bin_utils: konvert_dat_br compresses with bin_utils brotli" $?
  [ "$(count '^sdat-tools \|^brotli ')" = 0 ]
  lx_ok "[$n] new bin_utils: the separate programs are not called" $?
  [ "$(count '^bin_utils sdat-tools --version$')" = 1 ]
  lx_ok "[$n] new bin_utils: one probe in the session" $?

  # an old bin_utils: the probe fails once, the separate programs get the same arguments
  out=$(run_session "$sh" "$W/stubs-old")
  logged 'sdat-tools sdat2img -f -t in.transfer.list -o out.img in.new.dat.br'
  lx_ok "[$n] old bin_utils: sdat-tools sdat2img" $?
  [ "$(count "^sdat-tools img2sdat -f --format=3 --brotli=5 -o $T raw.img\$")" = 1 ] &&
    [ "$(count "^sdat-tools img2sdat -f --format=3 -o $T raw.img\$")" = 1 ] &&
    grep -q '^convert_br=0$' <<< "$out" && grep -q '^convert=0$' <<< "$out"
  lx_ok "[$n] old bin_utils: sdat-tools img2sdat, with and without brotli" $?
  logged 'brotli -7 -f ./x.new.dat' && [ -e "$W/run/x.new.dat.br" ]
  lx_ok "[$n] old bin_utils: konvert_dat_br uses brotli" $?
  [ "$(count '^bin_utils')" = 1 ]
  lx_ok "[$n] old bin_utils: nothing but the one probe goes to it" $?

  # failures: return value 1, no half-written image, konvert_dat_br says so
  for stubs in new old; do
    out=$(STUB_RC=1 run_session "$sh" "$W/stubs-$stubs")
    grep -q '^to_img=1 gone$' <<< "$out" && grep -q '^convert_br=1$' <<< "$out" &&
      [ ! -e "$W/run/out/system.new.dat.br" ] && grep -q failed <<< "$out"
    lx_ok "[$n] $stubs bin_utils, a failing tool: return 1, no image left, the message" $?
  done

  # UKA_BIN with a space in it, and no bin_utils at all
  out=$(run_session "$sh" "$W/UKA BIN")
  logged 'bin_utils brotli -7 -f ./x.new.dat' && grep -q '^to_img=0 there$' <<< "$out"
  lx_ok "[$n] UKA_BIN with a space in the path" $?
  out=$(run_session "$sh" "$W/stubs-none")
  logged 'brotli -7 -f ./x.new.dat' && grep -q '^to_img=0 there$' <<< "$out"
  lx_ok "[$n] no bin_utils in UKA_BIN: the separate programs run" $?
done

# ---------------------------------------------------------------------------------------------
# 2. the real tools of UKA_LX_TOOLS
# ---------------------------------------------------------------------------------------------
real() {
  local t
  [ -d "${UKA_LX_TOOLS:-}" ] || { echo "UKA_LX_TOOLS is not set: the real tools are not tried"; return; }
  for t in bin_utils busybox xxd simg2img img2simg; do
    [ -x "$UKA_LX_TOOLS/$t" ] || { echo "no $t in UKA_LX_TOOLS: the real tools are not tried"; return; }
  done
  "$UKA_LX_TOOLS/bin_utils" sdat-tools --version > /dev/null 2>&1 ||
    { echo "bin_utils of UKA_LX_TOOLS has no sdat-tools: the real tools are not tried"; return; }

  mkdir -p "$W/real-new" "$W/real-old"
  cp "$UKA_LX_TOOLS"/{bin_utils,busybox,xxd,simg2img,img2simg} "$W/real-new/"
  cp "$UKA_LX_TOOLS"/{busybox,xxd,simg2img,img2simg} "$W/real-old/"
  local have_old=0
  if [ -x "$UKA_LX_TOOLS/sdat-tools" ] && [ -x "$UKA_LX_TOOLS/brotli" ]; then
    have_old=1
    cp "$UKA_LX_TOOLS"/{sdat-tools,brotli} "$W/stubs-old/bin_utils" "$W/real-old/"
  fi

  # zero blocks, random data, text, zero blocks
  python3 -I -c 'import os, sys
data = bytes(4096 * 64) + os.urandom(4096 * 200) + b"system/lib64/libc.so\n" * 40000 + bytes(4096 * 8)
open(sys.argv[1], "wb").write(data + bytes(-len(data) % 4096))' "$W/raw.img"

  cat > "$W/real.sh" << 'EOF'
. "$SDAT"
c_yellow() { :; }
c_reset() { :; }
dat_ver=4
mkdir -p br plain sparse
sdat_convert_image "$RAW" br/system 4 &&
  sdat_to_img br/system.new.dat.br br/system.transfer.list br/back.img || echo "failed: brotli"
sdat_convert_image "$RAW" plain/system "" || echo "failed: plain"
img2simg "$RAW" sparse.img &&
  sdat_convert_image sparse.img sparse/system "" &&
  sdat_to_img sparse/system.new.dat sparse/system.transfer.list sparse/back.img || echo "failed: sparse"
file=system.new.dat
printf '6\n' > level
(cd plain && . "$KONVERT" < ../level) > konvert.log
sdat_to_img plain/system.new.dat.br plain/system.transfer.list plain/back.img || echo "failed: konvert"
EOF
  local kind n out
  for kind in new old; do
    [ "$kind" = old ] && [ "$have_old" = 0 ] && { echo "no sdat-tools and brotli in UKA_LX_TOOLS: only bin_utils is tried"; break; }
    n="real tools, $kind bin_utils"
    mkdir -p "$W/out-$kind"
    out=$(cd "$W/out-$kind" && UKA_BIN=$W/real-$kind PATH="$W/real-$kind:$PATH" SDAT=$SDAT KONVERT=$KONVERT RAW=$W/raw.img \
      M_br_ask_level=level M_br_level_default=default M_br_level_range=range M_br_dat_to_br='%s' \
      M_br_done=done M_dat_error_convert=failed M_br_no_dat='no %s' M_dat_sparse_to_raw=sparse \
      /system/bin/sh "$W/real.sh" 2>&1)
    ! grep -q '^failed' <<< "$out"
    lx_ok "[$n] every step succeeds" $?
    cmp -s "$W/raw.img" "$W/out-$kind/br/back.img"
    lx_ok "[$n] image -> .new.dat.br -> the same image" $?
    cmp -s "$W/raw.img" "$W/out-$kind/sparse/back.img"
    lx_ok "[$n] sparse image -> .new.dat -> the same raw image" $?
    python3 -I "$HERE/sdat_py.py" decode "$W/out-$kind/plain/system.transfer.list" \
      "$W/out-$kind/plain/system.new.dat" "$W/out-$kind/plain/decoded.img" > /dev/null &&
      cmp -s "$W/raw.img" "$W/out-$kind/plain/decoded.img"
    lx_ok "[$n] sdat_py.py decodes the uncompressed files to the same image" $?
    grep -q done "$W/out-$kind/konvert.log" && cmp -s "$W/raw.img" "$W/out-$kind/plain/back.img"
    lx_ok "[$n] konvert_dat_br: .new.dat -> .new.dat.br -> the same image" $?
  done
  if [ "$have_old" = 1 ]; then
    cmp -s "$W/out-new/plain/system.new.dat" "$W/out-old/plain/system.new.dat" &&
      cmp -s "$W/out-new/plain/system.transfer.list" "$W/out-old/plain/system.transfer.list" &&
      cmp -s "$W/out-new/plain/system.patch.dat" "$W/out-old/plain/system.patch.dat"
    lx_ok "[real tools] bin_utils and the separate sdat-tools write the same files" $?
  fi
}
real

echo
echo "$lx_pass checks passed, $lx_fail failed"
[ "$lx_fail" = 0 ]
