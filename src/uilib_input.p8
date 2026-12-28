; uilib input fields: one line of text to edit.
;
; input_run() is modal: it edits the text until Return (it returns true) or
; STOP/ESC (it puts the text back as it was and returns false).
; Keys: left and right move the cursor, Home goes to the start, DEL deletes
; the character left of the cursor, and a character is inserted at the
; cursor.  A text longer than the field scrolls.
;
; The edit keys, as in C64 OS (edit_keys, which a program may change):
; C=-A selects the whole text, C=-C copies the selection (or the whole
; text) to the clipboard, C=-X cuts it (copies it and deletes it), C=-V puts
; the clipboard in place of the selection or at the cursor, as much of it as
; fits, and C=-Z puts the text back as it was when the field was started;
; C=-Z again brings the changes back.  Shift with left and right selects
; where the machine has four cursor keys (SHIFT_SELECTS: not on the C64,
; VIC-20 and PET, whose two cursor keys use shift for left; a keyboard
; scanner will tell left shift from right).  A character or DEL replaces
; the selection, and left or right ends it at its start or end.  uilib_features.USE_CLIPBOARD off leaves all of this out.
; With the mouse (uilib.MOUSE) a click puts the cursor where it is, and a
; drag, or a click with shift, selects.
;
; A field that stays on the screen (the comment at STEP_USED in uilib.p8):
; input_start() and input_draw(f, input_cursor, false) when it gets the
; focus, input_step() for each of its keys, and input_draw(f, 255, false)
; when it loses the focus.  A dialog edits a field one key at a time with
; input_key() and input_draw().  Only one field is edited at a time: the
; cursor, the selection and the text for C=-Z are kept here, not in the
; field, and input_start() starts them again.
uilib {
%option merge

    ; a one-line text field
    struct InputField {
        ^^ubyte text    ; zero-terminated, in the program's encoding
        ubyte size      ; the bytes of text, with its 0: the longest text is size-1
        ubyte col
        ubyte row
        ubyte width     ; the columns it takes on the screen
        ubyte color
    }

    ; the text as it was when the field was started, for STOP and C=-Z.
    ; After C=-Z (input_undone) it is the other way round: the field has
    ; the text as it was, and this has the changes.  Its size is
    ; uilib_features.INPUT_UNDO_SIZE: a field of more bytes has no undo
    ; (input_kept is false).
    const uword INPUT_UNDO_SIZE = uilib_features.INPUT_UNDO_SIZE
    const bool INPUT_UNDO_ALL = INPUT_UNDO_SIZE > 255
    ^^ubyte input_undo = if uilib_features.INPUT_UNDO_AT != 0 uilib_features.INPUT_UNDO_AT else memory("uilib_undo", if uilib_features.INPUT_UNDO_AT != 0 1 else INPUT_UNDO_SIZE, 1)
    bool input_undone = false
    bool input_kept = true
    ; the cursor, and the number of the first character the field shows
    ubyte input_cursor = 0
    ubyte input_offset = 0
    ; the other end of the selection, which goes from here to the cursor
    const ubyte NO_SELECTION = 255
    ubyte input_anchor = NO_SELECTION

    ; ---- the clipboard, and the edit keys ----

    ; the clipboard: a text, shared by every field (and later the editor);
    ; uilib_features.USE_CLIPBOARD and CLIPBOARD_SIZE
    const ubyte CLIPBOARD_SIZE = if uilib_features.USE_CLIPBOARD uilib_features.CLIPBOARD_SIZE else 1
    ^^ubyte clipboard = if uilib_features.CLIPBOARD_AT != 0 uilib_features.CLIPBOARD_AT else memory("uilib_clipboard", if uilib_features.CLIPBOARD_AT != 0 1 else CLIPBOARD_SIZE, 1)

    const ubyte EDIT_UNDO = 1
    const ubyte EDIT_CUT = 2
    const ubyte EDIT_COPY = 3
    const ubyte EDIT_PASTE = 4
    const ubyte EDIT_SELECT_ALL = 5
    ; the keys of the edit commands: C=-Z, C=-X, C=-C, C=-V, C=-A, as in
    ; C64 OS and on the Mac.  A program may change them (a key of 0 turns
    ; one off).
    KeyCommand[5] edit_keys = [
        ['z', MOD_CBM, EDIT_UNDO],
        ['x', MOD_CBM, EDIT_CUT],
        ['c', MOD_CBM, EDIT_COPY],
        ['v', MOD_CBM, EDIT_PASTE],
        ['a', MOD_CBM, EDIT_SELECT_ALL]
    ]

    ; puts a text on the clipboard, as much of it as fits
    sub clipboard_set(str text) {
        clipboard_put(text, strings.length(text))
    }

    ; puts count bytes of text on the clipboard, as much of them as fits
    sub clipboard_put(^^ubyte text, ubyte count) {
        count = min(count, CLIPBOARD_SIZE - 1)
        ubyte i = 0
        while i < count {
            clipboard[i] = text[i]
            i++
        }
        clipboard[i] = 0
    }

    ; the selection: where it starts and its length (0: there is none)
    sub input_selection() -> ubyte, ubyte {
        if input_anchor == NO_SELECTION or input_anchor == input_cursor
            return 0, 0
        if input_anchor < input_cursor
            return input_anchor, input_cursor - input_anchor
        return input_cursor, input_anchor - input_cursor
    }

    ; deletes count characters from start; the cursor goes to start and
    ; the selection goes
    sub input_delete(^^InputField f, ubyte start, ubyte count) {
        ^^ubyte text = f.text
        input_cursor = start
        input_anchor = NO_SELECTION
        ; move the rest, with the 0, to the left
        repeat {
            ubyte ch = text[start + count]
            text[start] = ch
            if ch == 0
                break
            start++
        }
    }

    ; deletes the selection; false when there is none
    sub input_delete_selection(^^InputField f) -> bool {
        ubyte start, count = input_selection()
        if count == 0
            return false
        input_changing(f)
        input_delete(f, start, count)
        return true
    }

    ; starts editing a field: the cursor goes after its text, and its
    ; text is kept for STOP and C=-Z
    sub input_start(^^InputField f) {
        input_cursor = strings.length(f.text)
        input_offset = 0
        if not INPUT_UNDO_ALL
            input_kept = f.size <= INPUT_UNDO_SIZE
        if INPUT_UNDO_ALL or input_kept
            void strings.copy(f.text, input_undo)
        input_undone = false
        input_anchor = NO_SELECTION
    }

    ; before the text is changed: after C=-Z, the text as it was becomes
    ; the one that C=-Z and STOP go back to again
    sub input_changing(^^InputField f) {
        if input_undone {
            void strings.copy(f.text, input_undo)
            input_undone = false
        }
    }

    ; C=-Z: the field's text and the kept one change places
    sub input_swap_undo(^^InputField f) {
        if not INPUT_UNDO_ALL and not input_kept
            return
        ^^ubyte text = f.text
        ubyte i
        for i in 0 to f.size - 1 {
            ubyte ch = text[i]
            text[i] = input_undo[i]
            input_undo[i] = ch
        }
        input_undone = not input_undone
        input_cursor = strings.length(text)
        input_anchor = NO_SELECTION
    }

    ; the text as it was when the field was started (for STOP)
    sub input_revert(^^InputField f) {
        if not input_undone and (INPUT_UNDO_ALL or input_kept)
            void strings.copy(input_undo, f.text)
        input_undone = false
        input_anchor = NO_SELECTION
    }

    ; an edit command on the field: EDIT_UNDO .. EDIT_PASTE
    sub input_command(^^InputField f, ubyte command) {
        ^^ubyte text = f.text
        when command {
            EDIT_UNDO -> input_swap_undo(f)
            EDIT_SELECT_ALL -> {
                input_anchor = 0
                input_cursor = strings.length(text)
            }
            EDIT_COPY, EDIT_CUT -> {
                ; the selection, or the whole text
                ubyte start, count = input_selection()
                if count == 0
                    count = strings.length(text)
                clipboard_put(&text[start], count)
                if command == EDIT_CUT {
                    input_changing(f)
                    input_delete(f, start, count)
                }
            }
            EDIT_PASTE -> {
                void input_delete_selection(f)
                input_changing(f)
                ubyte i = 0
                while clipboard[i] != 0 and input_insert(f, clipboard[i])
                    i++
            }
        }
    }

    ; inserts a character at the cursor; false when the field is full
    sub input_insert(^^InputField f, ubyte ch) -> bool {
        ^^ubyte text = f.text
        ubyte length = strings.length(text)
        if length >= f.size - 1
            return false
        ; move the rest, with the 0, one to the right
        ubyte i
        for i in length downto input_cursor {
            text[i + 1] = text[i]
        }
        text[input_cursor] = ch
        input_cursor++
        return true
    }

    ; draws the field.  With cursor (a character's number) the field
    ; scrolls to show it, and it is drawn the other way round from the
    ; rest (the selection instead, when there is one); with 255 the field
    ; shows the start of its text, without a cursor.  With rev, the field
    ; is drawn in reverse video.
    sub input_draw(^^InputField f, ubyte cursor, bool rev) {
        ^^ubyte text = f.text
        ubyte length = strings.length(text)
        ubyte offset = 0
        ubyte sel_start = cursor
        ubyte sel_end = cursor + 1
        if cursor != 255 {
            ubyte count
            sel_start, count = input_selection()
            if count == 0
                sel_start = cursor
            else
                sel_end = sel_start + count
            ; keep the cursor in the field
            if cursor < input_offset
                input_offset = cursor
            if cursor >= input_offset + f.width
                input_offset = cursor - f.width + 1
            offset = input_offset
        }
        ubyte index = offset
        pen_at(f.col, f.row)
        repeat f.width {
            bool marked = index >= sel_start and index < sel_end
            pen_style(f.color, rev xor marked)
            if index < length {
                ; (a hidden space under the cursor is the cursor's space)
                if index == cursor and sel_end == sel_start + 1 and hidden_space(text[index])
                    out(SPACE)
                else
                    out_text_char(text[index])
            } else
                out(SPACE)
            index++
        }
    }

    ; edits the text of the field that input_start() started with a key.
    ; Returns false for a key that is not for editing, such as Return,
    ; STOP or the cursor up and down keys.
    sub input_key(^^InputField f, ubyte key) -> bool {
        key = typed_key(key)
        ^^ubyte text = f.text
        ubyte length = strings.length(text)
        if MOUSE and (key == KEY_MOUSE or key == KEY_MOUSE_DRAG)
            return input_click(f, key, length)
        if uilib_features.USE_CLIPBOARD {
            ubyte command = key_command(&&edit_keys[0], len(edit_keys), key)
            if command != 0 {
                input_command(f, command)
                return true
            }
        }
        ; shift with left or right: the selection grows or shrinks
        bool selecting = false
        if uilib_features.USE_CLIPBOARD and SHIFT_SELECTS and key_mods & MOD_SHIFT != 0 {
            key = shift_cursor(key)     ; (the Plus/4 gives other codes)
            if key == KEY_LEFT or key == KEY_RIGHT {
                selecting = true
                if input_anchor == NO_SELECTION
                    input_anchor = input_cursor
            }
        }
        ; left or right without shift ends a selection at its start or end
        ; (as on the Mac) instead of moving
        ubyte sel_start, sel_count = input_selection()
        if sel_count != 0 and not selecting {
            if key == KEY_LEFT {
                input_cursor = sel_start
                key = 0
            } else if key == KEY_RIGHT {
                input_cursor = sel_start + sel_count
                key = 0
            }
        }
        when key {
            0 -> {}
            KEY_LEFT -> {
                if input_cursor != 0
                    input_cursor--
            }
            KEY_RIGHT -> {
                if input_cursor < length
                    input_cursor++
            }
            KEY_HOME -> input_cursor = 0
            KEY_END -> {
                if PC_KEYS
                    input_cursor = length
            }
            KEY_DELETE -> {
                if not input_delete_selection(f) and input_cursor != 0 {
                    input_changing(f)
                    input_delete(f, input_cursor - 1, 1)
                }
            }
            else -> {
                if not is_printable(key)
                    return false
                void input_delete_selection(f)
                input_changing(f)
                void input_insert(f, key)
            }
        }
        if not selecting
            input_anchor = NO_SELECTION
        return true
    }

    ; (input_key()) a click in the field puts the cursor there, or with
    ; shift moves the selection's end there; a drag from a click in the
    ; field selects (beyond the field's ends: to the characters at its
    ; ends).  A click outside it is not the field's (false).
    bool input_dragging
    sub input_click(^^InputField f, ubyte key, ubyte length) -> bool {
        if key == KEY_MOUSE {
            input_dragging = mouse_in(f.col, f.row, f.width, 1)
            if not input_dragging
                return false
        } else if not input_dragging
            return true
        ubyte at = input_offset
        if mouse_col >= f.col
            at += min(mouse_col - f.col, f.width - 1)
        at = min(at, length)
        if uilib_features.USE_CLIPBOARD {
            if key == KEY_MOUSE_DRAG or key_mods & MOD_SHIFT != 0 {
                if input_anchor == NO_SELECTION
                    input_anchor = input_cursor
            } else
                input_anchor = at
        }
        input_cursor = at
        return true
    }

    ; a key for the field that input_start() started (and that the
    ; program drew with input_draw(f, input_cursor, false)): it edits the
    ; text and draws the field.  STEP_DONE for Return, STEP_CANCEL for
    ; STOP/ESC, which puts the text back as it was; the field is drawn
    ; without its cursor then.
    sub input_step(^^InputField f, ubyte key) -> ubyte {
        ubyte step = STEP_USED
        when key {
            KEY_ENTER -> step = STEP_DONE
            KEY_ESCAPE -> {
                input_revert(f)
                step = STEP_CANCEL
            }
            else -> {
                if not input_key(f, key)
                    return STEP_UNUSED
                input_draw(f, input_cursor, false)
                return STEP_USED
            }
        }
        input_draw(f, 255, false)
        return step
    }

    ; edits the field's text.  Returns true for Return, false for STOP/ESC.
    sub input_run(^^InputField f) -> bool {
        input_start(f)
        input_draw(f, input_cursor, false)
        ubyte step
        do {
            step = input_step(f, getkey())
        } until step >= STEP_DONE
        return step == STEP_DONE
    }
}
