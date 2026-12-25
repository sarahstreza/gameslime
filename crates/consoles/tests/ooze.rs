//! Ooze, the operating system of Slime Station 1: its kernel, its shell and its programs, used like a
//! person would, and by small programs that are written here.

use slime_consoles::{Cable, station};
use slime_core2::keyboard::{Action, KeyEvent};
use slime_core2::{Device, Machine, Model, Station};
use slime_disk::{Disk, START, date};
use std::path::Path;
use std::sync::OnceLock;

const GAMES: &str = concat!(env!("CARGO_MANIFEST_DIR"), "/../../games/station");
const DISK: usize = 0;
const NETWORK: usize = 2;

/// Assemble a file, or `source` as if it were a file in the folder `games/station`.
fn build(name: &str, source: Option<&str>) -> Vec<u8> {
    assemble(name, source).rom
}

fn assemble(name: &str, source: Option<&str>) -> slime_asm::Output {
    let first = Path::new(GAMES).join(name);
    let read = |path: &str| match source {
        Some(source) if Path::new(path) == first => Ok(source.as_bytes().to_vec()),
        _ => std::fs::read(path).map_err(|error| error.to_string()),
    };
    slime_asm::assemble(first.to_str().unwrap(), &read).unwrap_or_else(|errors| panic!("{name}: {}", errors[0]))
}

/// A program for Ooze, from what comes after its header.
fn tool(code: &str) -> Vec<u8> {
    let source = format!(
        ".console 3\n.title \"test\"\n.id \"test\"\n.system \"ooze\"\n.reset start\n.include \"shared/tool.asm\"\n{code}"
    );
    build("test.asm", Some(&source))
}

fn kernel() -> &'static slime_asm::Output {
    static KERNEL: OnceLock<slime_asm::Output> = OnceLock::new();
    KERNEL.get_or_init(|| assemble("ooze/kernel/kernel.asm", None))
}

/// Read a variable of 2 bytes that the kernel has.
fn variable(m: &Machine<Station>, name: &str) -> u16 {
    let (at, _, _) = kernel().map.variables.iter().find(|(_, _, other)| other == name).unwrap();
    u16::from_le_bytes([m.peek(*at).unwrap(), m.peek(at + 1).unwrap()])
}

/// The disk of a new computer, with more files.
fn disk(files: &[(&str, &[u8])]) -> Disk {
    disk_of(Device::DISK_SIZE, files)
}

/// The same, but it has only 1 MB.
fn small_disk(files: &[(&str, &[u8])]) -> Disk {
    disk_of(1 << 20, files)
}

fn disk_of(size: usize, files: &[(&str, &[u8])]) -> Disk {
    static SYSTEM: OnceLock<Vec<(String, Vec<u8>)>> = OnceLock::new();
    let system = SYSTEM.get_or_init(|| {
        let mut system = vec![
            (START.to_string(), kernel().rom.clone()),
            ("system/shell".to_string(), build("ooze/shell.asm", None)),
        ];
        for source in std::fs::read_dir(format!("{GAMES}/ooze/programs")).unwrap() {
            let source = source.unwrap().file_name().into_string().unwrap();
            if let Some(name) = source.strip_suffix(".asm") {
                system.push((format!("system/programs/{name}"), build(&format!("ooze/programs/{source}"), None)));
            }
        }
        for page in std::fs::read_dir(format!("{GAMES}/ooze/board")).unwrap() {
            let page = page.unwrap();
            let path = format!("system/board/{}", page.file_name().into_string().unwrap());
            system.push((path, std::fs::read(page.path()).unwrap()));
        }
        system
    });
    let mut disk = Disk::new(size, "Test").unwrap();
    system.iter().for_each(|(path, bytes)| disk.write(path, bytes, true, 0).unwrap());
    files.iter().for_each(|(path, bytes)| disk.write(path, bytes, true, 0).unwrap());
    disk
}

/// A computer that has started Ooze from a disk.
fn computer(disk: &Disk) -> Machine<Station> {
    let mut m = station(None);
    m.set_clock(date::parse("1995-12-25 09:30").unwrap());
    m.plug(DISK, Some(Device::disk(disk.data().to_vec())));
    run(&mut m, 220);
    until(&mut m, "/> ");
    m
}

fn run(m: &mut Machine<Station>, frames: u64) {
    m.run_frames(frames).unwrap_or_else(|report| panic!("{report}\n{}", screen(m)));
}

/// Wait until the last row that has text ends in `end`, for 20 seconds at most.
fn until(m: &mut Machine<Station>, end: &str) {
    for _ in 0..1200 {
        run(m, 1);
        if screen(m).ends_with(&format!("{}\n", end.trim_end())) {
            return;
        }
    }
    panic!("no {end:?} at the end of:\n{}", screen(m));
}

fn type_keys(m: &mut Machine<Station>, text: &str) {
    for character in text.chars() {
        KeyEvent::typing(character).into_iter().for_each(|event| m.add_key(event));
        run(m, 1);
    }
}

fn press(m: &mut Machine<Station>, key: u8, character: u16, modifiers: u8) {
    for action in [Action::Press, Action::Release] {
        m.add_key(KeyEvent { key, action, character, modifiers });
    }
    run(m, 1);
}

fn control(m: &mut Machine<Station>, letter: u8) {
    press(m, letter - b'a' + 4, u16::from(letter), 2);
}

/// Type a command, wait until it is done, and return what is on the screen after it.
fn command(m: &mut Machine<Station>, line: &str) -> String {
    type_keys(m, &format!("{line}\n"));
    until(m, "> ");
    after(m, line)
}

/// What is on the screen between the last time `line` was typed and the last prompt.
fn after(m: &Machine<Station>, line: &str) -> String {
    let screen = screen(m);
    let start = screen.rfind(&format!("> {line}\n")).unwrap_or_else(|| panic!("no {line:?} in:\n{screen}"));
    let rest = &screen[start + line.len() + 3..];
    rest.trim_end().rsplit_once('\n').map_or(String::new(), |(output, _)| format!("{output}\n"))
}

/// The text on the screen under the bar, up to the last row that has any.
fn screen(m: &Machine<Station>) -> String {
    let word = |at: u32| u32::from(m.peek(at).unwrap()) | u32::from(m.peek(at + 1).unwrap()) << 8;
    let first = u32::from(variable(m, "first_row"));
    let row = |row: u32| {
        let map = Station::VIDEO.start + 0x4000 + (first + row) % 32 * 1024;
        let letters = (0..80).map(|column| char::from_u32(word(map + column * 4) / 2 + 32).unwrap_or('?'));
        letters.collect::<String>().trim_end().to_string()
    };
    format!("{}\n", (0..29).map(row).collect::<Vec<_>>().join("\n").trim_end())
}

/// What is on the computer's disk now.
fn now(m: &Machine<Station>) -> Disk {
    Disk::open(m.device(DISK).unwrap().data().to_vec()).unwrap()
}

#[test]
fn runs_programs() {
    let mut m = computer(&disk(&[]));
    assert_eq!(command(&mut m, "echo Hello,   'big   world'"), "Hello, big   world\n");
    assert_eq!(command(&mut m, "echo; echo a;echo \"it's\" # nothing"), "\na\nit's\n");
    assert_eq!(command(&mut m, "nonsense"), "nonsense is not a program. Type help to see some.\n");
    assert_eq!(command(&mut m, "system/start"), "system/start: It is not a program for Ooze\n");
    assert_eq!(command(&mut m, "/system"), "/system: It is a folder\n");
    assert_eq!(command(&mut m, "echo 'a"), "A quote has no end.\n");
}

#[test]
fn lists_folders() {
    let mut m = computer(&disk(&[("programs/hop", b"1"), ("Notes/a b", b"four"), ("notes", &[7; 9000])]));
    assert_eq!(command(&mut m, "ls"), "Notes/\nnotes\nprograms/\nsystem/\n");
    let long = command(&mut m, "ls -l");
    assert!(
        long.contains("\n      9000  1995-01-01 00:00  notes\n            1995-01-01 00:00  programs/\n"),
        "{long}"
    );
    assert_eq!(
        command(&mut m, "ls Notes notes nothing"),
        "notes\nnothing: There is no such file or folder\nNotes:\na b\n"
    );
    command(&mut m, "cd Notes");
    assert!(screen(&m).ends_with("\n/Notes>\n"));
}

