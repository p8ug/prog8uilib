%import textio
%import strings
%import uilib
%import uilib_status
%import uilib_edit

; the editor demo: a text in uilib_edit's window, with a status line.
; F1 or C=-O opens a file (the file picker), F3 or C=-S saves it, F5 Save
; as, F7 a new text, C=-Z undoes, STOP or C=-Q quits.  Before a changed
; text is lost it asks whether to save it.
;
; The REU build (build/edit-c64reu.prg, edit-c128reu.prg) keeps the text
; in the page store, in the REU (demo/xmem/uilib_editstore.p8), and has
; the file commands in an overlay (the block files), as a program that
; has overlays and the editor would.  The plain builds are made with
; -nooverlays, so there it is one program.
main {

    const ubyte CMD_OPEN = 1
    const ubyte CMD_SAVE = 2
    const ubyte CMD_SAVE_AS = 3
    const ubyte CMD_NEW = 4
    const ubyte CMD_QUIT = 5
    const ubyte CMD_UNDO = 6
    ; (the VIC-20 has no room for undo's code)
    const bool UNDO = sys.target != 20

    uilib.Style style = [uilib.NULL, uilib.COLOR_LIGHT_GRAY, uilib.COLOR_RED, uilib.COLOR_DARK_GRAY, uilib.NULL]

    uilib.StatusItem[4] status_items = [
        ["F1 Open", uilib.KEY_F1, CMD_OPEN],
        ["F3 Save", uilib.KEY_F3, CMD_SAVE],
        ["F5 As", uilib.KEY_F5, CMD_SAVE_AS],
        ["F7 New", uilib.KEY_F7, CMD_NEW]
    ]
    uilib.StatusLine status_line = [&&status_items[0], len(status_items), 0, &&style]

    ; C64 OS's keys (bare letters on the PET, which has no C=)
    uilib.KeyCommand[4] key_commands = [
        ['o', uilib.MENU_MODS, CMD_OPEN],
        ['s', uilib.MENU_MODS, CMD_SAVE],
        ['q', uilib.MENU_MODS, CMD_QUIT],
        ['z', uilib.MENU_MODS, CMD_UNDO]
    ]

    str name = "?" * 16             ; the file's name; empty for a new text
    str save_error = "?" * 64
    uilib.EditView view = [name, 0, 0, 0, 0]

    sub start() {
        uilib.init()
        defer uilib.done()
        txt.lowercase()
        txt.cls()
        name[0] = 0
        ; the text: all the memory after the program (the page store, in
        ; the REU build, takes only a few pages of it)
        bool ready = uilib.edit_init(sys.progend(), uilib.ram_top())
        if uilib.XMEM and not xmem.require()
            ready = false
        if not ready {
            txt.print("no memory for the text\npress a key")
            void uilib.getkey()
            return
        }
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
                CMD_OPEN -> files.open()
                CMD_SAVE -> void files.save()
                CMD_SAVE_AS -> void files.save_as()
                CMD_UNDO -> {
                    if UNDO and not uilib.edit_undo()
                        message("nothing to undo")
                }
                CMD_NEW -> {
                    if files.may_lose() {
                        uilib.edit_new()
                        name[0] = 0
                        message("new text")
                    }
                }
                CMD_QUIT -> {
                    if files.may_lose()
                        break
                }
            }
        }
        txt.cls()
    }

    ; the message row, above the status line
    sub message(str text) {
        uilib.draw_text(0, uilib.screen_height - 2, text, uilib.screen_width, uilib.text_color, false)
    }
}

; the file commands: an overlay in the REU build (its data is in main)
files {
    %overlay 1

    sub open() {
        if not may_lose()
            return
        uword file = uilib.file_pick("Open", uilib.NULL, &&main.style, 2, 2, 20, uilib.screen_height - 6)
        if file == uilib.NULL
            return
        void strings.ncopy(file, main.name, len(main.name))
        main.message("reading...")
        if not uilib.edit_load(main.name) {
            main.name[0] = 0
            void uilib.msg_box("Open", "the file could\nnot be read", "&Ok", &&main.style)
            main.message("")
        } else if uilib.edit_cut
            main.message("too long: the end is left out")
        else
            main.message(main.name)
    }

    sub save() -> bool {
        if main.name[0] == 0
            return save_as()
        main.message("saving...")
        if not uilib.edit_save(main.name) {
            ; with the drive's own message, which says why
            void strings.copy("not saved:\n", main.save_error)
            void strings.append(main.save_error, uilib.file_error())
            void uilib.msg_box("Save", main.save_error, "&Ok", &&main.style)
            main.message("not saved")
            return false
        }
        main.message("saved")
        return true
    }

    sub save_as() -> bool {
        if not uilib.file_save("Save as", main.name, len(main.name) + 1, uilib.NULL, &&main.style) {
            main.message("not saved")
            return false
        }
        return save()
    }

    ; true if the text may be replaced: it was not changed, or it was saved,
    ; or the changes are not wanted
    sub may_lose() -> bool {
        if not uilib_store.modified
            return true
        when uilib.ask_save_changes(if main.name[0] != 0 main.name else "the text", &&main.style) {
            uilib.ANSWER_SAVE -> return save()
            uilib.ANSWER_DISCARD -> return true
        }
        return false
    }
}
