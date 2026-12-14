%import textio
%import strings
%import uilib

; Widgets that stay on the screen, laid out like the lobby of a network
; game: a list of rooms, the chat in a text view and the line to type in,
; all at once.  The program reads the keys itself with pollkey() and gives
; each one to the widget that has the focus (list_step(), textview_step(),
; input_step()); between keys it would answer the network.  Tab moves the
; focus.  F3 and F5 stand for the network: a room opens, a room closes
; (list_set_items()), and each says so in the chat (textview_add(), which
; follows the chat's end).  F1 shows a message box, which is modal: its
; getkey() calls idle() while it waits (uilib_features.USE_IDLE), and
; the chat then says how often.  STOP/ESC on the list or the chat leaves.
main {
    uilib.Style style = [uilib.NULL, uilib.COLOR_LIGHT_GRAY, uilib.COLOR_RED, uilib.COLOR_DARK_GRAY, uilib.NULL]

    ; the rooms: some of the names, as many as are open
    uword[8] @nosplit room_names = [
        "lounge", "chess", "racing", "puzzles", "trivia", "cards", "quiz", "arcade"
    ]
    ubyte rooms = 4
    uilib.ListBox room_list = [&&room_names, 4, "Rooms", 0, 0, 0, 0, 0, 0, false]

    const uword CHAT_SIZE = if sys.target == 20 384 else 1024
    uilib.TextBuffer chat = [memory("chat", if uilib.XMEM 1 else CHAT_SIZE, 1), CHAT_SIZE, 0, 0]
    uilib.TextView chat_view = [&&chat, "Chat", 0, 0, 0, 0, 0, 0, false]

    str line = "?" * 32
    uilib.InputField line_field = [&&line, len(line) + 1, 0, 0, 0, 0]

    ; the widget that has the focus
    const ubyte FOCUS_LIST = 0
    const ubyte FOCUS_CHAT = 1
    const ubyte FOCUS_LINE = 2
    ubyte focus = FOCUS_LINE

    ; how often idle() ran while the message box waited
    uword idle_calls = 0

    str message = "?" * 48

    sub start() {
        uilib.init()
        defer uilib.done()
        if uilib.XMEM {
            void uilib.textbuf_open(&&chat, "chat", CHAT_SIZE)
            if not xmem.require() {
                txt.print("press a key")
                void uilib.getkey()
                return
            }
        }
        txt.lowercase()
        txt.cls()
        ubyte w = uilib.screen_width
        ubyte h = uilib.screen_height
        line[0] = 0

        ; the rooms on the left, the chat on the right, the line under them
        room_list.width = max(w / 3, 10)
        room_list.height = h - 3
        chat_view.col = room_list.width
        chat_view.width = w - room_list.width
        chat_view.height = h - 3
        uilib.fill(0, h - 3, w, uilib.SPACE, style.color, false)
        uilib.put(0, h - 3, uilib.screen_char('>'), style.color)
        line_field.col = 2
        line_field.row = h - 3
        line_field.width = w - 3
        line_field.color = style.color
        uilib.fill(0, h - 2, w, uilib.SPACE, style.color, false)
        uilib.draw_text(0, h - 2, "tab: next  f1: about", w, style.color, false)
        uilib.fill(0, h - 1, w, uilib.SPACE, style.color, false)
        uilib.draw_text(0, h - 1, "f3/f5: open/close a room", w, style.color, false)

        ; always on the screen: nothing kept under them
        void uilib.list_open(&&room_list, &&style, false)
        void uilib.textview_open(&&chat_view, &&style, true, false)
        uilib.textview_add(&&chat_view, &&style, "welcome to the lobby\n")
        focus_draw(true)

        repeat {
            ubyte key = uilib.pollkey()
            if key == 0 {
                network()
                continue
            }
            ubyte step = uilib.STEP_UNUSED
            when focus {
                FOCUS_LIST -> step = uilib.list_step(&&room_list, &&style, key)
                FOCUS_CHAT -> step = uilib.textview_step(&&chat_view, &&style, key)
                FOCUS_LINE -> step = uilib.input_step(&&line_field, key)
            }
            when step {
                uilib.STEP_DONE -> {
                    if focus == FOCUS_LIST
                        say("you joined ", room_names[room_list.selected])
                    else if focus == FOCUS_LINE and line[0] != 0 {
                        say("me: ", line)
                        line[0] = 0
                        focus_draw(true)
                    }
                }
                uilib.STEP_CANCEL -> {
                    if focus == FOCUS_LINE
                        focus_draw(true)        ; the line as it was
                    else if uilib.msg_box("Lobby", "Leave the lobby?", "&Yes|&No", &&style) == 0
                        break
                }
                uilib.STEP_UNUSED -> {
                    when key {
                        uilib.KEY_TAB -> {
                            focus_draw(false)
                            focus++
                            if focus > FOCUS_LINE
                                focus = FOCUS_LIST
                            focus_draw(true)
                        }
                        uilib.KEY_F1 -> about()
                        uilib.KEY_F3 -> {
                            if rooms < len(room_names) {
                                rooms++
                                rooms_changed("opened: ", room_names[rooms - 1])
                            }
                        }
                        uilib.KEY_F5 -> {
                            if rooms > 1 {
                                rooms--
                                rooms_changed("closed: ", room_names[rooms])
                            }
                        }
                    }
                }
            }
        }
        txt.cls()
    }

    ; draws the widget that has the focus as having it or not
    sub focus_draw(bool focused) {
        when focus {
            FOCUS_LIST -> uilib.list_draw(&&room_list, &&style, focused)
            FOCUS_LINE -> {
                if focused {
                    uilib.input_start(&&line_field)
                    uilib.input_draw(&&line_field, uilib.input_cursor, false)
                } else
                    uilib.input_draw(&&line_field, 255, false)
            }
        }
    }

    ; the network would be answered here, between keys
    sub network() {
    }

    ; the list of rooms changed while it was on the screen
    sub rooms_changed(str what, str name) {
        uilib.list_set_items(&&room_list, &&style, &&room_names[0], rooms, focus == FOCUS_LIST)
        say(what, name)
    }

    ; a line in the chat
    sub say(str text1, str text2) {
        void strings.copy(text1, message)
        void strings.append(message, text2)
        void strings.append(message, "\n")
        uilib.textview_add(&&chat_view, &&style, message)
    }

    sub about() {
        idle_calls = 0
        uilib.idle_routine = &count_idle
        void uilib.msg_box("About", "a lobby of widgets\nthat stay on the screen", "&Ok", &&style)
        uilib.idle_routine = uilib.NULL
        if uilib_features.USE_IDLE and idle_calls != 0
            say("the box called idle()", "")
    }

    sub count_idle() {
        idle_calls++
    }
}
