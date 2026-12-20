; uilib for the F256.
;
; The F256 is an ISO target with its own font, and its colour byte is the
; foreground in the high nibble and the background in the low nibble.
; Not yet checked on the machine: the boxes use plain ASCII characters,
; and the colours assume that the text palette is in the C64's order,
; on the default background (2).
uilib {
%option merge
    alias text_color = f256.screen_color

    const ubyte BACKGROUND = $02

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

    const ubyte GLYPH_SHADE = '#'
    const ubyte GLYPH_BLOCK = '#'

    ^^Theme theme_ascii = ['+', '+', '+', '+', '-', '-', '|', '|', '+', '+', '+', '+', '+']
    ^^Theme theme_nosides = [' ', ' ', ' ', ' ', '-', '-', ' ', ' ', ' ', ' ', ' ', ' ', ' ']
    ^^Theme theme_solid = ['#', '#', '#', '#', '#', '#', '#', '#', '#', '#', '#', '#', '#']
    alias theme1 = theme_ascii
    alias theme2 = theme_ascii
    alias theme3 = theme_solid
    alias theme4 = theme_nosides
    alias theme5 = theme_ascii
    alias theme_default = theme_ascii

    ; the strings are ISO, as the screen is
    const bool ISO = true
    sub screen_char(ubyte ch) -> ubyte {
        return ch
    }

    ; reverse video: the font has no reversed characters, so the colour's
    ; foreground and background swap
    const ubyte REVERSE_BIT = 0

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
    ; the screen and its colours are in the video chip's memory, which
    ; xrects cannot copy: the screen under menus is kept in the save buffer,
    ; in an extended memory build too
    const bool SCREEN_IN_MEMORY = false
    const uword SCREEN_RAM = 0
    const uword COLOR_RAM = 0

    ; waits for a key and returns it.  Not yet checked: which codes the
    ; F256's cursor and function keys give, to map them to the KEY_ constants.
    ; Its modifier keys are not read yet: key_mods is 0.
    ; While it waits it calls the program's idle_routine
    ; (uilib_features.USE_IDLE).
    sub getkey() -> ubyte {
        if uilib_features.USE_IDLE {
            repeat {
                idle()
                ubyte key = pollkey()
                if key != 0
                    return key
            }
        }
        key_mods = 0
        return txt.waitkey()
    }

    ; a key as getkey() gives it, or 0 when none was typed: it does not
    ; wait.  (Not yet tried on an F256.)
    sub pollkey() -> ubyte {
        key_mods = 0
        return f256_nextkey()
    }

    ; the kernel's next event, if it is a key pressed: its character
    asmsub f256_nextkey() -> ubyte @A {
        %asm {{
            stz f256.event.type
            jsr f256.event.NextEvent
            lda f256.event.type
            cmp #f256.event.key.PRESSED
            bne +
            lda f256.event.key.ascii
            rts
+           lda #0
            rts
        }}
    }

    ; modifier keys are not read yet: a menu's hotkey alone opens it
    const ubyte MENU_MODS = 0
    ; the name of the C= key in a menu's shortcut ("alt-x")
    str MOD_CBM_LABEL = "alt-"

    ; shift with a cursor key does not select here: shift turns the two
    ; cursor keys around (left shift and right shift apart would need a
    ; keyboard scanner)
    const bool SHIFT_SELECTS = false
    sub shift_cursor(ubyte key) -> ubyte {
        return key
    }

    ; a letter in the case that a hotkey is compared in: lowercase
    sub fold_case(ubyte ch) -> ubyte {
        if ch >= 'A' and ch <= 'Z'
            return ch | $20
        return ch
    }
    ; is there a drive with this number?  Not known yet on the F256
    sub drive_present(ubyte device) -> bool {
        return false
    }

    ; the top of the main memory a program may use after its end
    ; (sys.progend()): the compiler's memtop
    sub ram_top() -> uword {
        return $c000
    }


    ; End, Page Up and Page Down: not mapped yet
    const bool PC_KEYS = false

    ; the screen is not in extended memory: uilib uses it only when asked
    const bool XMEM_ALWAYS = false

    ; a cell's character and colour, and the screen's size
    alias get_char = txt.getchr
    alias get_color = txt.getclr
    alias text_columns = txt.width
    alias text_rows = txt.height

    ; what the machine needs when the program is done with the library:
    ; nothing
    sub done_platform() {
    }

    ; no mouse: its routines do nothing (uilib.p8's "the mouse")
    const bool HAS_MOUSE = false
    sub mouse_show(bool on) {
    }
    sub mouse_read() -> ubyte, ubyte, ubyte, byte, ubyte {
        return 0, 0, 0, 0, 0
    }

    ; what the machine needs before the library is used: nothing
    sub init_platform() {
    }
}
