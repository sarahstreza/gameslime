; What the pads do: which player they control, running, and the kicks and tackles of the buttons.
;
; B passes, X plays into space, Y lobs or crosses, A shoots. The longer a button is held, the farther or
; harder the ball goes; it leaves when the button comes up. Without the ball B keeps near whoever has it, A
; tackles, Y slides and X sends the keeper out. R or R2 sprints, L changes the player, and L2 shields the
; ball, keeps facing it in defense, and bends a shot.

LONGEST_HOLD = 42                     ; frames after which a held button kicks by itself
WISH_KEEPS   = 45                     ; how long a kick waits for the ball

; Read the pad of a team. In: p6 = the team. Sets T_STICK_X, T_STICK_Z and T_PUSH. Changes p0 to p5.
read_stick:
        ldp  p5, [p6 + T_PAD]
        ldw  r0, [p5 + PORT_LEFT_X]
        ldw  r1, [p5 + PORT_LEFT_Y]
        ldw  r2, [p5 + PORT_HELD]
        .macro cross_too button, to, amount
        test r2, #\button
        jeq  @up
        mov  \to, #\amount
@up:
        .endm
        cross_too PAD_LEFT, r0, -256
        cross_too PAD_RIGHT, r0, 256
        cross_too PAD_UP, r1, -256
        cross_too PAD_DOWN, r1, 256
        exts p2, r1
        exts p1, r0
        itof p1, p1
        itof p2, p2
        negf p2
        mulf p1, #1.0 / 256.0
        mulf p2, #1.0 / 256.0         ; right and up
        length p3, p1, p2, p0
        cmpf p3, #0.18
        jges @pushed
        movf p1, #0
        movf p2, #0
        movf p3, #0
@pushed:
        cmpf p3, #1
        jles @inside
        divf p1, p3
        divf p2, p3
        movf p3, #1
@inside:
        stp  [p6 + T_PUSH], p3
        ; Up is away from the camera.
        ldw  r0, [look + LOOK_TURN]
        sin  p4, r0
        cos  p5, r0
        movp p0, p1
        mulf p0, p5
        movp p3, p2
        mulf p3, p4
        addf p0, p3
        stp  [p6 + T_STICK_X], p0
        mulf p2, p5
        mulf p1, p4
        subf p2, p1
        stp  [p6 + T_STICK_Z], p2
        ret

; Everything that the pad of a team does in this frame. In: r0 = the team's number. Changes everything.
control_side:
        stw  [team_number], r0
        record p6, r0, 7, teams
        ldp  p0, [p6 + T_PAD]
        cmpp p0, #0
        jeq  @done
        call read_stick
        call read_buttons
        ldw  r0, [phase]
        cmp  r0, #PHASE_READY
        jeq  @chosen                  ; the taker, or whoever it was
        call choose_player
@chosen:
        ldw  r0, [p6 + T_CONTROL]
        person_at p7, r0
        ldw  r0, [p7 + P_CARDS]
        cmp  r0, #2
        jeq  @done
        ldw  r0, [p7 + P_SLOT]
        test r0, r0
        jne  @plays
        ; A keeper thinks alone, and looks at the wish. Only with the ball at the feet the pad plays them.
        ldw  r0, [ball_held]
        test r0, r0
        jne  @done
        ldw  r0, [p6 + T_CONTROL]
        ldw  r1, [ball_owner]
        cmp  r0, r1
        jne  @done
@plays:
        call waits_for_kick
        jeq  @done
        call play_person
@done:  ret

; ---- Which player

choose_player:
        ldw  r0, [p6 + T_SWITCH]
        test r0, r0
        jeq  @now
        sub  r0, #1
        stw  [p6 + T_SWITCH], r0
@now:   ; Whoever has the ball, or gets it.
        ldw  r8, [ball_owner]
        call @mine
        jeq  @take
        ldw  r8, [ball_to]
        ldw  r0, [ball_owner]
        cmp  r0, #NOBODY
        jne  @ask
        call @mine
        jeq  @take
@ask:   ldw  r9, [p6 + T_CONTROL]
        ; Another one on L: whoever is there first, or second.
        ldp  p0, [p6 + T_PAD]
        ldw  r2, [p0 + PORT_PRESSED]
        test r2, #PAD_L
        jeq  @self
        ldw  r8, [p6 + T_FIRST]
        cmp  r8, r9
        jne  @field
        ldw  r8, [p6 + T_SECOND]
@field: call @mine
        jne  @done
        mov  r0, #40
        stw  [p6 + T_SWITCH], r0
        jmp  @take
