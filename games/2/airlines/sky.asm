; The sky: the time of the day, the weather, and what both do to colors, light, sight and wind.
;
; The sun goes where it would really go for the place and the time, on a day in late April. Its height alone decides
; the colors, from a table. The weather then mixes gray into them.

; ---- Time ----

        .var clock, 4                 ; the time in Greenwich: 2^32 is a day, and 0 is midnight
CLOCK_STEP = 829                      ; in 1/60 of a second
        .var time_chosen, 2           ; what the menu says

SUN_NORTH  = 0.2079                   ; sine and cosine of how far north the sun stands: 12 degrees
SUN_ACROSS = 0.9781

        ; Hours as angles from noon, or 0 for one that depends on when the sun rises: then the sign says which one.
NOON      = 1500
        .macro hour angle, sign
        .word \angle, \sign
        .endm
hours:  hour 9500, 0                  ; afternoon
        hour 0, 1                     ; sunset
        hour 32000, 0                 ; night
        hour 0, -1                    ; dawn
        hour -8500, 0                 ; morning
        hour NOON, 0                  ; noon
HOURS   = 6

; Set the clock to what the menu says, for where the plane is. Changes everything.
set_clock:
        ldw  r0, [time_chosen]
        ext  p1, r0
        shlp p1, #2
        addp p1, #hours
        ldp  p4, [p1]                 ; r8 = the angle, r9 = the sign
        test r9, r9
        jeq  @known
        ; When does it stand 2 degrees over the horizon? cos h = (sin 2 - sin lat * sin north) / (cos lat * cos north)
        ldw  r0, [lat + 2]
        sin  p3, r0
        mulf p3, #-SUN_NORTH
        addf p3, #0.035
        cos  p1, r0
        mulf p1, #SUN_ACROSS
        divf p3, p1
        limit p3, -1.0, 1.0           ; in the far north it does not set
        movp p1, p3
        mulf p1, p1
        negf p1
        addf p1, #1
        sqrt p1, p1
        atan2 r8, p1, p3
        test r9, r9
        jges @known
        neg  r8
@known: ; From the sun's time here to that in Greenwich.
        add  r8, #$8000
        ldw  r0, [lon + 2]
        sub  r8, r0
        stw  [clock + 2], r8
        mov  r0, #0
        stw  [clock], r0
        ret

; The day and the weather that the menu says, for where the plane is now. Changes everything.
begin_day:
        call set_clock
        call set_weather
        call look_far
        ldp  p0, [clear_sight]
        stp  [view_far], p0
        call measure_day
        call light_day
        ldw  r0, [lamps_on]
        test r0, r0
        jeq  paint_all_sky
        movf p0, #FIRST_DARK_DETAIL
        stp  [land_detail], p0
        jmp  paint_all_sky

; Show the time of the sun, as hours and minutes. In: p1 = where. Changes p0 to p5.
show_clock:
        movp p5, p1
        ldp  p0, [clock]
        ldp  p1, [lon]
        addp p0, p1
        mov  r2, #1440
        mul  p0, r1, r2
        mov  r0, r1                   ; minutes since midnight
        ext  p0, r0
        mov  r2, #60
        mod  r8, p0, r2
        div  p0, p0, r2
        mov  r9, r0
        mov  r7, #WHITE_TEXT
        mov  r0, r9
        call @two
        mov  r6, #':'
        stp  [p5], p3
        addp p5, #4
        mov  r0, r8
@two:   ext  p0, r0
        mov  r2, #10
        mod  r4, p0, r2
        div  p0, p0, r2
        mov  r6, r0
        add  r6, #'0'
        stp  [p5], p3
        mov  r6, r4
        add  r6, #'0'
        stp  [p5 + 4], p3
        addp p5, #8
        ret

; ---- Colors for each height of the sun ----

; First the sine of its height. Then red, green and blue for six rows of the sky, from the horizon to straight up,
; then for the light of the sun, for that from all sides, and for the sun itself, and last how dark it is.
DAY_COLORS = 28
DAY_SIZE   = 32
        .macro day height
        .float \height
        .endm
days:   day -1.0                                ; night
        .byte 14, 18, 36, 12, 16, 33, 9, 13, 30, 7, 10, 25, 5, 8, 21, 4, 6, 18
        .byte 26, 32, 54, 24, 28, 46, 255, 80, 30, 255
        day -0.3
        .byte 14, 18, 36, 12, 16, 33, 9, 13, 30, 7, 10, 25, 5, 8, 21, 4, 6, 18
        .byte 26, 32, 54, 24, 28, 46, 255, 80, 30, 255
        day -0.17
        .byte 50, 44, 68, 36, 36, 64, 22, 28, 56, 14, 20, 46, 9, 14, 36, 7, 10, 28
        .byte 18, 22, 38, 34, 38, 60, 255, 80, 30, 225
        day -0.07
        .byte 182, 112, 94, 154, 102, 106, 92, 84, 120, 48, 62, 108, 28, 42, 84, 18, 28, 62
        .byte 18, 16, 22, 66, 66, 90, 255, 150, 80, 130
        day 0.0
        .byte 238, 160, 108, 226, 152, 120, 162, 130, 142, 94, 104, 148, 50, 72, 126, 34, 50, 98
        .byte 124, 72, 40, 88, 84, 102, 255, 232, 160, 40
        day 0.087
        .byte 234, 190, 146, 214, 182, 156, 166, 164, 176, 104, 132, 182, 58, 94, 158, 40, 66, 128
        .byte 194, 134, 84, 102, 102, 120, 255, 244, 206, 0
        day 0.24
        .byte 208, 210, 206, 188, 204, 216, 144, 182, 216, 92, 144, 206, 52, 104, 180, 36, 78, 150
        .byte 206, 178, 140, 112, 118, 136, 255, 238, 204, 0
        day 0.45
        .byte 196, 214, 228, 178, 206, 232, 138, 182, 228, 88, 146, 214, 52, 104, 184, 36, 78, 156
        .byte 196, 184, 160, 118, 126, 146, 255, 250, 236, 0
        day 1.1
        .byte 196, 214, 228, 178, 206, 232, 138, 182, 228, 88, 146, 214, 52, 104, 184, 36, 78, 156
        .byte 200, 192, 172, 118, 126, 146, 255, 252, 244, 0

        ; All of these now, as floating-point numbers.
        .var day_now, DAY_COLORS * 4
