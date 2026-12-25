//! Computers and consoles that are connected with each other.

use slime_consoles::{COMPUTERS, Cable, Console};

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

/// A game for Game Slime 2 that sends its number to all others, and logs whose number has come.
const LINKED: &str = r#"
        .console 2
        .title "Linked"
        .id    "linked"
        .reset start
        .link
        .var number, 2
start:  movp p0, #number
        stp  [LINK_ADDRESS], p0
@alone: ldw  r0, [LINK_PRESENT]
        cmp  r0, #7
        jne  @alone
        ldw  r0, [LINK_NUMBER]
        add  r0, #'0'
        stw  [number], r0
        mov  r0, #TO_ALL
        stw  [LINK_TO], r0
        mov  r0, #2
        stw  [LINK_SEND], r0
@next:  ldw  r0, [LINK_WAITING]
        test r0, r0
        jeq  @next
        mov  r0, #1
        stw  [LINK_RECEIVE], r0
        ldw  r0, [number]
        stw  [LOG], r0
        jmp  @next
"#;

#[test]
fn a_game_is_linked_on_its_own_console_and_on_a_computer() {
    let game = program(LINKED);
    let console = Console::start(game.clone()).unwrap();
    let mut all = [console, Console::computer(Some(game.clone())), Console::computer(Some(game))];
    assert_eq!(all.each_ref().map(Console::network_name), [Some("linked"), Some(COMPUTERS), Some(COMPUTERS)]);
    let mut cable = Cable::new(2);
    for _ in 0..300 {
        all.iter_mut().for_each(|console| console.run_frame().unwrap());
        // The computers are on their own network until their games start.
        cable.pass(&mut all.each_mut().map(|console| {
            let is_linked = console.network_name() == Some("linked");
            console.network().filter(|_| is_linked)
        }));
    }
    assert_eq!(all.each_ref().map(Console::log), [b"12", b"02", b"01"]);
    assert_eq!(all.each_ref().map(Console::network_name), [Some("linked"); 3]);
}

#[test]
fn a_game_without_the_link_port_is_not_on_the_network() {
    for console in ["", ".console 2\n"] {
        let game = program(&format!("{console}.title \"B\"\n.id \"b\"\n.reset start\nstart: jmp start\n"));
        let mut alone = Console::start(game.clone()).unwrap();
        assert!(alone.network().is_none() && alone.network_name().is_none());
        let mut computer = Console::computer(Some(game));
        assert!(computer.network().is_some());
        (0..300).for_each(|_| computer.run_frame().unwrap());
        assert!(computer.network().is_none() && computer.network_name().is_none());
        computer.reset();
        assert!(computer.network().is_some());
    }
}
