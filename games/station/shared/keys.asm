; Keys that were pressed, in a line of their own, so that they are safe while a program is busy.
;
; `on_keys` is the handler for the keyboard interrupt. A program with a handler of its own calls
; `take_keys` there. It also has `wait_for_key`, which `read_key` calls while there is none.

        .include "screen.asm"

KEYS_WAITING = 64                       ; events that fit, a power of 2

KEY_EVENT_CODE = 0
KEY_EVENT_CHAR = 2

        .var key_events, KEYS_WAITING * 4
        .var keys_in, 2                 ; events that have ever come
        .var keys_out, 2                ; and those that `read_key` took
        .var keys_break, 2              ; how often Control and C were pressed

on_keys:
        pushp p0
        pushp p1
        pushp p2
        call take_keys
        popp p2
        popp p1
        popp p0
        reti

; Move events from the machine into the line. A letter with Control types 1 to 26 and has no key.
take_keys:
@next:  ldw  r0, [KEY_COUNT]
        test r0, r0
        jeq  @done
        ldw  r0, [KEY_CODE]
        ldw  r1, [KEY_CHAR]
        ldw  r2, [KEY_MODIFIERS]
        mov  r4, #1
        stw  [KEY_NEXT], r4
        test r0, #KEY_RELEASED
        jne  @next
        test r2, #MODIFIER_CONTROL
        jeq  @plain
        mov  r2, r1
        or   r2, #$20                   ; a small letter
        sub  r2, #'a' - 1
        cmp  r2, #26
        jgtu @plain
        test r2, r2
        jeq  @plain
        mov  r1, r2
        mov  r0, #0
        cmp  r1, #3
        jne  @plain
        ldw  r2, [keys_break]
        add  r2, #1
        stw  [keys_break], r2
@plain: ldw  r4, [keys_in]
        ldw  r2, [keys_out]
        sub  r2, r4
        neg  r2
        cmp  r2, #KEYS_WAITING
        jgeu @next                      ; full, so this one is lost
        mov  r2, r4
        add  r4, #1
        stw  [keys_in], r4
        and  r2, #KEYS_WAITING - 1
        ext  p1, r2
        shlp p1, #2
        addp p1, #key_events
        stp  [p1], p0
        jmp  @next
@done:  ret

; Wait for a key to be pressed.
; Out: r0 = its number, 0 for a character without a key, r1 = its character, or 0.
read_key:
@wait:  ldw  r2, [keys_out]
        ldw  r3, [keys_in]
        cmp  r2, r3
        jne  @take
        call wait_for_key
        jmp  @wait
@take:  mov  r3, r2
        add  r3, #1
        and  r2, #KEYS_WAITING - 1
        ext  p2, r2
        shlp p2, #2
        addp p2, #key_events
        ldp  p0, [p2]
        and  r0, #KEY_NUMBER
        stw  [keys_out], r3
        ret

; Out: r0 = how many events `read_key` can take without waiting.
keys_ready:
        ldw  r0, [keys_in]
        ldw  r1, [keys_out]
        sub  r0, r1
        ret
