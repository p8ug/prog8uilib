#!/usr/bin/env python3
"""
uictl: types keys into a uilib program on a C64, a Plus/4 or a MEGA65 and reads
its screen, for tests.  Its scripts are those of nk's nkctl (prog8nkd's nkctl.py), so
a test reads the same in both projects; but uictl needs nothing in the
program: it writes the KERNAL's keyboard buffer and SHFLAG from outside
(the README's "Keys from a test") and reads screen memory.

    uictl.py vice [--port 6502] [--kind c64|plus4] [--timeout 30] [script]
    uictl.py c64u [--timeout 30] [script]
    uictl.py xemu --socket path [--timeout 30] [script]
    uictl.py rp6502 --rom build/menus-rp6502.rp6502 [--timeout 30] [script]
    uictl.py f256 --rom build/menus-f256.pgz --roms dir --sdcard sd.img [script]

"vice" talks to VICE's binary monitor (start x64sc with -binarymonitor,
as "make test-vice" does; xplus4 with --kind plus4); "c64u" to a C64 Ultimate through the c64u
tool (its DMA reads and writes); "xemu" to a MEGA65 in Xemu through its
UART monitor (start xmega65 with -uartmon path, as tools/m65test.sh
does); "rp6502" starts the Picocomputer's emulator itself (rp6502-emu
with --script from a pipe, which is its only clock: uictl runs its frames)
and types into its console as a terminal does, reading uilib's screen of
characters in XRAM; "f256" starts MAME's F256K itself (--mame, the MAME
that has it), with the program on a copy of an SD card image, and
presses keys on its keyboard's matrix through tools/f256ctl.lua.  The script is a file, or the standard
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
    pc key end              the rest of the line, on a machine with a PC
                            keyboard's End, Page Up and Page Down (the
                            Picocomputer); skipped on the others
    cbm expect text         the rest of the line, on a Commodore, where
                            C= with a letter types a graphics character
    ended                   until the program has ended (the C64's
                            and the MEGA65's "ready.", the F256's
                            SuperBASIC)
    sleep 2                 seconds
    quit                    ends the test; VICE quits, the Ultimate goes on

Empty lines and lines that begin with # are skipped.  A key command
returns when the program has read its keys and the screen has stopped
changing (the program has no agent to say when it waits again).  The
exit status is 0 when every wait and expect held.

The program must read its keys with uilib's keyboard scanner (the C64
builds), so that $028d keeps the modifiers.  Right shift cannot be given:
cursor left and up are keys of their own.  On the MEGA65 uilib reads
the modifiers from the keyboard ($d611), and uictl holds them down with
the virtual keys ($d615-$d617, as the m65 tool presses keys) while the
program reads the keys from the KERNAL's buffer.
"""

import argparse
import atexit
import os
import shutil
import socket
import struct
import subprocess
import sys
import tempfile
import time

# Key names: the Commodore's codes, as nkctl has them.
KEYS = {
    "return": 0x0D, "enter": 0x0D, "stop": 0x03, "esc": 0x03, "space": 0x20,
    "up": 0x91, "down": 0x11, "left": 0x9D, "right": 0x1D,
    "home": 0x13, "clr": 0x93, "del": 0x14, "ins": 0x94, "tab": 0x09, "backtab": 0x18,
    "f1": 0x85, "f2": 0x89, "f3": 0x86, "f4": 0x8A, "f5": 0x87, "f6": 0x8B, "f7": 0x88, "f8": 0x8C,
    "end": 0x04, "pgup": 0x82, "pgdn": 0x02,
}  # fmt: skip

# Modifier keys before a key's name: SHFLAG's bits, which are uilib's MOD_ bits.
MODIFIERS = {"shift-": 1, "c=-": 2, "ctrl-": 4}

# the KERNAL's keyboard buffer: the keys, their number, and the modifier
# keys: SHFLAG, or (None) the MEGA65's virtual keys
KERNALS = {
    "c64": {"keyd": 0x0277, "ndx": 0x00C6, "shflag": 0x028D},
    "mega65": {"keyd": 0x02B0, "ndx": 0x00D0, "shflag": None},
    "plus4": {"keyd": 0x0527, "ndx": 0x00EF, "shflag": 0x0543},
}

