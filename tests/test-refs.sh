#!/bin/sh
# ============================================================================
# tests/test-refs.sh - do the scripts and the bundled files still fit together?
# Static check, plain sh + grep/sed, a few seconds, nothing is run or changed.
#
#   tests/test-refs.sh            prints only what fails and a summary
#   VERBOSE=1 tests/test-refs.sh  prints the passed checks too
#   tests/test-refs.sh --applets  prints the applet table of binary/busybox
#                                 (this is how tests/busybox-applets.txt is made)
#
# Why it exists: a clean-up once removed a helper that unpack_img still started.
# The checks below catch that in both directions:
#  * every file a script names as $UKA_BIN/<path> is in binary/
#  * every helper script that is sourced (". name") is in binary/
#  * every "busybox <applet>" is an applet the bundled busybox has
#  * every file in binary/ is mentioned by some script (nothing dead is shipped)
#  * a file that is started by its name names /system/bin/sh in its #! line (the only
#    interpreter a device is sure to have), a python program is started with python31
#  * the "# Functions:" line at the top of every menu.d module lists exactly the functions
#    the module defines (that line is the function index of the module, docs/FUNCTION-MAP.md
#    points to it)
#
# It reads the text of the scripts, so a command that is put together at run
# time (a name held in a variable) is not seen. Comment lines are skipped.
# ============================================================================
set -u

here=$(cd "$(dirname "$0")/.." && pwd)
bin=$here/binary
VERBOSE=${VERBOSE:-}
pass=0
fail=0

# The applet table of the bundled busybox: the names stand one after another,
# separated by NUL, from "[" "[[" "acpid" up to the first empty entry.
applets_of_binary() {
  # the first name is glued to the bytes before the table, hence the "\[$" match
  tr '\0' '\n' < "$bin/busybox" | LC_ALL=C awk '
    { a = b; b = c; c = $0 }
    !on && a ~ /\[$/ && b == "[[" && c == "acpid" { print "["; print b; print c; on = 1; next }
    on && $0 == "" { exit }
    on { print }'
}

if [ "${1:-}" = "--applets" ]; then
  applets_of_binary
  exit
fi

# check DESCRIPTION OFFENCES : no offences = pass, else they are listed
check() {
  if [ -z "$2" ]; then
    pass=$((pass + 1))
    [ -z "$VERBOSE" ] || echo "ok    $1"
  else
    fail=$((fail + 1))
    echo "FAIL  $1"
    printf '%s\n' "$2" | head -n 15 | sed 's/^/        /'
    [ "$(printf '%s\n' "$2" | wc -l)" -le 15 ] || echo "        ..."
  fi
}

# The shell code: menu, menu.d/*.sh and every script of binary/ that starts with #!...sh
scripts="$bin/menu"
for f in "$bin"/menu.d/*.sh "$bin"/*; do
  [ -f "$f" ] || continue
  case $f in "$bin"/menu) continue ;; esac
  case $f in
    *.sh) scripts="$scripts $f" ;;
    *) [ -z "$(sed -n '1{/^#!.*sh/p;q;}' "$f" 2>/dev/null | head -c 200)" ] || scripts="$scripts $f" ;;
  esac
done
# Everything that can name a file: the scripts, the python programs, the installer
texts="$scripts $here/customize.sh"
for f in "$bin"/*.py "$bin"/avbtool; do
  [ -f "$f" ] && texts="$texts $f"
done

# code lines only: no comment lines
# shellcheck disable=SC2086
code=$(cat $scripts | grep -v '^[[:space:]]*#')

# ---------------------------------------------------------------- $UKA_BIN/<path>
# pyroot is unpacked by the installer, module.prop is only a fallback place (the
# real one is the parent of binary/), variant.conf is optional (only a build that has to
# live next to another UKA ships one): none of the three has to be in the repository's binary/
out=$(printf '%s\n' "$code" | grep -o '\$[{]*UKA_BIN[}]*"*/[A-Za-z0-9_./-]*' | sed 's|^[^/]*/||; s|/*$||' | sort -u |
  while IFS= read -r p; do
    case $p in '' | pyroot | pyroot/* | module.prop | variant.conf) continue ;; esac
    [ -e "$bin/$p" ] || echo "binary/$p is named by the scripts but does not exist"
  done)
check "every \$UKA_BIN/<path> that the scripts use exists in binary/" "$out"

# ---------------------------------------------------------------- ". helper"
out=$(printf '%s\n' "$code" | sed -n 's/^[[:space:]]*\.[[:space:]][[:space:]]*\([A-Za-z_][A-Za-z0-9_.-]*\)[[:space:]]*$/\1/p' | sort -u |
  while IFS= read -r p; do
    [ -f "$bin/$p" ] || echo "binary/$p is sourced (. $p) but does not exist"
  done)
check 'every helper script that is sourced exists in binary/' "$out"

# ---------------------------------------------------------------- busybox applets
list=$here/tests/busybox-applets.txt
want=$(grep -v '^#' "$list")
have=$(applets_of_binary)
out=
[ "$want" = "$have" ] || out='tests/busybox-applets.txt differs from the applet table of binary/busybox: run  sh tests/test-refs.sh --applets'
check 'tests/busybox-applets.txt is the applet table of binary/busybox' "$out"

# (the UKA_CORE_TOOLS line is a list of file names, checked separately below)
out=$(printf '%s\n' "$code" | grep -v '^UKA_CORE_TOOLS=' | grep -o 'busybox [A-Za-z0-9_[][A-Za-z0-9_.-]*' | sed 's/^busybox //' | sort -u |
  while IFS= read -r a; do
    grep -qxF -- "$a" "$list" || echo "busybox $a: the bundled busybox has no such applet"
  done)
check 'every "busybox <applet>" is an applet of the bundled busybox' "$out"

# ---------------------------------------------------------------- the self-test list
# Settings -> Check installation walks this list and reports a tool that is not there
out=$(sed -n 's/^UKA_CORE_TOOLS="\(.*\)"$/\1/p' "$bin/menu.d/11_settings.sh" | tr ' ' '\n' |
  while IFS= read -r t; do
    [ -z "$t" ] || [ -f "$bin/$t" ] || echo "binary/$t is in UKA_CORE_TOOLS but does not exist"
  done)
[ -n "$(sed -n 's/^UKA_CORE_TOOLS="\(.*\)"$/\1/p' "$bin/menu.d/11_settings.sh")" ] || out='UKA_CORE_TOOLS is not defined in menu.d/11_settings.sh'
check 'every tool of UKA_CORE_TOOLS (the installation self-test) is in binary/' "$out"

strip=$(mktemp -d "${TMPDIR:-/tmp}/uka-refs.XXXXXX") || exit 1
trap 'rm -rf "$strip"' EXIT HUP INT TERM

# ---------------------------------------------------------------- function index of the modules
out=$(for f in "$bin"/menu.d/*.sh; do
  n=${f##*/}
  # the list may go on in the comment lines below that are indented under it
  awk '
    /^# Functions?:/ { sub(/^# Functions?: */, ""); printf "%s", $0; inlist = 1; next }
    inlist && /^#   +[A-Za-z_]/ { sub(/^# +/, ""); printf " %s", $0; next }
    inlist { exit }
    END { print "" }
  ' "$f" | tr -d ' ' | tr ',' '\n' | grep -v '^$' | sort > "$strip/listed"
  grep -E '^[[:space:]]*[A-Za-z_][A-Za-z0-9_]*[[:space:]]*\(\)' "$f" | sed 's/^[[:space:]]*\([A-Za-z0-9_]*\).*/\1/' | sort > "$strip/defined"
  comm -3 "$strip/listed" "$strip/defined" | tr -d '\t' | sed "s|^|menu.d/$n: the \"# Functions:\" line and the code differ at |"