DAY_SUN   = 18 * 4                    ; bytes from its start
DAY_BASE  = 21 * 4
DAY_DISC  = 24 * 4
DAY_DARK  = 27 * 4

        .var sun_way, 12              ; the direction to the sun: east, up and north
        .var gray, 4                  ; how much the clouds take away of all colors, from 0 to 1
        .var haze_color, 2            ; what the sky at the horizon and far land are painted with now

; Where is the sun, and which colors does that make? Changes everything.
measure_day:
        ldp  p0, [clock]
        ldp  p1, [lon]
        addp p0, p1
        mov  r12, r1
        sub  r12, #$8000              ; how far the sun is past noon here
        ldw  r13, [lat + 2]
        sin  p0, r12
        mulf p0, #-SUN_ACROSS
        stp  [sun_way], p0
        cos  p2, r12
        mulf p2, #SUN_ACROSS          ; toward the equator
        sin  p0, r13
        cos  p1, r13
        movp p4, p0
        mulf p4, #SUN_NORTH
        movp p5, p1
        mulf p5, p2
        addf p4, p5
        stp  [sun_way + 4], p4
        mulf p1, #SUN_NORTH
        mulf p0, p2
        subf p1, p0
        stp  [sun_way + 8], p1
        ; The two lines of the table around that height.
        movp p7, #days
@line:  ldp  p0, [p7 + DAY_SIZE]
        cmpf p0, p4
        jgts @found
        addp p7, #DAY_SIZE
        jmp  @line
@found: ldp  p1, [p7]
        subf p4, p1
        subf p0, p1
        divf p4, p0                   ; p4 = how far it is from the first to the second one
        addp p7, #4
        movp p6, #day_now
        mov  r10, #DAY_COLORS
@color: ldb  r0, [p7]
        ldb  r1, [p7 + DAY_SIZE]
        ext  p2, r0
        ext  p3, r1
        itof p2, p2
        itof p3, p3
        subf p3, p2
        mulf p3, p4
        addf p2, p3
        stp  [p6], p2
        addp p7, #1
        addp p6, #4
        sub  r10, #1
        jne  @color
        jmp  gray_colors

; Clouds take the colors away: all of the sky gets that of the haze, without its hue.
gray_colors:
        ldp  p5, [gray]
        cmpf p5, #0
        jeq  @done
        ldp  p0, [day_now]
        ldp  p1, [day_now + 4]
        addf p0, p1
        addf p0, p1
        ldp  p1, [day_now + 8]
        addf p0, p1
        mulf p0, #0.25 * 0.8
        movp p4, p0
        movp p6, #day_now
        mov  r0, #18
@sky:   ldp  p1, [p6]
        movp p2, p4
        subf p2, p1
        mulf p2, p5
        addf p1, p2
        stp  [p6], p1
        addp p6, #4
        sub  r0, #1
        jne  @sky
        ; Less sun, and a part of that comes from everywhere.
        mov  r0, #3
@light: ldp  p1, [p6]
        movp p2, p1
        mulf p2, p5
        movp p3, p2
        mulf p2, #0.92
        subf p1, p2
        stp  [p6], p1
        mulf p3, #0.35
        ldp  p1, [p6 + DAY_BASE - DAY_SUN]
        addf p1, p3
        stp  [p6 + DAY_BASE - DAY_SUN], p1
        addp p6, #4
        sub  r0, #1
        jne  @light
@done:  ret

; A color for the screen or the 3D unit. In: p7 = three numbers from 0 to 255. Out: r0. Changes r1 to r5.
mix_color:
        ldp  p0, [p7 + 8]
        call @channel
        mov  r5, r0
        shl  r5, #5
        ldp  p0, [p7 + 4]
        call @channel
        or   r5, r0
        shl  r5, #5
        ldp  p0, [p7]
        call @channel
        or   r0, r5
        or   r0, #COLOR_SOLID
        ret
@channel:
        mulf p0, #31.0 / 255
        addf p0, #0.5
        ftoi p0, p0
        cmp  r0, #31
        jles @fits
        mov  r0, #31
@fits:  ret

; ---- Painting it ----

; The picture of the sky is 4 pixels wide. The rows below the horizon have the color of the haze, and so has far
; land. Above it are bands from one color of the table to the next. A picture of the flight repaints only
; some rows, from the horizon up, because the colors change slowly.
SKY_BANDS  = 5
SKY_PARTS  = 64                       ; rows for each picture
bands:  .word 512, 480, 420, 330, 180, 0

        .var sky_colors, 18 * 4       ; those that are being painted
        .var sky_row, 2               ; the next one is above this. 0 begins again
        .var sky_band, 2
        .var sky_left, 2
        .var sky_steps, 12            ; three numbers: how much each channel changes for a row
        .var sky_now, 12              ; right after them

; All of it at once.
paint_all_sky:
        mov  r0, #0
        stw  [sky_row], r0
        mov  r0, #SKY_ROWS / 2
        jmp  paint_rows_of_sky
