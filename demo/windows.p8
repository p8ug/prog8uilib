%import textio
%import uilib

; Draws three pages of windows, waiting for a key after each.
; The layout follows the size of the screen.
main {
    sub start() {
        uilib.init()
        ; an extended memory build (uilib_features.USE_XMEM) stops here
        ; without an REU, or with one that is too small, saying what it needs
        if xmem.AVAILABLE and uilib_features.USE_XMEM and not xmem.require() {
            ; (the program resets the machine when it ends: keep the message)
            txt.print("press a key")
            void uilib.getkey()
            return
        }
        ubyte w = uilib.screen_width
        ubyte h = uilib.screen_height

        ^^uilib.Shadow drop1 = [ uilib.GLYPH_SHADE, uilib.COLOR_DARK_GRAY ]
        ^^uilib.Shadow drop2 = [ uilib.GLYPH_BLOCK, uilib.COLOR_DARK_GRAY ]
        ^^uilib.Shadow drop3 = [ $69, uilib.COLOR_DARK_GRAY ]
        ^^uilib.Shadow drop4 = [ $5f, uilib.COLOR_DARK_GRAY ]
        ^^uilib.Shadow drop5 = [ $7f, uilib.COLOR_DARK_GRAY ]

        ^^uilib.Title menu_title = [ "menu", uilib.SPACE, uilib.Justify::center, uilib.Alignment::topline, uilib.COLOR_WHITE ]
        ^^uilib.Title help_title = [ "help", uilib.SPACE, uilib.Justify::left, uilib.Alignment::topline, uilib.COLOR_GREEN ]
        ^^uilib.Title status_title = [ "status", uilib.SPACE, uilib.Justify::right, uilib.Alignment::topline, uilib.COLOR_RED ]
        ^^uilib.Title shadow1_title = [ "shadow1", uilib.SPACE, uilib.Justify::center, uilib.Alignment::above, uilib.COLOR_WHITE ]
        ^^uilib.Title shadow2_title = [ "shadow2", uilib.SPACE, uilib.Justify::center, uilib.Alignment::above, uilib.COLOR_WHITE ]

        ^^uilib.Window menu = ^^uilib.Window: []
        ^^uilib.Window help = ^^uilib.Window: []
        ^^uilib.Window center = ^^uilib.Window: []
        ^^uilib.Window status = ^^uilib.Window: []
        ^^uilib.Window shadow1 = ^^uilib.Window: []
        ^^uilib.Window shadow2 = ^^uilib.Window: []

        ; page 1: four windows that fill the screen
        ubyte top_height = h * 2 / 5

        menu.theme = uilib.theme1
        menu.title = menu_title
        menu.color = uilib.text_color
        menu.start_col = 0
        menu.start_row = 0
        menu.width = max(w / 4 + 1, 8)
        menu.height = top_height

        help.theme = uilib.theme2
        help.title = help_title
        help.color = uilib.text_color
        help.start_col = menu.width
        help.start_row = 0
        help.width = w - menu.width
        help.height = top_height

        center.theme = uilib.theme3
        center.title = uilib.NULL
        center.color = uilib.text_color
        center.start_col = 0
        center.start_row = top_height
        center.width = w
        center.height = top_height

        status.theme = uilib.theme5
        status.title = status_title
        status.color = uilib.text_color
        status.start_col = 0
        status.start_row = top_height * 2
        status.width = w
        status.height = h - status.start_row

        ; page 2 and 3: two windows with shadows, side by side
        ubyte shadow_width = (w - 6) / 2

        shadow1.theme = uilib.theme1
        shadow1.title = shadow1_title
        shadow1.shadow = drop1
        shadow1.color = uilib.text_color
        shadow1.start_col = 0
        shadow1.start_row = 1
        shadow1.width = shadow_width
        shadow1.height = h - 8

        shadow2.theme = uilib.theme1
        shadow2.title = shadow2_title
        shadow2.shadow = drop2
        shadow2.color = uilib.text_color
        shadow2.start_col = shadow_width + 2
        shadow2.start_row = 1
        shadow2.width = shadow_width
        shadow2.height = h - 8

        txt.lowercase()
        txt.cls()
        menu.title.text = "MENU"
        status.title.text = "Status"
        status.theme = uilib.theme4
        uilib.window(menu)
        uilib.window(help)
        uilib.window(center)
        uilib.window(status)
        void txt.waitkey()

        txt.cls()
        uilib.window(shadow1)
        uilib.window(shadow2)
        void txt.waitkey()

        txt.cls()
        shadow1.title.text = "shadow3"
        shadow1.shadow = drop3
        uilib.window(shadow1)
        shadow2.title.text = "shadow4"
        shadow2.shadow = drop4
        uilib.window(shadow2)
        void txt.waitkey()

        txt.cls()
        shadow1.title.text = "shadow5"
        shadow1.shadow = drop5
        uilib.window(shadow1)
        shadow2.title.text = "Shadow6"
        shadow2.shadow = uilib.NULL
        uilib.window(shadow2)
        void txt.waitkey()
    }
}
