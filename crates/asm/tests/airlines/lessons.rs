//! Flies every lesson by what it says, and checks what the logbook keeps.

use super::guide::dial;
use super::pilot::*;
use super::radio::Talk;

/// Bytes for a lesson and for one of its steps, and where the lesson says where its steps are.
const LESSON: u32 = 52;
const STEPS: u32 = 8;
const ONE_STEP: u32 = 20;

/// Begin a lesson from the menu. The first one has the number 0.
fn lesson(number: u16) -> Pilot {
    let mut pilot = Pilot::new();
    pilot.hold(0, [0, 0], 20);
    pilot.press(START);
    pilot.press(Y);
    assert_eq!([pilot.stage(), &pilot.shown(2, 3, 13)], ["lessons_page", "SHORT LESSONS"]);
    for _ in 0..number {
        pilot.press(DOWN);
    }
    pilot.press(A);
    assert_eq!([pilot.stage(), &pilot.broken()], ["play", ""]);
    assert_eq!(pilot.get("lesson"), number + 1);
    pilot.hold(0, [0, 0], 40);
    pilot.set("late", 0);
    pilot
}

fn label(pilot: &Pilot, name: &str) -> u32 {
    pilot.map.labels.iter().find(|(_, _, label)| label == name).unwrap().1
}

/// Which step is it now? The first one is 0.
fn step(pilot: &Pilot) -> u32 {
    let steps = pilot.long(label(pilot, "lessons") + u32::from(pilot.get("lesson") - 1) * LESSON + STEPS);
    (pilot.long(pilot.at("lesson_step")) - steps) / ONE_STEP
}

/// Do something until one step is done.
fn through(pilot: &mut Pilot, number: u32, seconds: u64, mut act: impl FnMut(&mut Pilot)) {
    let from = pilot.frames;
    assert_eq!(step(pilot), number);
    while pilot.stage() == "play" && step(pilot) == number {
        act(pilot);
        assert_eq!(pilot.broken(), "");
        let seen = ["knots", "above_ground", "pitch_now", "roll_now"].map(|name| pilot.number(name));
        assert_eq!(pilot.get("late"), 0, "step {number}: {seen:?} {}", pilot.get("longest_work"));
        assert!(pilot.frames < from + seconds * 60, "step {number} is never done: {seen:?}");
    }
}

/// Turn to a magnetic heading, and climb or sink with so many meters a second.
fn turn(pilot: &mut Pilot, heading: f32, climb: f32, power: f32) {
    let now = pilot.word(pilot.at("plane_angles") + 2).wrapping_sub(pilot.get("north_here"));
    let to = ((heading / 360.0 * 65_536.0) as i32 as u16).wrapping_sub(now).cast_signed();
    let bank = (f32::from(to) / 65_536.0 * 9.0).clamp(-0.4, 0.4);
    let up = (pilot.number("pitch_now") + (climb - pilot.number("speed_y")) * 0.03).clamp(-0.12, 0.2);
    pilot.steer(up, bank, power, 4);
}

fn praised(pilot: &Pilot, bonus: bool) {
    assert_eq!([pilot.stage(), &pilot.shown(7, 6, 17)], ["praise", "DONE. WELL FLOWN!"]);
    assert_eq!(
        pilot.get("bonus_got"),
        u16::from(bonus),
        "lesson {}: {}",
        pilot.get("lesson"),
        pilot.number("worst_touch")
    );
    assert_eq!(pilot.get("late"), 0);
}

