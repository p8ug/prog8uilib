%import textio
%import strings
%import conv
%import uilib
%import uilib_status
%import uilib_edit

; the editor demo: a text in uilib_edit's window, with a status line.
; F1 or C=-O opens a file (the file picker), F3 or C=-S saves it, F5 Save
; as, F7 a new text, C=-Z undoes, STOP or C=-Q quits.  Before a changed
; text is lost it asks whether to save it.  C=-F finds (it asks what),
; C=-G finds the next, C=-H the one before, C=-R replaces (it asks at
; each place), C=-L goes to a line; the
; cursor's line and column are on the right of the message row
; (uilib.edit_on_move).  Shift with the cursor keys selects; C=-A selects
; all, C=-C copies, C=-X cuts and C=-V pastes, with uilib's clipboard (the
; one the input fields share: 128 bytes, so a longer selection is copied
; as far as it fits).
;
; The REU build (build/edit-c64reu.prg, edit-c128reu.prg) keeps the text
; in the page store, in the REU (demo/xmem/uilib_editstore.p8), and has
; the file commands in an overlay (the block files), as a program that
; has overlays and the editor would, and Find and Go to line in another
; (the block search, with the editor's subroutines for them and the
; store's routines that only they use).  Reading and writing a file, with
; its line ends and character set, go with the file commands.  The
; %overlay lines are in demo/edit_overlays.p8; the MEGA65's attic RAM
; build (build/edit-mega65xmem.prg) has its own, in demo/xmem/mega65/.
; The plain builds are made with -nooverlays, so there it is one program.
%import edit_overlays
main {

    const ubyte CMD_OPEN = 1
    const ubyte CMD_SAVE = 2
    const ubyte CMD_SAVE_AS = 3
    const ubyte CMD_NEW = 4
    const ubyte CMD_QUIT = 5
    const ubyte CMD_UNDO = 6
    const ubyte CMD_FIND = 7
    const ubyte CMD_FIND_NEXT = 8
    const ubyte CMD_FIND_PREV = 9
    const ubyte CMD_GOTO = 10
    const ubyte CMD_REPLACE = 11
    const ubyte CMD_CUT = 12
    const ubyte CMD_COPY = 13
    const ubyte CMD_PASTE = 14
    const ubyte CMD_SELECT_ALL = 15
    ; the selection and the clipboard
    const bool CLIP = uilib.EDIT_SELECT and uilib_features.USE_CLIPBOARD
    ; (the VIC-20 has no room for undo's code, nor it and the PET for find
    ; and the position)
    const bool UNDO = sys.target != 20
    const bool FIND = sys.target != 20 and sys.target != 32
    ; the columns of the position on the right of the message row
    const ubyte POS_WIDTH = if FIND 12 else 0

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
    uilib.KeyCommand[5] find_commands = [
        ['f', uilib.MENU_MODS, CMD_FIND],
        ['r', uilib.MENU_MODS, CMD_REPLACE],
        ['g', uilib.MENU_MODS, CMD_FIND_NEXT],
        ['h', uilib.MENU_MODS, CMD_FIND_PREV],
        ['l', uilib.MENU_MODS, CMD_GOTO]
    ]
    uilib.KeyCommand[4] clip_commands = [
        ['x', uilib.MENU_MODS, CMD_CUT],
        ['c', uilib.MENU_MODS, CMD_COPY],
        ['v', uilib.MENU_MODS, CMD_PASTE],
        ['a', uilib.MENU_MODS, CMD_SELECT_ALL]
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
        if FIND
            uilib.edit_on_move = &search.show_position

        repeat {
            ubyte key = uilib.edit_run(&&view, &&style)
            ubyte command = uilib.statusline_command(&&status_line, key)
            if command == 0
                command = uilib.key_command(&&key_commands[0], len(key_commands), key)
            if FIND and command == 0
                command = uilib.key_command(&&find_commands[0], len(find_commands), key)
            if CLIP and command == 0
                command = uilib.key_command(&&clip_commands[0], len(clip_commands), key)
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
                CMD_FIND -> {
                    if FIND
                        search.find_ask()
                }
                CMD_FIND_NEXT -> {
                    if FIND
                        search.find(true)
                }
                CMD_FIND_PREV -> {
                    if FIND
                        search.find(false)
                }
                CMD_REPLACE -> {
                    if FIND
                        search.replace()
                }
                CMD_GOTO -> {
                    if FIND
                        search.go_to()
                }
                CMD_CUT, CMD_COPY -> {
                    if CLIP
                        copy(command == CMD_CUT)
                }
                CMD_PASTE -> {
                    if CLIP and not uilib.edit_insert(uilib.clipboard, strings.length(uilib.clipboard))
                        message("no room")
                }
                CMD_SELECT_ALL -> {
                    if CLIP
                        uilib.edit_select(0, uilib_store.length())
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

    ; C=-C and C=-X: the selection to the clipboard (as much as fits), and
    ; for C=-X out of the text
    sub copy(bool cut) {
        uword start, count = uilib.edit_selection()
        if count == 0 {
            message("nothing selected")
            return
        }
        count = min(count, uilib.CLIPBOARD_SIZE - 1)
        void uilib_store.copy_out(start, count, uilib.clipboard)
        uilib.clipboard[lsb(count)] = 0
        if cut
            void uilib.edit_delete_selection()
    }

    ; the message row, above the status line (but for the position on
    ; its right)
    sub message(str text) {
        uilib.draw_text(0, uilib.screen_height - 2, text, uilib.screen_width - POS_WIDTH, uilib.text_color, false)
    }
}

; Find and Go to line, and the position: an overlay in the REU build, with
; the editor's subroutines for them (they keep no address of the text's
; pages, so they may be in an overlay)
search {
    ; what C=-F asks for, and C=-L
    str find_text = "\x00" + "?" * (uilib.EDIT_FIND_MAX - 1)
    str line_text = "?" * 5
    uilib.InputField ask_field = [&&find_text, len(find_text) + 1, 0, 0, 0, 0]

    ; (uilib.edit_on_move) the cursor's line and column, "12:5", on the
    ; right of the message row
    str position = "?" * 16      ; (and the count of replace())
    sub show_position() {
        uilib.edit_moved = false
        void strings.copy(conv.str_uw(uilib.edit_line()), position)
        void strings.append(position, ":")
        void strings.append(position, conv.str_uw(uilib.edit_col()))
        uilib.draw_text(uilib.screen_width - main.POS_WIDTH, uilib.screen_height - 2, position, main.POS_WIDTH, uilib.text_color, false)
    }

    ; asks for a text on the message row: false for STOP
    sub ask(str prompt, ^^ubyte text, ubyte size) -> bool {
        main.message(prompt)
        ask_field.text = text
        ask_field.size = size
        ask_field.col = strings.length(prompt)
        ask_field.row = uilib.screen_height - 2
        ask_field.width = uilib.screen_width - main.POS_WIDTH - ask_field.col
        ask_field.color = uilib.text_color
        bool ok = uilib.input_run(&&ask_field)
        main.message("")
        return ok
    }

    ; finds find_text from the cursor, small and capital letters the same
    sub find(bool forward) {
        if find_text[0] == 0
            main.message("nothing to find")
        else if not uilib.edit_find(find_text, forward, true)
            main.message("not found")
        else
            main.message("")
    }

    ; C=-R: asks what to replace and with what, then goes from the cursor
    ; to the end of the text (edit_find_set(), edit_find_on(),
    ; edit_replace()).  At each place it asks: y replaces it, n leaves it,
    ; a replaces it and all that follow, another key stops.  Small and
    ; capital letters are the same, as for find; C=-Z undoes all of it.
    str with_text = "\x00" + "?" * (uilib.EDIT_FIND_MAX - 1)
    sub replace() {
        if not ask("replace: ", &&find_text, len(find_text) + 1) or not ask("with: ", &&with_text, len(with_text) + 1)
            return
        if not uilib.edit_find_set(find_text, true) {
            main.message("nothing to find")
            return
        }
        uword count = 0
        bool all = false
        bool here = true
        while uilib.edit_find_on(here) {
            here = true
            if not all {
                uilib.edit_show(&&main.view)
                uilib.edit_draw(&&main.view, &&main.style)
                show_position()
                main.message("replace? y/n, a: all")
                ubyte key = uilib.fold_case(uilib.getkey())
                if key == 'n' {
                    here = false
                    continue
                }
                if key == 'a'
                    all = true
                else if key != 'y'
                    break
            }
            if not uilib.edit_replace(with_text)
                break               ; the text is full
            count++
        }
        void strings.copy(conv.str_uw(count), position)
        void strings.append(position, " replaced")
        main.message(position)
    }

    sub find_ask() {
        if ask("find: ", &&find_text, len(find_text) + 1)
            find(true)
    }

    sub go_to() {
        line_text[0] = 0
        if ask("line: ", &&line_text, len(line_text) + 1) {
            if not uilib.edit_goto(conv.str2uword(line_text), 1)
                main.message("no text")
        }
    }
}

; the file commands: an overlay in the REU build (its data is in main)
files {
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
