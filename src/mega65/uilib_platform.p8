; uilib for the mega65.
%import uilib_cbm
%import uilib_colors_c64

uilib {
%option merge
    alias text_color = cbm.COLOR

    ; bytes for the screen under menus and dialogs
    const uword SAVE_SIZE = 4096
    ; the screen and its colours in main memory, for the copies of an
    ; extended memory build: none, there is no xmem here yet
    const uword SCREEN_RAM = 0
    const uword COLOR_RAM = 0

    ; what the machine needs before the library is used: nothing
    sub init_platform() {
    }
}
