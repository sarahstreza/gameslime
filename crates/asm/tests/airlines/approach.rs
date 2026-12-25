//! Flights by instruments: controllers who lead a plane to a beam that nobody can see.

use super::guide::{dial, keep_speed};
use super::pilot::*;
use super::radio::{Talk, port, put};

const LOW_CLOUDS: u16 = 5;

/// Let the autopilot follow what the controllers say, until something is so. With 0 knots it also has the power.
fn led(talk: &mut Talk, knots: f32, until: impl Fn(&Talk) -> bool) {
    let from = talk.pilot.frames;
    while !until(talk) {
        // Faster while nothing happens.
        let pilot = &talk.pilot;
        if pilot.get("time_rate") == 1
            && pilot.get("speech_on") != 1
            && pilot.get("on_glide") == 0
            && pilot.get("ifr") < 6
        {
            talk.pilot.press(Y);
            talk.pilot.press(Y);
        }
        if knots == 0.0 {
            talk.pilot.hold(0, [0, 0], 4);
        } else {
            keep_speed(&mut talk.pilot, knots, 4);
        }
        talk.listen();
        let pilot = &talk.pilot;
        assert!(pilot.get("pilot_on") == 1, "the autopilot is off: {:#?}", talk.heard);
        assert!(pilot.height() > 100.0, "it is only {} m high: {:#?}", pilot.height(), talk.heard);
        assert!(pilot.frames < from + 60_000, "it does not get there: {:#?}", talk.heard);
    }
}

#[test]
fn headings_lead_to_the_beam_and_around_again() {
    let mut talk = Talk::starting("KBFI", 1);
    talk.pilot.set("weather_chosen", LOW_CLOUDS);
    talk.pilot.press(START);
    talk.pilot.press(A);
    talk.pilot.set("traffic_pause", 1);
    talk.wait();
    // From where one cannot simply turn to the runway.
    put(&mut talk, "KBFI", 6_000.0, 9_000.0, 900.0);
    talk.tune("119.200 SEATTLE APPROACH");
    talk.choose("REQUEST ILS RUNWAY 14R AT BOEING");
    dial(&mut talk.pilot, "AUTOPILOT", A, 1);
    talk.pilot.set("late", 0);
    led(&mut talk, 95.0, |talk| talk.has_heard("CONTACT BOEING TOWER 120.6."));
    led(&mut talk, 80.0, quiet);
    talk.choose("120.600 BOEING TOWER");
    talk.choose("CHECK IN ON THE ILS RUNWAY 14R");
    led(&mut talk, 68.0, |talk| talk.last().starts_with("RUNWAY 14R, CLEARED TO LAND, "));
    let calls = [
        "REQUEST ILS RUNWAY 14R AT BOEING.",
        "SEATTLE APPROACH, RADAR CONTACT. TURN RIGHT HEADING ",
        "UNTIL ESTABLISHED ON THE LOCALIZER, CLEARED ILS RUNWAY 14R APPROACH.",
        ", CLEARED ILS RUNWAY 14R APPROACH, SESSILE 5GS.",
        "BOEING TOWER, SESSILE 405GS, ILS RUNWAY 14R.",
        "SESSILE 405GS, WIND ",
    ];
    calls.iter().for_each(|call| assert!(talk.has_heard(call), "nobody says {call}: {:#?}", talk.heard));
    // The tower does not have to be asked twice, but the pilot may change their mind.
    talk.choose("GOING AROUND");
    led(&mut talk, 70.0, |talk| talk.has_heard("CONTACT SEATTLE APPROACH 119.2."));
    assert!(talk.last().contains("SESSILE 5GS, FLY RUNWAY HEADING, "), "{:#?}", talk.heard);
    led(&mut talk, 70.0, quiet);
    talk.choose("119.200 SEATTLE APPROACH");
    talk.choose("CHECK IN");
    led(&mut talk, 80.0, |talk| talk.pilot.get("ifr") == 4);
    assert_eq!(talk.pilot.get("late"), 0);
}

