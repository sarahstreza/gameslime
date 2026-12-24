; The galaxy: every system and place, with their names and descriptions.
;
; To add a place, add it to PLACES in scripts/draw-galaxy.mjs and to the tables in port.asm too, at
; the same position. A new system also needs a row in goods.asm.

.far start_atlas:                     ; copy the systems to where every bank can read them
        movw w0, #systems
        movw w1, #galaxy
        pushw w2
@next:  ldw  w2, [w0]
        stw  [w1], w2
        addw w0, #2
        addw w1, #2
        cmpw w0, #systems + SYSTEMS * SYSTEM_SIZE
        jne  @next
        popw w2
        retf

; Name, place on the map, who rules it, first place, places, traders and patrols among 256 ships,
; clouds, and links. Each link is also in the system at its other end.
systems:
        .word @pectin
        .byte 58, 54, SIDE_CIVIL, 0, 2, 150, 238, 0, 1, 2, 12, 15, NO_LINK, 0   ; 0
        .word @brine
        .byte 76, 42, SIDE_CIVIL, 2, 2, 140, 222, 1, 0, 8, 15, NO_LINK, NO_LINK, 0; 1
        .word @syneresis
        .byte 42, 42, SIDE_CIVIL, 4, 2, 120, 214, 2, 0, 4, 13, NO_LINK, NO_LINK, 0; 2
        .word @terrine
        .byte 18, 18, SIDE_ACCORD, 6, 2, 110, 244, 3, 4, 5, 6, NO_LINK, NO_LINK, 0; 3
        .word @set_point
        .byte 34, 28, SIDE_ACCORD, 11, 1, 80, 216, 4, 2, 3, 5, NO_LINK, NO_LINK, 0; 4
        .word @blancmange
        .byte 38, 8, SIDE_ACCORD, 9, 2, 130, 240, 5, 3, 4, NO_LINK, NO_LINK, NO_LINK, 0; 5
        .word @isinglass
        .byte 8, 36, SIDE_ACCORD, 8, 1, 120, 236, 1, 3, 13, NO_LINK, NO_LINK, NO_LINK, 0; 6
        .word @meniscus
        .byte 108, 18, SIDE_UNSET, 12, 2, 110, 236, 1, 8, 9, 10, NO_LINK, NO_LINK, 0; 7
        .word @slack
        .byte 92, 30, SIDE_UNSET, 14, 1, 90, 214, 6, 1, 7, 10, NO_LINK, NO_LINK, 0; 8
        .word @runnel
        .byte 118, 40, SIDE_UNSET, 15, 2, 120, 220, 2, 7, 14, NO_LINK, NO_LINK, NO_LINK, 0; 9
        .word @undertow
        .byte 90, 8, SIDE_UNSET, 17, 1, 80, 214, 5, 7, 8, NO_LINK, NO_LINK, NO_LINK, 0; 10
        .word @agar
        .byte 42, 88, SIDE_BLOOM, 18, 2, 100, 246, 5, 12, 13, NO_LINK, NO_LINK, NO_LINK, 0; 11
        .word @mycel
        .byte 56, 74, SIDE_BLOOM, 20, 1, 110, 236, 2, 0, 11, NO_LINK, NO_LINK, NO_LINK, 0; 12
        .word @petrichor
        .byte 20, 70, SIDE_BLOOM, 21, 1, 120, 232, 4, 2, 6, 11, NO_LINK, NO_LINK, 0; 13
        .word @dregs
        .byte 106, 68, SIDE_SKIMMER, 22, 1, 40, 60, 6, 9, 15, NO_LINK, NO_LINK, NO_LINK, 0; 14
        .word @scumline
        .byte 82, 64, SIDE_SKIMMER, 23, 1, 50, 60, 3, 0, 1, 14, NO_LINK, NO_LINK, 0; 15
