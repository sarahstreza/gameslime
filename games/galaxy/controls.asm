; Which button does what. This is the only place that knows: everything else asks about actions,
; and help on screen reads the names of the buttons from here.
;
; To move an action to another button, change its line below. Then change the list for the web
; page in games/directory.json, which cannot read this file.
;
; A button is a 16-bit number: PAD_UP to PAD_Y, or one of these.
BUTTON_L      = PAD_HI_L << 8
BUTTON_R      = PAD_HI_R << 8
BUTTON_START  = PAD_HI_START << 8
BUTTON_SELECT = PAD_HI_SELECT << 8

controls:
; Flying: held to steer and shoot.
        .word PAD_LEFT                ; turn left
        .word PAD_RIGHT               ; turn right
        .word PAD_UP                  ; thrust
        .word PAD_DOWN                ; turn to face backward
        .word PAD_A                   ; laser
        .word PAD_B                   ; missile
        .word 0, 0
; Flying: pressed to give an order.
        .word PAD_X                   ; next target
        .word PAD_Y                   ; land, or choose where to
        .word BUTTON_L                ; map
        .word BUTTON_R                ; warp
        .word BUTTON_START            ; pause
        .word 0, 0, 0
; Menus and the map.
        .word PAD_UP, PAD_DOWN, PAD_LEFT, PAD_RIGHT
        .word PAD_A                   ; choose
        .word PAD_B                   ; go back
        .word BUTTON_L                ; close the map
        .word BUTTON_START            ; resume

; The bits of `steer`, in the order above. A ship's own controls use them too.
STEER_LEFT    = 1
STEER_RIGHT   = 2
STEER_THRUST  = 4
STEER_REVERSE = 8
STEER_LASER   = 16
STEER_MISSILE = 32

; The bits of `orders`.
ORDER_TARGET  = 1
ORDER_LAND    = 2
ORDER_MAP     = 4
ORDER_WARP    = 8
ORDER_PAUSE   = 16

; The bits of `menu`.
MENU_UP       = 1
MENU_DOWN     = 2
MENU_LEFT     = 4
MENU_RIGHT    = 8
MENU_OK       = 16
MENU_BACK     = 32
MENU_CLOSE    = 64
MENU_RESUME   = 128

; Put one of these in a text to show the name of an action's button.
KEY           = 200                   ; plus the action's place in `controls`
KEY_LEFT      = KEY + 0
KEY_RIGHT     = KEY + 1
KEY_THRUST    = KEY + 2
KEY_REVERSE   = KEY + 3
KEY_LASER     = KEY + 4
KEY_MISSILE   = KEY + 5
KEY_TARGET    = KEY + 8
KEY_LAND      = KEY + 9
KEY_MAP       = KEY + 10
KEY_WARP      = KEY + 11
KEY_PAUSE     = KEY + 12
KEY_OK        = KEY + 20
KEY_BACK      = KEY + 21

        .var steer, 1                 ; actions held now
        .var orders, 1                ; actions whose buttons have just gone down
        .var menu, 1
        .var menu_repeat, 1           ; the same as `menu`, plus arrows that repeat while held
        .var repeat_timer, 1          ; frames until they do
REPEAT_DELAY  = 18
REPEAT_FRAMES = 3

; Read the pad into `steer`, `orders` and `menu`.
read_controls:
        ldw  w0, [PORT1_HELD]
        movw w1, #controls
        call find_actions
        st   [steer], r0
        ldw  w0, [PORT1_PRESSED]
        movw w1, #controls + 16
        call find_actions
        st   [orders], r0
        ldw  w0, [PORT1_PRESSED]
        movw w1, #controls + 32
        call find_actions
        st   [menu], r0

; Holding an arrow repeats it, for buying many things.
        push r0
        ldw  w0, [PORT1_HELD]
        movw w1, #controls + 32
        call find_actions
        pop  r1
        and  r0, #MENU_UP | MENU_DOWN | MENU_LEFT | MENU_RIGHT
        jeq  @released
        ld   r2, [repeat_timer]
        sub  r2, #1
        jne  @wait
        or   r1, r0
        mov  r2, #REPEAT_FRAMES
@wait:  st   [repeat_timer], r2
        st   [menu_repeat], r1
        ret
@released:
        mov  r2, #REPEAT_DELAY
        jmp  @wait

; In: w0 = buttons, w1 = 8 entries of `controls`. Out: r0 = a bit for each entry with a button in w0.
find_actions:
        pushw w2
        pushw w3
        mov  r6, #0
        mov  r7, #1
@next:  ldw  w2, [w1]
        and  r4, r0
        and  r5, r1
        or   r4, r5
        jeq  @off
        or   r6, r7
@off:   addw w1, #2
        shl  r7, #1
        jne  @next
        mov  r0, r6
        popw w3
        popw w2
        ret

; Find the name of an action's button. In: r0 = KEY plus the action. Out: w0 = the name.
button_name:
        sub  r0, #KEY
        ext  w0, r0
        shlw w0, #1
        addw w0, #controls
        ldw  w0, [w0]
        movw w1, #button_names
@next:  shrw w0, #1                   ; the first button of any it has
        jltu @found                   ; the bit moved out was 1
        cmpw w1, #button_names + 12 * 2
        jeq  @found                   ; it has none
        addw w1, #2
        jmp  @next
@found: ldw  w0, [w1]
        ret
button_names:
        .word @up, @down, @left, @right, @a, @b, @x, @y, @l, @r, @start, @select, @none
@up:    .byte 130, 0
@down:  .byte 131, 0
@left:  .byte 128, 0
@right: .byte 129, 0
@a:     .byte "A", 0
@b:     .byte "B", 0
@x:     .byte "X", 0
@y:     .byte "Y", 0
@l:     .byte "L", 0
@r:     .byte "R", 0
@start: .byte "START", 0
@select: .byte "SELECT", 0
@none:  .byte "-", 0