# the Plus/4's screen: where the KERNAL has it (uilib does not move it)
PLUS4_SCREEN = 0x0C00
BUFFER = 10

WIDTH, HEIGHT = 40, 25

# the MEGA65's VIC-IV registers, as the monitor reaches them
VIC4 = 0x777D000
# its virtual keys: three keys held down, by their place in the keyboard's
# matrix ($7f none); left shift, MEGA and CTRL for the MOD_ bits
VIRTUAL_KEYS = VIC4 + 0x615
NO_KEY = 0x7F
MATRIX = {1: 0x0F, 2: 0x3D, 4: 0x3A}

# uilib's box lines (its themes in src/cbm/uilib_cbm.p8) as text
BOX = {
    0x40: "-",
    0x5D: "|",
    0x62: "-",
    0x63: "-",
    0x64: "-",
    0x65: "|",
    0x67: "|",
    0x61: "|",
}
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
        self.sock.sendall(
            struct.pack("<BBIIB", 2, 2, len(body), self.request, kind) + body
        )
        while True:
            head = self._read(12)
            _, _, length, rtype, error, request = struct.unpack("<BBIBBI", head)
            data = self._read(length)
            if request == self.request:  # (events have request 0xffffffff)
                if error:
                    raise TestError(
                        f"VICE's monitor: error {error:#x} for command {kind:#x}"
                    )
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
        data = self._command(
            0x01, struct.pack("<BHHBH", 0, address, address + count - 1, 0, 0)
        )
        self._command(0xAA)  # (run on)
        return data[2:]

    def write(self, address, data):
        self._command(
            0x02,
            struct.pack("<BHHBH", 0, address, address + len(data) - 1, 0, 0)
            + bytes(data),
        )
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


class Xemu:
    """Xemu's MEGA65 through its UART monitor (-uartmon path): the
    commands of the MEGA65's serial monitor, m and M to read 16 and 256
    bytes, s to write."""

    def __init__(self, path, timeout):
        end = time.monotonic() + timeout
        while True:
            try:
                self.sock = socket.socket(socket.AF_UNIX)
                self.sock.connect(path)
                break
            except OSError:
                self.sock.close()
                if time.monotonic() > end:
                    raise TestError(f"no Xemu monitor at {path}") from None
                time.sleep(0.5)
        self.sock.settimeout(timeout)

    def _command(self, text):
        """The lines of the answer, without the command's echo and the
        prompt (a line of a dot) that ends it."""
        self.sock.sendall(text.encode() + b"\r")
        data = b""
        while not data.endswith(b"\n.\r\n"):
            part = self.sock.recv(4096)
            if not part:
                raise TestError("Xemu closed its monitor")
            data += part
        return data.decode(errors="replace").splitlines()[1:-1]

    def read(self, address, count):
        data = b""
        while len(data) < count:
            at = address + len(data)
            for line in self._command(
                f"{'M' if count - len(data) > 16 else 'm'}{at:x}"
            ):
                if line.startswith(":"):
                    data += bytes.fromhex(line.split(":")[2])
        return data[:count]

    def write(self, address, data):
        for start in range(0, len(data), 16):
            part = data[start : start + 16]
            self._command(f"s{address + start:x} " + " ".join(f"{b:02x}" for b in part))

    def quit(self):
        pass  # the script that started Xemu ends it


