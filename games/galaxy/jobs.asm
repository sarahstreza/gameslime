; Jobs: who offers them, what they pay, and what becomes of them. What there is to do and say is in
; quests.yaml, which the assembler turns into the tables here. docs/QUESTS.md has their layout.
;
; A task is a row of `quest_jobs`. A held job is a task that the pilot has taken, or could take:
; HELD_KEY and what follows, in pilot.asm.

BAR_NAME      = 2                     ; the columns of `quest_bars` that the game uses
BAR_KEEPER    = 4
BAR_SAYS      = 6
BAR_FRIENDS   = 8
BAR_ENEMIES   = 10

PERSON_NAME   = 0                     ; of `quest_people`
PERSON_ABOUT  = 2
PERSON_SAYS   = 4
PERSON_BARS   = 6
PERSON_FACE   = 8

TASK_KEY      = 0                     ; and of `quest_jobs`
TASK_KIND     = 2
TASK_FROM     = 3
TASK_ONCE     = 4
TASK_TONS     = 5
TASK_PAY      = 6
TASK_PER_JUMP = 8
TASK_STANDING = 10
TASK_NEEDS    = 14
TASK_AFTER    = 18
TASK_TO       = 22
TASK_HULL     = 24
TASK_SIDE     = 25
TASK_FOES     = 26
TASK_FOE_SIDE = 27
TASK_TITLE    = 28
TASK_CARGO    = 30
TASK_SHIP     = 32
TASK_OFFER    = 34
TASK_ASK      = 36
TASK_YES      = 44
TASK_NO       = 46
TASK_TAKEN    = 48
TASK_DONE     = 50
TASK_FAILED   = 52

NEEDS_NOTHING = -128
END_OF_PLACES = 255

SEATS         = 3
SEAT_PERSON   = 0                     ; the number of who sits there, or NOBODY
SEAT_JOB      = 1                     ; a held job they offer. Its key is 0 if they have none
SEAT_SIZE     = 1 + HELD_SIZE
NOBODY        = 255
        .var seats, SEATS * SEAT_SIZE
        .var seats_filled, 1          ; 0 until the bar of this visit has been looked at
        .var seat_seed, 2             ; seat_random's own
        .var seat_found, 1            ; fill_seats' own: how many people could be here

; ---- Finding rows

; In: w0 = a job's key. Out: w0 = its task, or 0 if the quest file no longer has it.
find_task:
        pushw w2
        movw w1, #quest_jobs
        mov  r4, #QUEST_JOBS
@next:  pushw w1
        ldw  w1, [w1]
        cmpw w0, w1
        popw w1
        jeq  @found
        addw w1, #QUEST_JOBS_SIZE
        sub  r4, #1
        jne  @next
        movw w1, #0
@found: movw w0, w1
        popw w2
        ret

; In: r0 = which of the pilot's jobs. Out: w0 = it.
held_job:
        ext  w0, r0
        shlw w0, #3
        addw w0, #pilot + PILOT_JOBS
        ret

; In: r0 = person. Out: w0 = their row.
person_row:
        mov  r1, #QUEST_PEOPLE_SIZE
        mul  w0, r0, r1
        addw w0, #quest_people
        ret

; Out: w0 = the row of the bar where the pilot landed, or 0 if there is none.
bar_row:
        ld   r2, [pilot + PILOT_PLACE]
        mov  r3, #QUEST_BARS
        movw w0, #quest_bars
@next:  push r4
        ld   r4, [w0]
        cmp  r4, r2
        pop  r4
        jeq  @done
        addw w0, #QUEST_BARS_SIZE
        sub  r3, #1
        jne  @next
        movw w0, #0
@done:  ret

.far has_bar:                         ; Out: Z=1 if there is no bar where the pilot landed
        call bar_row
        cmpw w0, #0
        retf