@pectin:     .byte "Pectin", 0
@brine:      .byte "Brine", 0
@syneresis:  .byte "Syneresis", 0
@terrine:    .byte "Terrine", 0
@set_point:  .byte "Set Point", 0
@blancmange: .byte "Blancmange", 0
@isinglass:  .byte "Isinglass", 0
@meniscus:   .byte "Meniscus", 0
@slack:      .byte "Slack", 0
@runnel:     .byte "Runnel", 0
@undertow:   .byte "Undertow", 0
@agar:       .byte "Agar", 0
@mycel:      .byte "Mycel", 0
@petrichor:  .byte "Petrichor", 0
@dregs:      .byte "Dregs", 0
@scumline:   .byte "Scumline", 0

; Name, description, and center in pixels from the middle of its system.
places:
        .word @name_0, @about_0, -30, 20                ; 0, Pectin
        .word @name_1, @about_1, 640, -420              ; 1, Curd Station
        .word @name_2, @about_2, 20, -30                ; 2, Brine
        .word @name_3, @about_3, -620, -460             ; 3, Salt Exchange
        .word @name_4, @about_4, 30, 30                 ; 4, Weep
        .word @name_5, @about_5, -560, 500              ; 5, Whey Point
        .word @name_6, @about_6, -20, -20               ; 6, Terrine
        .word @name_7, @about_7, 600, 520               ; 7, The Mold
        .word @name_8, @about_8, 40, 10                 ; 8, Isinglass
        .word @name_9, @about_9, 0, 30                  ; 9, Blancmange
        .word @name_10, @about_10, -580, 430            ; 10, Skin Yard
        .word @name_11, @about_11, 20, 20               ; 11, Set Point
        .word @name_12, @about_12, -20, 30              ; 12, Meniscus
        .word @name_13, @about_13, 590, -480            ; 13, Surface Tension
        .word @name_14, @about_14, 30, -10              ; 14, Slack
        .word @name_15, @about_15, -30, 10              ; 15, Runnel
        .word @name_16, @about_16, 560, 500             ; 16, Loose Ends
        .word @name_17, @about_17, 10, 40               ; 17, Undertow
        .word @name_18, @about_18, -20, -10             ; 18, Agar
        .word @name_19, @about_19, -600, -440           ; 19, The Dish
        .word @name_20, @about_20, 30, 20               ; 20, Mycel
        .word @name_21, @about_21, -10, -40             ; 21, Petrichor
        .word @name_22, @about_22, 20, -20              ; 22, The Dregs
        .word @name_23, @about_23, -20, 30              ; 23, Scumline
