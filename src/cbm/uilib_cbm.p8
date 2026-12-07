; uilib for the Commodore machines: they share the PETSCII screen codes.
; Imported by the uilib_platform.p8 of each Commodore target.
uilib {
%option merge

    ; shade and block characters, e.g. for a window's shadow
    const ubyte GLYPH_SHADE = $66       ; checkerboard
    const ubyte GLYPH_BLOCK = $a0       ; reverse space

    ; box drawing themes, in screen codes.
    ; middle of character cells
    ^^Theme theme1 = [$70, $6e, $6d, $7d, $40, $40, $5d, $5d, $b2, $b1, $ab, $b3, $db]
    ; lines closer to inside, no sub-windows?
    ^^Theme theme2 = [$6c, $7b, $7c, $7e, $62, $e2, $e1, $61, $b2, $b1, $ab, $b3, $db]
    ; full 8x8 bitmap (inverse space)
    ^^Theme theme3 = [$a0, $a0, $a0, $a0, $a0, $a0, $a0, $a0, $a0, $a0, $a0, $a0, $a0]
    ; skinny lines no corners
    ^^Theme theme4 = [$20, $20, $20, $20, $64, $63, $67, $65, $20, $20, $20, $20, $20]
    ; rounded corners, upper/graphics only
    ^^Theme theme5 = [$55, $49, $4a, $4b, $40, $40, $5d, $5d, $b2, $b1, $ab, $b3, $db]
    ; only the top and bottom lines
    ^^Theme theme_nosides = [$20, $20, $20, $20, $40, $40, $20, $20, $20, $20, $20, $20, $20]
    ; plain characters that every character set has
    ^^Theme theme_ascii = [$2b, $2b, $2b, $2b, $2d, $2d, $5d, $5d, $2b, $2b, $2b, $2b, $2b]

    alias theme_default = theme1

    ; converts a character of a string (PETSCII) to a screen code
    alias screen_char = txt.petscii2scr
}
