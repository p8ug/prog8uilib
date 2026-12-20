; uilib for the c64.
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
    ; extended memory build (uilib_features.USE_XMEM).  A program that
    ; moves the screen (as demo/oscii.p8 does, for a font) sets SCREEN_RAM.
    uword SCREEN_RAM = cbm.Screen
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

    ; shift with a cursor key selects with the keyboard scanner (KEYBOARD),
    ; which has the two shift keys apart: left shift selects and right
    ; shift gives the other direction, as in C64 OS.  Without it, shift
    ; turns the two cursor keys around and does not select.
    const bool SHIFT_SELECTS = KEYBOARD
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
    ; (sys.progend()): up to the virtual registers at $cfe0, or below
    ; $a000 when the BASIC ROM is in (a program with floats), or below the
    ; overlays' window at $c000
    sub ram_top() -> uword {
        if xmem.OVERLAYS
            return $c000
        if @($01) & %00000011 == %00000011
            return $a000
        return $cfe0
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
