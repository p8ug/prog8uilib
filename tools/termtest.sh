#!/bin/sh
# tools/termtest.sh: the terminal (uilib_term.p8) on the X16's testbench
# (make test-term).  Builds test/term/termtest.p8 for the X16 (PETSCII),
# runs it with no display, and prints its "ok" and "fail" lines.  Exit
# status 0 when it got to "done" with no "fail".
set -e
ROOT=$(cd "$(dirname "$0")/.." && pwd)
W=$ROOT/build/termtest
mkdir -p "$W"
CX16=$(cd "$ROOT" && p8lib srcdirs -target cx16 --own)
p8c -srcdirs "$CX16" -target cx16 -o "$W/termtest.prg" "$ROOT/test/term/termtest.p8" > "$W/build.log" 2>&1 || {
    cat "$W/build.log"
    exit 1
}
out=$(x16emu -testbench -prg "$W/termtest.prg" -run 2>&1 | tr -d '\r' | grep -a -E '^(ok|fail|done|failed)')
echo "$out"
echo "$out" | grep -q '^fail' && exit 1
echo "$out" | grep -q '^done$'