#[test]
fn the_stick_and_then_a_takeoff() {
    let mut pilot = lesson(0);
    let own = [pilot.get("start_chosen"), pilot.get("plane_chosen")];
    through(&mut pilot, 0, 10, |pilot| pilot.hold(0, [0, 0], 4));
    assert_eq!(pilot.shown(1, 2, 11), "HOLD R2 UNT");
    through(&mut pilot, 1, 5, |pilot| pilot.hold(R2, [0, 0], 4));
    through(&mut pilot, 2, 10, |pilot| pilot.steer(0.15, 0.0, 1.0, 4));
    through(&mut pilot, 3, 90, |pilot| pilot.steer(0.13, 0.0, 1.0, 4));
    // More than it asks for, which is its bonus.
    through(&mut pilot, 4, 20, |pilot| {
        let bank = if pilot.get("bonus_got") == 0 { -1.4 } else { -0.4 };
        pilot.steer(0.05, bank, 1.0, 4);
    });
    through(&mut pilot, 5, 20, |pilot| pilot.steer(0.05, 0.4, 0.8, 4));
    through(&mut pilot, 6, 90, |pilot| turn(pilot, 180.0, 0.0, 0.7));
    through(&mut pilot, 7, 120, |pilot| pilot.steer(-0.07, 0.0, 0.3, 4));
    praised(&pilot, true);
    assert_eq!(pilot.shown(9, 6, 19), "AND WITH THE BONUS!");
    pilot.hold(0, [0, 0], 60);
    pilot.press(A);

    assert_eq!([pilot.get("lesson"), pilot.get("start_chosen")], [2, 0]);
    pilot.hold(0, [0, 0], 40);
    pilot.set("late", 0);
    through(&mut pilot, 0, 10, |pilot| pilot.hold(R2, [0, 0], 4));
    through(&mut pilot, 1, 40, |pilot| pilot.steer(0.0, 0.0, 1.0, 4));
    through(&mut pilot, 2, 20, |pilot| pilot.steer(0.12, 0.0, 1.0, 4));
    through(&mut pilot, 3, 90, |pilot| pilot.steer(0.12, 0.0, 1.0, 4));
    through(&mut pilot, 4, 90, |pilot| turn(pilot, 50.0, 2.5, 1.0));
    through(&mut pilot, 5, 90, |pilot| turn(pilot, 50.0, 2.5, 1.0));
    praised(&pilot, false);
    // One may fly on, and that has no more steps.
    pilot.hold(0, [0, 0], 60);
    pilot.press(Y);
    pilot.hold(0, [0, 0], 120);
    assert_eq!([pilot.stage(), pilot.shown(7, 6, 17).trim()], ["play", ""]);
    assert_eq!(pilot.long(pilot.at("lesson_step")), 0);
    // Back in the menu, all is as it was chosen before.
    pilot.press(START);
    pilot.press(B);
    assert_eq!([pilot.get("lesson"), pilot.get("lessons_done"), pilot.get("bonuses_done")], [0, 3, 1]);
    assert_eq!([pilot.get("start_chosen"), pilot.get("plane_chosen")], [0, 0]);
    assert_ne!(own, [0, 0]);
    pilot.press(START);
    pilot.press(Y);
    assert_eq!([pilot.get("lesson_item"), pilot.stage().len() as u16], [2, 12]);
    assert_eq!([pilot.shown(5, 27, 11), pilot.shown(7, 27, 11)], ["DONE  BONUS", "DONE       "]);
}

#[test]
fn a_landing_that_is_kept() {
    let mut pilot = lesson(2);
    assert_eq!(pilot.get("start_chosen"), 1);
    pilot.land();
    (0..2).for_each(|more| through(&mut pilot, more, 30, |pilot| pilot.hold(0, [0, 0], 4)));
    let soft = pilot.number("worst_touch") <= 150.0;
    praised(&pilot, soft);
    // It is all in save RAM, and without what the lesson had set.
    let mut again = Pilot::new();
    again.machine.load_save(pilot.machine.save());
    again.hold(0, [0, 0], 20);
    let kept = ["lessons_done", "bonuses_done", "start_chosen", "landings", "ports_seen"].map(|name| again.get(name));
    assert_eq!(kept, [4, u16::from(soft) << 2, 0, 1, 1]);
    assert_eq!(again.long(again.at("air_time")), pilot.long(pilot.at("air_time")));
}