# the Picocomputer: uilib's screen of characters in XRAM (src/rp6502), a
# character and a colour a cell
RP_COLUMNS, RP_ROWS = 80, 30
# xmem's catalog in XRAM, where uilib reserves its "screen" (xmem.md, "The
# catalog's layout"): "P8XM" and the layout's version at $10, entries of 32
# bytes from $40 (a name of 12 bytes, the far address low byte first, and
# at 26 the kind, 0 for a region that is gone)
RP_CATALOG, RP_CATALOG_SIZE, RP_ENTRIES, RP_ENTRY = 0x0000, 512, 0x40, 32
RP_MAGIC, RP_LAYOUT, RP_KIND = b"P8XM", 1, 26
# the Commodore's key codes as the emulator's key names, and the modifiers
RP_KEYS = {
    0x0D: "enter", 0x03: "escape", 0x91: "up", 0x11: "down", 0x9D: "left", 0x1D: "right",
    0x13: "home", 0x93: "home+shift", 0x14: "backspace", 0x94: "insert", 0x09: "tab",
    0x18: "tab+shift", 0x85: "f1", 0x89: "f2", 0x86: "f3", 0x8A: "f4", 0x87: "f5",
    0x8B: "f6", 0x88: "f7", 0x8C: "f8", 0x20: "space", 0x04: "end", 0x82: "pageup", 0x02: "pagedown",
    0xA0: "space",
}  # fmt: skip
# (shift-$a0, PETSCII's shifted space, is shift with space: what that types here)
RP_MODIFIERS = {1: "+shift", 2: "+alt", 4: "+ctrl"}
# code page 437's box lines (uilib's themes) as text
RP_BOX = {
    0xC4: "-",
    0xCD: "-",
    0xB3: "|",
    0xBA: "|",
    0xDC: "-",
    0xDF: "-",
    0xDD: "|",
    0xDE: "|",
}
RP_BOX.update({code: "+" for code in (0xDA, 0xBF, 0xC0, 0xD9, 0xC2, 0xC1, 0xC3, 0xB4, 0xC5,
                                      0xC9, 0xBB, 0xC8, 0xBC, 0xCB, 0xCA, 0xCC, 0xB9, 0xCE,
                                      0xD5, 0xB8, 0xD4, 0xBE, 0xD1, 0xCF, 0xC6, 0xB5, 0xD8)})  # fmt: skip


def ascii_char(code):
    """A key's PETSCII code (as petscii() gives it) as the character."""
    if 0x41 <= code <= 0x5A:
        return chr(code + 0x20)
    if 0xC1 <= code <= 0xDA:
        return chr(code - 0x80)
    return chr(code)