paint_sky:
        mov  r0, #SKY_PARTS
; In: r0 = how many rows. Changes everything.
paint_rows_of_sky:
        stw  [sky_left], r0
        ldw  r0, [sky_row]
        test r0, r0
        jne  @row
        ; From the horizon again, with the colors of now.
        copy_bytes day_now, sky_colors, 18 * 4
        movp p7, #sky_colors
        call mix_color
        stw  [haze_color], r0
        call fill_low_sky
        mov  r0, #SKY_ROWS / 2
        stw  [sky_row], r0
        mov  r0, #0
        stw  [sky_band], r0
        call next_band
@row:   ldw  r0, [sky_row]
        sub  r0, #1
        stw  [sky_row], r0
        ext  p6, r0
        shlp p6, #3                   ; 4 pixels of 2 bytes
        addp p6, #SKY_AT
        ; The channels in 16ths of a shade.
        and  r0, #3
        shl  r0, #2
        ext  p7, r0
        addp p7, #pattern
        ldp  p0, [sky_now]
        mulf p0, #31.0 * 16 / 255
        ftoi p4, p0
        ldp  p0, [sky_now + 4]
        mulf p0, #31.0 * 16 / 255
        ftoi p5, p0
        mov  r9, r10
        ldp  p0, [sky_now + 8]
        mulf p0, #31.0 * 16 / 255
        ftoi p5, p0
        mov  r11, #4
@pixel: ldb  r3, [p7]
        mov  r0, r10
        add  r0, r3
        shr  r0, #4
        shl  r0, #5
        mov  r1, r9
        add  r1, r3
        shr  r1, #4
        or   r0, r1
        shl  r0, #5
        mov  r1, r8
        add  r1, r3
        shr  r1, #4
        or   r0, r1
        or   r0, #COLOR_SOLID
        stw  [p6], r0
        addp p6, #2
        addp p7, #1
        sub  r11, #1
        jne  @pixel
        movp p5, #0
@move:  movp p0, p5
        addp p0, #sky_steps
        ldp  p1, [p0 + 12]
        ldp  p2, [p0]
        addf p1, p2
        stp  [p0 + 12], p1
        addp p5, #4
        cmpp p5, #12
        jne  @move
        ldw  r0, [sky_row]
        test r0, r0
        jeq  @done
        call at_band
        jne  @on
        call next_band
@on:    ldw  r0, [sky_left]
        sub  r0, #1
        stw  [sky_left], r0
        jne  @row
@done:  ret
pattern: .byte 0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5

; Out: Z = whether the row is where the next band begins. Changes p0 and p1.
at_band:
        ldw  r0, [sky_band]
        ext  p1, r0
        shlp p1, #1
        addp p1, #bands
        ldw  r0, [p1]
        ldw  r1, [sky_row]
        cmp  r0, r1
        ret

; Begin the band from here to the next color. Changes p0 to p5.
next_band:
        ldw  r8, [sky_band]
        ext  p2, r8
        shlp p2, #1
        addp p2, #bands
        ldw  r0, [p2]
        ldw  r1, [p2 + 2]
        sub  r0, r1
        ext  p3, r0
        itof p3, p3                   ; rows in it
        mov  r9, #12
        mul  p1, r8, r9
        addp p1, #sky_colors
        add  r8, #1
        stw  [sky_band], r8
        movp p2, #sky_steps
@channel:
        ldp  p0, [p1]
        stp  [p2 + 12], p0
        ldp  p5, [p1 + 12]
        subf p5, p0
        divf p5, p3
        stp  [p2], p5
        addp p1, #4
        addp p2, #4
        cmpp p2, #sky_steps + 12
        jne  @channel
        ret

fill_low_sky:
        ldw  r0, [haze_color]
        mov  r1, r0                   ; two pixels
        stp  [low_fill + COPY_FROM], p0
        mov  r0, #COPY_FILL
        stw  [low_fill + COPY_MODE], r0
        mov  r0, #1
        stw  [low_fill + COPY_ROWS], r0
        movp p0, #SKY_AT + SKY_ROWS / 2 * SKY_WIDE * 2
        stp  [low_fill + COPY_TO], p0
        movp p0, #SKY_ROWS / 2 * SKY_WIDE * 2
        stp  [low_fill + COPY_COUNT], p0
        movp p0, #low_fill
        stp  [COPY], p0
        ret
        .var low_fill, COPY_RECORD_SIZE

; ---- The weather ----

        .var weather_chosen, 2        ; what the menu says
        .var weather_now, 2           ; and what is coming, which is the same but for the weather that changes
        .var weather_left, 4          ; seconds until there is another one
        .var weather_dice, 2
        ; The numbers of the weather, in the order of the table. Each goes slowly to where it should be.
        .var few_clouds, 4            ; which part of the sky has clouds of its own
        .var gray_clouds, 4           ; how much there is of one gray sheet
        .var cloud_base, 4            ; meters over the land
        .var clear_sight, 4           ; meters one can see
        .var rain, 4
        .var wind, 4                  ; meters a second
        .var cloud_sight, 4           ; meters one can see inside of the sheet
WEATHER_NUMBERS = 7
WEATHER_SIZE    = WEATHER_NUMBERS * 4
        .var land_level, 4            ; how high the land around is, slowly
        .var wind_from, 2             ; an angle from true north
        .var gust_time, 2
        .var gust_share, 4            ; how much of the wind comes and goes

        .macro weather few, sheet, base, sight, rain, wind, inside
        .float \few, \sheet, \base, \sight, \rain, \wind, \inside
        .endm