#[test]
fn moves_bytes_between_files_and_programs() {
    let long: Vec<u8> = (0..150_000).map(|at| b"0123456789abcdefghijklmnopqrstuvwxyz\n"[at % 37]).collect();
    let mut m = computer(&disk(&[("long", &long), ("short", b"few\n")]));
    assert_eq!(command(&mut m, "cat short"), "few\n");
    assert_eq!(command(&mut m, "cat short long short > together"), "");
    assert_eq!(now(&m).read("together").unwrap(), [b"few\n", &long[..], b"few\n"].concat());
    assert_eq!(command(&mut m, "cat < long | cat | cat - > /copy"), "-: There is no such file or folder\n");
    assert_eq!(command(&mut m, "cat < long | cat | cat > /copy"), "");
    assert!(now(&m).read("copy").unwrap() == long);
    assert_eq!(command(&mut m, "echo one > copy; echo two >> copy; cat copy"), "one\ntwo\n");
    assert_eq!(now(&m).read("copy").unwrap(), b"one\ntwo\n");
    assert_eq!(command(&mut m, "cat long >> copy; cat short >> copy"), "");
    assert_eq!(now(&m).read("copy").unwrap(), [b"one\ntwo\n", &long[..], b"few\n"].concat());
    assert_eq!(command(&mut m, "count | echo it ends"), "it ends\n");
    let free = now(&m).free();
    command(&mut m, "echo > copy; echo > together");
    assert_eq!(now(&m).free(), free + 2 * 37 * 4096 - 2 * 4096);
}

#[test]
fn many_programs_run_at_once() {
    let mut m = computer(&disk(&[]));
    let list = command(&mut m, "count 3 > a & count 2 > b & ps");
    assert_eq!(
        list,
        "[3]\n[4]\nNUMBER PARENT CPU time KBytes  State    Program\n\
         \x20    1     0      0.00      9  waiting  ooze\n\
         \x20    2     1      0.00     32  running  shell\n\
         \x20    3     2      0.00     10  waiting  count\n\
         \x20    4     2      0.00     10  waiting  count\n\
         \x20    5     2      0.00     11  running  ps\n"
    );
    run(&mut m, 240);
    assert_eq!(command(&mut m, "cat a b"), "1\n2\n3\n1\n2\n[3] has ended\n[4] has ended\n");
    // Programs that never wait share the CPU: each has a third of these 3 seconds or so.
    let busy = tool("start: jmp start\n");
    let mut m = computer(&disk(&[("programs/busy", &busy)]));
    let list = command(&mut m, "busy & busy & busy & sleep 3; ps; kill 3 4 5; ps");
    let times: Vec<f32> = list
        .lines()
        .filter(|line| line.ends_with("running  busy"))
        .map(|line| line.split_whitespace().nth(2).unwrap().parse().unwrap())
        .collect();
    assert_eq!(times.len(), 3, "{list}");
    assert!(times.iter().all(|time| (0.95..1.1).contains(time)), "{list}");
}

#[test]
fn control_c_ends_what_runs_in_front() {
    let mut m = computer(&disk(&[]));
    type_keys(&mut m, "count 100 > /back &\ncount | cat\n");
    run(&mut m, 90);
    control(&mut m, b'c');
    until(&mut m, "> ");
    assert_eq!(after(&m, "count | cat"), "1\n2\n");
    run(&mut m, 120);
    let list = command(&mut m, "ps");
    assert_eq!(list.lines().filter(|line| line.ends_with("count")).count(), 1, "{list}");
    // And what was being typed goes.
    type_keys(&mut m, "echo no");
    control(&mut m, b'c');
    assert_eq!(command(&mut m, "echo yes"), "yes\n");
    assert!(screen(&m).contains("/> echo no^C\n/> echo yes\nyes\n/>\n"), "{}", screen(&m));
}

#[test]
fn the_end_of_the_input() {
    let mut m = computer(&disk(&[]));
    type_keys(&mut m, "cat > /note\nMilk\nBread\n");
    control(&mut m, b'd');
    until(&mut m, "> ");
    assert_eq!(now(&m).read("note").unwrap(), b"Milk\nBread\n");
    // The shell ends too, and another one starts.
    command(&mut m, "cd system");
    control(&mut m, b'd');
    run(&mut m, 60);
    assert!(screen(&m).ends_with("\n/>\n"), "{}", screen(&m));
}

#[test]
fn lines_can_be_changed() {
    let (home, end, delete, left, up, down) = (74, 77, 76, 80, 82, 81);
    let mut m = computer(&disk(&[]));
    type_keys(&mut m, "ho one two");
    [home, delete, delete].into_iter().for_each(|key| press(&mut m, key, 0, 0));
    type_keys(&mut m, "echo");
    press(&mut m, end, 0, 0);
    press(&mut m, left, 0, 0);
    type_keys(&mut m, "\u{8}\u{8}s\n");
    until(&mut m, "> ");
    assert_eq!(after(&m, "echo one so"), "one so\n");
    command(&mut m, "echo b");
    [up, up, up, down].into_iter().for_each(|key| press(&mut m, key, 0, 0));
    assert!(screen(&m).ends_with("/> echo b\n"));
    press(&mut m, up, 0, 0);
    type_keys(&mut m, "!\n");
    until(&mut m, "> ");
    assert_eq!(after(&m, "echo one so!"), "one so!\n");
    // A line longer than a row, at the bottom of the screen.
    let long = "0123456789".repeat(20);
    for _ in 0..12 {
        type_keys(&mut m, &format!("echo {long}\n"));
        until(&mut m, "> ");
    }
    let row = |from: usize, to: usize| "0123456789".repeat(21)[from..to].to_string();
    let shown = format!(
        "/> echo {}\n{}\n{}\n{}\n{}\n{}\n/>\n",
        row(0, 72),
        row(2, 82),
        row(2, 50),
        row(0, 80),
        row(0, 80),
        row(0, 40)
    );
    assert!(screen(&m).ends_with(&shown), "{}\n{shown}", screen(&m));
}

#[test]
fn a_program_that_fails_only_ends_itself() {
    let mut m = computer(&disk(&[
        ("programs/bad", &tool("start: movp p0, #$FFFFF0\nldw r0, [p0 + 1]\n")),
        ("programs/deep", &tool("start: call start\n")),
        ("programs/busy", &tool("start: jmp start\n")),
        ("programs/path", &tool("start: movp p0, #$FFFF00\nmov r2, #0\ncall ooze_open\njmp succeed\n")),
    ]));
    assert_eq!(
        command(&mut m, "bad"),
        "bad stopped at $101032E: $FFFFF1 is odd, but words, pairs and code are at even a\nddresses.\n"
    );
    let text = command(&mut m, "deep");
    assert!(text.starts_with("deep stopped at $1010328: "), "{text}");
    // Even in the kernel, where it had the lock for files.
    let text = command(&mut m, "path");
    assert!(text.contains("stopped at $1012"), "{text}");
    assert_eq!(command(&mut m, "ls"), "programs/\nsystem/\n");
    assert_eq!(command(&mut m, "busy & deep; echo still here").lines().last(), Some("still here"));
}

/// What the calls themselves give, in a program that writes each result.
const CALLS: &str = r#"
        .var buffer, 256
        .var other, 256
        .var place, 4

        .macro show call
        call \call
        call show_result
        .endm
        .macro on path, call
        movp p0, #\path
        call \call
        call show_result
        .endm

