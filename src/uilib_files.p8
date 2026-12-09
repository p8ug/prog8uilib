; uilib file picker: a list of the files on the disk to choose from, and
; read_file() to read one (into a buffer for a text view, say).
; Not imported by uilib.p8, because it needs diskio: %import uilib_files.
; Each machine's uilib_files_platform.p8 gives list_files() and
; read_file().  The F256's has no directory listing yet, so there the list
; is empty and read_file() reads nothing.
%import uilib
%import uilib_files_platform

uilib {
%option merge

    ; (uilib_features: smaller on the VIC-20)
    const uword FILES_BUFFER_SIZE = uilib_features.FILES_BUFFER_SIZE
    const ubyte FILES_MAX = uilib_features.FILES_MAX

    ^^ubyte files_names = memory("uilib_files", FILES_BUFFER_SIZE, 1)
    uword[FILES_MAX] @nosplit files_index
    ListBox files_list

    ; reads the names of the files that match pattern into files_names and
    ; files_index, and returns how many there are
    sub files_read(str pattern) -> ubyte {
        ubyte count = list_files(pattern, files_names, FILES_BUFFER_SIZE)
        count = min(count, FILES_MAX)

        ; where each name starts: they are one after the other, each with its 0
        ^^ubyte name = files_names
        ubyte i
        if count != 0 {
            for i in 0 to count - 1 {
                files_index[i] = name
                name += strings.length(name) + 1
            }
        }
        return count
    }

    ; lists the files of the disk in drive diskio.drivenumber that match
    ; pattern (NULL for all of them, e.g. "*.p8") in a window, and returns
    ; the name of the one chosen, or NULL.  The name stays valid until
    ; file_pick() runs again.
    sub file_pick(str title, str pattern, ^^Style style, ubyte col, ubyte row, ubyte width, ubyte height) -> uword {
        ubyte count = files_read(pattern)
        files_list.items = &&files_index
        files_list.count = count
        files_list.title = title
        files_list.col = col
        files_list.row = row
        files_list.width = width
        files_list.height = height
        ubyte chosen = list_run(&&files_list, style, 0)
        if chosen == 255
            return NULL
        return files_index[chosen]
    }

    ; ---- save as ----

    Control[5] save_controls = [
        [ControlKind::label, "&Name:", 2, 1, 0, 0, NULL, 0, 0],
        [ControlKind::input, NULL, 8, 1, 0, 0, NULL, 0, 0],
        [ControlKind::list, "&Files", 2, 3, 0, 0, NULL, 0, 0],
        [ControlKind::button, "&Save", 2, 0, 0, 0, NULL, 0, 1],
        [ControlKind::button, "&Cancel", 11, 0, 0, 0, NULL, 0, 0]
    ]
    Dialog save_dialog = [NULL, &&save_controls[0], len(save_controls), 0, 0, 0, 0, 1]

    ; "save as": a dialog with the file's name (name, size bytes with its 0,
    ; which it starts with and changes) and the files on the disk that match
    ; pattern (NULL for all): moving in the list puts a file's name in the
    ; field.  A name that is there already is replaced only after "replace
    ; name?".  Returns true with the name to save to, false when cancelled.
    sub file_save(str title, ^^ubyte name, ubyte size, str pattern, ^^Style style) -> bool {
        ubyte count = files_read(pattern)
        ubyte width = min(screen_width, 30)
        ubyte height = min(screen_height - 2, 16)
        save_dialog.title = title
        save_dialog.width = width
        save_dialog.height = height
        save_dialog.col = (screen_width - width) / 2
        save_dialog.row = (screen_height - height) / 2
        save_dialog.focus = 1
        save_controls[1].width = width - 10       ; the name
        save_controls[1].data = name
        save_controls[1].size = size
        save_controls[2].width = width - 4        ; the files
        save_controls[2].height = height - 7
        save_controls[2].data = &files_index
        save_controls[2].size = count
        save_controls[2].value = 0
        save_controls[3].row = height - 3         ; the buttons
        save_controls[4].row = height - 3
        bool saving = false
        dialog_follow = &&save_controls[1]
        dialog_follow_index = 1
        repeat {
            if dialog_run(&&save_dialog, style) == 0
                break
            if name[0] != 0 and (not file_exists(name) or ask_replace(name, style)) {
                saving = true
                break
            }
        }
        dialog_follow = NULL
        return saving
    }
}
