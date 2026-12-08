; uilib lists: a window with a scrolling list of strings to choose from.
;
; list_run() is modal: it returns the number of the chosen string when
; Return is pressed, or 255 for STOP/ESC.  Keys: up and down move, left and
; right move a page, Home goes to the first string, and a character moves
; to the next string that starts with it.
;
; A dialog runs a list one key at a time with list_key() and list_draw().
uilib {
%option merge

    struct ListBox {
        ^^uword items   ; the strings' addresses: a uword array with @nosplit
        ubyte count     ; at most 255
        str title       ; NULL for none
        ubyte col       ; the window, with its frame
        ubyte row
        ubyte width
        ubyte height
    }

    Window list_window
    Title list_title = [NULL, SPACE, Justify::center, Alignment::topline, 0]

    ; draws the strings of a list from number top.  The selected string
    ; is reversed when the list has the focus, and in the hot colour when
    ; it has not.
    sub list_draw(^^ListBox lb, ^^Style style, ubyte top, ubyte selected, bool focused) {
        ^^uword items = lb.items
        ubyte rows = lb.height - 2
        ubyte inner = lb.width - 2
        ubyte row = lb.row + 1
        ubyte index = top
        repeat rows {
            if index < lb.count {
                ubyte color = style.color
                bool rev = false
                if index == selected {
                    rev = focused
                    if not focused
                        color = style.hot_color
                }
                draw_text(lb.col + 1, row, items[index], inner, color, rev)
            } else
                fill(lb.col + 1, row, inner, SPACE, style.color, false)
            row++
            index++
        }
    }

    ; the first string to show so that the selected one is in the window,
    ; for a list that was at top before
    sub list_top(^^ListBox lb, ubyte top, ubyte selected) -> ubyte {
        ubyte rows = lb.height - 2
        if selected < top
            return selected
        if selected >= top + rows
            return selected - rows + 1
        return top
    }

    ; moves the selection of a list for a key.  Returns the string that is
    ; selected now, and false for a key that the list does not use (Return,
    ; STOP, and up and down at the first and last string).
    sub list_key(^^ListBox lb, ubyte selected, ubyte key) -> ubyte, bool {
        ubyte rows = lb.height - 2
        when key {
            KEY_UP -> {
                if selected == 0
                    return selected, false
                return selected - 1, true
            }
            KEY_DOWN -> {
                if selected + 1 >= lb.count
                    return selected, false
                return selected + 1, true
            }
            KEY_LEFT -> {
                if selected > rows
                    return selected - rows, true
                return 0, true
            }
            KEY_RIGHT -> {
                if lb.count != 0
                    selected = min(selected as uword + rows, lb.count - 1) as ubyte
                return selected, true
            }
            KEY_HOME -> return 0, true
            else -> {
                if not is_printable(key)
                    return selected, false
                ; the next string that starts with this character
                ^^uword items = lb.items
                ubyte wanted = fold_case(key)
                ubyte index = selected
                repeat lb.count {
                    index++
                    if index >= lb.count
                        index = 0
                    ^^ubyte text = items[index]
                    if fold_case(text[0]) == wanted
                        return index, true
                }
                return selected, true
            }
        }
    }

    ; runs a list, starting on string number selected.
    ; Returns the number of the chosen string, or 255.
    sub list_run(^^ListBox lb, ^^Style style, ubyte selected) -> ubyte {
        ubyte top = 0
        ubyte result = 255
        bool handled

        if lb.width < 3 or lb.height < 3
            return 255
        if selected >= lb.count
            selected = 0

        list_window.theme = style.theme
        list_window.color = style.color
        list_window.shadow = style.shadow
        list_window.title = NULL
        if lb.title != NULL {
            list_title.text = lb.title
            list_title.color = style.color
            list_window.title = &&list_title
        }
        list_window.start_col = lb.col
        list_window.start_row = lb.row
        list_window.width = lb.width
        list_window.height = lb.height

        ; the shadow takes one more column and row
        bool saved = save_rect(lb.col, lb.row, lb.width + 1, lb.height + 1)
        window(&&list_window)

        repeat {
            top = list_top(lb, top, selected)
            list_draw(lb, style, top, selected, true)

            ubyte key = getkey()
            when key {
                KEY_ENTER -> {
                    if lb.count != 0 {
                        result = selected
                        break
                    }
                }
                KEY_ESCAPE -> break
                else -> selected, handled = list_key(lb, selected, key)
            }
        }

        if saved
            restore_rect()
        return result
    }
}
