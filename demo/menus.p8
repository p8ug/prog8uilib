%import textio
%import strings
%import conv
%import uilib
%import uilib_files

; A menu bar, pull-down menus, a pop-up menu, a list, a file picker, an
; input field, a dialog, message boxes, a status line and text views, laid
; out like a front end for a make tool.  F1 opens the menu bar, as does a
; menu's hotkey with C= (C=-F, C=-B, C=-P; Alt on the X16, the bare letter
; on the PET); the status line's keys F3, F5 and F7 open a file, make and
; show the log; the key commands C=-T, C=-O, C=-L and C=-Q open the target
; pop-up, open a file, show the log and quit, as does STOP/ESC on the
; desktop.
main {
    const ubyte CMD_OPEN = 1
    const ubyte CMD_SAVE = 2
    const ubyte CMD_QUIT = 3
    const ubyte CMD_MAKE = 4
    const ubyte CMD_CLEAN = 5
    const ubyte CMD_REBUILD = 6
    const ubyte CMD_TARGET = 7
    const ubyte CMD_NAME = 8
    const ubyte CMD_SETTINGS = 9
    const ubyte CMD_ABOUT = 10
    const ubyte CMD_LOG = 11
    const ubyte CMD_MENU = 12
    const ubyte CMD_POPUP = 13
    const ubyte CMD_DRIVE = 14
    ; the targets of the pop-up
    const ubyte CMD_T_C64 = 20
    const ubyte CMD_T_C128 = 21
    const ubyte CMD_T_CX16 = 22
    const ubyte CMD_T_MEGA65 = 23

    ; Save log as and its prompts, and Drive, but not on the VIC-20 and the
    ; PET, whose demos have no room for them
    const bool DISK_EXTRAS = sys.target != 20 and sys.target != 32

    uilib.MenuItem[6] file_items = [
        ["&Open...", CMD_OPEN, 0],
        ["&Drive...", CMD_DRIVE, if DISK_EXTRAS 0 else uilib.MENU_DISABLED],
        ["&Save log as...", CMD_SAVE, if DISK_EXTRAS 0 else uilib.MENU_DISABLED],
        [uilib.NULL, 0, 0],
        ["&About", CMD_ABOUT, 0],
        ["E&xit", CMD_QUIT, 0]
    ]
    uilib.MenuItem[6] build_items = [
        ["&Make", CMD_MAKE, 0],
        ["&Rebuild all", CMD_REBUILD, 0],
        [uilib.NULL, 0, 0],
        ["&Clean", CMD_CLEAN, 0],
        [uilib.NULL, 0, 0],
        ["&Log", CMD_LOG, 0]
    ]
    uilib.MenuItem[3] options_items = [
        ["&Target...", CMD_TARGET, 0],
        ["&Name...", CMD_NAME, 0],
        ["&Settings...", CMD_SETTINGS, 0]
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
        ["O&ptions", &&options_items[0], len(options_items), 0]
    ]
    uilib.Menu target_menu = ["Target", &&target_items[0], len(target_items), 0]

    uilib.Style style = [uilib.NULL, uilib.COLOR_LIGHT_GRAY, uilib.COLOR_RED, uilib.COLOR_DARK_GRAY, uilib.NULL]
    uilib.MenuBar bar = [&&menus[0], len(menus), 0, &&style]

    uilib.StatusItem[4] status_items = [
        ["F1 Menu", uilib.KEY_F1, CMD_MENU],
        ["F3 Open", uilib.KEY_F3, CMD_OPEN],
        ["F5 Make", uilib.KEY_F5, CMD_MAKE],
        ["F7 Log", uilib.KEY_F7, CMD_LOG]
    ]
    uilib.StatusLine status_line = [&&status_items[0], len(status_items), 0, &&style]

    ; key commands, as in C64 OS ("Open:2oo" is C=-O); with the menus'
    ; modifiers, so that on the PET, without C=, they are the bare letters
    uilib.KeyCommand[4] key_commands = [
        ['t', uilib.MENU_MODS, CMD_POPUP],
        ['o', uilib.MENU_MODS, CMD_OPEN],
        ['l', uilib.MENU_MODS, CMD_LOG],
        ['q', uilib.MENU_MODS, CMD_QUIT]
    ]

    ; the log of what the demo did, and a text view to show it or a file in
    ; (less on the VIC-20, whose 24 KB the demo nearly fills)
    const uword LOG_SIZE = if sys.target == 20 512 else if sys.target == 32 768 else 1024
    const uword FILE_SIZE = if sys.target == 20 1024 else if sys.target == 32 1536 else 2048
    ; in an extended memory build they are in the REU (textbuf_open()), and
    ; larger, and take a byte each of main memory
    const uword XLOG_SIZE = 8192
    const uword XFILE_SIZE = 32768
    uilib.TextBuffer log = [memory("log", if uilib.XMEM 1 else LOG_SIZE, 1), LOG_SIZE, 0, 0]
    uilib.TextBuffer file_text = [memory("file_text", if uilib.XMEM 1 else FILE_SIZE, 1), FILE_SIZE, 0, 0]
    uilib.TextView view = [uilib.NULL, uilib.NULL, 0, 1, 0, 0, 0, 0, false]

    ; the list of all targets: more than its window shows
    uword[16] @nosplit target_names = [
        "amiga500", "appleii", "atari", "c128", "c64", "coco2", "cx16", "dos",
        "f256", "gametank", "mega65", "nes", "pet32", "plus4", "snes", "vic20"
    ]
    uilib.ListBox target_list = [&&target_names, len(target_names), "Target", 0, 0, 16, 10, 0, 0, false]

    ; the program's name, and the field to edit it in
    str name = "?" * 24
    ; the log's file name, for Save log as, and whether make changed the
    ; log since it was saved
    str log_name = "?" * 16
    bool log_changed = false
    uilib.InputField name_field = [&&name, len(name) + 1, 0, 0, 16, 0]
    uilib.Window name_window = [uilib.NULL, uilib.NULL, 0, 0, uilib.NULL, 0, 0, 20, 3]
    uilib.Title name_title = ["Name", uilib.SPACE, uilib.Justify::center, uilib.Alignment::topline, 0]

    ; the settings dialog: what it changes is in its controls
    const ubyte SET_TARGET = 2
    const ubyte SET_VERBOSE = 3
    const ubyte SET_OUTPUT = 5
    const ubyte SETTINGS_WIDTH = 22
    const ubyte SETTINGS_HEIGHT = 17
    uilib.Control[8] settings_controls = [
        [uilib.ControlKind::label, "&Name:", 2, 1, 0, 0, uilib.NULL, 0, 0],
        [uilib.ControlKind::input, uilib.NULL, 8, 1, 12, 0, &name, len(name) + 1, 0],
        [uilib.ControlKind::list, "&Target", 2, 3, 18, 6, &target_names, len(target_names), 4],
        [uilib.ControlKind::check, "&Verbose", 2, 10, 0, 0, uilib.NULL, 0, 0],
        [uilib.ControlKind::label, "Output:", 2, 12, 0, 0, uilib.NULL, 0, 0],
        [uilib.ControlKind::radio, "&Program|&Disk", 10, 12, 0, 0, uilib.NULL, 0, 0],
        [uilib.ControlKind::button, "&Ok", 2, 15, 0, 0, uilib.NULL, 0, 1],
        [uilib.ControlKind::button, "&Cancel", 9, 15, 0, 0, uilib.NULL, 0, 0]
    ]
    uilib.Dialog settings = ["Settings", &&settings_controls[0], len(settings_controls), 0, 0, SETTINGS_WIDTH, SETTINGS_HEIGHT, 1]

    ubyte target = 4                ; c64
    str message = "?" * 60

    sub start() {
        uilib.init()
        uilib.menu_close_key = uilib.KEY_F1      ; F1 opens the menu bar and closes it
        defer uilib.done()
        void uilib.textbuf_open(&&log, "demo_log", XLOG_SIZE)
        void uilib.textbuf_open(&&file_text, "demo_file", XFILE_SIZE)
        ; an extended memory build (uilib_features.USE_XMEM) stops here
        ; without an REU, or with one that is too small, saying what it needs
        if uilib.XMEM and not xmem.require() {
            ; (the program resets the machine when it ends: keep the message)
            txt.print("press a key")
            void uilib.getkey()
            return
        }
        txt.lowercase()
        txt.cls()
        void strings.copy("hello", name)
        void strings.copy("log", log_name)
        uilib.textbuf_clear(&&log)
        draw_desktop()
        uilib.menubar_draw(&&bar)
        status_line.row = uilib.screen_height - 1
        uilib.statusline_draw(&&status_line)
        uilib.menu_set_shortcuts(&&key_commands[0], len(key_commands))
        show_hint()

        repeat {
            ubyte key = uilib.getkey()
            ubyte command = uilib.statusline_command(&&status_line, key)
            if command == 0
                command = uilib.key_command(&&key_commands[0], len(key_commands), key)
            if key == uilib.KEY_ESCAPE
                command = CMD_QUIT
            if command == 0 {
                ; C= and a menu's hotkey (the bare hotkey on the PET)
                ubyte index = uilib.menubar_find(&&bar, key)
                if index != 255
                    command = uilib.menubar_run(&&bar, index)
            }
            if command == CMD_POPUP
                command = choose_target_popup()
            if command == CMD_MENU
                command = uilib.menubar_run(&&bar, 0)
            when command {
                0 -> status("nothing chosen")
                CMD_LOG -> show_log()
                CMD_OPEN -> open_file()
                CMD_ABOUT -> about()
                CMD_MAKE -> make("make ")
                CMD_REBUILD -> make("make clean all ")
                CMD_CLEAN -> make("make clean ")
                CMD_SETTINGS -> edit_settings()
                CMD_TARGET -> choose_target()
                CMD_NAME -> edit_name()
                CMD_SAVE -> void save_log()
                CMD_DRIVE -> choose_drive()
                CMD_QUIT -> {
                    if may_leave() {
                        txt.cls()
                        return
                    }
                    status("not leaving")
                }
            }
        }
    }

    ; how to open the menus and the key commands, with this machine's name
    ; for C= (none on the PET, where the bare letters do it)
    sub show_hint() {
        str prefix = "?" * 6
        prefix[0] = 0
        if uilib.MENU_MODS != 0
            void strings.copy(uilib.MOD_CBM_LABEL, prefix)
        void strings.copy(prefix, message)
        void strings.append(message, "f/b/p menus  ")
        void strings.append(message, prefix)
        void strings.append(message, "t target  ")
        void strings.append(message, prefix)
        void strings.append(message, "q quit")
        status(message)
    }

    ; "make ... name for target" on the message line, and what make would
    ; say in the log
    ; File, Save log as: the log to a file of the name chosen
    sub save_log() -> bool {
        if DISK_EXTRAS {
            if not uilib.file_save("Save log as", log_name, len(log_name) + 1, uilib.NULL, &&style) {
                status("not saved")
                return false
            }
            status("saving the log...")
            if not uilib.write_file_text(log_name, &&log) {
                void uilib.msg_box("Save", "the log could\nnot be saved", "&Ok", &&style)
                status("not saved")
                return false
            }
            log_changed = false
            void strings.copy("saved ", message)
            void strings.append(message, log_name)
            status(message)
            return true
        }
        return false
    }

    ; File, Drive: the drive for Open and Save log as
    sub choose_drive() {
        if DISK_EXTRAS {
            if uilib.drive_choose(&&style) {
                void strings.copy("drive ", message)
                void strings.append(message, conv.str_ub(uilib.current_drive))
                status(message)
            }
        }
    }

    ; leaving: a changed log may be saved first ("save the changes?"), else
    ; "leave the make tool?"
    sub may_leave() -> bool {
        if DISK_EXTRAS and log_changed {
            when uilib.ask_save_changes("the log", &&style) {
                uilib.ANSWER_SAVE -> return save_log()
                uilib.ANSWER_DISCARD -> return true
            }
            return false
        }
        return uilib.msg_box("Exit", "Leave the make tool?", "&Yes|&No", &&style) == 0
    }

    sub make(str what) {
        void strings.copy(what, message)
        void strings.append(message, name)
        void strings.append(message, " for ")
        void strings.append(message, target_names[target])
        if settings_controls[SET_VERBOSE].value != 0
            void strings.append(message, " -v")
        if settings_controls[SET_OUTPUT].value == 1
            void strings.append(message, " disk")
        status(message)
        if what[0] == 'm' {
            log_changed = true
            uilib.textbuf_add(&&log, "p8c -target ")
            uilib.textbuf_add(&&log, target_names[target])
            uilib.textbuf_add(&&log, " ")
            uilib.textbuf_add(&&log, name)
            uilib.textbuf_line(&&log, ".p8")
            uilib.textbuf_line(&&log, "  parsing, checking, optimizing")
            uilib.textbuf_line(&&log, "  writing assembly, assembling")
            uilib.textbuf_line(&&log, "ok")
        }
    }

    ; a text view between the menu bar and the message line
    sub show_text(^^uilib.TextBuffer text, str title, bool at_end) {
        view.text = text
        view.title = title
        view.width = uilib.screen_width
        view.height = uilib.screen_height - 3
        uilib.textview_run(&&view, &&style, at_end)
    }

    ; the log, with its last lines
    sub show_log() {
        show_text(&&log, "Log", true)
        status("log closed")
    }

    ; a message box with three lines
    sub about() {
        void uilib.msg_box("About", "uilib menu demo\na text ui\nfor prog8", "&Ok", &&style)
        status("about")
    }

    ; the settings dialog in the middle of the screen
    sub edit_settings() {
        settings.col = 0
        if uilib.screen_width > SETTINGS_WIDTH
            settings.col = (uilib.screen_width - SETTINGS_WIDTH) / 2
        settings.row = 1
        if uilib.screen_height > SETTINGS_HEIGHT + 2
            settings.row = (uilib.screen_height - SETTINGS_HEIGHT) / 2
        settings_controls[SET_TARGET].value = target
        if uilib.dialog_run(&&settings, &&style) == 0
            status("settings not changed")
        else {
            target = settings_controls[SET_TARGET].value
            make("settings ")
        }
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
            if not uilib.read_file_text(file, &&file_text)
                void uilib.msg_box("Open", "the file could\nnot be read", "&Ok", &&style)
            else
                show_text(&&file_text, file, false)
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

    ; a pattern under the menu bar, down to the message line
    sub draw_desktop() {
        ubyte row
        for row in 1 to uilib.screen_height - 3 {
            uilib.fill(0, row, uilib.screen_width, uilib.GLYPH_SHADE, uilib.COLOR_BLUE, false)
        }
    }

    ; the message line, above the status line; the message goes in the
    ; log too
    sub status(str text) {
        ubyte row = uilib.screen_height - 2
        uilib.draw_text(0, row, text, uilib.screen_width, uilib.text_color, false)
        uilib.textbuf_line(&&log, text)
    }
}
