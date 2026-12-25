//! The radio: who is on which frequency, what is said, and where the green mark leads.

use super::pilot::*;

/// Taxi, take off and land by what the controllers say.
pub struct Talk {
    pub pilot: Pilot,
    /// Everything that was said, in order.
    pub heard: Vec<String>,
}

impl Talk {
    /// Begin at an airport: 0 on the runway, 1 in the air, or 2 parked.
    pub fn starting(code: &str, start: u16) -> Talk {
        let mut talk = Talk { pilot: Pilot::new(), heard: Vec::new() };
        let pilot = &mut talk.pilot;
        pilot.hold(0, [0, 0], 20);
        pilot.press(START);
        pilot.choose_port(code);
        pilot.set("start_chosen", start);
        // Nobody else is there, unless a test wants that.
        pilot.set("traffic_pause", 1);
        pilot.press(A);
        assert_eq!([pilot.stage(), &pilot.broken()], ["play", ""]);
        talk
    }

    /// Note what is being said, and say it back if somebody waits for that.
    pub fn listen(&mut self) {
        let pilot = &mut self.pilot;
        if pilot.get("speech_on") == 1 {
            let text = pilot.text(pilot.at("speech"));
            if self.heard.last() != Some(&text) {
                self.heard.push(text);
            }
        }
        if pilot.get("speech_on") == 2 && pilot.long(pilot.at("due")) != 0 && pilot.get("next_wait") == 0 {
            pilot.press(X);
        }
        assert_eq!(pilot.broken(), "", "{:#?}", self.heard);
    }

    /// Do nothing until nobody talks and nobody waits.
    pub fn wait(&mut self) {
        for _ in 0..1_000 {
            self.pilot.hold(0, [0, 0], 4);
            self.listen();
            let pilot = &self.pilot;
            if pilot.get("speech_on") != 1 && pilot.get("next_wait") == 0 && pilot.long(pilot.at("due")) == 0 {
                return;
            }
        }
        panic!("they never stop talking: {:#?}", self.heard);
    }

    /// Choose a line of the radio's window.
    pub fn choose(&mut self, line: &str) {
        self.pilot.set("speech_on", 0);
        if self.pilot.get("radio_open") == 0 {
            self.pilot.press(X);
        }
        let mut seen = Vec::new();
        for _ in 0..20 {
            let lit = (9..18).step_by(2).find(|row| self.pilot.shown(*row, 1, 1) == ">").expect("no line is lit");
            let text = self.pilot.shown(lit, 3, 36).trim().to_string();
            if text.contains(line) {
                self.pilot.press(A);
                return;
            }
            seen.push(text);
            self.pilot.press(DOWN);
        }
        panic!("there is no {line}, only {seen:#?}");
    }

    /// Tune a station, close the window, and wait until it is silent.
    pub fn tune(&mut self, station: &str) {
        self.choose(station);
        self.pilot.press(B);
        self.wait();
    }

    pub fn last(&self) -> &str {
        self.heard.last().map_or("", String::as_str)
    }

    /// Has somebody said this?
    pub fn has_heard(&self, words: &str) -> bool {
        self.heard.iter().any(|said| said.contains(words))
    }

    /// Where the green mark is: radians to the right of the nose, meters away, and meters over the sea.
    pub fn mark(&self) -> [f32; 3] {
        let pilot = &self.pilot;
        let heading = pilot.word(pilot.at("plane_angles") + 2);
        let right = pilot.get("mark_way").wrapping_sub(heading).cast_signed();
        [f32::from(right) / 65_536.0 * std::f32::consts::TAU, pilot.number("mark_away"), pilot.number("mark_high")]
    }

    /// Follow the mark over the ground until it is gone.
    pub fn taxi(&mut self) {
        assert!(self.pilot.get("path_count") > 0, "there is no mark: {:#?}", self.heard);
        let from = self.pilot.frames;
        while self.pilot.get("path_count") > 0 {
            let [right, away, _] = self.mark();
            let pilot = &mut self.pilot;
            let knots = pilot.number("speed_x").hypot(pilot.number("speed_z")) * 1.94;
            let wanted = if right.abs() > 0.4 || away < 45.0 { 8.0 } else { 24.0 };
            let throttle = pilot.number("throttle");
            let held = if knots > wanted + 4.0 {
                A | L2
            } else if knots < wanted && throttle < 0.15 + (wanted - knots) * 0.06 {
                R2
            } else if throttle > 0.2 + (wanted - knots) * 0.06 {
                L2
            } else {
                0
            };
            pilot.hold(held, [(right * 400.0).clamp(-256.0, 256.0) as i16, 0], 4);
            self.listen();
            assert!(self.pilot.frames < from + 12_000, "{away} m to go: {:#?}", self.heard);
        }
        self.stop();
    }

