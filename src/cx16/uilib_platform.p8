; uilib for the cx16.
%import uilib_cbm
%import uilib_colors_c64

uilib {
%option merge
    &ubyte text_color = $02cd     ; the KERNAL's current colour

    ; bytes for the screen under menus and dialogs
    const uword SAVE_SIZE = 4096
}
