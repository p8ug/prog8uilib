; uilib for the c128.
%import uilib_cbm
%import uilib_cbm_cells
%import uilib_colors_c64

uilib {
%option merge
    alias text_color = cbm.COLOR

    ; bytes for the screen under menus and dialogs
    const uword SAVE_SIZE = 1536
    ; what the save buffer keeps of a cell's colour: 4 bits (two in a byte)
    const ubyte SAVE_COLORS = 1
    const bool SCREEN_IN_MEMORY = true
    ; the screen and its colours in main memory, for the copies of an
    ; extended memory build (uilib_features.USE_XMEM)
    const uword SCREEN_RAM = cbm.Screen
    const uword COLOR_RAM = cbm.Colors

    ; the modifier keys held now, as MOD_ bits: the KERNAL's SHFLAG has
    ; shift, C= and CTRL in the same bits
    sub key_modifiers() -> ubyte {
        return cbm.SHFLAG & (MOD_SHIFT | MOD_CBM | MOD_CTRL)
    }

    ; C= and a menu's hotkey opens it
    const ubyte MENU_MODS = MOD_CBM
    ; the name of the C= key in a menu's shortcut ("c=x")
    str MOD_CBM_LABEL = "c="

    ; shift with a cursor key selects: the four arrow keys of the top row are the
    ; same with shift.  (The C64's two CRSR keys turn around with shift, so
    ; shift with one of those selects the other way.)
    const bool SHIFT_SELECTS = true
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
    ; (sys.progend()): the compiler's memtop, or below the overlays'
    ; window at $b000
    sub ram_top() -> uword {
        if xmem.OVERLAYS
            return $b000
        return $c000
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