start:  on folder, ooze_make_folder             ; 0
        on folder, ooze_make_folder             ; EXISTS
        on folder_in_it, ooze_make_folder       ; 0
        on nowhere, ooze_make_folder            ; NOT_FOUND
        on in_a_file, ooze_make_folder          ; NOT_A_FOLDER
        on folder, ooze_remove                  ; NOT_EMPTY
        on folder, ooze_set_folder              ; 0
        on up, ooze_remove                      ; BAD_ARGUMENT, as it is the outermost folder
        on b, ooze_remove                       ; 0
        call new_line

        mov  r2, #OPEN_APPEND                   ; 3
        on a, ooze_open
        mov  r8, r0
        movp p1, #text
        movp p2, #10                            ; 10
        show ooze_write
        mov  r2, #OPEN_READ                     ; IN_USE
        on a, ooze_open
        on a, ooze_remove                       ; IN_USE
        mov  r0, r8
        show ooze_close                         ; 0
        mov  r0, r8
        show ooze_close                         ; NO_SUCH_STREAM
        mov  r2, #OPEN_CHANGE                   ; 3
        on a, ooze_open
        mov  r8, r0
        movp p1, #4
        show ooze_seek                          ; 4
        mov  r0, r8
        movp p1, #text
        movp p2, #2
        show ooze_write                         ; 2
        mov  r0, r8
        movp p1, #buffer
        movp p2, #100
        show ooze_read                          ; 4
        mov  r0, r8
        movp p1, #11
        show ooze_seek                          ; BAD_ARGUMENT
        mov  r0, r8
        show ooze_close
        call new_line
        movp p0, #buffer
        call print                              ; 6789
        call new_line

        movp p1, #b
        on a, ooze_rename                       ; 0
        movp p1, #outside
        on b, ooze_rename                       ; 0
        movp p1, #buffer
        on b, ooze_status                       ; NOT_FOUND
        movp p1, #buffer
        on outside, ooze_status                 ; 1
        movp p1, #inside
        on folder, ooze_rename                  ; BAD_ARGUMENT
        movp p1, #folder
        on outside, ooze_rename                 ; EXISTS
        movp p1, #file
        on outside, ooze_rename                 ; 0, in place of the one that was there
        mov  r2, #1
        on file, ooze_mark                      ; 0
        on file, ooze_set_folder                ; NOT_A_FOLDER
        call new_line
        movp p0, #buffer + ENTRY_NAME
        call print                              ; outside
        ldp  p0, [buffer + ENTRY_BYTES]
        call show_result                        ; 10
        call new_line

        mov  r0, #1
        movp p1, #buffer
        show ooze_disk                          ; 0
        mov  r0, #2
        movp p1, #buffer
        show ooze_disk                          ; NOT_FOUND
        movp p0, #0
        show ooze_disk                          ; BAD_ARGUMENT
        movp p0, #100000
        call ooze_allocate
        stp  [place], p0
        movp p1, #100000
        addp p1, p0
        mov  r4, #1
        stw  [p1 - 2], r4
        show ooze_free                          ; 0
        ldp  p0, [place]
        show ooze_free                          ; BAD_ARGUMENT
        movp p0, #100000000
        show ooze_allocate                      ; NO_MEMORY
        mov  r0, #OUTPUT
        movp p1, #$FFFFF0
        movp p2, #10
        show ooze_write                         ; BAD_ARGUMENT: there is no memory
        mov  r0, #1
        show ooze_kill                          ; NO_SUCH_PROCESS: the kernel's own does not end
        mov  r0, #999
        show ooze_kill                          ; NO_SUCH_PROCESS
        mov  r0, #0
        mov  r1, #0
        show ooze_wait                          ; NO_SUCH_PROCESS
        show OOZE + 8 * 127                     ; UNKNOWN_CALL
        movp p0, #other
        show ooze_get_folder                    ; 0
        movp p0, #other
        call print                              ; /folder
        jmp  succeed

show_result:                                    ; p0 stays
        pushp p4
        pushp p0
        movp p4, p0
        cmpp p4, #0
        jges @number
        mov  r0, #'-'
        call put_char
        negp p4
@number:
        movp p0, p4
        call print_number
        mov  r0, #' '
        call put_char
        popp p0
        popp p4
        ret

text:         .byte "0123456789"
folder:       .byte "/folder", 0
folder_in_it: .byte "/folder/./b", 0
nowhere:      .byte "/nowhere/b", 0
in_a_file:    .byte "/file/b", 0
inside:       .byte "/folder/inside", 0
outside:      .byte "../outside", 0
file:         .byte "//file", 0
up:           .byte "..", 0
a:            .byte "a", 0
b:            .byte "b", 0
"#;

#[test]
fn the_calls_give_results_and_errors() {
    let mut m = computer(&disk(&[("programs/calls", &tool(CALLS)), ("file", &[1; 5000])]));
    assert_eq!(
        command(&mut m, "calls"),
        "0 -4 0 -1 -3 -5 0 -15 0\n\
         3 10 -8 -8 0 -12 3 4 2 4 -15 0\n6789\n\
         0 0 -1 1 -15 -4 0 0 -3\noutside10\n\
         0 -1 -15 0 -15 -10 -15 -13 -13 -13 -17 0 /folder\n"
    );
    assert_eq!(now(&m).read("file").unwrap(), b"0123016789");
}

#[test]
fn a_power_cut_leaves_one_name() {
    let rename = tool(
        "start: call take_arguments\ncall next_argument\nmovp p4, p0\ncall next_argument\nmovp p1, p0\n\
         movp p0, p4\ncall ooze_rename\ncmpp p0, #0\njeq succeed\nmovp p1, p0\nmovp p0, p4\n\
         call complain\njmp fail\n",
    );
    let files: &[(&str, &[u8])] =
        &[("programs/rename", &rename), ("a/one", &[1; 9000]), ("b/two", &[2; 5000]), ("b/more/c", b"3")];
    for line in ["rename a/one b/one", "rename a/one b/two", "rename b/more a/more"] {
        cut_power(files, line, |disk, change| {
            let names = |path: &str| {
                disk.list(path).unwrap().into_iter().map(|entry| format!("{path}/{}", entry.name)).collect::<Vec<_>>()
            };
            let all = [names("a"), names("b")].concat();
            let one = all.iter().filter(|path| !path.ends_with("more") && disk.read(path).unwrap() == [1; 9000]);
            assert_eq!(one.count(), 1, "{line}, change {change}: {all:?}");
            assert_eq!(all.iter().filter(|path| path.ends_with("more")).count(), 1, "{line}, change {change}: {all:?}");
        });
    }
    // The computer itself makes the changes that it finds.
    let noted = std::cell::RefCell::new(None);
    cut_power(files, "rename a/one b/two", |disk, _| {
        if disk.noted {
            noted.borrow_mut().get_or_insert(disk.raw.clone());
        }
    });
    let mut m = station(None);
    m.plug(DISK, Some(Device::disk(noted.take().expect("there were changes in the header"))));
    run(&mut m, 220);
    until(&mut m, "/> ");
    assert_eq!(command(&mut m, "ls a b"), "a:\nb:\nmore/\ntwo\n");
    assert_eq!(m.device(DISK).unwrap().data()[52], 0);
    assert!(now(&m).read("b/two").unwrap() == [1; 9000]);
}

/// What a power cut leaves: the disk as this repairs it, and as it was.
struct Left {
    disk: Disk,
    raw: Vec<u8>,
    noted: bool,
}

impl std::ops::Deref for Left {
    type Target = Disk;
    fn deref(&self) -> &Disk {
        &self.disk
    }
}

/// Run a command and look at the disk each time that it has changed: what a power cut would leave.
fn cut_power(files: &[(&str, &[u8])], line: &str, look: impl Fn(&Left, usize)) {
    let mut m = computer(&small_disk(files));
    while m.device_mut(DISK).unwrap().take_change().is_some() {}
    type_keys(&mut m, line);
    KeyEvent::typing('\n').into_iter().for_each(|event| m.add_key(event));
    let mut changes = 0;
    let mut quiet = 0;
    while quiet < 150_000 {
        (0..20).for_each(|_| m.step().unwrap());
        quiet += 1;
        let mut changed = false;
        while m.device_mut(DISK).unwrap().take_change().is_some() {
            changed = true;
        }
        if changed {
            quiet = 0;
            changes += 1;
            let raw = m.device(DISK).unwrap().data().to_vec();
            let disk = Disk::open(raw.clone()).unwrap_or_else(|error| panic!("change {changes}: {error}"));
            look(&Left { disk, noted: raw[52] != 0, raw }, changes);
        }
    }
    assert!(changes > 2, "{changes}");
}

