//! Computers that are connected with each other.

use slime_consoles::{Cable, Console};

/// A program that sends its number to machine 0, or if it is that, a 9 to all the others. It logs two digits
/// for each message: who sent it, and the byte in it.
const PROGRAM: &str = r#"
        .console 3
        .title "Test"
        .id    "test"
        .reset start
        .vblank none
        .var letter, 2
start:  ldw  r0, [DEVICE3 + NETWORK_PRESENT]
        test r0, r0
        jeq  start
        ldw  r8, [DEVICE3 + NETWORK_NUMBER]
        mov  r9, #0                     ; whether it has sent
@frame: vsync
        test r9, r9
        jne  @look
        mov  r9, #1
        mov  r0, r8
        movp p1, #0
        test r0, r0
        jne  @send
        mov  r0, #9
        movp p1, #TO_ALL
@send:  stw  [letter], r0
        stp  [DEVICE3 + NETWORK_TO], p1
        mov  r0, #1
        stw  [DEVICE3_COUNT], r0
        mov  r0, #SEND_MESSAGE
        call @do
@look:  ldw  r0, [DEVICE3 + NETWORK_WAITING]
        test r0, r0
        jeq  @frame
        ldw  r1, [DEVICE3 + NETWORK_FROM]
        add  r1, #'0'
        stw  [LOG], r1
        mov  r0, #RECEIVE_MESSAGE
        call @do
        ldw  r1, [letter]
        add  r1, #'0'
        stw  [LOG], r1
        mov  r1, #' '
        stw  [LOG], r1
        jmp  @look
@do:    movp p1, #letter
        stp  [DEVICE3_ADDRESS], p1
        stw  [DEVICE3_COMMAND], r0
@busy:  ldw  r0, [DEVICE3_BUSY]
        test r0, r0
        jne  @busy
        ret
none:   reti
"#;

fn program(source: &str) -> Vec<u8> {
    slime_asm::assemble("test.asm", &|_| Ok(source.as_bytes().to_vec())).unwrap_or_else(|e| panic!("{}", e[0])).rom
}

/// Run three of them. Returns what they have logged, and in which frame machine 1 got its message.
fn run(delay: usize) -> ([String; 3], u32) {
    let computer = || Console::start(program(PROGRAM)).unwrap();
    let mut all = [computer(), computer(), computer()];
    let mut cable = Cable::new(delay);
    let mut arrived = None;
    for frame in 0..300 {
        for console in &mut all {
            console.run_frame().unwrap();
        }
        cable.pass(&mut all.each_mut().map(Console::network));
        if !all[1].log().is_empty() {
            arrived.get_or_insert(frame);
        }
    }
    (all.each_ref().map(|console| String::from_utf8(console.log().to_vec()).unwrap()), arrived.unwrap())
}

#[test]
fn a_cable_carries_messages_to_those_they_are_for() {
    let (logs, arrived) = run(1);
    // Machine 2 does not get what machine 1 sends to machine 0.
    assert_eq!(logs, ["11 22 ", "09 ", "09 "]);
    assert_eq!(run(6), (logs, arrived + 5));
}

#[test]
fn a_computer_that_plays_an_older_game_is_not_on_the_network() {
    let game = program(".title \"B\"\n.id \"b\"\n.reset start\nstart: jmp start\n");
    let mut computer = Console::computer(Some(game));
    assert!(computer.network().is_some());
    (0..300).for_each(|_| computer.run_frame().unwrap());
    assert!(computer.network().is_none());
    computer.reset();
    assert!(computer.network().is_some());
}
