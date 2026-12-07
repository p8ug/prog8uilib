%zeropage basicsafe
%import textio
%import strings
%import uilib
%import uilib_files

; A menu bar, pull-down menus, a pop-up menu, a list, a file picker and an
; input field, laid out like a front end for a make tool.  F1 opens the
; menu bar, as does a menu's hotkey (f, b or o); t opens the target pop-up;
; STOP/ESC on the desktop quits.
main {
    const ubyte CMD_OPEN = 1
    const ubyte CMD_SAVE = 2
    const ubyte CMD_QUIT = 3
    const ubyte CMD_MAKE = 4
    const ubyte CMD_CLEAN = 5
    const ubyte CMD_REBUILD = 6
    const ubyte CMD_TARGET = 7
    const ubyte CMD_NAME = 8
    const ubyte CMD_VERBOSE = 9
    const ubyte CMD_ABOUT = 10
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
    uilib.MenuItem[3] options_items = [
        ["&Target...", CMD_TARGET, 0],
        ["&Name...", CMD_NAME, 0],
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

    uilib.Style style = [uilib.NULL, uilib.COLOR_LIGHT_GRAY, uilib.COLOR_RED, uilib.COLOR_DARK_GRAY, uilib.NULL]
    uilib.MenuBar bar = [&&menus[0], len(menus), 0, &&style]

    ; the list of all targets: more than its window shows
    uword[16] @nosplit target_names = [
        "amiga500", "appleii", "atari", "c128", "c64", "coco2", "cx16", "dos",
        "f256", "gametank", "mega65", "nes", "pet32", "plus4", "snes", "vic20"
    ]
    uilib.ListBox target_list = [&&target_names, len(target_names), "Target", 0, 0, 16, 10]

    ; the program's name, and the field to edit it in
    str name = "?" * 24
    uilib.InputField name_field = [&&name, len(name) + 1, 0, 0, 16, 0]
    uilib.Window name_window = [uilib.NULL, uilib.NULL, 0, 0, uilib.NULL, 0, 0, 20, 3]
    uilib.Title name_title = ["Name", uilib.SPACE, uilib.Justify::center, uilib.Alignment::topline, 0]

    ubyte target = 4                ; c64
    str message = "?" * 60

    sub start() {
        uilib.init()
        txt.lowercase()
        txt.cls()
        void strings.copy("hello", name)
        draw_desktop()
        uilib.menubar_draw(&&bar)
        status("F1 menu  t target  STOP quit")

        repeat {
            ubyte command = 0
            ubyte key = uilib.getkey()
            when key {
                uilib.KEY_F1 -> command = uilib.menubar_run(&&bar, 0)
                uilib.KEY_ESCAPE -> command = CMD_QUIT
                't' -> command = choose_target_popup()
                else -> {
                    ubyte index = uilib.menubar_find(&&bar, key)
                    if index != 255
                        command = uilib.menubar_run(&&bar, index)
                }
            }
            when command {
                0 -> status("nothing chosen")
                CMD_OPEN -> open_file()
                CMD_ABOUT -> status("uilib menu demo")
                CMD_MAKE -> make("make ")
                CMD_REBUILD -> make("make clean all ")
                CMD_CLEAN -> make("make clean ")
                CMD_VERBOSE -> status("verbose")
                CMD_TARGET -> choose_target()
                CMD_NAME -> edit_name()
                CMD_QUIT -> {
                    txt.cls()
                    return
                }
            }
        }
    }

    ; "make ... name for target" on the status line
    sub make(str what) {
        void strings.copy(what, message)
        void strings.append(message, name)
        void strings.append(message, " for ")
        void strings.append(message, target_names[target])
        status(message)
    }

    ; the file picker, in the middle of the screen
    sub open_file() {
        status("reading the directory...")
        ubyte height = min(uilib.screen_height - 4, 14)
        ubyte col = uilib.screen_width / 2 - 10
        ubyte row = (uilib.screen_height - height) / 2
        uword file = uilib.file_pick("Open", uilib.NULL, &&style, col, row, 20, height)
        if file == uilib.NULL
            status("no file chosen")
        else {
            void strings.copy("open ", message)
            void strings.append(message, file)
            status(message)
        }
    }

    ; the list of all targets
    sub choose_target() {
        target_list.col = uilib.screen_width / 2 - 8
        target_list.row = uilib.screen_height / 2 - 5
        ubyte chosen = uilib.list_run(&&target_list, &&style, target)
        if chosen == 255
            status("no target chosen")
        else {
            target = chosen
            make("target ")
        }
    }

    ; the target pop-up menu
    sub choose_target_popup() -> ubyte {
        ubyte col = uilib.screen_width / 2 - 9
        ubyte row = uilib.screen_height / 2 - 3
        when uilib.menu_popup(&&target_menu, &&style, col, row) {
            CMD_T_C64 -> target = 4
            CMD_T_C128 -> target = 3
            CMD_T_CX16 -> target = 6
            CMD_T_MEGA65 -> target = 10
            else -> {
                status("no target chosen")
                return 0
            }
        }
        make("target ")
        return 0
    }

    ; a window with the name's input field
    sub edit_name() {
        name_window.start_col = uilib.screen_width / 2 - 10
        name_window.start_row = uilib.screen_height / 2 - 2
        name_window.color = style.color
        name_title.color = style.color
        name_window.title = &&name_title
        name_field.col = name_window.start_col + 2
        name_field.row = name_window.start_row + 1
        name_field.color = style.color

        bool saved = uilib.save_rect(name_window.start_col, name_window.start_row, name_window.width + 1, name_window.height + 1)
        uilib.window(&&name_window)
        bool ok = uilib.input_run(&&name_field)
        if saved
            uilib.restore_rect()
        if ok
            make("name ")
        else
            status("name not changed")
    }

    ; a pattern under the menu bar, down to the status line
    sub draw_desktop() {
        ubyte row
        for row in 1 to uilib.screen_height - 2 {
            uilib.fill(0, row, uilib.screen_width, uilib.GLYPH_SHADE, uilib.COLOR_BLUE, false)
        }
    }

    ; the bottom row: reversed, like the menu bar
    sub status(str text) {
        ubyte row = uilib.screen_height - 1
        uilib.fill(0, row, uilib.screen_width, uilib.SPACE, style.color, true)
        void uilib.draw_label(1, row, text, style.color, style.hot_color, true)
    }
}
