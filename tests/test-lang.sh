#!/bin/sh
# ============================================================================
# tests/test-lang.sh - checks the language files and how the code uses them.
# Plain sh + grep/sed/awk, a few seconds, nothing is installed or changed.
#
#   tests/test-lang.sh            prints only what fails and a summary
#   VERBOSE=1 tests/test-lang.sh  prints the passed checks too
#
# What it guards:
#  * every text of the menu and of the worker scripts lives in binary/lang/<code>.lang,
#    never in the code
#    (no Cyrillic outside comments in the scripts)
#  * every $M_key the code uses exists in en.lang, and every en.lang key is used
#  * all language files follow the format rules written at the top of en.lang
#  * every language has the same number of %s as English for each key, because
#    printf fills them in order and a missing one shifts the others
#  * ru.lang translates everything en.lang has (de/uk are installer-only for now)
# ============================================================================
set -u

here=$(cd "$(dirname "$0")/.." && pwd)
bin=$here/binary
lang=$bin/lang
VERBOSE=${VERBOSE:-}
pass=0
fail=0

# check DESCRIPTION OFFENCES : no offences = pass, else they are listed
check() {
  if [ -z "$2" ]; then
    pass=$((pass + 1))
    [ -z "$VERBOSE" ] || echo "ok    $1"
  else
    fail=$((fail + 1))
    echo "FAIL  $1"
    printf '%s\n' "$2" | head -n 12 | sed 's/^/        /'
    [ "$(printf '%s\n' "$2" | wc -l)" -le 12 ] || echo "        ..."
  fi
}

# bytes D0 / D1 start every Cyrillic letter in UTF-8, 80-FF is anything not ASCII
cyr=$(printf '[\320\321]')
high=$(printf '[\200-\377]')

[ -r "$lang/en.lang" ] || {
  echo "FAIL  binary/lang/en.lang is missing"
  exit 1
}

# ---------------------------------------------------------------- the files themselves
# One awk run over all files: format of every line, duplicates, %s counts against English.
others=
for _f in "$lang"/*.lang; do
  [ "${_f##*/}" = en.lang ] || others="$others $_f"