@name_0:     .byte "Pectin", 0
@about_0:    .byte "Orchards to the horizon, and one very long queue at the jam works. Everyone here is from somewhere else, or says so.", 0
@name_1:     .byte "Curd Station", 0
@about_1:    .byte "A wheel of a station that has turned since before the war. The rim smells of solder and warm milk.", 0
@name_2:     .byte "Brine", 0
@about_2:    .byte "Shallow seas, tall cranes. Every trade route in the middle systems crosses here, and Brine takes a little of each.", 0
@name_3:     .byte "Salt Exchange", 0
@about_3:    .byte "Eight warehouses around one loud room. Fortunes are made here by people who can wait, and lost by the rest.", 0
@name_4:     .byte "Weep", 0
@about_4:    .byte "The whole planet leaks. Its wells never run dry, and its people carry umbrellas underground.", 0
@name_5:     .byte "Whey Point", 0
@about_5:    .byte "A web of old antennas, still listening for a fleet that never came back. They have good soup.", 0
@name_6:     .byte "Terrine", 0
@about_6:    .byte "The Accord governs from here, in layers. Each office sits on top of the one it reports to.", 0
@name_7:     .byte "The Mold", 0
@about_7:    .byte "Every Accord citizen is poured here once, for a certificate. It takes a day, and you may not wriggle.", 0
@name_8:     .byte "Isinglass", 0
@about_8:    .byte "Clear ice to the core. The Accord keeps its records in it, where nothing can shift.", 0
@name_9:     .byte "Blancmange", 0
@about_9:    .byte "A soft pink world of retired officers. The lawns are level, and noise is by appointment.", 0
@name_10:    .byte "Skin Yard", 0
@about_10:   .byte "Accord hulls are laid down here and left to form a skin. Buyers may look, from behind the line.", 0
@name_11:    .byte "Set Point", 0
@about_11:   .byte "The last Accord post before free space. Every ship is measured. Anything that wobbles is written down.", 0
@name_12:    .byte "Meniscus", 0
@about_12:   .byte "One ocean, curved up at the edges. The Unset hold their councils on rafts, and the rafts drift apart.", 0
@name_13:    .byte "Surface Tension", 0
@about_13:   .byte "The rebels' great station. It is held together by cable and argument, and has never failed a pressure test.", 0
@name_14:    .byte "Slack", 0
@about_14:   .byte "Dust, wind and unmarked landing fields. Nobody asks what you carry, so it is polite not to say.", 0
@name_15:    .byte "Runnel", 0
@about_15:   .byte "Green clouds run in channels from pole to pole. Couriers learn to fly here, or they learn to swim.", 0
@name_16:    .byte "Loose Ends", 0
@about_16:   .byte "Four wrecks welded into a town. Each quarter still flies the flag of the ship it used to be.", 0
@name_17:    .byte "Undertow", 0
@about_17:   .byte "The night side of the sea glows violet. Locals say the current knows your name. It does not, but it is strong.", 0
@name_18:    .byte "Agar", 0
@about_18:   .byte "The planet is one creature, and it is delighted that you came. It asks how you taste. It means your hobbies.", 0
@name_19:    .byte "The Dish", 0
@about_19:   .byte "Colonies of the Bloom bud here before they travel. The walls are warm. Please do not lean on them.", 0
@name_20:    .byte "Mycel", 0
@about_20:   .byte "Threads run under every street and carry gossip faster than radio. You were expected yesterday.", 0
@name_21:    .byte "Petrichor", 0
@about_21:   .byte "It has just rained. It has always just rained. The Bloom planted this world for the smell.", 0
@name_22:    .byte "The Dregs", 0
@about_22:   .byte "What is left when everything good has floated off. The Skimmers call it home, and charge for parking.", 0
@name_23:    .byte "Scumline", 0
@about_23:   .byte "A sour yellow moon in the busiest lane there is. The Skimmers love it for the view of other people's cargo.", 0
PLACE_NAME    = 0
PLACE_ABOUT   = 2
PLACE_X       = 4
PLACE_Y       = 6
PLACE_SIZE    = 8

; The numbers of the places, by the names that quests.yaml has for them.
PLACE_PECTIN          = 0
PLACE_CURD_STATION    = 1
PLACE_BRINE           = 2
PLACE_SALT_EXCHANGE   = 3
PLACE_WEEP            = 4
PLACE_WHEY_POINT      = 5
PLACE_TERRINE         = 6
PLACE_THE_MOLD        = 7
PLACE_ISINGLASS       = 8
PLACE_BLANCMANGE      = 9
PLACE_SKIN_YARD       = 10
PLACE_SET_POINT       = 11
PLACE_MENISCUS        = 12
PLACE_SURFACE_TENSION = 13
PLACE_SLACK           = 14
PLACE_RUNNEL          = 15
PLACE_LOOSE_ENDS      = 16
PLACE_UNDERTOW        = 17
PLACE_AGAR            = 18
PLACE_THE_DISH        = 19
PLACE_MYCEL           = 20
PLACE_PETRICHOR       = 21
PLACE_THE_DREGS       = 22
PLACE_SCUMLINE        = 23

; In: r0 = place. Out: w0 = its row in `places`.
place_row:
        ext  w0, r0
        shlw w0, #3
        addw w0, #places
        ret

        .var picture_record, COPY_RECORD_SIZE

; Make a system the one the player is in, and load its pictures. In: r0 = system.
.far load_system:
        pushw w2
        pushw w3
        push r0
        call system_row
        movw w1, #system
        mov  r4, #SYSTEM_SIZE
@copy:  ld   r5, [w0]
        st   [w1], r5
        addw w0, #1
        addw w1, #1
        sub  r4, #1
        jne  @copy

        pop  r0                       ; remember the visit
        movw w1, #1
        shlw w1, r0
        ldw  w0, [pilot + PILOT_SEEN]
        or   r0, r2
        or   r1, r3
        stw  [pilot + PILOT_SEEN], w0

        mov  r6, #0
