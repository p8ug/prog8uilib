# The text store

These files are p8vi's text store, its gap buffer, copied unchanged from
p8vi (`src/`, commit `0b2f311`): `buffer.p8`, `gapbuffer.p8`,
`postype.p8`, `fastmem.p8` and each machine's `fastmem_platform.p8`.
Only `f256/fastmem_platform.p8` is uilib's own (p8vi has no F256 build).
p8vi's `docs/TEXT-STORE.md` describes them.

They are in a directory of their own so that they can become a p8lib
library of their own later, which uilib and p8vi would both depend on:
then this directory goes, and `p8lib.toml` names the library instead.
Until then, change them in p8vi and copy them here again.

`uilib_edit` (`src/uilib_edit.p8`) edits a text in the store.  A program
that imports it has to give the number of marks, at least
`uilib.EDIT_MARKS`:

    main {
        const ubyte BUFFER_MARKS = uilib.EDIT_MARKS
    }

The store's blocks are `buffer`, `pos` and `fastmem`: a program that
uses `uilib_edit` cannot have blocks of those names.
