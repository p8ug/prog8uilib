; uilib for the PET.  It has no colours: textio ignores them.
%import uilib_cbm
%import uilib_cbm_cells

uilib {
%option merge
    const ubyte text_color = 0

    const ubyte COLOR_BLACK = 0
    const ubyte COLOR_WHITE = 0
    const ubyte COLOR_RED = 0
    const ubyte COLOR_CYAN = 0
    const ubyte COLOR_PURPLE = 0
    const ubyte COLOR_GREEN = 0
    const ubyte COLOR_BLUE = 0
    const ubyte COLOR_YELLOW = 0
    const ubyte COLOR_ORANGE = 0
    const ubyte COLOR_BROWN = 0
    const ubyte COLOR_PINK = 0
    const ubyte COLOR_DARK_GRAY = 0
    const ubyte COLOR_DARK_GREY = 0
    const ubyte COLOR_GRAY = 0
    const ubyte COLOR_GREY = 0
    const ubyte COLOR_LIGHT_GREEN = 0
    const ubyte COLOR_LIGHT_BLUE = 0
    const ubyte COLOR_LIGHT_GRAY = 0
    const ubyte COLOR_LIGHT_GREY = 0

    ; bytes for the screen under menus and dialogs
    const uword SAVE_SIZE = 1024
    ; what the save buffer keeps of a cell's colour: none: the machine has no colours
    const ubyte SAVE_COLORS = 0
    ; (no extended memory here yet: the screen under menus is in the save
    ; buffer)
    const bool SCREEN_IN_MEMORY = false
    const uword SCREEN_RAM = 0
    const uword COLOR_RAM = 0

    ; the modifier keys held now: the PET has no C= or CTRL key
    sub key_modifiers() -> ubyte {
        return 0
    }

    ; no C= key: a menu's hotkey alone opens it
    const ubyte MENU_MODS = 0
    ; the name of the C= key in a menu's shortcut ("c=x")
    str MOD_CBM_LABEL = "c="

    ; shift with a cursor key does not select here: shift turns the two
    ; cursor keys around (left shift and right shift apart would need a
    ; keyboard scanner)
    const bool SHIFT_SELECTS = false
    sub shift_cursor(ubyte key) -> ubyte {
        return key
    }
    ; is there a drive (any device) with this number?  The PET's KERNAL has
    ; no LISTEN in its jump table: the command channel is opened and taken
    ; as input, and the IEEE-488 bus says "device not present" in the
    ; status when none answers.
    sub drive_present(ubyte device) -> bool {
        cbm.STATUS = 0
        cbm.SETNAM(0, "")
        cbm.SETLFS(15, device, 15)
        void cbm.OPEN()
        void cbm.CHKIN(15)
        bool present = cbm.STATUS & $80 == 0
        cbm.CLRCHN()
        cbm.CLOSE(15)
        return present
    }

    ; the top of the main memory a program may use after its end
    ; (sys.progend()): the compiler's memtop (the screen)
    sub ram_top() -> uword {
        return $8000
    }


    ; no mouse: its routines do nothing (uilib.p8's "the mouse")
    const bool HAS_MOUSE = false
    sub mouse_show(bool on) {
    }
    sub mouse_read() -> ubyte, ubyte, ubyte, byte, ubyte {
        return 0, 0, 0, 0, 0
    }

    ; what the machine needs before the library is used: nothing
    sub init_platform() {
    }
}
