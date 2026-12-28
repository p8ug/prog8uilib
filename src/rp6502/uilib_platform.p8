; uilib for the Picocomputer 6502 (p8c's rp6502 target).
;
; The machine's console is a terminal, which cannot be read back, so uilib
; draws on a screen of its own: the video's characters (mode 1) on a
; canvas of 640 by 480, 80 columns of 30 rows in the font of 8 by 16, with
; a byte of two colours a cell (the foreground in its low four bits).
; The cells, the mode's config and its sixteen colours (the C64's) are in
; XRAM, in regions that init() reserves from xmem: "screen" for the cells
; and "screen.conf" for the config, with the palette 16 bytes after it.
; A program that uses XRAM too asks xmem for it, and finds them by name.
; xmem is the library's extended memory here in every build (XMEM_ALWAYS):
; the screen under menus and the file picker's names are in XRAM too.
; The font is the machine's
; own, code page 437, which has box lines, so the themes have them; a
; string's ISO characters are drawn as the font has them (screen_char()).
;
; init() puts the screen up (and clears it), done() gives the canvas back
; to the console.  What txt prints goes to the console, which is not seen
; while uilib's screen is up.
;
; Keys come from the console as a terminal sends them (xterm's sequences),
; and getkey() turns them into uilib's KEY_ codes: Alt counts as C=, and
; Ctrl with a letter is MOD_CTRL with the letter; shift, Alt and Ctrl with
; the cursor and function keys are in key_mods too.
%import rp6502_vga
%import rp6502_xram
%import p8c_build
%import xmem

uilib {
%option merge

    ; ---- the screen ----
    const ubyte COLUMNS = 80
    const ubyte ROWS = 30
    const uword SCREEN_SIZE = COLUMNS as uword * ROWS * 2  ; cells of two bytes
    const uword CONFIG_SIZE = 16 + 16 * 2   ; the mode's config, then the palette
    ; their XRAM addresses, from xmem (init_platform())
    uword screen_xram
    uword config_xram
    uword palette_xram

    ; the screen and its config are in XRAM, which xmem gives out
    const bool XMEM_ALWAYS = true

    ; the C64's colours (its palette is set up so)
    const ubyte COLOR_BLACK = 0
    const ubyte COLOR_WHITE = 1
    const ubyte COLOR_RED = 2
    const ubyte COLOR_CYAN = 3
    const ubyte COLOR_PURPLE = 4
    const ubyte COLOR_GREEN = 5
    const ubyte COLOR_BLUE = 6
    const ubyte COLOR_YELLOW = 7
    const ubyte COLOR_ORANGE = 8
    const ubyte COLOR_BROWN = 9
    const ubyte COLOR_PINK = 10
    const ubyte COLOR_DARK_GRAY = 11
    const ubyte COLOR_DARK_GREY = 11
    const ubyte COLOR_GRAY = 12
    const ubyte COLOR_GREY = 12
    const ubyte COLOR_LIGHT_GREEN = 13
    const ubyte COLOR_LIGHT_BLUE = 14
    const ubyte COLOR_LIGHT_GRAY = 15
    const ubyte COLOR_LIGHT_GREY = 15

    ; their red, green and blue (the C64's, as VICE shows them)
    ubyte[16 * 3] palette_rgb = [
        $00, $00, $00,  $ff, $ff, $ff,  $88, $39, $32,  $67, $b6, $bd,
        $8b, $3f, $96,  $55, $a0, $49,  $40, $31, $8d,  $bf, $ce, $72,
        $8b, $54, $29,  $57, $42, $00,  $b8, $69, $62,  $50, $50, $50,
        $78, $78, $78,  $94, $e0, $89,  $78, $69, $c4,  $9f, $9f, $9f
    ]

    ; the colour text is drawn in, and the screen's background: init()
    ; clears the screen to them
    ubyte text_color = COLOR_WHITE
    ubyte background = COLOR_BLUE

    ; code page 437's shades and block
    const ubyte GLYPH_SHADE = $b1
    const ubyte GLYPH_BLOCK = $db

    ; the box drawing themes, in code page 437: single lines, double lines,
    ; solid, half blocks inside the window, single lines with double ones
    ; across, and only the lines across
    ^^Theme theme1 = [$da, $bf, $c0, $d9, $c4, $c4, $b3, $b3, $c2, $c1, $c3, $b4, $c5]
    ^^Theme theme2 = [$c9, $bb, $c8, $bc, $cd, $cd, $ba, $ba, $cb, $ca, $cc, $b9, $ce]
    ^^Theme theme3 = [$db, $db, $db, $db, $db, $db, $db, $db, $db, $db, $db, $db, $db]
    ^^Theme theme4 = [$20, $20, $20, $20, $dc, $df, $de, $dd, $20, $20, $20, $20, $20]
    ^^Theme theme5 = [$d5, $b8, $d4, $be, $cd, $cd, $b3, $b3, $d1, $cf, $c6, $b5, $d8]
    ^^Theme theme_nosides = [$20, $20, $20, $20, $c4, $c4, $20, $20, $20, $20, $20, $20, $20]
    ^^Theme theme_ascii = ['+', '+', '+', '+', '-', '-', '|', '|', '+', '+', '+', '+', '+']
    alias theme_default = theme1

    ; the strings are ISO 8859-15; the font is code page 437, which has the
    ; same ASCII
    const bool ISO = true
    ; screen_char() has the font's for Latin-1's characters
    const bool LATIN1 = true

    ; ISO 8859-15's $a0-$ff in code page 437: the letter itself where it has
    ; it, else the plain one
    ubyte[96] iso_cp437 = [
        $ff, $ad, $9b, $9c, 'E', $9d, 'S', $15, 's', 'c', $a6, $ae, $aa, '-', 'r', '-',
        $f8, $f1, $fd, '3', 'Z', $e6, $14, $fa, 'z', '1', $a7, $af, 'O', 'o', 'Y', $a8,
        'A', 'A', 'A', 'A', $8e, $8f, $92, $80, 'E', $90, 'E', 'E', 'I', 'I', 'I', 'I',
        'D', $a5, 'O', 'O', 'O', 'O', $99, 'x', 'O', 'U', 'U', 'U', $9a, 'Y', 'P', $e1,
        $85, $a0, $83, 'a', $84, $86, $91, $87, $8a, $82, $88, $89, $8d, $a1, $8c, $8b,
        'd', $a4, $95, $a2, $93, 'o', $94, $f6, 'o', $97, $a3, $96, $81, 'y', 'p', $98
    ]

    ; a string's character as the font has it
    sub screen_char(ubyte ch) -> ubyte {
        if ch < $80
            return ch
        if ch < $a0
            return '?'
        return iso_cp437[ch - $a0]
    }

    ; a colour with its foreground ink (0-15), the background kept: the
    ; foreground is the low nibble here
    inline sub ink_color(ubyte color, ubyte ink) -> ubyte {
        return (color & $f0) | ink
    }
    inline sub ink_of(ubyte color) -> ubyte {
        return color & 15
    }

    ; reverse video: the font has no reversed characters, so the colour
    ; gets REVERSED and set_cell() swaps the foreground and the background
    const ubyte REVERSE_BIT = 0
    const ubyte REVERSED = $80

    ; a background per cell (the high nibble): the colour byte that
    ; restore_cell() takes for a foreground ink and a background ink, 0-15
    const bool HAS_CELL_BACKGROUND = true
    inline sub cell_color(ubyte ink, ubyte paper) -> ubyte {
        return (paper << 4) | ink
    }
    ; and a colour byte's background ink (get_color()'s)
    inline sub paper_of(ubyte color) -> ubyte {
        return color >> 4
    }

    ; opens a file to write at its end (write_file_append()), made when
    ; there is none
    sub open_append(str name) -> bool {
        return diskio.f_open_w_append(name)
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
        return color | REVERSED
    }

    ; points the RIA's portal 0 at a cell, a byte at a time forward
    sub cell_at(ubyte col, ubyte row) {
        rp6502.ria_step0 = 1
        rp6502.ria_addr0 = screen_xram + ((row as uword) * COLUMNS + col) * 2
    }

    ; puts a character and a colour (as put() has them) on the screen: the
    ; colour is the foreground, on the screen's background
    sub set_cell(ubyte col, ubyte row, ubyte char, ubyte color) {
        ubyte both = (background << 4) | color
        if color & REVERSED != 0
            both = (color << 4) | background
        cell_at(col, row)
        rp6502.ria_rw0 = char
        rp6502.ria_rw0 = both
    }

    ; puts back a character and the colour byte that get_color() gave
    sub restore_cell(ubyte col, ubyte row, ubyte char, ubyte color) {
        cell_at(col, row)
        rp6502.ria_rw0 = char
        rp6502.ria_rw0 = color
    }

    ; a cell's character, and its colour byte (both colours)
    sub get_char(ubyte col, ubyte row) -> ubyte {
        cell_at(col, row)
        return rp6502.ria_rw0
    }

    sub get_color(ubyte col, ubyte row) -> ubyte {
        cell_at(col, row)
        ubyte char = rp6502.ria_rw0         ; (the read steps to the colour)
        return rp6502.ria_rw0
    }

    ; count cells of a row, characters and colours, to the same columns of
    ; another row: the RIA's two ports, one reading and one writing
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
        cell_at(col, from_row)
        rp6502.ria_step1 = 1
        rp6502.ria_addr1 = screen_xram + ((to_row as uword) * COLUMNS + col) * 2
        repeat count {
            rp6502.ria_rw1 = rp6502.ria_rw0
            rp6502.ria_rw1 = rp6502.ria_rw0
        }
    }

    ; the screen's size
    sub text_columns() -> ubyte {
        return COLUMNS
    }

    sub text_rows() -> ubyte {
        return ROWS
    }

    ; bytes for the screen under menus and dialogs: a whole screen is 4800
    const uword SAVE_SIZE = 6144
    ; what the save buffer keeps of a cell's colour: a byte
    const ubyte SAVE_COLORS = 2
    ; the screen is in XRAM, which xrects cannot copy
    const bool SCREEN_IN_MEMORY = false
    const uword SCREEN_RAM = 0
    const uword COLOR_RAM = 0

    ; ---- keys ----

    ; End, Page Up and Page Down: a USB keyboard has them
    const bool PC_KEYS = true

    ; Alt (the C= key here) and a menu's hotkey opens it
    const ubyte MENU_MODS = MOD_CBM
    ; the name of the C= key in a menu's shortcut ("alt-x")
    str MOD_CBM_LABEL = "alt-"

    ; shift with a cursor key selects: the terminal says that shift was held
    const bool SHIFT_SELECTS = true
    sub shift_cursor(ubyte key) -> ubyte {
        return key
    }

    ; waits for a key and returns it as one of the KEY_ constants, or as
    ; the character typed (ISO), with key_mods set.  ESC counts as STOP.
    ; While it waits it calls the program's idle_routine
    ; (uilib_features.USE_IDLE).
    sub getkey() -> ubyte {
        repeat {
            if uilib_features.USE_IDLE
                idle()
            ubyte key = pollkey()
            if key != 0
                return key
        }
    }

    ; a key as getkey() gives it, or 0 when none was typed: it does not
    ; wait (but for the rest of a key's sequence, which comes with it).
    ; Keys that uilib has no code for (Delete, F13 ...) are left out.
    sub pollkey() -> ubyte {
        if KEY_ROUTINE {
            ubyte routine = routine_key()
            if routine != 0
                return routine
        }
        if rp6502.ria_ready & rp6502.RX_OK == 0
            return 0
        key_mods = 0
        ubyte key = rp6502.ria_rx
        when key {
            $1b -> return escape_key()
            $7f, $08 -> return KEY_DELETE
            $0a, $0d -> return KEY_ENTER
            KEY_TAB -> return KEY_TAB
        }
        if key != 0 and key < 27 {
            ; Ctrl and a letter
            key_mods = MOD_CTRL
            return key + ('a' - 1)
        }
        if key >= $80 {
            ; a letter of code page 437, in ISO
            ubyte i
            for i in 0 to len(iso_cp437) - 1 {
                if iso_cp437[i] == key
                    return $a0 + i
            }
            return 0
        }
        return key
    }

    ; the next byte of a key's sequence, or 0 when none comes within a few
    ; frames
    sub key_byte() -> ubyte {
        ubyte start = rp6502.ria_vsync
        while rp6502.ria_vsync - start < 3 {
            if rp6502.ria_ready & rp6502.RX_OK != 0
                return rp6502.ria_rx
        }
        return 0
    }

    ; after ESC: ESC alone, Alt and a key (ESC and the key), or a sequence
    ; of a cursor or function key: ESC [ or ESC O, numbers with ; between
    ; them, and a letter or ~.  The second number is the modifiers and one
    ; (shift 1, Alt 2, Ctrl 4).
    sub escape_key() -> ubyte {
        ubyte key = key_byte()
        if key == 0
            return KEY_ESCAPE
        if key != '[' and key != 'O' {
            key_mods = MOD_CBM
            return fold_case(key)
        }
        ubyte first = 0
        ubyte second = 0
        bool more = false
        repeat {
            key = key_byte()
            if key >= '0' and key <= '9' {
                if more
                    second = second * 10 + key - '0'
                else
                    first = first * 10 + key - '0'
            } else if key == ';'
                more = true
            else
                break
        }
        if second != 0
            key_mods = (second - 1) & (MOD_SHIFT | MOD_CBM | MOD_CTRL)
        when key {
            'A' -> return KEY_UP
            'B' -> return KEY_DOWN
            'C' -> return KEY_RIGHT
            'D' -> return KEY_LEFT
            'H' -> return home_key()
            'F' -> return end_key()
            'Z' -> return KEY_BACKTAB
            'P' -> return KEY_F1
            'Q' -> return KEY_F2
            'R' -> return KEY_F3
            'S' -> return KEY_F4
            '~' -> {
                when first {
                    1, 7 -> return home_key()
                    2 -> return KEY_INSERT
                    4, 8 -> return end_key()
                    5 -> return KEY_PAGE_UP
                    6 -> return KEY_PAGE_DOWN
                    15 -> return KEY_F5
                    17 -> return KEY_F6
                    18 -> return KEY_F7
                    19 -> return KEY_F8
                    20 -> return KEY_F9
                    21 -> return KEY_F10
                    23 -> return KEY_F11
                    24 -> return KEY_F12
                }
            }
        }
        return 0
    }

    ; Home, and with shift or Ctrl CLR (without Ctrl in key_mods), with Alt
    ; the end (KEY_BOTTOM)
    sub home_key() -> ubyte {
        if key_mods & MOD_CBM != 0 {
            key_mods &= ~MOD_CBM
            return KEY_BOTTOM
        }
        ; (Ctrl makes it another key: not a command)
        if key_mods & MOD_CTRL != 0 {
            key_mods &= ~MOD_CTRL
            return KEY_CLR
        }
        if key_mods & MOD_SHIFT != 0
            return KEY_CLR
        return KEY_HOME
    }

    ; End, and with Ctrl the end of the text (KEY_BOTTOM)
    sub end_key() -> ubyte {
        if key_mods & MOD_CTRL != 0 {
            key_mods &= ~MOD_CTRL
            return KEY_BOTTOM
        }
        return KEY_END
    }

    ; a letter in the case that a hotkey is compared in: lowercase
    sub fold_case(ubyte ch) -> ubyte {
        if ch >= 'A' and ch <= 'Z'
            return ch | $20
        return ch
    }

    ; there are no drives by number: the files are the current directory's
    sub drive_present(ubyte device) -> bool {
        return false
    }

    ; the top of the main memory a program may use after its end
    ; (sys.progend()): the overlays' window, when the program has overlays
    sub ram_top() -> uword {
        if p8c_build.OVERLAYS
            return $df00
        return $ff00
    }

    bool screen_up

    ; no mouse: its routines do nothing (uilib.p8's "the mouse")
    const bool HAS_MOUSE = false
    sub mouse_show(bool on) {
    }
    sub mouse_read() -> ubyte, ubyte, ubyte, byte, ubyte {
        return 0, 0, 0, 0, 0
    }

    ; what the machine needs before the library is used: the screen of
    ; characters, cleared to text_color on background (the first time)
    sub init_platform() {
        if screen_up
            return
        screen_up = true
        if not xmem.present()
            void xmem.init()
        screen_xram = lsw(xmem.reserve("screen", SCREEN_SIZE))
        config_xram = lsw(xmem.reserve("screen.conf", CONFIG_SIZE))
        palette_xram = config_xram + 16
        void rp6502_vga.canvas(rp6502_vga.CANVAS_640X480)
        ubyte i
        for i in 0 to 15
            rp6502_vga.palette_set(palette_xram, i, rp6502_vga.color(palette_rgb[i * 3], palette_rgb[i * 3 + 1], palette_rgb[i * 3 + 2]))
        cell_at(0, 0)
        ubyte both = (background << 4) | text_color
        repeat COLUMNS as uword * ROWS {
            rp6502.ria_rw0 = SPACE
            rp6502.ria_rw0 = both
        }
        rp6502_vga.chars_config(config_xram, COLUMNS, ROWS, screen_xram, palette_xram, rp6502_vga.BUILTIN)
        void rp6502_vga.chars(rp6502_vga.BPP4 | rp6502_vga.CHARS_8X16, config_xram, 0, 0, 0)
    }

    ; what the machine needs when the program is done with the library:
    ; the console's terminal back on the canvas
    sub done_platform() {
        if screen_up {
            screen_up = false
            void rp6502_vga.canvas(rp6502_vga.CANVAS_CONSOLE)
        }
    }
}
