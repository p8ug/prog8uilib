; uilib text views: a window that shows a long text, such as a build's
; output or a file, and scrolls through it; and text buffers, which hold
; such a text: a log keeps the last lines that were added to it.
;
; textview_run() is modal: it returns when Return or STOP/ESC is pressed.
; Keys: up and down scroll a line, left and right a page, Home goes to the
; first line and CLR (shift-Home) to the last; '<' and '>' scroll sideways.
;
; A view that stays on the screen (the comment at STEP_USED in uilib.p8):
; textview_open(), then textview_step() for each of its keys, and
; textview_close().  The view keeps its first line and column (top,
; left) itself.  textview_add() adds to its text while it is on the
; screen, and follows the text's end if the view showed it.
;
; A text buffer is in main memory, or in extended memory (the REU) in an
; extended memory build (uilib_features.USE_XMEM): textbuf_open() reserves
; it there.  Everything else is the same for both: a text is read through
; text_byte() at a position (0 .. length-1), and the REU's text a page at
; a time into a cache.
uilib {
%option merge

    ; a text: lines that end with '\n'.  It is length bytes long; a 0 is
    ; not needed after it.
    struct TextBuffer {
        ^^ubyte data    ; size bytes in main memory (not used in extended memory)
        uword size      ; the most bytes it holds
        uword length    ; set by textbuf_clear(), textbuf_add() and textbuf_append()
        long xbase      ; where it is in extended memory; 0: in main memory
    }

    struct TextView {
        ^^TextBuffer text
        str title       ; NULL for none
        ubyte col       ; the window, with its frame
        ubyte row
        ubyte width
        ubyte height
        uword top       ; the first line it shows: its position in the text
        ubyte left      ; the first column it shows
        bool saved      ; textview_open() kept the screen under it
    }

    const ubyte TEXT_SIDEWAYS = 8   ; the columns '<' and '>' scroll
    const uword TEXT_NONE = $ffff   ; no line: before the first, after the last

    ; the view's top and left while a routine of the view works on it
    ; (text_view_use(), text_view_keep())
    uword text_top
    ubyte text_left
    ; the buffer that text_byte() and the line routines read (text_use())
    ^^TextBuffer text_buf
    ^^ubyte text_data

    ; ---- text buffers ----

    ; in an extended memory build, reserves size bytes of extended memory
    ; for the buffer under a name of the program's (up to 12 characters);
    ; false when there is no room (then xmem.require() says so).  In a main
    ; memory build it does nothing: the buffer is its data, size bytes.
    ; Call it after uilib.init() and before xmem.require().
    sub textbuf_open(^^TextBuffer tb, str name, uword size) -> bool {
        if XMEM {
            tb.xbase = xmem.reserve(name, size)
            tb.size = size
            tb.length = 0
            return tb.xbase != 0
        }
        return true
    }

    sub textbuf_clear(^^TextBuffer tb) {
        tb.length = 0
        text_cache_drop(tb)
    }

    sub text_use(^^TextBuffer tb) {
        text_buf = tb
        text_data = tb.data
    }

    ; adds a text to the end of the buffer; a '\n' in it ends a line.  The
    ; buffer's first lines are dropped if there is no room for it, a
    ; quarter of the buffer or more at a time.
    sub textbuf_add(^^TextBuffer tb, str text) {
        uword count = strings.length(text)
        if count >= tb.size
            return
        if tb.length + count > tb.size
            textbuf_drop(tb, tb.length + count - tb.size)
        void textbuf_append(tb, text, count)
    }

    ; adds a text and ends its line
    sub textbuf_line(^^TextBuffer tb, str text) {
        textbuf_add(tb, text)
        textbuf_add(tb, "\n")
    }

    ; adds count bytes to the end of the buffer.  False, and nothing
    ; added, when they do not fit (nothing is dropped: for a file).
    sub textbuf_append(^^TextBuffer tb, ^^ubyte bytes, uword count) -> bool {
        if count > tb.size - tb.length
            return false
        text_write(tb, tb.length, bytes, count)
        tb.length += count
        return true
    }

    ; drops the first lines, at least needed bytes and a quarter of the
    ; buffer, up to the end of a line
    sub textbuf_drop(^^TextBuffer tb, uword needed) {
        uword length = tb.length
        uword drop = max(needed, tb.size / 4)
        if drop >= length {
            textbuf_clear(tb)
            return
        }
        text_use(tb)
        ; on to the start of the next line
        while drop < length and text_byte(drop - 1) != '\n'
            drop++
        ; move the rest to the front
        uword pos = 0
        if XMEM {
            ; a piece at a time, through main memory
            while drop + pos < length {
                uword piece = min(length - drop - pos, len(text_piece))
                xmem.fetch(&text_piece, tb.xbase + drop + pos, piece)
                xmem.stash(&text_piece, tb.xbase + pos, piece)
                pos += piece
            }
            text_cache_drop(tb)
        }
        else {
            ^^ubyte src = text_data + drop
            ^^ubyte dst = text_data
            repeat length - drop {
                dst^^ = src^^
                dst++
                src++
            }
        }
        tb.length = length - drop
    }

    ; ---- reading and writing a buffer ----

    ubyte[64] text_piece                ; for moving a buffer's text

    ; the REU's text is read a page at a time
    const uword TEXT_CACHE_SIZE = 256
    ^^ubyte text_cache = memory("uilib_text_cache", if XMEM TEXT_CACHE_SIZE else 1, if XMEM 256 else 1)
    ^^TextBuffer text_cache_buffer = NULL   ; whose page it has
    uword text_cache_page                   ; its first position

    ; the byte of the current text (text_use()) at a position, below its length
    sub text_byte(uword pos) -> ubyte {
        if XMEM {
            uword page = pos & $ff00
            if text_cache_buffer != text_buf or text_cache_page != page {
                xmem.fetch(text_cache, text_buf.xbase + page, TEXT_CACHE_SIZE)
                text_cache_buffer = text_buf
                text_cache_page = page
            }
            return text_cache[lsb(pos)]
        }
        return text_data[pos]
    }

    sub text_cache_drop(^^TextBuffer tb) {
        if text_cache_buffer == tb
            text_cache_buffer = NULL
    }

    ; count bytes from main memory into the text at a position
    sub text_write(^^TextBuffer tb, uword pos, ^^ubyte bytes, uword count) {
        if count == 0
            return
        if XMEM {
            xmem.stash(bytes, tb.xbase + pos, count)
            text_cache_drop(tb)
        }
        else
            sys.memcopy(bytes, tb.data + pos, count)
    }

    ; ---- lines of a text ----

    ; (these read the current text: text_use())

    ; the start of the line after the one at pos; TEXT_NONE if it is the last
    sub text_line_next(uword pos) -> uword {
        uword length = text_buf.length
        while pos < length {
            if text_byte(pos) == '\n' {
                pos++
                if pos >= length
                    return TEXT_NONE
                return pos
            }
            pos++
        }
        return TEXT_NONE
    }

    ; the start of the line before the one at pos; TEXT_NONE if it is the first
    sub text_line_prev(uword pos) -> uword {
        if pos == 0
            return TEXT_NONE
        pos--                       ; the '\n' of the line before
        while pos != 0 {
            if text_byte(pos - 1) == '\n'
                break
            pos--
        }
        return pos
    }

    ; true if there are count more lines after the one at pos
    sub text_has_lines(uword pos, ubyte count) -> bool {
        repeat count {
            pos = text_line_next(pos)
            if pos == TEXT_NONE
                return false
        }
        return true
    }

    ; ---- the view ----

    ; the view's text, top and left for the routines below
    sub text_view_use(^^TextView tv) {
        text_use(tv.text)
        text_top = tv.top
        text_left = tv.left
    }

    ; puts back top and left in the view
    sub text_view_keep(^^TextView tv) {
        tv.top = text_top
        tv.left = text_left
    }

    ; draws the lines of the view from top, from column left
    sub textview_draw(^^TextView tv, ^^Style style) {
        text_view_use(tv)
        uword length = text_buf.length
        ubyte inner = tv.width - 2
        ubyte col = tv.col + 1
        ubyte row = tv.row + 1
        uword line = text_top
        if length == 0
            line = TEXT_NONE
        pen_style(style.color, false)
        repeat tv.height - 2 {
            ubyte drawn = 0
            pen_at(col, row)
            if line != TEXT_NONE {
                ; leave out the first text_left characters, then draw up
                ; to the end of the line
                uword pos = line
                ubyte skip = text_left
                while pos < length {
                    ubyte ch = text_byte(pos)
                    if ch == '\n' or drawn == inner
                        break
                    if skip != 0
                        skip--
                    else {
                        out_char(ch)
                        drawn++
                    }
                    pos++
                }
                line = text_line_next(line)
            }
            out_n(SPACE, inner - drawn)
            row++
        }
    }

    ; draws a view's window and its text.  With at_end it starts with the
    ; text's last lines, else with its first.  With keep it keeps the
    ; screen under it, for textview_close(); a view that is always on the
    ; screen does without.  False for a view too small to show.
    sub textview_open(^^TextView tv, ^^Style style, bool at_end, bool keep) -> bool {
        if tv.width < 3 or tv.height < 3
            return false
        tv.saved = widget_open(style, tv.title, (tv as ^^ubyte) + offsetof(TextView.col), keep)

        text_use(tv.text)
        text_top = 0
        text_left = 0
        if at_end
            textview_end(tv.height - 2)
        text_view_keep(tv)
        textview_draw(tv, style)
        return true
    }

    ; a key for a view that has the focus: it scrolls and draws the view.
    ; STEP_DONE for Return, STEP_CANCEL for STOP/ESC.
    sub textview_step(^^TextView tv, ^^Style style, ubyte key) -> ubyte {
        ubyte rows = tv.height - 2
        text_view_use(tv)
        when key {
            KEY_ENTER -> return STEP_DONE
            KEY_ESCAPE -> return STEP_CANCEL
            KEY_UP -> textview_up(1)
            KEY_DOWN -> textview_down(rows, 1)
            KEY_LEFT, KEY_PAGE_UP -> textview_up(rows)
            KEY_RIGHT, KEY_PAGE_DOWN -> textview_down(rows, rows)
            KEY_HOME -> text_top = 0
            KEY_CLR, KEY_BOTTOM, KEY_END -> textview_end(rows)
            '<' -> {
                if text_left > TEXT_SIDEWAYS
                    text_left -= TEXT_SIDEWAYS
                else
                    text_left = 0
            }
            '>' -> {
                if text_left < 255 - TEXT_SIDEWAYS
                    text_left += TEXT_SIDEWAYS
            }
            else -> return STEP_UNUSED
        }
        text_view_keep(tv)
        textview_draw(tv, style)
        return STEP_USED
    }

    ; true when the view shows the text's last line
    sub textview_at_end(^^TextView tv) -> bool {
        text_use(tv.text)
        return text_buf.length == 0 or not text_has_lines(tv.top, tv.height - 2)
    }

    ; adds a text to the view's buffer (as textbuf_add(); a '\n' ends a
    ; line) and draws the view: at the text's end if it showed the end
    ; before, else at the same lines, as far as they are still there
    sub textview_add(^^TextView tv, ^^Style style, str text) {
        bool follow = textview_at_end(tv)
        ^^TextBuffer tb = tv.text
        uword before = tb.length
        textbuf_add(tb, text)
        ; the first lines were dropped to make room: the rest moved down
        uword dropped = before + strings.length(text) - tb.length
        if dropped > before
            dropped = 0     ; (nothing was added: too long for the buffer)
        text_view_use(tv)
        if text_top >= dropped
            text_top -= dropped
        else
            text_top = 0
        if follow
            textview_end(tv.height - 2)
        text_view_keep(tv)
        textview_draw(tv, style)
    }

    ; puts back the screen under a view
    sub textview_close(^^TextView tv) {
        if tv.saved
            restore_rect()
        tv.saved = false
    }

    ; shows a text in a window until Return or STOP/ESC is pressed.  With
    ; at_end it starts with its last lines, else with its first.
    sub textview_run(^^TextView tv, ^^Style style, bool at_end) {
        if not textview_open(tv, style, at_end, true)
            return
        repeat {
            if textview_step(tv, style, getkey()) >= STEP_DONE
                break
        }
        textview_close(tv)
    }

    ; (these move text_top in the current text: text_view_use())

    ; scrolls count lines back
    sub textview_up(ubyte count) {
        repeat count {
            uword pos = text_line_prev(text_top)
            if pos == TEXT_NONE
                return
            text_top = pos
        }
    }

    ; scrolls count lines on, as long as the last line is below the window
    sub textview_down(ubyte rows, ubyte count) {
        repeat count {
            if not text_has_lines(text_top, rows)
                return
            text_top = text_line_next(text_top)
        }
    }

    ; shows the last lines of the text: back from its end
    sub textview_end(ubyte rows) {
        text_top = 0
        if text_buf.length == 0
            return
        ; the start of the last line: the line before the end of the text,
        ; with or without a '\n' at its end
        text_top = text_line_prev(text_buf.length)
        textview_up(rows - 1)
    }
}
