; The network: channels, on which programs of different computers send each other messages.
;
; A message of the adapter starts with the number of the channel that it is for and of the one that it is
; from. The rest is what the program sent. The handler of
; the devices' interrupt takes each one from the adapter and puts it in the queue of its channel, so that
; programs on several channels do not see each other's.

LETTER_CHANNEL = 0                      ; in a message
LETTER_REPLY   = 2                      ; the sender's channel
LETTER_DATA    = 4
LETTER_SIZE    = 256
CHANNEL_MOST   = LETTER_SIZE - LETTER_DATA

Q_FIRST   = 0                           ; the queue of a channel: messages ever taken, and put in
Q_LAST    = 2
Q_LETTERS = 4
QUEUED    = 64                          ; a power of 2
QUEUE_SIZE = Q_LETTERS + QUEUED * I_SIZE
FIRST_FREE = $8000                      ; the first channel to try for a program that wants any

I_FROM = 0                              ; what is in a queue
I_REPLY = 2
I_BYTES = 4
I_DATA = 6
I_SIZE = I_DATA + CHANNEL_MOST

        .var adapter, 4                 ; the registers of its port, or 0 for none
        .var adapter_does, 2            ; the command that it carries out, or 0
        .var arriving, LETTER_SIZE
        .var arriving_bytes, 2
        .var arriving_from, 2
        .var leaving, LETTER_SIZE
        .var leaving_bytes, 2           ; 0 if there is room for another
        .var leaving_to, 4
        .var queue_copy, COPY_RECORD_SIZE

; Find the adapter.
start_network:
        mov  r0, #1
        stw  [queue_copy + COPY_ROWS], r0
        movp p1, #DEVICE1
@next:  ldw  r0, [p1 + DEVICE_TYPE]
        cmp  r0, #TYPE_NETWORK
        jeq  @found
        addp p1, #DEVICE_SIZE
        cmpp p1, #DEVICE1 + PORTS * DEVICE_SIZE
        jne  @next
        ret
@found: stp  [adapter], p1
        ret

; Which machine this is, 0 without a network.
; Out: r0 = its number, r2 = which ones are there. Changes p3.
network_members:
        mov  r0, #0
        mov  r2, #0
        ldp  p3, [adapter]
        cmpp p3, #0
        jeq  @done
        ldw  r0, [p3 + NETWORK_NUMBER]
        ldw  r2, [p3 + NETWORK_PRESENT]
@done:  ret

; Give the adapter its next command, after dealing with what the last one did. The handler of the devices
; does this, and so does whoever has something to send.
; In: interrupts are off.
drive_adapter:
        ldp  p3, [adapter]
        cmpp p3, #0
        jeq  @done
        ldw  r0, [p3 + DEVICE_BUSY]
        test r0, r0
        jne  @done
        ldw  r0, [adapter_does]
        mov  r1, #0
        stw  [adapter_does], r1
        cmp  r0, #RECEIVE_MESSAGE
        jeq  @arrived
        cmp  r0, #SEND_MESSAGE
        jne  @choose
        stw  [leaving_bytes], r1
        mov  r0, #WAIT_PIPE
        movp p1, #leaving
        call wake
        jmp  @choose
@arrived:
        movp p0, #arriving
        ldw  r2, [arriving_bytes]
        ldw  r3, [arriving_from]
        call deliver
@choose:
        ldp  p3, [adapter]
        ldw  r0, [leaving_bytes]
        test r0, r0
        jeq  @receive
        ldp  p1, [leaving_to]
        stp  [p3 + NETWORK_TO], p1
        stw  [p3 + DEVICE_COUNT], r0
        movp p1, #leaving
        mov  r0, #SEND_MESSAGE
        jmp  @start
@receive:
        ldw  r0, [p3 + NETWORK_WAITING]
        test r0, r0
        jeq  @done
        stw  [arriving_bytes], r0
        ldw  r0, [p3 + NETWORK_FROM]
        stw  [arriving_from], r0
        movp p1, #arriving
        mov  r0, #RECEIVE_MESSAGE
@start: stp  [p3 + DEVICE_ADDRESS], p1
        stw  [adapter_does], r0
        stw  [p3 + DEVICE_COMMAND], r0
