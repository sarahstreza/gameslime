//! How objects move, touch and come and go. Expected positions are worked out by hand.

mod common;

use common::{A, DOWN, Game, LEFT, RIGHT, UP, project, room};

/// Objects in a room with a floor whose top is at y = 112.
fn game(shared: &str, objects: &str, rows: &[(usize, &str)], places: &str) -> Game {
    let places: String = places.lines().map(|place| format!("  place {}\n", place.trim())).collect();
    Game::new(&project(shared, &format!("{objects}{}", room(rows, &places))))
}

#[test]
fn objects_move_by_their_speed() {
    let object = "object Ball\n  image Small\n  script\n    on start\n      speed_x = 1.5\n      speed_y = -0.25\n";
    let mut game = game("", object, &[(1, "#...............")], "Ball 20 40");
    let (x, y) = game.at(0);
    game.play(10, 0);
    assert_eq!(game.at(0), (x + 15.0, y - 2.5));
}

#[test]
fn a_walker_goes_every_way_and_stops_at_walls() {
    let object = "object Hero\n  image Small\n  behavior walker speed=1.5\n";
    let mut game = game("", object, &[(5, "........##......")], "Hero 40 40");
    game.play(4, RIGHT | DOWN);
    assert_eq!(game.at(0), (46.0, 46.0));
    game.play(4, LEFT | UP);
    assert_eq!(game.at(0), (40.0, 40.0));
    game.play(60, RIGHT); // the wall starts at x = 64
    assert_eq!(game.at(0), (56.0, 40.0));
    game.play(200, LEFT); // the side of the room is a wall too
    assert_eq!(game.at(0).0, 0.0);
    game.play(200, DOWN);
    assert_eq!(game.at(0), (0.0, 104.0));
}

#[test]
fn a_platformer_falls_lands_and_jumps() {
    let script = "  script\n    on update\n      ground = on_ground\n      ceiling = max(ceiling, hit_ceiling)\n";
    let object = format!("object Hero\n  image Small\n  behavior platformer speed=1 jump=3 gravity=0.25\n{script}");
    let shared = "  variable ground = 0\n  variable ceiling = 0\n";
    let mut open = game(shared, &object, &[], "Hero 40 60");
    open.play(60, 0);
    assert_eq!((open.at(0), open.shared("ground")), ((40.0, 104.0), 1.0));
    // Speeds are -2.75, -2.5 and so on, so it rises 2.75 + 2.5 + ... + 0.25 = 16.5 pixels.
    open.play(1, A);
    assert_eq!(open.at(0).1, 104.0 - 2.75);
    open.play(10, A);
    assert_eq!(open.at(0).1, 104.0 - 16.5);
    assert_eq!(open.shared("ground"), 0.0);
    open.play(60, A); // holding the button does not jump again
    assert_eq!((open.at(0).1, open.shared("ceiling")), (104.0, 0.0));

    // With a ceiling whose bottom is at y = 96, it rises no higher than that.
    let mut low = game(shared, &object, &[(11, "################")], "Hero 40 104");
    low.play(5, 0);
    low.play(1, A);
    let highest = (0..20)
        .map(|_| {
            low.play(1, 0);
            low.at(0).1
        })
        .fold(200.0, f64::min);
    assert_eq!((highest, low.shared("ceiling")), (96.0, 1.0));
}

#[test]
fn a_ledge_stops_only_what_falls_on_it() {
    let object = "object Hero\n  image Small\n  behavior platformer jump=4 gravity=0.25\n";
    // The top of the ledge is at y = 88, and the hero stands under it.
    let mut game = game("", object, &[(11, "....=====.......")], "Hero 40 104");
    game.play(5, 0);
    assert_eq!(game.at(0).1, 104.0);
    game.play(1, A);
    game.play(80, 0);
    assert_eq!(game.at(0).1, 80.0);
}