    pub fn stop(&mut self) {
        while self.pilot.number("speed_x").hypot(self.pilot.number("speed_z")) > 0.5 {
            self.pilot.hold(A | L2, [0, 0], 4);
            self.listen();
        }
    }

    /// Take off from where it stands.
    pub fn take_off(&mut self) {
        let from = self.pilot.frames;
        while self.pilot.height() < 100.0 {
            let [_, right] = self.pilot.on_course();
            let up = if self.pilot.number("knots") > 57.0 { 0.12 } else { 0.0 };
            let bank = if self.pilot.get("wheels_down") > 0 { -right * 0.03 } else { 0.0 };
            self.pilot.steer(up, bank.clamp(-0.1, 0.1), 1.0, 4);
            self.listen();
            assert!(self.pilot.frames < from + 6_000, "it does not take off");
        }
    }

    /// Follow the mark in the air, until something is so.
    pub fn fly(&mut self, until: impl Fn(&Talk) -> bool) {
        let from = self.pilot.frames;
        while !until(self) {
            let [right, _, high] = self.mark();
            let pilot = &mut self.pilot;
            let climb = ((high - pilot.number("plane_y")) * 0.05).clamp(-3.0, 3.5);
            let up = 0.03 + (climb - pilot.number("speed_y")) * 0.04;
            let power = (0.62 + climb * 0.1 + (80.0 - pilot.number("knots")) * 0.02).clamp(0.0, 1.0);
            pilot.steer(up.clamp(-0.1, 0.13), (right * 1.2).clamp(-0.45, 0.45), power, 4);
            self.listen();
            assert!(self.pilot.frames < from + 14_000, "it does not get there: {:#?}", self.heard);
        }
    }
}

/// The start of a whole flight: the weather, the ground, the tower.
#[test]
fn from_the_ramp_into_the_air_by_the_radio() {
    let mut talk = Talk::starting("KBFI", 2);
    talk.pilot.hold(0, [0, 0], 60);
    talk.pilot.set("late", 0);
    talk.wait();
    assert!(talk.last().starts_with("BOEING INFORMATION "), "{:#?}", talk.heard);
    assert!(talk.last().contains(". LANDING AND DEPARTING RUNWAY 14R. ADVISE YOU HAVE "));
    let letter = talk.last()[19..].split(',').next().unwrap().to_string();
    talk.tune("121.900 BOEING GROUND");
    talk.choose("READY TO TAXI");
    talk.wait();
    let ready = format!("BOEING GROUND, SESSILE 405GS, READY TO TAXI, INFORMATION {letter}.");
    let way = [
        ready.as_str(),
        "SESSILE 405GS, BOEING GROUND, RUNWAY 14R AT ALPHA 2, TAXI VIA ALPHA. ALTIMETER 2998.",
        "RUNWAY 14R AT ALPHA 2, TAXI VIA ALPHA, SESSILE 5GS.",
    ];
    assert_eq!(talk.heard[1..], way);
    talk.taxi();
    let [_, right] = talk.pilot.on_course();
    assert!((40.0..80.0).contains(&right.abs()), "it stopped {right} m from the runway");
    talk.tune("120.600 BOEING TOWER");
    talk.choose("READY FOR DEPARTURE");
    talk.wait();
    assert_eq!(talk.last(), "RUNWAY 14R AT ALPHA 2, CLEARED FOR TAKEOFF, SESSILE 5GS.");
    talk.taxi();
    assert!(talk.pilot.on_course()[1].abs() < 12.0, "it is not on the runway");
    talk.take_off();
    assert_eq!([talk.pilot.get("path_count"), talk.pilot.get("good_calls")], [0, 2]);
    assert_eq!(talk.pilot.get("late"), 0);
}

