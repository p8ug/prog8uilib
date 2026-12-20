; uilib for the plus4.
%import uilib_cbm
%import uilib_cbm_cells
%import uilib_colors_c64

uilib {
%option merge
    alias text_color = cbm.COLOR

    ; bytes for the screen under menus and dialogs
    const uword SAVE_SIZE = 2048
    ; what the save buffer keeps of a cell's colour: a byte
    const ubyte SAVE_COLORS = 2
    ; the screen and its colours (TED's attributes: luminance and colour)
    ; are in the CPU's memory, where the KERNAL has them.  (No extended
    ; memory here yet: the screen under menus is in the save buffer.)
    const bool SCREEN_IN_MEMORY = true
    const uword SCREEN_RAM = $0c00
    const uword COLOR_RAM = $0800

    ; The function keys type a string each, "GRAPHIC" for F1 and so on.
    ; Make each string one character, the key's code on the C64, so that
    ; getkey() sees KEY_F1 .. KEY_F8.  The KERNAL keeps the strings' lengths
    ; at $055f and the strings after them, at $0567; the keys are in the
    ; order F1, F2, F3, F4, F5, F6, F7, HELP (F8).
    ; They stay so when the program ends.
    ubyte[8] fkey_codes = [KEY_F1, KEY_F2, KEY_F3, KEY_F4, KEY_F5, KEY_F6, KEY_F7, KEY_F8]

    ; the modifier keys held now, as MOD_ bits: the KERNAL's SHFLAG has
    ; shift, C= and CTRL in the same bits
    sub key_modifiers() -> ubyte {
        return cbm.SHFLAG & (MOD_SHIFT | MOD_CBM | MOD_CTRL)
    }

    ; C= and a menu's hotkey opens it
    const ubyte MENU_MODS = MOD_CBM
    ; the name of the C= key in a menu's shortcut ("c=x")
    str MOD_CBM_LABEL = "c="

    ; shift with a cursor key selects: there are four cursor keys.  Shifted,
    ; the KERNAL gives them as $ce, $cc, '<' and ']' (no other key gives
    ; those), which shift_cursor() turns back into the cursor keys
    const bool SHIFT_SELECTS = true
    sub shift_cursor(ubyte key) -> ubyte {
        when key {
            $ce -> return KEY_DOWN
            $cc -> return KEY_UP
            '<' -> return KEY_LEFT
            ']' -> return KEY_RIGHT
        }
        return key
    }
    ; is there a drive (any device) with this number?  LISTEN, a secondary
    ; address and UNLISTEN: the KERNAL sets "device not present" in the
    ; status when none answers.  (Not CHKIN: it waits for ever on the
    ; serial bus without a device.)
    sub drive_present(ubyte device) -> bool {
        cbm.STATUS = 0
        cbm.LISTEN(device)
        cbm.SECOND($6f)         ; channel 15
        cbm.UNLSN()
        return cbm.STATUS & $80 == 0
    }

    ; the top of the main memory a program may use after its end
    ; (sys.progend()): the I/O at $fd00, with the ROMs switched out (the
    ; library's plus4ram target, which the Makefile builds with); $8000,
    ; where the ROMs are (the plus4 target).  (TED's $ff13 bit 0: the ROMs
    ; are read from $8000 up.)
    sub ram_top() -> uword {
        if @($ff13) & 1 != 0
            return $8000
        return $fd00
    }

    ; no mouse: its routines do nothing (uilib.p8's "the mouse")
    const bool HAS_MOUSE = false
    sub mouse_show(bool on) {
    }
    sub mouse_read() -> ubyte, ubyte, ubyte, byte, ubyte {
        return 0, 0, 0, 0, 0
    }


    sub init_platform() {
        ubyte i
        for i in 0 to len(fkey_codes) - 1 {
            @($055f + i) = 1
            @($0567 + i) = fkey_codes[i]
        }
    }
}