#[test]
fn a_patrol_turns_at_walls_and_drops() {
    let object = "object Bug\n  image Small\n  behavior patrol speed=1 gravity=0.25\n";
    // It walks on a ledge from x = 32 to 80, then on one with a wall at x = 64.
    let mut drop = game("", object, &[(8, "....######......")], "Bug 40 56");
    let mut walled = game("", object, &[(7, "........#......."), (8, "....######......")], "Bug 40 56");
    let range = |game: &mut Game| {
        let xs: Vec<f64> = (0..200)
            .map(|_| {
                game.play(1, 0);
                game.at(0).0
            })
            .collect();
        assert_eq!(game.at(0).1, 56.0);
        (xs.iter().copied().fold(200.0, f64::min), xs.iter().copied().fold(0.0, f64::max))
    };
    assert_eq!(range(&mut drop), (32.0, 72.0));
    assert_eq!(range(&mut walled), (32.0, 56.0));

    let falls = object.replace("gravity=0.25", "gravity=0.25 edges=fall");
    let mut falls = game("", &falls, &[(8, "....######......")], "Bug 40 56");
    falls.play(100, 0);
    assert_eq!(falls.at(0).1, 104.0);
}

/// Fast things do not go through walls.
#[test]
fn nothing_passes_a_wall() {
    let script = "  script\n    on update\n      speed_x = 200\n      wall = max(wall, hit_wall)\n";
    let object = format!("object Ball\n  image Small\n  behavior falls\n{script}");
    let mut game =
        game("  variable wall = 0\n", &object, &[(12, "...........#...."), (13, "...........#....")], "Ball 8 100");
    game.play(30, 0);
    assert_eq!((game.at(0).0, game.shared("wall")), (80.0, 1.0));
}

#[test]
fn solid_objects_stop_others() {
    let objects = "object Hero\n  image Small\n  behavior platformer speed=1 jump=4 gravity=0.25
object Crate\n  image Big\n  behavior solid\n";
    let mut game = game("", objects, &[], "Crate 60 96\nHero 20 104");
    game.play(80, RIGHT);
    assert_eq!(game.at(1), (52.0, 104.0));
    game.play(1, RIGHT | A);
    game.play(15, RIGHT);
    game.play(40, 0);
    assert_eq!(game.at(1).1, 88.0); // on top of it
    game.play(100, LEFT);
    game.play(80, RIGHT);
    assert_eq!(game.at(1), (52.0, 104.0));
}

#[test]
fn a_solid_object_carries_what_stands_on_it() {
    let objects = "object Hero\n  image Small\n  behavior platformer gravity=0.25
object Lift
  image Big
  behavior solid
  script
    on update
      speed_x = 0.5
      if every(64)
        up = 1 - up
      if up == 1
        speed_y = -0.5
      else
        speed_y = 0.5
";
    for places in ["Lift 20 60\nHero 24 52", "Hero 24 52\nLift 20 60"] {
        let mut game = game("", objects, &[], places);
        let (lift, hero) = if places.starts_with("Lift") { (0, 1) } else { (1, 0) };
        game.play(5, 0);
        for _ in 0..120 {
            game.play(1, 0);
            let ((lift_x, lift_y), (x, y)) = (game.at(lift), game.at(hero));
            assert_eq!((x - lift_x.floor(), y), (4.0, lift_y.floor() - 8.0), "{places}");
        }
    }
}

#[test]
fn touching_starts_once_and_can_start_again() {
    let objects = "object Hero
  image Small
  behavior walker speed=1
  script
    on touch Gem
      touches += 1
      gem_x = other.x
    on update
      inside = touching(Gem)
object Gem
  image Small
";
    let shared = "  variable touches = 0\n  variable gem_x = 0\n  variable inside = 0\n";
    let mut game = game(shared, objects, &[], "Hero 40 40\nGem 60 40\nGem 20 40");
    game.play(12, RIGHT); // x = 52 is side by side, which does not overlap
    assert_eq!((game.shared("touches"), game.shared("inside")), (0.0, 0.0));
    game.play(5, RIGHT);
    assert_eq!((game.shared("touches"), game.shared("inside"), game.shared("gem_x")), (1.0, 1.0, 60.0));
    game.play(10, LEFT);
    assert_eq!((game.shared("touches"), game.shared("inside")), (1.0, 0.0));
    game.play(10, RIGHT);
    assert_eq!(game.shared("touches"), 2.0);
    game.play(40, LEFT);
    assert_eq!((game.shared("touches"), game.shared("gem_x")), (3.0, 20.0));
}

