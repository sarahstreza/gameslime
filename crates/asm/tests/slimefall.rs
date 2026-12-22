//! Plays `games/slimefall.asm` next to a model of its rules, and compares the two after every
//! piece. The tests see only what a player does: the sprites, the text and the save.

mod common;

use common::game;
use slime_core::Machine;
use slime_core::machine::Sleep;

const DOWN: u16 = 2;
const LEFT: u16 = 4;
const RIGHT: u16 = 8;
const A: u16 = 16;
const B: u16 = 32;
const X: u16 = 64;
const L: u16 = 256;
const START: u16 = 1024;
const SELECT: u16 = 2048;

const COLUMNS: i32 = 10;
const ROWS: i32 = 18;

/// The pieces in order, after 0 to 3 turns clockwise. Rows are separated by spaces.
const SHAPES: [[&str; 4]; 9] = [
    [".... ####", "..#. ..#. ..#. ..#.", ".... .... ####", ".#.. .#.. .#.. .#.."],
    [".##. .##."; 4],
    [".#. ###", ".#. .## .#.", "... ### .#.", ".#. ##. .#."],
    [".## ##.", ".#. .## ..#", "... .## ##.", "#.. ##. .#."],
    ["##. .##", "..# .## .#.", "... ##. .##", ".#. ##. #.."],
    ["#.. ###", ".## .#. .#.", "... ### ..#", ".#. .#. ##."],
    ["..# ###", ".#. .#. .##", "... ### #..", "##. .#. .#."],
    ["... ###", ".#. .#. .#.", "... ###", ".#. .#. .#."],
    [".#. .##", ".## .#.", ".## ..#", "..# .##"],
];

type Cells = Vec<(i32, i32)>;

/// The cells of a piece in its box, as columns and rows, sorted by row.
fn shape(piece: usize, turn: usize) -> Cells {
    let rows = (0..).zip(SHAPES[piece - 1][turn % 4].split(' '));
    rows.flat_map(|(y, row)| (0..).zip(row.chars()).filter(|(_, c)| *c == '#').map(move |(x, _)| (x, y))).collect()
}

/// Cells moved so that the leftmost is in column 0 and the highest in row 0.
fn normal(cells: &Cells) -> Cells {
    let left = cells.iter().map(|cell| cell.0).min().unwrap();
    let top = cells.iter().map(|cell| cell.1).min().unwrap();
    cells.iter().map(|(x, y)| (x - left, y - top)).collect()
}

/// A console playing the game.
struct Player {
    machine: Machine,
}

impl Player {
    /// At the title, with these scores in the save.
    fn new(scores: &[u32]) -> Player {
        let mut machine = Machine::new(game("slimefall"));
        if !scores.is_empty() {
            let mut save = b"SF".to_vec();
            save.extend(scores.iter().flat_map(|score| format!("{score:06}").into_bytes()).map(|digit| digit - b'0'));
            save.resize(8192, 0);
            machine.load_save(&save);
        }
        machine.run_frames(5).unwrap();
        Player { machine }
    }

    /// A game that starts after `wait` more frames, which decides the pieces.
    fn started(wait: u32, level: u32) -> Player {
        let mut player = Player::new(&[]);
        player.wait(wait);
        (1..level).for_each(|_| player.tap(RIGHT));
        player.tap(A);
        player
    }

    fn frame(&mut self, held: u16) {
        self.machine.set_pad(0, Some(held));
        self.machine.run_frames(1).unwrap_or_else(|report| panic!("frame {}: {report}", self.machine.frame()));
        // The frame ends as line 0 is about to be drawn.
        assert_eq!(self.machine.cpu.sleep, Sleep::UntilVblank, "frame {} took too long", self.machine.frame());
    }

    fn wait(&mut self, frames: u32) {
        (0..frames).for_each(|_| self.frame(0));
    }

    fn tap(&mut self, button: u16) {
        self.frame(button);
        self.frame(0);
    }

    /// A sprite's left edge, top edge and color offset, if it is on.
    fn sprite(&self, number: u16) -> Option<(i32, i32, u8)> {
        let byte = |offset| self.machine.peek(0xF000 + number * 8 + offset).unwrap();
        (byte(4) & 1 == 1).then(|| (i32::from(byte(0) as i8), i32::from(byte(1) as i8), byte(5)))
    }

