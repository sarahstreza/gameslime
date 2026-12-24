; Texts from the quest file: fetched from its asset, with their slots filled in.

RAW_SIZE      = 484                   ; the longest text, and a little more
SPEECH_SIZE   = 700                   ; room for what stands in its slots
SHORT_SIZE    = 26                    ; a name or a choice

        .var raw_text, RAW_SIZE
        .var speech, SPEECH_SIZE
        .var short_text, SHORT_SIZE
        .var text_record, COPY_RECORD_SIZE
        .var about_job, 2             ; the held job whose place, pay and so on fill the slots
        .var hail_price, 2            ; and what fills {price}

.far start_speech:
        mov  r0, #MEM_ASSET
        st   [text_record + COPY_SOURCE], r0
        mov  r0, #MEM_RAM
        st   [text_record + COPY_DEST], r0
        movw w0, #quest_text
        stw  [text_record + COPY_ID], w0
        retf

; Copy part of the texts. In: w0 = offset, w1 = where to, w2 = the most bytes.
fetch:
        pushw w3
        stw  [text_record + COPY_FIRST], w0
        stw  [text_record + COPY_TO], w1
        movw w3, #count(quest_text)   ; not past the end
        subw w3, w0
        cmpw w3, w2
        jleu @end
        movw w3, w2
@end:   stw  [text_record + COPY_COUNT], w3
        movw w0, #text_record
        stw  [COPY], w0
        popw w3
        ret

; Get a name or a choice, which has no slots. In: w0 = offset. Out: w0 = it, in work RAM.
get_short:
        pushw w2
        movw w1, #short_text
        movw w2, #SHORT_SIZE
        call fetch
        movw w0, #short_text
        popw w2
        ret

; Get a text of any length, with its slots filled. In: w0 = offset. Out: w0 = it, in work RAM.
get_speech:
        pushw w0
        movw w0, #speech
        stw  [message_end], w0
        movw w0, #speech + SPEECH_SIZE - 1
        stw  [message_limit], w0
        popw w0
        call add_quest_text
        movw w0, #speech
        ret

; Add a text to the message, or to whatever `message_end` points into. In: w0 = offset.
add_quest_text:
        pushw w2
        movw w1, #raw_text
        movw w2, #RAW_SIZE
        call fetch
        movw w2, #raw_text
@next:  ld   r0, [w2]
        test r0, r0
        jeq  @done
        cmp  r0, #8
        jltu @slot
        ldw  w1, [message_end]
        pushw w0
        ldw  w0, [message_limit]
        cmpw w0, w1
        popw w0
        jeq  @done
        st   [w1], r0
        addw w1, #1
        stw  [message_end], w1
        jmp  @on
@slot:  call add_slot
@on:    addw w2, #1
        jmp  @next
@done:  ldw  w1, [message_end]
        mov  r0, #0
        st   [w1], r0
        popw w2
        ret

; Add what stands for a slot. In: r0 = its byte, as in docs/QUESTS.md.
add_slot:
        pushw w2
        pushw w3
        ldw  w2, [about_job]
        sub  r0, #1
        jeq  @place
        sub  r0, #1
        jeq  @system
        sub  r0, #1
        jeq  @pay
        sub  r0, #1
        jeq  @tons
        sub  r0, #1
        jeq  @cargo
        sub  r0, #1
        jeq  @ship
        ldw  w0, [hail_price]
        jmp  @credits
@place: ld   r0, [w2+HELD_PLACE]
        callf add_place_name
        jmp  @done
@system:
        ld   r0, [w2+HELD_PLACE]
        call place_system
        callf add_system_name
        jmp  @done
@pay:   ldw  w0, [w2+HELD_PAY]
@credits:
        call add_message_number
        movw w0, #@unit
        jmp  @add
@tons:  ldw  w0, [w2+HELD_KEY]        ; the task knows them even when they are gone
        call find_task
        ld   r0, [w0+TASK_TONS]
        ext  w0, r0
        call add_message_number
        jmp  @done
@cargo: ldw  w0, [w2+HELD_KEY]
        call find_task
        ldw  w0, [w0+TASK_CARGO]
        jmp  @short
@ship:  ldw  w0, [w2+HELD_KEY]
        call find_task
        ldw  w0, [w0+TASK_SHIP]
@short: call get_short
@add:   call add_message
@done:  popw w3
        popw w2
        ret
@unit:  .byte " cr", 0

; Show a line of radio in flight. In: r0 = RADIO_ and its name, r1 = which of the pilot's jobs it is
; about.
.far say_job_radio:
        push r0
        mov  r0, r1
        call held_job
        stw  [about_job], w0
        pop  r0
        callf say_radio
        retf

; The same for a line that is not about a job. In: r0 = RADIO_ and its name.
.far say_radio:
        push r0
        call start_message
        pop  r0
        cmp  r0, #RADIO_BOUNTY_FOUND
        jne  @short
        push r0
        call raise_message
        pop  r0
@short:
        call radio_text
        call add_quest_text
        mov  r0, #SOUND_ALERT
        call play_sound
        retf

; In: r0 = RADIO_ and its name. Out: w0 = its text's offset.
radio_text:
        ext  w0, r0
        shlw w0, #1
        addw w0, #quest_radio
        ldw  w0, [w0]
        ret

; The name of the ship that one of the pilot's jobs is about. In: r0 = which job.
; Out: w0 = it, in work RAM.
.far job_ship_name:
        call held_job
        ldw  w0, [w0+HELD_KEY]
        call find_task
        ldw  w0, [w0+TASK_SHIP]
        call get_short
        retf
