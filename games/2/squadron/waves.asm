; Who comes when. Two lists of steps run side by side, so that groups can overlap.

        .var round, 2                 ; 0 at first; each one is harder than the last
        .var round_over, 2            ; frames until the next one, or 0

; Where a list is: its step, how long to wait, and how many foes the step still has.
LIST_STEP  = 0
LIST_WAIT  = 4
LIST_LEFT  = 6
LIST_SIZE  = 8
        .var lists, 2 * LIST_SIZE

STEP_WAIT  = 0                        ; frames before it
STEP_KIND  = 2                        ; a kind of foe, or a number from `actions`
STEP_COUNT = 4                        ; how many foes
STEP_GAP   = 6                        ; and frames between them
STEP_Y     = 8                        ; the height of the first
STEP_DOWN  = 10                       ; and how much lower each next one is
STEP_SIZE  = 12

        .macro send wait, kind, count, gap, y, down
        .word \wait, \kind - foe_types, \count, \gap, \y, \down
        .endm
        .macro act wait, action, value
        .word \wait, $8000 + \action, 1, 0
        .long \value
        .endm

CLEAR   = 0                           ; wait until there are no foes
HOUR    = 1                           ; change to a mood
TELL    = 2                           ; show a text
QUIET   = 3                           ; and take it away
MILL    = 4
STOP    = 5                           ; stay here

first_list:
        ; Morning.
        send 120, foe_pretzel, 6, 16, 70, 0
        send 50, foe_pretzel, 6, 16, 160, 0
        send 60, foe_chip, 4, 24, 50, 40
        send 80, foe_cracker, 2, 40, 70, 90
        send 160, foe_pretzel, 8, 13, 110, 0
        send 60, foe_crystal, 3, 50, 60, 50
        send 100, foe_chip, 6, 18, 190, -28
        send 90, foe_cracker, 3, 30, 50, 65
        ; Evening.
        act 200, HOUR, mood_evening - moods
        send 60, foe_shaker, 1, 1, 110, 0
        send 200, foe_pretzel, 10, 12, 60, 10
        send 60, foe_chip, 8, 14, 40, 20
        send 120, foe_shaker, 2, 60, 70, 80
        send 260, foe_crystal, 5, 34, 50, 32
        send 160, foe_cracker, 4, 22, 45, 42
        ; Night.
        act 200, HOUR, mood_night - moods
        send 60, foe_pretzel, 12, 10, 100, 0
        send 60, foe_shaker, 1, 1, 150, 0
        send 60, foe_chip, 10, 16, 40, 17
        send 100, foe_crystal, 6, 30, 180, -26
        send 140, foe_shaker, 2, 30, 60, 100
        send 180, foe_cracker, 4, 16, 50, 40
        act 150, CLEAR, 0
        act 30, HOUR, mood_storm - moods
        act 1, TELL, mill_text
        act 130, QUIET, 0
        act 20, MILL, 0
        act 60, STOP, 0

second_list:
        send 780, foe_chip, 3, 30, 100, 0
        send 500, foe_cracker, 1, 1, 110, 0
        send 420, foe_pretzel, 6, 14, 150, 0
        send 300, foe_crystal, 2, 40, 70, 90
        send 340, foe_pretzel, 8, 12, 80, 8
        send 300, foe_chip, 5, 20, 120, 0
        send 420, foe_cracker, 2, 30, 80, 60
        send 300, foe_pretzel, 8, 12, 70, 0
        act 60, STOP, 0

mill_text:  .byte "THE SALT MILL COMES!", 0

; Start from the first steps.
begin_round:
        mov  r0, #0
        stw  [round_over], r0
        mov  r0, #mood_day - moods
        stw  [mood_goal], r0
        movp p0, #stage_song
        call play_tune
        movp p7, #lists
        movp p1, #first_list
        call @start
        movp p1, #second_list
@start: stp  [p7 + LIST_STEP], p1
; Get a list ready for its step. In: p7 = the list, p1 = the step. The list after it is in p7 then.
load_step:
        ldw  r0, [p1 + STEP_WAIT]
        stw  [p7 + LIST_WAIT], r0
        ldw  r0, [p1 + STEP_COUNT]
        stw  [p7 + LIST_LEFT], r0
        addp p7, #LIST_SIZE
        ret

; The mill is gone.
end_round:
        mov  r0, #300
        stw  [round_over], r0
        ret

run_waves:
        ldw  r0, [round_over]
        test r0, r0
        jeq  @lists
        sub  r0, #1
        stw  [round_over], r0
        jne  @done
        ldw  r0, [round]
        add  r0, #1
        stw  [round], r0
        call hush
        call begin_round
@lists: movp p7, #lists
@next:  ldw  r0, [p7 + LIST_WAIT]
        test r0, r0
        jeq  @now
        sub  r0, #1
        stw  [p7 + LIST_WAIT], r0
        jmp  @skip
@now:   ldp  p5, [p7 + LIST_STEP]
        ldw  r8, [p5 + STEP_KIND]
        test r8, r8
        jlts @act
        ; The next foe of a group.
        ldw  r3, [p7 + LIST_LEFT]
        sub  r3, #1
        stw  [p7 + LIST_LEFT], r3
        ldw  r0, [p5 + STEP_COUNT]
        sub  r0, #1
        sub  r0, r3
        ldw  r1, [p5 + STEP_DOWN]
        mul  p0, r0, r1
        ldw  r9, [p5 + STEP_Y]
        add  r9, r0
        ldw  r0, [p5 + STEP_GAP]
        stw  [p7 + LIST_WAIT], r0
        push r3
        pushp p7
        call new_foe
        popp p7
        pop  r3
        test r3, r3
        jne  @skip
@onward:
        movp p1, p5
        addp p1, #STEP_SIZE
        stp  [p7 + LIST_STEP], p1
        call load_step
        jmp  @check
@skip:  addp p7, #LIST_SIZE
@check: cmpp p7, #lists + 2 * LIST_SIZE
        jne  @next
@done:  ret

@act:   and  r8, #$7FFF
        shl  r8, #2
        ext  p0, r8
        addp p0, #actions
        ldp  p1, [p0]
        ldp  p0, [p5 + STEP_Y]        ; the value
        pushp p7
        call p1
        popp p7
        jeq  @skip                    ; not yet
        jmp  @onward

; Each gets its value in p0, and sets Z if the list has to stay on this step.
actions: .long act_clear, act_hour, act_tell, act_quiet, act_mill, act_stop

act_clear:
        movp p6, #foes
@foe:   ldw  r0, [p6 + OB_KIND]
        test r0, r0
        jne  act_stop
        addp p6, #OB_SIZE
        cmpp p6, #flame_part
        jne  @foe
go_on:  mov  r0, #1
        test r0, r0
        ret
act_hour:
        stw  [mood_goal], r0
        jmp  go_on
act_tell:                             ; only the mill is worth a text
        call say
        movp p0, #mill_song
        call play_tune
        jmp  go_on
act_quiet:
        call hush
        jmp  go_on
act_mill:
        call send_mill
        jmp  go_on
act_stop:
        cmp  r0, r0                   ; Z is 1
        ret
