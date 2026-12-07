; uilib lists: a window with a scrolling list of strings to choose from.
;
; list_run() is modal: it returns the number of the chosen string when
; Return is pressed, or 255 for STOP/ESC.  Keys: up and down move, left and
; right move a page, Home goes to the first string, and a character moves
; to the next string that starts with it.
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

    ; draws the strings of a list from number top, with selected reversed
    sub list_draw(^^ListBox lb, ^^Style style, ubyte top, ubyte selected) {
        ^^uword items = lb.items
        ubyte rows = lb.height - 2
        ubyte inner = lb.width - 2
        ubyte row = lb.row + 1
        ubyte index = top
        repeat rows {
            if index < lb.count
                draw_text(lb.col + 1, row, items[index], inner, style.color, index == selected)
            else
                fill(lb.col + 1, row, inner, SPACE, style.color, false)
            row++
            index++
        }
    }

    ; runs a list, starting on string number selected.
    ; Returns the number of the chosen string, or 255.
    sub list_run(^^ListBox lb, ^^Style style, ubyte selected) -> ubyte {
        ^^uword items = lb.items
        ubyte rows = lb.height - 2
        ubyte top = 0
        ubyte result = 255
        ubyte key
        ubyte i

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
            ; keep the selected string in the window
            if selected < top
                top = selected
            if selected >= top + rows
                top = selected - rows + 1
            list_draw(lb, style, top, selected)

            key = getkey()
            when key {
                KEY_UP -> {
                    if selected != 0
                        selected--
                }
                KEY_DOWN -> {
                    if selected + 1 < lb.count
                        selected++
                }
                KEY_LEFT -> {
                    if selected > rows
                        selected -= rows
                    else
                        selected = 0
                }
                KEY_RIGHT -> {
                    if lb.count != 0
                        selected = min(selected as uword + rows, lb.count - 1) as ubyte
                }
                KEY_HOME -> selected = 0
                KEY_ENTER -> {
                    if lb.count != 0 {
                        result = selected
                        break
                    }
                }
                KEY_ESCAPE -> break
                else -> {
                    ; the next string that starts with this character
                    ubyte wanted = fold_case(key)
                    ubyte index = selected
                    repeat lb.count {
                        index++
                        if index >= lb.count
                            index = 0
                        ^^ubyte text = items[index]
                        if fold_case(text[0]) == wanted {
                            selected = index
                            break
                        }
                    }
                }
            }
        }

        if saved
            restore_rect()
        return result
    }
}
