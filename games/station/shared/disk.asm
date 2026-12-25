; How a disk with files is laid out: the numbers in docs/station/DISK.md.

CLUSTER_SIZE   = 4096
CLUSTER_BLOCKS = CLUSTER_SIZE / BLOCK_SIZE
LAST_CLUSTER   = $FFFFFFFF
DISK_FORMAT    = 1

HEADER_FORMAT   = 8
HEADER_CLUSTERS = 12
HEADER_ROOT     = 16
HEADER_NAME     = 20
HEADER_NOTED    = 52                    ; changes to make: how many, and then CHANGE records

CHANGE_CLUSTER = 0                      ; where an entry goes
CHANGE_AT      = 4
CHANGE_ENTRY   = 8                      ; and the entry
CHANGE_SIZE    = 8 + 128
MOST_CHANGES   = 3

ENTRY_KIND    = 0
ENTRY_PROGRAM = 2
ENTRY_CLUSTER = 4
ENTRY_BYTES   = 8
ENTRY_DATE    = 12
ENTRY_NAME    = 16
ENTRY_SIZE    = 128
NAME_SIZE     = ENTRY_SIZE - ENTRY_NAME   ; with the 0 at its end
IS_FILE   = 1
IS_FOLDER = 2
