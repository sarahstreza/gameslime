//! The beacons, the landing beams, and the autopilot that follows them.

use super::pilot::*;

const LOW_CLOUDS: u16 = 5;

/// Open the window's page of the autopilot, light a line, and press something there.
pub fn dial(pilot: &mut Pilot, line: &str, button: u16, times: usize) {
    // It may first say back what a controller waits for.
    while pilot.get("radio_open") == 0 {
        pilot.press(X);
    }
    if pilot.get("pilot_page") == 0 {
        pilot.press(Y);
    }
    for _ in 0..5 {
        let lit = (9..18).step_by(2).find(|row| pilot.shown(*row, 1, 1) == ">").unwrap_or_else(|| {
            panic!("no line is lit in {:#?}", (0..20).map(|row| pilot.shown(row, 0, 40)).collect::<Vec<_>>())
        });
        if pilot.shown(lit, 3, 36).starts_with(line) {
            for _ in 0..times {
                pilot.press(button);
            }
            return;
        }
        pilot.press(DOWN);
    }
    panic!("there is no line {line}");
}

/// What the page says after a word.
fn says(pilot: &Pilot, line: &str) -> String {
    let rows = (9..18).step_by(2).map(|row| pilot.shown(row, 3, 36));
    let found = rows.into_iter().find(|text| text.starts_with(line)).unwrap_or_else(|| panic!("there is no {line}"));
    found[line.len()..].trim().to_string()
}

fn heading(pilot: &Pilot) -> f32 {
    let angle = pilot.word(pilot.at("plane_angles") + 2).wrapping_sub(pilot.get("north_here"));
    f32::from(angle) / 65_536.0 * 360.0
}

/// Move the plane to so many meters before the start of the chosen runway, to its right, and over the sea,
/// and point it somewhere from there, in degrees to the right.
fn put_before(pilot: &mut Pilot, before: f64, right: f64, high: f32, turned: f64) {
    let strip = pilot.strip();
    let ahead = -before - f64::from(f32::from_bits(pilot.long(strip + 8)));
    let (sin, cos) = pilot.course().sin_cos();
    let latitude = f64::from(pilot.long(strip + 4).cast_signed()) * STEP;
    let east = (ahead * sin + right * cos) / latitude.to_radians().cos();
    let north = ahead * cos - right * sin;
    for (name, meters, at) in [("lon", east, 0), ("lat", north, 4)] {
        let to = pilot.long(strip + at).wrapping_add((meters / 111_194.0 / STEP) as i64 as u32);
        pilot.set_long(name, to);
    }
    pilot.set_number("plane_y", high);
    let way = pilot.course() + turned.to_radians();
    // Its three axes, level, and its speed.
    let (sin, cos) = (way.sin() as f32, way.cos() as f32);
    for (name, axis) in
        [("body_right", [cos, 0.0, -sin]), ("body_up", [0.0, 1.0, 0.0]), ("body_ahead", [sin, 0.0, cos])]
    {
        let at = pilot.at(name);
        (at..).zip(axis.into_iter().flat_map(f32::to_le_bytes)).for_each(|(at, byte)| pilot.machine.poke(at, byte));
    }
    let speed = 38.0;
    pilot.set_number("speed_x", sin * speed);
    pilot.set_number("speed_z", cos * speed);
    pilot.hold(0, [0, 0], 8);
}

/// Hold the throttle so that it flies at a speed.
pub fn keep_speed(pilot: &mut Pilot, knots: f32, frames: u64) {
    let wanted = (0.55 + (knots - pilot.number("knots")) * 0.05).clamp(0.0, 1.0);
    let throttle = pilot.number("throttle");
    let held = if throttle < wanted - 0.02 {
        R2
    } else if throttle > wanted + 0.02 {
        L2
    } else {
        0
    };
    pilot.hold(held, [0, 0], frames);
}

#[test]
fn the_autopilot_holds_what_is_set() {
    // With help and without.
    for helped in [1, 0] {
        let mut pilot = Pilot::flying(0, helped);
        pilot.climb_to(250.0);
        pilot.set("late", 0);
        dial(&mut pilot, "HEIGHT", LEFT, 15);
        let feet: f32 = says(&pilot, "HEIGHT: ").split(' ').next().unwrap().parse().unwrap();
        assert_eq!(feet, 1_500.0);
        dial(&mut pilot, "HEADING", LEFT, 8);
        let wanted: f32 = says(&pilot, "HEADING: ").parse().unwrap();
        dial(&mut pilot, "AUTOPILOT", A, 1);
        assert_eq!([pilot.get("pilot_on"), pilot.get("radio_open")], [1, 0]);
        for _ in 0..1_300 {
            keep_speed(&mut pilot, 85.0, 4);
            assert!(pilot.number("roll_now").abs() < 0.5 && pilot.number("knots") > 60.0);
        }
        let check = |pilot: &Pilot| {
            let (high, turned) = (pilot.number("plane_y") / FOOT, heading(pilot) - wanted);
            assert!((high - feet).abs() < 40.0, "it flies {high} feet high");
            assert!(((turned + 540.0) % 360.0 - 180.0).abs() < 2.0, "it flies to {}", heading(pilot));
        };
        check(&pilot);
        let status = pilot.shown(16, 1, 30);
        assert!(status.starts_with(&format!("AP HDG {wanted:03}  1500 FT")), "{status}");
        // Also while time is fast.
        for _ in 0..4 {
            pilot.press(Y);
        }
        assert_eq!(pilot.get("time_rate"), 16);
        for _ in 0..120 {
            keep_speed(&mut pilot, 95.0, 4);
            check(&pilot);
        }
        pilot.press(Y);
        assert_eq!(pilot.get("late"), 0);
        // The stick gets it back.
        pilot.hold(0, [200, 0], 6);
        assert_eq!([pilot.get("pilot_on"), pilot.get("holds_itself")], [0, helped]);
    }
}

