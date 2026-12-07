%import strings
%import textio
%import uilib_platform

; uilib: a small text user interface library.
;
; Each machine's uilib_platform.p8 (in src/<target>/, the Commodore machines
; with src/cbm/ behind it) merges into this block and gives:
;   COLOR_BLACK .. COLOR_LIGHT_GREY   the machine's colours, by the C64's names
;   GLYPH_SHADE, GLYPH_BLOCK          characters for a window's shadow
;   theme1 .. theme5, theme_nosides, theme_ascii, theme_default
;                                     box drawing themes
;   text_color                        the colour text is printed in
;   screen_char(ch) -> ubyte          a string's character as a screen code
;
; Strings, such as a window's title, are ordinary strings in the program's
; encoding: the library converts them for the screen.
; Drawing is clipped to the screen; call init() after changing screen mode.
uilib {
    ; title justification
    enum Justify {
        center,
        left,
        right,
    }
    ; title vertical alignment
    enum Alignment {
        topline,
        above,
        below
    }

    ; Window drop shadow
    struct Shadow {
        ubyte char
        ubyte color
    }

    ; box drawing characters, as screen codes
    struct Theme {
        ubyte ul    ; upper left
        ubyte ur    ; upper right
        ubyte ll    ; lower left
        ubyte lr    ; lower right
        ubyte tl    ; top line
        ubyte bl    ; bottom line
        ubyte ls    ; left side
        ubyte rs    ; right side
        ubyte md    ; mid line facing down
        ubyte mu    ; mid line facing up
        ubyte mr    ; mid line facing right
        ubyte ml    ; mid line facing left
        ubyte ma    ; mid line facing all directions
    }

    ; a Window title
    struct Title {
        str text
        ubyte filler        ; screen code on each side of the text; 0 for none
        ubyte justification ; Justify
        ubyte alignment     ; Alignment
        ubyte color
    }

    ; a UI window
    struct Window {
        ^^Theme theme       ; NULL for theme_default
        ^^Title title       ; NULL for none
        ubyte flags
        ubyte color
        ^^Shadow shadow     ; NULL for none
        ubyte start_col
        ubyte start_row
        ubyte width
        ubyte height
    }

    const uword NULL = $0000
    const ubyte SPACE = sc:' '

    ; the size of the screen, set by init()
    ubyte screen_width = txt.DEFAULT_WIDTH
    ubyte screen_height = txt.DEFAULT_HEIGHT

    ; reads the size of the screen: call it after changing screen mode.
    sub init() {
        screen_width = txt.width()
        screen_height = txt.height()
    }

    ; puts a screen code and colour on the screen, if it is on the screen.
    ; A position left of or above the screen wraps around to 255, so it is
    ; left out too.
    sub put(ubyte col, ubyte row, ubyte char, ubyte color) {
        if col < screen_width and row < screen_height
            txt.setcc(col, row, char, color)
    }

    ; draw a window defined by a ^^Window struct.
    sub window(^^Window w) {
        window_outline(w)
        window_clear(w)
        if w.title != NULL
            window_title(w)
        if w.shadow != NULL
            window_shadow(w)
    }

    ; clears *inside* the window outline
    ; can be used on drawn window unless title
    ; alignment is below, then you need to redraw the title.
    sub window_clear(^^Window w) {
        if w.width < 3 or w.height < 3
            return
        ubyte c1 = w.start_col + 1
        ubyte r1 = w.start_row + 1
        ubyte c2 = min(w.start_col + w.width - 2, screen_width - 1)
        ubyte r2 = min(w.start_row + w.height - 2, screen_height - 1)
        ubyte tcolor = w.color
        ubyte i, j

        for i in r1 to r2 {
            for j in c1 to c2 {
                txt.setcc(j, i, SPACE, tcolor)
            }
        }
    }

    sub window_outline(^^Window w) {
        if w.width < 2 or w.height < 2
            return
        ^^Theme t = w.theme
        if t == NULL
            t = theme_default
        ubyte c1 = w.start_col
        ubyte r1 = w.start_row
        ubyte c2 = w.start_col + w.width - 1
        ubyte r2 = w.start_row + w.height - 1
        ubyte tcolor = w.color
        ubyte i

        put(c1, r1, t.ul, tcolor)
        put(c2, r1, t.ur, tcolor)
        put(c1, r2, t.ll, tcolor)
        put(c2, r2, t.lr, tcolor)
        for i in c1 + 1 to c2 - 1 {
            put(i, r1, t.tl, tcolor)
            put(i, r2, t.bl, tcolor)
        }
        for i in r1 + 1 to r2 - 1 {
            put(c1, i, t.ls, tcolor)
            put(c2, i, t.rs, tcolor)
        }
    }

    ; draw a drop shadow to the right of and below a window.
    sub window_shadow(^^Window w) {
        if w.width < 2 or w.height < 2
            return
        ubyte ds = w.shadow.char
        ubyte tcolor = w.shadow.color
        ubyte c2 = w.start_col + w.width - 1
        ubyte r2 = w.start_row + w.height - 1
        ubyte i

        ; right side, from the second row to the bottom row
        for i in w.start_row + 1 to r2 {
            put(c2 + 1, i, ds, tcolor)
        }
        ; bottom, from the third column to the column right of the window
        for i in w.start_col + 2 to c2 + 1 {
            put(i, r2 + 1, ds, tcolor)
        }
    }

    ; draw a title on the top row of the window, or just above or below it.
    ; The text and its fillers have to fit between the corners, with
    ; a line character on each side; a title that doesn't is left out.
    sub window_title(^^Window w) {
        uword title = w.title.text
        ubyte title_length
        ubyte title_start
        ubyte max_title
        ubyte tcol
        ubyte trow
        ubyte tfill
        ubyte tcolor
        ubyte i

        if w.width < 5 or title == NULL
            return
        title_length = strings.length(title)
        max_title = w.width - 4
        if title_length == 0 or title_length > max_title
            return

        trow = w.start_row
        when w.title.alignment {
            Alignment::above -> trow--
            Alignment::below -> trow++
        }

        ; the column of the first filler, relative to the window
        when w.title.justification {
            Justify::left -> title_start = 1
            Justify::right -> title_start = max_title - title_length + 1
            else -> title_start = (max_title - title_length) / 2 + 1
        }

        tcol = w.start_col + title_start
        tcolor = w.title.color
        tfill = w.title.filler

        if tfill != 0
            put(tcol, trow, tfill, tcolor)
        tcol++
        for i in 0 to title_length - 1 {
            put(tcol, trow, screen_char(title[i]), tcolor)
            tcol++
        }
        if tfill != 0
            put(tcol, trow, tfill, tcolor)
    }
}
