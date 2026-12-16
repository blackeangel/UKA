#!/bin/sh
# ============================================================================
# tests/test-partial-image.sh - an image that a failed build left behind is removed
#
# make_ext4fs, mke2fs + e2fsdroid and mkfs.erofs open the output file first and write to it
# afterwards. When they fail (a file name e2fsdroid does not accept, a context that cannot be
# resolved, ...) a half written or empty `<name>.new.img` stays in the save folder and looks like a
# result. binary/menu.d/10_common.sh therefore has two helpers:
#
#   note_image_state     called by the pack scripts when a build starts; remembers an image of the
#                        same name that is already in the save folder (inode, mtime, size)
#   drop_partial_image   called in every "build error" branch; removes the image if the failed
#                        build touched it, leaves it if it is still the one from before
#
# Part 1 runs the two helpers on a scratch folder, part 2 checks that the four pack scripts use
# them in every branch where they are needed (and in no branch where the image is complete).
# Needs stat -c and (for part 1) a `busybox X` that runs X: a wrapper script is put in front of PATH.
# ============================================================================
set -u
here=$(cd "$(dirname "$0")/.." && pwd)
common=$here/binary/menu.d/10_common.sh
tmp=$(mktemp -d "${TMPDIR:-/tmp}/uka-partial-test.XXXXXX") || exit 1
trap 'rm -rf "$tmp"' EXIT HUP INT TERM

mkdir "$tmp/bin"
cat > "$tmp/bin/busybox" <<'WRAPPER'
#!/bin/sh
cmd=$1
shift
exec "$cmd" "$@"
WRAPPER
chmod +x "$tmp/bin/busybox"
PATH=$tmp/bin:$PATH

# the two functions only (the file is sourced by `menu` and defines many more)
eval "$(sed -n '/^note_image_state() {/,/^drop_partial_image() {/p' "$common" | sed '$d')"
eval "$(sed -n '/^drop_partial_image() {/,/^}/p' "$common")"
for f in note_image_state drop_partial_image; do
  command -v "$f" > /dev/null 2>&1 || type "$f" > /dev/null 2>&1 || {
    echo "FAIL  $f is not in $common"
    exit 1
  }
done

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
exists() { [ -e "$outdir/$pack_d.new.img" ] && echo yes || echo no; }

outdir=$tmp/out
pack_d=system
mkdir "$outdir"
img=$outdir/$pack_d.new.img

# 1. nothing before, the build left nothing: nothing happens
note_image_state
drop_partial_image
check "no image, no failure leftovers" "$(exists)" no

# 2. nothing before, the failed tool left a (half written) image: removed
note_image_state
printf 'half an image' > "$img"
drop_partial_image
check "partial image of a first build is removed" "$(exists)" no

# 3. an earlier good image, the failed tool stopped before it opened the output: kept
printf 'GOOD IMAGE FROM THE LAST BUILD' > "$img"
note_image_state
drop_partial_image
check "earlier image that was not touched stays" "$(exists)" yes
check "earlier image keeps its content" "$(cat "$img")" "GOOD IMAGE FROM THE LAST BUILD"

# 4. an earlier good image, the failed tool truncated it (make_ext4fs opens with O_TRUNC): removed
printf 'GOOD IMAGE FROM THE LAST BUILD' > "$img"
note_image_state
: > "$img"
touch -d '2001-01-01 00:00:00' "$img"
drop_partial_image
check "truncated earlier image is removed" "$(exists)" no

# 5. an earlier good image, the failed tool wrote into it (mke2fs / e2fsdroid work in place):
#    same inode, other size and time
printf 'GOOD IMAGE FROM THE LAST BUILD' > "$img"
touch -d '2001-01-01 00:00:00' "$img"
note_image_state
printf 'EMPTY FILESYSTEM OF MKE2FS, E2FSDROID FAILED' > "$img"
drop_partial_image
check "earlier image that was written into is removed" "$(exists)" no

# 6. an earlier good image, replaced by another file of the same size and time (new inode)
printf 'GOOD IMAGE FROM THE LAST BUILD' > "$img"
touch -d '2001-01-01 00:00:00' "$img"
note_image_state
printf 'OTHER IMAGE, SAME SIZE AND AGE' > "$img.tmp"
touch -d '2001-01-01 00:00:00' "$img.tmp"
mv -f "$img.tmp" "$img"
drop_partial_image
check "earlier image that was replaced is removed" "$(exists)" no

# 7. only the image of this partition goes
printf 'KEEP ME' > "$outdir/vendor.new.img"
printf 'half' > "$img"
note_image_state
drop_partial_image
check "other partitions' images are not touched" "$(cat "$outdir/vendor.new.img")" "KEEP ME"

# 8. no save folder / partition name known: no error, nothing removed
outdir_saved=$outdir
outdir=
pack_d=system
printf 'half' > "$img"
drop_partial_image
check "empty outdir: nothing is removed" "$([ -e "$img" ] && echo yes || echo no)" yes
outdir=$outdir_saved
pack_d=
drop_partial_image
check "empty pack_d: nothing is removed" "$([ -e "$img" ] && echo yes || echo no)" yes
pack_d=system

# 9. a name with a space in the save folder (an SD card folder can have one)
outdir="$tmp/out dir"
mkdir "$outdir"
img=$outdir/$pack_d.new.img
note_image_state
printf 'half' > "$img"
drop_partial_image
check "save folder with a space" "$(exists)" no

# --- the pack scripts -------------------------------------------------------
# every build-error branch calls drop_partial_image on the next line; the avb-error branches
# (the image is complete there) and the "created" branches do not
for s in pack_img pack_img_raw pack_img_e2fsdroid pack_img_erofs; do
  f=$here/binary/$s
  first=$(sed -n '1,/^note_image_state$/p' "$f" | grep -c '^note_image_state$')
  check "$s calls note_image_state when it starts" "$first" 1
  # shellcheck disable=SC2016  # a literal $ in the pattern
  errs=$(grep -c 'echo "\.\.\.\.\.\$M_pack_build_error"' "$f")
  # shellcheck disable=SC2016
  paired=$(grep -A1 'echo "\.\.\.\.\.\$M_pack_build_error"' "$f" | grep -c '^ *drop_partial_image$')
  check "$s: every build error drops the unfinished image ($errs branches)" "$paired" "$errs"
  avb=$(grep -A1 'M_pack_avb_error' "$f" | grep -c 'drop_partial_image')
  check "$s: an avb error keeps the finished image" "$avb" 0
done

echo "partial image: $pass passed, $fail failed"
[ "$fail" -eq 0 ]