#[test]
fn a_beam_leads_down_through_the_clouds() {
    let mut pilot = Pilot::flying(1, 1);
    pilot.again(0, LOW_CLOUDS);
    pilot.hold(0, [0, 0], 10);
    // The beam is received from the start, and the bars lead along it.
    assert_eq!([pilot.get("steer_by"), pilot.get("guiding"), pilot.get("beam_seen")], [2, 1, 1]);
    assert!(pilot.number("beam_off").abs() < 0.01 && pilot.number("glide_off").abs() < 0.004);
    pilot.press(X);
    pilot.press(Y);
    assert!(says(&pilot, "RECEIVE: ").ends_with(" ILS 14R BOEING"), "{}", says(&pilot, "RECEIVE: "));
    // From the side and from below, as a controller would send it.
    let field = f32::from(pilot.word(pilot.port() + 8)) * FOOT;
    put_before(&mut pilot, 9_500.0, 1_200.0, field + 420.0, -30.0);
    dial(&mut pilot, "HEIGHT", RIGHT, 0);
    pilot.set("want_feet", ((field + 420.0) / FOOT / 100.0) as u16);
    pilot.set("wants_set", 2);
    dial(&mut pilot, "AUTOPILOT", A, 1);
    pilot.hold(0, [0, 0], 30);
    pilot.set("late", 0);
    let from = pilot.frames;
    let mut farthest: f32 = 0.0;
    while pilot.get("pilot_on") == 1 {
        keep_speed(&mut pilot, 72.0, 4);
        if pilot.get("on_glide") == 1 {
            let [aside, off] = [pilot.number("beam_aside"), pilot.number("glide_off")];
            farthest = farthest.max(if pilot.number("beam_before") < 3_000.0 { aside.abs() } else { 0.0 });
            assert!(off.abs() < 0.013, "it is {off} beside the glide path");
        }
        assert!(pilot.frames < from + 40_000, "it never gets there");
    }
    let [before, aside, high] = ["beam_before", "beam_aside", "above_ground"].map(|name| pilot.number(name));
    assert!((500.0..1_200.0).contains(&before) && (50.0..62.0).contains(&high), "{before} m before it, {high} m high");
    assert!(farthest < 40.0 && aside.abs() < 15.0, "{farthest} and in the end {aside} m aside");
    assert_eq!(pilot.text(pilot.at("speech")), "200 FEET. THE PLANE IS YOURS: LAND IT.");
    assert_eq!(pilot.get("late"), 0);
    pilot.land();
}

#[test]
fn beacons_show_the_way() {
    let mut pilot = Pilot::flying(1, 1);
    // The closest one of all, whatever the list is made of.
    pilot.press(X);
    pilot.press(Y);
    let mut found = Vec::new();
    for _ in 0..12 {
        dial(&mut pilot, "RECEIVE", RIGHT, 1);
        found.push(says(&pilot, "RECEIVE: "));
        if found.last().unwrap().contains(" SEA ") {
            break;
        }
    }
    assert_eq!(found.last().unwrap(), "116.80 SEA SEATTLE", "{found:#?}");
    pilot.press(B);
    pilot.hold(0, [0, 0], 20);
    // It is at 47.435 north and 122.310 west.
    let [lon, lat] = ["lon", "lat"].map(|name| f64::from(pilot.long(pilot.at(name)).cast_signed()) * STEP);
    let (east, north) = ((-122.3096 - lon) * lat.to_radians().cos() * 111_194.0, (47.4354 - lat) * 111_194.0);
    assert!((pilot.number("nav_away") - east.hypot(north) as f32).abs() < 200.0);
    let way = f64::from(pilot.get("nav_way")) / 65_536.0 * 360.0;
    let turned = way - east.atan2(north).to_degrees();
    assert!(((turned + 540.0) % 360.0 - 180.0).abs() < 1.0, "{way}");
    // The autopilot flies there.
    dial(&mut pilot, "STEER", LEFT, 1);
    assert_eq!(says(&pilot, "STEER BY: "), "SEA");
    pilot.set("want_feet", 25);
    pilot.set("wants_set", 2);
    dial(&mut pilot, "AUTOPILOT", A, 1);
    let mut closest = f32::MAX;
    let from = pilot.frames;
    while pilot.number("nav_away") < closest + 50.0 {
        if pilot.get("time_rate") == 1 && pilot.number("nav_away") > 3_000.0 {
            pilot.press(Y);
            pilot.press(Y);
        } else if pilot.get("time_rate") > 1 && pilot.number("nav_away") < 2_000.0 {
            pilot.set("time_rate", 1);
        }
        keep_speed(&mut pilot, 90.0, 4);
        closest = closest.min(pilot.number("nav_away"));
        assert!(pilot.frames < from + 20_000, "it never gets there");
    }
    assert!(closest < 150.0, "it only comes as close as {closest} m");
}
