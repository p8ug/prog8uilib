; uilib for the c64.
%import uilib_cbm
%import uilib_colors_c64

uilib {
%option merge
    alias text_color = cbm.COLOR

    ; bytes for the screen under menus and dialogs
    const uword SAVE_SIZE = 2048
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

    ; what the machine needs before the library is used: nothing
    sub init_platform() {
        ; shift and C= must not switch the character set: C= is held for
        ; key commands (the KERNAL's MODE flag)
        @($0291) = $80
    }
}
