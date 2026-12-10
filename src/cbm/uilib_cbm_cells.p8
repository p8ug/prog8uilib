; uilib for the Commodore machines whose screen is written with
; txt.setcc(): every one but the Commander X16, which has a set_cell() of
; its own (its ISO screen needs both colours of a cell).
uilib {
%option merge

    ; puts a screen code and colour on the screen
    alias set_cell = txt.setcc
    ; puts back a screen code and the colour that txt.getclr() gave
    alias restore_cell = txt.setcc
}
