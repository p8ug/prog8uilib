; test/files/wtest.p8: a file written a piece at a time while other things
; go on (make test-write, tools/writetest.sh): between two pieces another
; file is read and text is printed, and the drive's status is asked
; (write_file_check()); then the file is added to (write_file_append()),
; and a file that is not there is made by it.  Each check prints "ok" or
; "fail" and its name; "done" at the end.  On a disk with a sequential
; file "other" of 300 bytes and a file "filler" that leaves 8 blocks, in
; VICE with a 1541.
%import textio
%import strings
%import uilib
%import uilib_files
%zeropage basicsafe

main {
    ubyte failures = 0
    ubyte[200] buffer
    ^^ubyte back = memory("back", 400, 1)

    sub start() {
        uilib.init()
        txt.lowercase()
        txt.cls()
        ubyte i
        for i in 0 to len(buffer) - 1
            buffer[i] = 'a' + i % 26

        ; three pieces, with a file read and text printed between them
        uilib.write_file_open("piece")
        check("opened", uilib.write_ok)
        uilib.write_file_bytes(&buffer, 100)
        uword got = uilib.read_file("other", back, 400)
        check("other read between pieces", got == 300)
        txt.print("printed between pieces\n")
        uilib.write_file_bytes(&buffer + 100, 100)
        check("check", uilib.write_file_check())
        txt.print("and again\n")
        uilib.write_file_bytes(&buffer, 50)
        check("closed", uilib.write_file_close())
        got = uilib.read_file("piece", back, 400)
        check("all of it", got == 250)
        check("the first piece", back[0] == 'a' and back[99] == 'a' + 99 % 26)
        check("the second", back[100] == 'a' + 100 % 26 and back[199] == 'a' + 199 % 26)
        check("nothing printed in it", back[200] == 'a' and back[249] == 'a' + 49 % 26)

        ; added to
        uilib.write_file_append("piece")
        check("append opened", uilib.write_ok)
        uilib.write_file_bytes(&buffer, 30)
        check("append closed", uilib.write_file_close())
        got = uilib.read_file("piece", back, 400)
        check("appended", got == 280)
        check("at the end", back[249] == 'a' + 49 % 26 and back[250] == 'a' and back[279] == 'a' + 29 % 26)

        ; a file that is not there: made
        uilib.write_file_append("new")
        uilib.write_file_bytes(&buffer, 10)
        check("append made it", uilib.write_file_close())
        got = uilib.read_file("new", back, 400)
        check("made", got == 10)

        ; replaced
        uilib.write_file_open("piece")
        uilib.write_file_bytes(&buffer, 5)
        check("replaced closed", uilib.write_file_close())
        got = uilib.read_file("piece", back, 400)
        check("replaced", got == 5)

        ; a full disk (a file "filler" leaves a few blocks): write_file_check()
        ; says so before the end, and the close too
        uilib.write_file_open("full")
        bool full = false
        repeat 30 {
            uilib.write_file_bytes(&buffer, len(buffer))
            if not uilib.write_file_check() {
                full = true
                break
            }
        }
        check("full before the end", full)
        check("full at the close", not uilib.write_file_close())
        txt.print(uilib.file_error())
        txt.nl()

        if failures == 0
            txt.print("done\n")
        else
            txt.print("failed\n")
        repeat {
        }
    }

    sub check(str name, bool good) {
        if good
            txt.print("ok ")
        else {
            txt.print("fail ")
            failures++
        }
        txt.print(name)
        txt.nl()
    }
}
