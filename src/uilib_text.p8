; uilib text views: a window that shows a long text, such as a build's
; output or a file, and scrolls through it; and text buffers, which keep
; the last lines that were added to them, for a log.
;
; textview_run() is modal: it returns when Return or STOP/ESC is pressed.
; Keys: up and down scroll a line, left and right a page, Home goes to the
; first line and CLR (shift-Home) to the last; '<' and '>' scroll sideways.
uilib {
%option merge

    ; a text: lines that end with '\n', and a 0 after the last one
    struct TextView {
        ^^ubyte text
        str title       ; NULL for none
        ubyte col       ; the window, with its frame
        ubyte row
        ubyte width
        ubyte height
    }

    ; a buffer for a text that grows: when it is full, its first lines
    ; are dropped to make room
    struct TextBuffer {
        ^^ubyte data    ; size bytes
        uword size      ; with the text's 0
        uword length    ; set by textbuf_clear() and textbuf_add()
    }

    const ubyte TEXT_SIDEWAYS = 8   ; the columns '<' and '>' scroll

    Window text_window
    Title text_title = [NULL, SPACE, Justify::center, Alignment::topline, 0]
    ; the first line and column that the view shows
    ^^ubyte text_top
    ubyte text_left

    ; ---- text buffers ----

    sub textbuf_clear(^^TextBuffer tb) {
        tb.length = 0
        tb.data[0] = 0
    }

    ; adds a text to the end of the buffer; a '\n' in it ends a line.
    ; The buffer's first lines are dropped if there is no room for it.
    sub textbuf_add(^^TextBuffer tb, str text) {
        uword count = strings.length(text)
        if count >= tb.size
            return
        ^^ubyte data = tb.data
        while tb.length + count >= tb.size {
            ; drop the first line, or everything if there is only one
            ^^ubyte next = text_line_next(data)
            uword drop = tb.length
            if next != NULL
                drop = next - data
            ^^ubyte src = data + drop
            ^^ubyte dst = data
            repeat tb.length - drop + 1 {
                dst^^ = src^^
                dst++
                src++
            }
            tb.length -= drop
        }
        void strings.copy(text, data + tb.length)
        tb.length += count
    }

    ; adds a text and ends its line
    sub textbuf_line(^^TextBuffer tb, str text) {
        textbuf_add(tb, text)
        textbuf_add(tb, "\n")
    }

    ; ---- lines of a text ----

    ; the start of the line after the one at p; NULL if it is the last one
    sub text_line_next(^^ubyte p) -> ^^ubyte {
        while p^^ != 0 {
            if p^^ == '\n' {
                p++
                if p^^ == 0
                    return NULL
                return p
            }
            p++
        }
        return NULL
    }

    ; the start of the line before the one at p; NULL if it is the first
    sub text_line_prev(^^ubyte text, ^^ubyte p) -> ^^ubyte {
        if p == text
            return NULL
        p--                         ; the '\n' of the line before
        while p != text {
            ^^ubyte before = p - 1
            if before^^ == '\n'
                break
            p--
        }
        return p
    }

    ; true if there are count more lines after the one at p
    sub text_has_lines(^^ubyte p, ubyte count) -> bool {
        repeat count {
            p = text_line_next(p)
            if p == NULL
                return false
        }
        return true
    }

    ; ---- the view ----

    ; draws the lines of the view from text_top, from column text_left
    sub textview_draw(^^TextView tv, ^^Style style) {
        ubyte inner = tv.width - 2
        ubyte col = tv.col + 1
        ubyte row = tv.row + 1
        ^^ubyte line = text_top
        repeat tv.height - 2 {
            ubyte drawn = 0
            if line != NULL {
                ; leave out the first text_left characters
                ^^ubyte p = line
                ubyte skip = text_left
                while skip != 0 and p^^ != 0 and p^^ != '\n' {
                    p++
                    skip--
                }
                while drawn < inner and p^^ != 0 and p^^ != '\n' {
                    put(col + drawn, row, screen_char(p^^), style.color)
                    p++
                    drawn++
                }
                line = text_line_next(line)
            }
            fill(col + drawn, row, inner - drawn, SPACE, style.color, false)
            row++
        }
    }

    ; shows a text in a window until Return or STOP/ESC is pressed.  With
    ; at_end it starts with its last lines, else with its first.
    sub textview_run(^^TextView tv, ^^Style style, bool at_end) {
        if tv.width < 3 or tv.height < 3
            return
        ubyte rows = tv.height - 2
        ^^ubyte text = tv.text
        ^^ubyte p

        text_window.theme = style.theme
        text_window.color = style.color
        text_window.shadow = style.shadow
        text_window.title = NULL
        if tv.title != NULL {
            text_title.text = tv.title
            text_title.color = style.color
            text_window.title = &&text_title
        }
        text_window.start_col = tv.col
        text_window.start_row = tv.row
        text_window.width = tv.width
        text_window.height = tv.height

        ; the shadow takes one more column and row
        bool saved = save_rect(tv.col, tv.row, tv.width + 1, tv.height + 1)
        window(&&text_window)

        text_top = text
        text_left = 0
        if at_end
            textview_end(text, rows)

        repeat {
            textview_draw(tv, style)
            ubyte key = getkey()
            when key {
                KEY_ENTER, KEY_ESCAPE -> break
                KEY_UP -> textview_up(text, 1)
                KEY_DOWN -> textview_down(rows, 1)
                KEY_LEFT -> textview_up(text, rows)
                KEY_RIGHT -> textview_down(rows, rows)
                KEY_HOME -> text_top = text
                KEY_CLR -> textview_end(text, rows)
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
            }
        }

        if saved
            restore_rect()
    }

    ; scrolls count lines back
    sub textview_up(^^ubyte text, ubyte count) {
        repeat count {
            ^^ubyte p = text_line_prev(text, text_top)
            if p == NULL
                return
            text_top = p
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

    ; shows the last lines of the text
    sub textview_end(^^ubyte text, ubyte rows) {
        text_top = text
        repeat {
            ^^ubyte p = text_line_next(text_top)
            if p == NULL
                break
            text_top = p
        }
        textview_up(text, rows - 1)
    }
}
