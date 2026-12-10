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
    ; the screen and its colours are in the video chip's memory, which
    ; xrects cannot copy: the screen under menus is kept in the save buffer,
    ; in an extended memory build too
    const bool SCREEN_IN_MEMORY = false
    const uword SCREEN_RAM = 0
    const uword COLOR_RAM = 0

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


    ; what the machine needs before the library is used: nothing
    sub init_platform() {
    }
}
