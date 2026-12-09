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

    ; lists the files of the disk in drive diskio.drivenumber that match
    ; pattern (NULL for all of them, e.g. "*.p8") in a window, and returns
    ; the name of the one chosen, or NULL.  The name stays valid until
    ; file_pick() runs again.
    sub file_pick(str title, str pattern, ^^Style style, ubyte col, ubyte row, ubyte width, ubyte height) -> uword {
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
}
