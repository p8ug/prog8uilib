%import textio
%import uilib

; A menu bar, pull-down menus and a pop-up menu, laid out like a front end
; for a make tool.  F1 opens the menu bar, as does a menu's hotkey (f, b
; or o); t opens the target pop-up; STOP/ESC on the desktop quits.
main {
    const ubyte CMD_OPEN = 1
    const ubyte CMD_SAVE = 2
    const ubyte CMD_QUIT = 3
    const ubyte CMD_MAKE = 4
    const ubyte CMD_CLEAN = 5
    const ubyte CMD_REBUILD = 6
    const ubyte CMD_TARGET = 7
    const ubyte CMD_VERBOSE = 8
    const ubyte CMD_ABOUT = 9
    ; the targets of the pop-up
    const ubyte CMD_T_C64 = 20
    const ubyte CMD_T_C128 = 21
    const ubyte CMD_T_CX16 = 22
    const ubyte CMD_T_MEGA65 = 23

    uilib.MenuItem[5] file_items = [
        ["&Open...", CMD_OPEN, 0],
        ["&Save", CMD_SAVE, uilib.MENU_DISABLED],
        [uilib.NULL, 0, 0],
        ["&About", CMD_ABOUT, 0],
        ["E&xit", CMD_QUIT, 0]
    ]
    uilib.MenuItem[4] build_items = [
        ["&Make", CMD_MAKE, 0],
        ["&Rebuild all", CMD_REBUILD, 0],
        [uilib.NULL, 0, 0],
        ["&Clean", CMD_CLEAN, 0]
    ]
    uilib.MenuItem[2] options_items = [
        ["&Target...", CMD_TARGET, 0],
        ["&Verbose", CMD_VERBOSE, 0]
    ]
    uilib.MenuItem[4] target_items = [
        ["C&64", CMD_T_C64, 0],
        ["C12&8", CMD_T_C128, 0],
        ["&Commander X16", CMD_T_CX16, 0],
        ["&MEGA65", CMD_T_MEGA65, 0]
    ]

    uilib.Menu[3] menus = [
        ["&File", &&file_items[0], len(file_items), 0],
        ["&Build", &&build_items[0], len(build_items), 0],
        ["&Options", &&options_items[0], len(options_items), 0]
    ]
    uilib.Menu target_menu = ["Target", &&target_items[0], len(target_items), 0]

    uilib.MenuStyle style = [uilib.NULL, uilib.COLOR_LIGHT_GRAY, uilib.COLOR_RED, uilib.COLOR_DARK_GRAY, uilib.NULL]
    uilib.MenuBar bar = [&&menus[0], len(menus), 0, &&style]

    sub start() {
        uilib.init()
        txt.lowercase()
        txt.cls()
        draw_desktop()
        uilib.menubar_draw(&&bar)
        status("F1 menu  t target  STOP quit")

        repeat {
            ubyte command = 0
            ubyte key = uilib.getkey()
            when key {
                uilib.KEY_F1 -> command = uilib.menubar_run(&&bar, 0)
                uilib.KEY_ESCAPE -> command = CMD_QUIT
                't' -> command = choose_target()
                else -> {
                    ubyte index = uilib.menubar_find(&&bar, key)
                    if index != 255
                        command = uilib.menubar_run(&&bar, index)
                }
            }
            when command {
                0 -> status("nothing chosen")
                CMD_OPEN -> status("Open...")
                CMD_ABOUT -> status("uilib menu demo")
                CMD_MAKE -> status("make")
                CMD_REBUILD -> status("make clean all")
                CMD_CLEAN -> status("make clean")
                CMD_VERBOSE -> status("verbose")
                CMD_TARGET -> command = choose_target()
                CMD_QUIT -> {
                    txt.cls()
                    return
                }
            }
        }
    }

    ; the target pop-up, in the middle of the screen
    sub choose_target() -> ubyte {
        ubyte col = uilib.screen_width / 2 - 9
        ubyte row = uilib.screen_height / 2 - 3
        when uilib.menu_popup(&&target_menu, &&style, col, row) {
            CMD_T_C64 -> status("target c64")
            CMD_T_C128 -> status("target c128")
            CMD_T_CX16 -> status("target cx16")
            CMD_T_MEGA65 -> status("target mega65")
            else -> status("no target chosen")
        }
        return 255
    }

    ; a pattern under the menu bar, down to the status line
    sub draw_desktop() {
        ubyte row
        for row in 1 to uilib.screen_height - 2 {
            uilib.fill(0, row, uilib.screen_width, uilib.GLYPH_SHADE, uilib.COLOR_BLUE, false)
        }
    }

    ; the bottom row: reversed, like the menu bar
    sub status(str message) {
        ubyte row = uilib.screen_height - 1
        uilib.fill(0, row, uilib.screen_width, uilib.SPACE, style.color, true)
        void uilib.draw_label(1, row, message, style.color, style.hot_color, true)
    }
}