/// A jet is three times as fast. Its autopilot keeps the speed as well, and slows down for the landing.
#[test]
fn an_airliner_finds_the_beam_too() {
    let mut talk = Talk::starting("KBFI", 1);
    talk.pilot.set("weather_chosen", LOW_CLOUDS);
    talk.pilot.change_plane(3);
    talk.pilot.press(START);
    talk.pilot.press(A);
    talk.pilot.set("traffic_pause", 1);
    talk.wait();
    put(&mut talk, "KBFI", -5_000.0, 14_000.0, 1_300.0);
    for name in ["speed_x", "speed_z"] {
        let fast = talk.pilot.number(name) * 1.4;
        talk.pilot.set_number(name, fast);
    }
    talk.pilot.hold(0, [0, 0], 60);
    dial(&mut talk.pilot, "AUTOPILOT", A, 1);
    talk.pilot.press(B);
    talk.pilot.set_number("want_knots", 200.0);
    talk.tune("SEATTLE APPROACH");
    talk.choose("REQUEST ILS RUNWAY 14R AT BOEING");
    talk.pilot.set("late", 0);
    led(&mut talk, 0.0, |talk| talk.has_heard("CONTACT BOEING TOWER"));
    let knots = talk.pilot.number("knots");
    assert!((190.0..212.0).contains(&knots), "{knots} knots");
    // All flaps, as the tip says.
    for _ in 0..2 {
        talk.pilot.hold(B | RIGHT, [0, 0], 4);
        talk.pilot.hold(B, [0, 0], 4);
    }
    assert!(talk.pilot.number("flap_lever") > 0.9);
    while talk.pilot.number("above_ground") > 75.0 {
        talk.pilot.hold(0, [0, 0], 4);
        assert_eq!([talk.pilot.get("pilot_on"), talk.pilot.get("broken")], [1, 0]);
    }
    let pilot = &talk.pilot;
    let found = ["knots", "wheels", "beam_aside", "speed_y"].map(|name| pilot.number(name));
    assert!((132.0..146.0).contains(&found[0]) && found[1] == 1.0 && found[2].abs() < 25.0, "{found:?}");
    assert_eq!(pilot.get("late"), 0);
}

/// Has everybody finished?
fn quiet(talk: &Talk) -> bool {
    let pilot = &talk.pilot;
    pilot.get("speech_on") != 1 && pilot.get("next_wait") == 0 && pilot.long(pilot.at("due")) == 0
}

/// A whole flight to another airport, with its clearance.
#[test]
fn a_clearance_leads_to_another_airport() {
    let mut talk = Talk::starting("KBFI", 0);
    let goal = port(&mut talk, "KOLM");
    talk.pilot.set_long("goal", goal);
    talk.wait();
    talk.tune("132.400 BOEING CLEARANCE");
    talk.choose("IFR CLEARANCE TO OLYMPIA");
    talk.wait();
    talk.pilot.hold(0, [0, 0], 200);
    talk.wait();
    talk.tune("120.600 BOEING TOWER");
    talk.take_off();
    dial(&mut talk.pilot, "AUTOPILOT", A, 1);
    talk.pilot.set("late", 0);
    led(&mut talk, 80.0, |talk| talk.has_heard("CONTACT SEATTLE APPROACH"));
    led(&mut talk, 80.0, quiet);
    talk.choose("119.200 SEATTLE APPROACH");
    talk.choose("CHECK IN");
    led(&mut talk, 90.0, |talk| talk.has_heard("CONTACT OLYMPIA TOWER"));
    assert_eq!(talk.pilot.get("late"), 0);
}

/// Near an airport without a beam the pilot has to see it, and hears where it is.
#[test]
fn without_a_beam_the_last_part_is_by_sight() {
    let mut talk = Talk::starting("KBFI", 1);
    let goal = port(&mut talk, "KRNT");
    talk.pilot.set_long("goal", goal);
    talk.pilot.set("traffic_pause", 1);
    talk.wait();
    put(&mut talk, "KRNT", 0.0, 13_500.0, 900.0);
    // As if it had left the ground with a clearance.
    talk.pilot.set_long("ifr_port", goal);
    talk.pilot.set_long("ifr_strip", 0);
    talk.pilot.set("ifr_low", 30);
    talk.pilot.set("ifr", 2);
    talk.tune("119.200 SEATTLE APPROACH");
    dial(&mut talk.pilot, "AUTOPILOT", A, 1);
    talk.pilot.press(Y);
    talk.pilot.set("late", 0);
    talk.choose("CHECK IN");
    led(&mut talk, 95.0, |talk| talk.has_heard("CONTACT RENTON TOWER"));
    assert!(
        talk.last().starts_with("SESSILE 5GS, RENTON AIRPORT, ") || talk.last().contains("CLEARED VISUAL APPROACH"),
        "{:#?}",
        talk.heard
    );
    assert_eq!([talk.pilot.get("ifr"), talk.pilot.get("late")], [0, 0]);
}

/// Mountains are in both beams of Innsbruck, so nobody offers them.
#[test]
fn a_beam_behind_a_mountain_is_no_way_down() {
    let mut talk = Talk::starting("LOWI", 1);
    talk.wait();
    put(&mut talk, "LOWI", 6_000.0, 4_000.0, 4_500.0);
    talk.tune("INNSBRUCK APPROACH");
    talk.pilot.press(X);
    let window: Vec<_> = (9..18).step_by(2).map(|row| talk.pilot.shown(row, 3, 36)).collect();
    assert!(window[0].starts_with("REQUEST TRAFFIC INFORMATION"), "{window:#?}");
    assert!(window.iter().all(|line| !line.contains("ILS")), "{window:#?}");
}