#[test]
fn a_stall_by_hand() {
    let mut pilot = lesson(3);
    assert_eq!(pilot.get("helped"), 0);
    // From the start again is still the same lesson.
    pilot.hold(0, [0, 0], 400);
    assert_eq!(step(&pilot), 1);
    pilot.again(0, 0);
    assert_eq!([pilot.get("lesson"), pilot.get("helped"), step(&pilot) as u16], [4, 0, 0]);
    pilot.hold(0, [0, 0], 40);
    pilot.set("late", 0);
    through(&mut pilot, 0, 10, |pilot| pilot.steer(0.05, 0.0, 0.6, 4));
    through(&mut pilot, 1, 10, |pilot| pilot.hold(L2, [0, 0], 4));
    // Slower and slower, with the nose up.
    through(&mut pilot, 2, 60, |pilot| pilot.steer(0.25, 0.0, 0.0, 4));
    through(&mut pilot, 3, 40, |pilot| pilot.steer(-0.12, 0.0, 1.0, 4));
    let mut out = 0;
    through(&mut pilot, 4, 30, |pilot| {
        out += 1;
        if out < 4 {
            pilot.hold(B | RIGHT, [0, 0], 4);
            pilot.hold(B, [0, 0], 4);
        }
        pilot.steer(0.0, 0.0, 0.7, 4);
    });
    through(&mut pilot, 5, 60, |pilot| {
        let slow = 57.0 - pilot.number("knots");
        pilot.steer((0.02 - slow * 0.008).clamp(-0.15, 0.15), 0.0, 0.65, 4);
    });
    through(&mut pilot, 6, 30, |pilot| {
        pilot.hold(B | LEFT, [0, 0], 4);
        pilot.hold(B, [0, 0], 4);
        pilot.steer(-0.03, 0.0, 1.0, 4);
    });
    through(&mut pilot, 7, 60, |pilot| pilot.steer(-0.05, 0.0, 1.0, 4));
    assert_eq!(pilot.stage(), "praise");
    assert_eq!(pilot.get("late"), 0);
}

#[test]
fn four_turns_around_the_airport() {
    let mut pilot = lesson(4);
    while pilot.number("knots") < 55.0 {
        pilot.steer(0.0, 0.0, 1.0, 4);
    }
    through(&mut pilot, 0, 90, |pilot| pilot.steer(0.12, 0.0, 1.0, 4));
    through(&mut pilot, 1, 60, |pilot| turn(pilot, 80.0, 3.0, 1.0));
    through(&mut pilot, 2, 60, |pilot| turn(pilot, 350.0, 2.0, 0.9));
    let level = |pilot: &Pilot| ((340.0 - pilot.number("above_ground")) * 0.05).clamp(-2.0, 2.0);
    through(&mut pilot, 3, 180, |pilot| turn(pilot, 350.0, level(pilot), 0.65));
    through(&mut pilot, 4, 60, |pilot| turn(pilot, 260.0, -2.0, 0.4));
    through(&mut pilot, 5, 60, |pilot| turn(pilot, 170.0, -2.0, 0.4));
    pilot.land();
    (0..2).for_each(|more| through(&mut pilot, 6 + more, 30, |pilot| pilot.hold(0, [0, 0], 4)));
    let soon = pilot.number("strip_past") <= 244.0;
    assert_ne!(pilot.long(pilot.at("strip_found")), 0, "it is not on the runway");
    praised(&pilot, soon);
}

#[test]
fn a_radio_and_three_frequencies() {
    let mut talk = Talk { pilot: lesson(5), heard: Vec::new() };
    talk.wait();
    assert_eq!(step(&talk.pilot), 0);
    talk.tune("121.900 BOEING GROUND");
    talk.pilot.hold(0, [0, 0], 8);
    assert_eq!(step(&talk.pilot), 2);
    talk.choose("READY TO TAXI");
    talk.wait();
    talk.pilot.hold(0, [0, 0], 8);
    assert_eq!(step(&talk.pilot), 3);
    talk.taxi();
    talk.tune("120.600 BOEING TOWER");
    talk.choose("READY FOR DEPARTURE");
    talk.wait();
    talk.pilot.hold(0, [0, 0], 8);
    assert_eq!(step(&talk.pilot), 5);
    talk.taxi();
    talk.take_off();
    through(&mut talk.pilot, 5, 60, |pilot| pilot.steer(0.12, 0.0, 1.0, 4));
    praised(&talk.pilot, false);
}

