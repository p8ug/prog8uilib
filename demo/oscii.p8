%import textio
%import uilib
%import uilib_menu
%import uilib_dialog

; The OSCII font demo (the C64 only): uilib with the C64 OS character set
; plus PETSCII (oscii.fnt, from p8vi), which has the ASCII characters
; PETSCII lacks and C64 OS's glyphs for user interfaces (arrows, check
; boxes, radio buttons, ...), but no lines for boxes.  The demo draws its
; own box lines into the font's custom characters ($77-$7f, and reversed
; at $f7-$ff) and uses them as a theme.
;
; The program carries the font's lower half (1 KB): the upper half is its
; reverse, but for three characters ($e6, $ee, $ef) that it carries too and
; the custom ones.  font.start() makes the upper half.
;
; The font goes into the RAM under the KERNAL at $f800 and the screen to
; $c800, both in the VIC-II's bank 3, as in p8vi's src/c64/font.p8; with
; overlays (the REU build) to $b000 and $b800 in bank 2 (see font).  The
; KERNAL draws on the screen HIBASE says, and textio (so uilib) through
; txt.setchr._screenrows, which font.start() moves.
;
; C64 OS's check boxes, radio buttons and check mark are uilib's marks
; (uilib.marks): Options, Settings shows them, and Options, C64 os marks
; turns them off and on (off: uilib's text marks, "[x]" and "(*)").
;
; F1 opens the menus (or C= and a menu's hotkey); STOP or File, Quit ends.
main {
    const ubyte CMD_ABOUT = 1
    const ubyte CMD_QUIT = 2
    const ubyte CMD_GLYPHS = 3
    const ubyte CMD_ASCII = 4
    const ubyte CMD_SETTINGS = 5
    const ubyte CMD_MARKS = 6
    const ubyte CMD_STRIPES = 7

    ; C64 OS's check boxes (off, on), radio buttons (off, on) and check mark
    uilib.Marks c64os_marks = [$6a, $6b, $6c, $6d, $71]

    ; the box lines in the font's custom characters: see font.BOX
    uilib.Theme theme_oscii = [$77, $78, $79, $7a, $7b, $7b, $7c, $7c, $7f, $7f, $7d, $7e, $7f]

    uilib.Shadow shadow = [uilib.GLYPH_BLOCK, uilib.COLOR_DARK_GRAY]
    uilib.Style style = [&&theme_oscii, uilib.COLOR_LIGHT_GRAY, uilib.COLOR_RED, uilib.COLOR_DARK_GRAY, &&shadow]

    uilib.MenuItem[3] file_items = [
        ["&About", CMD_ABOUT, 0],
        [uilib.NULL, 0, 0],
        ["&Quit", CMD_QUIT, 0]
    ]
    uilib.MenuItem[2] show_items = [
        ["&Glyphs", CMD_GLYPHS, 0],
        ["&Ascii", CMD_ASCII, 0]
    ]
    uilib.MenuItem[4] options_items = [
        ["&Settings...", CMD_SETTINGS, 0],
        [uilib.NULL, 0, 0],
        ["C64 os &marks", CMD_MARKS, uilib.MENU_CHECKED],
        ["S&tripes", CMD_STRIPES, uilib.MENU_CHECKED]
    ]
    uilib.Menu[3] menus = [
        ["&File", &&file_items[0], len(file_items), 0],
        ["&Show", &&show_items[0], len(show_items), 0],
        ["&Options", &&options_items[0], len(options_items), 0]
    ]

    ; the settings dialog: check boxes and radio buttons
    uilib.Control[7] settings_controls = [
        [uilib.ControlKind::check, "&Verbose", 2, 1, 0, 0, uilib.NULL, 0, 1],
        [uilib.ControlKind::check, "&Optimize", 2, 2, 0, 0, uilib.NULL, 0, 0],
        [uilib.ControlKind::check, "&Listing", 2, 3, 0, 0, uilib.NULL, 0, 1],
        [uilib.ControlKind::label, "Target:", 2, 5, 0, 0, uilib.NULL, 0, 0],
        [uilib.ControlKind::radio, "C&64|C&128|&X16", 10, 5, 0, 0, uilib.NULL, 0, 0],
        [uilib.ControlKind::button, "&Ok", 2, 9, 0, 0, uilib.NULL, 0, 1],
        [uilib.ControlKind::button, "&Cancel", 9, 9, 0, 0, uilib.NULL, 0, 0]
    ]
    uilib.Dialog settings = ["Settings", &&settings_controls[0], len(settings_controls), 10, 5, 20, 12, 0]
    uilib.MenuBar bar = [&&menus[0], len(menus), 0, &&style]

    sub start() {
        uilib.init()
        defer uilib.done()
        if uilib.XMEM and not xmem.require() {
            txt.print("press a key")
            void uilib.getkey()
            return
        }
        font.start()
        defer font.stop()
        uilib.SCREEN_RAM = font.SCREEN      ; (for the copies of an REU build)
        uilib.marks = &&c64os_marks

        txt.cls()
        draw_desktop()
        uilib.menubar_draw(&&bar)
        pages.glyphs()
        repeat {
            ubyte key = uilib.getkey()
            ubyte command = 0
            if key == uilib.KEY_ESCAPE
                command = CMD_QUIT
            else if key == uilib.KEY_F1
                command = uilib.menubar_run(&&bar, 0)
            else {
                ubyte index = uilib.menubar_find(&&bar, key)
                if index != 255
                    command = uilib.menubar_run(&&bar, index)
            }
            when command {
                CMD_ABOUT -> void uilib.msg_box("About", "uilib with the\noscii font:\nc64 os + petscii", "&Ok", &&style)
                CMD_GLYPHS -> pages.glyphs()
                CMD_ASCII -> pages.ascii()
                CMD_SETTINGS -> void uilib.dialog_run(&&settings, &&style)
                CMD_MARKS -> {
                    ; C64 OS's marks, or uilib's text ones
                    options_items[2].flags ^= uilib.MENU_CHECKED
                    if options_items[2].flags & uilib.MENU_CHECKED != 0
                        uilib.marks = &&c64os_marks
                    else
                        uilib.marks = uilib.NULL
                }
                CMD_STRIPES -> {
                    options_items[3].flags ^= uilib.MENU_CHECKED
                    draw_desktop()
                    uilib.menubar_draw(&&bar)
                }
                CMD_QUIT -> {
                    if uilib.msg_box("Quit", "Leave the demo?", "&Yes|&No", &&style) == 0 {
                        txt.cls()
                        return
                    }
                }
            }
        }
    }

    ; the desktop in C64 OS's diagonal stripes (Options, Stripes), or plain
    sub draw_desktop() {
        ubyte pattern = uilib.SPACE
        if options_items[3].flags & uilib.MENU_CHECKED != 0
            pattern = $69
        ubyte row
        for row in 1 to uilib.screen_height - 1
            uilib.fill(0, row, uilib.screen_width, pattern, uilib.COLOR_BLUE, false)
    }

    uilib.Title glyphs_title = ["C64 OS glyphs", uilib.SPACE, uilib.Justify::center, uilib.Alignment::topline, uilib.COLOR_WHITE]
    uilib.Window glyphs_window = [&&theme_oscii, &&glyphs_title, 0, uilib.COLOR_LIGHT_GRAY, &&shadow, 1, 2, 37, 15]

    ; C64 OS's glyphs ($61-$76, $ee, $ef) and their names
    ubyte[] glyph_codes = [$61, $62, $63, $64, $65, $66, $67, $68, $69, $6a, $6b, $6c,
                           $6d, $6e, $6f, $70, $71, $72, $73, $74, $75, $76, $ee, $ef]
    str[] glyph_names = ["commodore", "up", "down", "left", "right", "clock",
                         "cycle", "ellipsis", "stripes", "check off", "check on", "radio off",
                         "radio on", "close", "title bar", "copyright", "checkmark", "h stripes",
                         "track", "track nub", "tab corner", "v stripes", "memory", "shift"]

    uilib.Title ascii_title = ["Ascii", uilib.SPACE, uilib.Justify::center, uilib.Alignment::topline, uilib.COLOR_WHITE]
    uilib.Window ascii_window = [&&theme_oscii, &&ascii_title, 0, uilib.COLOR_LIGHT_GRAY, &&shadow, 8, 6, 24, 7]

    ; the ASCII characters PETSCII lacks, at the screen codes of the
    ; characters they replace: \ ^ _ ` { | } ~
    ubyte[] ascii_codes = [$1c, $1e, $1f, $40, $5b, $5c, $5d, $5e]

}


; The windows of Show, Glyphs and Show, Ascii: in an overlay in the REU
; build (build/oscii-c64reu.prg), so that the font is tried with overlays
; (the font then goes to the VIC-II's bank 2: see font).  The plain build
; is made with -nooverlays, as one program.  Their data stays in main: an
; overlay's variables are in the window, which uilib does not look into.
pages {
    %overlay 1

    ; draws a window, after saving the screen under it and its shadow
    ; (uilib.restore_rect() puts it back)
    sub open_window(^^uilib.Window w) {
        void uilib.save_rect(w.start_col, w.start_row, w.width + 1, w.height + 1)
        uilib.window(w)
    }

    sub glyphs() {
        open_window(&&main.glyphs_window)
        ubyte i
        for i in 0 to len(main.glyph_codes) - 1 {
            ubyte col = main.glyphs_window.start_col + 2 + (i / 12) * 18
            ubyte row = main.glyphs_window.start_row + 1 + i % 12
            uilib.put(col, row, main.glyph_codes[i], uilib.COLOR_WHITE)
            uilib.draw_text(col + 2, row, main.glyph_names[i], 14, uilib.COLOR_LIGHT_GRAY, false)
        }
        void uilib.getkey()
        uilib.restore_rect()
    }

    sub ascii() {
        open_window(&&main.ascii_window)
        ubyte col = main.ascii_window.start_col + 2
        ubyte row = main.ascii_window.start_row + 1
        uilib.draw_text(col, row, "petscii lacks:", 20, uilib.COLOR_LIGHT_GRAY, false)
        ubyte i
        for i in 0 to len(main.ascii_codes) - 1
            uilib.put(col + i * 2, row + 2, main.ascii_codes[i], uilib.COLOR_WHITE)
        uilib.draw_text(col, row + 4, "and box lines: own", 20, uilib.COLOR_LIGHT_GRAY, false)
        void uilib.getkey()
        uilib.restore_rect()
    }
}

; The OSCII font and the screen moved for it (p8vi's src/c64/font.p8, with
; the font in the program instead of loaded).  Without overlays both are
; in the VIC-II's bank 3: the font in the RAM under the KERNAL at $f800
; and the screen at $c800.  With overlays $c000-$cfdf is their window, and
; the rest of bank 3 has no room for a screen: at $d000 the CPU reaches the
; I/O chips, and at $e000 it reads the KERNAL (as the KERNAL's screen
; editor and uilib's saving of the screen do).  Then both go to bank 2,
; the font at $b000 and the screen at $b800 (BASIC's ROM is out: p8c
; banks it out, and with overlays uilib.ram_top() is $c000 anyway).  Not
; $9000-$9fff, where the VIC-II sees the character ROM.  A program that
; puts other things in memory up to ram_top() stops at CHARS.
%import p8c_build

font {
    const bool BANK2 = p8c_build.OVERLAYS
    const uword SCREEN = if BANK2 $b800 else $c800
    const uword CHARS = if BANK2 $b000 else $f800
    ; the VIC-II's memory pointers (screen and characters, in the bank):
    ; $3800 and $3000 in bank 2, $0800 and $3800 in bank 3
    const ubyte VMCSB_FONT = if BANK2 $ec else $2e
    ; CIA 2 port A bits 0 and 1, inverted: %01 is bank 2, %00 bank 3
    const ubyte BANK_BITS = if BANK2 %01 else %00
    ; how far the screen rows move
    const ubyte MOVE = msb(SCREEN) - $04
    ; the first custom character, and its reversed one
    const ubyte CUSTOM = $77

    ; the box lines, in the custom characters $77-$7f:
    ; corners (upper left, upper right, lower left, lower right), the
    ; horizontal line, the vertical line, the tees facing right and left,
    ; and a cross
    ubyte[9 * 8] BOX = [
        $00, $00, $00, $1f, $1f, $18, $18, $18,
        $00, $00, $00, $f8, $f8, $18, $18, $18,
        $18, $18, $18, $1f, $1f, $00, $00, $00,
        $18, $18, $18, $f8, $f8, $00, $00, $00,
        $00, $00, $00, $ff, $ff, $00, $00, $00,
        $18, $18, $18, $18, $18, $18, $18, $18,
        $18, $18, $18, $1f, $1f, $18, $18, $18,
        $18, $18, $18, $f8, $f8, $18, $18, $18,
        $18, $18, $18, $ff, $ff, $18, $18, $18
    ]

    ubyte old_vmcsb

    ; puts the font in place and shows it on the moved screen
    sub start() {
        ; (in bank 3 writes go to the RAM under the KERNAL ROM; reads would
        ; get the ROM, so the reversed half is made from the program's copy)
        sys.memcopy(&data, CHARS, 1024)
        uword src = &data
        uword dst = CHARS + 1024
        repeat 1024 {
            @(dst) = ~@(src)
            src++
            dst++
        }
        ; the three upper characters that are not the reverse of their lower
        ; ones: the clock ($e6), the memory chip ($ee) and shift ($ef)
        sys.memcopy(&data_e6, CHARS + $e6 * 8, 8)
        sys.memcopy(&data_ee, CHARS + $ee * 8, 16)
        uword custom = CHARS + (CUSTOM as uword) * 8
        ubyte i
        for i in 0 to len(BOX) - 1 {
            @(custom + i) = BOX[i]
            @(custom + $400 + i) = ~BOX[i]      ; $f7-$ff, reversed
        }
        old_vmcsb = c64.VMCSB
        set_bank(BANK_BITS)
        c64.VMCSB = VMCSB_FONT
        cbm.HIBASE = msb(SCREEN)
        move_rows(MOVE)
    }

    ; back to the screen at $0400 and the C64's font
    sub stop() {
        set_bank(%11)
        c64.VMCSB = old_vmcsb
        cbm.HIBASE = $04
        move_rows(256 - MOVE)       ; (back, modulo 256)
    }

    ; the VIC-II bank is CIA 2 port A bits 0 and 1, inverted: %11 is bank 0
    sub set_bank(ubyte bits) {
        c64.CIA2DDRA |= %00000011
        c64.CIA2PRA = (c64.CIA2PRA & %11111100) | bits
    }

    ; adds delta to the high byte of each of the 25 screen row addresses
    asmsub move_rows(ubyte delta @A) clobbers(A, X) {
        %asm {{
            sta  P8ZP_SCRATCH_B1
            ldx  #2*24+1
-           lda  txt.setchr._screenrows,x
            clc
            adc  P8ZP_SCRATCH_B1
            sta  txt.setchr._screenrows,x
            dex
            dex
            bpl  -
            rts
        }}
    }

    ; with overlays neither the screen nor the font may be in their window
    ; ($c000-$cfdf): the build stops if they are
    %asm {{
        .cerror p8_overlay_count > 0 && p8c_SCREEN < $cfe0 && p8c_SCREEN + $400 > $c000, "font: the screen is in the overlay window"
        .cerror p8_overlay_count > 0 && p8c_CHARS < $cfe0 && p8c_CHARS + $800 > $c000, "font: the characters are in the overlay window"
    }}

    ; oscii.fnt (after its 2-byte load address): the C64 OS character set
    ; with PETSCII's (no licence restrictions, its author's word,
    ; 2026-10-30).  The lower half, and the upper characters $e6, $ee and $ef.
data:
    %asmbinary "oscii.fnt", 2, 1024
data_e6:
    %asmbinary "oscii.fnt", 1842, 8        ; 2 + $e6 * 8
data_ee:
    %asmbinary "oscii.fnt", 1906, 16       ; 2 + $ee * 8
}