#[test]
fn a_power_cut_leaves_the_old_file_or_the_new_one() {
    let old = [b'o'; 6000];
    let new = [b'n'; 9000];
    let files: &[(&str, &[u8])] = &[("file", &old), ("new", &new)];
    cut_power(files, "cat new > file", |disk, change| {
        let file = disk.read("file").unwrap();
        assert!(file == old || file == new, "change {change}: {} bytes", file.len());
    });
    cut_power(files, "cat new new >> file", |disk, change| {
        let file = disk.read("file").unwrap();
        assert!(file == old || file == [&old[..], &new, &new].concat(), "change {change}: {} bytes", file.len());
    });
}

#[test]
fn other_disks_are_in_the_folder_disks() {
    let mut other = Disk::new(1 << 20, "Other").unwrap();
    other.write("a/b", b"Far away\n", false, 0).unwrap();
    let mut m = station(None);
    m.plug(DISK, Some(Device::disk(disk(&[("disks", b"hidden")]).data().to_vec())));
    m.plug(2, Some(Device::disk(other.data().to_vec())));
    run(&mut m, 220);
    until(&mut m, "/> ");
    assert_eq!(
        command(&mut m, "ls /disks /disks/3 /disks/2"),
        "/disks/2: There is no such file or folder\n/disks:\n1/\n3/\n/disks/3:\na/\n"
    );
    assert_eq!(command(&mut m, "cat /disks/3/a/b"), "Far away\n");
    assert_eq!(command(&mut m, "cd /disks/3/a; cat b > ../c; cat /disks/1/system/start > d"), "");
    let other = Disk::open(m.device(2).unwrap().data().to_vec()).unwrap();
    assert_eq!(other.read("c").unwrap(), b"Far away\n");
    assert!(other.read("a/d").unwrap() == kernel().rom);
}

#[test]
fn a_full_disk() {
    let free = small_disk(&[]).free();
    let mut m = computer(&small_disk(&[("big", &vec![1; free - 40_000]), ("small", &[2; 9000])]));
    assert_eq!(command(&mut m, "cat small big > copy"), "The output: The disk is full\n");
    // What fits stays, as nobody can know what a program wants to do with it.
    let left = now(&m);
    assert_eq!(left.free(), 0);
    assert_eq!(left.read("copy").unwrap()[..9000], [2; 9000]);
    assert_eq!(command(&mut m, "> copy; cat small > copy"), "");
    assert_eq!(now(&m).read("copy").unwrap(), [2; 9000]);
}

#[test]
fn programs_leave_nothing_behind() {
    let greedy = tool(
        "start: movp p0, #100000\ncall ooze_allocate\nmov r2, #OPEN_READ\nmovp p0, #name\n\
                       call ooze_open\ncall ooze_pipe\nmovp p0, #name\ncall print\ncall new_line\njmp succeed\n\
                       name: .byte \"/file\", 0\n",
    );
    let mut m = computer(&disk(&[("programs/greedy", &greedy), ("file", b"1")]));
    // 8 MB hold about 70 of these, and there are 64 streams and 31 processes.
    for _ in 0..16 {
        let line = "greedy; greedy | greedy; greedy & greedy; greedy";
        assert!(command(&mut m, line).contains("/file\n/file\n"));
    }
    assert_eq!(command(&mut m, "cat file > file"), "file: It is in use\n");
}

#[test]
fn the_terminal_knows_codes() {
    let mut m = computer(&disk(&[(
        "codes",
        b"\x1B[2J\x1B[3;5Hhere\x1B[5;1Hbelow\x1B[A\x1B[3Dup\x1B[4C.\x1B[20;1H\x1B[31;44mred\x1B[m \xC3\xBCber\ta\x1B[93mb\x1B[7mc\x1B[m\r\x1B[2Cd\x1B[K\n",
    )]));
    type_keys(&mut m, "cat codes\n");
    until(&mut m, "> ");
    let screen = screen(&m);
    let rows: Vec<&str> = screen.lines().collect();
    assert_eq!(rows[2], "    here");
    assert_eq!(rows[3], "  up    .");
    assert_eq!(rows[4], "below");
    assert_eq!(rows[19], "red");
}

#[test]
fn names_with_signs() {
    let files: &[(&str, &[u8])] = &[
        ("a/two.txt", b"2\n"),
        ("a/one.txt", b"1\n"),
        ("a/three", b"3\n"),
        ("a/b/x", b""),
        ("a/four words.txt", b"4\n"),
    ];
    let mut m = computer(&small_disk(files));
    assert_eq!(command(&mut m, "echo a/*.txt"), "a/four words.txt a/one.txt a/two.txt\n");
    assert_eq!(command(&mut m, "cat a/*.txt a/t??ee"), "4\n1\n2\n3\n");
    assert_eq!(
        command(&mut m, "cd a; echo * '*' \"?\" *z x* *o*e* ?; cd"),
        "b four words.txt one.txt three two.txt * ? *z x* one.txt b\n"
    );
    assert_eq!(command(&mut m, "ls a/*"), "four words.txt\none.txt\nthree\ntwo.txt\na/b:\nx\n");
    assert_eq!(command(&mut m, "echo /a/b/* /*/x"), "/a/b/x /*/x\n");
}

#[test]
fn copies_moves_and_removes() {
    let files: &[(&str, &[u8])] =
        &[("a/one", &[1; 50_000]), ("a/b/two", b"2"), ("a/b/c/three", b"3"), ("four", b"4"), ("five", b"5")];
    let mut m = computer(&small_disk(files));
    let paths = |m: &Machine<Station>, folder: &str| {
        fn walk(disk: &Disk, folder: &str, found: &mut Vec<String>) {
            for entry in disk.list(folder).unwrap() {
                let path = if folder.is_empty() { entry.name } else { format!("{folder}/{}", entry.name) };
                if entry.kind == slime_disk::Kind::Folder {
                    walk(disk, &path, found);
                }
                found.push(path);
            }
        }
        let mut found = Vec::new();
        walk(&now(m), folder, &mut found);
        found.join(" ")
    };
    assert_eq!(command(&mut m, "cp a/one one; cp four five a/b; cp system/shell sh"), "");
    assert!(now(&m).read("one").unwrap() == [1; 50_000]);
    assert_eq!(paths(&m, "a/b"), "a/b/c/three a/b/c a/b/five a/b/four a/b/two");
    assert_eq!(command(&mut m, "echo x > x; cp x y; rm x"), "");
    let program =
        |m: &Machine<Station>, name| now(m).list("").unwrap().iter().find(|entry| entry.name == name).unwrap().program;
    assert!(program(&m, "sh") && !program(&m, "y"));
    assert_eq!(command(&mut m, "cp a x; cp four one a/nothing"), "a: It is a folder\na/nothing: It is not a folder\n");
    // A copy inside what is copied is no part of it.
    assert_eq!(command(&mut m, "cp -r a/ a/b/c/copy"), "");
    assert_eq!(
        paths(&m, "a/b/c/copy"),
        "a/b/c/copy/b/c/three a/b/c/copy/b/c a/b/c/copy/b/five a/b/c/copy/b/four a/b/c/copy/b/two a/b/c/copy/b a/b/c/copy/one"
    );
    assert_eq!(
        command(&mut m, "rm a/b/c; rm four nothing; rm -r a/b/c a/b/five"),
        "a/b/c: The folder is not empty\nnothing: There is no such file or folder\n"
    );
    assert_eq!(paths(&m, "a"), "a/b/four a/b/two a/b a/one");
    assert_eq!(
        command(&mut m, "mkdir a a/new; mv a/b/* one a/new; mv a/new z; mv five a/b"),
        "a: That name is taken\n"
    );
    assert_eq!(paths(&m, "a"), "a/b/five a/b a/one");
    assert_eq!(paths(&m, "z"), "z/four z/one z/two");
    assert_eq!(command(&mut m, "rm -r a z sh y; ls"), "system/\n");
}