; In: r0 = system. Out: r0 = jumps from the pilot's to it.
jumps_to:
        ld   r1, [course_to]          ; plan a course there, then put the real one back
        push r1
        ld   r1, [course_next]
        push r1
        ld   r1, [course_jumps]
        push r1
        st   [course_to], r0
        callf plan_route
        pop  r1
        st   [course_jumps], r1
        pop  r1
        st   [course_next], r1
        pop  r1
        st   [course_to], r1
        ld   r0, [pilot + PILOT_SYSTEM]
        ext  w0, r0
        addw w0, #hops
        ld   r0, [w0]
        ret

; ---- Who is here, and what they want

; Numbers that depend only on the day and the place, so that leaving and coming back does not change
; who is in a bar. In: r0 = a limit. Out: r0 = a number below it. Changes w1.
seat_random:
        push r0
        ldw  w0, [seat_seed]          ; "xorshift": every number but 0 comes up once
        movw w1, w0
        shlw w1, #7
        xor  r0, r2
        xor  r1, r3
        movw w1, w0
        shrw w1, #9
        xor  r0, r2
        xor  r1, r3
        movw w1, w0
        shlw w1, #8
        xor  r0, r2
        xor  r1, r3
        stw  [seat_seed], w0
        pop  r2
        mul  w0, r0, r2
        mov  r0, r1
        ret

; Choose who sits in the bar, and what each of them offers.
fill_seats:
        pushw w2
        pushw w3
        ldw  w0, [pilot + PILOT_DAY]
        mov  r2, #57
        mul  w1, r0, r2
        ld   r0, [pilot + PILOT_PLACE]
        mov  r1, #181
        mul  w0, r0, r1
        addw w0, w1
        addw w0, #1
        jne  @seed
        movw w0, #1
@seed:  stw  [seat_seed], w0
        mov  r0, #100                 ; similar seeds start with similar numbers
        call seat_random
        mov  r0, #100
        call seat_random
        mov  r0, #1
        st   [seats_filled], r0
        mov  r0, #NOBODY
        st   [seats + SEAT_PERSON], r0
        st   [seats + SEAT_SIZE + SEAT_PERSON], r0
        st   [seats + SEAT_SIZE * 2 + SEAT_PERSON], r0

; Everyone who comes to this bar has the same chance of a seat.
        mov  r0, #0
        st   [seat_found], r0
        mov  r6, #0
@person:
        mov  r0, r6
        call person_row
        ldw  w0, [w0+PERSON_BARS]
        call comes_here
        jne  @other
        ld   r0, [seat_found]
        mov  r7, r0
        add  r0, #1
        st   [seat_found], r0
        cmp  r7, #SEATS
        jltu @sit
        call seat_random
        mov  r7, r0
        cmp  r7, #SEATS
        jgeu @other
@sit:   mov  r0, r7
        call seat_row
        st   [w0+SEAT_PERSON], r6
@other: add  r6, #1
        cmp  r6, #QUEST_PEOPLE
        jne  @person
        mov  r0, #3                   ; sometimes a seat stays empty
        call seat_random
        test r0, r0
        jne  @offers
        mov  r0, #SEATS
        call seat_random
        call seat_row
        mov  r2, #NOBODY
        st   [w0+SEAT_PERSON], r2

@offers:
        mov  r6, #0
@seat:  mov  r0, r6
        call seat_row
        movw w2, w0
        call offer_job
        add  r6, #1
        cmp  r6, #SEATS
        jne  @seat
        popw w3
        popw w2
        ret

; In: r0 = seat. Out: w0 = its row.
seat_row:
        mov  r1, #SEAT_SIZE
        mul  w0, r0, r1
        addw w0, #seats
        ret

; In: w0 = a list of places, or 0 for all. Out: Z=1 if the pilot's is among them.
comes_here:
        cmpw w0, #0
        jeq  @done
        ld   r2, [pilot + PILOT_PLACE]
        push r4
@next:  ld   r4, [w0]
        cmp  r4, r2
        jeq  @end
        addw w0, #1
        cmp  r4, #END_OF_PLACES
        jne  @next
        cmp  r4, #0                   ; Z=0
