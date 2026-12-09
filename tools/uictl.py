#!/usr/bin/env python3
"""
uictl: types keys into a uilib program on a C64 and reads its screen,
for tests.  Its scripts are those of nk's nkctl (prog8nkd's nkctl.py), so
a test reads the same in both projects; but uictl needs nothing in the
program: it writes the KERNAL's keyboard buffer and SHFLAG from outside
(the README's "Keys from a test") and reads screen memory.

    uictl.py vice [--port 6502] [--timeout 30] [script]
    uictl.py c64u [--timeout 30] [script]

"vice" talks to VICE's binary monitor (start x64sc with -binarymonitor,
as "make test-vice" does); "c64u" to a C64 Ultimate through the c64u
tool (its DMA reads and writes).  The script is a file, or the standard
input when none is named, a command a line:

    key f1 down return      keys by name (see KEYS), a number ($85, 133; of
                            two digits or more) or a character; with c=-,
                            ctrl- or shift- before it for the modifier keys
                            held: c=-s, shift-down
    type some text          the rest of the line, typed
    line some text          the same and RETURN after it
    screen                  prints the screen
    wait some text          until the screen has the text (--timeout)
    expect some text        fails unless the screen has the text now
    absent some text        fails if the screen has the text now
    sleep 2                 seconds
    quit                    ends the test; VICE quits, the Ultimate goes on

Empty lines and lines that begin with # are skipped.  A key command
returns when the program has read its keys and the screen has stopped
changing (the program has no agent to say when it waits again).  The
exit status is 0 when every wait and expect held.

The program must read its keys with uilib's keyboard scanner (the C64
builds), so that $028d keeps the modifiers.  Right shift cannot be given:
cursor left and up are keys of their own.
"""

import argparse
import socket
import struct
import subprocess
import sys
import time

# Key names: the Commodore's codes, as nkctl has them.
KEYS = {
    "return": 0x0D, "enter": 0x0D, "stop": 0x03, "esc": 0x03, "space": 0x20,
    "up": 0x91, "down": 0x11, "left": 0x9D, "right": 0x1D,
    "home": 0x13, "clr": 0x93, "del": 0x14, "ins": 0x94, "tab": 0x09, "backtab": 0x18,
    "f1": 0x85, "f2": 0x89, "f3": 0x86, "f4": 0x8A, "f5": 0x87, "f6": 0x8B, "f7": 0x88, "f8": 0x8C,
}  # fmt: skip

# Modifier keys before a key's name: SHFLAG's bits, which are uilib's MOD_ bits.
MODIFIERS = {"shift-": 1, "c=-": 2, "ctrl-": 4}

# the C64's KERNAL
SHFLAG = 0x028D
KEYD = 0x0277  # the keyboard buffer
NDX = 0x00C6  # the number of keys in it
BUFFER = 10

WIDTH, HEIGHT = 40, 25

# uilib's box lines (its themes in src/cbm/uilib_cbm.p8) as text
BOX = {0x40: "-", 0x5D: "|", 0x62: "-", 0x63: "-", 0x64: "-", 0x65: "|", 0x67: "|", 0x61: "|"}
BOX.update({code: "+" for code in (0x70, 0x6E, 0x6D, 0x7D, 0x72, 0x71, 0x6B, 0x73, 0x5B,
                                   0x6C, 0x7B, 0x7C, 0x7E, 0x55, 0x49, 0x4A, 0x4B)})  # fmt: skip


class TestError(Exception):
    """The machine went away, or a wait or an expect did not hold."""


def screen_text(codes):
    """A row of screen codes (the lowercase character set) as text; reverse
    video is left out, as nkctl does."""
    text = []
    for code in codes:
        code &= 0x7F
        if code in BOX:
            char = BOX[code]
        elif code == 0:
            char = "@"
        elif code <= 26:
            char = chr(code + 0x60)
        elif code <= 31:
            char = "[\\]^_"[code - 27]
        elif code <= 63:
            char = chr(code)
        elif 65 <= code <= 90:
            char = chr(code)
        elif code == 0x60:
            char = " "  # shifted space
        else:
            char = "."
        text.append(char)
    return "".join(text)


def petscii(text):
    """ASCII text as the keys that type it."""
    codes = []
    for char in text:
        code = ord(char)
        if char == "\n":
            code = 0x0D
        elif "a" <= char <= "z":
            code -= 0x20
        elif "A" <= char <= "Z":
            code += 0x80
        elif code > 0x7E:
            raise TestError(f"cannot type {char!r}")
        codes.append(code)
    return codes


class Vice:
    """VICE through its binary monitor (-binarymonitor)."""

    def __init__(self, host, port, timeout):
        end = time.monotonic() + timeout
        while True:
            try:
                self.sock = socket.create_connection((host, port), timeout=5)
                break
            except OSError:
                if time.monotonic() > end:
                    raise TestError(f"no VICE monitor at {host}:{port}") from None
                time.sleep(0.5)
        self.request = 0

    def _command(self, kind, body=b""):
        self.request += 1
        self.sock.sendall(struct.pack("<BBIIB", 2, 2, len(body), self.request, kind) + body)
        while True:
            head = self._read(12)
            _, _, length, rtype, error, request = struct.unpack("<BBIBBI", head)
            data = self._read(length)
            if request == self.request:  # (events have request 0xffffffff)
                if error:
                    raise TestError(f"VICE's monitor: error {error:#x} for command {kind:#x}")
                return data

    def _read(self, count):
        data = b""
        while len(data) < count:
            part = self.sock.recv(count - len(data))
            if not part:
                raise TestError("VICE closed its monitor")
            data += part
        return data

    def read(self, address, count):
        data = self._command(0x01, struct.pack("<BHHBH", 0, address, address + count - 1, 0, 0))
        self._command(0xAA)  # (run on)
        return data[2:]

    def write(self, address, data):
        self._command(0x02, struct.pack("<BHHBH", 0, address, address + len(data) - 1, 0, 0) + bytes(data))
        self._command(0xAA)

    def quit(self):
        try:
            self._command(0xBB)
        except (TestError, OSError):
            pass