@self:  ; By itself when somebody else is there much sooner.
        ldw  r0, [p6 + T_SWITCH]
        test r0, r0
        jne  @done
        ldw  r8, [p6 + T_FIRST]
        cmp  r8, r9
        jeq  @done
        call @mine
        jne  @done
        person_at p1, r8
        ldp  p1, [p1 + P_FAR]
        person_at p2, r9
        ldp  p3, [p2 + P_FAR]
        subf p3, p1
        cmpf p3, #0.75
        jlts @done
        mov  r0, #50
        stw  [p6 + T_SWITCH], r0
@take:  ldw  r0, [p6 + T_CONTROL]
        cmp  r0, r8
        jeq  @done
        stw  [p6 + T_CONTROL], r8
@done:  ret
; Is r8 a player of this team in the field, or its keeper with the ball in the hands? Z is set if so.
@mine:  cmp  r8, #PLAYERS
        jgeu @no
        person_at p0, r8
        ldw  r2, [p0 + P_TEAM]
        ldw  r3, [team_number]
        cmp  r2, r3
        jne  @no
        ldw  r2, [p0 + P_SLOT]
        test r2, r2
        jne  @yes
        ldw  r2, [ball_owner]
        cmp  r2, r8
        ret
@yes:   cmp  r0, r0
        ret
@no:    mov  r2, #1
        test r2, r2
        ret

; ---- The buttons for kicks

read_buttons:
        ldp  p5, [p6 + T_PAD]
        mov  r2, #0
        ldw  r3, [p5 + PORT_HELD]
        test r3, #PAD_X
        jeq  @rush
        ldw  r0, [ball_owner]
        cmp  r0, #PLAYERS
        jgeu @rush
        ldw  r0, [side_with_ball]
        ldw  r1, [team_number]
        cmp  r0, r1
        jeq  @rush
        mov  r2, #1
@rush:  stw  [p6 + T_RUSH], r2
        ldw  r0, [p6 + T_WISH]
        cmp  r0, #WISH_NONE
        jeq  @new
        ldw  r0, [p6 + T_WISH_AGE]
        test r0, r0
        jeq  @held
        add  r0, #1
        stw  [p6 + T_WISH_AGE], r0
        cmp  r0, #WISH_KEEPS
        jltu @new
        mov  r0, #WISH_NONE
        stw  [p6 + T_WISH], r0
        jmp  @new
@held:  ; Is it still down?
        ldw  r0, [p6 + T_WISH]
        shl  r0, #1
        ext  p0, r0
        addp p0, #wish_buttons
        ldw  r1, [p0]
        ldw  r0, [p5 + PORT_HELD]
        test r0, r1
        jeq  @up
        ldw  r0, [p6 + T_WISH_TIME]
        add  r0, #1
        stw  [p6 + T_WISH_TIME], r0
        cmp  r0, #LONGEST_HOLD
        jltu @done
@up:    mov  r0, #1
        stw  [p6 + T_WISH_AGE], r0
        ret
@new:   ; Not while an opponent has the ball: then the buttons defend.
        ldw  r0, [ball_owner]
        cmp  r0, #NOBODY
        jeq  @kicks
        ldw  r0, [side_with_ball]
        ldw  r1, [team_number]
        cmp  r0, r1
        jeq  @kicks
        mov  r0, #WISH_NONE
        stw  [p6 + T_WISH], r0
        ret
@kicks: ldw  r1, [p5 + PORT_PRESSED]
        mov  r0, #WISH_PASS
        test r1, #PAD_B
        jne  @begin
        mov  r0, #WISH_THROUGH
        test r1, #PAD_X
        jne  @begin
        mov  r0, #WISH_LOB
        test r1, #PAD_Y
        jne  @begin
        test r1, #PAD_A
        jeq  @done
        mov  r0, #WISH_SHOOT
        ldw  r1, [p5 + PORT_HELD]
        test r1, #PAD_L2
        jeq  @begin
        mov  r0, #WISH_CURL
@begin: stw  [p6 + T_WISH], r0
        mov  r0, #0
        stw  [p6 + T_WISH_TIME], r0
        stw  [p6 + T_WISH_AGE], r0
@done:  ret
wish_buttons: .word 0, PAD_B, PAD_X, PAD_Y, PAD_A, PAD_A

; ---- The player

