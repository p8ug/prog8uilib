; uilib for the Commodore machines: they share the PETSCII screen codes.
; Imported by the uilib_platform.p8 of each Commodore target.
;
; The Commander X16 can be ISO instead (ISO-8859-15): a program built with
; p8c's -encoding iso, whose strings, uilib's too, are ISO then.  uilib.ISO
; is true there, and init() switches the screen to the ISO character set
; (txt.iso()).  The ISO font has no box lines, no reversed characters for
; every character, and no shade: the boxes are of +, - and |, and reverse
; video swaps the colours (the platform's set_cell()).
uilib {
%option merge

    ; the program is ISO: built with -encoding iso, on the X16
    const bool ISO = sys.target == 16 and 'a' == $61
    ; the screen has Latin-1's characters: with the X16's ISO font
    const bool LATIN1 = ISO

    ; shade and block characters, e.g. for a window's shadow
    const ubyte GLYPH_SHADE = if ISO $b7 else $66       ; middle dot; checkerboard
    const ubyte GLYPH_BLOCK = if ISO $23 else $a0       ; #; reverse space

    ; box drawing themes, in screen codes
    ; middle of character cells
    ^^Theme petscii_theme1 = [$70, $6e, $6d, $7d, $40, $40, $5d, $5d, $72, $71, $6b, $73, $5b]
    ; lines closer to inside, no sub-windows?
    ^^Theme petscii_theme2 = [$6c, $7b, $7c, $7e, $62, $e2, $e1, $61, $72, $71, $6b, $73, $5b]
    ; full 8x8 bitmap (inverse space)
    ^^Theme petscii_theme3 = [$a0, $a0, $a0, $a0, $a0, $a0, $a0, $a0, $a0, $a0, $a0, $a0, $a0]
    ; skinny lines no corners
    ^^Theme petscii_theme4 = [$20, $20, $20, $20, $64, $63, $67, $65, $20, $20, $20, $20, $20]
    ; rounded corners, upper/graphics only
    ^^Theme petscii_theme5 = [$55, $49, $4a, $4b, $40, $40, $5d, $5d, $72, $71, $6b, $73, $5b]
    ; only the top and bottom lines
    ^^Theme petscii_theme_nosides = [$20, $20, $20, $20, $40, $40, $20, $20, $20, $20, $20, $20, $20]
    ; plain characters that every character set has
    ^^Theme petscii_theme_ascii = [$2b, $2b, $2b, $2b, $2d, $2d, $5d, $5d, $2b, $2b, $2b, $2b, $2b]

    ; (the X16's init_platform() points them at its ISO themes)
    ^^Theme theme1 = petscii_theme1
    ^^Theme theme2 = petscii_theme2
    ^^Theme theme3 = petscii_theme3
    ^^Theme theme4 = petscii_theme4
    ^^Theme theme5 = petscii_theme5
    ^^Theme theme_nosides = petscii_theme_nosides
    ^^Theme theme_ascii = petscii_theme_ascii
    alias theme_default = theme1

    ; End, Page Up and Page Down: the X16's PC keyboard has them
    const bool PC_KEYS = sys.target == 16

    ; the X16's banked RAM is always there: the screen under menus, the
    ; file picker's names and the editor's text (the page store:
    ; src/store/cx16/uilib_editstore.p8) go there, not in the main memory
    ; (USE_XMEM's default).  The others' REU is not: uilib uses it only
    ; when asked.
    const bool XMEM_ALWAYS = sys.target == 16

    ; a cell's character and colour, and the screen's size
    alias get_char = txt.getchr
    alias get_color = txt.getclr
    alias text_columns = txt.width
    alias text_rows = txt.height

    ; what the machine needs when the program is done with the library:
    ; nothing
    sub done_platform() {
    }

    ; converts a character of a string to a screen code: PETSCII's are
    ; converted, ISO's are the screen codes themselves
    inline sub screen_char(ubyte ch) -> ubyte {
        if ISO
            return ch
        return txt.petscii2scr(ch)
    }

    ; reverse video: the screen code's high bit, the colour stays.  In ISO
    ; the colour gets REVERSED instead, and the platform's set_cell()
    ; swaps the foreground and the background.
    const ubyte REVERSE_BIT = if ISO 0 else $80
    const ubyte REVERSED = $80

    ; a colour with its foreground ink (0-15), the background kept: the
    ; foreground is the low nibble here
    inline sub ink_color(ubyte color, ubyte ink) -> ubyte {
        return (color & $f0) | ink
    }
    inline sub ink_of(ubyte color) -> ubyte {
        return color & 15
    }

    ; a background per cell: the X16's (the colour byte's high nibble), not
    ; the others'.  cell_color() is the colour byte that restore_cell()
    ; takes for a foreground ink and a background (paper) ink, 0-15: the
    ; ink alone where there is no background per cell.
    const bool HAS_CELL_BACKGROUND = sys.target == 16
    inline sub cell_color(ubyte ink, ubyte paper) -> ubyte {
        if HAS_CELL_BACKGROUND
            return (paper << 4) | ink
        return ink
    }
    ; and a colour byte's background ink (0 without)
    inline sub paper_of(ubyte color) -> ubyte {
        if HAS_CELL_BACKGROUND
            return color >> 4
        return 0
    }

    ; the save stack under the C64's BASIC or KERNAL ROM
    ; (uilib_features.SAVE_AT from $a000): around each of its rows the ROMs
    ; are off (RAM, with the I/O for the colours) and interrupts held, whose
    ; vectors are under the KERNAL too.  Nothing elsewhere.
    const bool SAVE_UNDER_ROM = sys.target == 64 and uilib_features.SAVE_AT >= $a000
    ubyte save_banks
    sub save_ram(bool on) {
        if SAVE_UNDER_ROM {
            if on {
                sys.set_irqd()
                save_banks = @($01)
                @($01) = (save_banks & $f8) | 5
            } else {
                @($01) = save_banks
                sys.clear_irqd()
            }
        }
    }

    inline sub reverse_color(ubyte color) -> ubyte {
        if ISO
            return color | REVERSED
        return color
    }

    ; waits for a key and returns it as one of the KEY_ constants, or as
    ; the character typed.  The KEY_ constants are the Commodore's own
    ; codes, and ESC (Commander X16, MEGA65, Plus/4) counts as STOP.
    ; Sets key_mods to the modifier keys held as it was read (the
    ; platform's key_modifiers()), and gives a letter typed with C= or
    ; CTRL as the letter.
    ; While it waits it calls the program's idle_routine
    ; (uilib_features.USE_IDLE), and reads the mouse (MOUSE: KEY_MOUSE).
    sub getkey() -> ubyte {
        ubyte key
        if uilib_features.USE_IDLE or MOUSE or KEY_ROUTINE {
            repeat {
                idle()
                key = pollkey()
                if key != 0
                    return key
            }
        }
        if KEYBOARD
            return scanned_key()
        key = txt.waitkey()
        key_mods = key_modifiers()
        return kernal_key(key)
    }

    ; a key as getkey() gives it, or 0 when none was typed: it does not wait
    sub pollkey() -> ubyte {
        ubyte key
        if KEY_ROUTINE {
            key = routine_key()
            if key != 0
                return key
        }
        if MOUSE {
            key = mouse_key()
            if key != 0
                return key
        }
        if KEYBOARD
            return scanned_poll()
        key = cbm.GETIN2()
        if key == 0
            return 0
        key_mods = key_modifiers()
        return kernal_key(key)
    }

    ; a key from the KERNAL's buffer, with key_mods set
    sub kernal_key(ubyte key) -> ubyte {
        if key == $1b
            return KEY_ESCAPE
        ubyte moved = home_end_key(key)
        if moved != 0
            return moved
        return command_letter(key)
    }

    ; the next key from the keyboard scanner (KEYBOARD), with key_mods the
    ; modifiers held when it went down.  On the two cursor keys of the
    ; C64, VIC-20 and C128 right shift gives the other direction and left
    ; shift is MOD_SHIFT (it selects); on the other keys either shift is
    ; MOD_SHIFT, and right shift is MOD_RSHIFT too.  A letter with C= or
    ; CTRL is the letter, and ESC (the X16) is STOP.
    ; (The scanner leaves the KERNAL's buffer empty; a key put there by a
    ; program or an emulator is read too, with the modifiers in the
    ; KERNAL's SHFLAG ($028d), which only a program writes while the
    ; scanner runs: a test can put a key there with C= "held".)
    sub scanned_key() -> ubyte {
        repeat {
            ubyte key = scanned_poll()
            if key != 0
                return key
        }
    }

    ; the same without waiting: 0 when no key was typed
    sub scanned_poll() -> ubyte {
        ubyte typed, key, mods = keyboard.get()
        if key == 0 {
            ; a key put in the KERNAL's buffer (by a program, or by
            ; VICE's -keybuf) still counts, with the modifiers in
            ; SHFLAG (0 unless a program put some there)
            typed = cbm.GETIN2()
            if typed != 0 {
                key_mods = key_modifiers()
                return kernal_key(typed)
            }
            return 0
        }
        if typed == $1b
            typed = KEY_ESCAPE
        key_mods = mods & (MOD_SHIFT | MOD_CBM | MOD_CTRL | MOD_RSHIFT)
        ; (the X16 has four cursor keys of its own)
        if sys.target != 16 and (key == KEY_RIGHT or key == KEY_DOWN) {
            key_mods &= ~MOD_RSHIFT
            if mods & keyboard.SHIFT_RIGHT != 0
                return key | $80            ; left, up
            return key
        }
        if mods & keyboard.SHIFT_RIGHT != 0
            key_mods |= MOD_SHIFT
        ; (CTRL-Home and CTRL-End type nothing in the X16's tables: the key
        ; itself says which)
        ubyte moved = home_end_key(key)
        if moved != 0
            return moved
        if mods & MOD_COMMAND != 0 {
            ; CTRL-I and CTRL-X stay Tab and back-Tab
            if typed == KEY_TAB or typed == KEY_BACKTAB
                return typed
            if key >= 'a' and key <= 'z'
                return key
        }
        if typed != 0
            return typed
        return 0
    }

    ; Home or End with a modifier that makes it another key, without that
    ; modifier in key_mods: CTRL-Home is CLR, CTRL-End and C=-Home (or
    ; C=-CLR) the end of the text (KEY_BOTTOM).  0 for any other key.
    sub home_end_key(ubyte key) -> ubyte {
        if key == KEY_HOME or key == KEY_CLR {
            if key_mods & MOD_CBM != 0 {
                key_mods &= ~MOD_CBM
                return KEY_BOTTOM
            }
            if key == KEY_HOME and key_mods & MOD_CTRL != 0 {
                key_mods &= ~MOD_CTRL
                return KEY_CLR
            }
        }
        if PC_KEYS and key == KEY_END and key_mods & MOD_CTRL != 0 {
            key_mods &= ~MOD_CTRL
            return KEY_BOTTOM
        }
        return 0
    }

    ; the C= graphics code of each letter, 'a' to 'z': the same in the
    ; KERNALs of the C64, VIC-20, C128 and Plus/4
    ubyte[26] cbm_letters = [$b0, $bf, $bc, $ac, $b1, $bb, $a5, $b4, $a2, $b5, $a1, $b6, $a7,
                             $aa, $b9, $af, $ab, $b2, $ae, $a3, $b8, $be, $b3, $bd, $b7, $ad]

    ; the graphics character that C= and a letter type on a Commodore
    ; keyboard (the letter, with MOD_CBM, from getkey()), else 0
    sub cbm_graphic(ubyte key) -> ubyte {
        if key_mods & MOD_CBM != 0 {
            key = fold_case(key)
            if key >= 'a' and key <= 'z'
                return cbm_letters[key - 'a']
        }
        return 0
    }

    ; a key typed with C= or CTRL held as its letter, else the key
    sub command_letter(ubyte key) -> ubyte {
        ; (in ISO, Alt gives the letter itself)
        if not ISO and key_mods & MOD_CBM != 0 {
            ubyte i
            for i in 0 to len(cbm_letters) - 1 {
                if cbm_letters[i] == key
                    return 'a' + i
            }
        }
        if key_mods & MOD_CTRL != 0 {
            ; CTRL with a letter gives the letter's place in the alphabet
            ; (1 to 26); Tab and back-Tab are CTRL-I and CTRL-X on the
            ; machines without them
            if key >= 1 and key <= 26 and key != KEY_TAB and key != KEY_BACKTAB
                return key + ('a' - 1)
        }
        ; (a machine whose KERNAL gives the letter itself with C= held)
        if key_mods & MOD_COMMAND != 0
            return fold_case(key)
        return key
    }

    ; a letter in the case that a hotkey is compared in: PETSCII
    ; shifted letters ($c1-$da) become unshifted ($41-$5a); in ISO
    ; uppercase becomes lowercase.
    sub fold_case(ubyte ch) -> ubyte {
        if ISO {
            if ch >= 'A' and ch <= 'Z'
                return ch | $20
            return ch
        }
        if ch >= $c1 and ch <= $da
            return ch & $7f
        return ch
    }
}