@done:  ret

; Put a message in the queue of its channel. If nobody has that channel, or its queue is full, it is lost.
; In: interrupts are off, p0 = message, r2 = its bytes with both channels, r3 = who sent it.
deliver:
        pushp p4
        pushp p5
        pushp p6
        movp p4, p0
        mov  r12, r2
        mov  r13, r3
        sub  r12, #LETTER_DATA
        jles @done
        ldw  r0, [p4 + LETTER_CHANNEL]
        call find_channel
        jne  @done
        ldp  p5, [p1 + S_QUEUE]
        ldw  r0, [p5 + Q_LAST]
        ldw  r4, [p5 + Q_FIRST]
        mov  r5, r0
        sub  r5, r4
        cmp  r5, #QUEUED
        jeq  @done
        mov  r4, r0
        add  r4, #1
        stw  [p5 + Q_LAST], r4
        call queue_place
        stw  [p0 + I_FROM], r13
        stw  [p0 + I_BYTES], r12
        ldw  r4, [p4 + LETTER_REPLY]
        stw  [p0 + I_REPLY], r4
        addp p0, #I_DATA                ; `copying` may belong to what was interrupted
        stp  [queue_copy + COPY_TO], p0
        addp p4, #LETTER_DATA
        stp  [queue_copy + COPY_FROM], p4
        ext  p0, r12
        stp  [queue_copy + COPY_COUNT], p0
        movp p0, #queue_copy
        stp  [COPY], p0
        mov  r0, #WAIT_PIPE
        call wake
@done:  popp p6
        popp p5
        popp p4
        ret

; In: p5 = queue, r0 = which message, counted from the first ever. Out: p0 = its place. Changes p2 alone.
queue_place:
        pushp p2
        and  r0, #QUEUED - 1
        mov  r4, #I_SIZE
        mul  p0, r0, r4
        popp p2
        addp p0, p5
        addp p0, #Q_LETTERS
        ret

; In: r0 = number of a channel. Out: p1 = its stream, and Z is set, or it is clear if nobody has it.
; Changes r4.
find_channel:
        movp p1, #streams
@next:  ldw  r4, [p1 + S_KIND]
        cmp  r4, #A_CHANNEL
        jne  @other
        ldw  r4, [p1 + S_CHANNEL]
        cmp  r4, r0
        jeq  @done
@other: addp p1, #S_SIZE
        cmpp p1, #streams + STREAMS * S_SIZE
        jne  @next
        cmpp p1, #0
@done:  ret

; ---- Calls

; In: r0 = channel, or 0 for any that is free. Out: p0 = number of a stream, or an error.
do_channel:
        pushp p4
        pushp p5
        push r12
        test r0, r0
        jne  @this
        mov  r0, #FIRST_FREE
@next:  call find_channel
        jne  @free
        add  r0, #1
        jmp  @next
@this:  call find_channel
        jeq  @taken
@free:  mov  r12, r0
        movp p0, #QUEUE_SIZE
        mov  r2, #KERNEL
        call allocate
        cmpp p0, #0
        jeq  @memory
        movp p4, p0
        call new_stream
        movp p5, p0
        cmpp p0, #0
        jlts @none
        stp  [p5 + S_QUEUE], p4
        stw  [p5 + S_CHANNEL], r12
        call number_stream
        cmpp p0, #0
        jlts @none
        mov  r4, #A_CHANNEL             ; from now on it gets messages
        stw  [p5 + S_KIND], r4
        jmp  @done
@none:  movp p5, p0
        movp p0, p4
        mov  r2, #KERNEL
        call free
        movp p0, p5
        jmp  @done
@taken: movp p0, #IN_USE
        jmp  @done
@memory:
        movp p0, #NO_MEMORY
@done:  pop  r12
        popp p5
        popp p4
        ret

; In: p0 = stream.
close_channel:
        ldp  p1, [p0 + S_QUEUE]
        mov  r4, #0                     ; first, so that no more messages come
        stw  [p0 + S_KIND], r4
        movp p0, p1
        mov  r2, #KERNEL
        jmp  free