; In: p7 = the person, p6 = the team.
play_person:
        ldw  r0, [p7 + P_FLAGS]
        and  r0, #$FFFF - FLAG_WATCH
        stw  [p7 + P_FLAGS], r0
        ldw  r0, [p7 + P_ACTION]
        cmp  r0, #ACT_RUN
        jne  @done
        call find_number
        mov  r8, r0
        ldp  p5, [p6 + T_PAD]
        ldw  r9, [p5 + PORT_HELD]
        ldw  r1, [ball_owner]
        cmp  r1, r8
        jeq  @with
        cmp  r1, #NOBODY
        jeq  @loose
        ldw  r1, [side_with_ball]
        ldw  r2, [team_number]
        cmp  r1, r2
        jeq  @run
        ; An opponent has it.
        ldw  r1, [ball_held]
        test r1, r1
        jne  @run
        ldw  r1, [p5 + PORT_PRESSED]
        mov  r0, #ACT_TACKLE
        test r1, #PAD_A
        jne  start_tackle
        mov  r0, #ACT_SLIDE
        test r1, #PAD_Y
        jne  start_tackle
        test r9, #PAD_B
        jne  @contain
        test r9, #PAD_L2
        jeq  @run
        ldw  r0, [p7 + P_FLAGS]
        or   r0, #FLAG_WATCH
        stw  [p7 + P_FLAGS], r0
        jmp  @run
@contain:
        call go_press
        test r9, #PAD_R | PAD_R2
        jne  @near
        ldp  p0, [p7 + P_WANT]
        mulf p0, #0.92
        stp  [p7 + P_WANT], p0
@near:  ; Near enough they go for the ball by themselves, though not as soon as with A.
        ldp  p0, [ball_far]
        cmpf p0, #1.6
        jgts @done
        ldw  r0, [RANDOM]
        cmp  r0, #1500
        jgtu @done
        mov  r0, #ACT_TACKLE
        jmp  start_tackle
@done:  ret

@with:  ; A kick, once the button is up.
        ldw  r0, [p6 + T_WISH]
        cmp  r0, #WISH_NONE
        jeq  @run
        ldw  r0, [p6 + T_WISH_AGE]
        test r0, r0
        jeq  @run
        push r0
        call do_wish
        pop  r0
        cmp  r0, #2
        jleu @done
        ; It was asked for before the ball came: at once then.
        mov  r0, #4
        stw  [p7 + P_TIME], r0
        ret

@loose: ; A header?
        ldw  r2, [p6 + T_WISH]
        cmp  r2, #WISH_NONE
        jeq  @chase
        cmp  r2, #WISH_THROUGH
        jne  @no_through
        mov  r2, #WISH_PASS
@no_through:
        cmp  r2, #WISH_CURL
        jne  @no_curl
        mov  r2, #WISH_SHOOT
@no_curl:
        push r9
        call meet_header
        pop  r9
        jne  @chase
        mov  r0, #WISH_NONE
        stw  [p6 + T_WISH], r0
        ret
@chase: ; A pass that comes is met without a stick, or when it points about there.
        call find_number
        ldw  r1, [ball_to]
        cmp  r0, r1
        jne  @run
        ldp  p0, [p6 + T_PUSH]
        cmpf p0, #0.25
        jlts chase_ball
        push r9
        call chase_ball
        pop  r9
        ldp  p0, [p7 + P_WANT_X]
        ldp  p1, [p7 + P_X]
        subf p0, p1
        ldp  p1, [p7 + P_WANT_Z]
        ldp  p2, [p7 + P_Z]
        subf p1, p2
        ldp  p2, [p6 + T_STICK_X]
        mulf p0, p2
        ldp  p2, [p6 + T_STICK_Z]
        mulf p1, p2
        addf p0, p1
        cmpf p0, #0.5
        jgts @done
@run:   ; Where the stick points.
        ldp  p0, [p6 + T_STICK_X]
        mulf p0, #9
        ldp  p1, [p7 + P_X]
        addf p0, p1
        stp  [p7 + P_WANT_X], p0
        ldp  p0, [p6 + T_STICK_Z]
        mulf p0, #9
        ldp  p1, [p7 + P_Z]
        addf p0, p1
        stp  [p7 + P_WANT_Z], p0
        ldp  p0, [p7 + P_TOP]
        test r9, #PAD_R | PAD_R2
        jne  @sprint
        mulf p0, #0.8
        test r9, #PAD_L2
        jeq  @sprint
        mulf p0, #0.55
@sprint:
        ldp  p1, [p6 + T_PUSH]
        mulf p0, p1
        stp  [p7 + P_WANT], p0
        ret
