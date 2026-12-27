; uilib menus: a menu bar with pull-down menus, and pop-up menus.
;
; The menus are modal: menubar_run() and menu_popup() wait for keys until
; an item is chosen or the menu is closed, put back the screen under the
; menus, and return the item's command (0 when nothing was chosen).
;
; Keys: up and down move, Return chooses, STOP/ESC closes, and an item's
; hotkey (the character after '&' in its label) chooses it at once.  On
; the menu bar, left and right move to the next menu.  menu_close_key
; (0: none) closes a menu as STOP does: the key that opens the menu bar,
; so that it opens and closes it.
;
; A menu bar's menu opens with its hotkey and the modifiers in
; menubar_mods: C= (Alt on the X16, MEGA on the MEGA65) by default, as
; in C64 OS and on modern machines, so that a bare letter can go into
; the program's text; 0 lets the bare letter open it (a program without
; text entry, and the PET, which has no C= key).  In an open menu its
; items' hotkeys work with or without modifiers, and a menu bar
; hotkey with C= moves to that menu, or closes it when it is that menu.
;
; With the mouse (uilib.MOUSE) a click on a title of the menu bar opens
; its menu (menubar_find() gives it), and a click on an item chooses it.
; A click outside the menu closes it, and on another title moves to it.
;
; menu_set_shortcuts() gives the menus the program's key commands (unless
; uilib_features.USE_SHORTCUTS is off, as on the VIC-20): an
; item whose command has a key command shows its key at the right, e.g.
; "Open...  c=o" ("alt-o" on the X16, "mega-o" on the MEGA65, "^s" for
; CTRL-S).  The key command itself is the program's to handle
; (key_command()).
uilib {
%option merge

    const ubyte MENU_DISABLED = 1
    const ubyte MENU_CHECKED = 2    ; a mark before the label (uilib.marks)

    ; an item of a menu.  An item without a label (NULL) is a separator line.
    struct MenuItem {
        str label       ; e.g. "&Build": the character after '&' is the hotkey
        ubyte command   ; what the menu returns when the item is chosen; not 0
        ubyte flags     ; MENU_DISABLED, MENU_CHECKED
    }

    ; a menu: a pull-down of the menu bar, or a pop-up
    struct Menu {
        str title       ; e.g. "&File": its name on the menu bar
        ^^MenuItem items
        ubyte count
        ubyte col       ; menubar_draw() sets the column of its title
    }

    ; how menus, lists and dialogs look
    struct Style {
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
        ^^Style style
    }

    ; draws the menu bar: a reversed row with the menus' titles
    sub menubar_draw(^^MenuBar bar) {
        ^^Style style = bar.style
        pen_at(0, bar.row)
        pen_style(style.color, true)
        out_n(SPACE, screen_width)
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
        menubar_current = bar
        repeat {
            ^^Menu m = bar.menus + current
            menubar_title(bar, m, true)
            command, key = menu_run(m, bar.style, m.col, bar.row + 1, true)
            menubar_title(bar, m, false)
            if command == 0 and key != KEY_ESCAPE {
                ; C= and another menu's hotkey
                ubyte other = menubar_find(bar, key)
                if other != 255 {
                    current = other
                    continue
                }
            }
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
                else -> {
                    menubar_current = NULL
                    return command
                }
            }
        }
    }

    ; the menu bar shown only while it is used, for a program that has no
    ; row for it (a full screen terminal): the row under it kept, the bar
    ; drawn and run (menubar_run()), and the row put back.  Returns the
    ; command of the item that was chosen, or 0.  (When the save stack has
    ; no room for the row, the bar stays on the screen: the program draws
    ; that row again.)
    sub menubar_popup(^^MenuBar bar, ubyte first) -> ubyte {
        bool saved = save_rect(0, bar.row, screen_width, 1)
        ubyte command = menubar_run(bar, first)
        if saved
            restore_rect()
        return command
    }

    ; the modifiers that open a menu of the bar with its hotkey
    ubyte menubar_mods = MENU_MODS
    ; a key that closes a menu as STOP does (0: none), such as the key
    ; with which the program opens the menu bar
    ubyte menu_close_key = 0
    ^^MenuBar menubar_current       ; the bar of menubar_run(), or NULL

    ; the number of the menu whose title has this hotkey, or 255: for the
    ; key that getkey() returned last, with the modifiers of menubar_mods
    ; (shift does not count)
    sub menubar_find(^^MenuBar bar, ubyte key) -> ubyte {
        ubyte i
        ^^Menu m
        if MOUSE and key == KEY_MOUSE {
            ; the title that was clicked
            if mouse_row == bar.row {
                for i in 0 to bar.count - 1 {
                    m = bar.menus + i
                    if mouse_in(m.col, bar.row, label_length(m.title) + 2, 1)
                        return i
                }
            }
            return 255
        }
        if key_mods & MOD_COMMAND != menubar_mods
            return 255
        ubyte hotkey = fold_case(key)
        for i in 0 to bar.count - 1 {
            m = bar.menus + i
            if label_hotkey(m.title) == hotkey
                return i
        }
        return 255
    }

    ; runs a pop-up menu with its upper left corner at col, row (moved left
    ; if it would not fit).  Returns the command of the chosen item, or 0.
    sub menu_popup(^^Menu m, ^^Style style, ubyte col, ubyte row) -> ubyte {
        ubyte command
        ubyte key
        command, key = menu_run(m, style, col, row, false)
        return command
    }

    ; the width of a menu's window: its longest label, a space on each side
    ; and the frame
    sub menu_width(^^Menu m) -> ubyte {
        ubyte width = 0
        ubyte keys = 0          ; the widest shortcut
        ^^MenuItem item = m.items
        repeat m.count {
            if item.label != NULL {
                width = max(width, label_length(item.label))
                if uilib_features.USE_SHORTCUTS
                    keys = max(keys, shortcut_text(item.command))
            }
            item++
        }
        if keys != 0
            width += keys + 2
        return width + 4
    }

    ; ---- the key commands that the menus show ----

    ^^KeyCommand menu_shortcuts = NULL
    ubyte menu_shortcut_count = 0
    str shortcut = "?" * 15     ; shortcut_text() writes the text here

    ; the key commands whose keys the menus show beside the items with
    ; the same command; NULL for none
    sub menu_set_shortcuts(^^KeyCommand commands, ubyte count) {
        menu_shortcuts = commands
        menu_shortcut_count = count
        if commands == NULL
            menu_shortcut_count = 0
    }

    ; writes the key of a command's first key command into shortcut, as
    ; "^c=sh-x" for CTRL, C= and shift with x; returns its length, 0 when
    ; the command has none (or its key has no name)
    sub shortcut_text(ubyte command) -> ubyte {
        if command == 0
            return 0
        ^^KeyCommand kc = menu_shortcuts
        repeat menu_shortcut_count {
            if kc.command == command {
                shortcut[0] = 0
                if kc.mods & MOD_CTRL != 0
                    void strings.append(shortcut, "^")
                if kc.mods & MOD_CBM != 0
                    void strings.append(shortcut, MOD_CBM_LABEL)
                if kc.mods & MOD_SHIFT != 0
                    void strings.append(shortcut, "sh-")
                ubyte n = strings.length(shortcut)
                if kc.key >= KEY_F1 and kc.key <= KEY_F8 {
                    ubyte i
                    for i in 0 to 7 {
                        if fkeys[i] == kc.key {
                            shortcut[n] = 'f'
                            shortcut[n + 1] = '1' + i
                            shortcut[n + 2] = 0
                            return n + 2
                        }
                    }
                }
                if (kc.key & $60) == 0 or kc.key == $7f
                    return 0            ; a control key: no name for it
                shortcut[n] = fold_case(kc.key)
                shortcut[n + 1] = 0
                return n + 1
            }
            kc++
        }
        return 0
    }

    ubyte[8] fkeys = [KEY_F1, KEY_F2, KEY_F3, KEY_F4, KEY_F5, KEY_F6, KEY_F7, KEY_F8]

    sub menu_item_selectable(^^MenuItem item) -> bool {
        return item.label != NULL and (item.flags & MENU_DISABLED) == 0
    }

    ; item number index of a menu
    sub menu_item(^^Menu m, ubyte index) -> ^^MenuItem {
        return m.items + index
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
            if menu_item_selectable(menu_item(m, i))
                return i
        }
        return 255
    }

    ; draws one row of a menu's window (widget_window): an item, or a
    ; separator line
    sub menu_draw_item(^^Menu m, ^^Style style, ubyte index, bool selected) {
        ^^MenuItem item = menu_item(m, index)
        ubyte col = widget_window.start_col
        ubyte row = widget_window.start_row + 1 + index
        ubyte width = widget_window.width
        ubyte color = style.color
        ubyte hot_color = style.hot_color
        if item.label == NULL {
            ^^Theme t = widget_window.theme
            pen_at(col, row)
            pen_style(color, false)
            out(t.mr)
            out_n(t.tl, width - 2)
            out(t.ml)
            return
        }
        if (item.flags & MENU_DISABLED) != 0 {
            color = style.disabled_color
            hot_color = color
        }
        ; a checked item's mark, in the column before its label
        ubyte mark = SPACE
        if (item.flags & MENU_CHECKED) != 0 {
            if marks != NULL
                mark = marks.checked
            else
                mark = screen_char('*')
        }
        pen_at(col + 1, row)
        pen_style(color, selected)
        out(mark)
        out_label(item.label, hot_color)
        out_n(SPACE, col + width - 1 - pen_col)
        ; its shortcut, at the right
        if uilib_features.USE_SHORTCUTS {
            ubyte keys = shortcut_text(item.command)
            if keys != 0 {
                pen_col = col + width - 2 - keys
                out_text(shortcut, keys)
            }
        }
    }

    ; draws a menu at col, row and handles its keys until it closes.
    ; Returns the command (0 for none) and the key that closed the menu:
    ; KEY_ENTER when an item was chosen, KEY_ESCAPE, or with bar_keys
    ; KEY_LEFT or KEY_RIGHT.
    sub menu_run(^^Menu m, ^^Style style, ubyte col, ubyte row, bool bar_keys) -> ubyte, ubyte {
        ubyte width = menu_width(m)
        ubyte height = m.count + 2
        ubyte key
        ubyte command = 0
        ubyte i

        ; a pop-up shows its title in the frame
        uword title = NULL
        if not bar_keys and m.title != NULL {
            title = m.title
            width = max(width, label_length(title) + 6)
        }

        if width < screen_width
            col = min(col, screen_width - width)
        else
            col = 0

        widget_window.start_col = col
        widget_window.start_row = row
        widget_window.width = width
        widget_window.height = height
        bool saved = widget_window_open(style, title, true)

        ubyte selected = menu_next(m, 255, true)
        for i in 0 to m.count - 1 {
            menu_draw_item(m, style, i, i == selected)
        }

        repeat {
            key = getkey()
            if key == menu_close_key and key != 0 {
                key = KEY_ESCAPE
                break
            }
            ubyte previous = selected
            when key {
                KEY_UP -> selected = menu_next(m, selected, false)
                KEY_DOWN -> selected = menu_next(m, selected, true)
                KEY_HOME -> selected = menu_next(m, 255, true)
                KEY_END -> {
                    if PC_KEYS
                        selected = menu_next(m, 255, false)
                }
                KEY_ENTER -> {
                    if selected != 255 {
                        command = menu_item(m, selected).command
                        break
                    }
                }
                KEY_ESCAPE -> break
                KEY_LEFT, KEY_RIGHT -> {
                    if bar_keys
                        break
                }
                else -> {
                    if MOUSE and key == KEY_MOUSE {
                        ; a click on an item chooses it; on another title
                        ; of the menu bar it moves to that menu, and
                        ; anywhere else it closes the menu
                        if mouse_in(col + 1, row + 1, width - 2, m.count) {
                            ^^MenuItem clicked = menu_item(m, mouse_row - row - 1)
                            if menu_item_selectable(clicked) {
                                command = clicked.command
                                key = KEY_ENTER
                                break
                            }
                            continue
                        }
                        ubyte on_title = 255
                        if bar_keys and menubar_current != NULL
                            on_title = menubar_find(menubar_current, key)
                        if on_title == 255 or menubar_current.menus + on_title == m
                            key = KEY_ESCAPE
                        break
                    }
                    ; with C=, a menu bar hotkey moves to its menu, and
                    ; this menu's own closes it
                    if bar_keys and is_command_key() and menubar_current != NULL {
                        ubyte other = menubar_find(menubar_current, key)
                        if other != 255 {
                            if menubar_current.menus + other == m
                                key = KEY_ESCAPE
                            break
                        }
                    }
                    ; a hotkey chooses its item
                    ubyte hotkey = fold_case(key)
                    for i in 0 to m.count - 1 {
                        ^^MenuItem item = menu_item(m, i)
                        if menu_item_selectable(item) and label_hotkey(item.label) == hotkey {
                            command = item.command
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
        ^^Style style = bar.style
        pen_at(m.col, bar.row)
        pen_style(style.color, not open)
        out(SPACE)
        out_label(m.title, style.hot_color)
        out(SPACE)
    }
}
