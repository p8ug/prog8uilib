; uilib input fields: one line of text to edit.
;
; input_run() is modal: it edits the text until Return (it returns true) or
; STOP/ESC (it puts the text back as it was and returns false).
; Keys: left and right move the cursor, Home goes to the start, DEL deletes
; the character left of the cursor, and a character is inserted at the
; cursor.  A text longer than the field scrolls.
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

    ; the text as it was, for STOP
    ^^ubyte input_undo = memory("uilib_undo", 256, 1)
    ; the cursor, and the number of the first character the field shows
    ubyte input_cursor = 0
    ubyte input_offset = 0

    ; starts editing a field: the cursor goes after its text
    sub input_start(^^InputField f) {
        input_cursor = strings.length(f.text)
        input_offset = 0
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
                if length < f.size - 1 {
                    ; move the rest, with the 0, one to the right
                    for i in length downto input_cursor {
                        text[i + 1] = text[i]
                    }
                    text[input_cursor] = key
                    input_cursor++
                }
            }
        }
        return true
    }

    ; edits the field's text.  Returns true for Return, false for STOP/ESC.
    sub input_run(^^InputField f) -> bool {
        void strings.copy(f.text, input_undo)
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
                    void strings.copy(input_undo, f.text)
                    input_draw(f, 255, false)
                    return false
                }
                else -> void input_key(f, key)
            }
        }
    }
}
