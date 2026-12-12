#!/bin/sh
# tools/filetest.sh: the editor reading and writing files (make test-files).
# Builds test/files/letest.p8 for the X16 (the gap buffer in PETSCII, the
# page store in ISO), runs it on x16emu's testbench with a host folder as
# the disk, and compares each saved file with the one it read: line ends
# LF, CR, CR LF, none, a CR at the end, a long CR LF file (pairs split
# between the page store's pieces), and an ASCII file translated and back;
# and LF to CR LF and back with edit_set_line_end(); and the line end and
# the number of lines it found in each.  Exit status 0 when all are right.
set -e
ROOT=$(cd "$(dirname "$0")/.." && pwd)
W=$ROOT/build/filetest
rm -rf "$W" && mkdir -p "$W"
python3 - "$W" <<'PY'
import random, sys
d = sys.argv[1] + '/'
random.seed(5)
open(d + 'lf.src', 'wb').write(b'one\ntwo\nthree\n')
open(d + 'cr.src', 'wb').write(b'one\rtwo\rthree\r')
open(d + 'crlf.src', 'wb').write(b'one\r\ntwo\r\nthree\r\n')
open(d + 'none.src', 'wb').write(b'single line')
open(d + 'endcr.src', 'wb').write(b'x\r')
lines = [('line %d ' % i + 'x' * random.randint(0, 30)).encode() for i in range(1500)]
open(d + 'big.src', 'wb').write(b'\r\n'.join(lines) + b'\r\n')
open(d + 'ascii.src', 'wb').write(b'Hello World _{|}~ abc XYZ\n2nd Line\n')
PY
CX16=$(cd "$ROOT" && p8lib srcdirs -target cx16 --own)
status=0
run() {   # run <name> <big fits> <p8c args...>
    name=$1; big=$2; shift 2
    (cd "$ROOT" && p8c "$@" -target cx16 -o "$W/$name.prg" test/files/letest.p8 > "$W/$name.log" 2>&1) || { echo "$name: does not build (build/filetest/$name.log)"; status=1; return; }
    fs=$W/fs-$name
    mkdir -p "$fs"
    for f in lf cr crlf none endcr big ascii; do cp "$W/$f.src" "$fs/$f.txt"; done
    (cd "$W" && timeout 120 x16emu -testbench -fsroot "$fs" -prg "$name.prg" -run -echo iso > "$W/$name.out" 2>&1) || true
    for f in lf cr crlf none endcr big ascii lf2crlf crlf2lf; do
        want=$f.src
        [ $f = lf2crlf ] && want=crlf.src
        [ $f = crlf2lf ] && want=lf.src
        out=$(ls "$fs" | grep -i "^$f.out$" || true)
        if [ $f = big ] && [ $big = no ]; then continue; fi
        if [ -n "$out" ] && cmp -s "$W/$want" "$fs/$out"; then :; else echo "$name: $f differs"; status=1; fi
    done
    # the line end (0 CR, 1 LF, 2 CR LF) and the lines it found
    for want in "lf.txt ok=true end=1 eol=\$0a lines=4" "cr.txt ok=true end=0 eol=\$0d lines=4" \
            "crlf.txt ok=true end=2 eol=\$0d lines=4" "none.txt ok=true end=0 eol=\$0d lines=1" \
            "endcr.txt ok=true end=0 eol=\$0d lines=2" "ascii.txt ok=true end=1 eol=\$0a lines=3"; do
        tr 'A-Z' 'a-z' < "$W/$name.out" | grep -a -q -F "$want" || { echo "$name: not \"$want\""; status=1; }
    done
    if [ $big = yes ]; then
        tr 'A-Z' 'a-z' < "$W/$name.out" | grep -a -q -F "big.txt ok=true end=2 eol=\$0d lines=1501" || { echo "$name: big.txt's lines"; status=1; }
    fi
    echo "$name: done"
}
run gap-petscii no -srcdirs "$CX16"
run page-iso yes -srcdirs "$ROOT/demo/xmem:$CX16" -encoding iso
exit $status