#[test]
fn solid_things_are_touched_from_beside_them() {
    let objects = "object Hero
  image Small
  behavior platformer speed=1 jump=4 gravity=0.25
  script
    on touch Crate
      crate += 1
    on touch Ledge
      ledge += 1
      set_tile(other.x, other.y, none)
object Crate
  image Small
  behavior solid
";
    let shared = "  variable crate = 0\n  variable ledge = 0\n";
    let mut game = game(shared, objects, &[(12, "..=.............")], "Hero 40 104\nCrate 64 104");
    game.play(30, RIGHT);
    assert_eq!((game.at(0).0, game.shared("crate")), (56.0, 1.0));
    game.play(33, LEFT); // under the ledge at x = 16 to 24, whose bottom is at y = 104
    assert_eq!(game.shared("ledge"), 1.0);
}

#[test]
fn every_coin_counts() {
    let object = "object Hero
  image Big
  behavior walker speed=2
  script
    on touch Coin
      coins += 1
      remove(other)
      left = tile_at(other.x, other.y) == Coin
    on update
      inside = touching(Coin)
";
    let shared = "  variable coins = 0\n  variable left = 5\n  variable inside = 0\n";
    let mut game = game(shared, object, &[(4, "....oooo.o......"), (5, "....oooo.o......")], "Hero 8 32");
    game.play(60, RIGHT);
    assert_eq!((game.shared("coins"), game.shared("left"), game.shared("inside")), (10.0, 0.0, 0.0));
}

#[test]
fn objects_come_and_go() {
    let objects = "object Maker
  script
    on start
      timer = 3
    on timer
      spawn(Shot, x + 10, y)
      new.speed_x = 2
      new.power += 5
      made += 1
object Shot
  image Small
  variable power = 1
  script
    on start
      started += power
    on update
      sum = power
    on leave
      left += 1
";
    let shared = "  variable made = 0\n  variable started = 0\n  variable left = 0\n  variable sum = 0\n";
    let mut game = game(shared, objects, &[], "Maker 80 20");
    assert_eq!((game.shared("made"), game.is_live(1)), (0.0, false));
    game.play(3, 0);
    assert_eq!((game.shared("made"), game.shared("started")), (1.0, 1.0));
    game.play(5, 0);
    assert_eq!((game.shared("sum"), game.is_live(1)), (6.0, true));
    game.play(40, 0); // it leaves at x = 128
    assert_eq!((game.shared("left"), game.is_live(1)), (1.0, false));
}

#[test]
fn a_full_room_makes_no_more() {
    let objects = "object Maker
  script
    on update
      spawn(Shot, 40, 40)
      new.power = 3
      total = count(Shot)
object Shot
  variable power = 1
";
    let mut game = game("  variable total = 0\n", objects, &[], "Maker 80 20");
    game.play(100, 0);
    assert_eq!(game.shared("total"), 63.0);
    // What stands in for the 64th is outside the list, and never comes alive.
    assert_eq!(game.byte(game.address("no_object")), 0);
}

#[test]
fn rooms_change_and_keep_shared_variables() {
    let door = "object Door
  variable to_room = Main
  variable size = 1.5
  script
    on start
      visits += 1
      sizes = size
    on update
      if every(5)
        go(to_room)
object Quitter
  script
    on update
      if visits == 3
        restart()
";
    let cave = room(&[], "  place Door 8 8 size=-2.25\n").replace("room Main", "room Cave");
    let sections = format!("{door}{}{cave}", room(&[], "  place Door 8 8 to_room=Cave\n  place Quitter 8 8\n"));
    let mut game = Game::new(&project("  variable visits = 0\n  variable sizes = 0\n", &sections));
    let mut seen = Vec::new();
    for _ in 0..40 {
        let now = (game.byte(game.address("this_level")), game.shared("visits"), game.shared("sizes"));
        if seen.last() != Some(&now) {
            seen.push(now);
        }
        game.play(1, 0);
    }
    assert_eq!(seen[..4], [(1, 1.0, 1.5), (2, 2.0, -2.25), (1, 3.0, 1.5), (1, 1.0, 1.5)]);
}