class Rp6502:
    """The Picocomputer's emulator, started with the program, which runs
    only when uictl lets frames pass (run): a wait runs frames until the
    screen has the text, a key until the screen stops changing."""

    FRAMES = 10  # frames between two looks at the screen
    PC_KEYS = True  # End, Page Up, Page Down
    CBM_KEYS = False  # C= with a letter types a graphics character

    def __init__(self, rom, timeout):
        self.timeout = timeout
        # the program in a directory of its own, the current directory of
        # the machine, as a Commodore's test has a disk of its own
        self.dir = tempfile.mkdtemp(prefix="uictl-rp6502.")
        atexit.register(shutil.rmtree, self.dir, True)
        shutil.copy(rom, self.dir)
        self.proc = subprocess.Popen(
            ["rp6502-emu", os.path.basename(rom), "--script", "-"],
            cwd=self.dir,
            stdin=subprocess.PIPE,
            stdout=subprocess.PIPE,
            stderr=subprocess.DEVNULL,
            text=True,
        )
        self.link = self
        self._command("reply on")
        self._command("run 60")

    def _command(self, text):
        """The answer's words after "ok"."""
        self.proc.stdin.write(text + "\n")
        self.proc.stdin.flush()
        while True:
            line = self.proc.stdout.readline()
            if not line:
                raise TestError("the emulator ended")
            if line.startswith("ok"):
                return line[2:].split()
            if line.startswith("fail"):
                raise TestError(f"the emulator: {line.strip()}")

    def _dump(self, address, count):
        return bytes(int(b, 16) for b in self._command(f"dump xram:{address} {count}"))

    def _screen_address(self):
        """The XRAM address of xmem's region "screen", or None."""
        catalog = self._dump(RP_CATALOG, RP_CATALOG_SIZE)
        if catalog[0x10:0x14] != RP_MAGIC:
            return None  # no catalog yet
        if catalog[0x14] != RP_LAYOUT:
            raise TestError(
                f"xmem's catalog has layout {catalog[0x14]}, not {RP_LAYOUT}"
            )
        for at in range(RP_ENTRIES, RP_CATALOG_SIZE, RP_ENTRY):
            entry = catalog[at : at + RP_ENTRY]
            if entry[RP_KIND] != 0 and entry[:12].rstrip(b"\0") == b"screen":
                return int.from_bytes(entry[12:16], "little") & 0xFFFF
        return None

    def screen(self):
        address = self._screen_address()
        if address is None:
            return [" " * RP_COLUMNS] * RP_ROWS
        data = self._dump(address, RP_COLUMNS * RP_ROWS * 2)
        rows = []
        for row in range(RP_ROWS):
            cells = data[row * RP_COLUMNS * 2 : (row + 1) * RP_COLUMNS * 2 : 2]
            rows.append(
                "".join(RP_BOX.get(c, chr(c) if 32 <= c < 127 else ".") for c in cells)
            )
        return rows

    def keys(self, codes, mods=0):
        for code in codes:
            if code in RP_KEYS and not (code == 0x20 and mods == 0):
                name = RP_KEYS[code]
            elif mods:
                name = ascii_char(code)
            else:
                char = ascii_char(code).replace("\\", "\\\\").replace('"', '\\"')
                self._command(f'type "{char}"')
                self._command("run 2")
                continue
            for bit, suffix in RP_MODIFIERS.items():
                if mods & bit:
                    name += suffix
            self._command(f"key {name}")
            self._command("run 2")
        self.settle()

    def settle(self):
        last = None
        for _ in range(int(self.timeout * 60 / self.FRAMES)):
            now = self.screen()
            if now == last:
                return
            last = now
            self._command(f"run {self.FRAMES}")

    def has(self, text):
        return any(text in row for row in self.screen())

    def wait(self, text):
        for _ in range(int(self.timeout * 60 / self.FRAMES)):
            if self.has(text):
                # the rest of what the key does (a message comes before the
                # redraw under it)
                self.settle()
                return
            self._command(f"run {self.FRAMES}")
        raise TestError(f"the screen did not show {text!r} in {self.timeout} seconds")

    def ended(self):
        self._command(f"wait exit {int(self.timeout * 60)}")

    def quit(self):
        self.proc.stdin.close()
        self.proc.wait()
        shutil.rmtree(self.dir, ignore_errors=True)


# The F256: its text screen, and uilib's box lines (its themes in
# src/f256/uilib_platform.p8: the font's thin and thick lines) as text
F256_COLUMNS, F256_ROWS = 80, 60
F256_BOX = {0x96: "-", 0xAD: "-", 0x82: "|", 0xAE: "|"}
F256_BOX.update({code: "+" for code in list(range(0x9A, 0x9F)) + list(range(0xA0, 0xAD))
                 + list(range(0xBC, 0xC0))})  # fmt: skip
# uictl's keys (the Commodore's codes) as the F256K's keys, by the names of
# MAME's matrix ("_" for a space): what uilib reads as that key
F256_KEYS = {
    0x0D: "ENTER", 0x03: "RUN/STOP", 0x20: "SPACE", 0x91: "↑", 0x11: "↓",
    0x9D: "←", 0x1D: "RIGHT", 0x13: "HOME", 0x93: "CTRL+HOME", 0x14: "DEL",
    0x94: "L_SHIFT+DEL", 0x09: "TAB", 0x18: "L_SHIFT+TAB", 0x85: "F1",
    0x89: "L_SHIFT+F1", 0x86: "F3", 0x8A: "L_SHIFT+F3", 0x87: "F5",
    0x8B: "L_SHIFT+F5", 0x88: "F7", 0x8C: "L_SHIFT+F7", 0x04: "L_SHIFT+HOME",
    0x82: "CTRL+↑", 0x02: "CTRL+↓", 0xA0: "SPACE",
}  # fmt: skip
# (shift-$a0, PETSCII's shifted space, is shift with space: the kernel gives $20)
# the signs typed with shift, and the key they are on
F256_SHIFTED = dict(zip('!@#$%^&*()_+{}:"<>?', "1234567890-=[];',./"))
F256_MODIFIERS = {1: "L_SHIFT", 2: "ALT", 4: "CTRL"}


