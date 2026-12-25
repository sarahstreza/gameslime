; What `board` and `visit` send each other. One asks, and the other answers with one or more pieces.

BOARD_CHANNEL = 100                     ; where a board listens
MOST_TEXT     = 252                     ; bytes in a message of Ooze
PAGE_ROWS     = 24                      ; rows of a page that are seen at once

ASK_WHAT    = 0                         ; a byte: ASK_PAGE or ASK_WRITE
ASK_NUMBER  = 1                         ; a byte that comes back with the answer
ASK_PAGE_AT = 2                         ; page, 100 to 999
ASK_PART    = 4                         ; part of it, from 0, or LAST_PART
ASK_WAY     = 6                         ; WAY_THIS, or the next page there is in one direction
ASK_SIZE    = 8
ASK_TEXT    = 8                         ; what to write on the page
MOST_WORDS  = MOST_TEXT - ASK_TEXT

ASK_PAGE  = 1
ASK_WRITE = 2
LAST_PART = $FFFF
WAY_THIS  = 0
WAY_NEXT  = 1
WAY_BACK  = 2

ANSWER_WHAT   = 0                       ; as they were asked
ANSWER_NUMBER = 1
ANSWER_RESULT = 2                       ; one of those below
ANSWER_PAGE   = 4                       ; the page that it is, and the part of it
ANSWER_PART   = 6
ANSWER_PARTS  = 8                       ; how many it has
ANSWER_GUESTS = 10                      ; 1 if visitors can write on it
ANSWER_PIECE  = 12                      ; which piece of the text this is, from 0
ANSWER_PIECES = 14
ANSWER_TEXT   = 16
PIECE_SIZE    = MOST_TEXT - ANSWER_TEXT
MOST_PIECES   = 32

ALL_WELL    = 0
NO_PAGE     = 1
NOT_FOR_YOU = 2                         ; visitors cannot write there
PAGE_FULL   = 3
NOT_NOW     = 4                         ; the disk did not let it