@end:   pop  r4
@done:  ret

; Choose one of the jobs that whoever sits in a seat could offer now. In: w2 = seat.
offer_job:
        pushw w2
        pushw w3
        movw w0, #0
        stw  [w2+SEAT_JOB + HELD_KEY], w0
        mov  r6, #0                   ; how many there are so far
        movw w3, #quest_jobs
        movw w0, #0
        stw  [offered_task], w0
        st   [offered_count], r0
        mov  r0, #QUEST_JOBS
@next:  push r0
        ld   r0, [w3+TASK_FROM]
        ld   r1, [w2+SEAT_PERSON]
        cmp  r0, r1
        jne  @other
        call can_offer
        jne  @other
        ld   r0, [offered_count]
        add  r0, #1
        st   [offered_count], r0
        call seat_random
        test r0, r0
        jne  @other
        stw  [offered_task], w3
@other: addw w3, #QUEST_JOBS_SIZE
        pop  r0
        sub  r0, #1
        jne  @next
        ldw  w3, [offered_task]
        cmpw w3, #0
        jeq  @done
        call make_offer
@done:  popw w3
        popw w2
        ret
        .var offered_task, 2
        .var offered_count, 1

; Fill in the job in a seat. In: w2 = seat, w3 = task.
make_offer:
        ldw  w0, [w3+TASK_KEY]
        stw  [w2+SEAT_JOB + HELD_KEY], w0
        mov  r0, #STATE_GOING
        st   [w2+SEAT_JOB + HELD_STATE], r0
        ld   r0, [w3+TASK_TONS]
        st   [w2+SEAT_JOB + HELD_TONS], r0
        ld   r0, [w3+TASK_KIND]
        st   [w2+SEAT_JOB + HELD_KIND], r0
        call choose_place
        st   [w2+SEAT_JOB + HELD_PLACE], r0
        call place_system
        call jumps_to
        pushw w2
        mov  r4, r0
        ldw  w0, [w3+TASK_PER_JUMP]
        mov  r5, r1
        mul  w0, r0, r4
        mul  w1, r5, r4
        add  r1, r2                   ; w0 = credits for the way
        ldw  w1, [w3+TASK_PAY]
        addw w0, w1
        popw w2
        jgeu @fits
        movw w0, #$FFFF
@fits:  stw  [w2+SEAT_JOB + HELD_PAY], w0
        ret

; Can this job be offered here and now? In: w3 = task. Out: Z=1 if so. Changes w0 and w1.
can_offer:
        pushw w2
        movw w2, #pilot + PILOT_JOBS  ; not twice at once, and one escort at a time
@held:  ld   r0, [w2+HELD_STATE]
        test r0, r0
        jeq  @free
        ldw  w0, [w2+HELD_KEY]
        ldw  w1, [w3+TASK_KEY]
        cmpw w0, w1
        jeq  @no
        ld   r0, [w3+TASK_KIND]
        cmp  r0, #QUEST_ESCORT
        jne  @free
        ld   r0, [w2+HELD_KIND]
        cmp  r0, #QUEST_ESCORT
        jeq  @no
@free:  addw w2, #HELD_SIZE
        cmpw w2, #pilot + PILOT_JOBS + JOBS_MOST * HELD_SIZE
        jne  @held

        ld   r0, [w3+TASK_ONCE]
        test r0, r0
        jeq  @after
        ldw  w0, [w3+TASK_KEY]
        call is_finished
        jeq  @no
@after: ldw  w0, [w3+TASK_AFTER]
        call is_finished
        jne  @no
        ldw  w0, [w3+TASK_AFTER + 2]
        call is_finished
        jne  @no

        movw w2, w3                   ; does every faction think well enough of the pilot?
        movw w1, #pilot + PILOT_STANDING + SIDE_ACCORD