    /// The piece in 4 sprites, 1-9, and its cells on the board.
    fn piece(&self, first: u16) -> Option<(usize, Cells)> {
        let sprites: Vec<_> = (first..first + 4).filter_map(|number| self.sprite(number)).collect();
        let cells = sprites.iter().map(|&(x, y, _)| ((x - 5).div_euclid(7), y.div_euclid(7))).collect();
        sprites.first().map(|&(_, _, color)| (usize::from((color - 80) / 16), cells))
    }

    fn falling(&self) -> Option<(usize, Cells)> {
        self.piece(184)
    }

    fn ghost(&self) -> Cells {
        self.piece(180).unwrap().1
    }

    /// The piece in a preview: 0-2 for the next ones and 3 for the held one.
    fn preview(&self, place: u16) -> Option<usize> {
        self.piece(188 + place * 4).map(|(piece, _)| piece)
    }

    /// Which piece each cell on screen came from, or 0.
    fn board(&self) -> Vec<usize> {
        (0..180).map(|number| self.sprite(number).map_or(0, |(_, _, color)| usize::from((color - 80) / 16))).collect()
    }

    /// A row of the text on screen.
    fn text(&self, row: usize) -> String {
        let map = 0x3000_u16;
        let row = &self.machine.video()[usize::from(map) + row * 64..][..32];
        row.chunks(2).map(|entry| if entry[0] == 0 { ' ' } else { char::from(entry[0]) }).collect()
    }

    /// The number at the right of a row.
    fn number(&self, row: usize) -> u32 {
        let text = self.text(row);
        text[10..].trim_start_matches(|c: char| !c.is_ascii_digit()).parse().unwrap_or_else(|_| panic!("{text:?}"))
    }

    fn saved_scores(&self) -> Vec<u32> {
        let digits = &self.machine.save()[2..32];
        digits.chunks(6).map(|digits| digits.iter().fold(0, |score, digit| score * 10 + u32::from(*digit))).collect()
    }

    /// Wait for the next piece.
    fn next(&mut self) -> usize {
        for _ in 0..60 {
            if let Some((piece, _)) = self.falling() {
                return piece;
            }
            self.frame(0);
        }
        panic!("no piece appeared");
    }

    /// The falling piece's leftmost column.
    fn left(&self) -> i32 {
        self.falling().expect("a falling piece").1.iter().map(|cell| cell.0).min().unwrap()
    }

    /// Turn the falling piece and move it to a column.
    fn aim(&mut self, turns: usize, left: i32) {
        (0..turns).for_each(|_| self.tap(A));
        while self.left() != left {
            self.tap(if self.left() < left { RIGHT } else { LEFT });
        }
    }

    /// Drop pieces where they appear until the game ends and the list of scores shows.
    fn lose(&mut self) -> u32 {
        for _ in 0..40 {
            if self.falling().is_none() {
                self.wait(8);
            }
            if self.falling().is_none() {
                let score = self.number(0);
                self.wait(160);
                assert_eq!(self.text(1), "  BEST SCORES   ");
                return score;
            }
            self.tap(X);
        }
        panic!("the game did not end");
    }
}

/// The rules, without falling or time.
#[derive(Clone)]
struct Model {
    board: Vec<usize>,
    score: u32,
    rows: u32,
    first_level: u32,
}

impl Model {
    fn level(&self) -> u32 {
        self.first_level + self.rows / 10
    }

    fn filled(&self, x: i32, y: i32) -> bool {
        y >= ROWS || (y >= 0 && self.board[(y * COLUMNS + x) as usize] != 0)
    }