class F256:
    """MAME's F256K, started with the program on a copy of an SD card
    image (by its name, which SuperBASIC's "/-" runs).  MAME's Lua script
    (tools/f256ctl.lua) takes uictl's commands through two named pipes and
    runs the machine only when a command lets it, as the Picocomputer's
    emulator does: a wait runs frames until the screen has the text, a key
    until the screen stops changing.  The keys are pressed on the
    keyboard's matrix, so uilib reads them as from the keyboard."""

    FRAMES = 10  # frames between two looks at the screen
    PC_KEYS = True  # End, Page Up, Page Down (shift-HOME, CTRL with up, down)
    CBM_KEYS = False  # C= with a letter types a graphics character

    def __init__(self, program, timeout, mame, roms, sdcard):
        self.timeout = timeout
        # (MAME runs in a directory of its own)
        if os.sep in mame:
            mame = os.path.abspath(mame)
        program, roms, sdcard = (os.path.abspath(p) for p in (program, roms, sdcard))
        self.dir = tempfile.mkdtemp(prefix="uictl-f256.")
        atexit.register(shutil.rmtree, self.dir, True)
        image = os.path.join(self.dir, "sd.img")
        shutil.copy(sdcard, image)
        rc = os.path.join(self.dir, "mtools.rc")
        with open(rc, "w") as f:
            f.write(f'drive f: file="{image}" partition=1 exclusive\n')
        name = os.path.basename(program)
        # the card's files out of the copy: the program alone, as on a
        # Commodore's test disk
        mtools = dict(os.environ, MTOOLSRC=rc)
        listing = subprocess.run(
            ["mdir", "-a", "-b", "f:"], env=mtools, capture_output=True, text=True
        ).stdout.split("\n")
        for entry in filter(None, listing):
            deleted = subprocess.run(["mdel", entry], env=mtools, capture_output=True)
            if deleted.returncode != 0:
                subprocess.run(["mdeltree", entry], env=mtools, capture_output=True)
        subprocess.run(
            ["mcopy", "-n", "-o", program, "f:" + name],
            env=dict(os.environ, MTOOLSRC=rc),
            check=True,
        )
        cmd = os.path.join(self.dir, "cmd")
        reply = os.path.join(self.dir, "reply")
        os.mkfifo(cmd)
        os.mkfifo(reply)
        lua = os.path.join(os.path.dirname(os.path.abspath(__file__)), "f256ctl.lua")
        self.proc = subprocess.Popen(
            [mame, "f256k", "-rompath", roms, "-cfg_directory", "cfg",
             "-nvram_directory", "nvram", "-harddisk", image, "-nothrottle",
             "-video", "none", "-sound", "none", "-skip_gameinfo",
             "-autoboot_script", lua],
            cwd=self.dir,
            env=dict(os.environ, UICTL_CMD=cmd, UICTL_REPLY=reply, SDL_VIDEODRIVER="dummy"),
            stdin=subprocess.DEVNULL,
            stdout=subprocess.DEVNULL,
            stderr=subprocess.DEVNULL,
        )  # fmt: skip
        self.cmd = open(cmd, "w")
        self.reply = open(reply)
        self.link = self
        # the kernel's start, then SuperBASIC's "/- name", which runs the
        # program (named as it is, so that the file picker finds it, as on
        # a Commodore's disk)
        self._command("run 180")
        stem = os.path.splitext(name)[0]
        typed = ["/", "-", "SPACE"] + [F256_SHIFTED.get(c, c).upper() for c in stem]
        self._command("keys " + " ".join(typed) + " ENTER")

    def _command(self, text):
        """The answer after "ok"."""
        self.cmd.write(text + "\n")
        self.cmd.flush()
        line = self.reply.readline()
        if not line:
            raise TestError("the emulator ended")
        if line.startswith("fail"):
            raise TestError(f"the emulator: {line[4:].strip()}")
        return line[2:].strip()

    def screen(self):
        data = bytes.fromhex(self._command("screen"))
        rows = []
        for row in range(F256_ROWS):
            cells = data[row * F256_COLUMNS : (row + 1) * F256_COLUMNS]
            rows.append(
                "".join(
                    F256_BOX.get(c, chr(c) if 32 <= c < 127 else ".") for c in cells
                )
            )
        return rows

    def keys(self, codes, mods=0):
        held = [name for bit, name in F256_MODIFIERS.items() if mods & bit]
        words = []
        for code in codes:
            if code in F256_KEYS:
                combo = held + [F256_KEYS[code]]
            else:
                char = ascii_char(code)
                if char.isupper():
                    combo = held + ["L_SHIFT", char]
                elif char in F256_SHIFTED:
                    combo = held + ["L_SHIFT", F256_SHIFTED[char]]
                else:
                    combo = held + [char.upper()]
            words.append("+".join(combo))
        self._command("keys " + " ".join(words))
        self.settle()

    def settle(self):
        last = None
        for _ in range(int(self.timeout * 60 / self.FRAMES)):
            now = self.screen()
            if now == last:
                return
            last = now
            self._command(f"run {self.FRAMES}")

    def has(self, text):
        return any(text in row for row in self.screen())

    def wait(self, text):
        for _ in range(int(self.timeout * 60 / self.FRAMES)):
            if self.has(text):
                self.settle()
                return
            self._command(f"run {self.FRAMES}")
        raise TestError(f"the screen did not show {text!r} in {self.timeout} seconds")

    def ended(self):
        # the kernel starts the machine again: SuperBASIC's screen
        self.wait("SuperBASIC")

    def quit(self):
        try:
            self._command("quit")
        except (TestError, OSError):
            pass
        self.proc.wait()
        shutil.rmtree(self.dir, ignore_errors=True)


