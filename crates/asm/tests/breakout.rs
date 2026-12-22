//! Plays `games/breakout.asm` with a bot. It sees only the sprite table and the save, and
//! presses buttons, so these tests hold whatever the game's code looks like inside.

mod common;

use common::build_with;
use slime_core::{Cart, Machine};

const LEFT: u16 = 4;
const RIGHT: u16 = 8;
const A: u16 = 16;
const B: u16 = 32;

const BALL: u16 = 0xF000;
const SLIME: u16 = 0xF008;

fn cart() -> Cart {
    let output = build_with(include_str!("../../../games/breakout.asm"), &[]).unwrap();
    Cart::load(output.rom).unwrap()
}

fn start() -> Machine {
    let mut machine = Machine::new(cart());
    machine.run_frames(3).unwrap(); // the title is up
    machine
}

fn frame(machine: &mut Machine, held: u16) {
    machine.set_pad(0, Some(held));
    machine.run_frames(1).unwrap_or_else(|report| panic!("frame {}: {report}", machine.frame()));
}

/// The left and top edges of a sprite, if it is on.
fn sprite(machine: &Machine, address: u16) -> Option<(i32, i32)> {
    let byte = |offset| machine.peek(address + offset).unwrap();
    (byte(4) & 1 == 1).then(|| (i32::from(byte(0) as i8), i32::from(byte(1) as i8)))
}

/// The best score in save RAM.
fn best(machine: &Machine) -> u32 {
    let save = machine.save();
    assert_eq!(&save[..2], b"SB");
    u32::from(u16::from_le_bytes([save[2], save[3]])) * 10
}

/// How a game went.
#[derive(PartialEq, Eq, Debug)]
struct Game {
    cleared: u32,
    lost: u32,
}

/// Play from the title until all levels are cleared or all lives are lost. A player with skill
/// catches the ball; one without runs from it.
fn play(machine: &mut Machine, skill: bool) -> Game {
    let mut game = Game { cleared: 0, lost: 0 };
    let (mut random, mut offset) = (1_u32, 0);
    let mut last: Option<(i32, i32)> = None;
    for count in 0..40_000 {
        let ball = sprite(machine, BALL);
        let (slime_x, _) = sprite(machine, SLIME).unwrap();
        // The ball is hidden after a level is cleared and after it is lost.
        if let (Some((_, y)), None) = (last, ball) {
            if y > 118 {
                game.lost += 1
            } else {
                game.cleared += 1
            }
            if game.lost == 3 || game.cleared == 5 {
                (0..200).for_each(|_| frame(machine, 0));
                return game;
            }
        }
        let mut held = if count % 20 < 10 { A } else { 0 };
        if let (Some((x, y)), Some((_, last_y))) = (ball, last) {
            if last_y < y && y < 60 {
                // Land it somewhere new each time, so it cannot repeat one path forever.
                random = random.wrapping_mul(1_103_515_245).wrapping_add(12_345);
                offset = (random >> 16) as i32 % 25 - 12;
            }
            let target = match skill {
                true => x - 12 + offset,
                false if x < 60 => 91,
                false => 5,
            };
            held |= match target - slime_x {
                4.. => RIGHT | B,
                2..4 => RIGHT,
                -1..2 => 0,
                -3..-1 => LEFT,
                _ => LEFT | B,
            };
        }
        last = ball;
        frame(machine, held);
    }
    panic!("still playing after 40,000 frames: {game:?}");
}

#[test]
fn a_careful_player_wins_all_five_levels() {
    let mut machine = start();
    assert_eq!(play(&mut machine, true), Game { cleared: 5, lost: 0 });
    // 189 hits, at least 10 points each, and 500 for each of 3 lives.
    assert!(best(&machine) >= 1_890 + 1_500, "{}", best(&machine));
}

#[test]
fn only_a_better_score_replaces_the_best() {
    let mut machine = start();
    assert_eq!(play(&mut machine, false), Game { cleared: 0, lost: 3 });
    let first = best(&machine);
    assert!(first >= 30, "each ball hits a block on its way up: {first}");

    for (saved, expected) in [(first + 10, first + 10), (first - 10, first)] {
        let mut save = machine.save().to_vec();
        save[2..4].copy_from_slice(&((saved / 10) as u16).to_le_bytes());
        let mut machine = Machine::new(cart());
        machine.load_save(&save);
        machine.run_frames(3).unwrap();
        assert_eq!(play(&mut machine, false), Game { cleared: 0, lost: 3 });
        assert_eq!((best(&machine), machine.take_save_changed()), (expected, saved < first), "saved {saved}");
    }
}