; In: r0 = number of a stream. Out: p0 = the stream and Z is set, or p0 = an error. p1 and p2 stay.
channel_of:
        pushp p1
        call stream_of
        popp p1
        jlts @no
        ldw  r6, [p0 + S_KIND]
        cmp  r6, #A_CHANNEL
        jeq  @no
        movp p0, #NO_SUCH_STREAM
        cmpp p0, #0
@no:    ret

; Send a message to whoever has a channel on another machine, or on this one. It waits only for the one
; before it.
; In: r0 = stream, r1 = machine or TO_ALL, p1 = from where, p2 = bytes, r6 = channel.
; Out: p0 = as many, or an error.
do_send:
        pushp p4
        pushp p5
        push r12
        push r13
        mov  r12, r1
        mov  r13, r6
        call channel_of
        jne  @done
        movp p4, p0
        cmpp p2, #0
        jeq  @wrong
        cmpp p2, #CHANNEL_MOST
        jgtu @wrong
        cmp  r12, #TO_ALL
        jeq  @known
        cmp  r12, #4
        jgeu @wrong
@known: call check_memory
        jne  @wrong
        movp p5, p2
@again: di
        ldw  r0, [leaving_bytes]
        test r0, r0
        jeq  @room
        pushp p1
        mov  r0, #WAIT_PIPE
        movp p1, #leaving
        call block
        popp p1
        jmp  @again
@room:  ei                              ; nobody else sends as long as this one is in the kernel
        movp p0, p1
        movp p1, #leaving + LETTER_DATA
        movp p2, p5
        call copy_memory
        ldw  r0, [p4 + S_CHANNEL]
        stw  [leaving + LETTER_REPLY], r0
        stw  [leaving + LETTER_CHANNEL], r13
        call network_members
        cmp  r12, r0
        jne  @others
        movp p0, #leaving               ; to itself: it is there at once
        mov  r3, r12
        mov  r2, r10
        add  r2, #LETTER_DATA
        di
        call deliver
        ei
        jmp  @sent
@others:
        ldp  p3, [adapter]
        cmpp p3, #0
        jeq  @sent
        ext  p0, r12
        stp  [leaving_to], p0
        di
        mov  r0, r10
        add  r0, #LETTER_DATA
        stw  [leaving_bytes], r0
        call drive_adapter
        ei
@sent:  movp p0, p5
        jmp  @done
@wrong: movp p0, #BAD_ARGUMENT
@done:  pop  r13
        pop  r12
        popp p5
        popp p4
        ret

; Take the first message that has come on a channel.
; In: r0 = stream, r1 = 1 to only look whether there is one, or 0 to wait for it, p1 = room for 252 bytes.
; Out: p0 = its bytes, or 0 if there is none, r2 = the machine that sent it, r3 = its channel, or p0 = an
; error.
do_receive:
        pushp p4
        pushp p5
        pushp p6
        pushp p7
        mov  r14, r1
        call channel_of
        jne  @done
        movp p4, p0
        movp p2, #CHANNEL_MOST
        call check_memory
        jne  @wrong
        movp p6, p1
        ldp  p5, [p4 + S_QUEUE]
@again: di
        ldw  r0, [p5 + Q_FIRST]
        ldw  r1, [p5 + Q_LAST]
        cmp  r0, r1
        jne  @there
        test r14, r14
        jne  @none
        mov  r0, #WAIT_PIPE
        movp p1, p4
        call block
        jmp  @again
@there: ei
        call queue_place
        ldw  r14, [p0 + I_FROM]
        ldw  r15, [p0 + I_REPLY]
        ldw  r2, [p0 + I_BYTES]
        ext  p2, r2
        addp p0, #I_DATA
        movp p1, p6
        movp p6, p2
        call copy_memory
        ldw  r0, [p5 + Q_FIRST]         ; only now can another one come to its place
        add  r0, #1
        stw  [p5 + Q_FIRST], r0
        movp p0, p6
        movp p1, p7
        jmp  @done
@none:  ei
        movp p0, #0
        jmp  @done
@wrong: movp p0, #BAD_ARGUMENT
@done:  popp p7
        popp p6
        popp p5
        popp p4
        ret

; Out: p0 = which machines are there, as bits, r2 = the number of this one.
do_network:
        call network_members
        mov  r4, r0
        ext  p0, r2
        mov  r2, r4
        ret