#[test]
fn around_the_pattern_until_it_may_land() {
    let mut talk = Talk::starting("KBFI", 0);
    talk.wait();
    assert!(talk.has_heard("BOEING TOWER, WIND ") && talk.has_heard(", RUNWAY 14R, CLEARED FOR TAKEOFF."));
    talk.choose("READY, STAYING IN THE PATTERN");
    talk.wait();
    assert_eq!(talk.last(), "MAKE LEFT TRAFFIC, RUNWAY 14R, CLEARED FOR TAKEOFF, SESSILE 5GS.");
    talk.take_off();
    talk.fly(|talk| talk.pilot.get("path_at") >= 2);
    talk.choose("REPORT: MIDFIELD LEFT DOWNWIND");
    talk.fly(|talk| talk.pilot.get("path_at") >= 4);
    let said = ["MIDFIELD LEFT DOWNWIND, RUNWAY 14R.", "RUNWAY 14R, CLEARED TO LAND."];
    assert!(said.iter().all(|words| talk.has_heard(words)), "{:#?}", talk.heard);
    // It is on the final leg now.
    let [ahead, right] = talk.pilot.on_course();
    assert!(right.abs() < 600.0 && ahead < -2_500.0, "it is {ahead} m ahead and {right} m to the right");
    talk.pilot.land();
}

/// The end of one.
#[test]
fn from_the_air_to_the_ramp_by_the_radio() {
    let mut talk = Talk::starting("KBFI", 1);
    talk.wait();
    assert_eq!(talk.last(), "RUNWAY 14R, CLEARED TO LAND, SESSILE 5GS.");
    talk.pilot.land();
    talk.wait();
    assert_eq!(talk.last(), "BOEING GROUND 121.9, SESSILE 5GS.");
    assert_eq!(talk.pilot.shown(17, 7, 27), "BY THE BOOK. GOOD CALLS:  1");
    assert_eq!([talk.pilot.get("by_book"), talk.pilot.get("good_calls")], [1, 2]);
    talk.tune("121.900 BOEING GROUND");
    talk.choose("TAXI TO PARKING");
    talk.wait();
    talk.taxi();
    talk.wait();
    assert!(talk.last().starts_with("PARKED."), "{:#?}", talk.heard);
    if let Ok(path) = std::env::var("AIRLINES_INPUT") {
        std::fs::write(path, talk.pilot.script()).unwrap();
    }
}

/// Put the plane somewhere: meters to the east and north of an airport, and how high over the sea.
pub fn put(talk: &mut Talk, code: &str, east: f64, north: f64, high: f32) {
    let port = port(talk, code);
    let pilot = &mut talk.pilot;
    let latitude = f64::from(pilot.long(port + 4).cast_signed()) * STEP;
    let place = [("lon", east / latitude.to_radians().cos(), 0), ("lat", north, 4)];
    for (name, meters, at) in place {
        let to = pilot.long(port + at).wrapping_add((meters / 111_194.0 / STEP) as i64 as u32);
        pilot.set_long(name, to);
    }
    pilot.set_number("plane_y", high);
    pilot.hold(0, [0, 0], 40);
}

/// The record of an airport.
pub fn port(talk: &mut Talk, code: &str) -> u32 {
    let chosen = talk.pilot.get("port_chosen");
    talk.pilot.choose_port(code);
    let port = talk.pilot.port();
    talk.pilot.set("port_chosen", chosen);
    port
}

#[test]
fn approach_control_watches_a_flight_to_another_airport() {
    let mut talk = Talk::starting("KBFI", 1);
    talk.wait();
    let goal = port(&mut talk, "KPAE");
    talk.pilot.set_long("goal", goal);
    put(&mut talk, "KBFI", 0.0, 9_400.0, 900.0);
    talk.tune("119.200 SEATTLE APPROACH");
    talk.choose("REQUEST FLIGHT FOLLOWING");
    talk.wait();
    let first =
        "SEATTLE APPROACH, SESSILE 405GS, 5 MILES NORTH OF BOEING, 2900 FEET, REQUEST FLIGHT FOLLOWING TO PAINE.";
    assert!(talk.has_heard(first), "{:#?}", talk.heard);
    assert!(talk.has_heard("SESSILE 405GS, SEATTLE APPROACH, SQUAWK "));
    // Radar contact comes after the pilot has said it back.
    talk.pilot.hold(0, [0, 0], 200);
    talk.wait();
    assert!(talk.last().starts_with("SESSILE 5GS, RADAR CONTACT, "), "{:#?}", talk.heard);
    talk.pilot.hold(0, [0, 0], 300);
    put(&mut talk, "KPAE", 0.0, -13_000.0, 900.0);
    talk.wait();
    talk.pilot.hold(0, [0, 0], 20);
    talk.wait();
    assert!(talk.last().starts_with("SESSILE 5GS, PAINE AIRPORT, "), "{:#?}", talk.heard);
    assert!(talk.last().ends_with(" O'CLOCK, 7 MILES. REPORT IT IN SIGHT."), "{:#?}", talk.heard);
    talk.choose("FIELD IN SIGHT");
    talk.wait();
    assert_eq!(talk.last(), "PAINE TOWER 120.2, SESSILE 5GS.");
    talk.tune("120.200 PAINE TOWER");
    // Around the airport to where the wind comes from.
    talk.choose("INBOUND FOR LANDING");
    talk.wait();
    assert!(
        talk.has_heard("PAINE TOWER, SESSILE 405GS, 7 MILES SOUTH, 2900 FEET, INBOUND FOR LANDING."),
        "{:#?}",
        talk.heard
    );
    assert!(talk.last().starts_with("ENTER LEFT DOWNWIND RUNWAY 16R, REPORT MIDFIELD, "), "{:#?}", talk.heard);
    assert_eq!(talk.pilot.get("path_count"), 4);
    // It changes its mind once it may land.
    talk.pilot.set("atc", 4);
    talk.choose("GOING AROUND");
    talk.wait();
    assert_eq!(talk.last(), "MAKE LEFT TRAFFIC, SESSILE 5GS.");
}

