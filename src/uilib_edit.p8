; uilib editor: a window in which a text is edited.  The text is kept by
; p8vi's text store (src/store, the block uilib_store): the gap buffer, in
; main memory that the program gives to edit_init(), or the page store,
; with the text in extended memory (the REU) and a few pages of that main
; memory as their cache.  uilib_editstore.p8 chooses which.
;
; edit_run() edits until a key that it does not take, and returns that key:
; STOP/ESC, a function key, Tab, a key with C= or CTRL.  The program does
; what the key stands for (open, save, quit ...) and calls edit_run() again,
; which draws the window again over whatever was put on top of it.
;
; Keys: the cursor keys move the cursor, Home goes to the start of the line
; and CLR (shift-Home) to the start of the text, DEL deletes the character
; left of the cursor, Return starts a new line and other characters are
; inserted at the cursor.  A line longer than the window scrolls sideways.
;
; edit_undo() undoes the last run of typing or of deleting, and redoes it
; when it is called again (the program gives it a key: C=-Z in the demo).
;
; Lines end with '\n' (uilib_store.eol), and the text is in the program's
; encoding, as it is on the disk.
%import uilib_files
%import uilib_editstore

uilib {
%option merge

    struct EditView {
        str title       ; NULL for none
        ubyte col       ; the window, with its frame
        ubyte row
        ubyte width
        ubyte height
    }

    ; the store's marks that the editor uses
    const ubyte EDIT_CURSOR = 0
    const ubyte EDIT_TOP = 1        ; the first line in the window
    const ubyte EDIT_MARKS = 2
    const ubyte EDIT_SIDEWAYS = 8   ; the columns a long line scrolls by

    Window edit_window
    Title edit_title = [NULL, SPACE, Justify::center, Alignment::topline, 0]
    uword edit_left                 ; the first column the window shows
    uword edit_goal                 ; the column that up and down keep to
    ubyte edit_row                  ; the cursor's row in the window
    bool edit_full                  ; every row has to be drawn again
    ; set by edit_load() when the file did not all fit
    bool edit_cut
    ; a line's characters, to draw them
    ^^ubyte edit_line = memory("uilib_edit_line", 256, 0)
    ; what the last key did, for undo: EDIT_MOVED, EDIT_TYPED, EDIT_DELETED
    ubyte edit_doing
    const ubyte EDIT_MOVED = 0
    const ubyte EDIT_TYPED = 1
    const ubyte EDIT_DELETED = 2
    ; the undo log's size in the gap buffer, which takes it from the top of
    ; its memory (if there is four times as much); 0: no undo.  Set it
    ; before edit_init().  The page store keeps the log in its pages.
    uword edit_undo_size = 1024

    ; the text goes in the memory from start up to top, empty at first.
    ; The page store needs only a few pages of it (uilib_pagemem.SLOTS, of
    ; 1 KB), and finds the rest in extended memory: it is false there when
    ; there is none, or no room in it (xmem.require() then says why).
    sub edit_init(^^ubyte start, ^^ubyte top) -> bool {
        if uilib_store.PAGED {
            ; as big as its pages allow
            uilib_store.yank_size = $ffff
            uilib_store.undo_size = if edit_undo_size != 0 $ffff else 0
        } else if edit_undo_size != 0 and top - start > 4 * edit_undo_size {
            top -= edit_undo_size
            uilib_store.undo_init(top, edit_undo_size)
        }
        uilib_store.init(start, top)
        if not uilib_store.usable
            return false
        uilib_store.eol = '\n'
        edit_new()
        return true
    }

    ; an empty text
    sub edit_new() {
        uilib_store.clear()
        edit_left = 0
        edit_goal = 0
        edit_doing = EDIT_MOVED
    }

    ; undoes the last run of typing or of deleting, or redoes it if it was
    ; just undone; the cursor goes where it was.  False if there is nothing
    ; to undo (or it did not fit in the log).
    sub edit_undo() -> bool {
        uword at = uilib_store.undo()
        edit_doing = EDIT_MOVED
        if at == uilib_store.NONE
            return false
        uilib_store.set_mark(EDIT_CURSOR, at)
        edit_goal = at - uilib_store.line_start(at)
        edit_full = true
        return true
    }

    ; the next change starts a new undo log when it is another kind of
    ; change than the last
    sub edit_doing_now(ubyte doing) {
        if doing != edit_doing
            uilib_store.undo_mark()
        edit_doing = doing
    }

    ; reads a file into the text, which it replaces.  False if the file
    ; could not be read: the text is empty then.  A file that does not all
    ; fit is cut off, and edit_cut says so.
    sub edit_load(str name) -> bool {
        edit_new()
        edit_cut = false
        ; (not logged for undo: loaded() makes it a new text)
        uilib_store.undo_off = true
        read_file_open(name)
        repeat {
            ^^ubyte room
            uword size
            room, size = uilib_store.read_room(uilib_store.length())
            if size == 0 {
                edit_cut = true
                break
            }
            uilib_store.read_done(read_file_bytes(room, size))
            if read_file_status != READ_MORE
                break
        }
        read_file_close()
        uilib_store.undo_off = false
        if read_file_status == READ_ERROR {
            edit_new()
            return false
        }
        ; a new text, not changed (the cursor goes to its start)
        void uilib_store.loaded(uilib_store.length())
        return true
    }

    ; writes the text to a file of that name, which it replaces.  False if
    ; it could not be written.  After it was, uilib_store.modified is false.
    sub edit_save(str name) -> bool {
        write_file_open(name)
        ubyte chunk
        for chunk in 0 to uilib_store.chunks() - 1 {
            ^^ubyte bytes
            uword count
            bytes, count = uilib_store.chunk_read(chunk)
            write_file_bytes(bytes, count)
        }
        if not write_file_close()
            return false
        uilib_store.modified = false
        return true
    }

    ; edits the text in a window until a key that it does not take, and
    ; returns that key
    sub edit_run(^^EditView ev, ^^Style style) -> ubyte {
        edit_window.theme = style.theme
        edit_window.color = style.color
        edit_window.shadow = style.shadow
        edit_window.title = NULL
        if ev.title != NULL {
            edit_title.text = ev.title
            edit_title.color = style.color
            edit_window.title = &&edit_title
        }
        edit_window.start_col = ev.col
        edit_window.start_row = ev.row
        edit_window.width = ev.width
        edit_window.height = ev.height
        window(&&edit_window)

        edit_full = true
        ubyte old_row
        uword old_line
        repeat {
            edit_show(ev)
            uword cursor = uilib_store.get_mark(EDIT_CURSOR)
            uword line = uilib_store.line_start(cursor)
            if edit_full {
                edit_draw(ev, style)
                edit_full = false
            } else {
                ; only the row the cursor left and the row it is on
                if old_row != edit_row
                    edit_draw_row(ev, style, old_row, old_line, cursor)
                edit_draw_row(ev, style, edit_row, line, cursor)
            }
            old_row = edit_row
            old_line = line
            ubyte key = getkey()
            if not edit_key(key)
                return key
        }
    }

    ; does what a key does to the text; false for a key that is not for
    ; editing
    sub edit_key(ubyte key) -> bool {
        if key_mods & MOD_COMMAND != 0
            return false        ; a command: the program's
        uword cursor = uilib_store.get_mark(EDIT_CURSOR)
        uword line = uilib_store.line_start(cursor)
        when key {
            KEY_DELETE -> edit_doing_now(EDIT_DELETED)
            KEY_LEFT, KEY_RIGHT, KEY_UP, KEY_DOWN, KEY_HOME, KEY_CLR -> edit_doing_now(EDIT_MOVED)
            else -> {
                if key == KEY_ENTER or is_printable(key)
                    edit_doing_now(EDIT_TYPED)
            }
        }
        when key {
            KEY_LEFT -> {
                if cursor != 0
                    cursor--
            }
            KEY_RIGHT -> {
                if cursor < uilib_store.length()
                    cursor++
            }
            ; up and down keep the column (edit_goal)
            KEY_UP -> {
                if line != 0
                    uilib_store.set_mark(EDIT_CURSOR, edit_column(uilib_store.line_start(line - 1)))
                return true
            }
            KEY_DOWN -> {
                uword next = uilib_store.next_line(cursor)
                if next != uilib_store.NONE
                    uilib_store.set_mark(EDIT_CURSOR, edit_column(next))
                return true
            }
            KEY_HOME -> cursor = line
            KEY_CLR -> cursor = 0
            KEY_DELETE -> {
                if cursor == 0
                    return true
                cursor--
                if uilib_store.get(cursor) == uilib_store.eol
                    edit_full = true        ; two lines become one
                void uilib_store.delete_char(cursor)
            }
            KEY_ENTER -> {
                if not uilib_store.insert_char(uilib_store.eol, cursor)
                    return true             ; full
                cursor++
                edit_full = true
            }
            else -> {
                if not is_printable(key)
                    return false
                if not uilib_store.insert_char(key, cursor)
                    return true             ; full
                cursor++
            }
        }
        uilib_store.set_mark(EDIT_CURSOR, cursor)
        edit_goal = cursor - uilib_store.line_start(cursor)
        return true
    }

    ; the position in the line that starts at line, at column edit_goal or
    ; at its end
    sub edit_column(uword line) -> uword {
        return min(line + edit_goal, uilib_store.line_end(line))
    }

    ; moves the window over the text so that the cursor is in it: sets
    ; edit_row, and edit_full when the window moved
    sub edit_show(^^EditView ev) {
        ubyte rows = ev.height - 2
        ubyte inner = ev.width - 2
        uword cursor = uilib_store.get_mark(EDIT_CURSOR)
        uword line = uilib_store.line_start(cursor)
        ; (a deleted line end may have left the top in the middle of a line)
        uword top = uilib_store.line_start(uilib_store.get_mark(EDIT_TOP))
        if line < top {
            top = line
            edit_full = true
        }
        ; count the rows down to the cursor's line, and scroll when it is
        ; below the window
        ubyte row = 0
        uword pos = top
        while pos != line {
            pos = uilib_store.next_line(pos)
            row++
            if row == rows {
                top = uilib_store.next_line(top)
                row--
                edit_full = true
            }
        }
        uilib_store.set_mark(EDIT_TOP, top)
        edit_row = row
        ; sideways
        uword col = cursor - line
        if col < edit_left {
            edit_left = col - col % EDIT_SIDEWAYS
            edit_full = true
        } else if col >= edit_left + inner {
            edit_left = col - inner + EDIT_SIDEWAYS
            edit_full = true
        }
    }

    ; draws every row of the window
    sub edit_draw(^^EditView ev, ^^Style style) {
        uword line = uilib_store.get_mark(EDIT_TOP)
        uword cursor = uilib_store.get_mark(EDIT_CURSOR)
        ubyte row = 0
        repeat ev.height - 2 {
            edit_draw_row(ev, style, row, line, cursor)
            if line != uilib_store.NONE
                line = uilib_store.next_line(line)
            row++
        }
    }

    ; draws a row of the window: the line that starts at line (uilib_store.NONE:
    ; below the end of the text), from column edit_left, with the cursor
    sub edit_draw_row(^^EditView ev, ^^Style style, ubyte row, uword line, uword cursor) {
        ubyte inner = ev.width - 2
        ubyte col = ev.col + 1
        row += ev.row + 1
        ubyte drawn = 0
        uword cursor_col = uilib_store.NONE
        if line != uilib_store.NONE {
            uword end = uilib_store.line_end(line)
            if cursor >= line and cursor <= end
                cursor_col = cursor - line
            uword count = end - line
            if count > edit_left {
                count = min(count - edit_left, inner as uword)
                drawn = lsb(count)
                void uilib_store.copy_out(line + edit_left, count, edit_line)
                ubyte i = 0
                while i < drawn {
                    put(col + i, row, screen_char(edit_line[i]), style.color)
                    i++
                }
            }
        }
        fill(col + drawn, row, inner - drawn, SPACE, style.color, false)
        if cursor_col != uilib_store.NONE and cursor_col >= edit_left and cursor_col - edit_left < inner {
            ubyte c = lsb(cursor_col - edit_left)
            ubyte ch = SPACE
            if c < drawn
                ch = screen_char(edit_line[c])
            put_rev(col + c, row, ch, style.color, true)
        }
    }
}
