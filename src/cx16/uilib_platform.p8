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

    ; what the machine needs before the library is used: nothing
    sub init_platform() {
    }
}
