//! Tests that fly each of the other planes.

use crate::pilot::*;

/// What a pilot knows by heart: how fast to pull back, to climb and to land, all in knots, and the power for a
/// landing.
struct Plane {
    number: u16,
    rotate: f32,
    climb: f32,
    land: f32,
    power: f32,
}
const BEACHCOMBER: Plane = Plane { number: 1, rotate: 80.0, climb: 110.0, land: 98.0, power: 0.42 };
const LEARNT: Plane = Plane { number: 2, rotate: 125.0, climb: 180.0, land: 127.0, power: 0.32 };
const BORING_737: Plane = Plane { number: 3, rotate: 140.0, climb: 210.0, land: 138.0, power: 0.27 };
const BORING_747: Plane = Plane { number: 4, rotate: 145.0, climb: 230.0, land: 150.0, power: 0.28 };

/// Where the record of a plane has its wheels, in bytes: as in planes.asm.
const P_LEGS: u32 = 24 + 172;

/// Take off by the numbers. The wheels go up by themselves.
fn take_off(plane: &Plane) {
    let mut pilot = Pilot::flying_a(plane.number, 0, 1);
    pilot.set("traffic_pause", 1);
    pilot.hold(0, [0, 0], 20);
    pilot.set("late", 0);
    let start = pilot.on_course();
    while pilot.number("above_ground") < 160.0 {
        let knots = pilot.number("knots");
        if knots < plane.rotate {
            pilot.hold(R2, [0, 0], 4);
        } else {
            pilot.steer((0.13 + (knots - plane.climb) * 0.003).clamp(0.09, 0.22), 0.0, 1.0, 4);
        }
        assert_eq!(pilot.broken(), "");
        assert!(pilot.frames < 6_000, "it does not climb");
        if pilot.number("above_ground") < 7.0 {
            assert!((pilot.on_course()[1] - start[1]).abs() < 12.0, "it leaves the runway: {:?}", pilot.on_course());
            assert!(pilot.on_course()[0] - start[0] < 2_600.0, "it needs a longer runway");
        }
    }
    pilot.hold(0, [0, 0], 360);
    assert_eq!(pilot.number("wheels"), 0.0);
    // A turn, and then it holds itself.
    for _ in 0..100 {
        pilot.steer(0.05, 0.4, 0.8, 4);
    }
    let bank = pilot.number("roll_now");
    assert!((bank - 0.4).abs() < 0.1, "{bank}");
    for _ in 0..30 {
        pilot.hold(0, [0, 0], 10);
        assert!((pilot.number("roll_now") - bank).abs() < 0.1 && pilot.number("spin_yaw").abs() < 0.15, "it swings");
    }
    assert_eq!(pilot.broken(), "");
    assert_eq!(pilot.get("late"), 0);
}

/// Land from the approach.
fn land(plane: &Plane) {
    let mut pilot = Pilot::flying_a(plane.number, 1, 1);
    pilot.set("traffic_pause", 1);
    pilot.press(Y);
    pilot.press(Y);
    pilot.set("late", 0);
    let half = f32::from_bits(pilot.long(pilot.strip() + 8)) - 300.0;
    let fast = plane.land / 1.944;
    let flare = fast * 0.17;
    while pilot.get("wheels_down") == 0 {
        let [ahead, right] = pilot.on_course();
        let path = ((-ahead - half) * 0.0524).max(0.0);
        let legs = pilot.long(pilot.long(pilot.at("plane")) + P_LEGS);
        let height = pilot.number("above_ground") + f32::from_bits(pilot.long(legs + 4));
        if height < 140.0 && pilot.get("time_rate") > 1 {
            pilot.press(Y);
            continue;
        }
        let (sink, power) = if height > flare {
            let slow = plane.land - pilot.number("knots");
            (-fast * 0.0524 + ((path - height) * 0.1).clamp(-1.5, 1.5), plane.power + slow * 0.03)
        } else {
            (-0.5 - height / flare * (fast * 0.0524 - 0.5), 0.0)
        };
        let up = (pilot.number("pitch_now") + (sink - pilot.number("speed_y")) * 0.03).clamp(-0.08, 0.13);
        let bank = (-right * 0.006 - pilot.drift() * 0.07).clamp(-0.3, 0.3);
        pilot.steer(up, bank, power.clamp(0.0, 1.0), 4);
        assert_eq!(pilot.broken(), "");
        assert!(pilot.frames < 9_000, "it never comes down");
    }
    while pilot.number("speed_x").hypot(pilot.number("speed_z")) > 1.0 {
        pilot.hold(if pilot.number("throttle") > 0.0 { L2 | A } else { A }, [0, 0], 4);
        assert_eq!(pilot.broken(), "");
        assert!(pilot.frames < 12_000, "it does not stop");
    }
    assert_eq!(pilot.get("late"), 0);
}

#[test]
fn the_beachcomber_takes_off_and_lands() {
    take_off(&BEACHCOMBER);
    land(&BEACHCOMBER);
}

#[test]
fn the_learnt_takes_off_and_lands() {
    take_off(&LEARNT);
    land(&LEARNT);
}

#[test]
fn the_737_takes_off_and_lands() {
    take_off(&BORING_737);
    land(&BORING_737);
}

#[test]
fn the_747_takes_off_and_lands() {
    take_off(&BORING_747);
    land(&BORING_747);
}

/// The wheels are the pilot's once they have been moved, and then a landing can end without them.
#[test]
fn wheels_can_be_forgotten() {
    let mut pilot = Pilot::flying_a(1, 1, 1);
    pilot.set("traffic_pause", 1);
    assert_eq!(pilot.number("wheel_lever"), 1.0);
    pilot.hold(B, [0, 0], 4);
    pilot.press(B | A);
    assert_eq!([pilot.number("wheel_lever"), pilot.number("brakes")], [0.0, 0.0]);
    pilot.hold(0, [0, 0], 330);
    assert_eq!(pilot.number("wheels"), 0.0);
    // Everybody is told in time.
    while pilot.broken().is_empty() {
        pilot.steer(-0.09, 0.0, 0.0, 4);
        let high = pilot.number("above_ground");
        if (60.0..160.0).contains(&high) && pilot.get("speech_on") == 0 {
            assert_eq!(pilot.shown(1, 2, 28), "THE WHEELS ARE STILL INSIDE!");
        }
        assert!(pilot.frames < 6_000, "it never comes down");
    }
    assert_eq!(pilot.broken(), "THE WHEELS WERE STILL INSIDE");
    // The Sessile's stay where they are.
    let mut pilot = Pilot::flying(1, 1);
    pilot.hold(B, [0, 0], 4);
    pilot.press(B | A);
    assert_eq!(pilot.number("wheel_lever"), 1.0);
}