done)
check 'the "# Functions:" line of every menu.d module lists the functions it defines' "$out"

# ---------------------------------------------------------------- nothing dead is shipped
# A name that only a comment mentions does not count as a use, so the scripts are
# searched without their comment lines. VERSIONS.md talks about every tool and the
# other three are data that the program reads, so they are not looked for.
# shellcheck disable=SC2086
for g in $texts "$bin"/bin_system/*.py "$bin"/OppoDecrypt-main/*; do
  [ -f "$g" ] || continue
  grep -v '^[[:space:]]*#' "$g" > "$strip/$(printf '%s' "${g#"$bin"/}" | tr '/' '_')" 2>/dev/null
done
out=$(for f in "$bin"/*; do
  n=${f##*/}
  case $n in
    menu | menu.d | lang | path_list.txt | VERSIONS.md | magic | busybox) continue ;;
  esac
  esc=$(printf '%s' "$n" | sed 's/[.[\*^$]/\\&/g')
  # the name must stand alone: "unpack_img.py" is not a use of "unpack_img"
  hit=$(grep -rIlE "(^|[^A-Za-z0-9_.-])$esc(\.?([^A-Za-z0-9_.-]|\$)|\$)" "$strip" 2>/dev/null |
    grep -v "/$n\$" | head -n 1)
  [ -n "$hit" ] || echo "binary/$n is shipped but no script uses it"
done)
check 'every file of binary/ is used by some script (a comment does not count)' "$out"

# the python helpers: started as $UKA_BIN/bin_system/<name>.py, or imported by another one
out=$(for f in "$bin"/bin_system/*; do
  n=${f##*/}
  base=${n%.py}
  # shellcheck disable=SC2086
  grep -qF "bin_system/$n" $scripts 2>/dev/null && continue
  grep -qE "^[[:space:]]*(import|from)[[:space:]]+$base([[:space:].,]|\$)" "$bin"/bin_system/*.py 2>/dev/null && continue
  echo "binary/bin_system/$n is shipped but nothing starts or imports it"
done)
check 'every file of binary/bin_system is started or imported' "$out"

# ---------------------------------------------------------------- #! lines and python
# Only the `menu` link is installed into /system/bin, so a #! line can name nothing but
# /system/bin/sh (it was "#!/system/bin/python31" in avbtool, which therefore could not start).
# The python programs (*.py) are always started as "python31 file.py": their #! line is not used.
out=$(for f in "$bin"/*; do
  [ -f "$f" ] || continue
  case ${f##*/} in *.py | *.md | *.txt | *.lang) continue ;; esac
  [ "$(head -c 2 "$f" 2>/dev/null)" = '#!' ] || continue
  ip=$(sed -n '1s/^#![[:space:]]*\([^[:space:]]*\).*/\1/p' "$f")
  [ "$ip" = /system/bin/sh ] || echo "binary/${f##*/} starts with #!$ip, which a device does not have (use #!/system/bin/sh)"
done)
check 'a file of binary/ that is started by its name has #!/system/bin/sh in its first line' "$out"

out=$(printf '%s\n' "$code" | grep -E 'UKA_BIN[}"]*/[A-Za-z0-9_/.-]*(\.py|OppoDecrypt-main)' | grep -v 'python31' | sed 's/^[[:space:]]*//')
check 'every python program is started with python31' "$out"

# busybox itself and the data files: they must exist
out=$(for n in busybox menu menu.d lang path_list.txt; do
  [ -e "$bin/$n" ] || echo "binary/$n is missing"
done)
check 'busybox, menu, menu.d, lang and path_list.txt are in binary/' "$out"

echo
echo "$pass checks passed, $fail failed"
[ "$fail" -eq 0 ]
