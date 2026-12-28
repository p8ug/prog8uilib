; uilib for the cx16.
%import uilib_cbm
%import uilib_colors_c64

uilib {
%option merge
    ; the colour text is printed in.  Not read from the KERNAL: $02cd, used
    ; before, is not its colour in the current ROM.  Set it after txt.color().
    ubyte text_color = COLOR_WHITE

    ; bytes for the screen under menus and dialogs
    const uword SAVE_SIZE = 4096
    ; what the save buffer keeps of a cell's colour: a byte
    const ubyte SAVE_COLORS = 2
    ; the screen and its colours are in the video chip's memory, which
    ; xrects cannot copy: an extended memory build copies the screen under
    ; menus there a row at a time (uilib.SAVE_COPY)
    const bool SCREEN_IN_MEMORY = false
    const uword SCREEN_RAM = 0
    const uword COLOR_RAM = 0

    ; the screen's background colour: read by init()
    ; from the top left corner.  A program that changes the background
    ; after init() sets it too.
    ubyte background = COLOR_BLUE

    ; puts a screen code and colour on the screen: the colour is the
    ; foreground, on the screen's background (what was under a menu may have
    ; another: a terminal's text).  ISO: the font has no
    ; reversed characters, so a cell gets both colours, the background's
    ; and the foreground's, swapped when the colour is REVERSED
    ; (reverse_color()).
    sub set_cell(ubyte col, ubyte row, ubyte char, ubyte color) {
        if ISO {
            ubyte both = (background << 4) | color
            if color & REVERSED != 0
                both = (color << 4) | background
            txt.setcc2(col, row, char, both)
        } else
            txt.setcc2(col, row, char, (background << 4) | (color & 15))
    }

    ; puts back a screen code and the colour byte that txt.getclr() gave,
    ; the background too
    alias restore_cell = txt.setcc2

    ; count screen codes on a row from col, each with the colour byte that
    ; restore_cell() takes: VERA's address set once, and its data port
    ; going on by itself
    sub put_cells(ubyte col, ubyte row, ^^ubyte codes, ubyte count, ubyte color) {
        if count == 0
            return
        %asm {{
            stz  cx16.VERA_CTRL
            lda  #%00010000 | txt.VERA_TEXTMATRIX>>16
            sta  cx16.VERA_ADDR_H
            lda  p8v_col
            asl  a
            sta  cx16.VERA_ADDR_L
            lda  p8v_row
            clc
            adc  #>txt.VERA_TEXTMATRIX
            sta  cx16.VERA_ADDR_M
            lda  p8v_codes
            sta  P8ZP_SCRATCH_W1
            lda  p8v_codes+1
            sta  P8ZP_SCRATCH_W1+1
            ldx  p8v_color
            ldy  #0
-           lda  (P8ZP_SCRATCH_W1),y
            sta  cx16.VERA_DATA0
            stx  cx16.VERA_DATA0
            iny
            cpy  p8v_count
            bne  -
        }}
    }

    ; count cells of a row, characters and colours, to the same columns of
    ; another row: VERA's two data ports, one reading and one writing, two
    ; bytes a cell (the text matrix has 256 bytes a row)
    sub copy_cells(ubyte col, ubyte from_row, ubyte to_row, ubyte count) {
        if count == 0
            return
        %asm {{
            lda  p8v_col
            asl  a
            sta  P8ZP_SCRATCH_B1        ; the column's byte in the row
            stz  cx16.VERA_CTRL         ; data port 0: the row read
            lda  #%00010000 | txt.VERA_TEXTMATRIX>>16
            sta  cx16.VERA_ADDR_H
            lda  P8ZP_SCRATCH_B1
            sta  cx16.VERA_ADDR_L
            lda  p8v_from_row
            clc
            adc  #>txt.VERA_TEXTMATRIX
            sta  cx16.VERA_ADDR_M
            lda  #1
            sta  cx16.VERA_CTRL         ; data port 1: the row written
            lda  #%00010000 | txt.VERA_TEXTMATRIX>>16
            sta  cx16.VERA_ADDR_H
            lda  P8ZP_SCRATCH_B1
            sta  cx16.VERA_ADDR_L
            lda  p8v_to_row
            clc
            adc  #>txt.VERA_TEXTMATRIX
            sta  cx16.VERA_ADDR_M
            ldx  p8v_count
-           lda  cx16.VERA_DATA0
            sta  cx16.VERA_DATA1
            lda  cx16.VERA_DATA0
            sta  cx16.VERA_DATA1
            dex
            bne  -
            stz  cx16.VERA_CTRL
        }}
    }

    ; the modifier keys held now, as MOD_ bits: the KERNAL gives shift, Alt
    ; (in C='s bit) and Ctrl in the same bits
    sub key_modifiers() -> ubyte {
        return cx16.kbdbuf_get_modifiers() & (MOD_SHIFT | MOD_CBM | MOD_CTRL)
    }

    ; Alt (the X16's C=) and a menu's hotkey opens it
    const ubyte MENU_MODS = MOD_CBM
    ; the name of the C= key in a menu's shortcut ("alt-x")
    str MOD_CBM_LABEL = "alt-"

    ; shift with a cursor key selects: the cursor keys are four keys, the same with shift
    const bool SHIFT_SELECTS = true
    sub shift_cursor(ubyte key) -> ubyte {
        return key
    }
    ; is there a drive (any device) with this number?  LISTEN, a secondary
    ; address and UNLISTEN: the KERNAL sets "device not present" in the
    ; status when none answers.  (Not CHKIN: it waits for ever on the
    ; serial bus without a device.)
    sub drive_present(ubyte device) -> bool {
        cbm.CLEARST()
        cbm.LISTEN(device)
        cbm.SECOND($6f)         ; channel 15
        cbm.UNLSN()
        return cbm.READST() & $80 == 0
    }

    ; the top of the main memory a program may use after its end
    ; (sys.progend()): the compiler's memtop (the I/O area)
    sub ram_top() -> uword {
        return $9f00
    }


    ; the box drawing themes of the ISO screen: + - | and # for the solid
    ; one (its font has no box lines)
    ^^Theme iso_theme_ascii = [$2b, $2b, $2b, $2b, $2d, $2d, $7c, $7c, $2b, $2b, $2b, $2b, $2b]
    ^^Theme iso_theme_solid = [$23, $23, $23, $23, $23, $23, $23, $23, $23, $23, $23, $23, $23]
    ^^Theme iso_theme_lines = [$20, $20, $20, $20, $2d, $2d, $7c, $7c, $20, $20, $20, $20, $20]
    ^^Theme iso_theme_nosides = [$20, $20, $20, $20, $2d, $2d, $20, $20, $20, $20, $20, $20, $20]

    ; the mouse: the KERNAL reads it, and shows its pointer (a sprite)
    ; over the text.  Not shown when the SMC says there is none.
    const bool HAS_MOUSE = true
    sub mouse_show(bool on) {
        if on and not cx16.mouse_present()
            return
        ; (the resolution of the screen mode: its pixels, 8 to a cell)
        byte shape = 0
        if on
            shape = 1
        cx16.mouse_config2(shape)
    }

    ; the buttons held, the text cell the pointer is on, the wheel's turn
    ; since the last read, and the modifier keys held
    sub mouse_read() -> ubyte, ubyte, ubyte, byte, ubyte {
        ubyte buttons
        uword x
        uword y
        byte wheel
        buttons, x, y, wheel = cx16.mouse_pos()
        return buttons, lsb(x >> 3), lsb(y >> 3), wheel, key_modifiers()
    }

    ; what the machine needs before the library is used: in ISO, the
    ; screen's ISO character set, its background, and the ISO themes in
    ; place of the PETSCII ones.  (Chosen here and not where the themes
    ; are: p8c 0.11.2 crashes on a pointer initialised by an if expression.)
    sub init_platform() {
        background = txt.getclr(0, 0) >> 4
        if ISO {
            txt.iso()
            ; the keyboard scanner's keys from the KERNAL's ISO tables
            if KEYBOARD
                kdev.table_set = kdev.TABLES_ISO
            theme1 = iso_theme_ascii
            theme2 = iso_theme_ascii
            theme3 = iso_theme_solid
            theme4 = iso_theme_lines
            theme5 = iso_theme_ascii
            theme_nosides = iso_theme_nosides
            theme_ascii = iso_theme_ascii
        }
    }
}
