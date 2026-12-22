//! The starter game can be played, and every idea in it works.

mod common;

use common::{A, Game, LEFT, RIGHT, UP};

/// Places in the list of objects. Both rooms place the door first and the player second.
const PLAYER: u16 = 1;
const BEETLES: [u16; 2] = [2, 3];
const LIFT: u16 = 4;

const MEADOW: u8 = 1;
const CAVE: u8 = 2;

fn game() -> Game {
    Game::new(include_str!("../../../games/meadow.maker"))
}

fn room(game: &Game) -> u8 {
    game.byte(game.address("this_level"))
}

/// Walk to an x, jumping at each of the places given and in front of beetles.
fn walk(game: &mut Game, to: f64, jumps: &[f64]) {
    let start = room(game);
    for frame in 0..600 {
        let (x, _) = game.at(PLAYER);
        if (x - to).abs() < 1.0 || room(game) != start {
            return;
        }
        let (way, held) = if x < to { (1.0, RIGHT) } else { (-1.0, LEFT) };
        let near = |place: f64, from: f64, until: f64| (from..until).contains(&((place - x) * way));
        let beetle = start == MEADOW && BEETLES.iter().any(|b| game.is_live(*b) && near(game.at(*b).0, 16.0, 30.0));
        let jump = beetle || jumps.iter().any(|place| near(*place, 0.0, 4.0));
        // A jump needs the button to go down, so let go of it every other frame.
        game.play(1, held | if jump && frame % 2 == 0 { A } else { 0 });
    }
    panic!("stuck at {:?} on the way to {to}", game.at(PLAYER));
}

#[test]
fn starts_as_written() {
    let mut game = game();
    game.play(10, 0);
    assert_eq!(game.at(PLAYER), (16.0, 88.0));
    assert_eq!(game.text(0), "COINS 0  LIVES 3");
}

/// Falling in the gap costs a life, and losing the last one starts the game over.
#[test]
fn lives_run_out() {
    let mut game = game();
    walk(&mut game, 66.0, &[24.0]); // onto the first ledge, for its two coins
    assert_eq!(game.shared("coins"), 2.0);
    for lives in [2.0, 1.0, 3.0] {
        for _ in 0..400 {
            if game.at(PLAYER).0 < 140.0 {
                game.play(1, RIGHT);
            } else {
                break;
            }
        }
        game.play(60, 0);
        assert_eq!((room(&game), game.shared("lives")), (MEADOW, lives));
    }
    assert_eq!(game.shared("coins"), 0.0);
    assert_eq!(game.text(0), "COINS 0  LIVES 3");
}

#[test]
fn the_lift_goes_up_and_down() {
    let mut game = game();
    let heights: Vec<f64> = (0..200)
        .map(|_| {
            game.play(1, 0);
            game.at(LIFT).1
        })
        .collect();
    let lowest = heights.iter().copied().fold(0.0, f64::max);
    let highest = heights.iter().copied().fold(200.0, f64::min);
    assert_eq!((highest, lowest), (56.0, 88.0));
}

/// From the first room to the coins of the second, and back out.
#[test]
fn can_be_played_through() {
    let mut game = game();
    walk(&mut game, 360.0, &[124.0, 186.0]);
    game.play(80, 0); // to land
    assert_eq!((game.at(PLAYER).1, game.shared("lives")), (88.0, 3.0));
    assert!(BEETLES.iter().any(|beetle| !game.is_live(*beetle)), "no beetle was squashed");
    game.play(1, UP);
    game.play(5, 0);
    assert_eq!(room(&game), CAVE);

    // Up both ledges, over the spikes and to the door.
    let coins = game.shared("coins");
    walk(&mut game, 30.0, &[17.0]);
    game.play(40, 0);
    assert_eq!(game.at(PLAYER).1, 72.0);
    walk(&mut game, 78.0, &[34.0]);
    game.play(40, 0);
    assert_eq!((game.at(PLAYER).1, game.shared("coins")), (56.0, coins + 3.0));
    walk(&mut game, 104.0, &[]);
    game.play(40, 0);
    game.play(1, UP);
    game.play(5, 0);
    assert_eq!((room(&game), game.shared("lives")), (MEADOW, 3.0));
}

#[test]
fn spikes_hurt() {
    let mut game = game();
    walk(&mut game, 360.0, &[124.0, 186.0]);
    game.play(80, 0);
    game.play(1, UP);
    game.play(5, 0);
    game.play(12, RIGHT);
    assert_eq!((room(&game), game.shared("lives")), (CAVE, 2.0));
}
