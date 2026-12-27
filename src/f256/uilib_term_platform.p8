; uilib_term's glyphs on the F256: its font's lines (the double ones as
; its thick ones), round corners, shades, blocks, triangles for the arrows,
; and ncurses's ASCII for π ≤ ≥ ≠ (uilib_term.p8's G_ numbers; 0 is '?')
uilib {
%option merge

    ubyte[TERM_GLYPHS + 1] term_glyphs = [
        $3f,
        $96, $82, $a0, $a1, $a2, $a3, $9a, $9e, $9b, $9d, $9c,     ; ─ │ ┌ ┐ └ ┘ ├ ┤ ┬ ┴ ┼
        $ad, $ae, $a9, $aa, $ab, $ac, $a4, $a8, $a5, $a7, $a6,     ; the double ones: thick
        $12, $c7, $15, $07, $0c, $03, $89, $90,                   ; ░ ▒ ▓ █ ▀ ▄ ▌ ▐
        $fb, $f8, $fa, $f9, $fd, $e2, $2a, $3c, $3e, $21, $e0,     ; ▲ ▼ ► ◄ ♦ • * < > ! ■
        $bc, $bd, $be, $bf                                        ; ╭ ╮ ╰ ╯
    ]

    ; a glyph's screen code
    sub term_glyph(ubyte g) -> ubyte {
        return term_glyphs[g]
    }
}
