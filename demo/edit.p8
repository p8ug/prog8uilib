%import textio
%import strings
%import uilib
%import uilib_status
%import uilib_edit

; the editor demo: a text in uilib_edit's window, with a status line.
; F1 or C=-O opens a file (the file picker), F3 or C=-S saves it, F5 Save
; as, F7 a new text, STOP or C=-Q quits.  Before a changed text is lost it
; asks whether to save it.
main {
    ; the text store's marks: the editor's
    const ubyte BUFFER_MARKS = uilib.EDIT_MARKS


    const ubyte CMD_OPEN = 1
    const ubyte CMD_SAVE = 2
    const ubyte CMD_SAVE_AS = 3
    const ubyte CMD_NEW = 4
    const ubyte CMD_QUIT = 5

    uilib.Style style = [uilib.NULL, uilib.COLOR_LIGHT_GRAY, uilib.COLOR_RED, uilib.COLOR_DARK_GRAY, uilib.NULL]

    uilib.StatusItem[4] status_items = [
        ["F1 Open", uilib.KEY_F1, CMD_OPEN],
        ["F3 Save", uilib.KEY_F3, CMD_SAVE],
        ["F5 As", uilib.KEY_F5, CMD_SAVE_AS],
        ["F7 New", uilib.KEY_F7, CMD_NEW]
    ]
    uilib.StatusLine status_line = [&&status_items[0], len(status_items), 0, &&style]

    ; C64 OS's keys (bare letters on the PET, which has no C=)
    uilib.KeyCommand[3] key_commands = [
        ['o', uilib.MENU_MODS, CMD_OPEN],
        ['s', uilib.MENU_MODS, CMD_SAVE],
        ['q', uilib.MENU_MODS, CMD_QUIT]
    ]

    str name = "?" * 16             ; the file's name; empty for a new text
    uilib.EditView view = [name, 0, 0, 0, 0]

    sub start() {
        uilib.init()
        defer uilib.done()
        txt.lowercase()
        txt.cls()
        name[0] = 0
        ; the text: all the memory after the program
        uilib.edit_init(sys.progend(), uilib.ram_top())
        view.width = uilib.screen_width
        view.height = uilib.screen_height - 2
        status_line.row = uilib.screen_height - 1
        uilib.statusline_draw(&&status_line)
        message("f1 open  f3 save  stop quit")

        repeat {
            ubyte key = uilib.edit_run(&&view, &&style)
            ubyte command = uilib.statusline_command(&&status_line, key)
            if command == 0
                command = uilib.key_command(&&key_commands[0], len(key_commands), key)
            if key == uilib.KEY_ESCAPE
                command = CMD_QUIT
            when command {
                CMD_OPEN -> open()
                CMD_SAVE -> void save()
                CMD_SAVE_AS -> void save_as()
                CMD_NEW -> {
                    if may_lose() {
                        uilib.edit_new()
                        name[0] = 0
                        message("new text")
                    }
                }
                CMD_QUIT -> {
                    if may_lose()
                        break
                }
            }
        }
        txt.cls()
    }

    sub open() {
        if not may_lose()
            return
        uword file = uilib.file_pick("Open", uilib.NULL, &&style, 2, 2, 20, uilib.screen_height - 6)
        if file == uilib.NULL
            return
        void strings.ncopy(file, name, len(name))
        message("reading...")
        if not uilib.edit_load(name) {
            name[0] = 0
            void uilib.msg_box("Open", "the file could\nnot be read", "&Ok", &&style)
            message("")
        } else if uilib.edit_cut
            message("too long: the end is left out")
        else
            message(name)
    }

    str save_error = "?" * 64
    sub save() -> bool {
        if name[0] == 0
            return save_as()
        message("saving...")
        if not uilib.edit_save(name) {
            ; with the drive's own message, which says why
            void strings.copy("not saved:\n", save_error)
            void strings.append(save_error, uilib.file_error())
            void uilib.msg_box("Save", save_error, "&Ok", &&style)
            message("not saved")
            return false
        }
        message("saved")
        return true
    }

    sub save_as() -> bool {
        if not uilib.file_save("Save as", name, len(name) + 1, uilib.NULL, &&style) {
            message("not saved")
            return false
        }
        return save()
    }

    ; true if the text may be replaced: it was not changed, or it was saved,
    ; or the changes are not wanted
    sub may_lose() -> bool {
        if not buffer.modified
            return true
        when uilib.ask_save_changes(if name[0] != 0 name else "the text", &&style) {
            uilib.ANSWER_SAVE -> return save()
            uilib.ANSWER_DISCARD -> return true
        }
        return false
    }

    ; the message row, above the status line
    sub message(str text) {
        uilib.draw_text(0, uilib.screen_height - 2, text, uilib.screen_width, uilib.text_color, false)
    }
}
