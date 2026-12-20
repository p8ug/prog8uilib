; uilib for the mega65.
%import uilib_cbm
%import uilib_cbm_cells
%import uilib_colors_c64

uilib {
%option merge
    alias text_color = cbm.COLOR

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

    ; the modifier keys held now, as MOD_ bits, from the keyboard's own
    ; register ($d611: right shift, left shift, CTRL, MEGA in bits 0-3);
    ; the MEGA key counts as C=
    sub key_modifiers() -> ubyte {
        ubyte keys = @($d611)
        ubyte mods = 0
        if keys & %0011 != 0
            mods |= MOD_SHIFT
        if keys & %1000 != 0
            mods |= MOD_CBM
        if keys & %0100 != 0
            mods |= MOD_CTRL
        return mods
    }

    ; MEGA (the MEGA65's C=) and a menu's hotkey opens it
    const ubyte MENU_MODS = MOD_CBM
    ; the name of the C= key in a menu's shortcut ("mega-x")
    str MOD_CBM_LABEL = "mega-"

    ; shift with a cursor key selects: the cursor keys are four keys (to be checked on
    ; the machine)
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
    ; window at $a000
    sub ram_top() -> uword {
        if xmem.OVERLAYS
            return $a000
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
