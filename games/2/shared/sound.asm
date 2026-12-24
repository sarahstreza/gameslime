; Instruments, and sound effects that are heard from where they happen.
;
; An instrument is a line with its connection and four lines with its operators:
;
;       organ:  instrument 7, 0
;               operator WAVE_SINE, 0, 256, 0, 240, 5, 0, 255, 0, 60
;               operator WAVE_SINE, 0, 512, 0, 224, 5, 0, 255, 0, 60
;               no_operator
;               no_operator
;
; Effects use synth channels 8 to 11 and sample channels 4 to 7. The others are for music. A `tone`
; plays a note that slides, always on the same channel, so it cuts off the last one there. A `recorded`
; plays a `pcm` asset on the first channel that is free:
;
;       jump:   tone 8, organ, 60 * 256, $0100, 12, 90, 40
;       fall:   recorded crash_sound, 256, 160, 100
;
;       effect jump             ; play it from the middle of the screen
;       call play_sounds        ; once a frame, for the slides

        .include "notes.asm"

        .macro instrument connection, feedback
        .word \connection, \feedback
        .long 0
        .endm

        ; Times are in milliseconds.
        .macro operator wave, pulse, multiple, detune, level, attack, decay, sustain, fade, release
        .word \wave, \pulse, \multiple, \detune, \level, \attack, \decay, \sustain, \fade, \release
        .endm

        .macro no_operator
        .fill OPERATOR_SIZE
        .endm

; ---- Effects

EFFECT_CHANNEL    = 0                 ; the address of a tone's channel, or 0 if it is recorded
EFFECT_VOLUME     = 4
EFFECT_ECHO       = 6
EFFECT_INSTRUMENT = 8                 ; of a tone
EFFECT_PITCH      = 12
EFFECT_SLIDE      = 14                ; change of pitch per frame
EFFECT_LENGTH     = 16                ; frames until it is let go
EFFECT_START      = 8                 ; of a recorded one
EFFECT_COUNT      = 12
EFFECT_RATE       = 16
EFFECT_FORMAT     = 18

        .macro tone channel, instrument, pitch, slide, length, volume, echo
        .long SYNTH0 + \channel * SYNTH_SIZE
        .word \volume, \echo
        .long \instrument
        .word \pitch, \slide, \length
        .endm

        ; `speed` is 256 to play it as it was recorded.
        .macro recorded asset, speed, volume, echo
        .long 0
        .word \volume, \echo
        .long \asset, count(\asset)
        .word rate(\asset) * \speed / 256, format(\asset)
        .endm

        ; Play an effect. Changes nothing but the flags.
        .macro effect name
        pushp p0
        push r2
        movp p0, #\name
        mov  r2, #SCREEN_WIDTH / 2
        call play_effect
        pop  r2
        popp p0
        .endm

FIRST_TONE    = 8                     ; the first channel for tones
TONES         = 4
FIRST_SAMPLE  = 4                     ; and for samples
SAMPLES_LEFT  = SAMPLE_COUNT - FIRST_SAMPLE

; For each channel that plays tones:
TONE_LENGTH = 0                       ; frames left
TONE_SLIDE  = 2
TONE_PITCH  = 4
TONE_SIZE   = 8
        .var tones, TONES * TONE_SIZE

; In: p0 = the effect, r2 = where it is from the left of the screen, in pixels. Changes nothing but the
; flags.
play_effect:
        pushp p0
        pushp p1
        pushp p2
        pushp p3
        pushp p4
        ; Louder on the side where it is: from 3/8 on the far side to all of it.
        cmp  r2, #0
        jges @right
        mov  r2, #0
@right: cmp  r2, #SCREEN_WIDTH
        jles @sides
        mov  r2, #SCREEN_WIDTH