    /// Drop cells straight down. Returns how many rows burst, or `None` if any cell is left above the board.
    fn drop(&mut self, piece: usize, cells: &Cells) -> Option<u32> {
        let mut fallen = 0;
        while cells.iter().all(|(x, y)| !self.filled(*x, y + fallen + 1)) {
            fallen += 1;
        }
        for (x, y) in cells {
            let y = y + fallen;
            *self.board.get_mut(usize::try_from(y * COLUMNS + x).ok()?)? = piece;
        }
        let mut kept: Vec<usize> = self.board.chunks(10).filter(|row| row.contains(&0)).flatten().copied().collect();
        let burst = (180 - kept.len()) as u32 / 10;
        kept.splice(0..0, vec![0; burst as usize * 10]);
        self.board = kept;
        self.score += 2 * fallen as u32 + [0, 100, 300, 500, 800][burst as usize] * self.level();
        self.rows += burst;
        Some(burst)
    }

    /// How bad the first columns look: high, uneven or with holes.
    fn cost(&self, columns: i32) -> i32 {
        let heights: Vec<i32> = (0..columns).map(|x| ROWS - (0..=ROWS).find(|y| self.filled(x, *y)).unwrap()).collect();
        let cells = self.board.chunks(10).flat_map(|row| &row[..columns as usize]).filter(|cell| **cell != 0);
        let holes = heights.iter().sum::<i32>() - cells.count() as i32;
        let uneven: i32 = heights.windows(2).map(|pair| (pair[0] - pair[1]).abs()).sum();
        heights.iter().sum::<i32>() * 51 + holes * 36 + uneven * 18
    }

    /// The best turn and left column for a piece. A player who builds up keeps the last column
    /// clear for as long as the board is low, to burst 4 rows at once.
    fn choose(&self, piece: usize, build_up: bool) -> (usize, i32) {
        let low = build_up && self.board[..90].iter().all(|cell| *cell == 0);
        let columns = if low { COLUMNS - 1 } else { COLUMNS };
        let places = (0..4).flat_map(|turn| (0..COLUMNS).map(move |left| (turn, left)));
        let costs = places.filter_map(|(turn, left)| {
            let cells: Cells = normal(&shape(piece, turn)).iter().map(|(x, y)| (x + left, y - 4)).collect();
            if cells.iter().any(|(x, _)| *x >= COLUMNS) {
                return None;
            }
            let mut after = self.clone();
            let burst = after.drop(piece, &cells)?;
            let blocked = low && burst < 4 && cells.iter().any(|(x, _)| *x == COLUMNS - 1);
            Some((after.cost(columns) - 76 * burst as i32 + if blocked { 10_000 } else { 0 }, turn, left))
        });
        costs.min().map(|(_, turn, left)| (turn, left)).expect("somewhere to go")
    }
}

/// Play pieces, checking everything on screen after each. Returns how often each number of rows burst.
fn play(player: &mut Player, model: &mut Model, pieces: u32, build_up: bool) -> [u32; 5] {
    let mut bursts = [0; 5];
    for count in 0..pieces {
        let piece = player.next();
        let (turn, left) = model.choose(piece, build_up);
        // It may fall a little while it turns and moves, so count points from where it is dropped.
        player.aim(turn, left);
        let (_, cells) = player.falling().unwrap();
        assert_eq!(normal(&cells), normal(&shape(piece, turn)), "piece {piece} after {turn} turns");
        let burst = model.drop(piece, &cells).unwrap();
        bursts[burst as usize] += 1;
        player.frame(X);
        player.frame(0);
        // It may have fallen one more row before it was dropped, for no points.
        let missing = model.score - player.number(0);
        assert!(missing == 0 || missing == 2, "{} points instead of {}", player.number(0), model.score);
        model.score -= missing;
        player.wait(if burst > 0 { 45 } else { 10 });
        assert_eq!(player.board(), model.board, "the board after {count} pieces");
        assert_eq!((player.number(1), player.number(2)), (model.level(), model.rows));
    }
    bursts
}

fn model(first_level: u32) -> Model {
    Model { board: vec![0; 180], score: 0, rows: 0, first_level }
}

#[test]
fn a_careful_player_matches_the_rules() {
    let mut player = Player::started(0, 1);
    let mut model = model(1);
    let bursts = play(&mut player, &mut model, 250, false);
    assert!(model.level() >= 5, "level {}", model.level());
    assert!(bursts[1] > 0 && bursts[2] > 0, "{bursts:?}");
}

