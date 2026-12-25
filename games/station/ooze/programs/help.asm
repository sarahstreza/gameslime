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

text:   .byte 27, "[1mFiles", 27, "[m                               ", 27, "[1mText", 27, "[m\n"
        .byte "  ls [-l] [FOLDERS]   list them       edit FILE         change it or start it\n"
        .byte "  cd [FOLDER]         go there        cat [FILES]       show all of it\n"
        .byte "  cp [-r] FILES TO    copy            more [FILES]      show a page at a time\n"
        .byte "  mv FILES TO         move or rename  head [-N] [FILES] show the first lines\n"
        .byte "  rm [-r] FILES       remove          grep TEXT [FILES] find lines with a text\n"
        .byte "  mkdir FOLDERS       make            sort [-r] [FILES] put lines in order\n"
        .byte "  df                  list the disks  wc [FILES]        count lines and words\n"
        .byte "  format PORT NAME    empty a disk    echo WORDS        write the words\n"
        .byte "\n", 27, "[1mThe computer", 27, "[m\n"
        .byte "  ps                  list what runs  date              show the time\n"
        .byte "  kill NUMBERS        end programs    sleep SECONDS     wait\n"
        .byte "  clear               empty the screen  board           open a bulletin board\n"
        .byte "                                        visit [N]       read one, here or elsewhere\n"
        .byte "\n", 27, "[1mBetween them", 27, "[m\n"
        .byte "  A | B               B reads what A writes\n"
        .byte "  A > FILE            write to a file, or with >> at its end\n"
        .byte "  A < FILE            read from a file\n"
        .byte "  A & B               do not wait until A ends\n"
        .byte "  A ; B               B comes after A\n"
        .byte "  * and ?             any letters, and any one letter, in names of files\n"
        .byte "\nControl and C end a program, and Control and D what it reads. Up and down bring\n"
        .byte "back what was typed.\n", 0
