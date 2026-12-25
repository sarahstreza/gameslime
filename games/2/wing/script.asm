; The language that missions are written in, and the radio. wing/DESIGN.md explains how to use it.

SCRIPT_AT    = 0
SCRIPT_AFTER = 2
SCRIPT_SPAWN = 4
SCRIPT_SAY   = 6
SCRIPT_CLEAR = 8
SCRIPT_MATES = 10
SCRIPT_PLAY  = 12
SCRIPT_WIN   = 14

; Wait until the ship has flown this far since the start.
        .macro at distance
        .word SCRIPT_AT
        .float \distance
        .endm
; Wait for some frames.
        .macro after frames
        .word SCRIPT_AFTER, \frames
        .endm
; Make a thing. x is to the right, y is up from the ground, and z is how far ahead of the ship. What the
; value means depends on the kind, see wing/foes.asm.
        .macro spawn what, x, y, z=300.0, value=0.0
        .word SCRIPT_SPAWN
        .long \what
        .float \x, \y, \z, \value
        .endm
; Somebody talks on the radio.
        .macro say_on_radio who, text
        .word SCRIPT_SAY, \who
        .long \text
        .endm
; Wait until no foes are left that fly.
        .macro clear
        .word SCRIPT_CLEAR
        .endm
; The wingmates come (1) or leave (0).
        .macro wingmates here
        .word SCRIPT_MATES, \here
        .endm
        .macro play_song song
        .word SCRIPT_PLAY
        .long \song
        .endm
; The mission is complete.
        .macro win_mission
        .word SCRIPT_WIN
        .endm

; What a mission is, in the order of the macro `mission_record`.
LEVEL_NAME   = 0
LEVEL_BRIEF  = 4
LEVEL_SCRIPT = 8
LEVEL_SONG   = 12
LEVEL_SKY    = 16                     ; the picture of the sky
LEVEL_AROUND = 20                     ; what chrome reflects
LEVEL_LIGHTS = 24                     ; three lights
LEVEL_FOG    = 28                     ; a fog record
LEVEL_SUN    = LEVEL_FOG + FOG_SIZE   ; the direction to the sun, three numbers
LEVEL_WIDE   = LEVEL_SUN + 12         ; how far the ship can fly to both sides
LEVEL_LOW    = LEVEL_WIDE + 4
LEVEL_HIGH   = LEVEL_LOW + 4
LEVEL_LAND   = LEVEL_HIGH + 4         ; 1 if there is ground

        .var level, 4                 ; the address of the mission's record
        .var script, 4                ; the next command
        .var script_wait, 2
        .var won, 2

        .var block, COPY_TO_STRIDE + 2

; Get everything ready that belongs to the mission of now.
load_mission:
        ldw  r0, [mission]
        shl  r0, #2
        ext  p1, r0
        addp p1, #missions
        ldp  p5, [p1]
        stp  [level], p5
        ldp  p0, [p5 + LEVEL_SKY]
        movp p1, #SKY_AT
        movp p2, #count(flats_sky) * 2
        call copy_block
        ldp  p0, [p5 + LEVEL_AROUND]
        movp p1, #AROUND_AT
        movp p2, #count(flats_around) * 2
; Copy from an address that is not known before. In: p0 = from, p1 = to, p2 = bytes.
copy_block:
        stp  [block + COPY_FROM], p0
        stp  [block + COPY_TO], p1
        stp  [block + COPY_COUNT], p2
        mov  r0, #0
        stw  [block + COPY_MODE], r0
        mov  r0, #1
        stw  [block + COPY_ROWS], r0
        movp p0, #block
        stp  [COPY], p0
        ret

begin_script:
        ldp  p5, [level]
        ldp  p0, [p5 + LEVEL_SCRIPT]
        stp  [script], p0
        mov  r0, #0
        stw  [script_wait], r0
        stw  [won], r0
        ret

run_script:
        ldw  r0, [script_wait]
        test r0, r0
        jeq  @next
        sub  r0, #1
        stw  [script_wait], r0
        ret
@next:  ldp  p5, [script]
        ldw  r0, [p5]
        shl  r0, #1
        ext  p1, r0
        addp p1, #@commands
        ldp  p1, [p1]
        call p1
        ; Commands that wait leave Z clear.
        jeq  run_script
        ret
@commands:
        .long script_at, script_after, script_spawn, script_say, script_clear, script_mates
        .long script_play, script_win

; End a command that has this size, and go on with the next one.
        .macro next_command size
        addp p5, #\size
        stp  [script], p5
        cmp  r0, r0
        ret
        .endm

script_at:
        ldp  p0, [ship + PLACE_Z]
        ldp  p1, [p5 + 2]
        cmpf p0, p1
        jlts @wait
        next_command 6
@wait:  cmpp p5, #0
        ret

script_after:
        ldw  r0, [p5 + 2]
        stw  [script_wait], r0
        next_command 4

script_spawn:
        ldp  p0, [p5 + 2]
        pushp p5
        call new_foe
        popp p5
        jeq  @full
        ldp  p0, [p5 + 6]
        stp  [p6 + PLACE_X], p0
        ldp  p0, [p5 + 10]
        stp  [p6 + PLACE_Y], p0
        ldp  p0, [p5 + 14]
        ldp  p1, [ship + PLACE_Z]
        addf p0, p1
        stp  [p6 + PLACE_Z], p0
        ldp  p0, [p5 + 18]
        stp  [p6 + THING_VALUE], p0
        ldw  r0, [RANDOM]
        and  r0, #63
        stw  [p6 + THING_WAIT], r0
