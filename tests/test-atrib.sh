#!/bin/sh
# ============================================================================
# tests/test-atrib.sh - binary/atrib.py turns what the user types into "owner group mode"
#
# a_atr (attributes of the files added to an image) runs it for every answer. For a long
# time it printed the same line for any input and then crashed, so the dialog could not
# be finished. Needs python3 on the machine that runs the test.
# ============================================================================
set -u
here=$(cd "$(dirname "$0")/.." && pwd)
py=$here/binary/atrib.py
command -v python3 >/dev/null 2>&1 || { echo "python3 not found: test skipped"; exit 0; }

pass=0
fail=0
# input|expected output (an empty output means "wrong format": a_atr asks again)
while IFS='|' read -r input want; do
  got=$(python3 -I "$py" "$input" 2>&1)
  if [ "$got" = "$want" ]; then
    pass=$((pass + 1))
  else
    fail=$((fail + 1))
    printf 'FAIL  atrib.py "%s": got "%s", wanted "%s"\n' "$input" "$got" "$want"
  fi
done <<'CASES'
0 0 755|0 0 755
0 0 644|0 0 644
1000 1000 0644|1000 1000 0644
0 2000 750|0 2000 750
0,2000,0755|0 2000 0755
00755|0 0 755
  0   0   755  |0 0 755
0 0|
755|
abc|
|
CASES

# no argument at all is the same as an empty answer
got=$(python3 -I "$py" 2>&1)
if [ -z "$got" ]; then pass=$((pass + 1)); else
  fail=$((fail + 1))
  echo "FAIL  atrib.py without an argument printed: $got"
fi

echo
echo "$pass checks passed, $fail failed"
[ "$fail" -eq 0 ]