weathers:
        weather 0.34, 0.0, 1300.0, 90000.0, 0.0, 3.0, 90.0    ; a few clouds
        weather 0.0, 0.0, 1800.0, 110000.0, 0.0, 1.5, 90.0    ; clear
        weather 0.0, 1.0, 900.0, 40000.0, 0.0, 4.5, 90.0      ; gray
        weather 0.0, 1.0, 550.0, 9000.0, 1.0, 7.0, 90.0       ; rain
        weather 0.0, 1.0, 0.0, 1800.0, 0.0, 0.5, 1800.0       ; fog: a cloud on the ground
        weather 0.0, 1.0, 130.0, 4000.0, 0.0, 3.0, 90.0       ; low clouds
FOG        = 4
LOW_CLOUDS = 5
CHANGING = 6
WEATHERS = 7
CLEAR_SIGHT = 110000.0
WEATHER_LASTS = 420.0                 ; seconds that one stays, when it changes

; Out: p7 = the numbers of the weather that is coming. Changes r0 to r3.
coming_weather:
        ldw  r0, [weather_now]
        mov  r1, #WEATHER_SIZE
        mul  p1, r0, r1
        addp p1, #weathers
        movp p7, p1
        ret

; Begin with what the menu says, all at once. Changes everything.
set_weather:
        ldw  r0, [weather_chosen]
        cmp  r0, #CHANGING
        jltu @known
        ldw  r1, [FRAME]              ; nobody presses a button in the same frame twice
        mov  r2, #CHANGING
        ext  p2, r1
        mod  r0, p2, r2
@known: stw  [weather_now], r0
        movf p0, #WEATHER_LASTS
        stp  [weather_left], p0
        call coming_weather
        movp p6, #few_clouds
@next:  ldp  p0, [p7]
        stp  [p6], p0
        addp p7, #4
        addp p6, #4
        cmpp p6, #few_clouds + WEATHER_SIZE
        jne  @next
        ldp  p0, [ground_below]
        stp  [land_level], p0
        ; The wind comes from about ahead of the runway that was chosen, as it should for a start and for a landing.
        ldw  r0, [FRAME]
        mov  r1, #40503
        mul  p1, r0, r1
        mov  r0, r3
        xor  r0, r2
        stw  [weather_dice], r0
        sar  r0, #3                   ; up to 22 degrees to either side
        ldw  r1, [chosen_heading]
        add  r0, r1
        stw  [wind_from], r0
        jmp  blow

; The weather of the next picture. Changes everything.
measure_weather:
        ; How long was the last picture for the clock? In a pause that is 0.
        ldw  r0, [flown]
        ext  p2, r0
        itof p2, p2
        mulf p2, #STEP
        stp  [picture_seconds], p2
        ldw  r0, [weather_chosen]
        cmp  r0, #CHANGING
        jne  @stays
        ldp  p0, [weather_left]
        subf p0, p2
        cmpf p0, #0
        jges @lasts
        ; Another one: the next or the one before, so that it seldom jumps from clear to rain.
        ldw  r0, [weather_dice]
        mov  r1, #25173
        mul  p1, r0, r1
        add  r2, #13849
        stw  [weather_dice], r2
        shr  r2, #8
        ldw  r0, [weather_now]
        and  r2, #3
        shl  r0, #2
        or   r0, r2
        ext  p1, r0
        addp p1, #@after
        ldb  r0, [p1]
        stw  [weather_now], r0
        movf p0, #WEATHER_LASTS
@lasts: stp  [weather_left], p0
@stays: ; Each number goes to where it should be. That takes about two minutes.
        call coming_weather
        ldp  p2, [picture_seconds]
        mulf p2, #0.02
        limit p2, 0.0, 1.0
        movp p6, #few_clouds
@next:  ldp  p0, [p7]
        ldp  p1, [p6]
        subf p0, p1
        mulf p0, p2
        addf p0, p1
        stp  [p6], p0
        addp p7, #4
        addp p6, #4
        cmpp p6, #few_clouds + WEATHER_SIZE
        jne  @next
        ldp  p0, [ground_below]
        ldp  p1, [land_level]
        subf p0, p1
        mulf p0, p2
        mulf p0, #0.5
        addf p0, p1
        stp  [land_level], p0
        call blow
        jmp  look_far
        ; What can follow each: four numbers.
@after: .byte 1, 1, 2, 2                          ; a few clouds
        .byte 0, 0, 4, 4                          ; clear
        .byte 3, 3, 0, 0                          ; gray
        .byte 2, 2, 0, 5                          ; rain
        .byte 1, 0, 1, 5                          ; fog
        .byte 2, 2, 4, 3                          ; low clouds
        .var picture_seconds, 4

SHEET_DEEP = 260.0                    ; how thick the gray clouds are
SHEET_BROKEN = 0.25                   ; from this much of them on they are a sheet with holes
SHEET_WHOLE  = 0.7                    ; and from here on without any
; How far can one see, and how gray is it? Changes everything.
look_far:
        ldp  p4, [clear_sight]
        ldp  p5, [plane_y]
        ldp  p0, [land_level]
        subf p5, p0                   ; how high the plane is over the land
        movf p6, #0                   ; how gray
        ldp  p0, [clear_sight]
        cmpf p0, #12000
        jges @bright
        movf p6, #0.75