@side:  ld   r0, [w1]
        push r2
        ld   r2, [w2+TASK_NEEDS]
        cmp  r0, r2
        pop  r2
        jlts @no
        addw w2, #1
        addw w1, #1
        cmpw w1, #pilot + PILOT_STANDING + SIDE_SKIMMER + 1
        jne  @side

        ld   r0, [w3+TASK_TONS]       ; can the ship hold it when it is empty?
        ld   r1, [own + OWN_CARGO]
        cmp  r0, r1
        jgtu @no
        call count_places
        test r0, r0
        jeq  @no
        popw w2
        cmp  r0, r0                   ; Z=1
        ret
@no:    popw w2
        mov  r0, #1
        test r0, r0                   ; Z=0
        ret

; How many places a job could go to. The one where the pilot is does not count, but an escort starts
; there. In: w3 = task. Out: r0 = how many.
count_places:
        mov  r0, #1
        ldw  w1, [w3+TASK_TO]
        cmpw w1, #0
        jeq  @done
        push r4
        push r5
        mov  r0, #0
        ld   r5, [pilot + PILOT_PLACE]
@next:  ld   r4, [w1]
        cmp  r4, #END_OF_PLACES
        jeq  @end
        addw w1, #1
        cmp  r4, r5
        jeq  @next
        add  r0, #1
        jmp  @next
@end:   pop  r5
        pop  r4
@done:  ret

; Choose one of them. In: w3 = task. Out: r0 = place.
choose_place:
        ldw  w1, [w3+TASK_TO]
        ld   r0, [pilot + PILOT_PLACE]
        cmpw w1, #0
        jeq  @done
        pushw w2
        call count_places
        call seat_random
        ldw  w1, [w3+TASK_TO]
        ld   r5, [pilot + PILOT_PLACE]
@next:  ld   r4, [w1]
        addw w1, #1
        cmp  r4, r5
        jeq  @next
        sub  r0, #1
        jgeu @next
        mov  r0, r4
        popw w2
@done:  ret

; ---- What has been done before

; In: w0 = a job's key, or 0 for none. Out: Z=1 if it has been done.
is_finished:
        cmpw w0, #0
        jeq  @done
        pushw w2
        movw w1, #pilot + PILOT_FINISHED
@next:  ldw  w2, [w1]
        cmpw w0, w2
        jeq  @end
        addw w1, #2
        cmpw w1, #pilot + PILOT_FINISHED + FINISHED_MOST * 2
        jne  @next
        cmpw w1, #0                   ; Z=0
@end:   popw w2
@done:  ret

; In: w0 = a job's key.
remember_finished:
        call is_finished
        jeq  @done
        pushw w2
        movw w1, #pilot + PILOT_FINISHED
@next:  ldw  w2, [w1]
        cmpw w2, #0
        jeq  @free
        addw w1, #2
        cmpw w1, #pilot + PILOT_FINISHED + FINISHED_MOST * 2
        jne  @next
        jmp  @end                     ; no room, so it is as if it was never done
@free:  stw  [w1], w0
@end:   popw w2
@done:  ret

; ---- The jobs that the pilot has taken

; Take the job in a seat. In: w2 = seat. Out: w0 = 0, or why not, as a text in this bank.
; [about_job] = the job as the pilot has it.
take_job:
        pushw w3
        movw w3, #pilot + PILOT_JOBS
@find:  ld   r0, [w3+HELD_STATE]
        test r0, r0
        jeq  @free
        addw w3, #HELD_SIZE
        cmpw w3, #pilot + PILOT_JOBS + JOBS_MOST * HELD_SIZE
        jne  @find
        movw w0, #@busy
        popw w3
        ret
@free:  call cargo_total
        ld   r1, [w2+SEAT_JOB + HELD_TONS]
        add  r0, r1
        ld   r1, [own + OWN_CARGO]
        cmp  r0, r1
        movw w0, #@full
        jgtu @done
        ldw  w0, [w2+SEAT_JOB]
        stw  [w3], w0
        ldw  w0, [w2+SEAT_JOB + 2]
        stw  [w3+2], w0
        ldw  w0, [w2+SEAT_JOB + 4]
        stw  [w3+4], w0
        ldw  w0, [w2+SEAT_JOB + 6]
        stw  [w3+6], w0
        stw  [about_job], w3
        movw w0, #0
        stw  [w2+SEAT_JOB + HELD_KEY], w0
