; uilib editor: a window in which a text is edited.  The text is kept by
; p8vi's text store (src/store, the block uilib_store): the gap buffer, in
; main memory that the program gives to edit_init(), or the page store,
; with the text in extended memory (the REU) and a few pages of that main
; memory as their cache.  uilib_editstore.p8 chooses which.
;
; edit_run() edits until a key that it does not take, and returns that key:
; STOP/ESC, a function key, a key with C= or CTRL (and Tab, when
; uilib_features.EDIT_TAB_WIDTH is 0).  The program does
; what the key stands for (open, save, quit ...) and calls edit_run() again,
; which draws the window again over whatever was put on top of it.
;
; Keys: the cursor keys move the cursor, Home goes to the start of the line
; and CLR (shift-Home) to the start of the text, End to the end of the
; line, Page Up and Page Down a window up and down, DEL deletes the character
; left of the cursor, Return starts a new line and other characters are
; inserted at the cursor.  Tab inserts spaces to the next tab stop, every
; uilib_features.EDIT_TAB_WIDTH columns, and shift-Tab (CTRL-X on the
; machines without it) deletes the spaces before the cursor back to the
; stop before it; the text has no tab characters of its own (one that a
; file has takes a column, as any character).  A line longer than the window scrolls sideways.
;
; edit_undo() undoes the last run of typing or of deleting, and redoes it
; when it is called again (the program gives it a key: C=-Z in the demo).
;
; Lines end with the file's own line end (uilib_store.eol: CR or LF, and
; a CR LF file's as CR), found when it is read, so that it is written back
; as it was; a new text's is '\n'.  The text is in the program's encoding,
; as it is on the disk, or translated from the other character set when
; the program says so (edit_foreign).
;
; With the mouse (uilib.MOUSE) a click in the text puts the cursor there,
; and a drag, or a click with shift, selects (EDIT_SELECT); a click
; outside the text comes back to the program, as a key the editor does
; not take.
;
; A program's highlighter (its own uilib_highlight.p8, with ENABLED true)
; colours the text: see uilib_highlight.p8 and the README.
%import uilib_files
%import uilib_editstore
%import uilib_highlight
%import uilib_charset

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
    const ubyte EDIT_ANCHOR = 2     ; where the selection starts (EDIT_SELECT)
    const ubyte EDIT_MARKS = if EDIT_SELECT 3 else 2
    const ubyte EDIT_SIDEWAYS = 8   ; the columns a long line scrolls by

    Window edit_window
    Title edit_title = [NULL, SPACE, Justify::center, Alignment::topline, 0]
    uword edit_left                 ; the first column the window shows
    uword edit_goal                 ; the column that up and down keep to
    ubyte edit_row                  ; the cursor's row in the window
    bool edit_full                  ; every row has to be drawn again
    ; set by edit_load() when the file did not all fit
    bool edit_cut
    ; a line's characters, to draw them (and edit_find()'s piece of text)
    ^^ubyte edit_chars = memory("uilib_edit_line", 256, 0)
    ; what the last key did, for undo: EDIT_MOVED, EDIT_TYPED, EDIT_DELETED,
    ; EDIT_REPLACED
    ubyte edit_doing
    const ubyte EDIT_MOVED = 0
    const ubyte EDIT_TYPED = 1
    const ubyte EDIT_DELETED = 2
    const ubyte EDIT_REPLACED = 3   ; edit_replace()
    ; ---- the selection (uilib_features.USE_EDIT_SELECT) ----
    ; From the mark EDIT_ANCHOR to the cursor, when edit_anchored: shift
    ; with a cursor key (where the platform's SHIFT_SELECTS says so), or
    ; edit_select().  edit_selection() gives it.
    const bool EDIT_SELECT = uilib_features.USE_EDIT_SELECT
    bool edit_anchored
    ; the selection as the rows are drawn (equal: none)
    uword edit_sel_start
    uword edit_sel_end
    ; Tab's stops: every TABS columns (0: Tab is the program's key)
    const ubyte TABS = uilib_features.EDIT_TAB_WIDTH
    ; the undo log's size in the gap buffer, which takes it from the top of
    ; its memory (if there is four times as much); 0: no undo.  Set it
    ; before edit_init().  The page store keeps the log in its pages.
    uword edit_undo_size = 1024

    ; ---- the cursor's position, for a status line ----
    ; edit_run() sets edit_moved, before it waits for a key, when the
    ; cursor moved or the text changed since it last looked (and when it
    ; starts); the program clears it.  If edit_on_move is not 0, edit_run()
    ; then also calls the subroutine at that address (&main.show_position):
    ; it can draw the position (edit_line(), edit_col()) while the editor
    ; waits.
    bool edit_moved
    uword edit_on_move = 0
    uword edit_seen_cursor          ; what edit_run() saw last
    uword edit_seen_changes
    ; a line start whose line number (from 0) is known, NONE when there is
    ; none: edit_line() counts from there
    uword edit_known_at = uilib_store.NONE
    uword edit_known_line
    ; the rows of text in the window, from the last edit_run()
    ubyte edit_rows

    ; ---- line ends and the character set of the file ----
    ; the text's line end: EDIT_CR, EDIT_LF, or EDIT_CRLF (as CR in the
    ; text).  edit_load() sets it from the first line end in the file
    ; (and leaves it when there is none), edit_new() to
    ; edit_new_line_end, and edit_save() writes it.  edit_set_line_end()
    ; changes it.
    const ubyte EDIT_CR = 0
    const ubyte EDIT_LF = 1
    const ubyte EDIT_CRLF = 2
    const ubyte EDIT_UNKNOWN = 255
    ubyte edit_line_end
    ; a new text's line end: '\n', which is CR on the Commodore machines
    ; in PETSCII and in ISO (an ISO program that wants LF sets EDIT_LF)
    ubyte edit_new_line_end = if '\n' == $0a EDIT_LF else EDIT_CR
    ; the file is in the other character set: ASCII in a PETSCII program,
    ; PETSCII in an ISO one (uilib_features.USE_CHARSET).  The program sets
    ; it, edit_load() translates the file into the program's set, and
    ; edit_save() back; nothing else changes it.
    bool edit_foreign

    ; ---- syntax highlighting (uilib_highlight.ENABLED) ----
    const bool EDIT_HL = uilib_highlight.ENABLED
    ubyte edit_plain                ; the window's text colour (0-15)
    ; the colours of a piece of a line, and the state that each row of the
    ; window starts in (and the one after the last row ends in)
    ^^ubyte edit_colours = memory("uilib_edit_colours", if EDIT_HL 256 else 1, 1)
    ^^ubyte edit_hl_starts = memory("uilib_edit_hl", if EDIT_HL 64 else 1, 1)
    uword edit_hl_top = uilib_store.NONE    ; the top line they were drawn for
    uword edit_hl_next                      ; and the line after it
    uword edit_hl_changes                   ; uilib_store.changes for them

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
        edit_new()
        return true
    }

    ; an empty text
    sub edit_new() {
        uilib_store.eol = '\n'
        if uilib_features.USE_LINE_ENDS and edit_new_line_end <= EDIT_CRLF {
            edit_line_end = edit_new_line_end
            if edit_line_end == EDIT_LF
                uilib_store.eol = $0a
        }
        uilib_store.clear()
        edit_left = 0
        edit_goal = 0
        edit_doing = EDIT_MOVED
        edit_anchored = false
        edit_known_at = uilib_store.NONE
        edit_moved = true
        edit_cut = false
        edit_hl_top = uilib_store.NONE
    }

    ; undoes the last run of typing or of deleting, or redoes it if it was
    ; just undone; the cursor goes where it was.  False if there is nothing
    ; to undo (or it did not fit in the log).
    sub edit_undo() -> bool {
        uword at = uilib_store.undo()
        edit_doing = EDIT_MOVED
        edit_anchored = false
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
        ; (not logged for undo: loaded() makes it a new text)
        uilib_store.undo_off = true
        read_file_open(name)
        ubyte found = EDIT_UNKNOWN      ; the file's line end
        bool cr_last = false            ; the piece before ended with CR
        repeat {
            ^^ubyte room
            uword size
            room, size = uilib_store.read_room(uilib_store.length())
            if size == 0 {
                edit_cut = true
                break
            }
            uword count = read_file_bytes(room, size)
            if uilib_features.USE_LINE_ENDS and count != 0 {
                if found == EDIT_UNKNOWN {
                    if cr_last
                        found = edit_cr_or_crlf(room[0])
                    else
                        found = edit_find_line_end(room, count)
                }
                if uilib_features.USE_LINE_ENDS and found == EDIT_CRLF {
                    ; (a pair split between two pieces: its LF starts this one)
                    if cr_last and room[0] == $0a
                        count = edit_drop_first(room, count)
                    if count != 0 {
                        cr_last = room[count - 1] == $0d
                        count = uilib_charset.crlf_to_cr(room, count)
                    }
                } else
                    cr_last = room[count - 1] == $0d
                ; (the page store counts the lines as they come, with eol)
                if found != EDIT_UNKNOWN
                    uilib_store.eol = if found == EDIT_LF $0a else $0d
            }
            if uilib_features.USE_CHARSET and edit_foreign
                uilib_charset.translate(room, count, if ISO uilib_charset.TO_ASCII else uilib_charset.TO_PETSCII)
            uilib_store.read_done(count)
            if read_file_status != READ_MORE
                break
        }
        read_file_close()
        uilib_store.undo_off = false
        if read_file_status == READ_ERROR {
            edit_new()
            return false
        }
        ; (a CR at the very end, and no line end before it)
        if uilib_features.USE_LINE_ENDS and found == EDIT_UNKNOWN and cr_last {
            found = EDIT_CR
            uilib_store.eol = $0d
        }
        if uilib_features.USE_LINE_ENDS and found != EDIT_UNKNOWN
            edit_line_end = found
        ; a new text, not changed (the cursor goes to its start)
        void uilib_store.loaded(uilib_store.length())
        return true
    }

    ; (edit_load) the line end of a file from the first CR or LF in count
    ; bytes at p, or EDIT_UNKNOWN when there is none, or only a CR at the
    ; end (the next piece's first byte tells)
    sub edit_find_line_end(^^ubyte p, uword count) -> ubyte {
        while count != 0 {
            if p[0] == $0a
                return EDIT_LF
            if p[0] == $0d {
                if count == 1
                    return EDIT_UNKNOWN
                return edit_cr_or_crlf(p[1])
            }
            p++
            count--
        }
        return EDIT_UNKNOWN
    }

    ; (edit_load) a CR, and the byte after it
    sub edit_cr_or_crlf(ubyte next) -> ubyte {
        if uilib_features.USE_LINE_ENDS and next == $0a
            return EDIT_CRLF
        return EDIT_CR
    }

    ; (edit_load) takes the first of count bytes at p away
    sub edit_drop_first(^^ubyte p, uword count) -> uword {
        count--
        uword i = 0
        while i != count {
            p[i] = p[i + 1]
            i++
        }
        return count
    }

    sub edit_save(str name) -> bool {
        write_file_open(name)
        ubyte chunk
        for chunk in 0 to uilib_store.chunks() - 1 {
            ^^ubyte bytes
            uword count
            bytes, count = uilib_store.chunk_read(chunk)
            ; (translated, or with CR LF: a piece at a time)
            if (uilib_features.USE_LINE_ENDS and edit_line_end == EDIT_CRLF) or (uilib_features.USE_CHARSET and edit_foreign)
                edit_write_pieces(bytes, count)
            else
                write_file_bytes(bytes, count)
        }
        if not write_file_close()
            return false
        uilib_store.modified = false
        return true
    }

    ; (edit_save) writes count bytes of the text at p a piece at a time
    ; through edit_chars: translated into the other character set
    ; (edit_foreign), with an LF after each CR (EDIT_CRLF)
    sub edit_write_pieces(^^ubyte p, uword count) {
        while count != 0 {
            ubyte n = lsb(min(count, 128))
            sys.memcopy(p, edit_chars, n)
            p += n
            count -= n
            if uilib_features.USE_CHARSET and edit_foreign
                uilib_charset.translate(edit_chars, n, if ISO uilib_charset.TO_PETSCII else uilib_charset.TO_ASCII)
            if uilib_features.USE_LINE_ENDS and edit_line_end == EDIT_CRLF {
                ; each line up to its CR, then the LF
                ubyte start = 0
                ubyte i = 0
                while i != n {
                    i++
                    if edit_chars[i - 1] == $0d {
                        write_file_bytes(edit_chars + start, i - start)
                        write_file_bytes(&edit_lf, 1)
                        start = i
                    }
                }
                write_file_bytes(edit_chars + start, n - start)
            } else
                write_file_bytes(edit_chars, n)
        }
    }
    ubyte edit_lf = $0a

    ; changes the text's line end (EDIT_CR, EDIT_LF, EDIT_CRLF), for
    ; edit_save(): when the character changes (CR, LF), every one in the
    ; text is changed.  (Not undone by edit_undo().  Nothing without
    ; uilib_features.USE_LINE_ENDS.)
    sub edit_set_line_end(ubyte ending) {
        if not uilib_features.USE_LINE_ENDS
            return
        ubyte eol = if ending == EDIT_LF $0a else $0d
        if eol != uilib_store.eol {
            ubyte chunk
            for chunk in 0 to uilib_store.chunks() - 1 {
                ^^ubyte bytes
                uword count
                bytes, count = uilib_store.chunk(chunk)
                uilib_charset.translate(bytes, count, uilib_charset.SWAP_EOL)
            }
            uilib_store.eol = eol
            uilib_store.modified = true
            edit_full = true
            edit_hl_top = uilib_store.NONE
        }
        edit_line_end = ending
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
        edit_rows = ev.height - 2
        edit_plain = ink_of(style.color)
        edit_seen_cursor = uilib_store.NONE
        ubyte old_row
        uword old_line
        repeat {
            edit_show(ev)
            uword cursor = uilib_store.get_mark(EDIT_CURSOR)
            uword line = uilib_store.line_start(cursor)
            if EDIT_SELECT {
                uword selected
                edit_sel_start, selected = edit_selection()
                edit_sel_end = edit_sel_start + selected
            }
            if edit_full {
                edit_draw(ev, style)
                edit_full = false
            } else {
                ; only the row the cursor left and the row it is on
                if old_row != edit_row
                    void edit_draw_row(ev, style, old_row, old_line, cursor, if EDIT_HL edit_hl_starts[old_row] else 0)
                ubyte state = edit_draw_row(ev, style, edit_row, line, cursor, if EDIT_HL edit_hl_starts[edit_row] else 0)
                if EDIT_HL
                    edit_hl_follow(ev, style, line, cursor, state)
            }
            old_row = edit_row
            old_line = line
            edit_note_move()
            ubyte key = getkey()
            if not edit_key(key)
                return key
            ; (a change at the cursor, in the window: the state at its top stays)
            if EDIT_HL
                edit_hl_changes = uilib_store.changes
        }
    }

    ; does what a key does to the text; false for a key that is not for
    ; editing
    sub edit_key(ubyte key) -> bool {
        key = typed_key(key)
        if MOUSE and (key == KEY_MOUSE or key == KEY_MOUSE_DRAG)
            return edit_click(key)
        ; a command is the program's (CTRL-I and CTRL-X are Tab and
        ; shift-Tab on the machines without them)
        if key_mods & MOD_COMMAND != 0 and (TABS == 0 or (key != KEY_TAB and key != KEY_BACKTAB))
            return false
        if EDIT_SELECT {
            if edit_select_key(key)
                return true
            key = edit_select_moving
        }
        uword cursor = uilib_store.get_mark(EDIT_CURSOR)
        uword line = uilib_store.line_start(cursor)
        when key {
            KEY_DELETE -> edit_doing_now(EDIT_DELETED)
            KEY_BACKTAB -> {
                if TABS != 0
                    edit_doing_now(EDIT_DELETED)
            }
            KEY_TAB -> {
                if TABS != 0
                    edit_doing_now(EDIT_TYPED)
            }
            KEY_LEFT, KEY_RIGHT, KEY_UP, KEY_DOWN, KEY_HOME, KEY_CLR, KEY_BOTTOM, KEY_END, KEY_PAGE_UP, KEY_PAGE_DOWN -> edit_doing_now(EDIT_MOVED)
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
            KEY_END -> {
                if PC_KEYS
                    cursor = uilib_store.line_end(cursor)
            }
            KEY_CLR -> cursor = 0
            KEY_BOTTOM -> cursor = uilib_store.length()
            KEY_PAGE_UP, KEY_PAGE_DOWN -> {
                if PC_KEYS
                    edit_page(line, key == KEY_PAGE_DOWN)
                return true
            }
            KEY_DELETE -> {
                if cursor == 0
                    return true
                cursor--
                if uilib_store.get(cursor) == uilib_store.eol
                    edit_full = true        ; two lines become one
                void uilib_store.delete_char(cursor)
            }
            KEY_TAB -> {
                if TABS == 0
                    return false
                ; spaces to the next stop
                repeat TABS - lsb(cursor - line) % TABS {
                    if not uilib_store.insert_char(' ', cursor)
                        break               ; full
                    cursor++
                }
            }
            KEY_BACKTAB -> {
                if TABS == 0
                    return false
                ; the spaces back to the stop before
                ubyte back = lsb(cursor - line) % TABS
                if back == 0
                    back = TABS
                while back != 0 and cursor != line {
                    if uilib_store.get(cursor - 1) != ' '
                        break
                    cursor--
                    void uilib_store.delete_char(cursor)
                    back--
                }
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

    ; (edit_key()) the selection's part of a key: shift with a cursor key
    ; starts or moves it (edit_select_moving is the key without the shift,
    ; as shift_cursor() gives it); another key that moves ends it (left and
    ; right at its start and end, as on the Mac); a character, Return, Tab
    ; or DEL deletes it, as one change with the character.  True when that
    ; was all the key does.
    ubyte edit_select_moving
    sub edit_select_key(ubyte key) -> bool {
        edit_select_moving = key
        if SHIFT_SELECTS and key_mods & MOD_SHIFT != 0 {
            ubyte moving = shift_cursor(key)
            when moving {
                KEY_LEFT, KEY_RIGHT, KEY_UP, KEY_DOWN, KEY_HOME, KEY_END, KEY_PAGE_UP, KEY_PAGE_DOWN -> {
                    edit_select_moving = moving
                    if not edit_anchored {
                        uilib_store.set_mark(EDIT_ANCHOR, uilib_store.get_mark(EDIT_CURSOR))
                        edit_anchored = true
                    }
                    ; (the rows between the two: the others move a line at most,
                    ; and edit_run() draws the row the cursor left and its own)
                    if moving == KEY_PAGE_UP or moving == KEY_PAGE_DOWN
                        edit_full = true
                    return false
                }
            }
        }
        uword start, selected = edit_selection()
        if selected == 0
            return false
        if key == KEY_LEFT or key == KEY_RIGHT {
            if key == KEY_RIGHT
                start += selected
            edit_place(start)
            return true
        }
        if key == KEY_DELETE or key == KEY_ENTER or (TABS != 0 and key == KEY_TAB) or is_printable(key) {
            ; (with a character: the deleting and the typing are one change)
            void edit_cut_selection(if key == KEY_DELETE EDIT_DELETED else EDIT_TYPED)
            return key == KEY_DELETE
        }
        edit_anchored = false
        edit_full = true
        return false
    }

    ; (edit_key()) a click in the text puts the cursor there (at the
    ; line's end when it is right of it), or with shift moves the
    ; selection's end there; a drag from a click in the text selects
    ; (beyond the window: to its edge; it does not scroll).  A click
    ; outside the text is the program's (false); a drag that did not start
    ; in it is nothing.
    bool edit_dragging
    sub edit_click(ubyte key) -> bool {
        ubyte col = edit_window.start_col + 1
        ubyte row = edit_window.start_row + 1
        ubyte inner = edit_window.width - 2
        if key == KEY_MOUSE {
            edit_dragging = mouse_in(col, row, inner, edit_rows)
            if not edit_dragging
                return false
        } else if not edit_dragging
            return true
        ; the line in the row, and the column, within the window
        uword line = uilib_store.line_start(uilib_store.get_mark(EDIT_TOP))
        repeat clamp(mouse_row, row, row + edit_rows - 1) - row {
            uword next = uilib_store.next_line(line)
            if next == uilib_store.NONE
                break
            line = next
        }
        uword cursor = min(line + edit_left + clamp(mouse_col, col, col + inner - 1) - col, uilib_store.line_end(line))
        if EDIT_SELECT {
            if key == KEY_MOUSE_DRAG or key_mods & MOD_SHIFT != 0 {
                if not edit_anchored {
                    uilib_store.set_mark(EDIT_ANCHOR, uilib_store.get_mark(EDIT_CURSOR))
                    edit_anchored = true
                }
            } else
                edit_anchored = false
            ; (the selection's rows)
            edit_full = true
        }
        edit_doing_now(EDIT_MOVED)
        uilib_store.set_mark(EDIT_CURSOR, cursor)
        edit_goal = cursor - line
        return true
    }

    ; Page Up and Page Down: the cursor and the window's first line go as
    ; many lines as the window shows, less one, and the cursor keeps its
    ; column (edit_goal) where the line has it.  At the text's start or end
    ; they go as far as there are lines: the window no further than to the
    ; text's last line in its last row.
    sub edit_page(uword line, bool down) {
        uword top = uilib_store.line_start(uilib_store.get_mark(EDIT_TOP))
        uword next
        ; the window's last line, for Page Down
        uword bottom = top
        repeat edit_rows - 1 {
            next = uilib_store.next_line(bottom)
            if next == uilib_store.NONE
                break
            bottom = next
        }
        repeat edit_rows - 1 {
            if down {
                next = uilib_store.next_line(line)
                if next == uilib_store.NONE
                    break
                line = next
                next = uilib_store.next_line(bottom)
                if next != uilib_store.NONE {
                    bottom = next
                    next = uilib_store.next_line(top)
                }
            } else {
                next = uilib_store.prev_line(line)
                if next == uilib_store.NONE
                    break
                line = next
                next = uilib_store.prev_line(top)
            }
            if next != uilib_store.NONE
                top = next
        }
        uilib_store.set_mark(EDIT_TOP, top)
        uilib_store.set_mark(EDIT_CURSOR, edit_column(line))
        edit_full = true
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
        ubyte state = 0
        if EDIT_HL
            state = edit_hl_top_state(line)
        ubyte row = 0
        repeat ev.height - 2 {
            if EDIT_HL
                edit_hl_starts[row] = state
            state = edit_draw_row(ev, style, row, line, cursor, state)
            if line != uilib_store.NONE
                line = uilib_store.next_line(line)
            row++
        }
        if EDIT_HL {
            edit_hl_starts[row] = state
            edit_hl_changes = uilib_store.changes
        }
    }

    ; draws a row of the window: the line that starts at line (uilib_store.NONE:
    ; below the end of the text), from column edit_left, with the cursor.
    ; With a highlighter, coloured from state, the state the line starts
    ; in; returns the state it ends in.
    sub edit_draw_row(^^EditView ev, ^^Style style, ubyte row, uword line, uword cursor, ubyte state) -> ubyte {
        ubyte inner = ev.width - 2
        ubyte col = ev.col + 1
        row += ev.row + 1
        ubyte drawn = 0
        uword cursor_col = uilib_store.NONE
        uword after = 0
        uword end = 0
        pen_at(col, row)
        pen_style(style.color, false)
        if line != uilib_store.NONE {
            end = uilib_store.line_end(line)
            if cursor >= line and cursor <= end
                cursor_col = cursor - line
            uword count = end - line
            ; (the highlighter sees the whole line: the part left of the window too)
            if EDIT_HL
                state = edit_hl_skip(line, line + min(edit_left, count), state, count <= edit_left)
            if count > edit_left {
                count = min(count - edit_left, inner as uword)
                drawn = lsb(count)
                void uilib_store.copy_out(line + edit_left, count, edit_chars)
                after = line + edit_left + count
                if EDIT_HL
                    state = uilib_highlight.row(state, edit_chars, drawn, after == end, edit_colours)
                ubyte i = 0
                while i < drawn {
                    if EDIT_HL
                        pen_ink(ink_color(style.color, edit_colours[i]))
                    out_text_char(edit_chars[i])
                    i++
                }
            }
        }
        if EDIT_HL
            pen_ink(style.color)
        out_n(SPACE, inner - drawn)
        if EDIT_SELECT and edit_sel_start != edit_sel_end {
            ; the selection over it, reversed: its columns in the window
            ; (and the line's end as a space)
            cursor_col = uilib_store.NONE       ; (the selection shows where it is)
            uword first = line + edit_left
            uword last = end + 1
            if line != uilib_store.NONE and first < last and edit_sel_start < last and edit_sel_end > first {
                ubyte sel_from = lsb(min(max(edit_sel_start, first) - first, inner as uword))
                ubyte sel_to = lsb(min(min(edit_sel_end, last) - first, inner as uword))
                pen_at(col + sel_from, row)
                pen_style(style.color, true)
                while sel_from < sel_to {
                    out_text_char(if sel_from < drawn edit_chars[sel_from] else ' ')
                    sel_from++
                }
            }
        }
        if cursor_col != uilib_store.NONE and cursor_col >= edit_left and cursor_col - edit_left < inner {
            ubyte c = lsb(cursor_col - edit_left)
            ubyte ch = SPACE
            if c < drawn
                ch = screen_char(edit_chars[c])
            pen_at(col + c, row)
            pen_style(style.color, true)
            out(ch)
        }
        ; (and the part right of the window)
        if EDIT_HL and drawn != 0 and after != end
            state = edit_hl_skip(after, end, state, true)
        return state
    }

    ; (highlighting) the state that the window's top line starts in: known
    ; from the last drawing when the text did not change since but at the
    ; cursor, and the top is the same or one line down; else from sync()
    sub edit_hl_top_state(uword line) -> ubyte {
        ubyte state
        if edit_hl_top != uilib_store.NONE and uilib_store.changes == edit_hl_changes and line == edit_hl_top
            state = edit_hl_starts[0]
        else if edit_hl_top != uilib_store.NONE and uilib_store.changes == edit_hl_changes and line == edit_hl_next
            state = edit_hl_starts[1]
        else
            state = uilib_highlight.sync(line)
        edit_hl_top = line
        edit_hl_next = uilib_store.next_line(line)
        return state
    }

    ; (highlighting) gives the highlighter the text from start up to end, a
    ; piece at a time, without drawing it; returns the state it ends in.
    ; line_end: end is the end of the line.
    sub edit_hl_skip(uword start, uword end, ubyte state, bool line_end) -> ubyte {
        ; (an empty line still ends: a piece of 0 characters)
        if start == end {
            if line_end
                state = uilib_highlight.row(state, edit_chars, 0, true, edit_colours)
            return state
        }
        while start != end {
            ubyte n = lsb(min(end - start, 255))
            void uilib_store.copy_out(start, n, edit_chars)
            start += n
            state = uilib_highlight.row(state, edit_chars, n, line_end and start == end, edit_colours)
        }
        return state
    }

    ; (highlighting) after the cursor's row was drawn, ending in state: the
    ; rows below it that now start in another state are drawn again
    sub edit_hl_follow(^^EditView ev, ^^Style style, uword line, uword cursor, ubyte state) {
        ubyte row = edit_row + 1
        repeat {
            if state == edit_hl_starts[row]
                return
            edit_hl_starts[row] = state
            if row == edit_rows
                return
            if line != uilib_store.NONE
                line = uilib_store.next_line(line)
            state = edit_draw_row(ev, style, row, line, cursor, state)
            row++
        }
    }

    ; (edit_run()) sets edit_moved and calls edit_on_move when the cursor
    ; or the text changed
    sub edit_note_move() {
        uword cursor = uilib_store.get_mark(EDIT_CURSOR)
        if cursor == edit_seen_cursor and uilib_store.changes == edit_seen_changes
            return
        edit_seen_cursor = cursor
        edit_seen_changes = uilib_store.changes
        edit_moved = true
        if edit_on_move != 0
            void call(edit_on_move)
    }

    ; the cursor's line, from 1.  Counted from the line whose number it
    ; knew from the last call, so that it is cheap after a key.  When the
    ; text changed before that line (a line joined above it, undo), it
    ; counts from the start: the page store from its pages' counts, the
    ; gap buffer through the text.
    sub edit_line() -> uword {
        uword at = uilib_store.line_start(uilib_store.get_mark(EDIT_CURSOR))
        if edit_known_at == uilib_store.NONE or uilib_store.change_start < edit_known_at {
            if uilib_store.PAGED
                edit_known_line = uilib_store.line_number(at)
            else
                edit_known_line = edit_count_lines(0, at)
        } else if at >= edit_known_at
            edit_known_line += edit_count_lines(edit_known_at, at)
        else
            edit_known_line -= edit_count_lines(at, edit_known_at)
        edit_known_at = at
        ; (changes from here on are measured against this line)
        uilib_store.change_reset()
        return edit_known_line + 1
    }

    ; the line ends from start up to end
    sub edit_count_lines(uword start, uword end) -> uword {
        uword count = 0
        repeat {
            start = uilib_store.find_next(uilib_store.eol, start, end)
            if start >= end
                return count
            count++
            start++
        }
    }

    ; the cursor's column, from 1 (the characters before it in its line,
    ; and one)
    sub edit_col() -> uword {
        uword cursor = uilib_store.get_mark(EDIT_CURSOR)
        return cursor - uilib_store.line_start(cursor) + 1
    }

    ; puts the cursor in line `line` at column `col` (both from 1): a line
    ; past the end is the last line, a column past the line's end is its
    ; end.  The window shows it with a few lines before it (when it was
    ; not in the window) at the next edit_run().  False when the text is
    ; empty.
    sub edit_goto(uword line, uword col) -> bool {
        if uilib_store.length() == 0
            return false
        if line != 0
            line--
        if col != 0
            col--
        uword at = uilib_store.line_offset(line)
        edit_known_at = at          ; (the line's number is known now)
        if at == uilib_store.NONE
            at = uilib_store.line_start(uilib_store.length())
        edit_known_line = line
        uilib_store.change_reset()
        edit_place(at + min(col, uilib_store.line_end(at) - at))
        return true
    }

    ; (edit_goto(), edit_find()) the cursor to position, the window over it
    ; if it is not in it already: with a third of the window's lines
    ; before it
    sub edit_place(uword position) {
        edit_doing_now(EDIT_MOVED)
        edit_anchored = false
        uilib_store.set_mark(EDIT_CURSOR, position)
        uword at = uilib_store.line_start(position)
        edit_goal = position - at
        edit_full = true
        edit_moved = true
        uword top = uilib_store.line_start(uilib_store.get_mark(EDIT_TOP))
        uword pos
        if at >= top {
            pos = top
            repeat edit_rows {
                if pos == at
                    return          ; in the window
                pos = uilib_store.next_line(pos)
                if pos == uilib_store.NONE
                    break
            }
        }
        top = at
        repeat edit_rows / 3 {
            pos = uilib_store.prev_line(top)
            if pos == uilib_store.NONE
                break
            top = pos
        }
        uilib_store.set_mark(EDIT_TOP, top)
    }

    ; ---- find ----
    const ubyte EDIT_FIND_MAX = 32
    ubyte[EDIT_FIND_MAX] edit_pattern   ; what edit_find() looks for
    ubyte edit_pattern_len
    bool edit_ignore_case

    ; looks for pattern (1 to EDIT_FIND_MAX characters, within a line) from
    ; the cursor: forward, the first that starts after it; backward, the
    ; last that starts before it.  At the end of the text it goes on from
    ; the other end, once.  Puts the cursor at the start of what it found,
    ; and the window over it at the next edit_run().  False when there is
    ; none: the cursor stays.  ignore_case: a-z and A-Z are the same (and
    ; in ISO the Latin-1 letters).  The text is read through the store a
    ; piece at a time into edit_chars, never where its pages are.
    sub edit_find(str pattern, bool forward, bool ignore_case) -> bool {
        if not edit_find_set(pattern, ignore_case)
            return false
        ubyte n = edit_pattern_len
        uword cursor = uilib_store.get_mark(EDIT_CURSOR)
        uword length = uilib_store.length()
        ; the end of the matches that start at or before (forward) or
        ; before (backward) the cursor
        if not forward
            cursor--
        uword end = length
        if length - cursor > n
            end = cursor + n
        uword found = uilib_store.NONE
        if forward {
            if cursor < length
                found = edit_find_forward(cursor + 1, length)
            if found == uilib_store.NONE
                found = edit_find_forward(0, end)
        } else {
            cursor++
            if cursor != 0
                found = edit_find_backward(0, end)
            if found == uilib_store.NONE
                found = edit_find_backward(cursor, length)
        }
        if found == uilib_store.NONE
            return false
        edit_place(found)
        return true
    }

    ; takes pattern in for edit_find() and edit_find_on(), without
    ; looking for it: false (and no pattern) when it is empty, longer than
    ; EDIT_FIND_MAX or has a line end in it
    sub edit_find_set(str pattern, bool ignore_case) -> bool {
        edit_pattern_len = 0
        ubyte n = strings.length(pattern)
        if n == 0 or n > EDIT_FIND_MAX
            return false
        edit_ignore_case = ignore_case
        ubyte i
        for i in 0 to n - 1 {
            ubyte ch = pattern[i]
            if ch == uilib_store.eol
                return false
            if ignore_case
                ch = edit_fold(ch)
            edit_pattern[i] = ch
        }
        edit_pattern_len = n
        return true
    }

    ; ---- replace ----
    ; For a program's Replace: edit_find_set() takes the pattern, then
    ; edit_find_on(true) finds the first from the cursor, and
    ; edit_find_on() and edit_replace() go from match to match.  The
    ; program asks what to do at each (and undoes all of it with one
    ; edit_undo()).

    ; finds edit_find()'s pattern again, forward from the cursor up to the
    ; end of the text (not round to the start): with here, a match that
    ; starts at the cursor counts.  Puts the cursor at its start, as
    ; edit_find() does; false when there is none (the cursor stays).
    sub edit_find_on(bool here) -> bool {
        if edit_pattern_len == 0
            return false
        uword at = uilib_store.get_mark(EDIT_CURSOR)
        if not here
            at++
        at = edit_find_forward(at, uilib_store.length())
        if at == uilib_store.NONE
            return false
        ; (keeps a run of replacements one change for undo)
        bool replacing = edit_doing == EDIT_REPLACED
        if replacing
            edit_doing = EDIT_MOVED
        edit_place(at)
        if replacing
            edit_doing = EDIT_REPLACED
        return true
    }

    ; replaces the match of edit_find()'s pattern at the cursor with
    ; `with` (which may be empty), and puts the cursor after it, so that
    ; edit_find_on(true) finds the next.  False when the pattern is not at
    ; the cursor, or the text has no room: nothing changes then.  The
    ; replacements with only edit_find_on() between them are one change
    ; for edit_undo().
    sub edit_replace(str with) -> bool {
        uword at = uilib_store.get_mark(EDIT_CURSOR)
        ubyte n = edit_pattern_len
        if n == 0 or uilib_store.copy_out(at, n, edit_chars) != n or not edit_match(0)
            return false
        ubyte count = strings.length(with)
        edit_doing_now(EDIT_REPLACED)
        ; (inserted first: when it does not fit, the match is still there)
        if not uilib_store.insert_bytes(with, count, at)
            return false
        void uilib_store.delete_nchar(n, at + count)
        at += count
        uilib_store.set_mark(EDIT_CURSOR, at)
        edit_goal = at - uilib_store.line_start(at)
        edit_full = true
        edit_anchored = false
        return true
    }

    ; ---- the selection (uilib_features.USE_EDIT_SELECT) ----

    ; the selection's start and its length (0: there is none)
    sub edit_selection() -> uword, uword {
        if not EDIT_SELECT or not edit_anchored
            return 0, 0
        uword anchor = uilib_store.get_mark(EDIT_ANCHOR)
        uword cursor = uilib_store.get_mark(EDIT_CURSOR)
        if anchor < cursor
            return anchor, cursor - anchor
        return cursor, anchor - cursor
    }

    ; selects the text from start up to end, with the cursor at end (C=-A:
    ; edit_select(0, uilib_store.length())); start and end the same: no
    ; selection, the cursor there
    sub edit_select(uword start, uword end) {
        if not EDIT_SELECT
            return
        edit_place(end)
        uilib_store.set_mark(EDIT_ANCHOR, start)
        edit_anchored = start != end
    }

    ; deletes the selection (C=-X, after the program copied it with
    ; uilib_store.copy_out()): one change for edit_undo().  False when
    ; there is none.
    sub edit_delete_selection() -> bool {
        return edit_cut_selection(EDIT_DELETED)
    }

    ; puts count bytes in place of the selection, or at the cursor, with
    ; the cursor after them (C=-V): one change for edit_undo().  False when
    ; the text has no room: nothing changes then.
    sub edit_insert(^^ubyte bytes, uword count) -> bool {
        uword start, selected = edit_selection()
        if selected == 0
            start = uilib_store.get_mark(EDIT_CURSOR)
        edit_doing_now(EDIT_REPLACED)
        ; (inserted after it first: when it does not fit, the selection is
        ; still there; the marks at its ends stay where they are)
        if not uilib_store.insert_bytes(bytes, count, start + selected)
            return false
        void edit_cut_selection(EDIT_REPLACED)
        edit_place(start + count)
        return true
    }

    ; (edit_key()) deletes the selection, in the undo group `doing`; the
    ; cursor goes to where it was.  False when there is none.
    sub edit_cut_selection(ubyte doing) -> bool {
        uword start, selected = edit_selection()
        edit_anchored = false
        if selected == 0
            return false
        edit_doing_now(doing)
        void uilib_store.delete_range(start, start + selected)
        uilib_store.set_mark(EDIT_CURSOR, start)
        edit_goal = start - uilib_store.line_start(start)
        edit_full = true
        return true
    }

    ; the first match that starts at or after start and ends at or before
    ; end, or NONE: the text in pieces of up to 256 bytes, each piece
    ; starting where a match could start that the last one did not hold
    sub edit_find_forward(uword start, uword end) -> uword {
        ubyte n = edit_pattern_len
        while end > start and end - start >= n {
            uword count = min(end - start, 256)
            void uilib_store.copy_out(start, count, edit_chars)
            ubyte last = lsb(count - n)
            ubyte i = 0
            repeat {
                if edit_match(i)
                    return start + i
                if i == last
                    break
                i++
            }
            start += count - n + 1
        }
        return uilib_store.NONE
    }

    ; the last match that starts at or after start and ends at or before
    ; end, or NONE
    sub edit_find_backward(uword start, uword end) -> uword {
        ubyte n = edit_pattern_len
        while end > start and end - start >= n {
            uword count = min(end - start, 256)
            uword from = end - count
            void uilib_store.copy_out(from, count, edit_chars)
            ubyte i = lsb(count - n)
            repeat {
                if edit_match(i)
                    return from + i
                if i == 0
                    break
                i--
            }
            end = from + n - 1
        }
        return uilib_store.NONE
    }

    ; the pattern is in edit_chars at offset
    sub edit_match(ubyte offset) -> bool {
        ubyte i
        for i in 0 to edit_pattern_len - 1 {
            ubyte ch = edit_chars[offset + i]
            if edit_ignore_case
                ch = edit_fold(ch)
            if ch != edit_pattern[i]
                return false
        }
        return true
    }

    ; a letter in one case, for edit_find()'s ignore_case.  ISO: A-Z and
    ; the Latin-1 capitals ($c0-$de, not $d7) become small letters.
    ; PETSCII: the capitals ($c1-$da, and $61-$7a) become $41-$5a.
    sub edit_fold(ubyte ch) -> ubyte {
        if ISO {
            if (ch >= 'A' and ch <= 'Z') or (ch >= $c0 and ch <= $de and ch != $d7)
                return ch | $20
            return ch
        }
        if (ch >= $c1 and ch <= $da) or (ch >= $61 and ch <= $7a)
            return ch & $5f
        return ch
    }
}
