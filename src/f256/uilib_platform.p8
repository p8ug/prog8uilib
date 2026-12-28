; uilib for the F256 (p8c's f256 target, under the MicroKernel).
;
; The F256 is an ISO target with its own font, whose $80-$ff are box lines,
; blocks and shades (thin lines at $82, $96 and $9a-$a3, thick ones at
; $a4-$ae, round corners at $bc-$bf).  A colour byte is the foreground in
; the high nibble and the background in the low one, from the text
; palette, which the library sets to the C64's colours at the start.
; Tried in MAME's F256K only.
uilib {
%option merge
    alias text_color = f256.screen_color

    ; the C64's colours, which the library loads into the text palette at
    ; the start (in the C64's order); the background is blue, as
    ; f256.screen_color's (light blue on blue)
    const ubyte BACKGROUND = $06

    const ubyte COLOR_BLACK = 0<<4 | BACKGROUND
    const ubyte COLOR_WHITE = 1<<4 | BACKGROUND
    const ubyte COLOR_RED = 2<<4 | BACKGROUND
    const ubyte COLOR_CYAN = 3<<4 | BACKGROUND
    const ubyte COLOR_PURPLE = 4<<4 | BACKGROUND
    const ubyte COLOR_GREEN = 5<<4 | BACKGROUND
    const ubyte COLOR_BLUE = 6<<4 | BACKGROUND
    const ubyte COLOR_YELLOW = 7<<4 | BACKGROUND
    const ubyte COLOR_ORANGE = 8<<4 | BACKGROUND
    const ubyte COLOR_BROWN = 9<<4 | BACKGROUND
    const ubyte COLOR_PINK = 10<<4 | BACKGROUND
    const ubyte COLOR_DARK_GRAY = 11<<4 | BACKGROUND
    const ubyte COLOR_DARK_GREY = 11<<4 | BACKGROUND
    const ubyte COLOR_GRAY = 12<<4 | BACKGROUND
    const ubyte COLOR_GREY = 12<<4 | BACKGROUND
    const ubyte COLOR_LIGHT_GREEN = 13<<4 | BACKGROUND
    const ubyte COLOR_LIGHT_BLUE = 14<<4 | BACKGROUND
    const ubyte COLOR_LIGHT_GRAY = 15<<4 | BACKGROUND
    const ubyte COLOR_LIGHT_GREY = 15<<4 | BACKGROUND

    ; a checkerboard and a full block, of the font
    const ubyte GLYPH_SHADE = $c7
    const ubyte GLYPH_BLOCK = $07

    ; box drawing themes, in the font's codes: corners, top, bottom, sides,
    ; and the tees down, up, right, left and the cross
    ^^Theme theme_thin = [$a0, $a1, $a2, $a3, $96, $96, $82, $82, $9b, $9d, $9a, $9e, $9c]
    ^^Theme theme_thick = [$a9, $aa, $ab, $ac, $ad, $ad, $ae, $ae, $a5, $a7, $a4, $a8, $a6]
    ^^Theme theme_round = [$bc, $bd, $be, $bf, $96, $96, $82, $82, $9b, $9d, $9a, $9e, $9c]
    ^^Theme theme_solid = [$07, $07, $07, $07, $07, $07, $07, $07, $07, $07, $07, $07, $07]
    ^^Theme theme_lines = [$20, $20, $20, $20, $96, $96, $82, $82, $20, $20, $20, $20, $20]
    ^^Theme theme_nosides = [$20, $20, $20, $20, $96, $96, $20, $20, $20, $20, $20, $20, $20]
    ^^Theme theme_ascii = ['+', '+', '+', '+', '-', '-', '|', '|', '+', '+', '+', '+', '+']
    alias theme1 = theme_thin
    alias theme2 = theme_thick
    alias theme3 = theme_solid
    alias theme4 = theme_lines
    alias theme5 = theme_round
    alias theme_default = theme_thin

    ; the strings are ISO, as the screen is
    const bool ISO = true
    ; the font's $a0-$ff are lines and shapes, not Latin-1's characters
    const bool LATIN1 = false
    sub screen_char(ubyte ch) -> ubyte {
        return ch
    }

    ; reverse video: the font has no reversed characters, so the colour's
    ; foreground and background swap
    const ubyte REVERSE_BIT = 0

    ; a colour with its foreground ink (0-15), the background kept: the
    ; foreground is the high nibble here
    inline sub ink_color(ubyte color, ubyte ink) -> ubyte {
        return (ink << 4) | (color & $0f)
    }
    inline sub ink_of(ubyte color) -> ubyte {
        return color >> 4
    }

    ; a background per cell (the low nibble): the colour byte that
    ; restore_cell() takes for a foreground ink and a background ink, 0-15
    const bool HAS_CELL_BACKGROUND = true
    inline sub cell_color(ubyte ink, ubyte paper) -> ubyte {
        return (ink << 4) | paper
    }
    ; and a colour byte's background ink
    inline sub paper_of(ubyte color) -> ubyte {
        return color & $0f
    }

    ; opens a file to write at its end (write_file_append()): the kernel
    ; does not append yet
    sub open_append(str name) -> bool {
        return false
    }

    ; the graphics character of C= and a letter: none here
    sub cbm_graphic(ubyte key) -> ubyte {
        return 0
    }

    ; the save stack's memory is always there
    sub save_ram(bool on) {
        return
    }

    sub reverse_color(ubyte color) -> ubyte {
        return (color << 4) | (color >> 4)
    }

    ; puts a character and its colour (both nibbles) on the screen
    alias set_cell = txt.setcc
    alias restore_cell = txt.setcc

    ; the screen under menus and dialogs
    const uword SAVE_SIZE = 4096
    ; what the save buffer keeps of a cell's colour: a byte
    const ubyte SAVE_COLORS = 2
    ; the screen and its colours are in the I/O pages of the MMU, which
    ; xrects cannot copy: the screen under menus is kept in the save buffer,
    ; in an extended memory build too
    const bool SCREEN_IN_MEMORY = false
    const uword SCREEN_RAM = 0
    const uword COLOR_RAM = 0

    ; ---- keys ----
    ;
    ; f256.key_get() gives a key as the kernel's event had it: its ASCII
    ; code, its own (raw) code in f256.key_raw and the modifier keys held
    ; in f256.key_mods, which f256.poll() follows from their events.
    ;
    ; Shift and the cursor keys select (the kernel gives the same code with
    ; shift: the modifiers say that shift is held); Alt and the FOENIX key
    ; are uilib's C=, and with a letter give the letter with MOD_CBM; CTRL
    ; and a letter the letter with MOD_CTRL.  Shift-HOME is End, CTRL-HOME
    ; the top (KEY_CLR), CTRL-shift-HOME (CTRL-End) and Alt-HOME the end
    ; (KEY_BOTTOM), CTRL with up and down Page Up and Page Down;
    ; shift-DEL is Insert, RUN/STOP (and shift-RUN/STOP, ESC) KEY_ESCAPE.

    ; End, Page Up and Page Down: shift-HOME and CTRL with the cursor keys
    const bool PC_KEYS = true

    ; Alt (or FOENIX) and a menu's hotkey opens it
    const ubyte MENU_MODS = MOD_CBM
    ; the name of the C= key in a menu's shortcut ("alt-x")
    str MOD_CBM_LABEL = "alt-"

    ; shift with a cursor key selects: the kernel's events say it is held
    const bool SHIFT_SELECTS = true
    sub shift_cursor(ubyte key) -> ubyte {
        return key
    }

    ; the kernel's raw codes of the keys that need them
    const ubyte RAW_UP = $b6
    const ubyte RAW_DOWN = $b7
    const ubyte RAW_LEFT = $b8
    const ubyte RAW_RIGHT = $b9
    const ubyte RAW_HOME = $b3
    const ubyte RAW_DEL = $92
    const ubyte RAW_TAB = $93
    const ubyte RAW_ENTER = $94
    const ubyte RAW_STOP = $bc

    ; f256.key_mods as MOD_ bits
    sub f256_modifiers() -> ubyte {
        ubyte held = f256.key_mods
        ubyte mods = 0
        if held & f256.MOD_SHIFT != 0
            mods = MOD_SHIFT
        if held & %00000010 != 0            ; right shift
            mods |= MOD_RSHIFT
        if held & f256.MOD_CTRL != 0
            mods |= MOD_CTRL
        if held & (f256.MOD_ALT | f256.MOD_FOENIX) != 0
            mods |= MOD_CBM
        return mods
    }

    ; waits for a key and returns it as one of the KEY_ constants, or as
    ; the character typed, with key_mods set.  While it waits it calls the
    ; program's idle_routine (uilib_features.USE_IDLE).
    sub getkey() -> ubyte {
        repeat {
            if uilib_features.USE_IDLE
                idle()
            ubyte key = pollkey()
            if key != 0
                return key
        }
    }

    ; a key as getkey() gives it, or 0 when none was typed: it does not wait.
    ; Keys that uilib has no code for (F13 ...) are left out.
    sub pollkey() -> ubyte {
        if KEY_ROUTINE {
            ubyte routine = routine_key()
            if routine != 0
                return routine
        }
        repeat {
            ubyte ascii = f256.key_get()
            if ascii == 0
                return 0
            key_mods = f256_modifiers()
            ubyte key = f256_key(f256.key_raw, ascii)
            if key != 0
                return key
        }
    }

    ; a key as one of the KEY_ constants or a character, or 0
    sub f256_key(ubyte raw, ubyte ascii) -> ubyte {
        ; (a modifier that makes the key another one is not in key_mods:
        ; CTRL-HOME is KEY_CLR, not a command)
        bool ctrl = key_mods & MOD_CTRL != 0
        bool shift = key_mods & MOD_SHIFT != 0
        when raw {
            RAW_UP -> {
                if ctrl {
                    key_mods &= ~MOD_CTRL
                    return KEY_PAGE_UP
                }
                return KEY_UP
            }
            RAW_DOWN -> {
                if ctrl {
                    key_mods &= ~MOD_CTRL
                    return KEY_PAGE_DOWN
                }
                return KEY_DOWN
            }
            RAW_LEFT -> return KEY_LEFT
            RAW_RIGHT -> return KEY_RIGHT
            RAW_HOME -> {
                ; (CTRL-shift-HOME is CTRL-End)
                if key_mods & MOD_CBM != 0 or (ctrl and shift) {
                    key_mods &= ~(MOD_CBM | MOD_CTRL | MOD_SHIFT | MOD_RSHIFT)
                    return KEY_BOTTOM
                }
                if ctrl {
                    key_mods &= ~MOD_CTRL
                    return KEY_CLR
                }
                if shift {
                    key_mods &= ~(MOD_SHIFT | MOD_RSHIFT)
                    return KEY_END
                }
                return KEY_HOME
            }
            RAW_DEL -> {
                if shift {
                    key_mods &= ~(MOD_SHIFT | MOD_RSHIFT)
                    return KEY_INSERT
                }
                return KEY_DELETE
            }
            RAW_TAB -> {
                if shift {
                    key_mods &= ~(MOD_SHIFT | MOD_RSHIFT)
                    return KEY_BACKTAB
                }
                return KEY_TAB
            }
            RAW_ENTER -> return KEY_ENTER
            RAW_STOP -> return KEY_ESCAPE
        }
        when ascii {
            $1b -> return KEY_ESCAPE
            $81 -> return KEY_F1
            $82 -> return KEY_F2
            $83 -> return KEY_F3
            $84 -> return KEY_F4
            $85 -> return KEY_F5
            $86 -> return KEY_F6
            $87 -> return KEY_F7
            $88 -> return KEY_F8
            $89 -> return KEY_F9
            $8a -> return KEY_F10
            $8b -> return KEY_F11
            $8c -> return KEY_F12
        }
        ; a letter, digit or sign with CTRL, Alt or FOENIX: the raw code is
        ; the key's own character
        if key_mods & (MOD_CTRL | MOD_CBM) != 0 and raw >= $20 and raw < $7f
            return raw
        if ascii >= $80 or ascii == 0
            return 0
        return ascii
    }

    ; a letter in the case that a hotkey is compared in: lowercase
    sub fold_case(ubyte ch) -> ubyte {
        if ch >= 'A' and ch <= 'Z'
            return ch | $20
        return ch
    }

    ; is there a drive with this number?  The F256's drives are numbered
    ; 0 (the SD card), 1 and 2 (the IEC drives #8 and #9), not 8 to 15:
    ; drive_choose() finds none, and the files are the SD card's
    sub drive_present(ubyte device) -> bool {
        return false
    }

    ; the top of the main memory a program may use after its end
    ; (sys.progend()): $a000, where xmem's window is ($a000-$bfff, the
    ; blocks it copies through and uses in place); the compiler's memtop
    ; in a build without xmem
    sub ram_top() -> uword {
        if XMEM
            return $a000
        return $c000
    }

    ; every F256 has 448 KB beyond the program's 64 KB, which xmem gives
    ; out: xmem is in every build (USE_XMEM's default), with the save
    ; stack, the file picker's names and the editor's text there.  The
    ; program ends below $a000 then.
    const bool XMEM_ALWAYS = true

    ; a cell's character and colour, and the screen's size
    alias get_char = txt.getchr

    ; count cells of a row, characters and colours, to the same columns of
    ; another row: a copy of memory with the text (I/O page 2) and then the
    ; colours (page 3) at $c000, a row screen_width bytes
    ; count screen codes on a row from col, each with the colour that
    ; restore_cell() takes: a cell at a time
    sub put_cells(ubyte col, ubyte row, ^^ubyte codes, ubyte count, ubyte color) {
        repeat count {
            restore_cell(col, row, codes^^, color)
            codes++
            col++
        }
    }

    sub copy_cells(ubyte col, ubyte from_row, ubyte to_row, ubyte count) {
        uword from_at = f256.Screen + (from_row as uword) * screen_width + col
        uword to_at = f256.Screen + (to_row as uword) * screen_width + col
        ubyte mapped = f256.io_ctrl
        f256.io_ctrl = 2
        sys.memcopy(from_at, to_at, count)
        f256.io_ctrl = 3
        sys.memcopy(from_at, to_at, count)
        f256.io_ctrl = mapped
    }
    alias get_color = txt.getclr
    alias text_columns = txt.width
    alias text_rows = txt.height

    ; no mouse yet: its routines do nothing (uilib.p8's "the mouse")
    const bool HAS_MOUSE = false
    sub mouse_show(bool on) {
    }
    sub mouse_read() -> ubyte, ubyte, ubyte, byte, ubyte {
        return 0, 0, 0, 0, 0
    }

    ; what the machine needs before the library is used, and when the
    ; program is done with it: nothing
    sub init_platform() {
    }
    sub done_platform() {
    }
}
