; uilib for the VIC-20.
%import uilib_cbm
%import uilib_cbm_cells

uilib {
%option merge
    alias text_color = cbm.COLOR

    ; The VIC-20 has 8 character colours.  The C64's other colour names
    ; are mapped to the closest of them.
    const ubyte COLOR_BLACK = 0
    const ubyte COLOR_WHITE = 1
    const ubyte COLOR_RED = 2
    const ubyte COLOR_CYAN = 3
    const ubyte COLOR_PURPLE = 4
    const ubyte COLOR_GREEN = 5
    const ubyte COLOR_BLUE = 6
    const ubyte COLOR_YELLOW = 7
    const ubyte COLOR_ORANGE = COLOR_YELLOW
    const ubyte COLOR_BROWN = COLOR_RED
    const ubyte COLOR_PINK = COLOR_PURPLE
    const ubyte COLOR_DARK_GRAY = COLOR_BLACK
    const ubyte COLOR_DARK_GREY = COLOR_BLACK
    const ubyte COLOR_GRAY = COLOR_CYAN
    const ubyte COLOR_GREY = COLOR_CYAN
    const ubyte COLOR_LIGHT_GREEN = COLOR_GREEN
    const ubyte COLOR_LIGHT_BLUE = COLOR_CYAN
    const ubyte COLOR_LIGHT_GRAY = COLOR_WHITE
    const ubyte COLOR_LIGHT_GREY = COLOR_WHITE

    ; bytes for the screen under menus and dialogs
    const uword SAVE_SIZE = 768
    ; what the save buffer keeps of a cell's colour: 4 bits (two in a byte)
    const ubyte SAVE_COLORS = 1
    ; (no extended memory here yet: the screen under menus is in the save
    ; buffer)
    const bool SCREEN_IN_MEMORY = false
    const uword SCREEN_RAM = 0
    const uword COLOR_RAM = 0

    ; the modifier keys held now, as MOD_ bits: the KERNAL's SHFLAG has
    ; shift, C= and CTRL in the same bits
    sub key_modifiers() -> ubyte {
        return cbm.SHFLAG & (MOD_SHIFT | MOD_CBM | MOD_CTRL)
    }

    ; C= and a menu's hotkey opens it
    const ubyte MENU_MODS = MOD_CBM
    ; the name of the C= key in a menu's shortcut ("c=x")
    str MOD_CBM_LABEL = "c="

    ; shift with a cursor key does not select here: shift turns the two
    ; cursor keys around (left shift and right shift apart would need a
    ; keyboard scanner)
    const bool SHIFT_SELECTS = false
    sub shift_cursor(ubyte key) -> ubyte {
        return key
    }
    ; is there a drive (any device) with this number?  LISTEN, a secondary
    ; address and UNLISTEN: the KERNAL sets "device not present" in the
    ; status when none answers.  (Not CHKIN: it waits for ever on the
    ; serial bus without a device.)
    sub drive_present(ubyte device) -> bool {
        cbm.STATUS = 0
        cbm.LISTEN(device)
        cbm.SECOND($6f)         ; channel 15
        cbm.UNLSN()
        return cbm.STATUS & $80 == 0
    }

    ; the top of the main memory a program may use after its end
    ; (sys.progend()): the compiler's memtop (the 24 KB expansion)
    sub ram_top() -> uword {
        return $8000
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
        ; shift and C= must not switch the character set: C= is held for
        ; key commands (the KERNAL's MODE flag)
        @($0291) = $80
        ; the scanner leaves SHFLAG to programs: no modifier held, for the
        ; keys put in the KERNAL's buffer (see scanned_key)
        if KEYBOARD
            cbm.SHFLAG = 0
    }
}
