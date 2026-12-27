#!/bin/sh
# tools/termbench.sh: how quick the terminal is on the X16 (make
# bench-term): builds test/term/termbench.p8, runs it on x16emu's
# testbench, and prints its counts in decimal.
set -e
ROOT=$(cd "$(dirname "$0")/.." && pwd)
W=$ROOT/build/termtest
mkdir -p "$W"
CX16=$(cd "$ROOT" && p8lib srcdirs -target cx16 --own)
p8c -srcdirs "$CX16" -target cx16 -o "$W/termbench.prg" "$ROOT/test/term/termbench.p8" > "$W/bench.log" 2>&1 || {
    cat "$W/bench.log"
    exit 1
}
x16emu -testbench -prg "$W/termbench.prg" -run 2>&1 | tr -d '\r' | grep -a -E '^(columns|rows|cycles)' | python3 -c '
import sys
for line in sys.stdin:
    name, _, value = line.strip().rpartition(" ")
    if name.startswith("cycles"):
        value = int(value, 16)
        print(f"{name} {value} ({8_000_000 // max(value, 1)} a second at 8 MHz)")
    else:
        print(name, value)
'
