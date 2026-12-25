; For programs that have the computer to themselves: `read_key` in keys.asm waits a frame at a time.

wait_for_key:
        vsync
        ret