#[test]
fn without_a_tower_one_tells_the_others() {
    let mut talk = Talk::starting("S43", 2);
    talk.wait();
    assert!(talk.pilot.shown(1, 2, 18).starts_with("X OPENS THE RADIO."));
    talk.choose("TAKING OFF, RUNWAY 15L");
    talk.wait();
    assert_eq!(talk.last(), "HARVEY FIELD TRAFFIC, SESSILE 405GS, TAKING OFF RUNWAY 15L, HARVEY FIELD.");
    let heard = &talk.heard;
    assert_eq!(heard.len(), 1, "{heard:#?}");
}

#[test]
fn nobody_answers_on_the_wrong_frequency() {
    let mut talk = Talk::starting("KBFI", 2);
    talk.wait();
    talk.choose("TUNE BY HAND");
    // One step for each press, and past the end it goes on from the other one.
    let tuned = talk.pilot.get("tuned");
    talk.pilot.press(RIGHT);
    assert_eq!([talk.pilot.get("tuned"), talk.pilot.get("station_kind")], [tuned + 5, 0]);
    assert_eq!(talk.pilot.shown(7, 7, 25), "127.775 NOBODY IN REACH  ");
    talk.pilot.press(LEFT);
    assert_eq!(talk.pilot.shown(7, 7, 25), "127.750 BOEING ATIS      ");
    talk.pilot.hold(RIGHT, [0, 0], 600);
    talk.pilot.hold(0, [0, 0], 8);
    let tuned = talk.pilot.get("tuned");
    assert!((118 * 200..137 * 200).contains(&tuned) && tuned.is_multiple_of(5), "{tuned}");
    talk.pilot.set("tuned", 136 * 200);
    talk.pilot.press(B);
    talk.pilot.hold(0, [0, 0], 80);
    talk.choose("RADIO CHECK");
    talk.wait();
    assert_eq!(talk.heard[talk.heard.len() - 2], "ANY STATION, SESSILE 405GS, RADIO CHECK.");
    assert!(talk.last().starts_with("NOBODY ANSWERS."), "{:#?}", talk.heard);
}

/// Another plane: 1 if it lands and 2 if it leaves, how far it has come with that, and meters ahead and high.
fn other(talk: &mut Talk, way: u16, step: u16, ahead: f32, high: f32) {
    let at = talk.pilot.at("traffic");
    let speed = if high > 0.0 { 34.0_f32 } else { 0.0 };
    let words = [way, step, 0, 0].map(u16::to_le_bytes).concat();
    let numbers = [ahead, 0.0, high, speed, 0.0, 0.0].map(f32::to_le_bytes).concat();
    (at..).zip(words.into_iter().chain(numbers)).for_each(|(address, byte)| talk.pilot.machine.poke(address, byte));
}

/// Meters from the middle of the chosen runway to its end.
fn half(talk: &Talk) -> f32 {
    f32::from_bits(talk.pilot.long(talk.pilot.strip() + 8))
}

