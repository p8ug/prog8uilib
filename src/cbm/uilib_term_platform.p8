; uilib_term's glyphs on the Commodore machines: the screen codes of the
; lines, blocks and the like that the terminal draws for DEC line drawing,
; code page 437 and UTF-8 (uilib_term.p8's G_ numbers; 0 is '?').  The
; lowercase set has single lines only, the half blocks and a checkerboard,
; and ↑ and ←: the rest are the nearest, or ncurses's ASCII for them.  The
; X16's ISO font has no lines: ASCII there.
uilib {
%option merge

    ubyte[TERM_GLYPHS + 1] term_glyphs_petscii = [
        $3f,
        $40, $5d, $70, $6e, $6d, $7d, $6b, $73, $72, $71, $5b,     ; ─ │ ┌ ┐ └ ┘ ├ ┤ ┬ ┴ ┼
        $40, $5d, $70, $6e, $6d, $7d, $6b, $73, $72, $71, $5b,     ; the double ones: single
        $66, $66, $e6, $a0, $e2, $62, $61, $e1,                   ; ░ ▒ ▓ █ ▀ ▄ ▌ ▐
        $1e, $16, $3e, $1f, $2b, $2a, $2a, $3c, $3e, $21, $a0,     ; ↑ v > ← + * * < > ! █
        $70, $6e, $6d, $7d                                        ; ╭ ╮ ╰ ╯: ┌ ┐ └ ┘
    ]
    ubyte[TERM_GLYPHS + 1] term_glyphs_iso = [
        $3f,
        $2d, $7c, $2b, $2b, $2b, $2b, $2b, $2b, $2b, $2b, $2b,     ; - | +
        $3d, $7c, $2b, $2b, $2b, $2b, $2b, $2b, $2b, $2b, $2b,     ; = | +
        $b7, $3a, $23, $23, $23, $23, $23, $23,                   ; · : # # # # # #
        $5e, $76, $3e, $3c, $2b, $2a, $2a, $3c, $3e, $21, $23,     ; ^ v > < + * * < > ! #
        $2b, $2b, $2b, $2b
    ]

    ; a glyph's screen code
    sub term_glyph(ubyte g) -> ubyte {
        if ISO
            return term_glyphs_iso[g]
        return term_glyphs_petscii[g]
    }
}
