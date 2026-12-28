; uilib for the Commodore machines whose screen is written with
; txt.setcc(): every one but the Commander X16, which has a set_cell() of
; its own (its ISO screen needs both colours of a cell).
uilib {
%option merge

    ; puts a screen code and colour on the screen
    alias set_cell = txt.setcc
    ; puts back a screen code and the colour that txt.getclr() gave
    alias restore_cell = txt.setcc

    ; count cells of a row, characters and colours, to the same columns of
    ; another row: a copy of memory where the screen is there (the C64's,
    ; the C128's and the Plus/4's, of txt.DEFAULT_WIDTH (40) columns: a
    ; constant, which the multiplication is quicker for), else a cell at a
    ; time
    ; count screen codes on a row from col, each with the colour that
    ; restore_cell() takes: into the screen's memory on the C64 and the C128
    ; (40 columns, the colours as they are there), else a cell at a time
    sub put_cells(ubyte col, ubyte row, ^^ubyte codes, ubyte count, ubyte color) {
        if count == 0
            return
        if SCREEN_IN_MEMORY and (sys.target == 64 or sys.target == 128) {
            uword at = (row as uword) * txt.DEFAULT_WIDTH + col
            copy_cells_to = SCREEN_RAM + at
            copy_cells_color_to = COLOR_RAM + at
            copy_cells_from = codes
            ; (the addresses written into the loop's instructions)
            %asm {{
                lda  p8v_copy_cells_from
                sta  _code+1
                lda  p8v_copy_cells_from+1
                sta  _code+2
                lda  p8v_copy_cells_to
                sta  _char+1
                lda  p8v_copy_cells_to+1
                sta  _char+2
                lda  p8v_copy_cells_color_to
                sta  _color+1
                lda  p8v_copy_cells_color_to+1
                sta  _color+2
                ldy  p8v_color
                ldx  p8v_count
                dex
_code           lda  $ffff,x
_char           sta  $ffff,x
                tya
_color          sta  $ffff,x
                dex
                cpx  #$ff
                bne  _code
            }}
        } else {
            repeat count {
                restore_cell(col, row, codes^^, color)
                codes++
                col++
            }
        }
    }

    uword copy_cells_from
    uword copy_cells_to
    uword copy_cells_color_from
    uword copy_cells_color_to

    sub copy_cells(ubyte col, ubyte from_row, ubyte to_row, ubyte count) {
        if SCREEN_IN_MEMORY {
            if count == 0
                return
            uword from_at = (from_row as uword) * txt.DEFAULT_WIDTH + col
            uword to_at = (to_row as uword) * txt.DEFAULT_WIDTH + col
            copy_cells_from = SCREEN_RAM + from_at
            copy_cells_to = SCREEN_RAM + to_at
            copy_cells_color_from = COLOR_RAM + from_at
            copy_cells_color_to = COLOR_RAM + to_at
            ; (the four addresses written into the loop's instructions: a
            ; cell, both its bytes, in 23 cycles; two sys.memcopy() take
            ; about 38)
            %asm {{
                lda  p8v_copy_cells_from
                sta  _char_from+1
                lda  p8v_copy_cells_from+1
                sta  _char_from+2
                lda  p8v_copy_cells_to
                sta  _char_to+1
                lda  p8v_copy_cells_to+1
                sta  _char_to+2
                lda  p8v_copy_cells_color_from
                sta  _color_from+1
                lda  p8v_copy_cells_color_from+1
                sta  _color_from+2
                lda  p8v_copy_cells_color_to
                sta  _color_to+1
                lda  p8v_copy_cells_color_to+1
                sta  _color_to+2
                ldx  p8v_count
                dex
_char_from      lda  $ffff,x
_char_to        sta  $ffff,x
_color_from     lda  $ffff,x
_color_to       sta  $ffff,x
                dex
                cpx  #$ff
                bne  _char_from
            }}
        } else {
            repeat count {
                restore_cell(col, to_row, get_char(col, from_row), get_color(col, from_row))
                col++
            }
        }
    }
}
