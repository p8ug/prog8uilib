; uilib for the Commodore machines: they share the PETSCII screen codes.
; Imported by the uilib_platform.p8 of each Commodore target.
uilib {
%option merge

    ; shade and block characters, e.g. for a window's shadow
    const ubyte GLYPH_SHADE = $66       ; checkerboard
    const ubyte GLYPH_BLOCK = $a0       ; reverse space

    ; box drawing themes, in screen codes.
    ; middle of character cells
    ^^Theme theme1 = [$70, $6e, $6d, $7d, $40, $40, $5d, $5d, $72, $71, $6b, $73, $5b]
    ; lines closer to inside, no sub-windows?
    ^^Theme theme2 = [$6c, $7b, $7c, $7e, $62, $e2, $e1, $61, $72, $71, $6b, $73, $5b]
    ; full 8x8 bitmap (inverse space)
    ^^Theme theme3 = [$a0, $a0, $a0, $a0, $a0, $a0, $a0, $a0, $a0, $a0, $a0, $a0, $a0]
    ; skinny lines no corners
    ^^Theme theme4 = [$20, $20, $20, $20, $64, $63, $67, $65, $20, $20, $20, $20, $20]
    ; rounded corners, upper/graphics only
    ^^Theme theme5 = [$55, $49, $4a, $4b, $40, $40, $5d, $5d, $72, $71, $6b, $73, $5b]
    ; only the top and bottom lines
    ^^Theme theme_nosides = [$20, $20, $20, $20, $40, $40, $20, $20, $20, $20, $20, $20, $20]
    ; plain characters that every character set has
    ^^Theme theme_ascii = [$2b, $2b, $2b, $2b, $2d, $2d, $5d, $5d, $2b, $2b, $2b, $2b, $2b]

    alias theme_default = theme1

    ; converts a character of a string (PETSCII) to a screen code
    alias screen_char = txt.petscii2scr

    ; reverse video: the screen code's high bit, the colour stays
    const ubyte REVERSE_BIT = $80

    inline sub reverse_color(ubyte color) -> ubyte {
        return color
    }

    ; waits for a key and returns it as one of the KEY_ constants, or as
    ; the character typed.  The KEY_ constants are the Commodore's own
    ; codes, and ESC (Commander X16, MEGA65, Plus/4) counts as STOP.
    ; Sets key_mods to the modifier keys held as it was read (the
    ; platform's key_modifiers()), and gives a letter typed with C= or
    ; CTRL as the letter.
    sub getkey() -> ubyte {
        if KEYBOARD
            return scanned_key()
        ubyte key = txt.waitkey()
        key_mods = key_modifiers()
        if key == $1b
            key = KEY_ESCAPE
        return command_letter(key)
    }

    ; the next key from the keyboard scanner (KEYBOARD), with key_mods the
    ; modifiers held when it went down.  On the two cursor keys right
    ; shift gives the other direction and left shift is MOD_SHIFT (it
    ; selects); on the other keys either shift is MOD_SHIFT, and right
    ; shift is MOD_RSHIFT too.  A letter with C= or CTRL is the letter.
    ; (The scanner leaves the KERNAL's buffer empty; a key put there by a
    ; program or an emulator is read too, with the modifiers in the
    ; KERNAL's SHFLAG ($028d), which only a program writes while the
    ; scanner runs: a test can put a key there with C= "held".)
    sub scanned_key() -> ubyte {
        repeat {
            ubyte typed, key, mods = keyboard.get()
            if key == 0 {
                ; a key put in the KERNAL's buffer (by a program, or by
                ; VICE's -keybuf) still counts, with the modifiers in
                ; SHFLAG (0 unless a program put some there)
                typed = cbm.GETIN2()
                if typed != 0 {
                    key_mods = key_modifiers()
                    return command_letter(typed)
                }
                continue
            }
            key_mods = mods & (MOD_SHIFT | MOD_CBM | MOD_CTRL | MOD_RSHIFT)
            if key == KEY_RIGHT or key == KEY_DOWN {
                key_mods &= ~MOD_RSHIFT
                if mods & keyboard.SHIFT_RIGHT != 0
                    return key | $80            ; left, up
                return key
            }
            if mods & keyboard.SHIFT_RIGHT != 0
                key_mods |= MOD_SHIFT
            if mods & MOD_COMMAND != 0 {
                ; CTRL-I and CTRL-X stay Tab and back-Tab
                if typed == KEY_TAB or typed == KEY_BACKTAB
                    return typed
                if key >= 'a' and key <= 'z'
                    return key
            }
            if typed != 0
                return typed
        }
    }

    ; the C= graphics code of each letter, 'a' to 'z': the same in the
    ; KERNALs of the C64, VIC-20, C128 and Plus/4
    ubyte[26] cbm_letters = [$b0, $bf, $bc, $ac, $b1, $bb, $a5, $b4, $a2, $b5, $a1, $b6, $a7,
                             $aa, $b9, $af, $ab, $b2, $ae, $a3, $b8, $be, $b3, $bd, $b7, $ad]

    ; a key typed with C= or CTRL held as its letter, else the key
    sub command_letter(ubyte key) -> ubyte {
        if key_mods & MOD_CBM != 0 {
            ubyte i
            for i in 0 to len(cbm_letters) - 1 {
                if cbm_letters[i] == key
                    return 'a' + i
            }
        }
        if key_mods & MOD_CTRL != 0 {
            ; CTRL with a letter gives the letter's code - $40; Tab and
            ; back-Tab are CTRL-I and CTRL-X on the machines without them
            if key >= 1 and key <= 26 and key != KEY_TAB and key != KEY_BACKTAB
                return key + $40
        }
        ; (a machine whose KERNAL gives the letter itself with C= held)
        if key_mods & MOD_COMMAND != 0
            return fold_case(key)
        return key
    }

    ; a letter in the case that a hotkey is compared in: PETSCII
    ; shifted letters ($c1-$da) become unshifted ($41-$5a).
    sub fold_case(ubyte ch) -> ubyte {
        if ch >= $c1 and ch <= $da
            return ch & $7f
        return ch
    }
}