#[test]
fn moves_to_another_disk() {
    let other = Disk::new(1 << 20, "Other").unwrap();
    let mut m = station(None);
    m.plug(DISK, Some(Device::disk(small_disk(&[("a/b", &[7; 5000]), ("a/c/d", b"8")]).data().to_vec())));
    m.plug(2, Some(Device::disk(other.data().to_vec())));
    run(&mut m, 220);
    until(&mut m, "/> ");
    assert_eq!(
        command(&mut m, "mv a /disks/3/new; ls /disks/3/new /disks/3/new/c"),
        "/disks/3/new:\nb\nc/\n/disks/3/new/c:\nd\n"
    );
    let other = Disk::open(m.device(2).unwrap().data().to_vec()).unwrap();
    assert!(other.read("new/b").unwrap() == [7; 5000]);
    assert!(now(&m).list("a").is_err());
    assert_eq!(
        command(&mut m, "df"),
        format!(
            "PORT      KBytes        Free  Changes  Name\n   1        1024        {:4}  yes      Test\n   3        1024        {:4}  yes      Other\n",
            now(&m).free() / 1024,
            other.free() / 1024
        )
    );
}

#[test]
fn tools_for_text() {
    let files: &[(&str, &[u8])] = &[
        ("fruit", b"pear\nApple\nfig\npear tree\n\nbanana"),
        ("numbers", b"10\n9\n8\n"),
        ("commands", b"echo from a file > out # and more\ncat out | grep file\nnothing\ncd system\nls"),
    ];
    let mut m = computer(&small_disk(files));
    assert_eq!(command(&mut m, "sort fruit numbers"), "\n10\n8\n9\nApple\nbanana\nfig\npear\npear tree\n");
    assert_eq!(command(&mut m, "sort -r < fruit | head -3"), "pear tree\npear\nfig\n");
    assert_eq!(command(&mut m, "grep ear fruit; grep -i APP fruit; grep x fruit"), "pear\npear tree\nApple\n");
    assert_eq!(
        command(&mut m, "wc fruit; cat fruit numbers | wc"),
        "       5        6       32\n       8        8       39\n"
    );
    assert_eq!(command(&mut m, "head -1 nowhere numbers"), "nowhere: There is no such file or folder\n10\n");
    assert_eq!(
        command(&mut m, "shell commands"),
        "from a file\nnothing is not a program. Type help to see some.\nboard/\nprograms/\nshell\nstart\n"
    );
    assert!(command(&mut m, "date").starts_with("1995-12-25 09:30:"));
    // 5,000 lines, in and out of order.
    let lines: Vec<String> = (0..5000).map(|n: u32| format!("{:05}", n * 7919 % 5000)).collect();
    let mut sorted = lines.clone();
    sorted.sort();
    let mut m = computer(&small_disk(&[("lines", (lines.join("\n") + "\n").as_bytes())]));
    type_keys(&mut m, "sort lines > sorted; clear\n");
    until(&mut m, "/> ");
    assert_eq!(screen(&m), "/>\n");
    assert!(now(&m).read("sorted").unwrap() == (sorted.join("\n") + "\n").as_bytes());
}

#[test]
fn a_page_at_a_time() {
    let numbers: String = (1..=70).map(|n| format!("{n}\n")).collect();
    let mut m = computer(&small_disk(&[("numbers", numbers.as_bytes()), ("wide", &[b'w'; 200])]));
    let page = |m: &mut Machine<Station>, last: &str| {
        run(m, 10);
        let shown = screen(m);
        let end = format!("\n{last}\n Space: more   Enter: one row   Q: end");
        assert!(shown.trim_end().ends_with(&end), "{shown}");
    };
    type_keys(&mut m, "cat numbers | more\n");
    page(&mut m, "28");
    type_keys(&mut m, "\n");
    page(&mut m, "29");
    type_keys(&mut m, " ");
    page(&mut m, "57");
    type_keys(&mut m, " ");
    until(&mut m, "/> ");
    assert!(screen(&m).contains("\n57\n58\n"), "{}", screen(&m));
    type_keys(&mut m, "more numbers wide\n");
    page(&mut m, "28");
    type_keys(&mut m, "q");
    until(&mut m, "/> ");
    assert!(screen(&m).ends_with("\n28\n/>\n"), "{}", screen(&m));
}

#[test]
fn the_editor() {
    let (home, end, delete, left, up, down) = (74, 77, 76, 80, 82, 81);
    let mut m = computer(&small_disk(&[("list", b"Milk\nBread\n\tJam\n")]));
    let editor = |m: &mut Machine<Station>, file: &str| {
        type_keys(m, &format!("edit {file}\n"));
        run(m, 40);
    };
    let keys = |m: &mut Machine<Station>, keys: &[u8]| {
        keys.iter().for_each(|key| press(m, *key, 0, 0));
        run(m, 5);
    };
    editor(&mut m, "list");
    let first = screen(&m);
    assert!(first.starts_with("Milk\nBread\n        Jam\n\n"), "{first}");
    assert!(first.ends_with("\n Control and S: save   X: cut line   V: paste it   Escape: end   Line 1\n"), "{first}");
    type_keys(&mut m, "Oat ");
    keys(&mut m, &[delete]);
    type_keys(&mut m, "m");
    keys(&mut m, &[down, down, end]);
    type_keys(&mut m, "\nTea");
    keys(&mut m, &[up, up, home]);
    control(&mut m, b'x');
    keys(&mut m, &[down, down, down]);
    type_keys(&mut m, "\n");
    control(&mut m, b'v');
    keys(&mut m, &[left]);
    type_keys(&mut m, "\u{8}\u{8}k\n!");
    run(&mut m, 5);
    let shown = screen(&m);
    assert!(shown.starts_with("Oat milk\n        Jam\nTea\n\nBrek\n!\n"), "{shown}");
    assert!(shown.ends_with("Line 6 *\n"), "{shown}");
    assert_eq!(now(&m).read("list").unwrap(), b"Milk\nBread\n\tJam\n");
    control(&mut m, b's');
    run(&mut m, 30);
    assert!(screen(&m).contains("\n It is saved"));
    assert_eq!(now(&m).read("list").unwrap(), b"Oat milk\n\tJam\nTea\n\nBrek\n!\n");
    // Leaving asks, but only if there is something to save.
    type_keys(&mut m, "?\u{1B}");
    run(&mut m, 5);
    assert!(screen(&m).contains("Save the changes?"));
    type_keys(&mut m, "\u{1B}?\u{1B}y");
    until(&mut m, "/> ");
    assert_eq!(screen(&m), "/>\n");
    assert_eq!(now(&m).read("list").unwrap(), b"Oat milk\n\tJam\nTea\n\nBrek\n!??\n");
    // A new file, longer and wider than the screen.
    editor(&mut m, "new");
    for number in 1..=40 {
        type_keys(&mut m, &format!("{number}\n"));
    }
    type_keys(&mut m, &"0123456789".repeat(9));
    run(&mut m, 5);
    let shown = screen(&m);
    assert!(shown.contains("Line 41"), "{shown}");
    assert!(shown.contains("\n678901234567"), "{shown}");
    keys(&mut m, &[75, 75]);
    assert!(screen(&m).starts_with("1\n2\n"), "{}", screen(&m));
    type_keys(&mut m, "\u{1B}n");
    until(&mut m, "/> ");
    assert!(now(&m).read("new").is_err());
}