@bright:
        ldp  p0, [gray_clouds]
        cmpf p0, #SHEET_WHOLE
        jles @seen
        ; In the sheet one sees nothing, and over it all is bright.
        movp p6, p0
        ldp  p0, [cloud_base]
        movp p1, p5
        subf p1, p0                   ; how far it is over the base
        cmpf p1, #-60
        jles @seen
        cmpf p1, #SHEET_DEEP + 60
        jges @over
        ; Toward its middle, from both sides.
        subf p1, #SHEET_DEEP / 2
        absf p1
        subf p1, #SHEET_DEEP / 2
        limit p1, 0.0, 60.0
        divf p1, #60
        mulf p1, p1
        mulf p1, #2500
        ldp  p0, [cloud_sight]
        addf p1, p0
        cmpf p1, p4
        jges @seen
        movp p4, p1
        jmp  @seen
@over:  movf p6, #0
        movf p4, #CLEAR_SIGHT
@seen:  ; In one of the small clouds? `draw_clouds` has looked.
        ldp  p0, [cloud_near]
        cmpf p0, #220
        jges @out
        movf p1, #0.7
        cmpf p1, p6
        jles @gray
        movp p6, p1
@gray:  mulf p0, p0
        mulf p0, #0.03
        addf p0, #90
        cmpf p0, p4
        jges @out
        movp p4, p0
@out:   ; What one cannot see through is gray all the way up.
        movp p0, p4
        mulf p0, #-1.0 / 7000
        addf p0, #1
        cmpf p0, p6
        jles @known
        movp p6, p0
@known: ; Not at once, or it would flash.
        ldp  p0, [view_far]
        subf p4, p0
        cmpf p4, #0
        jges @clears
        mulf p4, #0.3
        jmp  @far
@clears:
        mulf p4, #0.06
@far:   addf p0, p4
        stp  [view_far], p0
        movp p0, p6
        ease gray, 0.12
        ret

; The wind, with gusts. It is stronger higher up. Changes everything.
blow:
        ldw  r8, [gust_time]
        ldw  r0, [steps]              ; a faster clock does not bring more of them in a second
        add  r8, r0
        stw  [gust_time], r8
        ldp  p4, [wind]               ; r8 is a part of p4
        ldw  r10, [gust_time]
        mov  r0, #211
        mul  p1, r10, r0
        sin  p3, r2
        mov  r0, #487
        mul  p1, r10, r0
        sin  p1, r2
        mulf p1, #0.6
        addf p3, p1
        movp p1, p4
        mulf p1, #0.035               ; the stronger, the more of it comes in gusts
        limit p1, 0.0, 0.25
        ; It would only shake the plane, so the faster the clock, the less of them is left.
        ldw  r0, [time_rate]
        ext  p0, r0
        itof p2, p0
        movp p0, p1
        divf p0, p2
        ease gust_share, 0.06
        mulf p3, p0
        addf p3, #1
        ldp  p0, [above_ground]
        limit p0, 0.0, 1500.0
        mulf p0, #0.001
        addf p3, p0
        mulf p4, p3
        ldw  r0, [wind_from]
        sin  p1, r0
        mulf p1, p4
        negf p1
        stp  [wind_x], p1
        cos  p1, r0
        mulf p1, p4
        negf p1
        stp  [wind_z], p1
        ret

; ---- Drawing it ----

        .var day_paints, PAINTS * MATERIAL_SIZE ; the paints with the light of now
        .var day_lights, 2 * LIGHT_SIZE
        .var cloud_near, 4            ; meters to the closest cloud's middle
        .var dark, 2                  ; 0 to 255
        .var lamps_on, 2              ; 1 if the runways have their lamps on
lights: .word LIGHT_BASE, 0
        .float 0.0, 0.0, 0.0, 0.0
        .word LIGHT_SUN, 0
        .float 0.0, 1.0, 0.0, 0.0

; What the day and the weather change, before the list is made. Changes everything.
make_day:
        call measure_weather
        call measure_day
        call paint_sky
; The light and the paints.
light_day:
        ldp  p0, [day_now + DAY_DARK]
        ftoi p0, p0
        stw  [dark], r0
        mov  r2, #0
        cmp  r0, #35
        jltu @bright
        mov  r2, #1
@bright:
        ldp  p0, [view_far]
        cmpf p0, #5000
        jges @lamps
        mov  r2, #1
@lamps: stw  [lamps_on], r2
        copy_bytes lights, day_lights, 2 * LIGHT_SIZE
        movp p7, #day_now + DAY_BASE
        call mix_color
        stw  [day_lights + LIGHT_COLOR], r0
        movp p7, #day_now + DAY_SUN
        call mix_color
        stw  [day_lights + LIGHT_SIZE + LIGHT_COLOR], r0
        ; From the sun, or at night from the moon on the other side.
        ldp  p0, [sun_way]
        ldp  p1, [sun_way + 4]
        ldp  p2, [sun_way + 8]
        cmpf p1, #-0.07
        jges @sun
        negf p0
        negf p1
        negf p2
@sun:   stp  [day_lights + LIGHT_SIZE + LIGHT_X], p0
        stp  [day_lights + LIGHT_SIZE + LIGHT_Y], p1
        stp  [day_lights + LIGHT_SIZE + LIGHT_Z], p2
        copy_bytes paints, day_paints, PAINTS * MATERIAL_SIZE
        ; Clouds have the light of all of it.
        movp p5, #0
@cloud: movp p6, p5
        addp p6, #day_now + DAY_SUN
        ldp  p0, [p6]
        ldp  p1, [p6 + DAY_BASE - DAY_SUN]
        addf p0, p1
        movp p2, p0
        mulf p0, #0.92
        addp p5, #cloud_light
        stp  [p5], p0
        mulf p2, #0.62
        stp  [p5 + 12], p2
        subp p5, #cloud_light - 4
        cmpp p5, #12
        jne  @cloud
        movp p7, #cloud_light
        call mix_color
        stw  [day_paints + CLOUD_PAINT * MATERIAL_SIZE + MATERIAL_COLOR], r0
        ; The sheet is dark from below.
        ldp  p0, [camera + CAMERA_Y]
        ldp  p1, [cloud_height]
        addf p1, #SHEET_DEEP / 2
        movp p7, #cloud_light
        cmpf p0, p1
        jges @top
        movp p7, #cloud_light + 12
