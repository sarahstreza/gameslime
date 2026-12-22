; White letters with a dark shadow, one tile each. A tile number can then be an ASCII code:
;
;       copy_tiles digits, to=tile('0')
;       copy_tiles letters, to=tile('A')
;       copy_tiles exclamation, to=tile('!')
;
; Uses palette entries 15 and 16 as they are at reset.

        .asset digits, tiles
        .art ".=0 w=15 s=16"
        "..www......ww....wwww....wwww....ww.ww...wwwww....www....wwwww....www.....www..."
        ".wwsww....wwws....ssww....ssww...wwswws..wwssss..wwsss....sswws..wwsww...wwsww.."
        ".wwswws....wws......wws.....wws..wwswws..wwww....wwww.......wws..wwswws..wwswws."
        ".wwswws....wws....wwwss...wwwss..wwwwws...ssww...wwsww.....wwss...wwwss...wwwws."
        ".wwswws....wws...wwsss.....sww....sswws.....wws..wwswws....wws...wwsww.....swws."
        ".wwswws....wws...wws........wws.....wws..ww.wws..wwswws...wwss...wwswws.....wws."
        "..wwwss...wwww...wwwww...wwwwss.....wws...wwwss...wwwss...wws.....wwwss...wwwss."
        "...sss.....ssss...sssss...ssss.......ss....sss.....sss.....ss......sss.....sss.."
        .endasset

        .asset letters, tiles
        .art ".=0 w=15 s=16"
        "..www....wwww.....wwww...wwww....wwwww...wwwww....wwww...ww.ww....wwww......ww...ww.ww...ww......w...w.."
        ".wwsww...wwsww...wwssss..wwsww...wwssss..wwssss..wwssss..wwswws....wwss.....wws..wwswws..wws.....ww.wws."
        ".wwswws..wwswws..wws.....wwswws..wws.....wws.....wws.....wwswws....wws......wws..wwwwss..wws.....wwwwws."
        ".wwwwws..wwwwss..wws.....wwswws..wwww....wwww....wwsww...wwwwws....wws......wws..wwwss...wws.....wwwwws."
        ".wwswws..wwsww...wws.....wwswws..wwsss...wwsss...wwswws..wwswws....wws......wws..wwww....wws.....wwswws."
        ".wwswws..wwswws..wws.....wwswws..wws.....wws.....wwswws..wwswws....wws...ww.wws..wwsww...wws.....wwswws."
        ".wwswws..wwwwss...wwww...wwwwss..wwwww...wws......wwwws..wwswws...wwww....wwwss..wwswws..wwwww...wwswws."
        "..ss.ss...ssss.....ssss...ssss....sssss...ss.......ssss...ss.ss....ssss....sss....ss.ss...sssss...ss.ss."
        .art ".=0 w=15 s=16"
        ".w..ww....www....wwww.....www....wwww.....wwww...wwwww...ww.ww...ww.ww...ww.ww...ww.ww...ww.ww...wwwww.."
        ".ww.wws..wwsww...wwsww...wwsww...wwsww...wwssss...swwss..wwswws..wwswws..wwswws..wwswws..wwswws...sswws."
        ".wwwwws..wwswws..wwswws..wwswws..wwswws..wws.......wws...wwswws..wwswws..wwswws...wwwss..wwswws....wwss."
        ".wwwwws..wwswws..wwwwss..wwswws..wwwwss...www......wws...wwswws..wwswws..wwwwws....wss....wwwss...wwss.."
        ".wwwwws..wwswws..wwsss...wwswws..wwwws.....sww.....wws...wwswws..wwswws..wwwwws...www......wws...wwss..."
        ".wwswws..wwswws..wws.....wwwwss..wwsww......wws....wws...wwswws...wwwss..wwswws..wwsww.....wws...wws...."
        ".wws.ws...wwwss..wws......wwww...wwswws..wwwwss....wws....wwwss....wss...wss.ws..wwswws....wws...wwwww.."
        "..ss..s....sss....ss.......ssss...ss.ss...ssss......ss.....sss......s.....s...s...ss.ss.....ss....sssss."
        .endasset

        .asset exclamation, tiles
        .art ".=0 w=15 s=16"
        "..ww...."
        "..wws..."
        "..wws..."
        "..wws..."
        "..wws..."
        "...ss..."
        "..ww...."
        "...ss..."
        .endasset