#[test]
fn an_autopilot_and_a_beam_in_the_clouds() {
    let mut pilot = lesson(6);
    pilot.hold(0, [0, 0], 120);
    dial(&mut pilot, "AUTOPILOT", A, 1);
    pilot.hold(0, [0, 0], 8);
    assert_eq!(step(&pilot), 1);
    pilot.press(B);
    through(&mut pilot, 1, 240, |pilot| {
        let slow = 65.0 - pilot.number("knots");
        let power = 0.35 + slow * 0.03;
        let levers = if pilot.number("throttle") < power { R2 } else { L2 };
        pilot.hold(levers, [0, 0], 2);
        pilot.hold(0, [0, 0], 2);
    });
    pilot.land();
    (0..2).for_each(|more| through(&mut pilot, 2 + more, 30, |pilot| pilot.hold(0, [0, 0], 4)));
    praised(&pilot, false);
    assert_ne!(pilot.get("firsts") & 1 << 3, 0, "it does not know that this was out of the clouds");
}

#[test]
fn a_747_into_the_sunset() {
    let mut pilot = lesson(7);
    assert_eq!([pilot.get("plane_chosen"), pilot.get("time_chosen")], [4, 1]);
    through(&mut pilot, 0, 10, |pilot| pilot.hold(R2, [0, 0], 4));
    let climb = |pilot: &mut Pilot| {
        let up = if pilot.number("knots") < 145.0 { 0.0 } else { 0.13 + (pilot.number("knots") - 230.0) * 0.003 };
        pilot.steer(up.clamp(0.0, 0.2), 0.0, 1.0, 4);
    };
    (1..4).for_each(|number| through(&mut pilot, number, 180, climb));
    through(&mut pilot, 4, 240, |pilot| turn(pilot, 270.0, 3.0, 1.0));
    through(&mut pilot, 5, 180, |pilot| turn(pilot, 270.0, 5.0, 1.0));
    praised(&pilot, false);
    // The last one leads back to the list.
    pilot.hold(0, [0, 0], 60);
    pilot.press(A);
    assert_eq!([pilot.stage(), &pilot.shown(19, 3, 13)], ["lessons_page", "8 THE BIG ONE"]);
    assert_eq!(pilot.get("plane_chosen"), 0);
}

/// Whatever is new after a landing gets a line, and only once.
#[test]
fn the_logbook_knows_what_is_new() {
    let mut pilot = Pilot::flying(1, 1);
    pilot.again(2, 0);
    pilot.set("late", 0);
    pilot.land();
    assert_eq!(pilot.get("firsts") & 1, 1, "it was at night");
    let news = |pilot: &mut Pilot| {
        let mut lines = Vec::new();
        while pilot.get("report_time") > 0 {
            let line = pilot.shown(15, 7, 33).trim().to_string();
            if lines.last() != Some(&line) {
                lines.push(line);
            }
            pilot.hold(0, [0, 0], 4);
        }
        lines
    };
    let lines = news(&mut pilot);
    let wanted = ["FIRST TIME: AT NIGHT", "A NEW AIRPORT. NUMBER   1", "YOUR FIRST LANDING WITH THIS ONE"];
    assert!(wanted.iter().all(|line| lines.iter().any(|said| said == line)), "{lines:?}");
    assert_eq!([pilot.get("late"), pilot.get("news")], [0, 0]);
    pilot.again(2, 0);
    pilot.land();
    let lines = news(&mut pilot);
    assert!(!lines.iter().any(|line| line.contains("NIGHT") || line.contains("NEW AIRPORT")), "{lines:?}");
    // The page, and the map.
    pilot.press(START);
    pilot.press(B);
    pilot.press(START);
    pilot.press(L);
    assert_eq!([pilot.stage(), &pilot.shown(18, 1, 10)], ["logbook_page", "+ AT NIGHT"]);
    assert_eq!([pilot.shown(5, 1, 16), pilot.shown(7, 1, 16)], ["LANDINGS       2", "AIRPORTS       1"]);
    assert_eq!(pilot.shown(10, 1, 17), "SESSILE 172     2");
    pilot.press(B);
    assert_eq!(pilot.stage(), "menu");
    pilot.press(X);
    pilot.hold(0, [0, 0], 20);
    assert_eq!([pilot.shown(26, 1, 4), pilot.shown(26, 29, 10)], ["KBFI", "BEEN THERE"]);
}
