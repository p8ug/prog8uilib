; uilib lists: a window with a scrolling list of strings to choose from.
;
; list_run() is modal: it returns the number of the chosen string when
; Return is pressed, or 255 for STOP/ESC.  Keys: up and down move, left and
; right move a page, Home goes to the first string, and a character moves
; to the next string that starts with it.  A click (uilib.MOUSE) selects
; a string, and a click on the selected one chooses it.
;
; A list that stays on the screen (the comment at STEP_USED in uilib.p8):
; list_open(), then list_step() for each of its keys, list_draw() when
; it gets or loses the focus, list_set_items() when its strings change,
; and list_close().  The list keeps the chosen string (selected) and the
; first one it shows (top) itself.
; A dialog runs a list one key at a time with list_key() and list_draw().
;
; In an extended memory build (XMEM) the strings of one list may be there
; instead (the file picker's): its items are then list_far_items, which
; holds nothing, and list_far() brings a string in from list_far_region.
uilib {
%option merge

    ; ---- a list whose strings are in extended memory ----
    ; list_far_region begins with a word for each string, its place in the
    ; region; list_far() copies one (at most LIST_FAR_NAME bytes with its 0)
    ; into list_far_name and returns that.  (Not used without XMEM.)
    const ubyte LIST_FAR_NAME = 51
    ; (no initial values: they would cost code at the start of every program)
    ^^uword list_far_items
    long list_far_region
    ubyte[if XMEM LIST_FAR_NAME + 1 else 1] list_far_name

    sub list_far(ubyte index) -> ^^ubyte {
        uword offset
        xmem.fetch(&offset, list_far_region + (index as uword) * 2, 2)
        ^^ubyte name = &list_far_name
        xmem.fetch(name, list_far_region + offset, LIST_FAR_NAME)
        name[LIST_FAR_NAME] = 0
        return name
    }

    struct ListBox {
        ^^uword items   ; the strings' addresses: a uword array with @nosplit
        ubyte count     ; at most 255
        str title       ; NULL for none
        ubyte col       ; the window, with its frame
        ubyte row
        ubyte width
        ubyte height
        ubyte selected  ; the string that is selected
        ubyte top       ; the first string the window shows
        bool saved      ; list_open() kept the screen under it
    }

    ; draws the strings of a list from top, which it moves first so that
    ; the selected string is in the window.  The selected string is
    ; reversed when the list has the focus, and in the hot colour when it
    ; has not.
    sub list_draw(^^ListBox lb, ^^Style style, bool focused) {
        ^^uword items = lb.items
        ubyte rows = lb.height - 2
        ubyte inner = lb.width - 2
        ubyte row = lb.row + 1
        ubyte selected = lb.selected
        ubyte index = lb.top
        if selected < index
            index = selected
        else if selected >= index + rows
            index = selected - rows + 1
        lb.top = index
        repeat rows {
            if index < lb.count {
                ubyte color = style.color
                bool rev = false
                if index == selected {
                    rev = focused
                    if not focused
                        color = style.hot_color
                }
                pen_at(lb.col + 1, row)
                pen_style(color, rev)
                if XMEM and items == list_far_items
                    out_text(list_far(index), inner)
                else
                    out_text(items[index], inner)
            } else {
                pen_at(lb.col + 1, row)
                pen_style(style.color, false)
                out_n(SPACE, inner)
            }
            row++
            index++
        }
    }

    ; a click on the string that was selected already (uilib.MOUSE): it is
    ; chosen, as with Return
    bool list_chosen

    ; moves the selection of a list for a key.  False
    ; for a key that the list does not use (Return, STOP, and up and down
    ; at the first and last string).
    sub list_key(^^ListBox lb, ubyte key) -> bool {
        ubyte rows = lb.height - 2
        ubyte selected = lb.selected
        when key {
            KEY_UP -> {
                if selected == 0
                    return false
                selected--
            }
            KEY_DOWN -> {
                if selected + 1 >= lb.count
                    return false
                selected++
            }
            KEY_LEFT, KEY_PAGE_UP -> {
                if selected > rows
                    selected -= rows
                else
                    selected = 0
            }
            KEY_RIGHT, KEY_PAGE_DOWN -> {
                if lb.count != 0
                    selected = min(selected as uword + rows, lb.count - 1) as ubyte
            }
            KEY_HOME -> selected = 0
            KEY_END -> {
                if PC_KEYS and lb.count != 0
                    selected = lb.count - 1
            }
            else -> {
                if MOUSE and key == KEY_MOUSE {
                    ; the string clicked; list_chosen when it was selected
                    if not mouse_in(lb.col + 1, lb.row + 1, lb.width - 2, rows)
                        return false
                    ubyte clicked = lb.top + mouse_row - lb.row - 1
                    if clicked >= lb.count
                        return false
                    list_chosen = clicked == selected
                    lb.selected = clicked
                    return true
                }
                if not is_printable(key)
                    return false
                ; the next string that starts with this character
                ^^uword items = lb.items
                ubyte wanted = fold_case(key)
                ubyte index = selected
                repeat lb.count {
                    index++
                    if index >= lb.count
                        index = 0
                    ^^ubyte text = items[index]
                    if XMEM and items == list_far_items
                        text = list_far(index)
                    if fold_case(text[0]) == wanted {
                        selected = index
                        break
                    }
                }
            }
        }
        lb.selected = selected
        return true
    }

    ; draws a list's window, with the focus.  With keep it keeps the
    ; screen under it, for list_close(); a list that is always on the
    ; screen does without.  False for a list too small to show.
    sub list_open(^^ListBox lb, ^^Style style, bool keep) -> bool {
        if lb.width < 3 or lb.height < 3
            return false
        if lb.selected >= lb.count
            lb.selected = 0
        lb.saved = widget_open(style, lb.title, (lb as ^^ubyte) + offsetof(ListBox.col), keep)
        list_draw(lb, style, true)
        return true
    }

    ; the list's strings changed (a member left, a room was added): the
    ; selection stays at its number, or goes to the last string if the
    ; list got shorter, and the list is drawn again
    sub list_set_items(^^ListBox lb, ^^Style style, ^^uword items, ubyte count, bool focused) {
        lb.items = items
        lb.count = count
        if lb.selected >= count {
            lb.selected = 0
            if count != 0
                lb.selected = count - 1
        }
        list_draw(lb, style, focused)
    }

    ; a key for a list that has the focus: STEP_DONE for Return (the
    ; chosen string is lb.selected), STEP_CANCEL for STOP/ESC
    sub list_step(^^ListBox lb, ^^Style style, ubyte key) -> ubyte {
        when key {
            KEY_ENTER -> {
                if lb.count != 0
                    return STEP_DONE
                return STEP_USED
            }
            KEY_ESCAPE -> return STEP_CANCEL
        }
        if not list_key(lb, key)
            return STEP_UNUSED
        list_draw(lb, style, true)
        if MOUSE and key == KEY_MOUSE and list_chosen
            return STEP_DONE
        return STEP_USED
    }

    ; puts back the screen under a list
    sub list_close(^^ListBox lb) {
        if lb.saved
            restore_rect()
        lb.saved = false
    }

    ; runs a list, starting on string number selected.
    ; Returns the number of the chosen string, or 255.
    sub list_run(^^ListBox lb, ^^Style style, ubyte selected) -> ubyte {
        lb.selected = selected
        if not list_open(lb, style, true)
            return 255
        ubyte step
        do {
            step = list_step(lb, style, getkey())
        } until step >= STEP_DONE
        list_close(lb)
        if step == STEP_CANCEL
            return 255
        return lb.selected
    }
}