#[test]
fn a_file_of_commands_is_one_job() {
    let long: Vec<String> = (0..10).map(|n| format!("a{n}{}", "x".repeat(80))).collect();
    let mut files: Vec<(&str, &[u8])> = vec![
        ("slow", b"echo start\ncount 1000000 > numbers\necho never\n"),
        ("many", b"echo a* a* a* a* a* a* a* a* a* a* a* a* a* a* a* a* a* a* a* a*\necho next\n"),
    ];
    files.extend(long.iter().map(|name| (name.as_str(), &b""[..])));
    let mut m = computer(&small_disk(&files));
    type_keys(&mut m, "shell slow\n");
    run(&mut m, 60);
    control(&mut m, b'c');
    until(&mut m, "/> ");
    assert!(!screen(&m).contains("never"), "{}", screen(&m));
    assert_eq!(command(&mut m, "ps").lines().count(), 4);
    assert_eq!(command(&mut m, "shell many"), "That is too much for one command.\nnext\n");
    assert_eq!(command(&mut m, "shell none"), "none: There is no such file or folder\n");
}

/// Lets two paths trade places, and says how that went.
const EXCHANGE: &str = r#"
start:  call take_arguments
        call next_argument
        movp p4, p0
        call next_argument
        movp p1, p0
        movp p0, p4
        call ooze_exchange
        cmpp p0, #0
        jeq  succeed
        movp p1, p0
        movp p0, p4
        call complain
        jmp  fail
"#;

#[test]
fn two_folders_trade_places() {
    let exchange = tool(EXCHANGE);
    let files: &[(&str, &[u8])] =
        &[("exchange", &exchange), ("a/one", b"1"), ("b/c/two", b"2"), ("b/c/three", b"3"), ("four", b"4")];
    let mut m = computer(&small_disk(files));
    assert_eq!(command(&mut m, "/exchange a b/c; ls a b/c"), "a:\nthree\ntwo\nb/c:\none\n");
    assert_eq!(command(&mut m, "/exchange four b/c; cat b/c four/one; echo"), "41\n");
    let wrong = "A number or an address makes no sense";
    assert_eq!(
        command(&mut m, "/exchange b b/c; /exchange b/c b; /exchange a a"),
        format!("b: {wrong}\nb/c: {wrong}\na: {wrong}\n")
    );
    assert_eq!(
        command(&mut m, "/exchange a none; /exchange / a"),
        format!("a: There is no such file or folder\n/: {wrong}\n")
    );
    // Whenever the power is cut, all of it has happened or nothing.
    cut_power(files, "/exchange a b/c", |left, at| {
        let names = |path| left.list(path).unwrap().into_iter().map(|entry| entry.name).collect::<Vec<_>>();
        let (a, c) = (names("a"), names("b/c"));
        let (one, more) = (vec!["one"], vec!["three", "two"]);
        assert!((a == one && c == more) || (a == more && c == one), "change {at}: {a:?} {c:?}");
    });
}

#[test]
fn formats_a_disk() {
    let mut m = station(None);
    m.plug(DISK, Some(Device::disk(small_disk(&[("file", b"x")]).data().to_vec())));
    m.plug(2, Some(Device::disk(vec![0; 40 << 20])));
    m.plug(3, Some(Device::disk(Disk::new(1 << 20, "Old").unwrap().data().to_vec())));
    run(&mut m, 220);
    until(&mut m, "/> ");
    assert_eq!(command(&mut m, "df").lines().count(), 3);
    type_keys(&mut m, "format 4 New\n");
    until(&mut m, "do it: ");
    assert!(screen(&m).contains("on the disk in port 4, which is called Old.\n"));
    type_keys(&mut m, "no\n");
    until(&mut m, "/> ");
    assert!(screen(&m).ends_with("The disk stays as it is.\n/>\n"));
    for (port, result) in
        [("3", ""), ("4", ""), ("1", "format: It is in use\n"), ("2", "format: There is no such file or folder\n")]
    {
        type_keys(&mut m, &format!("format {port} \"New {port}\"\n"));
        until(&mut m, "do it: ");
        type_keys(&mut m, "yes\n");
        until(&mut m, "/> ");
        assert!(screen(&m).ends_with(&format!("do it: yes\n{result}/>\n")), "{}", screen(&m));
    }
    assert_eq!(command(&mut m, "cp file /disks/3/copy; cat /disks/3/copy; echo"), "x\n");
    // Every drive holds 40 MB, also one that had a smaller disk.
    let new = |name: &str| Disk::new(40 << 20, name).unwrap();
    assert!(m.device(3).unwrap().data() == new("New 4").data());
    let copied = Disk::open(m.device(2).unwrap().data().to_vec()).unwrap();
    assert_eq!(copied.read("copy").unwrap(), b"x");
    assert_eq!(copied.free(), new("New 3").free() - 4096);
}

/// The cartridge that installs Ooze.
fn installer() -> Vec<u8> {
    let mut disk = disk(&[("welcome", b"Welcome\n")]);
    disk.write("first", &build("ooze/install.asm", None), true, 0).unwrap();
    disk.onto_cartridge(&kernel().rom)
}

/// A computer with the installer in port 2 and these disks, once it asks.
fn installing(disks: &[(usize, &Disk)]) -> Machine<Station> {
    let mut m = station(None);
    m.set_clock(date::parse("1995-12-25 09:30").unwrap());
    m.plug(1, Some(Device::cartridge(installer())));
    for (port, disk) in disks {
        m.plug(*port, Some(Device::disk(disk.data().to_vec())));
    }
    run(&mut m, 220);
    until(&mut m, "look around first: ");
    m
}

fn device(m: &Machine<Station>, port: usize) -> Disk {
    Disk::open(m.device(port).unwrap().data().to_vec()).unwrap()
}

/// All files in a folder, with what they hold.
fn files(disk: &Disk, folder: &str) -> Vec<(String, Vec<u8>, bool)> {
    let mut found = Vec::new();
    for entry in disk.list(folder).unwrap() {
        let path = format!("{folder}/{}", entry.name);
        if entry.kind == slime_disk::Kind::Folder {
            found.extend(files(disk, &path));
        } else {
            found.push((path.clone(), disk.read(&path).unwrap(), entry.program));
        }
    }
    found
}

#[test]
fn installs_on_a_new_disk() {
    let mut m = station(None);
    m.plug(1, Some(Device::cartridge(installer())));
    m.plug(DISK, Some(Device::disk(vec![0; 40 << 20])));
    run(&mut m, 220);
    until(&mut m, "look around first: ");
    assert!(screen(&m).contains("\n  Port 1   A disk that is not ready for files\n\n"), "{}", screen(&m));
    for (typed, answer) in [("2\n", "There is no disk in such a port.\n"), ("1\nno\n", "Nothing has changed.\n")] {
        type_keys(&mut m, typed);
        until(&mut m, "look around first: ");
        assert!(screen(&m).contains(answer), "{}", screen(&m));
    }
    type_keys(&mut m, "1\n");
    until(&mut m, "to do that: ");
    type_keys(&mut m, "yes\n");
    until(&mut m, "/> ");
    assert!(screen(&m).contains("Ooze is on the disk."), "{}", screen(&m));
    let disk = device(&m, DISK);
    let cartridge = installer();
    let start = kernel().rom.len().next_multiple_of(512);
    let from = Disk::open(cartridge[start..].to_vec()).unwrap();
    assert!(files(&disk, "system") == files(&from, "system"));
    assert_eq!(disk.read("welcome").unwrap(), b"Welcome\n");
    assert_eq!(disk.list("").unwrap().len(), 2);
    // It starts without the cartridge.
    let mut m = computer(&disk);
    assert_eq!(command(&mut m, "ls"), "system/\nwelcome\n");
}

