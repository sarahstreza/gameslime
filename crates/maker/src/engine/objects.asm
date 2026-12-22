; Objects: their records, making and removing them, and what each does in a frame.

; One object in `objects`. Its own variables follow, 3 bytes each.
OBJECT_STATE     = 0
OBJECT_KIND_ID   = 1                  ; counting from 1
OBJECT_X         = 2                  ; number: the left edge of its image
OBJECT_Y         = 5                  ; number: the top edge
OBJECT_SPEED_X   = 8                  ; number, in pixels per frame
OBJECT_SPEED_Y   = 11
OBJECT_TIMER     = 14                 ; word: frames until `on timer`, or 0
OBJECT_IMAGE     = 16                 ; counting from 1, or 0 for none
OBJECT_FRAME     = 17                 ; which of its pictures, from 0
OBJECT_TICK      = 18                 ; frames this picture has shown
OBJECT_FINISHED  = 19                 ; 1 once every picture has shown
OBJECT_FLIP      = 20
OBJECT_VISIBLE   = 21
OBJECT_ON_GROUND = 22
OBJECT_HIT_WALL  = 23
OBJECT_HIT_CEILING = 24
OBJECT_SOLID     = 25
OBJECT_TILES     = 26                 ; a bit for each `on touch` a tile that is being touched
OBJECT_INDEX     = 27                 ; its place in `objects`, from 0
OBJECT_KIND      = 28                 ; word: address of its kind
OBJECT_OWN       = 30

FREE     = 0                          ; states
LIVE     = 1
LEAVING  = 2                          ; removed, but scripts may still refer to it

; One kind of object in `kinds`.
KIND_BOX_X    = 0                     ; the part that touches things, from the image's top left
KIND_BOX_Y    = 1
KIND_BOX_W    = 2
KIND_BOX_H    = 3
KIND_MOVE     = 4                     ; a behavior, below
KIND_TURNS    = 5                     ; 1 to turn round at the edge of a drop
KIND_SPEED    = 6                     ; number
KIND_JUMP     = 9                     ; number
KIND_GRAVITY  = 12                    ; number
KIND_IMAGE    = 15
KIND_LAYER    = 16                    ; bits for the sprite's ATTR
KIND_SOLID    = 17
KIND_START    = 18                    ; far pointers to scripts: a bank, 0 for no script, then a word
KIND_UPDATE   = 21
KIND_ON_TIMER = 24
KIND_LEAVE    = 27
KIND_TOUCHES  = 30                    ; the same, to a routine that calls `touch_list`
KIND_DEFAULTS = 33                    ; the same, to one that sets its variables' first values
KIND_SIZE     = 36

MOVE_FREELY    = 0                    ; goes through everything
MOVE_FALLS     = 1
MOVE_PATROL    = 2
MOVE_PLATFORMER = 3
MOVE_WALKER    = 4

FASTEST_FALL  = 5                     ; pixels per frame
LEAVE_ABOVE   = 64                    ; how far above a room is still in it

        .var objects, MAX_OBJECTS * OBJECT_SIZE
        .var no_object, OBJECT_SIZE   ; stands in for an object that does not exist
        .var objects_end, 2           ; the address after the last object in use
        .var other, 2                 ; the object being touched
        .var new_object, 2            ; the one made last
        .var spot_x, 2                ; where to make an object
        .var spot_y, 2
        .var solids, 1                ; how many objects are solid

; Run the script, or other far routine, that a far pointer names, if there is one.
; In: w1 = address of the pointer, w3 = object.
run_script:
        ld   r0, [w1]
        test r0, r0
        jeq  @none
        pushw w2
        ldw  w2, [w1+1]
        callf r0, w2
        popw w2
@none:  ret

; Make an object at `spot_x`, `spot_y`, without starting it.
; In: r0 = kind. Out: w3 = object, or `no_object` if there is no room for it, and r0 = 1 or 0.
make_object:
        pushw w2
        movw w3, #objects
        mov  r2, #0
@find:  ld   r1, [w3+OBJECT_STATE]
        test r1, r1
        jeq  @found
        addw w3, #OBJECT_SIZE
        add  r2, #1
        cmp  r2, #MAX_OBJECTS
        jne  @find
        movw w3, #no_object
        call clear_object
        mov  r0, #0
        popw w2
        ret