@done:  popw w3
        ret
@busy:  .byte "You have three jobs already. Finish one, or give one up.", 0
@full:  .byte "There is not enough room in your hold.", 0

; After loading: forget jobs that the quest file no longer has.
.far forget_lost_jobs:
        pushw w2
        movw w2, #pilot + PILOT_JOBS
@next:  ld   r0, [w2+HELD_STATE]
        test r0, r0
        jeq  @keep
        ldw  w0, [w2+HELD_KEY]
        call find_task
        cmpw w0, #0
        jne  @keep
        call clear_job
@keep:  addw w2, #HELD_SIZE
        cmpw w2, #pilot + PILOT_JOBS + JOBS_MOST * HELD_SIZE
        jne  @next
        popw w2
        retf

; In: w2 = held job.
clear_job:
        movw w0, #0
        stw  [w2], w0
        stw  [w2+2], w0
        stw  [w2+4], w0
        stw  [w2+6], w0
        ret

; The pilot has landed. Hand over whatever was to come here. Out: Z=0 if a client has something to
; say about any job.
.far deliver_jobs:
        pushw w2
        mov  r0, #0
        push r0
        movw w2, #pilot + PILOT_JOBS
@next:  ld   r0, [w2+HELD_STATE]
        cmp  r0, #STATE_GOING
        jltu @other
        jne  @news
        ld   r0, [w2+HELD_KIND]
        cmp  r0, #QUEST_SMUGGLING     ; the last of the kinds that carry something
        jgtu @other
        ld   r0, [w2+HELD_PLACE]
        ld   r1, [pilot + PILOT_PLACE]
        cmp  r0, r1
        jne  @other
        mov  r0, #STATE_DONE
        call end_job
@news:  pop  r0
        mov  r0, #1
        push r0
@other: addw w2, #HELD_SIZE
        cmpw w2, #pilot + PILOT_JOBS + JOBS_MOST * HELD_SIZE
        jne  @next
        pop  r0
        popw w2
        test r0, r0
        retf

; In: w2 = held job, r0 = STATE_DONE or STATE_FAILED.
end_job:
        st   [w2+HELD_STATE], r0
        mov  r0, #0
        st   [w2+HELD_TONS], r0
        ret

.far end_held_job:                    ; In: r0 = which of the pilot's jobs, r1 = its new state
        pushw w2
        push r1
        call held_job
        movw w2, w0
        pop  r0
        call end_job
        popw w2
        retf

; End every job of a kind that is under way. In: r0 = kind, r1 = new state. Out: Z=1 if there was none.
.far end_jobs_of_kind:
        pushw w2
        pushw w3
        mov  r6, r0
        mov  r7, #0
        push r1
        movw w2, #pilot + PILOT_JOBS
@next:  ld   r0, [w2+HELD_STATE]
        cmp  r0, #STATE_GOING
        jne  @other
        ld   r0, [w2+HELD_KIND]
        cmp  r0, r6
        jne  @other
        pop  r0
        push r0
        call end_job
        mov  r7, #1
@other: addw w2, #HELD_SIZE
        cmpw w2, #pilot + PILOT_JOBS + JOBS_MOST * HELD_SIZE
        jne  @next
        pop  r1
        mov  r0, r7
        popw w3
        popw w2
        test r0, r0
        retf

; Pay for a job and change what the factions think, then forget it. In: w2 = held job, w3 = task.
        .var settled_side, 1
settle_job:
        mov  r0, #SIDE_ACCORD
        st   [settled_side], r0
        pushw w3
@side:  ld   r1, [w3+TASK_STANDING]
        ld   r0, [w2+HELD_STATE]
        cmp  r0, #STATE_DONE
        jeq  @change
        test r1, r1                   ; failing costs twice what it would have earned
        jges @lose
        mov  r1, #0
