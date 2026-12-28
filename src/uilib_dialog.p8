; uilib dialogs: a window with controls (labels, input fields, check
; boxes, radio buttons, lists and buttons), and message boxes.
;
; dialog_run() is modal: it returns the value of the button that was
; pressed.  STOP/ESC, or a button whose value is 0, cancels the dialog:
; it returns 0, and the controls get back the values they had before.
;
; Keys: Tab (CTRL-I on the C64) and shift-Tab move to the next and the
; previous control, as do the cursor keys that the control does not use
; (up and down in a field; left and right on a check box, radio button or
; button; up and down at the ends of a list or of radio buttons).  Up and
; down move over a radio button's options without choosing one: Space
; chooses the one that has the focus.  Return
; presses the button that has the focus, or the first button.  Space
; toggles a check box or presses a button.  A hotkey moves to its control
; (a label's hotkey to the control after the label), toggles a check box,
; chooses a radio button or presses a button.  While an input field or a
; list has the focus the bare letters are for the control; the hotkey
; with C= (or CTRL) works there too.  With the mouse (uilib.MOUSE) a
; click on a control gives it the focus and does what Space or its hotkey
; would: dialog_click().
uilib {
%option merge

    enum ControlKind {
        label,      ; label: a text with a hotkey for the control after it
        text,       ; label: a text without a hotkey, up to its 0 or a '\n'
        input,      ; data: the text to edit, size: its bytes with the 0,
                    ; width: the columns it shows
        check,      ; label: its text; value: 0 or 1
        radio,      ; label: the options, "&One|&Two", one on each row;
                    ; value: the number of the chosen one
        list,       ; label: the title in its frame; data: the strings'
                    ; addresses (a uword array with @nosplit), size: their
                    ; count; width and height with the frame; value: the
                    ; number of the chosen string
        button,     ; label: its text; value: what dialog_run() returns
    }

    ; a control of a dialog, at col, row from the dialog's upper left corner
    struct Control {
        ubyte kind      ; ControlKind
        str label
        ubyte col
        ubyte row
        ubyte width
        ubyte height
        ^^ubyte data
        ubyte size
        ubyte value
    }

    struct Dialog {
        str title       ; NULL for none
        ^^Control controls
        ubyte count
        ubyte col       ; the window, with its frame
        ubyte row
        ubyte width
        ubyte height
        ubyte focus     ; the control that has the focus first and, when the
                        ; dialog closes, last
    }

    ; a field or list of the dialog, as the input and list routines see it
    InputField dialog_field
    ListBox dialog_list
    ; the controls' values, for when the dialog is cancelled
    const uword DIALOG_UNDO_SIZE = uilib_features.DIALOG_UNDO_SIZE
    ^^ubyte dialog_undo_buffer = if uilib_features.DIALOG_UNDO_AT != 0 uilib_features.DIALOG_UNDO_AT else memory("uilib_dialog_undo", if uilib_features.DIALOG_UNDO_AT != 0 1 else DIALOG_UNDO_SIZE, 1)

    ; runs a dialog.  Returns the value of the button that was pressed, or
    ; 0 when it was cancelled.
    ; an input field of the dialog that a list's chosen string is copied
    ; into while the dialog runs (NULL: none), as the file name in
    ; file_save().  Set before dialog_run(), and back to NULL after it.
    ^^Control dialog_follow = NULL
    ubyte dialog_follow_index       ; its number in the dialog
    ubyte dialog_option             ; the option of a radio button control that has the focus
    bool dialog_followed = false

    sub dialog_run(^^Dialog d, ^^Style style) -> ubyte {
        ubyte result = 0
        ubyte i

        bool saved = widget_open(style, d.title, (d as ^^ubyte) + offsetof(Dialog.col), true)
        dialog_undo(d, false)

        ubyte focus = d.focus
        if focus >= d.count or not control_focusable(control_at(d, focus))
            focus = dialog_next(d, 255, true)
        if d.count != 0 {
            for i in 0 to d.count - 1 {
                control_draw(d, style, i, false)
            }
        }
        if focus != 255
            control_focus(d, style, focus, 0)

        repeat {
            ubyte key = getkey()
            if key == KEY_ESCAPE
                break
            if focus == 255
                continue
            ^^Control c = control_at(d, focus)
            ubyte next = focus
            ubyte press = 255
            when key {
                KEY_TAB -> next = dialog_next(d, focus, true)
                KEY_BACKTAB -> next = dialog_next(d, focus, false)
                KEY_ENTER -> {
                    if c.kind == ControlKind::button
                        press = focus
                    else
                        press = dialog_default(d)
                }
                else -> {
                    if MOUSE and key == KEY_MOUSE
                        next, press = dialog_click(d, focus)
                    else if not control_key(d, focus, key) {
                        when key {
                            KEY_DOWN, KEY_RIGHT -> next = dialog_next(d, focus, true)
                            KEY_UP, KEY_LEFT -> next = dialog_next(d, focus, false)
                            ' ' -> {
                                if c.kind == ControlKind::button
                                    press = focus
                            }
                            else -> next, press = dialog_hotkey(d, key)
                        }
                    }
                }
            }
            if press != 255 {
                result = control_at(d, press).value
                break
            }
            if dialog_followed {
                dialog_followed = false
                control_draw(d, style, dialog_follow_index, false)
            }
            if next != 255 and next != focus {
                control_draw(d, style, focus, false)
                focus = next
                control_focus(d, style, focus, key)
                ; (a click in a field that gets the focus: its cursor goes there)
                if MOUSE and key == KEY_MOUSE and control_at(d, focus).kind == ControlKind::input and control_key(d, focus, key)
                    control_draw(d, style, focus, true)
            } else
                control_draw(d, style, focus, true)
        }

        if focus != 255 {
            d.focus = focus
            control_draw(d, style, focus, false)
        }
        if result == 0
            dialog_undo(d, true)
        if saved
            restore_rect()
        return result
    }

    ; control number index of a dialog
    sub control_at(^^Dialog d, ubyte index) -> ^^Control {
        return d.controls + index
    }

    sub control_focusable(^^Control c) -> bool {
        return c.kind != ControlKind::label and c.kind != ControlKind::text
    }

    ; the next (or previous) control that can have the focus after control
    ; number current, going round; 255 if there is none.  From 255, the first.
    sub dialog_next(^^Dialog d, ubyte current, bool forward) -> ubyte {
        ubyte i = current
        repeat d.count {
            if forward {
                i++
                if i >= d.count
                    i = 0
            } else {
                if i == 0 or i >= d.count
                    i = d.count
                i--
            }
            if control_focusable(control_at(d, i))
                return i
        }
        return 255
    }

    ; the first button, which Return presses; 255 if there is none
    sub dialog_default(^^Dialog d) -> ubyte {
        ubyte i
        if d.count != 0 {
            for i in 0 to d.count - 1 {
                if control_at(d, i).kind == ControlKind::button
                    return i
            }
        }
        return 255
    }

    ; the control that a hotkey moves the focus to, and the button that it
    ; presses; 255 for none.  It toggles a check box and chooses a radio
    ; button itself.
    sub dialog_hotkey(^^Dialog d, ubyte key) -> ubyte, ubyte {
        if not (is_printable(key) or is_command_key()) or d.count == 0
            return 255, 255
        ubyte hotkey = fold_case(key)
        ubyte i
        for i in 0 to d.count - 1 {
            ^^Control c = control_at(d, i)
            if c.kind == ControlKind::radio {
                ubyte option = 0
                uword label = c.label
                while label != NULL {
                    if label_hotkey(label) == hotkey {
                        c.value = option
                        dialog_option = option
                        return i, 255
                    }
                    label = label_next(label)
                    option++
                }
            } else if c.kind != ControlKind::text and c.label != NULL and label_hotkey(c.label) == hotkey {
                when c.kind {
                    ControlKind::label -> return dialog_next(d, i, true), 255
                    ControlKind::check -> c.value ^= 1
                    ControlKind::button -> return i, i
                }
                return i, 255
            }
        }
        return 255, 255
    }

    ; a click (uilib.MOUSE): the control clicked gets the focus, and the
    ; button clicked is pressed (the numbers of both, or 255).  A check box
    ; toggles, a radio button is chosen, a label gives the focus to the
    ; control after it, and a click on a list's selected string presses
    ; the first button, as Return does.
    sub dialog_click(^^Dialog d, ubyte focus) -> ubyte, ubyte {
        ubyte i
        for i in 0 to d.count - 1 {
            ^^Control c = control_at(d, i)
            ubyte kind = c.kind
            ubyte row = d.row + c.row
            ; an input field's and a list's width; a label's text; a check
            ; box's or a button's text and four more; a radio button's
            ; to the frame
            ubyte width = c.width
            ubyte height = 1
            if kind == ControlKind::list
                height = c.height
            else if kind == ControlKind::radio {
                width = d.width - c.col - 1
                height = radio_count(c)
            } else if kind != ControlKind::input {
                width = label_length(c.label)
                if kind != ControlKind::label
                    width += 4
            }
            if kind != ControlKind::text and mouse_in(d.col + c.col, row, width, height) {
                if kind == ControlKind::label
                    return dialog_next(d, i, true), 255
                if kind == ControlKind::button
                    return i, i
                if kind == ControlKind::check
                    c.value ^= 1
                else if kind == ControlKind::radio {
                    c.value = mouse_row - row
                    dialog_option = c.value
                }
                else if kind == ControlKind::list and control_key(d, i, KEY_MOUSE) and list_chosen and i == focus
                    return i, dialog_default(d)
                else if kind == ControlKind::input and i == focus
                    void control_key(d, i, KEY_MOUSE)
                return i, 255
            }
        }
        return 255, 255
    }

    ; the number of options of a radio button control
    sub radio_count(^^Control c) -> ubyte {
        ubyte count = 0
        uword label = c.label
        while label != NULL {
            count++
            label = label_next(label)
        }
        return count
    }

    ; the dialog's field for an input control
    sub control_field(^^Dialog d, ^^Control c, ^^Style style) {
        dialog_field.text = c.data
        dialog_field.size = c.size
        dialog_field.col = d.col + c.col
        dialog_field.row = d.row + c.row
        dialog_field.width = c.width
        dialog_field.color = style.color
    }

    ; the dialog's list for a list control
    sub control_list(^^Dialog d, ^^Control c) {
        dialog_list.items = c.data as ^^uword
        dialog_list.count = c.size
        dialog_list.title = c.label
        dialog_list.col = d.col + c.col
        dialog_list.row = d.row + c.row
        dialog_list.width = c.width
        dialog_list.height = c.height
        dialog_list.selected = c.value
    }

    ; gives the focus to a control and draws it.  key: the one that moved
    ; the focus there.  A radio button's option with the focus is the first
    ; one from above, the last from below, else the chosen one.
    sub control_focus(^^Dialog d, ^^Style style, ubyte index, ubyte key) {
        ^^Control c = control_at(d, index)
        if c.kind == ControlKind::input {
            control_field(d, c, style)
            input_start(&&dialog_field)
        } else if c.kind == ControlKind::radio {
            dialog_option = c.value
            when key {
                KEY_TAB, KEY_DOWN, KEY_RIGHT -> dialog_option = 0
                KEY_BACKTAB, KEY_UP, KEY_LEFT -> dialog_option = radio_count(c) - 1
            }
        }
        control_draw(d, style, index, true)
    }

    ; handles a key for the control that has the focus.  Returns false for a
    ; key that the control does not use.
    sub control_key(^^Dialog d, ubyte index, ubyte key) -> bool {
        ^^Control c = control_at(d, index)
        when c.kind {
            ControlKind::input -> return input_key(&&dialog_field, key)
            ControlKind::check -> {
                if key == ' ' {
                    c.value ^= 1
                    return true
                }
            }
            ControlKind::radio -> {
                ; up and down move the focus over the options, Space chooses
                when key {
                    KEY_UP -> {
                        if dialog_option != 0 {
                            dialog_option--
                            return true
                        }
                    }
                    KEY_DOWN -> {
                        if dialog_option + 1 < radio_count(c) {
                            dialog_option++
                            return true
                        }
                    }
                    ' ' -> {
                        c.value = dialog_option
                        return true
                    }
                }
            }
            ControlKind::list -> {
                control_list(d, c)
                bool handled = list_key(&&dialog_list, key)
                ubyte old = c.value
                c.value = dialog_list.selected
                if c.value != old and dialog_follow != NULL and c.size != 0 {
                    ; the input field dialog_follow gets the chosen string
                    ^^uword items = c.data as ^^uword
                    if XMEM and items == list_far_items
                        void strings.ncopy(list_far(c.value), dialog_follow.data, dialog_follow.size - 1)
                    else
                        void strings.ncopy(items[c.value], dialog_follow.data, dialog_follow.size - 1)
                    dialog_followed = true
                }
                return handled
            }
        }
        return false
    }

    ; draws a control
    sub control_draw(^^Dialog d, ^^Style style, ubyte index, bool focused) {
        ^^Control c = control_at(d, index)
        ubyte col = d.col + c.col
        ubyte row = d.row + c.row
        ubyte color = style.color
        ubyte hot_color = style.hot_color
        pen_at(col, row)
        pen_style(color, false)
        when c.kind {
            ControlKind::label -> out_label(c.label, hot_color)
            ControlKind::text -> {
                ^^ubyte text = c.label
                ubyte i = 0
                ; up to the right side of the window, with a space before it
                ubyte last = d.col + d.width - 2
                while text[i] != 0 and text[i] != '\n' and pen_col < last {
                    out_char(text[i])
                    i++
                }
            }
            ControlKind::input -> {
                control_field(d, c, style)
                ubyte cursor = 255
                if focused
                    cursor = input_cursor
                input_draw(&&dialog_field, cursor, true)
            }
            ControlKind::check -> {
                pen_style(color, focused)
                out_mark(offsetof(Marks.check_off), c.value != 0)
                out_label(c.label, hot_color)
            }
            ControlKind::radio -> {
                ubyte option = 0
                uword label = c.label
                while label != NULL {
                    bool chosen = option == c.value
                    pen_at(col, row)
                    pen_style(color, focused and option == dialog_option)
                    out_mark(offsetof(Marks.radio_off), chosen)
                    out_label(label, hot_color)
                    label = label_next(label)
                    option++
                    row++
                }
            }
            ControlKind::list -> {
                control_list(d, c)
                ; (a message box over the dialog used the window too)
                widget_window.theme = style.theme
                widget_window.color = style.color
                widget_window.start_col = col
                widget_window.start_row = row
                widget_window.width = c.width
                widget_window.height = c.height
                window_outline(&&widget_window)
                if c.label != NULL {
                    pen_at(col + 2, row)
                    out_label(c.label, hot_color)
                }
                list_draw(&&dialog_list, style, focused)
            }
            ControlKind::button -> {
                pen_style(color, focused)
                out_char('[')
                out(SPACE)
                out_label(c.label, hot_color)
                out(SPACE)
                out_char(']')
            }
        }
    }

    ; draws the mark of a check box or a radio button and a space: the
    ; font's (mark: offsetof(Marks.check_off) or offsetof(Marks.radio_off),
    ; and the one after it when on), or "[x]" and "(*)" without marks
    sub out_mark(ubyte mark, bool on) {
        if marks != NULL {
            if on
                mark++
            out((marks as ^^ubyte)[mark])
        } else {
            ubyte open = '['
            ubyte dot = 'x'
            ubyte close = ']'
            if mark == offsetof(Marks.radio_off) {
                open = '('
                dot = '*'
                close = ')'
            }
            if not on
                dot = ' '
            out_char(open)
            out_char(dot)
            out_char(close)
        }
        out(SPACE)
    }

    ; the columns a button takes: its label in "[ ]"
    sub button_width(str label) -> ubyte {
        return label_length(label) + 4
    }

    ; keeps (or with restore, puts back) the values of the controls, and
    ; the texts of the input fields, as far as they fit in the buffer
    sub dialog_undo(^^Dialog d, bool restore) {
        ^^ubyte p = dialog_undo_buffer
        uword room = DIALOG_UNDO_SIZE
        ^^Control c = d.controls
        ubyte i
        repeat d.count {
            when c.kind {
                ControlKind::check, ControlKind::radio, ControlKind::list -> {
                    if room == 0
                        return
                    if restore
                        c.value = p^^
                    else
                        p^^ = c.value
                    p++
                    room--
                }
                ControlKind::input -> {
                    if room < c.size
                        return
                    ^^ubyte text = c.data
                    if c.size != 0 {
                        for i in 0 to c.size - 1 {
                            if restore
                                text[i] = p[i]
                            else
                                p[i] = text[i]
                        }
                    }
                    p += c.size
                    room -= c.size
                }
            }
            c++
        }
    }

    ; ---- message boxes ----

    const ubyte MSG_LINES = 8
    const ubyte MSG_BUTTONS = 4
    Control[MSG_LINES + MSG_BUTTONS] msg_controls
    Dialog msg_dialog

    ; shows a message in a window in the middle of the screen, with a row of
    ; buttons under it, and waits for a button.  text: at most MSG_LINES
    ; lines, separated by '\n'; buttons: at most MSG_BUTTONS labels,
    ; separated by '|', e.g. "&Yes|&No".  Returns the number of the button
    ; that was pressed (0 for the first), or 255 for STOP/ESC.
    ; ---- prompts ----

    str prompt_text = "?" * 48

    ; "replace name?": true for Yes
    sub ask_replace(str name, ^^Style style) -> bool {
        void strings.copy("Replace\n", prompt_text)
        void strings.append(prompt_text, name)
        void strings.append(prompt_text, "?")
        return msg_box("Replace", prompt_text, "&Yes|&No", style) == 0
    }

    const ubyte ANSWER_SAVE = 0
    const ubyte ANSWER_DISCARD = 1
    const ubyte ANSWER_CANCEL = 2

    ; "save the changes to name?" before they would be lost (name NULL for
    ; none): ANSWER_SAVE, ANSWER_DISCARD or ANSWER_CANCEL (also STOP).  A
    ; screen narrower than 35 columns has Yes and No, and STOP to cancel.
    sub ask_save_changes(str name, ^^Style style) -> ubyte {
        void strings.copy("Save the changes", prompt_text)
        if name != NULL {
            void strings.append(prompt_text, "\nto ")
            void strings.append(prompt_text, name)
        }
        void strings.append(prompt_text, "?")
        ubyte answer
        if screen_width >= 35
            answer = msg_box("Save", prompt_text, "&Save|&Discard|&Cancel", style)
        else {
            void strings.append(prompt_text, "\n(stop: cancel)")
            answer = msg_box("Save", prompt_text, "&Yes|&No", style)
        }
        if answer > ANSWER_CANCEL
            return ANSWER_CANCEL
        return answer
    }

    sub msg_box(str title, str text, str buttons, ^^Style style) -> ubyte {
        ^^Control c = &&msg_controls[0]
        ubyte count = 0
        ubyte width = 0
        ubyte length

        ; a text control for each line
        ^^ubyte line = text
        repeat MSG_LINES {
            length = 0
            while line[length] != 0 and line[length] != '\n'
                length++
            c.kind = ControlKind::text
            c.label = line
            c.col = 2
            c.row = count + 1
            width = max(width, length)
            c++
            count++
            if line[length] == 0
                break
            line += length + 1
        }
        ubyte lines = count

        ; a button for each label, with a space between them
        ubyte row_width = 0
        ubyte value = 1
        uword label = buttons
        while label != NULL and value <= MSG_BUTTONS {
            c.kind = ControlKind::button
            c.label = label
            c.row = lines + 2
            c.value = value
            if value != 1
                row_width++
            row_width += button_width(label)
            label = label_next(label)
            c++
            count++
            value++
        }

        width = min(max(width, row_width) + 4, screen_width)
        ubyte col = 0
        if width < row_width
            col = 0
        else
            col = (width - row_width) / 2
        c = &&msg_controls[lines]
        repeat count - lines {
            c.col = col
            col += button_width(c.label) + 1
            c++
        }

        msg_dialog.title = title
        msg_dialog.controls = &&msg_controls[0]
        msg_dialog.count = count
        msg_dialog.width = width
        msg_dialog.height = lines + 4
        msg_dialog.col = (screen_width - width) / 2
        msg_dialog.row = 0
        if msg_dialog.height < screen_height
            msg_dialog.row = (screen_height - msg_dialog.height) / 2
        msg_dialog.focus = lines
        return dialog_run(&&msg_dialog, style) - 1
    }
}
