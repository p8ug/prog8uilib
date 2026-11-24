%import strings
%import textio
%import uilib_platform
; various elements of the user interface.
uilib {
    ; C64 colors
    const ubyte COLOR_BLACK = 0
    const ubyte COLOR_WHITE = 1
    const ubyte COLOR_RED = 2
    const ubyte COLOR_CYAN = 3
    const ubyte COLOR_PURPLE = 4
    const ubyte COLOR_GREEN = 5
    const ubyte COLOR_BLUE = 6
    const ubyte COLOR_YELLOW = 7
    const ubyte COLOR_ORANGE = 8
    const ubyte COLOR_BROWN = 9
    const ubyte COLOR_PINK = 10
    const ubyte COLOR_DARK_GRAY = 11
    const ubyte COLOR_DARK_GREY = 11
    const ubyte COLOR_GRAY = 12
    const ubyte COLOR_GREY = 12
    const ubyte COLOR_LIGHT_GREEN = 13
    const ubyte COLOR_LIGHT_BLUE = 14
    const ubyte COLOR_LIGHT_GRAY = 15
    const ubyte COLOR_LIGHT_GREY = 15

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

    ; should probably do a theme struct
    ; to make it more obvious.
    struct Theme {
        ; box drawing via screen code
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
        ubyte filler
        ubyte justification
        ubyte alignment
        ubyte color
        ; leading characters?
    }

    ; a UI window
    struct Window {
        ^^Theme theme
        ^^Title title
        ubyte flags
        ubyte color
        ^^Shadow shadow
        ubyte start_col
        ubyte start_row
        ubyte width
        ubyte height
        ; event handler routine?
    }

    const uword NULL = $0000
    const ubyte SPACE = sc:' '
    const ubyte flag1 = 's'
    const ubyte theme_size = 13
    ; PETSCII
    ;ubyte[theme_size] theme1 = [$70, $6e, $6d, $7d, $43, $43, $5d, $5d, $72, $71, $6b, $73, $00]
    ; screen code themes
    ; middle of character cells
    ^^Theme theme1 = [$70, $6e, $6d, $7d, $40, $40, $5d, $5d, $b2, $b1, $ab, $b3, $db]
    ; lines closer to inside, no sub-windows?
    ^^Theme theme2 = [$6c, $7b, $7c, $7e, $62, $e2, $e1, $61, $b2, $b1, $ab, $b3, $db]
    ; full 8x8 bitmap (inverse space)
    ^^Theme theme3 = [$a0, $a0, $a0, $a0, $a0, $a0, $a0, $a0, $a0, $a0, $a0, $a0, $a0]
    ; skinny lines no corners
    ^^Theme theme4 = [$20, $20, $20, $20, $64, $63, $67, $65, $20, $20, $20, $20, $20]
    ; rounded corners, upper/graphics only
    ^^Theme theme5 = [$55, $49, $4a, $4b, $40, $40, $5d, $5d, $b2, $b1, $ab, $b3, $db]

    ^^Theme theme_nosides = [uilib.SPACE, uilib.SPACE, uilib.SPACE, uilib.SPACE, $40, $40, uilib.SPACE, uilib.SPACE, 0, 0, 0, 0, 0]

    ; mismatched look ok?
    ;ubyte[theme_size] themeX = [$6c, $7b, $7c, $7e, $6f, $77, $67, $65, $b2, $b1, $ab, $b3, $db]
;    bool title_center = true

    ; box drawing via screen code
    ubyte ul = $70  ; upper left
    ubyte ur = $6e  ; upper right
    ubyte ll = $6d  ; lower left
    ubyte lr = $7d  ; lower right
    ubyte tl = $40  ; top line
    ubyte bl = $40  ; bottom line
    ubyte ls = $5d  ; left side
    ubyte rs = $5d  ; right side
    ubyte md = $b2  ; mid line facing down
    ubyte mu = $b1  ; mid line facing up
    ubyte mr = $ab  ; mid line facing right
    ubyte ml = $b3  ; mid line facing left
    ubyte ma = $db  ; mid line facing all directions


    ; draw a window defined by a ^^Window struct.
    sub window(^^Window w) {
        window_theme(w)
        window_outline(w)
        window_clear(w)
        if w.title != NULL
          window_title(w)
        if w.shadow != NULL
          uilib.window_shadow(w)
    }

    ; clears *inside* the window outline
    ; can be used on drawn window unless title
    ; alignment is below, then you need to redraw the title.
    sub window_clear(^^Window w) {
          ubyte c1 = w.start_col+1
          ubyte r1 = w.start_row+1
          ubyte c2 = w.start_col+w.width-2
          ubyte r2 = w.start_row+w.height-2
          ubyte i, j
          ubyte tcolor = w.color

          ; loop through all the rows
          ; between the top and bottom lines
          for i in r1 to r2 {
            for j in c1 to c2 {
                ; clear the character cell
                txt.setcc(j, i, SPACE, tcolor)
            }
          }

    }

    sub window_outline(^^Window w) {
;          ubyte c1 = w.start_col
          ubyte r1 = w.start_row
          ubyte c2 = w.start_col+w.width-1
          ubyte r2 = w.start_row+w.height-1
          ubyte width = w.width
;          ubyte height = w.height
          ubyte i
          ubyte tcol
          ubyte trow
          ubyte tcolor

          ; top row
          ; move to start of row
          tcolor = w.color
          tcol = w.start_col
          trow = w.start_row
          txt.setcc(tcol, trow, ul, tcolor)
          tcol++
          repeat width-2 {
              txt.setcc(tcol, trow, tl, tcolor)
              tcol++
          }
          txt.setcc(tcol, trow, ur, tcolor)

          ; loop through inner rows to draw left/right edges
          tcol = w.start_col
          for i in trow+1 to r2-1 {
              txt.setcc(tcol, i, ls, tcolor)
              txt.setcc(c2, i, rs, tcolor)
          }

          ; bottom row
          ; move to start of row
          tcol = w.start_col
          txt.setcc(tcol, r2, ll, tcolor)
          tcol++
          repeat width-2 {
              txt.setcc(tcol, r2, bl, tcolor)
              tcol++
          }
          txt.setcc(tcol, r2, lr, tcolor)
      }

    ; draw a drop shadow next to a box.
    ; first argument (ds) is the drop shadow character to use
    ; called with the same dimensions as the box to shadow
    ; this will probably just be a flag on the box() routine
    sub window_shadow(^^Window w) {
        ubyte ds = w.shadow.char
        ubyte c1 = w.start_col
        ubyte r1 = w.start_row
        ubyte c2 = w.start_col+w.width-1
        ubyte r2 = w.start_row+w.height-1
        ubyte width = w.width
        ubyte i
        ubyte tcol
        ubyte trow
        ubyte tcolor

        ; top row (one row below top of box)
        ; move to character to right of box
        ; tcolor = cbm.COLOR
        tcolor = w.shadow.color
        tcol = c2 + 1
        trow = r1 + 1

        ; loop through rows to draw right shadow
        for i in r1+1 to r2 {
            txt.setcc(tcol, i, ds, tcolor) ; full hashed block
        }

        ; bottom row
        ; move to start of row
        ;tcol = c1+1
        tcol = c1+2 ; test moving shadow by 1 more on lower left
        trow = r2+1
        ;repeat width {
        repeat width-1 {
            txt.setcc(tcol, trow, ds, tcolor)
            tcol++
        }
    }

    ; set various variables and pointers so they
    ; don't need to be calculated later
    ; only needed to change from defaults
    sub window_theme(^^Window w) {
        ul = w.theme.ul
        ur = w.theme.ur
        ll = w.theme.ll
        lr = w.theme.lr
        tl = w.theme.tl
        bl = w.theme.bl
        ls = w.theme.ls
        rs = w.theme.rs
        md = w.theme.md
        mu = w.theme.mu
        mr = w.theme.mr
        ml = w.theme.ml
        ma = w.theme.ma
    }

    ; draw a title on the top row of the box.
    ; can offer a flag to draw the title above the top of the box
    sub window_title(^^Window w) {
        uword title = w.title.text
        ubyte width = w.width
        ubyte i
        ubyte title_length
        ubyte title_start
        ubyte max_title = width - 4
        ubyte tcol
        ubyte tfill
        ubyte trow
        ubyte tcolor

        ; do nothing for null pointer or empty string
        if title == NULL return
        if title[0] == 0 return

        ; calculate where to draw title
        title_length = strings.length(title)

        ; do nothing if the title won't fit
        ; should return an error
        if title_length > max_title return

        ; set here to allow alignment adjust below.
        trow = w.start_row

        ; adjust row for above/below top line of window outline
        when w.title.alignment {
            Alignment::above -> {
                trow--
            }
            Alignment::below -> {
                trow++
            }
            ; default is topline, no adjustment.
        }

        when w.title.justification {
            Justify::left -> {
                title_start = 1
            }
            Justify::right -> {
                title_start = max_title - title_length
            }
            ; default is center
            else -> {
                title_start = (max_title - title_length) / 2
                ; bump over by 1 for better alignment (DEBUG)
                title_start++
            }
        }

        ; make relative to start column, not 0
        title_start += w.start_col

        ; set tcol now that we have adjusted title_start
        tcol = title_start

        ; other attributes
        tcolor = w.title.color
        tfill = w.title.filler

        ; title
        ; move to start of title
        if tfill != NULL {
          txt.setcc(tcol, trow, tfill, tcolor)
        }
        tcol++
        i = 0
        do {
            ;txt.setcc(tcol,trow, title[i] & 127, tcolor)    ; prevent inverse
            txt.setcc(tcol,trow, title[i], tcolor)
            tcol++
            i++
        } until title[i] == 0
        if tfill != NULL {
          txt.setcc(tcol, trow, tfill, tcolor)
        }
        ; should return success
    }

}
