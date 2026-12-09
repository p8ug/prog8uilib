; uilib input fields: one line of text to edit.
;
; input_run() is modal: it edits the text until Return (it returns true) or
; STOP/ESC (it puts the text back as it was and returns false).
; Keys: left and right move the cursor, Home goes to the start, DEL deletes
; the character left of the cursor, and a character is inserted at the
; cursor.  A text longer than the field scrolls.
;
; The edit keys, as in C64 OS (edit_keys, which a program may change):
; C=-C copies the field's text to the clipboard, C=-X cuts it (copies it
; and empties the field), C=-V inserts the clipboard at the cursor, as much
; of it as fits, and C=-Z puts the text back as it was when the field was
; started; C=-Z again brings the changes back.  There is no selection yet:
; cut and copy take the whole text.  uilib_features.USE_CLIPBOARD off leaves
; them out.
;
; A dialog edits a field one key at a time: input_start() when the field
; gets the focus, then input_key() and input_draw() for each key.  Only one
; field is edited at a time: the cursor is kept here, not in the field.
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
    ; the text as it was, and this has the changes.
    ^^ubyte input_undo = memory("uilib_undo", 256, 1)
    bool input_undone = false
    ; the cursor, and the number of the first character the field shows
    ubyte input_cursor = 0
    ubyte input_offset = 0

    ; ---- the clipboard, and the edit keys ----

    ; the clipboard: a text, shared by every field (and later the editor);
    ; uilib_features.USE_CLIPBOARD and CLIPBOARD_SIZE
    const ubyte CLIPBOARD_SIZE = if uilib_features.USE_CLIPBOARD uilib_features.CLIPBOARD_SIZE else 1
    ^^ubyte clipboard = memory("uilib_clipboard", CLIPBOARD_SIZE, 1)

    const ubyte EDIT_UNDO = 1
    const ubyte EDIT_CUT = 2
    const ubyte EDIT_COPY = 3
    const ubyte EDIT_PASTE = 4
    ; the keys of the edit commands: C=-Z, C=-X, C=-C, C=-V, as in C64 OS
    ; and on the Mac.  A program may change them (a key of 0 turns one off).
    KeyCommand[4] edit_keys = [
        ['z', MOD_CBM, EDIT_UNDO],
        ['x', MOD_CBM, EDIT_CUT],
        ['c', MOD_CBM, EDIT_COPY],
        ['v', MOD_CBM, EDIT_PASTE]
    ]

    ; puts a text on the clipboard, as much of it as fits
    sub clipboard_set(str text) {
        ubyte i = 0
        while text[i] != 0 and i < CLIPBOARD_SIZE - 1 {
            clipboard[i] = text[i]
            i++
        }
        clipboard[i] = 0
    }

    ; starts editing a field: the cursor goes after its text, and its
    ; text is kept for STOP and C=-Z
    sub input_start(^^InputField f) {
        input_cursor = strings.length(f.text)
        input_offset = 0
        void strings.copy(f.text, input_undo)
        input_undone = false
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
        ^^ubyte text = f.text
        ubyte i
        for i in 0 to f.size - 1 {
            ubyte ch = text[i]
            text[i] = input_undo[i]
            input_undo[i] = ch
        }
        input_undone = not input_undone
        input_cursor = strings.length(text)
    }

    ; the text as it was when the field was started (for STOP)
    sub input_revert(^^InputField f) {
        if not input_undone
            void strings.copy(input_undo, f.text)
        input_undone = false
    }

    ; an edit command on the field: EDIT_UNDO .. EDIT_PASTE
    sub input_command(^^InputField f, ubyte command) {
        ^^ubyte text = f.text
        when command {
            EDIT_UNDO -> input_swap_undo(f)
            EDIT_COPY -> clipboard_set(text)
            EDIT_CUT -> {
                clipboard_set(text)
                input_changing(f)
                text[0] = 0
                input_cursor = 0
            }
            EDIT_PASTE -> {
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
    ; rest; with 255 the field shows the start of its text, without a
    ; cursor.  With rev, the field is drawn in reverse video.
    sub input_draw(^^InputField f, ubyte cursor, bool rev) {
        ^^ubyte text = f.text
        ubyte length = strings.length(text)
        ubyte offset = 0
        if cursor != 255 {
            ; keep the cursor in the field
            if cursor < input_offset
                input_offset = cursor
            if cursor >= input_offset + f.width
                input_offset = cursor - f.width + 1
            offset = input_offset
        }
        ubyte col = f.col
        ubyte index = offset
        repeat f.width {
            ubyte ch = SPACE
            if index < length
                ch = screen_char(text[index])
            put_rev(col, f.row, ch, f.color, rev xor (index == cursor))
            col++
            index++
        }
    }

    ; edits the text of the field that input_start() started with a key.
    ; Returns false for a key that is not for editing, such as Return,
    ; STOP or the cursor up and down keys.
    sub input_key(^^InputField f, ubyte key) -> bool {
        ^^ubyte text = f.text
        ubyte length = strings.length(text)
        ubyte i
        if uilib_features.USE_CLIPBOARD {
            ubyte command = key_command(&&edit_keys[0], len(edit_keys), key)
            if command != 0 {
                input_command(f, command)
                return true
            }
        }
        when key {
            KEY_LEFT -> {
                if input_cursor != 0
                    input_cursor--
            }
            KEY_RIGHT -> {
                if input_cursor < length
                    input_cursor++
            }
            KEY_HOME -> input_cursor = 0
            KEY_DELETE -> {
                if input_cursor != 0 {
                    input_changing(f)
                    ; move the rest, with the 0, one to the left
                    for i in input_cursor to length {
                        text[i - 1] = text[i]
                    }
                    input_cursor--
                }
            }
            else -> {
                if not is_printable(key)
                    return false
                input_changing(f)
                void input_insert(f, key)
            }
        }
        return true
    }

    ; edits the field's text.  Returns true for Return, false for STOP/ESC.
    sub input_run(^^InputField f) -> bool {
        input_start(f)
        repeat {
            input_draw(f, input_cursor, false)
            ubyte key = getkey()
            when key {
                KEY_ENTER -> {
                    input_draw(f, 255, false)
                    return true
                }
                KEY_ESCAPE -> {
                    input_revert(f)
                    input_draw(f, 255, false)
                    return false
                }
                else -> void input_key(f, key)
            }
        }
    }
}
