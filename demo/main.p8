%import strings
%import textio
%import uilib
main {
    sub start() {
        bool lowercase

        ^^uilib.Shadow drop1 = [ $66, uilib.COLOR_DARK_GRAY ]
        ^^uilib.Shadow drop2 = [ $a0, uilib.COLOR_DARK_GRAY ]
        ^^uilib.Shadow drop3 = [ $69, uilib.COLOR_DARK_GRAY ]
        ^^uilib.Shadow drop4 = [ $5f, uilib.COLOR_DARK_GRAY ]
        ^^uilib.Shadow drop5 = [ $7f, uilib.COLOR_DARK_GRAY ]
;        ^^uilib.Shadow drop6 = [ uilib.NULL, uilib.COLOR_DARK_GRAY ]

        ^^uilib.Title menu_title = [ sc:"menu", uilib.SPACE, uilib.Justify::center, uilib.NULL, uilib.COLOR_WHITE ]
        ^^uilib.Title help_title = [ sc:"help", uilib.SPACE, uilib.Justify::center, uilib.Alignment::topline, uilib.COLOR_GREEN ]
        ^^uilib.Title status_title = [ sc:"status", uilib.SPACE, uilib.Justify::center, uilib.Alignment::topline, uilib.COLOR_RED ]

        ^^uilib.Title shadow1_title = [ sc:"shadow1", uilib.SPACE, uilib.Justify::center, uilib.Alignment::above, uilib.COLOR_WHITE ]
        ^^uilib.Title shadow2_title = [ sc:"shadow2", uilib.SPACE, uilib.Justify::center, uilib.Alignment::above, uilib.COLOR_WHITE ]

        ^^uilib.Window menu = ^^uilib.Window: []
        ^^uilib.Window help = ^^uilib.Window: []
        ^^uilib.Window center = ^^uilib.Window: []
        ^^uilib.Window status = ^^uilib.Window: []
        ^^uilib.Window shadow1 = ^^uilib.Window: []
        ^^uilib.Window shadow2 = ^^uilib.Window: []

        ; initialize structures
        menu.theme = uilib.theme1
;        menu.theme = uilib.theme_nosides
        menu.title = menu_title
        menu.color = uilib.text_color
        ; geometry
        menu.start_col = 0
        menu.start_row = 0
        menu.width = 11
        menu.height = 10

        help.theme = uilib.theme2
        help.title = help_title
        help.color = uilib.text_color
        ; geometry
        help.start_col = 11
        help.start_row = 0
        help.width = 29
        help.height = 10

        center.theme = uilib.theme3
        center.title = uilib.NULL
        center.color = uilib.text_color
        ; geometry
        center.start_col = 0
        center.start_row = 10
        center.width = 40
        center.height = 10

        status.theme = uilib.theme5
        status.title = status_title
        status.color = uilib.text_color
        ; geometry
        status.start_col = 0
        status.start_row = 20
        status.width = 40
        status.height = 5

        shadow1.theme = uilib.theme1
        shadow1.title = shadow1_title
        shadow1.shadow = drop1
        shadow1.color = uilib.text_color
        ; geometry
        shadow1.start_col = 0
        shadow1.start_row = 1
        shadow1.width = 17
        shadow1.height = 17

        shadow2.theme = uilib.theme1
        shadow2.title = shadow2_title
        shadow2.shadow = drop2
        shadow2.color = uilib.text_color
        ; geometry
        shadow2.start_col = 19
        shadow2.start_row = 1
        shadow2.width = 17
        shadow2.height = 17

        lowercase = true
        if lowercase {
            txt.lowercase()
            menu.title.text = sc:"MENU"
            status.title.text = sc:"Status"
            status.theme = uilib.theme4 as uword
        }
        uilib.window(menu)
        uilib.window(help)
        uilib.window(center)
        uilib.window(status)

        void txt.waitkey()
        txt.lowercase()
        txt.cls()
        uilib.window(shadow1)
        uilib.window(shadow2)

        void txt.waitkey()
        txt.cls()

        shadow1.title.text = sc:"shadow3"
        shadow1.shadow = drop3
        uilib.window(shadow1)

        shadow2.title.text = sc:"shadow4"
        shadow2.shadow = drop4
        uilib.window(shadow2)

        void txt.waitkey()
        txt.lowercase()
        txt.cls()

        shadow1.title.text = sc:"shadow5"
        shadow1.shadow = drop5
        uilib.window(shadow1)

        shadow2.title.text = sc:"shadow6"
        shadow2.shadow = uilib.NULL
        uilib.window(shadow2)

        void txt.waitkey()
    }
}