#[test]
fn others_land_and_take_off_by_themselves() {
    let mut talk = Talk::starting("S43", 2);
    talk.pilot.set("traffic_pause", 0);
    talk.pilot.set("traffic_wait", 1);
    // Everything that both of them do.
    let mut seen = [[false; 7]; 3];
    talk.pilot.set("late", 0);
    let from = talk.pilot.frames;
    while !(seen[1][..6].iter().all(|step| *step) && seen[2][3..].iter().all(|step| *step)) {
        talk.pilot.hold(0, [0, 0], 10);
        talk.listen();
        for slot in 0..2 {
            let at = talk.pilot.at("traffic") + slot * 32;
            seen[usize::from(talk.pilot.word(at))][usize::from(talk.pilot.word(at + 2))] = true;
            // Nobody has to watch the whole way down.
            let begins = -half(&talk) - 800.0;
            if talk.pilot.long(at) == 1 && f32::from_bits(talk.pilot.long(at + 8)) < begins {
                (at + 8..).zip(begins.to_le_bytes()).for_each(|(at, byte)| talk.pilot.machine.poke(at, byte));
            }
            // They stay on the way that they should take.
            let [ahead, aside, high] = [8, 12, 16].map(|offset| f32::from_bits(talk.pilot.long(at + offset)));
            assert!(
                ahead.abs() < 15_000.0 && aside.abs() < 150.0 && (0.0..1_500.0).contains(&high),
                "{ahead} {aside} {high}"
            );
        }
        assert!(talk.pilot.frames < from + 24_000, "{seen:?}");
    }
    assert_eq!(talk.pilot.get("late"), 0);
    let said = [", 3 MILE FINAL RUNWAY 15L, HARVEY FIELD.", ", TAKING OFF RUNWAY 15L, HARVEY FIELD."];
    assert!(said.iter().all(|words| talk.has_heard(words)), "{:#?}", talk.heard);
}

#[test]
fn the_tower_lets_others_land_first() {
    let mut talk = Talk::starting("KBFI", 2);
    talk.wait();
    talk.tune("120.600 BOEING TOWER");
    let start = -half(&talk);
    other(&mut talk, 1, 0, start - 1_000.0, 68.0);
    talk.choose("READY FOR DEPARTURE");
    talk.wait();
    assert!(talk.has_heard("SESSILE 405GS, HOLD SHORT RUNWAY 14R, TRAFFIC ON SHORT FINAL."), "{:#?}", talk.heard);
    assert_eq!(talk.last(), "HOLDING SHORT RUNWAY 14R, SESSILE 5GS.");
    assert_eq!(talk.pilot.get("atc"), 7);
    let from = talk.pilot.frames;
    while talk.pilot.get("atc") == 7 {
        talk.pilot.hold(0, [0, 0], 10);
        talk.listen();
        assert!(talk.pilot.frames < from + 6_000, "nobody lets it go: {:#?}", talk.heard);
    }
    talk.wait();
    assert_eq!(talk.last(), "RUNWAY 14R AT ALPHA 2, CLEARED FOR TAKEOFF, SESSILE 5GS.");
}

#[test]
fn who_comes_second_follows_the_first() {
    let mut talk = Talk::starting("KBFI", 1);
    talk.wait();
    let start = -half(&talk);
    other(&mut talk, 1, 0, start - 2_500.0, 145.0);
    talk.pilot.set("atc", 3);
    talk.choose("REPORT: ");
    talk.wait();
    assert!(talk.has_heard("SESSILE 5GS, NUMBER 2, FOLLOW THE SESSILE ON FINAL."), "{:#?}", talk.heard);
    assert_eq!(talk.last(), "NUMBER 2 BEHIND THE SESSILE, SESSILE 5GS.");
    let clearances = |talk: &Talk| talk.heard.iter().filter(|said| said.ends_with("CLEARED TO LAND.")).count();
    assert_eq!([clearances(&talk), talk.pilot.get("atc").into()], [1, 3]);
    // Once it is gone the way is free.
    other(&mut talk, 0, 0, 0.0, 0.0);
    let from = talk.pilot.frames;
    while talk.pilot.get("atc") == 3 && talk.pilot.frames < from + 3_000 {
        talk.pilot.hold(0, [0, 0], 4);
    }
    talk.wait();
    assert_eq!([clearances(&talk), talk.pilot.get("atc").into()], [2, 4]);
}

#[test]
fn others_go_around_if_the_player_is_on_the_runway() {
    let mut talk = Talk::starting("KBFI", 0);
    talk.wait();
    let start = -half(&talk);
    other(&mut talk, 1, 0, start - 700.0, 52.0);
    for _ in 0..100 {
        talk.pilot.hold(0, [0, 0], 4);
        talk.listen();
    }
    assert!(talk.last().ends_with(", ROGER, CLIMB STRAIGHT AHEAD."), "{:#?}", talk.heard);
    let at = talk.pilot.at("traffic");
    assert_eq!([talk.pilot.word(at), talk.pilot.word(at + 2)], [2, 6]);
}
