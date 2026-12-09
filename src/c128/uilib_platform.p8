; uilib for the c128.
%import uilib_cbm
%import uilib_colors_c64

uilib {
%option merge
    alias text_color = cbm.COLOR

    ; bytes for the screen under menus and dialogs
    const uword SAVE_SIZE = 2048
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

    ; what the machine needs before the library is used: nothing
    sub init_platform() {
    }
}
