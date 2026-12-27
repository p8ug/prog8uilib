; uilib_term's glyphs on the Picocomputer: its font is code page 437, which
; has them all but ≠ and the round corners (uilib_term.p8's G_ numbers; 0
; is '?')
uilib {
%option merge

    ubyte[TERM_GLYPHS + 1] term_glyphs = [
        $3f,
        $c4, $b3, $da, $bf, $c0, $d9, $c3, $b4, $c2, $c1, $c5,     ; ─ │ ┌ ┐ └ ┘ ├ ┤ ┬ ┴ ┼
        $cd, $ba, $c9, $bb, $c8, $bc, $cc, $b9, $cb, $ca, $ce,     ; ═ ║ ╔ ╗ ╚ ╝ ╠ ╣ ╦ ╩ ╬
        $b0, $b1, $b2, $db, $df, $dc, $dd, $de,                   ; ░ ▒ ▓ █ ▀ ▄ ▌ ▐
        $18, $19, $1a, $1b, $04, $07, $e3, $f3, $f2, $21, $fe,     ; ↑ ↓ → ← ♦ • π ≤ ≥ ! ■
        $da, $bf, $c0, $d9                                        ; ╭ ╮ ╰ ╯: ┌ ┐ └ ┘
    ]

    ; a glyph's screen code
    sub term_glyph(ubyte g) -> ubyte {
        return term_glyphs[g]
    }
}