done
# shellcheck disable=SC2086
out=$(awk '
  function fname(p,   n, a) { n = split(p, a, "/"); return a[n] }
  FNR == 1 { f = fname(FILENAME); isen = (f == "en.lang"); hasname[f] = 0 }
  /\r/ { print f ":" FNR ": carriage return (Windows line ends)" }
  /^[ \t]*$/ { next }
  /^#/ { next }
  {
    if ($0 !~ /^[A-Za-z0-9_]+=/) { print f ":" FNR ": not a KEY=value line"; next }
    i = index($0, "=")
    key = substr($0, 1, i - 1)
    val = substr($0, i + 1)
    if (key == "LANG_NAME") { hasname[f] = 1; if (val == "") print f ":" FNR ": LANG_NAME is empty"; next }
    if ((f SUBSEP key) in seen) print f ":" FNR ": " key " is defined twice"
    seen[f, key] = 1
    if (val == "") print f ":" FNR ": " key " is empty"
    if (val ~ /\\/) print f ":" FNR ": " key " has a backslash"
    if (val ~ /^[ \t]/ || val ~ /[ \t]$/) print f ":" FNR ": " key " starts or ends with a blank (indent and dots belong in the code)"
    if (val ~ /^-/) print f ":" FNR ": " key " starts with - (printf would read it as an option)"
    t = val
    gsub(/%s/, "", t); gsub(/%%/, "", t)
    if (t ~ /%/) print f ":" FNR ": " key " has a % that is neither %s nor %%"
    t = val
    cnt[f, key] = gsub(/%s/, "", t)
    if (isen) en[key] = 1; else other[++no] = f SUBSEP key SUBSEP FNR
  }
  END {
    for (k in hasname) if (!hasname[k]) print k ": LANG_NAME is missing"
    for (j = 1; j <= no; j++) {
      split(other[j], p, SUBSEP)
      if (!(p[2] in en)) print p[1] ":" p[3] ": " p[2] " does not exist in en.lang"
      else if (cnt[p[1], p[2]] != cnt["en.lang", p[2]])
        print p[1] ":" p[3] ": " p[2] " has " cnt[p[1], p[2]] " x %s, en.lang has " cnt["en.lang", p[2]]
    }
  }
' "$lang/en.lang" $others)
check "language files: format, no duplicate keys, same %s as English, no unknown keys" "$out"

out=$(LC_ALL=C grep -n "$high" "$lang/en.lang" | cut -c1-80)
check "en.lang is plain ASCII (it is shown on any terminal)" "$out"

# ---------------------------------------------------------------- the code against en.lang
# The menu, its parts (menu.d) and the worker scripts that the menu sources (. unpack_img ...).
# A worker is a file of binary/ whose first line is #!...sh
code="$bin/menu $bin/menu.d/*.sh"
for f in "$bin"/*; do
  [ -f "$f" ] || continue
  case $f in "$bin"/menu | *.py | *.lang | *.md | *.txt) continue ;; esac
  [ -z "$(head -c 120 "$f" 2>/dev/null | sed -n '1{/^#!.*sh/p;q;}')" ] || code="$code $f"
done
# The python programs that print for the user read the same files: M("key") in the code
pycode=
for f in "$bin"/*.py; do
  [ -f "$f" ] && pycode="$pycode $f"
done
# Keys the code uses. Comment lines do not count: 01_lang.sh has examples in them.
# shellcheck disable=SC2086
used=$( { cat $code | grep -v '^[[:space:]]*#' | grep -o '\$[{]*M_[A-Za-z0-9_]*' | sed 's/^.*M_//'
  [ -z "$pycode" ] || cat $pycode | grep -v '^[[:space:]]*#' | grep -o 'M("[A-Za-z0-9_]*"' | sed 's/^M("//; s/"$//'; } | sort -u)
defined=$(sed -n 's/^\([A-Za-z0-9_]*\)=.*/\1/p' "$lang/en.lang" | grep -vx 'LANG_NAME' | sort -u)

out=$(printf '%s\n' "$used" | while IFS= read -r k; do
  [ -z "$k" ] && continue
  printf '%s\n' "$defined" | grep -qx "$k" || echo "M_$k is used in the code but not defined in en.lang"
done)
check "every \$M_key (and every M(\"key\") of the python programs) used by the code exists in en.lang" "$out"

# inst_* belong to customize.sh (it reads them from the ZIP), the rest has to be used by the menu or a worker
out=$(printf '%s\n' "$defined" | grep -v '^inst_' | while IFS= read -r k; do
  printf '%s\n' "$used" | grep -qx "$k" || echo "$k is in en.lang but no code uses it"
done)
check "every en.lang text is used by the menu or a worker (no dead texts)" "$out"

out=$(printf '%s\n' "$defined" | grep '^inst_' | while IFS= read -r k; do
  grep -q "$k" "$here/customize.sh" || echo "$k is in en.lang but customize.sh does not use it"
done)
check "every inst_* text is used by customize.sh" "$out"

# ru has to be complete: a missing Russian text would silently show English
out=$(printf '%s\n' "$defined" | while IFS= read -r k; do
  grep -q "^$k=" "$lang/ru.lang" || echo "$k is missing in ru.lang"
done)
check "ru.lang has every text of en.lang" "$out"

# ---------------------------------------------------------------- no texts in the code
# shellcheck disable=SC2086
out=$(for f in $code $pycode "$here/customize.sh" "$here/uninstall.sh"; do
  LC_ALL=C grep -n "$cyr" "$f" | grep -v '^[0-9]*:[[:space:]]*#' | sed "s|^|${f#"$here"/}:|" | cut -c1-110
done)
check "no Cyrillic text outside comments in the scripts (texts go to binary/lang)" "$out"

echo
echo "$pass checks passed, $fail failed"
[ "$fail" -eq 0 ]
