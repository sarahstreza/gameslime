; help: says what can be typed.
        .console 3
        .title "help"
        .id    "help"
        .system "ooze"
        .reset start

        .include "../../shared/tool.asm"

start:  movp p0, #text
        call print
        jmp  succeed

text:   .byte 27, "[1mPrograms", 27, "[m\n"
        .byte "  ls [-l] [FOLDERS]   list what is in folders, with -l also sizes and dates\n"
        .byte "  cat [FILES]         show files\n"
        .byte "  echo WORDS          show the words\n"
        .byte "  count [NUMBER]      count, a number each second\n"
        .byte "  sleep SECONDS       do nothing for so long\n"
        .byte "  ps                  list what is running\n"
        .byte "  kill NUMBERS        end what is running, by its number\n"
        .byte "  cd [FOLDER]         go to a folder\n"
        .byte "  df                  list the disks\n"
        .byte "  format PORT NAME    empty a disk, and give it a name\n"
        .byte "\n", 27, "[1mBetween them", 27, "[m\n"
        .byte "  A | B               B reads what A writes\n"
        .byte "  A > FILE            write to a file, or with >> at its end\n"
        .byte "  A < FILE            read from a file\n"
        .byte "  A & B               do not wait until A ends\n"
        .byte "  A ; B               B comes after A\n"
        .byte "\nControl and C end a program, and Control and D what it reads. Up and down bring\n"
        .byte "back what was typed.\n", 0
