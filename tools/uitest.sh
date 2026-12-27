#!/bin/sh
#
# A demo tested in VICE through uictl: make test-c64 (DEMO=edit ...)
#
#   tools/uitest.sh <program or disk image> <script> [VICE options ...]
#
# Starts x64sc with its binary monitor on PORT (6502), with the program
# (a .prg, or a .d64 with the program first), and runs the uictl script
# against it; the script's "quit" ends VICE.  Exit status: uictl's (0
# when every wait and expect held).
#
# Environment: PORT, TIMEOUT (uictl's seconds for a wait, 30), X64 (x64sc),
# MODEL (VICE's -model, ntsc), KIND (uictl's --kind, c64): for the Plus/4
# X64=xplus4 MODEL=plus4ntsc KIND=plus4.
#
PROG=$1
SCRIPT=$2
shift 2
PORT=${PORT:-6502}
TIMEOUT=${TIMEOUT:-30}
X64=${X64:-x64sc}
MODEL=${MODEL:-ntsc}
KIND=${KIND:-c64}
HERE=$(dirname "$0")

# the disk image is a copy: what a script saves on it (the editor's
# script saves a file and opens it again) does not stay in build/
DIR=$(mktemp -d "${TMPDIR:-/tmp}/uitest.XXXXXX")
case "$PROG" in
*.d64|*.d71|*.d81)
    cp "$PROG" "$DIR/"
    PROG="$DIR/$(basename "$PROG")"
    ;;
esac

"$X64" -default -keymap 1 -model "$MODEL" -warp \
    -binarymonitor -binarymonitoraddress "ip4://127.0.0.1:$PORT" \
    "$@" -autostartprgmode 1 -autostart "$PROG" > /dev/null 2>&1 &
VICE=$!
trap 'kill $VICE 2>/dev/null; rm -rf "$DIR"' EXIT INT TERM

python3 "$HERE/uictl.py" vice --kind "$KIND" --port "$PORT" --timeout "$TIMEOUT" "$SCRIPT"