@top:   call mix_color
        stw  [day_paints + SHEET_PAINT * MATERIAL_SIZE + MATERIAL_COLOR], r0
        ldp  p0, [gray_clouds]
        cmpf p0, #SHEET_WHOLE
        jges @whole
        movp p0, #BROKEN_AT
        stp  [day_paints + SHEET_PAINT * MATERIAL_SIZE + MATERIAL_IMAGE], p0
@whole: movp p7, #day_now + DAY_DISC
        call mix_color
        stw  [day_paints + SUN_PAINT * MATERIAL_SIZE + MATERIAL_COLOR], r0
        ; Stars come out one after the other, or so it seems.
        ldw  r0, [dark]
        shr  r0, #3
        mov  r1, r0
        shl  r1, #5
        or   r0, r1
        shl  r1, #5
        or   r0, r1
        or   r0, #COLOR_SOLID
        stw  [day_paints + STAR_PAINT * MATERIAL_SIZE + MATERIAL_COLOR], r0
        ; Towns have other textures at night, with light of their own.
        ldw  r0, [dark]
        cmp  r0, #60
        jltu @done
        sub  r0, #40
        shl  r0, #1
        cmp  r0, #256
        jleu @glow
        mov  r0, #256
@glow:  stw  [day_paints + (LAND_PAINT + SUBURB) * MATERIAL_SIZE + MATERIAL_GLOW], r0
        stw  [day_paints + (LAND_PAINT + CITY) * MATERIAL_SIZE + MATERIAL_GLOW], r0
        stw  [day_paints + (LAND_PAINT + DOWNTOWN) * MATERIAL_SIZE + MATERIAL_GLOW], r0
        stw  [day_paints + OFFICE_PAINT * MATERIAL_SIZE + MATERIAL_GLOW], r0
        movp p0, #SUBURB_NIGHT_AT
        stp  [day_paints + (LAND_PAINT + SUBURB) * MATERIAL_SIZE + MATERIAL_IMAGE], p0
        movp p0, #CITY_NIGHT_AT
        stp  [day_paints + (LAND_PAINT + CITY) * MATERIAL_SIZE + MATERIAL_IMAGE], p0
        movp p0, #DOWNTOWN_NIGHT_AT
        stp  [day_paints + (LAND_PAINT + DOWNTOWN) * MATERIAL_SIZE + MATERIAL_IMAGE], p0
        movp p0, #OFFICE_NIGHT_AT
        stp  [day_paints + OFFICE_PAINT * MATERIAL_SIZE + MATERIAL_IMAGE], p0
@done:  ret
        .var cloud_light, 24          ; the color of a cloud from the side, and from below

HEAVEN = 150000.0                     ; how far away the sun and the stars are drawn

; The stars, the sun and the moon. They come before everything else, and before the haze. Changes everything.
draw_heaven:
        ldp  p0, [gray]
        cmpf p0, #0.6
        jges @done
        ldp  p0, [view_far]
        cmpf p0, #6000
        jles @done
        ldw  r0, [dark]
        cmp  r0, #90
        jltu @sun
        call new_place
        call @around
        movf p0, #HEAVEN / 100
        stp  [p5 + PLACE_SCALE_X], p0
        stp  [p5 + PLACE_SCALE_Y], p0
        stp  [p5 + PLACE_SCALE_Z], p0
        movp p0, #stars
        call add_mesh
        movf p6, #-1                  ; the full moon, always across from the sun
        movp p7, #moon_board
        ldp  p0, [sun_way + 4]
        cmpf p0, #0.02
        jges @sun
        movf p4, #HEAVEN * 0.075
        call @board
@sun:   ldp  p0, [sun_way + 4]
        cmpf p0, #-0.12
        jles @done
        movf p6, #1
        movp p7, #sun_board
        movf p4, #HEAVEN * 0.15
; In: p6 = 1 or -1 for the way to the sun, p7 = the mesh, p4 = its half.
@board: call new_place
        call @around
        ldp  p0, [sun_way]
        mulf p0, p6
        ldp  p1, [sun_way + 8]
        mulf p1, p6
        atan2 r4, p0, p1
        stw  [p5 + PLACE_ANGLE_Y], r4
        mulf p0, #HEAVEN
        mulf p1, #HEAVEN
        ldp  p2, [p5 + PLACE_X]
        addf p2, p0
        stp  [p5 + PLACE_X], p2
        ldp  p2, [p5 + PLACE_Z]
        addf p2, p1
        stp  [p5 + PLACE_Z], p2
        ldp  p0, [sun_way + 4]
        mulf p0, p6
        movp p1, p0
        mulf p1, #HEAVEN
        ldp  p2, [p5 + PLACE_Y]
        addf p2, p1
        stp  [p5 + PLACE_Y], p2
        movp p1, p0
        mulf p1, p1
        negf p1
        addf p1, #1
        sqrt p1, p1
        atan2 r4, p0, p1
        stw  [p5 + PLACE_ANGLE_X], r4
        stp  [p5 + PLACE_SCALE_X], p4
        stp  [p5 + PLACE_SCALE_Y], p4
        movp p0, p7
        jmp  add_mesh
