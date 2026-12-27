#!/usr/bin/env python3
"""tools/termglyphs.py: the terminal's glyph tables (src/uilib_term.p8): a
glyph's number for each character of DEC line drawing, code page 437 and
U+2500-U+259F.  A value below $80 is a
glyph (0: none, '?'), from $a0 a Latin-1 character.  Prints the G_
constants and the tables, to paste into src/uilib_term.p8; a new glyph
also needs its screen code in each uilib_term_platform.p8."""

import unicodedata

G = [
    None,
    "H",
    "V",
    "DR",
    "DL",
    "UR",
    "UL",
    "VR",
    "VL",
    "HD",
    "HU",
    "VH",
    "DH",
    "DV",
    "DDR",
    "DDL",
    "DUR",
    "DUL",
    "DVR",
    "DVL",
    "DHD",
    "DHU",
    "DVH",
    "LIGHT",
    "MEDIUM",
    "DARK",
    "FULL",
    "UPPER",
    "LOWER",
    "LEFT",
    "RIGHT",
    "UP",
    "DOWN",
    "RIGHTA",
    "LEFTA",
    "DIAMOND",
    "BULLET",
    "PI",
    "LE",
    "GE",
    "NE",
    "SQUARE",
    "RDR",
    "RDL",
    "RUR",
    "RUL",
]
N = {name: i for i, name in enumerate(G) if name}
SHAPES = {
    frozenset("LR"): "H",
    frozenset("UD"): "V",
    frozenset("DR"): "DR",
    frozenset("DL"): "DL",
    frozenset("UR"): "UR",
    frozenset("UL"): "UL",
    frozenset("UDR"): "VR",
    frozenset("UDL"): "VL",
    frozenset("LRD"): "HD",
    frozenset("LRU"): "HU",
    frozenset("UDLR"): "VH",
    frozenset("L"): "H",
    frozenset("R"): "H",
    frozenset("U"): "V",
    frozenset("D"): "V",
}


def box(cp):
    name = unicodedata.name(chr(cp))
    words = name.replace("BOX DRAWINGS ", "").split()
    if "ARC" in words:
        d = frozenset(w[0] for w in words if w in ("UP", "DOWN", "LEFT", "RIGHT"))
        return {
            frozenset("DR"): "RDR",
            frozenset("DL"): "RDL",
            frozenset("UR"): "RUR",
            frozenset("UL"): "RUL",
        }[d]
    if "DIAGONAL" in words:
        return None
    d = set()
    for w in words:
        if w in ("UP", "DOWN", "LEFT", "RIGHT"):
            d.add(w[0])
        elif w == "HORIZONTAL":
            d |= {"L", "R"}
        elif w == "VERTICAL":
            d |= {"U", "D"}
    shape = SHAPES[frozenset(d)]
    return ("D" + shape) if "DOUBLE" in words and "DASH" not in words else shape


BLOCKS = {
    0x2580: "UPPER",
    0x2581: "LOWER",
    0x2582: "LOWER",
    0x2583: "LOWER",
    0x2584: "LOWER",
    0x2585: "LOWER",
    0x2586: "FULL",
    0x2587: "FULL",
    0x2588: "FULL",
    0x2589: "FULL",
    0x258A: "FULL",
    0x258B: "LEFT",
    0x258C: "LEFT",
    0x258D: "LEFT",
    0x258E: "LEFT",
    0x258F: "LEFT",
    0x2590: "RIGHT",
    0x2591: "LIGHT",
    0x2592: "MEDIUM",
    0x2593: "DARK",
    0x2594: "UPPER",
    0x2595: "RIGHT",
    0x2596: "LOWER",
    0x2597: "LOWER",
    0x2598: "UPPER",
    0x2599: "FULL",
    0x259A: "MEDIUM",
    0x259B: "FULL",
    0x259C: "FULL",
    0x259D: "UPPER",
    0x259E: "MEDIUM",
    0x259F: "FULL",
}


def value(ch):
    """A Unicode character's value in a table."""
    cp = ord(ch)
    if 0x2500 <= cp <= 0x257F:
        g = box(cp)
        return N[g] if g else 0
    if cp in BLOCKS:
        return N[BLOCKS[cp]]
    other = {
        "↑": "UP",
        "↓": "DOWN",
        "→": "RIGHTA",
        "←": "LEFTA",
        "◆": "DIAMOND",
        "•": "BULLET",
        "π": "PI",
        "≤": "LE",
        "≥": "GE",
        "≠": "NE",
        "■": "SQUARE",
    }
    if ch in other:
        return N[other[ch]]
    if 0xA0 <= cp <= 0xFF:
        return cp
    return 0


def table(name, chars, per=16):
    vals = [value(c) for c in chars]
    print(f"    ubyte[{len(vals)}] {name} = [")
    for i in range(0, len(vals), per):
        part = ", ".join("$%02x" % v for v in vals[i : i + per])
        print(f"        {part}{',' if i + per < len(vals) else ''}")
    print("    ]")


for i, name in enumerate(G):
    if name:
        print(f"    const ubyte G_{name} = {i}")
print(f"    const ubyte TERM_GLYPHS = {len(G) - 1}")
# DEC special graphics, $60-$7e
dec = "◆▒\x00\x00\x00\x00°±\x00\x00┘┐┌└┼─────├┤┴┬│≤≥π≠£·"
dec = dec.replace("─────", "⎺⎻─⎼⎽")
DEC_FIX = {"⎺": "─", "⎻": "─", "⎼": "─", "⎽": "─"}
table("term_dec", [DEC_FIX.get(c, c) for c in dec])
cp437 = bytes(range(0x80, 0x100)).decode("cp437")
table("term_cp437", cp437)
table("term_u2500", [chr(c) for c in range(0x2500, 0x25A0)])