#[test]
fn an_upgrade_keeps_the_files() {
    let mut old = Disk::new(1 << 20, "Mine").unwrap();
    for (path, bytes) in
        [("system/start", &b"old"[..]), ("system/old", b"old"), ("welcome", b"mine"), ("programs/x", b"x")]
    {
        old.write(path, bytes, false, 0).unwrap();
    }
    old.write("system.new/half", &[1; 9000], false, 0).unwrap();
    let mut other = Disk::new(1 << 20, "Other").unwrap();
    other.write("system/mine", b"mine", false, 0).unwrap();
    let mut m = installing(&[(0, &old), (2, &other)]);
    let shown = screen(&m);
    assert!(shown.contains("  Port 1   Mine                              Starts the computer already\n"), "{shown}");
    assert!(shown.contains("  Port 3   Other                             Without Ooze\n"), "{shown}");
    type_keys(&mut m, "3\n");
    until(&mut m, "look around first: ");
    assert!(screen(&m).contains("called system that is not Ooze's"), "{}", screen(&m));
    assert_eq!(device(&m, 2).read("system/mine").unwrap(), b"mine");
    while m.device_mut(0).unwrap().take_change().is_some() {}
    type_keys(&mut m, "1\n");
    // Whenever the power is cut, the old system is whole or the new one.
    let mut changes = 0;
    let mut upgraded = false;
    while !screen(&m).ends_with("/>\n") {
        for _ in 0..40 {
            (0..500).for_each(|_| m.step().unwrap());
            let mut changed = false;
            while m.device_mut(0).unwrap().take_change().is_some() {
                changed = true;
            }
            if changed {
                changes += 1;
                let disk = device(&m, 0);
                let start = disk.read("system/start").unwrap();
                if start == b"old" {
                    assert!(!upgraded);
                    assert_eq!(disk.read("system/old").unwrap(), b"old");
                } else {
                    assert!(start == kernel().rom);
                    assert!(disk.read("system/shell").is_ok() && disk.read("system/programs/wc").is_ok());
                    upgraded = true;
                }
            }
        }
        assert!(changes < 5000);
    }
    assert!(upgraded && changes > 50, "{changes}");
    let disk = device(&m, 0);
    let names: Vec<_> = disk.list("").unwrap().into_iter().map(|entry| entry.name).collect();
    assert_eq!(names, ["programs", "system", "welcome"]);
    assert_eq!(disk.read("welcome").unwrap(), b"mine");
    assert_eq!(disk.read("programs/x").unwrap(), b"x");
    assert!(disk.read("system/old").is_err());
}

#[test]
fn looks_around_on_the_cartridge() {
    let mut m = installing(&[(0, &Disk::new(1 << 20, "Mine").unwrap())]);
    type_keys(&mut m, "\n");
    until(&mut m, "/> ");
    assert!(screen(&m).contains("This is the shell of Ooze"), "{}", screen(&m));
    assert_eq!(command(&mut m, "ls; cat welcome > /disks/1/copy"), "first\nsystem/\nwelcome\n");
    assert_eq!(device(&m, 0).read("copy").unwrap(), b"Welcome\n");
    let written = command(&mut m, "echo x > here");
    assert_eq!(written, "here: The disk cannot be changed\n");
    type_keys(&mut m, "/first\n");
    until(&mut m, "look around first: ");
    // Without a disk there is nothing to ask.
    let mut m = station(None);
    m.plug(1, Some(Device::cartridge(installer())));
    run(&mut m, 220);
    until(&mut m, "/> ");
    assert!(screen(&m).contains("There is no disk in any port."), "{}", screen(&m));
}

/// Computers that are on one network.
struct Linked<const N: usize> {
    all: [Machine<Station>; N],
    cable: Cable,
}

impl<const N: usize> Linked<N> {
    fn new(disks: [&Disk; N]) -> Linked<N> {
        let mut linked = Linked { all: disks.map(computer), cable: Cable::new(2) };
        linked.run(2);
        linked
    }

    fn run(&mut self, frames: u64) {
        for _ in 0..frames {
            self.all.iter_mut().for_each(|m| run(m, 1));
            self.cable.pass(&mut self.all.each_mut().map(|m| m.device_mut(NETWORK).and_then(Device::network)));
        }
    }

    fn type_keys(&mut self, computer: usize, text: &str) {
        for character in text.chars() {
            KeyEvent::typing(character).into_iter().for_each(|event| self.all[computer].add_key(event));
            self.run(1);
        }
    }

    /// Type a command and return what is on the screen after it.
    fn command(&mut self, computer: usize, line: &str) -> String {
        self.type_keys(computer, &format!("{line}\n"));
        for _ in 0..1200 {
            self.run(1);
            if screen(&self.all[computer]).ends_with("/>\n") {
                return after(&self.all[computer], line);
            }
        }
        panic!("it does not end:\n{}", screen(&self.all[computer]));
    }
}

/// `say CHANNEL MACHINE WORDS` sends each word from any free channel, and `hear CHANNEL COUNT` shows so many
/// messages and from whom. Then it answers the last one. Machine 9 stands for all the others, and `say` waits
/// for the answer if the last word is `?`.
const SAY: &str = r#"
        .var stream, 2
        .var to, 2
        .var channel, 2
        .var letter, 256
start:  call take_arguments
        call next_argument
        call parse_number
        stw  [channel], r0
        mov  r0, #0
        call ooze_channel
        call check
        stw  [stream], r0
        call next_argument
        call parse_number
        cmp  r0, #9
        jne  @one
        mov  r0, #TO_ALL
@one:   stw  [to], r0
@next:  call next_argument
        jeq  succeed
        movp p1, p0
        call length
        movp p2, p0
        ldb  r8, [p1]
        ldw  r0, [stream]
        ldw  r1, [to]
        ldw  r6, [channel]
        call ooze_send
        call check
        cmp  r8, #'?'
        jne  @next
        ldw  r0, [stream]
        mov  r1, #0
        movp p1, #letter
        call ooze_receive
        mov  r0, #0
        movp p0, #letter
        call print
        jmp  @next
check:  cmpp p0, #0
        jges @fine
        movp p1, p0
        movp p0, #name
        call complain
        jmp  fail
@fine:  ret
name:   .byte "say", 0
"#;
const HEAR: &str = r#"
        .var letter, 256
start:  call take_arguments
        call next_argument
        call parse_number
        call ooze_channel
        mov  r8, r0
        call next_argument
        call parse_number
        mov  r9, r0
@next:  mov  r0, r8
        mov  r1, #0
        movp p1, #letter
        call ooze_receive
        mov  r10, r2
        mov  r11, r3
        movp p1, #letter
        addp p1, p0
        mov  r0, #0
        stb  [p1], r0
        ext  p0, r10
        call print_number
        mov  r0, #' '
        call put_char
        movp p0, #letter
        call print
        call new_line
        sub  r9, #1
        jne  @next
        mov  r0, r8
        mov  r1, r10
        mov  r6, r11
        movp p1, #@answer
        movp p2, #6
        call ooze_send
        jmp  succeed
@answer:
        .byte "heard\n"
"#;

#[test]
fn programs_on_different_computers_send_each_other_messages() {
    let disk = disk(&[("programs/say", &tool(SAY)), ("programs/hear", &tool(HEAR))]);
    let mut m = Linked::new([&disk, &disk, &disk]);
    m.type_keys(1, "hear 5 4\n");
    m.type_keys(2, "hear 5 3 &\nhear 6 1\n");
    m.run(30);
    assert_eq!(m.command(0, "say 5 9 one two ?"), "heard\n");
    assert_eq!(m.command(0, "say 6 2 other"), "");
    // Nobody has channel 7, and machine 3 is not there.
    assert_eq!(m.command(0, "say 7 9 lost; say 5 3 lost; say 5 1 three"), "");
    m.run(30);
    assert_eq!(after(&m.all[1], "hear 5 4"), "0 one\n0 two\n0 ?\n0 three\n");
    let text = screen(&m.all[2]);
    assert!(text.contains("0 one\n0 two\n") && text.contains("0 other\n"), "{text}");
}