class Machine:
    PC_KEYS = False
    CBM_KEYS = True

    def __init__(self, link, timeout, screen=None, kind="c64"):
        self.link = link
        self.timeout = timeout
        self.screen_at = screen
        self.kind = kind
        self.kernal = KERNALS[kind]

    def geometry(self):
        """The screen's address, columns, rows and bytes from a row to the next."""
        if self.kind == "mega65":
            regs = self.link.read(VIC4 + 0x58, 0x24)
            step = regs[0] | regs[1] << 8  # $d058: LINESTEP
            columns = regs[6]  # $d05e: CHRCOUNT
            base = regs[8] | regs[9] << 8 | regs[10] << 16  # $d060: SCRNPTR
            rows = regs[0x23] + 1  # $d07b: DISPROWS
            return (
                (self.screen_at if self.screen_at is not None else base),
                columns,
                rows,
                step,
            )
        if self.screen_at is not None:
            return self.screen_at, WIDTH, HEIGHT, WIDTH
        if self.kind == "plus4":
            return PLUS4_SCREEN, WIDTH, HEIGHT, WIDTH
        bank = 3 - (self.link.read(0xDD00, 1)[0] & 3)
        return (
            bank * 0x4000 + (self.link.read(0xD018, 1)[0] >> 4) * 0x400,
            WIDTH,
            HEIGHT,
            WIDTH,
        )

    def screen(self):
        base, columns, rows, step = self.geometry()
        data = self.link.read(base, step * rows)
        return [
            screen_text(data[row * step : row * step + columns]) for row in range(rows)
        ]

    def keys(self, codes, mods=0):
        """Types the keys with the modifier keys held; returns when they were read
        and the screen stopped changing."""
        shflag = self.kernal["shflag"]
        if shflag is None:
            held = [MATRIX[bit] for bit in sorted(MATRIX) if mods & bit]
            self.link.write(VIRTUAL_KEYS, held + [NO_KEY] * (3 - len(held)))
        for start in range(0, len(codes), BUFFER):
            row = codes[start : start + BUFFER]
            if shflag is not None:
                self.link.write(shflag, [mods])
            self.link.write(self.kernal["keyd"], row)
            self.link.write(self.kernal["ndx"], [len(row)])
            end = time.monotonic() + self.timeout
            while self.link.read(self.kernal["ndx"], 1)[0] != 0:
                if time.monotonic() > end:
                    raise TestError(
                        f"the program did not read its keys in {self.timeout} seconds"
                    )
                time.sleep(0.1)
        if shflag is not None:
            self.link.write(shflag, [0])
        elif mods:
            self.link.write(VIRTUAL_KEYS, [NO_KEY] * 3)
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

    def ended(self):
        self.wait("ready.")

    def wait(self, text):
        end = time.monotonic() + self.timeout
        while not self.has(text):
            if time.monotonic() > end:
                raise TestError(
                    f"the screen did not show {text!r} in {self.timeout} seconds"
                )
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
    if command == "pc":
        return run_line(machine, rest, out) if machine.PC_KEYS else True
    if command == "cbm":
        return run_line(machine, rest, out) if machine.CBM_KEYS else True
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
    elif command == "ended":
        machine.ended()
    elif command == "sleep":
        time.sleep(float(rest))
    elif command == "quit":
        machine.link.quit()
        return False
    else:
        raise TestError(f"no such command: {command}")
    return True