class Ultimate:
    """A C64 Ultimate through the c64u tool."""

    def _c64u(self, *args):
        result = subprocess.run(["c64u", "machine", *args], capture_output=True)
        if result.returncode != 0:
            raise TestError("c64u: " + result.stderr.decode(errors="replace").strip())
        return result.stdout

    def read(self, address, count):
        return self._c64u("read-mem", f"{address:04x}", "--length", str(count), "--raw")

    def write(self, address, data):
        self._c64u("write-mem", f"{address:04x}", bytes(data).hex())

    def quit(self):
        pass


class Machine:
    def __init__(self, link, timeout, screen=None):
        self.link = link
        self.timeout = timeout
        self.screen_at = screen

    def screen_base(self):
        if self.screen_at is not None:
            return self.screen_at
        bank = 3 - (self.link.read(0xDD00, 1)[0] & 3)
        return bank * 0x4000 + (self.link.read(0xD018, 1)[0] >> 4) * 0x400

    def screen(self):
        data = self.link.read(self.screen_base(), WIDTH * HEIGHT)
        return [screen_text(data[row * WIDTH : (row + 1) * WIDTH]) for row in range(HEIGHT)]

    def keys(self, codes, mods=0):
        """Types the keys with the modifier keys held; returns when they were read
        and the screen stopped changing."""
        for start in range(0, len(codes), BUFFER):
            row = codes[start : start + BUFFER]
            self.link.write(SHFLAG, [mods])
            self.link.write(KEYD, row)
            self.link.write(NDX, [len(row)])
            end = time.monotonic() + self.timeout
            while self.link.read(NDX, 1)[0] != 0:
                if time.monotonic() > end:
                    raise TestError(f"the program did not read its keys in {self.timeout} seconds")
                time.sleep(0.1)
        self.link.write(SHFLAG, [0])
        self.settle()

    def settle(self):
        last = None
        end = time.monotonic() + self.timeout
        while time.monotonic() < end:
            now = self.screen()
            if now == last:
                return
            last = now
            time.sleep(0.3)

    def has(self, text):
        return any(text in row for row in self.screen())

    def wait(self, text):
        end = time.monotonic() + self.timeout
        while not self.has(text):
            if time.monotonic() > end:
                raise TestError(f"the screen did not show {text!r} in {self.timeout} seconds")
            time.sleep(0.5)


def key_codes(words):
    """The keys of a key command, as (modifiers, code) pairs."""
    keys = []
    for word in words:
        name = word
        mods = 0
        while True:
            for prefix, bit in MODIFIERS.items():
                if name.lower().startswith(prefix) and len(name) > len(prefix):
                    mods |= bit
                    name = name[len(prefix) :]
                    break
            else:
                break
        if name.lower() in KEYS:
            code = KEYS[name.lower()]
        elif name.startswith("$") and len(name) > 1:
            code = int(name[1:], 16)
        elif name.isdigit() and len(name) > 1:
            code = int(name)
        elif len(name) == 1 and name.isascii():
            code = petscii(name)[0]
        else:
            raise TestError(f"no such key: {word}")
        keys.append((mods, code))
    return keys


def run_line(machine, line, out=sys.stdout):
    """One command of a script; False after quit."""
    line = line.strip("\r\n")
    command, _, rest = line.lstrip().partition(" ")
    if not command or command.startswith("#"):
        return True
    if command == "key":
        # keys that follow each other with the same modifiers go together
        row, held = [], 0
        for mods, code in key_codes(rest.split()) + [(None, 0)]:
            if mods != held and row:
                machine.keys(row, held)
                row = []
            held = mods
            row.append(code)
    elif command == "type":
        machine.keys(petscii(rest))
    elif command == "line":
        machine.keys(petscii(rest + "\n"))
    elif command == "screen":
        print("\n".join(row.rstrip() for row in machine.screen()), file=out)
    elif command == "wait":
        machine.wait(rest)
    elif command == "expect":
        if not machine.has(rest):
            raise TestError(f"the screen does not show {rest!r}")
    elif command == "absent":
        if machine.has(rest):
            raise TestError(f"the screen shows {rest!r}")
    elif command == "sleep":
        time.sleep(float(rest))
    elif command == "quit":
        machine.link.quit()
        return False
    else:
        raise TestError(f"no such command: {command}")
    return True


def main():
    parser = argparse.ArgumentParser(description="type keys into a uilib program on a C64 and read its screen")
    parser.add_argument("machine", choices=["vice", "c64u"])
    parser.add_argument("--host", default="127.0.0.1", help="VICE's monitor: its address")
    parser.add_argument("--port", type=int, default=6502, help="VICE's monitor: its port (6502)")
    parser.add_argument("--timeout", type=float, default=30, help="seconds for a wait (30)")
    parser.add_argument("--screen", type=lambda s: int(s, 16), help="screen memory (hex); else from the VIC-II")
    parser.add_argument("script", nargs="?", help="a file of commands; the standard input without it")
    args = parser.parse_args()
    lines = open(args.script, encoding="ascii") if args.script else sys.stdin
    number = 0
    try:
        link = Vice(args.host, args.port, args.timeout) if args.machine == "vice" else Ultimate()
        machine = Machine(link, args.timeout, args.screen)
        for number, line in enumerate(lines, 1):
            if not run_line(machine, line):
                break
    except (TestError, OSError) as error:
        print(f"uictl: line {number}: {error}", file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