#[test]
fn a_player_who_builds_up_bursts_four_rows() {
    let mut player = Player::started(3, 2);
    let mut model = model(2);
    let bursts = play(&mut player, &mut model, 200, true);
    assert!(bursts[4] >= 2, "{bursts:?}");
}

#[test]
fn every_piece_turns_both_ways_and_comes_once_in_nine() {
    let mut player = Player::started(7, 1);
    let mut model = model(1);
    let mut seen = Vec::new();
    for _ in 0..18 {
        let piece = player.next();
        seen.push(piece);
        let cells = player.falling().unwrap().1;
        assert!(cells.iter().all(|cell| cell.1 >= 0) && cells.iter().any(|cell| cell.1 == 0), "{piece}: {cells:?}");
        for (button, turns) in [(A, [1, 2, 3, 4]), (B, [3, 2, 1, 0])] {
            for turn in turns {
                player.tap(button);
                let (now, cells) = player.falling().unwrap();
                assert_eq!((now, normal(&cells)), (piece, normal(&shape(piece, turn))), "{turn} turns");
            }
        }
        let (turn, left) = model.choose(piece, false);
        player.aim(turn, left);
        model.drop(piece, &player.falling().unwrap().1).unwrap();
        player.tap(X);
        player.wait(45);
    }
    for nine in seen.chunks(9) {
        let mut nine = nine.to_vec();
        nine.sort();
        assert_eq!(nine, [1, 2, 3, 4, 5, 6, 7, 8, 9]);
    }
}

/// Start games until one begins with a piece.
fn started_with(piece: usize) -> Player {
    (0..100)
        .map(|wait| Player::started(wait, 1))
        .find_map(|mut player| (player.next() == piece).then_some(player))
        .unwrap()
}

#[test]
fn walls_push_a_turning_piece_back() {
    for button in [LEFT, RIGHT] {
        let mut player = started_with(1);
        player.tap(A); // upright
        (0..12).for_each(|_| player.tap(button));
        let edge = if button == LEFT { 0 } else { 9 };
        assert!(player.falling().unwrap().1.iter().all(|cell| cell.0 == edge));
        player.tap(A);
        let columns: Vec<_> = player.falling().unwrap().1.iter().map(|cell| cell.0).collect();
        assert_eq!(columns, if button == LEFT { [0, 1, 2, 3] } else { [6, 7, 8, 9] });
    }
}

#[test]
fn a_held_direction_repeats() {
    let mut player = started_with(2);
    let start = player.left();
    let steps: Vec<i32> = (0..18)
        .map(|_| {
            player.frame(RIGHT);
            player.left() - start
        })
        .collect();
    // At once, after 11 frames, then every 2.
    assert_eq!(steps, [1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 2, 2, 3, 3, 4, 4, 4]);
}

#[test]
fn down_falls_faster_for_a_point_a_row() {
    let mut player = started_with(2);
    let ghost = player.ghost();
    assert_eq!(ghost.iter().map(|cell| cell.1).max(), Some(17));
    (0..20).for_each(|_| player.frame(DOWN));
    let fallen = player.falling().unwrap().1[0].1;
    assert!((9..=11).contains(&fallen), "{fallen} rows in 20 frames");
    // It may have fallen one row by itself.
    assert!([0, 1].contains(&(fallen as u32 - player.number(0))), "{} points for {fallen} rows", player.number(0));
    // It rests for 30 frames on the floor, and a move starts the count again.
    while player.falling().unwrap().1 != ghost {
        player.frame(DOWN);
    }
    player.wait(25);
    player.tap(LEFT);
    player.wait(25);
    assert!(player.board().iter().all(|cell| *cell == 0));
    player.wait(10);
    assert!(player.board().contains(&2));
    assert!([15, 16].contains(&player.number(0)));
}

#[test]
fn moving_cannot_hold_a_piece_up_forever() {
    let mut player = started_with(2);
    let ghost = player.ghost();
    while player.falling().unwrap().1 != ghost {
        player.frame(DOWN);
    }
    let mut moves = 0;
    while player.falling().is_some() {
        player.tap(if moves % 2 == 0 { LEFT } else { RIGHT });
        moves += 1;
        assert!(moves < 40);
    }
    assert!(moves >= 28, "15 moves restart the count, then 30 frames pass: {moves}");
}

