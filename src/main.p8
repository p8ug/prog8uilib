%import strings
%import textio
%import ui
main {
    sub start() {
        bool lowercase

        ^^ui.Shadow drop1 = [ $66, ui.COLOR_DARK_GRAY ]
        ^^ui.Shadow drop2 = [ $a0, ui.COLOR_DARK_GRAY ]
        ^^ui.Shadow drop3 = [ $69, ui.COLOR_DARK_GRAY ]
        ^^ui.Shadow drop4 = [ $5f, ui.COLOR_DARK_GRAY ]
        ^^ui.Shadow drop5 = [ $7f, ui.COLOR_DARK_GRAY ]
;        ^^ui.Shadow drop6 = [ ui.NULL, ui.COLOR_DARK_GRAY ]

        ^^ui.Title menu_title = [ sc:"menu", ui.SPACE, ui.Justify::center, ui.NULL, ui.COLOR_WHITE ]
        ^^ui.Title help_title = [ sc:"help", ui.SPACE, ui.Justify::center, ui.Alignment::topline, ui.COLOR_GREEN ]
        ^^ui.Title status_title = [ sc:"status", ui.SPACE, ui.Justify::center, ui.Alignment::topline, ui.COLOR_RED ]

        ^^ui.Title shadow1_title = [ sc:"shadow1", ui.SPACE, ui.Justify::center, ui.Alignment::above, ui.COLOR_WHITE ]
        ^^ui.Title shadow2_title = [ sc:"shadow2", ui.SPACE, ui.Justify::center, ui.Alignment::above, ui.COLOR_WHITE ]

        ^^ui.Window menu = ^^ui.Window: []
        ^^ui.Window help = ^^ui.Window: []
        ^^ui.Window center = ^^ui.Window: []
        ^^ui.Window status = ^^ui.Window: []
        ^^ui.Window shadow1 = ^^ui.Window: []
        ^^ui.Window shadow2 = ^^ui.Window: []

        ; initialize structures
        menu.theme = ui.theme1
;        menu.theme = ui.theme_nosides
        menu.title = menu_title
        menu.color = ui.text_color
        ; geometry
        menu.start_col = 0
        menu.start_row = 0
        menu.width = 11
        menu.height = 10

        help.theme = ui.theme2
        help.title = help_title
        help.color = ui.text_color
        ; geometry
        help.start_col = 11
        help.start_row = 0
        help.width = 29
        help.height = 10

        center.theme = ui.theme3
        center.title = ui.NULL
        center.color = ui.text_color
        ; geometry
        center.start_col = 0
        center.start_row = 10
        center.width = 40
        center.height = 10

        status.theme = ui.theme5
        status.title = status_title
        status.color = ui.text_color
        ; geometry
        status.start_col = 0
        status.start_row = 20
        status.width = 40
        status.height = 5

        shadow1.theme = ui.theme1
        shadow1.title = shadow1_title
        shadow1.shadow = drop1
        shadow1.color = ui.text_color
        ; geometry
        shadow1.start_col = 0
        shadow1.start_row = 1
        shadow1.width = 17
        shadow1.height = 17

        shadow2.theme = ui.theme1
        shadow2.title = shadow2_title
        shadow2.shadow = drop2
        shadow2.color = ui.text_color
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
            status.theme = ui.theme4 as uword
        }
        ui.window(menu)
        ui.window(help)
        ui.window(center)
        ui.window(status)

        void txt.waitkey()
        txt.lowercase()
        txt.cls()
        ui.window(shadow1)
        ui.window(shadow2)

        void txt.waitkey()
        txt.cls()

        shadow1.title.text = sc:"shadow3"
        shadow1.shadow = drop3
        ui.window(shadow1)

        shadow2.title.text = sc:"shadow4"
        shadow2.shadow = drop4
        ui.window(shadow2)

        void txt.waitkey()
        txt.lowercase()
        txt.cls()

        shadow1.title.text = sc:"shadow5"
        shadow1.shadow = drop5
        ui.window(shadow1)

        shadow2.title.text = sc:"shadow6"
        shadow2.shadow = ui.NULL
        ui.window(shadow2)

        void txt.waitkey()
    }
}
