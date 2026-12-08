; uilib status line: a reversed row, normally the bottom one, of the keys
; that the program takes, such as "F1 Menu  F9 Make".
;
; statusline_draw() draws it; statusline_command() gives the command of a
; key that the program got from getkey(), so that the program's key loop
; can handle the status line's keys like menu commands.
uilib {
%option merge

    ; an item of a status line.  Its label's first word, the key, is drawn
    ; in the hot colour: "F1 Menu".
    struct StatusItem {
        str label
        ubyte key       ; the key that the item stands for: a KEY_ constant
        ubyte command   ; what statusline_command() gives for the key; not 0
    }

    struct StatusLine {
        ^^StatusItem items
        ubyte count
        ubyte row       ; e.g. screen_height - 1
        ^^Style style
    }

    ; draws the status line: its items, with two spaces between them.  An
    ; item that does not fit on the screen is cut off.
    sub statusline_draw(^^StatusLine sl) {
        ^^Style style = sl.style
        fill(0, sl.row, screen_width, SPACE, style.color, true)
        ubyte col = 1
        ^^StatusItem item = sl.items
        repeat sl.count {
            ^^ubyte label = item.label
            ubyte color = style.hot_color
            ubyte i = 0
            while label[i] != 0 {
                if label[i] == ' '
                    color = style.color
                put_rev(col, sl.row, screen_char(label[i]), color, true)
                col++
                i++
            }
            col += 2
            item++
        }
    }

    ; the command of the status line's item for a key, or 0
    sub statusline_command(^^StatusLine sl, ubyte key) -> ubyte {
        ^^StatusItem item = sl.items
        repeat sl.count {
            if item.key == key
                return item.command
            item++
        }
        return 0
    }
}