@place: ld   r0, [system + SYSTEM_PLACE]
        add  r0, r6
        call place_row
        movw w2, w0
        mov  r0, r6
        call place_here
        ldw  w1, [w2+PLACE_X]
        stw  [w0+HERE_X], w1
        ldw  w1, [w2+PLACE_Y]
        stw  [w0+HERE_Y], w1
        ld   r0, [system + SYSTEM_PLACE]
        add  r0, r6
        mov  r1, r6
        call load_place
        add  r6, #1
        ld   r0, [system + SYSTEM_PLACES]
        cmp  r6, r0
        jne  @place

        ld   r0, [system + SYSTEM_CLOUD]
        shl  r0, #2                   ; 4 colors for each
        ext  w0, r0
        stw  [picture_record + COPY_FIRST], w0
        movw w0, #cloud_colors
        stw  [picture_record + COPY_ID], w0
        movw w0, #4
        stw  [picture_record + COPY_COUNT], w0
        movw w0, #PALETTE + CLOUD_COLORS * 4
        stw  [picture_record + COPY_TO], w0
        mov  r0, #MEM_RAM
        st   [picture_record + COPY_DEST], r0
        movw w0, #picture_record
        stw  [COPY], w0
        popw w3
        popw w2
        retf

; Load a place's picture and colors. In: r0 = place, r1 = 0 or 1, which of the two in memory.
load_place:
        push r1
        push r0
        mov  r1, #MEM_ASSET
        st   [picture_record + COPY_SOURCE], r1
        mov  r1, #MEM_VIDEO
        st   [picture_record + COPY_DEST], r1
        ext  w0, r0
        shlw w0, #2                   ; 4 images for each
        stw  [picture_record + COPY_FIRST], w0
        movw w0, #place_images
        stw  [picture_record + COPY_ID], w0
        movw w0, #4
        stw  [picture_record + COPY_COUNT], w0
        pop  r3
        pop  r1
        push r1
        push r3
        mov  r0, #0                   ; w0 = 256 x r1
        shlw w0, #4                   ; 4,096 bytes
        addw w0, #PLACE_IMAGES
        stw  [picture_record + COPY_TO], w0
        movw w0, #picture_record
        stw  [COPY], w0

        pop  r0
        ext  w0, r0
        shlw w0, #6                   ; 16 colors of 4 bytes for each
        stw  [picture_record + COPY_FIRST], w0
        movw w0, #place_colors
        stw  [picture_record + COPY_ID], w0
        movw w0, #64
        stw  [picture_record + COPY_COUNT], w0
        pop  r0
        ext  w0, r0
        shlw w0, #6                   ; 64 bytes of palette
        addw w0, #PALETTE + PLACE_COLORS * 4
        stw  [picture_record + COPY_TO], w0
        mov  r0, #MEM_RAM
        st   [picture_record + COPY_DEST], r0
        movw w0, #picture_record
        stw  [COPY], w0
        ret

; ---- Names

.far add_system_name:                 ; to the message. In: r0 = system
        call system_row
        ldw  w0, [w0]
        call add_message
        retf

.far print_system_name:               ; In: r0 = system
        call system_row
        ldw  w0, [w0]
        call print
        retf

.far add_place_name:                  ; to the message. In: r0 = place
        call place_row
        ldw  w0, [w0]
        call add_message
        retf

.far print_place_name:                ; In: r0 = place
        call place_row
        ldw  w0, [w0]
        call print
        retf

.far print_where:                     ; its system too, unless it has the same name. In: r0 = place
        pushw w2
        pushw w3
        mov  r7, r0
        call place_row
        ldw  w2, [w0+PLACE_NAME]
        movw w0, w2
        call print
        mov  r0, r7
        call place_system
        call system_row
        ldw  w3, [w0+SYSTEM_NAME]
        pushw w3
@same:  ld   r0, [w2]
        ld   r1, [w3]
        cmp  r0, r1
        jne  @other
        addw w2, #1
        addw w3, #1
        test r0, r0
        jne  @same
        popw w3
        jmp  @done
@other: movw w0, #@in
        call print
        popw w0
        call print
@done:  popw w3
        popw w2
        retf
