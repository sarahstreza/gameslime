; What programs need to know about Ooze: its calls, and the records and numbers that they use.
; docs/station/OOZE.md says what each call does.
;
; Every call has an address of its own at the start of work RAM. Arguments and results are in registers,
; as in any routine: r0 to r7 change, and r8 to r15 stay. Results are in p0. Below 0 they are an error.

        .include "disk.asm"

OOZE = $1000000

ooze_exit        = OOZE
ooze_run         = OOZE + 8
ooze_wait        = OOZE + 16
ooze_kill        = OOZE + 24
ooze_sleep       = OOZE + 32
ooze_time        = OOZE + 40
ooze_processes   = OOZE + 48
ooze_allocate    = OOZE + 56
ooze_free        = OOZE + 64
ooze_open        = OOZE + 72
ooze_close       = OOZE + 80
ooze_read        = OOZE + 88
ooze_write       = OOZE + 96
ooze_seek        = OOZE + 104
ooze_next        = OOZE + 112
ooze_status      = OOZE + 120
ooze_make_folder = OOZE + 128
ooze_remove      = OOZE + 136
ooze_rename      = OOZE + 144
ooze_mark        = OOZE + 152
ooze_set_folder  = OOZE + 160
ooze_get_folder  = OOZE + 168
ooze_disk        = OOZE + 176
ooze_pipe        = OOZE + 184
ooze_terminal    = OOZE + 192
ooze_foreground  = OOZE + 200
ooze_error_text  = OOZE + 208
ooze_exchange    = OOZE + 216
ooze_format      = OOZE + 224
ooze_channel     = OOZE + 232
ooze_send        = OOZE + 240
ooze_receive     = OOZE + 248
ooze_network     = OOZE + 256

; ---- Streams

INPUT     = 0                           ; the three that a program starts with
OUTPUT    = 1
ERRORS    = 2
NO_STREAM = $FFFF

OPEN_READ    = 0
OPEN_REPLACE = 1                        ; a new file, or one that loses what it had
OPEN_APPEND  = 2                        ; a new file, or go on at the end
OPEN_CHANGE  = 3                        ; read and write a file that is there

PATH_SIZE = 256                         ; the longest path, with the 0 at its end

; ---- Records

RUN_PATH      = 0                       ; address of the program's path
RUN_ARGUMENTS = 4                       ; address of its arguments, one after another, each ending in 0
RUN_COUNT     = 8                       ; how many
RUN_JOB       = 10                      ; the job that it belongs to, 0 for the caller's, or NEW_JOB
RUN_INPUT     = 12                      ; streams of the caller, or NO_STREAM
RUN_OUTPUT    = 14
RUN_ERRORS    = 16
RUN_SIZE      = 18
NEW_JOB       = $FFFF

PROCESS_NUMBER = 0
PROCESS_PARENT = 2
PROCESS_JOB    = 4
PROCESS_STATE  = 6
PROCESS_TIME   = 8                      ; hundredths of a second that it had the CPU
PROCESS_MEMORY = 12                     ; bytes
PROCESS_NAME   = 16                     ; 32 bytes, ending in 0
PROCESS_SIZE   = 48

STATE_READY   = 1
STATE_WAITING = 2
STATE_ENDED   = 3                       ; its parent has not asked for its result yet

DISK_CLUSTERS = 0
DISK_FREE     = 4                       ; clusters
DISK_CHANGES  = 8                       ; 1 if it can be written
DISK_NAME     = 10                      ; 32 bytes, ending in 0
DISK_SIZE     = 42

; ---- Terminal

TERMINAL_LINES = 0                      ; reading gives whole lines, which a person can change until Enter
TERMINAL_KEYS  = 1                      ; reading gives each key at once, and shows nothing

TERMINAL_COLUMNS = SCREEN_WIDTH / 8
TERMINAL_ROWS    = SCREEN_HEIGHT / 16 - 1

; ---- Results and errors

RESULT_STOPPED = 255                    ; of a program that did not end by itself

NOT_FOUND      = -1
IS_A_FOLDER    = -2
NOT_A_FOLDER   = -3
EXISTS         = -4
NOT_EMPTY      = -5
DISK_FULL      = -6
READ_ONLY      = -7
IN_USE         = -8
NOT_A_PROGRAM  = -9
NO_MEMORY      = -10
TOO_MANY       = -11                    ; streams or processes
NO_SUCH_STREAM = -12
NO_SUCH_PROCESS = -13
BAD_NAME       = -14
BAD_ARGUMENT   = -15
OTHER_DISK     = -16
UNKNOWN_CALL   = -17