@full:  next_command 22

script_say:
        ldw  r2, [p5 + 2]
        ldp  p0, [p5 + 4]
        pushp p5
        call radio
        popp p5
        next_command 8

script_clear:
        call any_wanted
        jne  @wait
        ldp  p5, [script]
        next_command 2
@wait:  ret

script_mates:
        ldw  r0, [p5 + 2]
        stw  [mates_here], r0
        next_command 4

script_play:
        ldp  p0, [p5 + 2]
        pushp p5
        call play_tune
        popp p5
        next_command 6

script_win:
        mov  r0, #1
        stw  [won], r0
        test r0, r0
        ret

; ---- The radio ----

WHO_MAMA    = 0
WHO_PIP     = 1
WHO_DOLLOP  = 2
WHO_GRINDER = 3

RADIO_ROW   = 24
RADIO_FIRST = TEXT + (RADIO_ROW * 64 + 8) * 4
RADIO_STAYS = 170                     ; frames that a text stays

        .var radio_text, 4            ; the next letter, or 0 if nobody talks
        .var radio_to, 4              ; where it goes
        .var radio_line, 4            ; where its line began
        .var radio_stays, 2
        .var radio_who, 2

; Show a text, letter by letter. Whoever talked before stops.
; In: p0 = the text, with up to 3 lines of 31 letters, r2 = who. Changes p0 to p3.
radio:  stw  [radio_who], r2
        pushp p0
        call hush_radio
        popp p0
        stp  [radio_text], p0
        movp p0, #RADIO_FIRST
        stp  [radio_to], p0
        stp  [radio_line], p0
        mov  r0, #RADIO_STAYS
        stw  [radio_stays], r0
        ldw  r2, [radio_who]
        shl  r2, #2
        ext  p0, r2
        addp p0, #@names
        ldp  p0, [p0]
        movp p1, #TEXT + ((RADIO_ROW - 1) * 64 + 1) * 4
        pushp p4
        mov  r4, #GOLD_TEXT
        call print
        popp p4
        jmp  show_face
@names: .long mama_text, pip_text, dollop_text, grinder_text
mama_text:    .byte "MAMA", 0
pip_text:     .byte "PIP", 0
dollop_text:  .byte "DOLLOP", 0
grinder_text: .byte "GRINDER", 0

; Clear it. Changes p0.
hush_radio:
        fill_bytes 0, TEXT + (RADIO_ROW - 1) * 64 * 4, 7 * 64 * 4
        movp p0, #0
        stp  [radio_text], p0
        stw  [radio_stays], r0
        show_sign SIGN_FACE, 0
        show_sign SIGN_PANEL, 0
        ret

; The face of who talks, whose mouth moves while letters come. Changes p0 and p1.
show_face:
        ldw  r0, [radio_who]
        shl  r0, #1
        ldp  p1, [radio_text]
        cmpp p1, #0
        jeq  @quiet
        ldw  r2, [stage_time]
        test r2, #4
        jeq  @quiet
        add  r0, #1
@quiet: mov  r1, #FACE_SIZE
        mul  p0, r0, r1
        addp p0, #FACES_AT
        stp  [signs + SIGN_FACE * SPRITE_SIZE + SPRITE_IMAGE], p0
        show_sign SIGN_FACE, ON_TOP
        show_sign SIGN_PANEL, MODE_DIRECT | MODE_TRANSFORM | BLEND_MIX | SPRITE_LAYER1
        ret

update_radio:
        ldp  p0, [radio_text]
        cmpp p0, #0
        jeq  @waits
        call next_letter
        call show_face
        ldw  r0, [stage_time]
        and  r0, #3
        jne  @done
        effect sound_talk
        ret
@waits: ldw  r0, [radio_stays]
        test r0, r0
        jeq  @done
        sub  r0, #1
        stw  [radio_stays], r0
        jeq  hush_radio
        jmp  show_face
@done:  ret

; Show one letter. In: p0 = its address. Changes p0 to p2.
next_letter:
        ldp  p1, [radio_to]
        ldb  r4, [p0]
        addp p0, #1
        cmp  r4, #10
        jne  @letter
        ldp  p1, [radio_line]
        addp p1, #2 * 64 * 4          ; with an empty row between them
        stp  [radio_line], p1
        jmp  @keep
@letter:
        mov  r5, #WHITE_TEXT
        stp  [p1], p2
        addp p1, #4
@keep:  stp  [radio_to], p1
        ldb  r4, [p0]
        test r4, r4
        jne  @more
        movp p0, #0
@more:  stp  [radio_text], p0
        ret

; Show the rest of the text at once. Out: Z is set if it was complete already.
finish_radio:
        ldp  p0, [radio_text]
        cmpp p0, #0
        jeq  @done
@next:  call next_letter
        ldp  p0, [radio_text]
        cmpp p0, #0
        jne  @next
        mov  r0, #1
        test r0, r0
@done:  ret