@found: push r0
        push r2
        call clear_object
        pop  r0
        st   [w3+OBJECT_INDEX], r0
        call forget_touches
        pop  r0
        st   [w3+OBJECT_KIND_ID], r0
        sub  r0, #1
        mov  r1, #KIND_SIZE
        mul  w2, r0, r1
        addw w2, #kinds
        stw  [w3+OBJECT_KIND], w2
        mov  r0, #LIVE
        st   [w3+OBJECT_STATE], r0
        st   [w3+OBJECT_VISIBLE], r0
        ldw  w0, [spot_x]
        stw  [w3+OBJECT_X + 1], w0
        ldw  w0, [spot_y]
        stw  [w3+OBJECT_Y + 1], w0
        ld   r0, [w2+KIND_IMAGE]
        st   [w3+OBJECT_IMAGE], r0
        ld   r0, [w2+KIND_SOLID]
        st   [w3+OBJECT_SOLID], r0
        ld   r1, [solids]
        add  r1, r0
        st   [solids], r1

        movw w1, w2
        addw w1, #KIND_DEFAULTS
        call run_script

        movw w0, w3
        addw w0, #OBJECT_SIZE
        ldw  w1, [objects_end]
        cmpw w1, w0
        jgeu @made
        stw  [objects_end], w0
@made:  mov  r0, #1
        popw w2
        ret

; Set every byte of an object to 0. In: w3 = object.
clear_object:
        movw w0, w3
        mov  r2, #0
        mov  r3, #OBJECT_SIZE
@byte:  st   [w0], r2
        addw w0, #1
        sub  r3, #1
        jne  @byte
        ret

; In: w3 = object.
start_object:
        ldw  w1, [w3+OBJECT_KIND]
        addw w1, #KIND_START
        jmp  run_script

; `spawn`: make an object at `spot_x`, `spot_y` and start it. `new_object` points to it.
; In: r0 = kind. For scripts.
spawn_object:
        pushw w3
        ldw  w1, [other]
        pushw w1
        call make_object
        test r0, r0
        jeq  @none
        call start_object
@none:  stw  [new_object], w3
        popw w1
        stw  [other], w1
        popw w3
        ret

; `remove`. In: w2 = object. For scripts.
remove_object:
        ld   r0, [w2+OBJECT_STATE]
        cmp  r0, #LIVE
        jne  @done
        mov  r0, #LEAVING
        st   [w2+OBJECT_STATE], r0
        ld   r0, [solids]
        ld   r1, [w2+OBJECT_SOLID]
        sub  r0, r1
        st   [solids], r0
@done:  ret

; Free the objects that were removed in this frame, and find the last one in use.
free_removed:
        pushw w2
        pushw w3
        ldw  w2, [objects_end]
        movw w1, #objects             ; the end, so far
        movw w3, #objects
@next:  cmpw w3, w2
        jgeu @done
        ld   r0, [w3+OBJECT_STATE]
        cmp  r0, #LEAVING
        jne  @kept
        mov  r0, #FREE
        st   [w3+OBJECT_STATE], r0
@kept:  addw w3, #OBJECT_SIZE
        test r0, r0
        jeq  @next
        movw w1, w3
        jmp  @next
@done:  stw  [objects_end], w1
        popw w3
        popw w2
        ret

; The first live object of a kind, or `no_object`, set to zeros, if there is none.
; In: r0 = kind. Out: w2 = object. For scripts.
first_object:
        ldw  w1, [objects_end]
        movw w2, #objects
@next:  cmpw w2, w1
        jgeu @none
        ld   r1, [w2+OBJECT_KIND_ID]
        cmp  r1, r0
        jne  @skip
        ld   r1, [w2+OBJECT_STATE]
        cmp  r1, #LIVE
        jeq  @done
@skip:  addw w2, #OBJECT_SIZE
        jmp  @next
@none:  pushw w3
        movw w3, #no_object
        call clear_object
        popw w3
        movw w2, #no_object
@done:  ret

; `count`. In: r0 = kind. Out: A = how many are live. For scripts.
count_objects:
        pushw w3
        ldw  w3, [objects_end]
        movw w2, #objects
        movw w1, #0
