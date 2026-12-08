# What uilib needs from a shared REU library

**Status (2026-12-08):** the compiler's library now has `reu`, `xmem` and
`xrects` (its `lib/docs/reu.md` and `xmem.md`), which cover requirements
1 to 4 and 7 below, with `xmem` on every machine (`AVAILABLE` false where
there is no extended memory).  uilib uses them for step 1, the save
stack, when `uilib_features.USE_XMEM` is true (see the README).  Still
open: 5 (the C128's 80 columns in VDC RAM) and 6 (the X16's and the
MEGA65's memory behind `xmem`).  The rest of this document is the
requirements as they were written.

uilib is the text UI library (windows, menus, dialogs, lists, text
views).  This document lists what it would want from one shared library
for the REU (and other extended memory), so that several libraries and
the compiler can use the REU together.  It is one project's requirements,
written to be collected with the others' (the editor's page store,
sockets, the gap buffer, overlays).

The editor's `docs/XMEM-DESIGN.md` and `docs/REU.md` describe what exists
now: `reu.detect()` (finding the size without writing), `reu.cmd()`, and
the page store with its cache slots.  This document doesn't repeat them.

## What uilib would keep in the REU

| Use | Size | How it is used | Step |
|---|---|---|---|
| Save stack: the screen under menus, dialogs and lists | 2 bytes per cell: 2,000 for a 40x25 screen; 8 levels = 16 KB | a stack: pushed and popped in order, one rectangle at a time | 1 |
| Text view and log text | what the program wants (KB to hundreds of KB) | pages, read a line at a time; the log appends and drops its oldest lines | 2 |
| File picker's file names | 2 KB now (128 names); could be more | an array of short strings, a screenful fetched at a time | 2 |
| Window buffers, for compositing | 2 bytes per cell of each window; a full screen layer is 2,000 bytes | rectangles copied to the screen back to front | 3 |

Only step 1 is planned soon.  It takes 2.5 KB out of main RAM (the 2 KB
save buffer, and the code that reads the screen a cell at a time), and it
makes menus faster.

## What uilib does with no REU

Decided: an REU build of a program stops at startup if there is no REU,
or if it is too small, and says what it needs, e.g.:

    this program needs an REU of at least 128 KB

The size comes from what the program and its libraries reserved (below).
A build without REU support (the `c64` target, not `c64reu`) keeps
everything in main RAM, as now.

## Requirements

### 1. Reserving REU memory by name

- **Named regions, laid out when the program is compiled**, like
  `memory("name", size, align)` for main RAM:

      reu_memory("uilib_save", 16384, 256)    ; or a library routine

  The compiler (or the library, at link time) gives each region a fixed
  REU address, so using one costs nothing when the program runs: the
  address is a constant.
- **A total**, as a constant, for the startup check: the program (or the
  library's start-up code) compares it with the size found.
- **A list of who uses what**, in the map file or a report: region name,
  owner (library), address, size.  This is what tells you which library
  uses which part of the REU.
- Optional: **regions that keep their contents across runs** (the
  editor's recovery headers) are marked as such, so that the next program
  run (e.g. the make tool started after the editor) does not overwrite
  them.  uilib's regions are all scratch: it doesn't care what is in them
  at startup, and nobody needs them after it exits.

### 2. Finding the REU

- `present() -> bool` and `size_kb() -> uword` (or the number of 64 KB
  banks), found once and remembered.  Finding it must not change the
  REU's memory, as `reu.detect()` does now: another program's
  persistent region may be there.
- `require(kb) -> bool`, or one standard routine that checks the total
  and prints the message above.  Every program would then say the same
  thing in the same way.

### 3. Copying

- **stash** (main RAM to REU), **fetch** (REU to main RAM) and **swap**,
  with the REU address as a 24-bit value (a `long`, or bank + `uword`),
  and the main RAM address as `^^ubyte`.
- **Copying from and to I/O**: uilib's main use is copying screen rows
  from screen RAM (`$0400`) and colour RAM (`$D800`).  The library must
  leave I/O switched in for the transfer (or say that the caller must).
- **Rectangles** (the most useful routine for uilib): copy height rows of
  width bytes, with a step of stride bytes between the rows in main RAM,
  to (or from) consecutive bytes in the REU:

      stash_rect(^^ubyte c64addr, ubyte width, ubyte height, uword stride, long reuaddr)
      fetch_rect(^^ubyte c64addr, ubyte width, ubyte height, uword stride, long reuaddr)

  The REU's address goes on by itself after each row, so only the main
  RAM address and the length change for each row: in assembly that is a
  few register writes per row.  uilib would call it twice per rectangle,
  once for the characters and once for the colours.
- **Fill**: set length bytes of main RAM to one value (the REU's fixed
  address mode with one byte in the REU), to clear a window or a row
  quickly.  Useful but not needed.
- Transfers that cross a 64 KB REU bank should either work, or the
  library should say that a region never crosses one (alignment).

### 4. Interrupts

- uilib only uses the REU from the main program, never from an
  interrupt.
- If another library uses it from an interrupt (sockets, music), the
  shared library needs a rule: either transfers are made with interrupts
  off, or the interrupt routine saves and restores the REU's registers.
  Otherwise a transfer in the interrupt can break one that the main
  program is setting up.

### 5. The C128

- The same routines, with the C128's bank for the main RAM address (the
  MMU's configuration); uilib's screen and colour RAM are in bank 0 with
  I/O in.
- **80 columns**: the screen is in the VDC's RAM, which the REU can't
  reach.  For uilib the VDC's own RAM (16 or 64 KB, with its block copy)
  is the natural place for the save stack.  So the C128 80-column
  version wants the same interface backed by VDC RAM, and no REU at
  all.

### 6. One interface for all extended memory

uilib's own code wants to call the same routines on every machine and
not know what is behind them.  The editor already calls this `xmem`:

| Machine | Behind `xmem` |
|---|---|
| C64, C128 40 columns | REU |
| C128 80 columns | VDC RAM (screen side) |
| Commander X16 | banked RAM (`$A000` window) |
| MEGA65 | attic RAM / extra banks, with DMA |
| GeoRAM, others | their own windows |

The machines differ, so the interface is copies between main RAM and an
extended address, not a pointer into extended memory.  On the X16,
banked RAM can be used in place, so "map this page" can be a pointer to
it with no copy.

### 7. A constant for feature switches

- A constant that says whether the build has extended memory, e.g.
  `xmem.AVAILABLE` (a `const bool`), so that uilib writes
  `if xmem.AVAILABLE and ...` and the code is folded out of the builds
  without it (as in the editor's `docs/FEATURE-SWITCHES.md`).
- uilib would then not need its own `c64reu` target directory: the
  compiler's target (or the library's) says whether the REU is there.

## What uilib does not need

- **Persistence and recovery**: its regions are scratch.
- **Its own dynamic allocation** at run time: everything is reserved
  when the program is compiled.  A window buffer for compositing (step 3)
  might want allocation at run time later; until then a fixed pool,
  reserved by name, will do.
- **Direct access to the REU's registers** or its command bits: the
  routines above are enough.

## Testing

uilib tests with VICE: `x64sc -reu -reusize 128` (or 256, 512, ...) and
without `-reu` for the "needs an REU" message, and the same with
`x128`.  A shared library should be testable the same way, with a
small program for each size.
