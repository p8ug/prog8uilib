#!/bin/sh
# tools/writetest.sh: a file written a piece at a time while other things
# go on (make test-write).  Builds test/files/wtest.p8 for the C64 and runs
# it in VICE from a 1541's disk and a 1581's: another file read and text
# printed between two pieces, write_file_check(), write_file_append() (to a
# file, and one that is not there made), and a full disk (a file "filler"
# leaves 8 blocks).  Exit status 0 when every check holds.
set -e
ROOT=$(cd "$(dirname "$0")/.." && pwd)
W=$ROOT/build/writetest
rm -rf "$W" && mkdir -p "$W"
cd "$ROOT"
p8c -srcdirs "$(p8lib srcdirs -target c64 --own)" -target c64 -o "$W/wtest.prg" test/files/wtest.p8 > "$W/build.log" 2>&1 \
    || { echo "wtest: does not build (build/writetest/build.log)"; exit 1; }
python3 -c "import sys; open(sys.argv[1], 'wb').write(bytes(65 + i % 26 for i in range(300)))" "$W/other"
printf 'wait done\nabsent fail\nquit\n' > "$W/wtest.uictl"
status=0
for kind in d64 d81; do
    disk=$W/wtest.$kind
    c1541 -format wtest,01 $kind "$disk" -write "$W/wtest.prg" wtest -write "$W/other" other,s > /dev/null 2>&1
    free=$(c1541 "$disk" -list 2>/dev/null | awk '/blocks free/ {print $1}')
    python3 -c "import sys; open(sys.argv[1], 'wb').write(b'x' * 254 * (int(sys.argv[2]) - 8))" "$W/filler" "$free"
    c1541 "$disk" -write "$W/filler" filler,s > /dev/null 2>&1
    drive=1541
    [ $kind = d81 ] && drive=1581
    if TIMEOUT=120 tools/uitest.sh "$disk" "$W/wtest.uictl" -drive8type $drive > "$W/$kind.out" 2>&1; then
        echo "ok: $drive"
    else
        echo "FAILED: $drive (build/writetest/$kind.out)"
        status=1
    fi
done
exit $status