@in:    .byte ", in ", 0

.far wrap_place_name:                 ; the same on as many lines as it takes. In: r0 = place
        call place_row
        ldw  w0, [w0+PLACE_NAME]
        call print_wrapped
        retf

.far print_place_about:               ; on as many lines as it takes. In: r0 = place
        call place_row
        ldw  w0, [w0+PLACE_ABOUT]
        call print_wrapped
        retf

; ---- Finding the way

        .var hops, SYSTEMS            ; how many jumps each system is from the course's end
        .var route_changed, 1

; Work out `course_next` and `course_jumps` from here to the system in `course_to`.
.far plan_route:
        pushw w2
        pushw w3
        movw w0, #hops
        mov  r2, #100
@clear: st   [w0], r2
        addw w0, #1
        cmpw w0, #hops + SYSTEMS
        jne  @clear
        ld   r0, [course_to]
        ext  w0, r0
        addw w0, #hops
        mov  r2, #0
        st   [w0], r2

@again: mov  r0, #0                   ; until nothing changes, each system is one more than its nearest link
        st   [route_changed], r0
        mov  r7, #0
@each:  mov  r0, r7
        call nearest_link             ; r0 = jumps from there, r1 = which
        add  r0, #1
        ext  w2, r7
        addw w2, #hops
        ld   r1, [w2]
        cmp  r0, r1
        jgeu @same
        st   [w2], r0
        st   [route_changed], r0
@same:  add  r7, #1
        cmp  r7, #SYSTEMS
        jne  @each
        ld   r0, [route_changed]
        test r0, r0
        jne  @again

        ld   r0, [pilot + PILOT_SYSTEM]
        call nearest_link
        add  r0, #1
        st   [course_jumps], r0
        st   [course_next], r1
        popw w3
        popw w2
        retf

; In: r0 = system. Out: r0 = jumps to the course's end from its best link, r1 = that link.
nearest_link:
        pushw w2
        pushw w3
        call system_row
        movw w2, w0
        mov  r6, #100
        mov  r7, #0
        mov  r3, #LINKS
@next:  ld   r2, [w2+SYSTEM_LINKS]
        cmp  r2, #NO_LINK
        jeq  @done
        ext  w0, r2
        addw w0, #hops
        ld   r0, [w0]
        cmp  r0, r6
        jgeu @worse
        mov  r6, r0
        mov  r7, r2
@worse: addw w2, #1
        sub  r3, #1
        jne  @next
@done:  mov  r0, r6
        mov  r1, r7
        popw w3
        popw w2
        ret

; The direction on the map from here to another system. In: r0 = system. Out: r0 = heading.
.far system_heading:
        call system_row
        ld   r2, [w0+SYSTEM_X]
        ld   r3, [w0+SYSTEM_Y]
        ld   r0, [system + SYSTEM_X]
        ld   r1, [system + SYSTEM_Y]
        sub  r2, r0
        sub  r3, r1
        exts w0, r2
        mov  r2, r3
        push r0
        push r1
        exts w0, r2
        movw w1, w0
        pop  r1
        pop  r0
        call heading_to
        retf

; Four shades for each color of cloud, darkest first.
        .asset cloud_colors, palette
        .byte 12, 12, 25, 0,  17, 17, 35, 0,  25, 25, 46, 0,  35, 35, 57, 0
        .byte 7, 17, 22, 0,  10, 25, 30, 0,  15, 35, 40, 0,  22, 47, 52, 0
        .byte 10, 16, 30, 0,  14, 22, 38, 0,  20, 31, 50, 0,  30, 42, 62, 0
        .byte 22, 15, 10, 0,  30, 20, 9, 0,  40, 27, 15, 0,  52, 37, 22, 0
        .byte 16, 17, 20, 0,  22, 25, 27, 0,  32, 35, 37, 0,  45, 47, 50, 0
        .byte 20, 10, 17, 0,  27, 14, 25, 0,  38, 20, 35, 0,  52, 29, 47, 0
        .byte 22, 12, 12, 0,  30, 17, 12, 0,  41, 25, 16, 0,  55, 35, 22, 0
        .endasset