@done:  ret
@around:
        ldp  p0, [camera + CAMERA_X]
        stp  [p5 + PLACE_X], p0
        ldp  p0, [camera + CAMERA_Y]
        stp  [p5 + PLACE_Y], p0
        ldp  p0, [camera + CAMERA_Z]
        stp  [p5 + PLACE_Z], p0
        ret

; ---- Clouds ----

CLOUD_CELL  = 3                       ; one cloud at most in 2^3 cells, which is 4.9 km
CLOUD_RINGS = 6                       ; so many to each side
        .var cloud_i, 2
        .var cloud_j, 2
        .var cloud_x, 4               ; the southwest corner of the plane's own square
        .var cloud_z, 4
        .var cloud_wide, 4
        .var cloud_height, 4
        .var cloud_some, 2            ; how many of 256 squares have one

; Changes everything.
draw_clouds:
        movf p0, #100000
        stp  [cloud_near], p0
        ldp  p0, [cloud_base]
        ldp  p1, [land_level]
        addf p0, p1
        stp  [cloud_height], p0
        ldp  p0, [gray_clouds]
        cmpf p0, #SHEET_BROKEN
        jgts draw_sheet
        ldp  p0, [few_clouds]
        mulf p0, #256
        ftoi p0, p0
        stw  [cloud_some], r0
        cmp  r0, #4
        jltu @done
        ; Where the plane is in its square.
        ldp  p0, [lon]
        and  r1, #7
        itof p0, p0
        ldp  p1, [east_meters]
        mulf p0, p1
        negf p0
        stp  [cloud_x], p0
        ldp  p0, [lat]
        and  r1, #7
        itof p0, p0
        mulf p0, #-STEP_METERS
        stp  [cloud_z], p0
        ldp  p0, [across]
        mulf p0, #CELL_METERS * 8
        stp  [cloud_wide], p0
        mov  r0, #-CLOUD_RINGS
        stw  [cloud_j], r0
@row:   mov  r0, #-CLOUD_RINGS
        stw  [cloud_i], r0
@next:  ldw  r8, [lon + 2]
        sar  r8, #CLOUD_CELL
        ldw  r0, [cloud_i]
        add  r8, r0
        ldw  r9, [lat + 2]
        sar  r9, #CLOUD_CELL
        ldw  r0, [cloud_j]
        add  r9, r0
        ; Its dice.
        mov  r0, #40503
        mul  p1, r8, r0
        mov  r1, #30103
        mul  p2, r9, r1
        xor  r2, r4
        mov  r4, r2
        shr  r4, #7
        xor  r2, r4
        mov  r0, #25173
        mul  p2, r2, r0
        mov  r10, r4                  ; r10 = 16 of them
        mov  r11, r5
        mov  r0, r10
        shr  r0, #8
        ldw  r1, [cloud_some]
        cmp  r0, r1
        jgeu @skip
        ; Where in the square?
        mov  r0, r10
        and  r0, #15
        ldw  r1, [cloud_i]
        shl  r1, #4
        add  r0, r1
        exts p0, r0
        itof p0, p0
        mulf p0, #1.0 / 16
        ldp  p1, [cloud_wide]
        mulf p0, p1
        ldp  p1, [cloud_x]
        addf p0, p1
        movp p6, p0                   ; east
        mov  r2, r10
        shr  r2, #4
        and  r2, #15
        ldw  r3, [cloud_j]
        shl  r3, #4
        add  r2, r3
        exts p1, r2
        itof p1, p1
        mulf p1, #CELL_METERS * 8 / 16
        ldp  p2, [cloud_z]
        addf p1, p2
        movp p7, p1                   ; and north
        ; Too far, or behind the camera?
        ldp  p2, [camera_ahead]
        mulf p2, p0
        ldp  p3, [camera_ahead + 8]
        mulf p3, p1
        addf p2, p3
        cmpf p2, #-1500
        jlts @skip
        mulf p0, p0
        mulf p1, p1
        addf p0, p1
        sqrt p0, p0
        ldp  p1, [view_far]
        cmpf p0, p1
        jges @skip
        pushp p0
        call new_place
        stp  [p5 + PLACE_X], p6
        stp  [p5 + PLACE_Z], p7
        ldw  r0, [camera + CAMERA_ANGLE_Y]
        stw  [p5 + PLACE_ANGLE_Y], r0
        ; From 700 to 1,700 m to each side.
        call @size
        stp  [p5 + PLACE_SCALE_X], p0
        movp p1, p0
        mulf p1, #0.75
        stp  [p5 + PLACE_SCALE_Y], p1
        ldp  p2, [cloud_height]
        ldp  p3, [cloud_lift]
        addf p2, p3
        stp  [p5 + PLACE_Y], p2
        ; How close is its middle?
        mulf p1, #0.45
        addf p2, p1
        ldp  p3, [plane_y]
        subf p2, p3
        absf p2
        mulf p2, #2
        popp p0
        mulf p0, #0.5
        addf p0, p2
        ldp  p1, [cloud_near]
        cmpf p0, p1
        jges @farther
        stp  [cloud_near], p0
@farther:
        ldp  p0, [cloud_mesh]
        call add_mesh
@skip:  ldw  r0, [cloud_i]
        add  r0, #1
        stw  [cloud_i], r0
        cmp  r0, #CLOUD_RINGS + 1
        jne  @next
        ldw  r0, [cloud_j]
        add  r0, #1
        stw  [cloud_j], r0
        cmp  r0, #CLOUD_RINGS + 1
        jne  @row