@next:  cmpw w2, w3
        jgeu @done
        ld   r1, [w2+OBJECT_KIND_ID]
        cmp  r1, r0
        jne  @skip
        ld   r1, [w2+OBJECT_STATE]
        cmp  r1, #LIVE
        jne  @skip
        addw w1, #1
@skip:  addw w2, #OBJECT_SIZE
        jmp  @next
@done:  mov  r0, #0
        popw w3
        ret

run_objects:
        pushw w3
        movw w3, #objects
@next:  ldw  w0, [objects_end]        ; a script may have added some
        cmpw w3, w0
        jgeu @done
        ld   r0, [w3+OBJECT_STATE]
        cmp  r0, #LIVE
        jne  @skip
        call run_object
@skip:  addw w3, #OBJECT_SIZE
        jmp  @next
@done:  popw w3
        ret

; One object's frame. In: w3 = object.
run_object:
        pushw w2
        ldw  w2, [w3+OBJECT_KIND]
        call behave
        movw w1, w2
        addw w1, #KIND_UPDATE
        call run_script
        ld   r0, [w3+OBJECT_STATE]
        cmp  r0, #LIVE
        jne  @inside                  ; it removed itself
        call move_object

        ldw  w0, [w3+OBJECT_TIMER]
        cmpw w0, #0
        jles @animate
        subw w0, #1
        stw  [w3+OBJECT_TIMER], w0
        jne  @animate
        movw w1, w2
        addw w1, #KIND_ON_TIMER
        call run_script

@animate:
        call animate
        call check_outside
        jeq  @inside
        ld   r0, [w3+OBJECT_STATE]
        cmp  r0, #LIVE
        jne  @inside
        movw w1, w2
        addw w1, #KIND_LEAVE
        call run_script
        call check_outside            ; its script may have brought it back
        jeq  @inside
        movw w2, w3
        call remove_object
@inside:
        popw w2
        ret

; Show the next picture if this one has had its time. In: w3 = object.
animate:
        ld   r0, [w3+OBJECT_IMAGE]
        test r0, r0
        jeq  @done
        call find_image
        ld   r2, [w0+IMAGE_SPEED]
        test r2, r2
        jeq  @done
        ld   r3, [w3+OBJECT_TICK]
        add  r3, #1
        cmp  r3, r2
        jltu @keep
        ld   r2, [w0+IMAGE_FRAMES]
        ld   r3, [w3+OBJECT_FRAME]
        add  r3, #1
        cmp  r3, r2
        jltu @show
        mov  r3, #1
        st   [w3+OBJECT_FINISHED], r3
        mov  r3, #0
@show:  st   [w3+OBJECT_FRAME], r3
        mov  r3, #0
@keep:  st   [w3+OBJECT_TICK], r3
@done:  ret

; In: r0 = image. Out: w0 = its address in `images`.
find_image:
        sub  r0, #1
        mov  r1, #IMAGE_SIZE
        mul  w0, r0, r1
        addw w0, #images
        ret

; Give an object another image, from its first picture. The same image carries on.
; In: r2 = image, w2 = object. For scripts.
set_image:
        ld   r0, [w2+OBJECT_IMAGE]
        cmp  r0, r2
        jeq  @done
        st   [w2+OBJECT_IMAGE], r2
        mov  r0, #0
        st   [w2+OBJECT_FRAME], r0
        st   [w2+OBJECT_TICK], r0
        st   [w2+OBJECT_FINISHED], r0
@done:  ret

; Whether an object's box is past the left, right or bottom of the room, or far above it.
; In: w3 = object. Out: r0 = 1 or 0, and the flags of testing it.
check_outside:
        pushw w2
        movw w2, #box
        call measure
        ldw  w0, [box + BOX_RIGHT]
        cmpw w0, #0
        jlts @outside
        ldw  w0, [level_columns]
        shlw w0, #3
        ldw  w1, [box + BOX_LEFT]
        cmpw w1, w0
        jges @outside
        ldw  w0, [level_rows]
        shlw w0, #3
        ldw  w1, [box + BOX_TOP]
        cmpw w1, w0
        jges @outside
        ldw  w0, [box + BOX_BOTTOM]
        cmpw w0, #-LEAVE_ABOVE
        jlts @outside
        mov  r0, #0
        jmp  @done
@outside:
        mov  r0, #1
@done:  popw w2
        test r0, r0
        ret
