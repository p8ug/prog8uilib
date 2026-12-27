#!/bin/sh
#
# A demo tested in Xemu's MEGA65 through uictl: make test-mega65 (DEMO=edit ...)
#
#   tools/m65test.sh <program> <script> [xmega65 options ...]
#
# Starts xmega65 without a window (-headless), with its UART monitor on a
# socket in a new temporary directory and the program loaded in the
# MEGA65's own mode, and runs the uictl script against it; Xemu is ended
# when the script is done.  Exit status: uictl's (0 when every wait and
# expect held).
#
# Environment: TIMEOUT (uictl's seconds for a wait, 30), XMEGA65 (xmega65).
#
PROG=$1
SCRIPT=$2
shift 2
TIMEOUT=${TIMEOUT:-30}
XMEGA65=${XMEGA65:-xmega65}
HERE=$(dirname "$0")
DIR=$(mktemp -d "${TMPDIR:-/tmp}/m65test.XXXXXX")

# disk images (-8 build/x.d81) are copies: what a script saves on them
# does not stay in build/
for arg in "$@"; do
    shift
    case "$arg" in
    *.d64|*.d71|*.d81)
        cp "$arg" "$DIR/"
        arg="$DIR/$(basename "$arg")"
        ;;
    esac
    set -- "$@" "$arg"
done

"$XMEGA65" -headless -besure -model 5 -videostd 1 -prgmode 65 \
    -uartmon "$DIR/monitor" "$@" -prg "$PROG" > "$DIR/xemu.log" 2>&1 &
XEMU=$!
trap 'kill $XEMU 2>/dev/null; rm -rf "$DIR"' EXIT INT TERM

python3 "$HERE/uictl.py" xemu --socket "$DIR/monitor" --timeout "$TIMEOUT" "$SCRIPT"
