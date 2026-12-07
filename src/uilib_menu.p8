; uilib menus: a menu bar with pull-down menus, and pop-up menus.
;
; The menus are modal: menubar_run() and menu_popup() wait for keys until
; an item is chosen or the menu is closed, put back the screen under the
; menus, and return the item's command (0 when nothing was chosen).
;
; Keys: up and down move, Return chooses, STOP/ESC closes, and an item's
; hotkey (the character after '&' in its label) chooses it at once.  On
; the menu bar, left and right move to the next menu.
uilib {
%option merge

    const ubyte MENU_DISABLED = 1

    ; an item of a menu.  An item without a label (NULL) is a separator line.
    struct MenuItem {
        str label       ; e.g. "&Build": the character after '&' is the hotkey
        ubyte command   ; what the menu returns when the item is chosen; not 0
        ubyte flags     ; MENU_DISABLED
    }

    ; a menu: a pull-down of the menu bar, or a pop-up
    struct Menu {
        str title       ; e.g. "&File": its name on the menu bar
        ^^MenuItem items
        ubyte count
        ubyte col       ; menubar_draw() sets the column of its title
    }

    ; how menus look
    struct MenuStyle {
        ^^Theme theme       ; NULL for theme_default
        ubyte color
        ubyte hot_color     ; the colour of the hotkey characters
        ubyte disabled_color
        ^^Shadow shadow     ; NULL for none
    }

    struct MenuBar {
        ^^Menu menus
        ubyte count
        ubyte row
        ^^MenuStyle style
    }

    ; the window that frames the open menu, and a pop-up's title
    Window menu_window
    Title menu_title = [NULL, SPACE, Justify::center, Alignment::topline, 0]

    ; draws the menu bar: a reversed row with the menus' titles
    sub menubar_draw(^^MenuBar bar) {
        ^^MenuStyle style = bar.style
        fill(0, bar.row, screen_width, SPACE, style.color, true)
        ubyte col = 1
        ^^Menu m = bar.menus
        repeat bar.count {
            m.col = col
            menubar_title(bar, m, false)
            col += label_length(m.title) + 2
            m++
        }
    }

    ; runs the menu bar, starting with menu number first open.
    ; Returns the command of the item that was chosen, or 0.
    sub menubar_run(^^MenuBar bar, ubyte first) -> ubyte {
        ubyte current = first
        ubyte command
        ubyte key
        if current >= bar.count
            current = 0
        menubar_draw(bar)
        repeat {
            ^^Menu m = bar.menus + current
            menubar_title(bar, m, true)
            command, key = menu_run(m, bar.style, m.col, bar.row + 1, true)
            menubar_title(bar, m, false)
            when key {
                KEY_LEFT -> {
                    if current == 0
                        current = bar.count
                    current--
                }
                KEY_RIGHT -> {
                    current++
                    if current >= bar.count
                        current = 0
                }
                else -> return command
            }
        }
    }

    ; the number of the menu whose title has this hotkey, or 255
    sub menubar_find(^^MenuBar bar, ubyte key) -> ubyte {
        ubyte hotkey = fold_case(key)
        ubyte i
        for i in 0 to bar.count - 1 {
            ^^Menu m = bar.menus + i
            if label_hotkey(m.title) == hotkey
                return i
        }
        return 255
    }

    ; runs a pop-up menu with its upper left corner at col, row (moved left
    ; if it would not fit).  Returns the command of the chosen item, or 0.
    sub menu_popup(^^Menu m, ^^MenuStyle style, ubyte col, ubyte row) -> ubyte {
        ubyte command
        ubyte key
        command, key = menu_run(m, style, col, row, false)
        return command
    }

    ; the width of a menu's window: its longest label, a space on each side
    ; and the frame
    sub menu_width(^^Menu m) -> ubyte {
        ubyte width = 0
        ^^MenuItem item = m.items
        repeat m.count {
            if item.label != NULL
                width = max(width, label_length(item.label))
            item++
        }
        return width + 4
    }

    sub menu_item_selectable(^^MenuItem item) -> bool {
        return item.label != NULL and (item.flags & MENU_DISABLED) == 0
    }

    ; the next (or previous) item that can be chosen after item number
    ; current, going round; 255 if there is none.  From 255, the first.
    sub menu_next(^^Menu m, ubyte current, bool forward) -> ubyte {
        ubyte i = current
        repeat m.count {
            if forward {
                i++
                if i >= m.count
                    i = 0
            } else {
                if i == 0 or i >= m.count
                    i = m.count
                i--
            }
            if menu_item_selectable(m.items + i)
                return i
        }
        return 255
    }

    ; draws one row of a menu's window: an item, or a separator line
    sub menu_draw_item(^^Menu m, ^^MenuStyle style, ubyte index, bool selected) {
        ^^MenuItem item = m.items + index
        ubyte col = menu_window.start_col
        ubyte row = menu_window.start_row + 1 + index
        ubyte width = menu_window.width
        ubyte color = style.color
        ubyte hot_color = style.hot_color
        if item.label == NULL {
            ^^Theme t = menu_window.theme
            put(col, row, t.mr, color)
            fill(col + 1, row, width - 2, t.tl, color, false)
            put(col + width - 1, row, t.ml, color)
            return
        }
        if item.flags & MENU_DISABLED != 0 {
            color = style.disabled_color
            hot_color = color
        }
        put_rev(col + 1, row, SPACE, color, selected)
        ubyte end = draw_label(col + 2, row, item.label, color, hot_color, selected)
        fill(end, row, col + width - 1 - end, SPACE, color, selected)
    }

    ; draws a menu at col, row and handles its keys until it closes.
    ; Returns the command (0 for none) and the key that closed the menu:
    ; KEY_ENTER when an item was chosen, KEY_ESCAPE, or with bar_keys
    ; KEY_LEFT or KEY_RIGHT.
    sub menu_run(^^Menu m, ^^MenuStyle style, ubyte col, ubyte row, bool bar_keys) -> ubyte, ubyte {
        ubyte width = menu_width(m)
        ubyte height = m.count + 2
        ubyte key
        ubyte command = 0
        ubyte i

        ; a pop-up shows its title in the frame
        menu_window.title = NULL
        if not bar_keys and m.title != NULL {
            menu_title.text = m.title
            menu_title.color = style.color
            menu_window.title = &&menu_title
            width = max(width, label_length(m.title) + 6)
        }

        if width < screen_width
            col = min(col, screen_width - width)
        else
            col = 0

        menu_window.theme = style.theme
        if menu_window.theme == NULL
            menu_window.theme = theme_default
        menu_window.color = style.color
        menu_window.shadow = style.shadow
        menu_window.start_col = col
        menu_window.start_row = row
        menu_window.width = width
        menu_window.height = height

        ; the shadow takes one more column and row
        bool saved = save_rect(col, row, width + 1, height + 1)
        window(&&menu_window)

        ubyte selected = menu_next(m, 255, true)
        for i in 0 to m.count - 1 {
            menu_draw_item(m, style, i, i == selected)
        }

        repeat {
            key = getkey()
            ubyte previous = selected
            when key {
                KEY_UP -> selected = menu_next(m, selected, false)
                KEY_DOWN -> selected = menu_next(m, selected, true)
                KEY_HOME -> selected = menu_next(m, 255, true)
                KEY_ENTER -> {
                    if selected != 255 {
                        command = m.items[selected].command
                        break
                    }
                }
                KEY_ESCAPE -> break
                KEY_LEFT, KEY_RIGHT -> {
                    if bar_keys
                        break
                }
                else -> {
                    ; a hotkey chooses its item
                    ubyte hotkey = fold_case(key)
                    for i in 0 to m.count - 1 {
                        if menu_item_selectable(m.items + i) and label_hotkey(m.items[i].label) == hotkey {
                            command = m.items[i].command
                            key = KEY_ENTER
                            break
                        }
                    }
                    if command != 0
                        break
                }
            }
            if selected != previous {
                if previous != 255
                    menu_draw_item(m, style, previous, false)
                if selected != 255
                    menu_draw_item(m, style, selected, true)
            }
        }

        if saved
            restore_rect()
        return command, key
    }

    ; draws a menu's title on the menu bar: reversed like the bar, or
    ; normal when its menu is open
    sub menubar_title(^^MenuBar bar, ^^Menu m, bool open) {
        ^^MenuStyle style = bar.style
        bool rev = not open
        put_rev(m.col, bar.row, SPACE, style.color, rev)
        ubyte end = draw_label(m.col + 1, bar.row, m.title, style.color, style.hot_color, rev)
        put_rev(end, bar.row, SPACE, style.color, rev)
    }
}
