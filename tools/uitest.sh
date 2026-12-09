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
# Environment: PORT, TIMEOUT (uictl's seconds for a wait, 30), X64 (x64sc).
#
PROG=$1
SCRIPT=$2
shift 2
PORT=${PORT:-6502}
TIMEOUT=${TIMEOUT:-30}
X64=${X64:-x64sc}
HERE=$(dirname "$0")

"$X64" -default -keymap 1 -model ntsc -warp \
    -binarymonitor -binarymonitoraddress "ip4://127.0.0.1:$PORT" \
    "$@" -autostartprgmode 1 -autostart "$PROG" > /dev/null 2>&1 &
VICE=$!
trap 'kill $VICE 2>/dev/null' EXIT INT TERM

python3 "$HERE/uictl.py" vice --port "$PORT" --timeout "$TIMEOUT" "$SCRIPT"