def main():
    parser = argparse.ArgumentParser(
        description="type keys into a uilib program on a C64, Plus/4, MEGA65, Picocomputer or F256 and read its screen"
    )
    parser.add_argument("machine", choices=["vice", "c64u", "xemu", "rp6502", "f256"])
    parser.add_argument("--rom", help="rp6502: the program's ROM file; f256: its .pgz")
    parser.add_argument(
        "--mame",
        default=os.environ.get("F256_MAME", "f256"),
        help="f256: the MAME that has the f256k machine (F256_MAME)",
    )
    parser.add_argument(
        "--roms",
        default=os.environ.get("F256_ROMS"),
        help="f256: the directory of its ROM set, f256k.zip (F256_ROMS)",
    )
    parser.add_argument(
        "--sdcard",
        default=os.environ.get("F256_SDCARD"),
        help="f256: an SD card image with a FAT32 partition, copied (F256_SDCARD)",
    )
    parser.add_argument(
        "--socket", help="Xemu's monitor: the path of its socket (-uartmon)"
    )
    parser.add_argument(
        "--host", default="127.0.0.1", help="VICE's monitor: its address"
    )
    parser.add_argument(
        "--port", type=int, default=6502, help="VICE's monitor: its port (6502)"
    )
    parser.add_argument(
        "--kind",
        choices=["c64", "plus4"],
        default="c64",
        help="VICE's machine: c64 (x64sc, x128) or plus4 (xplus4)",
    )
    parser.add_argument(
        "--timeout", type=float, default=30, help="seconds for a wait (30)"
    )
    parser.add_argument(
        "--screen",
        type=lambda s: int(s, 16),
        help="screen memory (hex); else from the VIC-II",
    )
    parser.add_argument(
        "script", nargs="?", help="a file of commands; the standard input without it"
    )
    args = parser.parse_args()
    lines = open(args.script, encoding="ascii") if args.script else sys.stdin
    number = 0
    try:
        machine = None
        if args.machine == "rp6502":
            if not args.rom:
                raise TestError("rp6502 needs --rom")
            machine = Rp6502(args.rom, args.timeout)
        elif args.machine == "f256":
            if not (args.rom and args.roms and args.sdcard):
                raise TestError("f256 needs --rom, --roms and --sdcard")
            machine = F256(args.rom, args.timeout, args.mame, args.roms, args.sdcard)
        elif args.machine == "vice":
            link = Vice(args.host, args.port, args.timeout)
        elif args.machine == "c64u":
            link = Ultimate()
        else:
            if not args.socket:
                raise TestError("xemu needs --socket")
            link = Xemu(args.socket, args.timeout)
        if machine is None:
            kind = "mega65" if args.machine == "xemu" else args.kind
            machine = Machine(link, args.timeout, args.screen, kind)
        for number, line in enumerate(lines, 1):
            if not run_line(machine, line):
                break
    except (TestError, OSError) as error:
        print(f"uictl: line {number}: {error}", file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