@sides: shr  r2, #1
        mov  r3, #256
        sub  r3, r2                   ; left
        add  r2, #96                  ; right
        ldw  r4, [p0 + EFFECT_VOLUME]
        mulq r8, r4, r3
        mulq r9, r4, r2
        ldp  p1, [p0 + EFFECT_CHANNEL]
        cmpp p1, #0
        jeq  @recorded

        stp  [p1 + SYNTH_LEFT], p4
        ldw  r4, [p0 + EFFECT_ECHO]
        stw  [p1 + SYNTH_ECHO], r4
        ldp  p2, [p0 + EFFECT_INSTRUMENT]
        stp  [p1 + SYNTH_INSTRUMENT], p2
        ldw  r8, [p0 + EFFECT_PITCH]
        stw  [p1 + SYNTH_PITCH], r8
        mov  r4, #1
        stw  [p1 + SYNTH_GATE], r4
        ; Where its slide is kept.
        movp p2, p1
        subp p2, #SYNTH0 + FIRST_TONE * SYNTH_SIZE
        shrp p2, #2
        addp p2, #tones
        ldw  r9, [p0 + EFFECT_LENGTH]
        stw  [p2 + TONE_LENGTH], r9
        ldw  r9, [p0 + EFFECT_SLIDE]
        stw  [p2 + TONE_SLIDE], r9
        stw  [p2 + TONE_PITCH], r8
        jmp  @done

@recorded:
        ; The first free channel. If there is none, the last one.
        movp p1, #SAMPLE0 + FIRST_SAMPLE * SAMPLE_SIZE
@next:  ldw  r4, [p1 + SAMPLE_PLAY]
        test r4, r4
        jeq  @free
        cmpp p1, #SAMPLE0 + (SAMPLE_COUNT - 1) * SAMPLE_SIZE
        jeq  @free
        addp p1, #SAMPLE_SIZE
        jmp  @next
@free:  stp  [p1 + SAMPLE_LEFT], p4
        ldw  r4, [p0 + EFFECT_ECHO]
        stw  [p1 + SAMPLE_ECHO], r4
        ldp  p2, [p0 + EFFECT_START]
        stp  [p1 + SAMPLE_START], p2
        ldp  p2, [p0 + EFFECT_COUNT]
        stp  [p1 + SAMPLE_LENGTH], p2
        movp p2, #LOOP_NONE
        stp  [p1 + SAMPLE_LOOP], p2
        ; Up to an eighth faster, so that no two in a row sound the same.
        ldw  r4, [p0 + EFFECT_RATE]
        ldw  r5, [FRAME]
        and  r5, #7
        mul  p4, r4, r5
        shrp p4, #6
        add  r4, r8
        stw  [p1 + SAMPLE_RATE], r4
        ldw  r4, [p0 + EFFECT_FORMAT]
        stw  [p1 + SAMPLE_FORMAT], r4
        mov  r4, #1
        stw  [p1 + SAMPLE_PLAY], r4
@done:  popp p4
        popp p3
        popp p2
        popp p1
        popp p0
        ret

; Slide the tones on, and let go of those that are over. Changes r0 to r7.
play_sounds:
        movp p2, #tones
        movp p1, #SYNTH0 + FIRST_TONE * SYNTH_SIZE
@next:  ldw  r0, [p2 + TONE_LENGTH]
        test r0, r0
        jeq  @done
        sub  r0, #1
        stw  [p2 + TONE_LENGTH], r0
        jne  @slide
        stw  [p1 + SYNTH_GATE], r0
        jmp  @done
@slide: ldw  r0, [p2 + TONE_PITCH]
        ldw  r1, [p2 + TONE_SLIDE]
        add  r0, r1
        jges @high                    ; a pitch is from 0 to $7FFF
        mov  r0, #0
        test r1, r1
        jlts @high
        mov  r0, #$7FFF
@high:  stw  [p2 + TONE_PITCH], r0
        stw  [p1 + SYNTH_PITCH], r0
@done:  addp p2, #TONE_SIZE
        addp p1, #SYNTH_SIZE
        cmpp p2, #tones + TONES * TONE_SIZE
        jne  @next
        ret
