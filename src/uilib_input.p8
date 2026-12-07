; uilib input fields: one line of text to edit.
;
; input_run() is modal: it edits the text until Return (it returns true) or
; STOP/ESC (it puts the text back as it was and returns false).
; Keys: left and right move the cursor, Home goes to the start, DEL deletes
; the character left of the cursor, and a character is inserted at the
; cursor.  A text longer than the field scrolls.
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
    ; the number of the first character the field shows
    ubyte input_offset = 0

    ; draws the field, with the cursor (reverse video) on character number
    ; cursor; 255 for no cursor
    sub input_draw(^^InputField f, ubyte cursor) {
        ^^ubyte text = f.text
        ubyte length = strings.length(text)
        ubyte col = f.col
        ubyte index = input_offset
        repeat f.width {
            ubyte ch = SPACE
            if index < length
                ch = screen_char(text[index])
            put_rev(col, f.row, ch, f.color, index == cursor)
            col++
            index++
        }
    }

    ; edits the field's text.  Returns true for Return, false for STOP/ESC.
    sub input_run(^^InputField f) -> bool {
        ^^ubyte text = f.text
        ubyte length = strings.length(text)
        ubyte cursor = length
        ubyte key
        ubyte i
        void strings.copy(text, input_undo)
        input_offset = 0

        repeat {
            ; keep the cursor in the field
            if cursor < input_offset
                input_offset = cursor
            if cursor >= input_offset + f.width
                input_offset = cursor - f.width + 1
            input_draw(f, cursor)

            key = getkey()
            when key {
                KEY_ENTER -> {
                    input_offset = 0
                    input_draw(f, 255)
                    return true
                }
                KEY_ESCAPE -> {
                    void strings.copy(input_undo, text)
                    input_offset = 0
                    input_draw(f, 255)
                    return false
                }
                KEY_LEFT -> {
                    if cursor != 0
                        cursor--
                }
                KEY_RIGHT -> {
                    if cursor < length
                        cursor++
                }
                KEY_HOME -> cursor = 0
                KEY_DELETE -> {
                    if cursor != 0 {
                        ; move the rest, with the 0, one to the left
                        for i in cursor to length {
                            text[i - 1] = text[i]
                        }
                        cursor--
                        length--
                    }
                }
                else -> {
                    if is_printable(key) and length < f.size - 1 {
                        ; move the rest, with the 0, one to the right
                        for i in length downto cursor {
                            text[i + 1] = text[i]
                        }
                        text[cursor] = key
                        cursor++
                        length++
                    }
                }
            }
        }
    }
}