/// Every object is in place before the first one starts.
#[test]
fn objects_can_name_others_from_the_start() {
    let objects = "object First
  script
    on start
      found = Second.x
      missing = Third.x
      Second.y = 77
object Second
object Third
";
    let game = game("  variable found = 0\n  variable missing = 5\n", objects, &[], "First 8 8\nSecond 90 8");
    assert_eq!((game.shared("found"), game.shared("missing"), game.at(1).1), (90.0, 0.0, 77.0));
}

#[test]
fn images_play_once_through() {
    let sections = "image Blink
  size 8
  speed 3
  colors a=9 b=10
  picture\n"
        .to_string()
        + &"    aaaaaaaa\n".repeat(8)
        + "  picture\n"
        + &"    bbbbbbbb\n".repeat(8)
        + "object Lamp
  image Blink
  script
    on update
      now = frame
      done = finished
      if held(A)
        image = Small
";
    let mut game = game("  variable now = 0\n  variable done = 0\n", &sections, &[], "Lamp 8 8");
    let mut seen = String::new();
    for _ in 0..12 {
        game.play(1, 0);
        seen += &format!("{}{} ", game.shared("now"), game.shared("done"));
    }
    assert_eq!(seen.trim(), "00 10 10 10 01 01 01 11 11 11 01 01");
    game.play(2, A);
    assert_eq!((game.shared("now"), game.shared("done")), (0.0, 0.0));
}

#[test]
fn the_camera_stays_in_the_room() {
    let wide = ".".repeat(40);
    let map: String = std::iter::repeat_n(format!("    {wide}\n"), 20).collect();
    let sections = format!(
        "object Hero\n  image Small\n  behavior walker speed=4\nroom Main\n  follow Hero\n  map\n{map}  place Hero 8 8\n"
    );
    let mut game = Game::new(&project("", &sections));
    let camera = |game: &Game| (game.word(game.address("camera_x")), game.word(game.address("camera_y")));
    assert_eq!(camera(&game), (0, 0));
    game.play(20, RIGHT | DOWN);
    let (x, y) = game.at(0);
    assert_eq!(camera(&game), (x as i16 - 60, y as i16 - 60));
    assert!(x > 60.0 && y > 60.0);
    game.play(100, RIGHT | DOWN);
    assert_eq!(camera(&game), (320 - 128, 160 - 128));
}

#[test]
fn sounds_play_and_end() {
    let object = "object Horn\n  script\n    on update\n      if pressed(A)\n        play(Beep)\n";
    let mut game = game("", object, &[], "Horn 8 8");
    let mut loud = |frames, held| {
        game.machine.take_samples();
        game.play(frames, held);
        game.machine.take_samples().iter().any(|sample| *sample != [0, 0])
    };
    assert!(!loud(10, 0));
    assert!(loud(3, A));
    assert!(loud(10, 0));
    loud(20, 0);
    assert!(!loud(10, 0));
}

/// A room full of moving things still runs at full speed.
#[test]
fn a_busy_room_keeps_up() {
    let objects = "object Hero
  image Big
  behavior platformer
  script
    on touch Bug
      hits += 1
object Bug
  image Small
  behavior patrol
  script
    on update
      if x > Hero.x and random(100) == 0
        speed_y = -2
";
    let places: Vec<String> = (0..30).map(|i| format!("Bug {} {}", 8 + i % 10 * 11, 60 + i / 10 * 12)).collect();
    let shared = "  variable hits = 0\n";
    let mut game = game(shared, objects, &[], &format!("Hero 60 90\n{}", places.join("\n")));
    let frames = |game: &Game| game.word(game.address("frames_here"));
    let before = frames(&game);
    game.play(60, RIGHT);
    assert_eq!(frames(&game) - before, 60);
    assert!(game.shared("hits") > 0.0);
}