#[test]
fn one_piece_can_be_held_until_the_next() {
    let mut player = Player::started(0, 1);
    let first = player.next();
    let (second, third) = (player.preview(0).unwrap(), player.preview(1).unwrap());
    assert_eq!(player.preview(3), None);
    player.tap(L);
    assert_eq!((player.next(), player.preview(3)), (second, Some(first)));
    player.tap(L);
    assert_eq!((player.next(), player.preview(3)), (second, Some(first)), "only once");
    player.tap(X);
    player.wait(10);
    assert_eq!(player.next(), third);
    player.tap(L);
    assert_eq!((player.next(), player.preview(3)), (first, Some(third)));
}

#[test]
fn a_pause_hides_the_jelly_and_stops_time() {
    let mut player = Player::started(0, 1);
    player.next();
    player.tap(X);
    player.wait(20);
    let look =
        |player: &Player| (player.board(), player.falling(), (0..4).map(|i| player.preview(i)).collect::<Vec<_>>());
    let before = look(&player);
    player.tap(START);
    assert_eq!(player.text(6)[..10], *"  PAUSED  ");
    assert_eq!(look(&player), (vec![0; 180], None, vec![None; 4]));
    player.wait(300);
    player.tap(START);
    assert_eq!(player.text(6)[..10], *"          ");
    assert_eq!(look(&player), before);
}

/// The loudest of the next frames' samples.
fn loudest(player: &mut Player, frames: u32) -> u16 {
    player.machine.take_samples();
    player.wait(frames);
    player.machine.take_samples().iter().flatten().map(|sample| sample.unsigned_abs()).max().unwrap()
}

#[test]
fn select_turns_the_music_off_and_the_save_remembers() {
    let mut player = Player::started(0, 1);
    assert!(loudest(&mut player, 120) > 1000);
    player.tap(SELECT);
    assert_eq!(player.text(6)[..10], *"  MUTED   ");
    player.wait(20);
    assert_eq!(loudest(&mut player, 120), 0);

    let mut again = Machine::new(game("slimefall"));
    again.load_save(player.machine.save());
    again.run_frames(5).unwrap();
    let mut player = Player { machine: again };
    player.tap(A);
    player.wait(20);
    assert_eq!(loudest(&mut player, 120), 0);
    player.tap(SELECT);
    assert!(loudest(&mut player, 120) > 1000);
}

#[test]
fn the_best_five_scores_are_kept() {
    let mut player = Player::new(&[]);
    assert_eq!(player.saved_scores(), [0; 5]);
    player.tap(A);
    let score = player.lose();
    assert!(score > 0);
    assert_eq!(player.saved_scores(), [score, 0, 0, 0, 0]);
    assert_eq!(player.text(3), format!("    1 {score:06}    "));

    // The same game again, against better and worse scores.
    let near = [score + 20, score + 10, score, score - 1, 5];
    for (saved, expected) in [
        ([900_000, score + 1, 7, 6, 5], [900_000, score + 1, score, 7, 6]),
        (near, [score + 20, score + 10, score, score, score - 1]),
        ([score + 5; 5], [score + 5; 5]),
        ([4, 3, 2, 1, 0], [score, 4, 3, 2, 1]),
        ([score + 1, score + 1, score + 1, score + 1, 0], [score + 1, score + 1, score + 1, score + 1, score]),
    ] {
        let mut player = Player::new(&saved);
        assert_eq!(player.saved_scores(), saved);
        player.tap(A);
        assert_eq!(player.lose(), score);
        assert_eq!(player.saved_scores(), expected);
        // Back to the title, which shows the best one.
        player.wait(50);
        player.tap(A);
        assert_eq!(player.text(9), format!("   BEST {:06}  ", expected[0]));
    }
}

#[test]
fn a_game_can_start_at_level_10_and_no_higher() {
    let mut player = Player::new(&[]);
    (0..12).for_each(|_| player.tap(RIGHT));
    (0..2).for_each(|_| player.tap(LEFT));
    (0..3).for_each(|_| player.tap(RIGHT));
    player.tap(A);
    player.next();
    assert_eq!(player.number(1), 10);
}
