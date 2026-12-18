%import xmem
%import xpages

;
; Where the page store (uilib_pagestore.p8) keeps its pages: in a kept
; region of extended memory (the REU on the C64 and the C128), through
; p8c's xmem and xpages (p8c's lib/docs/xmem.md).  From p8vi's
; src/c64xmem/pagemem_platform.p8 (commit 0b2f311), with these changes for
; uilib: the region's name and its number of pages are settings
; (region_name, pages), xmem is only set up here when the program has not
; done it (uilib.init() does in an extended memory build: setting it up
; again would drop its regions), a failure returns 0 pages instead of
; ending the program, and texts are not recovered after a reset
; (persistent is false; the headers' room is kept for when they are), and
; page 0 is at xpages.aligned() (a bank's start on the X16, where pages
; are used in place: the region is a page larger for it, and no main
; memory is needed for slots).
;
; The region is shared with whatever else uses xmem: overlays, uilib's
; saved screens, the program's own regions.  xpages copies a page into one
; of up to SLOTS cache slots in main RAM to be used, the least recently
; used written back first if it was changed.  Only the last page mapped is
; sure to stay in its slot.
;
uilib_pagemem {
    const uword NO_PAGE = $ffff
    ; bytes per page
    const uword PAGE_SIZE = 1024
    ; changed pages are copies that have to be written back
    const bool WRITE_BACK = true
    ; (a page can't fail to be written here)
    const bool CAN_FAIL = false
    const bool failed = false
    sub retry() -> bool {
        return true
    }
    ; most pages the page store has room for (uilib: 80, not p8vi's 255:
    ; its tables take 5 bytes of main memory a page, and 80 pages hold 64
    ; KB of text and the undo log and yank buffer)
    const ubyte MAX_PAGES = 80
    ; SCRATCH_SIZE bytes for the page store's buffers
    const uword SCRATCH_SIZE = 768
    uword scratch = memory("uilib_pagescratch", SCRATCH_SIZE, 0) as uword
    const ubyte SLOTS = 4
    const uword HEADER_SIZE = 1024
    ; the region's pages before page id 0: the two header slots
    const uword HEADER_PAGES = 2 * HEADER_SIZE / PAGE_SIZE

    ubyte[xpages.STATE] pages   ; xpages's state
    long region                 ; the kept region: headers, then the pages
    ; the pages are in extended memory (init() found them)
    bool in_reu
    ; texts are not looked for after a reset (p8vi's is true: its editor
    ; offers to recover them)
    const bool persistent = false

    ; the kept region's name in xmem (at most xmem.NAME_SIZE characters):
    ; set it before uilib.edit_init(), for a program's own name
    ^^ubyte region_name = "uilib_text"
    ; the pages it asks for, at most MAX_PAGES (set before edit_init()).
    ; The text has up to 64 KB of them (71 pages of 1 KB), and the yank
    ; buffer and the undo log the rest.  A region found from an earlier run
    ; keeps its size.
    ubyte pages_wanted = MAX_PAGES

    ; find the memory for the pages: a kept region in extended memory,
    ; with up to SLOTS pages of main RAM from start for the slots.
    ; returns how many pages there are (at most max_pages): 0 when there
    ; is no extended memory, no room in it, or less than a page of main
    ; RAM (then xmem.require() says what is missing).
    sub init(uword start, uword top, uword page_size, ubyte max_pages) -> uword {
        in_reu = false
        uword n = min(max_pages, pages_wanted)
        ubyte slots = SLOTS
        ; (where pages are used in place, xmem.MAPPED, xpages has no slots
        ; in main memory: start and top are not needed)
        if not xmem.MAPPED {
            if (top - start) / page_size < SLOTS
                slots = lsb((top - start) / page_size)
            if slots == 0
                return 0
        }
        if not xmem.present()
            void xmem.init()
        ; where pages are used in place, page 0 may be up to a page further
        ; on than the headers' end (xpages.aligned)
        ubyte spare = if xmem.MAPPED 1 else 0
        if xmem.present() {
            ; as many pages as there is room for, less the headers
            long room = xmem.free() / page_size
            if room < n + HEADER_PAGES + spare and room > HEADER_PAGES + spare
                n = lsw(room) - HEADER_PAGES - spare
        }
        region = xmem.keep(region_name, (n + HEADER_PAGES + spare) as long * page_size)
        if region == 0
            return 0
        if xmem.found {
            ; (an earlier run's: its size, which may differ)
            n = lsw(xmem.region_size / page_size) - HEADER_PAGES - spare
        } else {
            ; new: old bytes there must not look like a header
            xmem.fill(region, 2 * HEADER_SIZE, 0)
        }
        if n > max_pages
            n = max_pages
        xpages.make(&pages, xpages.aligned(region + 2 * HEADER_SIZE, page_size), n, page_size, start, slots)
        in_reu = true
        return n
    }

    ; the address of page id until the next map()
    uword last_id = NO_PAGE     ; the page mapped last
    uword last_addr             ; its address
    sub map(ubyte id) -> uword {
        if id != last_id {
            last_id = id
            last_addr = xpages.map(&pages, id)
        }
        return last_addr
    }

    ; copy count bytes from src to header slot h at offset, or (get) from
    ; there to dest
    sub header_put(ubyte h, uword offset, uword src, uword count) {
        if count != 0
            xmem.stash(src, region + h * HEADER_SIZE + offset, count)
    }

    sub header_get(ubyte h, uword offset, uword dest, uword count) {
        if count != 0
            xmem.fetch(dest, region + h * HEADER_SIZE + offset, count)
    }

    ; the page mapped last was written to
    sub changed() {
        xpages.changed(&pages)
    }

    ; write changed pages back to the REU
    sub sync() {
        xpages.sync(&pages)
    }
}
