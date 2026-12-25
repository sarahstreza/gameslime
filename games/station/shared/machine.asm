; The logo with what this machine is beside it. It needs screen.asm.
;
;       call load_logo          ; once, after `open_screen`
;       movp p0, #text          ; for the third row
;       call show_machine

        .include "logo.asm"

LOGO_TILES   = FREE_VIDEO
LOGO_PALETTE = 1
LOGO_COLUMNS = 12                       ; up to the text beside it

load_logo:
        copy_asset logo_colors, to=PALETTES + LOGO_PALETTE * 512
        copy_asset logo, to=LOGO_TILES
        ret

; In: p0 = text ending in 0.
show_machine:
        pushp p0
        call new_row
        mov  r0, #GREEN_INK
        movp p1, #@name
        call @beside
        mov  r0, #WHITE_INK
        stw  [ink], r0
        mov  r0, #LOGO_COLUMNS
        stw  [column], r0
        ldp  p0, [CPU_SPEED]
        mov  r2, #1000                  ; kilohertz
        div  p0, p0, r2
        pushp p0
        div  p0, p0, r2
        call print_number
        mov  r0, #'.'
        call put_char
        popp p0
        mov  r2, #1000
        mod  r0, p0, r2
        call print_three
        movp p0, #@megahertz
        call print
        ldp  p0, [RAM_SIZE]
        shrp p0, #20
        call print_number
        movp p0, #@megabytes_ram
        call print
        ldp  p0, [VIDEO_SIZE]
        shrp p0, #20
        call print_number
        movp p0, #@megabytes_video
        call print
        popp p1
        mov  r0, #DIM_INK
        call @beside
        call new_row
        ldw  r0, [row]
        sub  r0, #4

; Put the logo in three rows, 2 columns from the left. It scrolls with the text.
; In: r0 = the first, a row of the map. It may be below 0.
        shl  r0, #1                     ; in tiles
        mov  r1, #0                     ; the tile
@row:   and  r0, #MAP_ROWS * 2 - 1
        ext  p2, r0
        shlp p2, #9                     ; ACROSS * 4
        addp p2, #TEXT_MAP + 2 * 4
        mov  r2, #8
@tile:  mov  r6, r1
        add  r6, #(LOGO_TILES - FONT_TILES) / 64
        mov  r7, #LOGO_PALETTE << 8
        stp  [p2], p3
        addp p2, #4
        add  r1, #1
        sub  r2, #1
        jne  @tile
        add  r0, #1
        cmp  r1, #6 * 8
        jne  @row
        ret

@beside:                                ; r0 = ink, p1 = text
        stw  [ink], r0
        mov  r0, #LOGO_COLUMNS
        stw  [column], r0
        movp p0, p1
        call print
        jmp  new_row

@name:  .byte "Slime Station 1", 0
@megahertz:
        .byte " MHz, ", 0
@megabytes_ram:
        .byte " MB of memory, ", 0
@megabytes_video:
        .byte " MB of video memory\n", 0

; Write the last three digits of a number, with their zeros.
; In: r0 = the number.
print_three:
        push r8
        push r9
        mov  r8, #100
@next:  mov  r9, r0
        ext  p0, r0
        div  p1, p0, r8
        mov  r4, #10
        mod  r0, p1, r4
        add  r0, #'0'
        call put_char
        ext  p0, r8
        mov  r2, #10
        div  p0, p0, r2
        mov  r8, r0                     ; 100, 10, 1 and 0
        mov  r0, r9
        test r8, r8
        jne  @next
        pop  r9
        pop  r8
        ret