@done:  ret
; More dice of the square, since `new_place` took those from above: its size, its height and its picture. Out: p0 = its half. Changes p1 to p4.
@size:  ldw  r8, [lon + 2]
        sar  r8, #CLOUD_CELL
        ldw  r0, [cloud_i]
        add  r8, r0
        ldw  r9, [lat + 2]
        sar  r9, #CLOUD_CELL
        ldw  r0, [cloud_j]
        add  r9, r0
        mov  r0, #28411
        mul  p1, r8, r0
        mov  r1, #17317
        mul  p2, r9, r1
        xor  r2, r4
        mov  r4, r2
        shr  r4, #6
        xor  r2, r4
        mov  r0, r2
        shr  r0, #4
        and  r0, #3
        ext  p2, r0
        shlp p2, #2
        addp p2, #cloud_meshes
        ldp  p3, [p2]
        stp  [cloud_mesh], p3
        mov  r0, r2
        and  r0, #15
        ext  p0, r0
        itof p0, p0
        mulf p0, #22
        stp  [cloud_lift], p0
        shr  r2, #8
        ext  p0, r2
        itof p0, p0
        mulf p0, #4
        addf p0, #700
        ret
        .var cloud_mesh, 4
        .var cloud_lift, 4
cloud_meshes: .long cloud_0, cloud_1, cloud_2, cloud_3

; One sheet from horizon to horizon: a fine one close by, and a coarse one behind it. Changes everything.
draw_sheet:
        ldp  p4, [cloud_height]
        ldp  p0, [camera + CAMERA_Y]
        movp p1, p4
        addf p1, #SHEET_DEEP / 2
        ldp  p2, [cloud_base]
        cmpf p2, #150
        jges @middle
        addf p1, #SHEET_DEEP / 2      ; fog lies on the ground, and one does not see it from below
@middle:
        cmpf p0, p1
        movf p5, #12                  ; the coarse one is farther away
        jlts @under
        addf p4, #SHEET_DEEP
        movf p5, #-12
        jmp  @below
@under: ldp  p0, [cloud_base]
        cmpf p0, #150
        jges @below
        ret
@below: stp  [sheet_apart], p5
        movp p6, #$0003FFFF           ; 2.4 km
        call @one
        ldp  p5, [sheet_apart]
        addf p4, p5
        movp p6, #$003FFFFF           ; 39 km, so it ends farther away than one can see
; In: p4 = how high, p6 = the steps of one texture less 1.
@one:   call new_place
        stp  [p5 + PLACE_Y], p4
        movp p2, p6
        addp p2, #1
        shrp p2, #1
        ldp  p0, [lon]
        ldp  p1, [lat]
        and  r0, r12
        and  r1, r13
        and  r2, r12
        and  r3, r13
        subp p0, p2
        subp p1, p2
        itof p0, p0
        itof p1, p1
        negf p0
        negf p1
        ldp  p3, [east_meters]
        mulf p0, p3
        stp  [p5 + PLACE_X], p0
        mulf p1, #STEP_METERS
        stp  [p5 + PLACE_Z], p1
        itof p2, p2
        mulf p2, #2 * 7               ; it has 7 textures from one side to the other
        mulf p3, p2
        stp  [p5 + PLACE_SCALE_X], p3
        mulf p2, #STEP_METERS
        stp  [p5 + PLACE_SCALE_Z], p2
        movp p0, #sheet
        jmp  add_mesh
        .var sheet_apart, 4

; ---- Rain on the screen ----

DROPS = 40
drop_sign:
        sign RAIN_AT, 0, 0, 3, 14, MODE_DIRECT | SPRITE_LAYER1 | BLEND_MIX
        .var drops_shown, 2
        .var rain_heard, 4            ; from 0 to DROPS
        .var drop_dice, 2

; Its drops are never in the same place twice. They go right to the screen. Changes everything.
draw_rain:
        ldp  p0, [rain]
        mulf p0, #DROPS
        ldp  p1, [gray]               ; and there is none over the clouds
        cmpf p1, #0.5
        jges @under
        movf p0, #0
@under: stp  [rain_heard], p0
        ftoi p0, p0
        ldw  r8, [drops_shown]
        stw  [drops_shown], r0
        mov  r9, r0
        or   r0, r8
        jne  @some
        ret
@some:  movp p7, #SPRITES + SIGNS * SPRITE_SIZE
        mov  r8, #0
@next:  cmp  r8, r9
        jltu @drop
        mov  r0, #0
        stw  [p7 + SPRITE_MODE], r0
        jmp  @on
@drop:  copy_bytes drop_sign, drop_now, SPRITE_SIZE
        ldw  r0, [drop_dice]
        mov  r1, #25173
        mul  p1, r0, r1
        add  r2, #13849
        stw  [drop_dice], r2
        mov  r0, r2
        shr  r0, #7
        mov  r1, #SCREEN_WIDTH
        ext  p2, r0
        mod  r4, p2, r1
        stw  [drop_now + SPRITE_X], r4
        mov  r4, r2
        xor  r4, r8
        and  r4, #255
        sub  r4, #14
        ; The panel has a hole, and it does not rain in there.
        ldw  r5, [panel_shown]
        test r5, r5
        jeq  @high
        cmp  r4, #PANEL_TOP - 14
        jles @high
        sub  r4, #PANEL_TOP
@high:
        stw  [drop_now + SPRITE_Y], r4
        mov  r4, #110
        stw  [drop_now + SPRITE_ALPHA], r4
        movp p6, #drop_now
@word:  ldp  p0, [p6]
        stp  [p7], p0
        addp p6, #4
        addp p7, #4
        cmpp p6, #drop_now + SPRITE_SIZE
        jne  @word
        subp p7, #SPRITE_SIZE
@on:    addp p7, #SPRITE_SIZE
        add  r8, #1
        cmp  r8, #DROPS
        jne  @next
        ret
        .var drop_now, SPRITE_SIZE
