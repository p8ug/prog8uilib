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
    ; the screen and its colours in main memory, for the copies of an
    ; extended memory build: none, there is no xmem here yet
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

    ; what the machine needs before the library is used: nothing
    sub init_platform() {
    }
}