@lose:  cmp  r1, #50
        jleu @twice
        mov  r1, #50
@twice: add  r1, r1
        neg  r1
@change:
        ld   r0, [settled_side]
        call change_standing
        addw w3, #1
        ld   r0, [settled_side]
        add  r0, #1
        st   [settled_side], r0
        cmp  r0, #SIDE_SKIMMER + 1
        jne  @side
        popw w3
        ld   r0, [w2+HELD_STATE]
        cmp  r0, #STATE_DONE
        jne  @done
        ldw  w0, [w2+HELD_PAY]
        call add_credits
        ldw  w0, [w2+HELD_KEY]
        call remember_finished
@done:  jmp  clear_job

; Out: r0 = tons in the hold that the Accord forbids.
.far contraband:
        pushw w2
        ld   r0, [pilot + PILOT_CARGO + GOOD_FERMENT]
        movw w2, #pilot + PILOT_JOBS
@next:  ld   r1, [w2+HELD_KIND]
        cmp  r1, #QUEST_SMUGGLING
        jne  @legal
        ld   r1, [w2+HELD_TONS]
        add  r0, r1
@legal: addw w2, #HELD_SIZE
        cmpw w2, #pilot + PILOT_JOBS + JOBS_MOST * HELD_SIZE
        jne  @next
        popw w2
        retf

; Find a job that leads to a system. In: r0 = system. Out: r0 = its place, or END_OF_PLACES, and
; Z=1 if there is none.
.far job_in_system:
        pushw w2
        pushw w3
        mov  r6, r0
        movw w2, #pilot + PILOT_JOBS
@next:  ld   r0, [w2+HELD_STATE]
        cmp  r0, #STATE_GOING
        jne  @other
        ld   r0, [w2+HELD_KIND]
        cmp  r0, #QUEST_ESCORT
        jeq  @other
        ld   r7, [w2+HELD_PLACE]
        mov  r0, r7
        call place_system
        cmp  r0, r6
        jeq  @found
@other: addw w2, #HELD_SIZE
        cmpw w2, #pilot + PILOT_JOBS + JOBS_MOST * HELD_SIZE
        jne  @next
        mov  r7, #END_OF_PLACES
@found: mov  r0, r7
        popw w3
        popw w2
        cmp  r0, #END_OF_PLACES
        retf

; Is there something to do in space for a job? For missions.asm. In: r0 = which of the pilot's
; jobs, [leaving_port]. Out: r0 = its kind, and Z=0, if so. Then `mission` holds its ships.
        .var leaving_port, 1          ; 1 if the player has just taken off
        .var mission, 4               ; TASK_HULL to TASK_FOE_SIDE
.far find_mission:
        pushw w2
        call held_job
        movw w2, w0
        ld   r0, [w2+HELD_STATE]
        cmp  r0, #STATE_GOING
        jne  @no
        ld   r0, [w2+HELD_KIND]
        cmp  r0, #QUEST_ESCORT
        jeq  @escort
        cmp  r0, #QUEST_BOUNTY
        jne  @no
        ld   r0, [w2+HELD_PLACE]
        call place_system
        ld   r1, [pilot + PILOT_SYSTEM]
        cmp  r0, r1
        jeq  @yes
        jmp  @no
@escort:
        ld   r0, [leaving_port]
        test r0, r0
        jeq  @no
        ld   r0, [w2+HELD_PLACE]
        ld   r1, [pilot + PILOT_PLACE]
        cmp  r0, r1
        jne  @no
@yes:   ldw  w0, [w2+HELD_KEY]
        call find_task
        ldw  w1, [w0+TASK_HULL]
        stw  [mission], w1
        ldw  w1, [w0+TASK_FOES]
        stw  [mission + 2], w1
        ld   r0, [w2+HELD_KIND]
        popw w2
        test r0, r0                   ; neither of these kinds is 0
        retf
@no:    popw w2
        mov  r0, #0
        test r0, r0
        retf