#[test]
fn a_computer_sends_itself_messages_even_without_a_network() {
    let disk = disk(&[("programs/say", &tool(SAY)), ("programs/hear", &tool(HEAR))]);
    let mut m = station(None);
    m.plug(NETWORK, None);
    m.plug(DISK, Some(Device::disk(disk.data().to_vec())));
    until(&mut m, "/> ");
    assert_eq!(command(&mut m, "hear 5 1 &"), "[3]\n");
    let text = command(&mut m, "say 5 0 ?");
    assert!(text.contains("0 ?\n") && text.contains("heard\n"), "{text}");
    let text = command(&mut m, "sleep 1; say 5 0 nobody; say 5 1 nobody");
    assert!(!text.contains("say"), "a message to nobody is no mistake: {text}");
    assert!(screen(&m).contains("[3] has ended\n"), "{}", screen(&m));
}

#[test]
fn a_program_that_waits_for_a_message_can_be_ended() {
    let mut m = computer(&disk(&[("programs/hear", &tool(HEAR))]));
    type_keys(&mut m, "hear 5 1\n");
    run(&mut m, 30);
    control(&mut m, b'c');
    until(&mut m, "/> ");
    // Its channel is free again. So it is after `kill`.
    let list = command(&mut m, "hear 5 1 & sleep 1; kill 4; sleep 1; hear 5 1 & sleep 1; ps");
    assert_eq!(list.lines().filter(|line| line.ends_with("waiting  hear")).count(), 1, "{list}");
    assert!(list.starts_with("[4]\n") && list.contains("hear"), "{list}");
}

/// A disk with a board. `7`, `1000` and `abc` are not names of pages.
fn board_disk() -> Disk {
    let rows = |from: u32, to: u32| (from..to).map(|row| format!("Row {row}\n")).collect::<String>();
    let long = format!("{}|cut\n\n{{on red}}a{{ b {{plain}}c {{green", "x".repeat(80));
    disk(&[
        ("board/100", b"First page\n"),
        ("board/250", rows(1, 60).as_bytes()),
        ("board/300", long.as_bytes()),
        ("board/400", b"\x1b[2J\x07end"),
        ("board/500", b"{guests}\nWrite here"),
        ("board/1000", b"no page"),
        ("board/7", b"no page"),
        ("board/abc", b"no page"),
    ])
}

/// The rows of the page on the screen of a visitor, without those that are empty at its end, and the last row.
fn board_page(m: &Machine<Station>) -> (String, String) {
    let screen = screen(m);
    let rows: Vec<&str> = screen.lines().collect();
    assert_eq!(rows.len(), 29, "{screen}");
    (rows[2..26].join("\n").trim_end().to_string(), rows[28].trim().to_string())
}

#[test]
fn a_board_is_read_from_another_computer() {
    let mut m = Linked::new([&disk(&[]), &board_disk()]);
    m.type_keys(1, "board\n");
    m.run(20);
    m.type_keys(0, "visit\n");
    m.run(60);
    let usual = "Type a number   Left, Right: other pages   Q: leave";
    let shown = |m: &Linked<2>| board_page(&m.all[0]);
    assert_eq!(shown(&m), ("First page".into(), usual.into()));
    assert!(screen(&m.all[0]).starts_with(" Page 100                      The board of computer 1"));
    let press_arrow = |m: &mut Linked<2>, key: u8| {
        press(&mut m.all[0], key, 0, 0);
        m.run(30);
    };
    let (right, left, down, up) = (79, 80, 81, 82);
    // Pages with several parts.
    press_arrow(&mut m, right);
    let (page, keys) = shown(&m);
    assert!(page.starts_with("Row 1\n") && page.ends_with("\nRow 24"), "{page}");
    assert_eq!(keys, "Type a number   Left, Right: other pages   Up, Down: parts   Q: leave");
    [down, down, down].into_iter().for_each(|key| press_arrow(&mut m, key));
    let (page, _) = shown(&m);
    assert!(page.starts_with("Row 49\n") && page.ends_with("\nRow 59"), "{page}");
    assert!(screen(&m.all[0]).starts_with(" Page 250   Part 3/3 "));
    press_arrow(&mut m, up);
    assert!(shown(&m).0.starts_with("Row 25\n"));
    // Only what names a color is one, and nothing from a page is a code.
    m.type_keys(0, "300");
    m.run(30);
    assert_eq!(shown(&m).0, format!("{}\n\na{{ b c {{green", "x".repeat(80)));
    press_arrow(&mut m, right);
    assert_eq!(shown(&m).0, "?[2J?end");
    press_arrow(&mut m, right);
    press_arrow(&mut m, right);
    assert_eq!(shown(&m), ("Write here".into(), "That was the last page.".into()));
    press_arrow(&mut m, left);
    assert_eq!(shown(&m).0, "?[2J?end");
    m.type_keys(0, "25");
    assert_eq!(shown(&m).1, "Page 25_");
    m.type_keys(0, "1");
    m.run(30);
    assert_eq!(shown(&m), ("?[2J?end".into(), "There is no such page.".into()));
    m.type_keys(0, "w");
    m.run(5);
    assert_eq!(shown(&m).1, "Visitors cannot write on this page.");
    // The board closes.
    control(&mut m.all[1], b'c');
    m.type_keys(0, "100");
    m.run(300);
    assert_eq!(shown(&m).1, "The board does not answer.");
    m.type_keys(0, "q");
    m.run(20);
    assert_eq!(screen(&m.all[0]), "/>\n");
    assert_eq!(
        after(&m.all[1], "board").lines().skip(1).take(3).collect::<Vec<_>>(),
        ["09:30 Computer 0 reads 100", "09:30 Computer 0 reads 250", "09:30 Computer 0 reads 250"]
    );
}

#[test]
fn visitors_write_on_a_board() {
    let mut m = Linked::new([&board_disk(), &disk(&[]), &disk(&[])]);
    m.type_keys(0, "board &\n");
    m.run(20);
    for (visitor, name) in [(1, "Ada"), (2, "A name of over 20 letters")] {
        m.type_keys(visitor, "visit\n");
        m.run(100);
        m.type_keys(visitor, "500");
        m.run(30);
        m.type_keys(visitor, &format!("w{name}\n"));
    }
    m.type_keys(1, &format!("{{red}} {} end\n", "word ".repeat(30)));
    m.type_keys(2, "\n");
    m.run(60);
    m.type_keys(2, "wTwo\n");
    m.run(60);
    let words = |count: usize| vec!["word"; count].join(" ");
    let expected = format!(
        "{{guests}}\nWrite here\n{{yellow}}1995-12-25 09:30\n  Ada: (red}} {}\n  {}\n  {}  end\n\
         {{yellow}}1995-12-25 09:30\n  A name of over 20 le: Two\n",
        words(13),
        words(15),
        words(2),
    );
    assert_eq!(String::from_utf8(now(&m.all[0]).read("board/500").unwrap()).unwrap(), expected);
    assert!(board_page(&m.all[2]).0.ends_with("  A name of over 20 le: Two"), "{}", screen(&m.all[2]));
}

#[test]
fn a_new_board_has_pages_and_is_seen_on_its_own_computer() {
    let mut m = computer(&disk(&[]));
    let alone = command(&mut m, "visit");
    assert_eq!(alone, "No board answers. Type board on the computer that should have one.\n");
    command(&mut m, "board > log &");
    type_keys(&mut m, "visit\n");
    run(&mut m, 60);
    let (page, _) = board_page(&m);
    assert!(page.contains("S L I M E   B O A R D") && page.contains("800   The guest book"), "{page}");
    // Every page of a new board fits on one screen.
    for number in ["200", "300", "400", "800"] {
        type_keys(&mut m, number);
        run(&mut m, 30);
        assert!(screen(&m).starts_with(&format!(" Page {number}          ")), "{}", screen(&m));
    }
    type_keys(&mut m, "q");
    until(&mut m, "/> ");
    assert_eq!(command(&mut m, "ls board"), "100\n200\n300\n400\n800\n");
    assert_eq!(command(&mut m, "board"), "A board: It is in use\n");
    assert_eq!(command(&mut m, "visit 4"), "Type visit, or visit and the number of a computer from 0 to 3.\n");
}
