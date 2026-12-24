//! Bars, jobs, and what factions think of the pilot. The people and jobs are in this folder's quests.yaml.

use super::*;

/// The keeper, after the three seats in `bar_at`.
const KEEPER: u8 = 3;
const SEAT_SIZE: u16 = 9;
const ACCORD: u8 = 1;
const CIVIL: u8 = 0;

// How a job is going.
const GOING: u8 = 1;
const DONE: u8 = 2;
const FAILED: u8 = 3;

// The kinds of jobs.
const DELIVERY: u8 = 0;
const SMUGGLING: u8 = 2;
const BOUNTY: u8 = 3;
const ESCORT: u8 = 4;

/// How a job is known in a save. Written again by hand, because old saves depend on it.
fn key(name: &str) -> u16 {
    let hash = name.bytes().fold(0x811C_9DC5_u32, |hash, c| (hash ^ u32::from(c)).wrapping_mul(0x0100_0193));
    (hash ^ (hash >> 16)) as u16
}

/// Put a job in a save: its state, place, pay, tons and kind.
fn give(save: &mut [u8], slot: usize, name: &str, (state, place, pay, tons, kind): (u8, u8, u16, u8, u8)) {
    let (key, pay) = (key(name).to_le_bytes(), pay.to_le_bytes());
    save[JOBS + slot * 8..][..8].copy_from_slice(&[key[0], key[1], state, place, pay[0], pay[1], tons, kind]);
}

fn stand(save: &mut [u8], standing: [i8; 4]) {
    save[STANDING + 1..][..4].copy_from_slice(&standing.map(|side| side as u8));
}

/// Give a pilot enemies and up to three jobs, to make a flight as busy as it gets.
pub fn busy(save: &mut [u8], seed: u32, place: u8) {
    stand(save, [[0, -70, 40, -45], [0, 0, -70, 0], [0, -30, 0, -70], [-50, -50, 0, 0]][seed as usize % 4]);
    if !seed.is_multiple_of(3) {
        give(save, 0, "hunt", (GOING, place, 900, 0, BOUNTY));
        give(save, 1, "crates", (GOING, (place + 9) % 24, 500, 3, SMUGGLING));
    }
    if seed.is_multiple_of(5) {
        give(save, 2, "guard", (GOING, place, 800, 0, ESCORT));
    }
}

/// Continue a save. Someone may have something to say on landing.
fn resume(save: &[u8], wait: u32) -> Player {
    let mut player = Player::new(Some(save));
    player.wait(wait);
    player.tap(A);
    player.wait(5);
    player
}

impl Player {
    fn standing(&self) -> [i8; 4] {
        [1, 2, 3, 4].map(|side| self.pilot(STANDING as u16 + side) as i8)
    }

    /// Key, state, place, pay and tons of one of the pilot's jobs.
    fn job(&self, slot: u16) -> (u16, u8, u8, u16, u8) {
        let at = Player::address("pilot") + JOBS as u16 + slot * 8;
        (self.word_at(at), self.peek(at + 2), self.peek(at + 3), self.word_at(at + 4), self.peek(at + 6))
    }

    /// Who sits in each seat, and the job they offer.
    fn seats(&self) -> [(u8, u16); 3] {
        let seats = Player::address("seats");
        [0, 1, 2].map(|seat| (self.peek(seats + seat * SEAT_SIZE), self.word_at(seats + seat * SEAT_SIZE + 1)))
    }

    fn enter_bar(&mut self) {
        self.choose(BAR_LINE);
        assert_eq!(self.byte("mode"), BAR);
    }

    fn point_at(&mut self, seat: u8) {
        for button in [LEFT, LEFT, LEFT, RIGHT, RIGHT, RIGHT] {
            if self.byte("bar_at") == seat {
                return;
            }
            self.tap(button);
        }
        assert_eq!(self.byte("bar_at"), seat);
    }

    /// Hear someone out, until they are done or want an answer.
    fn listen(&mut self) {
        while self.byte("mode") == BAR && self.byte("bar_state") == 1 {
            self.tap(A);
            self.wait(2);
        }
    }

    /// Talk to whoever offers a job, up to where they want an answer.
    fn ask_about(&mut self, name: &str) {
        let seat = self.seats().iter().position(|(_, job)| *job == key(name)).expect("someone offers it");
        self.point_at(seat as u8);
        self.tap(A);
        self.wait(2);
        self.listen();
        assert_eq!(self.byte("bar_state"), 2);
    }

    /// The ship that a job is about, by its role.
    fn role(&self, role: u8) -> Option<Ship> {
        self.others().into_iter().find(|ship| self.peek(ship.address + 41) == role)
    }

    fn hail_price(&self) -> u16 {
        self.word_at(Player::address("hail_price"))
    }
}

/// A pilot in the bar at Pectin on the first day when someone offers a job there.
fn bar_with(name: &str, change: impl Fn(&mut [u8])) -> Player {
    let mut save = pilot_at(0, 0, 1, 4, false);
    change(&mut save);
    for day in 1..60 {
        save[8] = day;
        let mut player = resume(&save, 0);
        player.enter_bar();
        if player.seats().iter().any(|(_, job)| *job == key(name)) {
            return player;
        }
    }
    panic!("nobody offers `{name}`");
}

fn offered(name: &str, change: impl Fn(&mut [u8])) -> bool {
    let mut save = pilot_at(0, 0, 1, 4, false);
    change(&mut save);
    (1..40).any(|day| {
        save[8] = day;
        let mut player = resume(&save, 0);
        player.enter_bar();
        player.seats().iter().any(|(_, job)| *job == key(name))
    })
}

#[test]
fn a_parcel_is_taken_carried_and_paid_for() {
    let mut player = bar_with("parcel", |_| ());
    let credits = player.credits();
    player.ask_about("parcel");
    // Yes, two questions, no. A reply comes back to the same line.
    player.tap(DOWN);
    player.tap(A);
    player.listen();
    assert_eq!((player.byte("bar_state"), player.byte("bar_choice")), (2, 1));
    player.tap(DOWN);
    player.tap(DOWN);
    player.tap(A); // no
    player.wait(2);
    assert_eq!((player.byte("bar_state"), player.job(0).1), (0, 0));
    player.ask_about("parcel");
    player.tap(A);
    player.wait(2);
    let parcel = (key("parcel"), GOING, 1, 300, 4);
    assert_eq!(player.job(0), parcel);
    player.listen();
    assert!(player.seats().iter().all(|(_, job)| *job != key("parcel")), "it has been taken");
    player.leave();

    // Its 4 tons leave room for 6 in a Droplet.
    player.enter(MARKET);
    player.hold(RIGHT, 120);
    assert_eq!(player.cargo()[0], 6);
    player.leave();

    // Curd Station is in the same system, so nothing is added for jumps.
    let before = player.credits();
    player.choose(0);
    player.tap(R);
    player.wait(200);
    player.fly_to(player.place(1));
    player.tap(Y);
    player.wait(3);
    assert_eq!((player.byte("mode"), player.byte("bar_state")), (BAR, 1), "the client speaks first");
    assert_eq!((player.credits(), player.standing()), (before + 300, [5, -3, 0, -50]));
    player.listen();
    player.wait(3);
    assert_eq!((player.byte("mode"), player.job(0).0), (LANDED, 0));
    let save = player.machine.save();
    assert_eq!(save[FINISHED..FINISHED + 4], [key("parcel").to_le_bytes(), [0, 0]].concat());
    assert!(before < credits, "the pulp was not free");
    assert_eq!(player.late(), 0);
}

#[test]
fn a_job_waits_for_what_it_needs() {
    let done = |save: &mut [u8]| save[FINISHED..FINISHED + 2].copy_from_slice(&key("parcel").to_le_bytes());
    std::thread::scope(|scope| {
        scope.spawn(|| assert!(!offered("second-parcel", |_| ()), "it comes after the first"));
        scope.spawn(|| assert!(!offered("parcel", done), "it is there only once"));
        scope.spawn(|| assert!(!offered("for-a-friend", |save| stand(save, [29, 0, 0, 0]))));
        scope.spawn(|| assert!(offered("for-a-friend", |save| stand(save, [30, 0, 0, 0]))));
        scope.spawn(|| assert!(offered("heavy", |_| ())));
        scope.spawn(|| assert!(!offered("heavy", |save| save[12] = 2), "a Dart holds 6 tons"));
        scope.spawn(|| {
            // It could go to Pectin or Brine, but this is Pectin. Brine is a jump away.
            let mut player = bar_with("second-parcel", done);
            player.ask_about("second-parcel");
            player.tap(A);
            player.wait(2);
            assert_eq!(player.job(0), (key("second-parcel"), GOING, 2, 150, 2));
        });
    });
}

#[test]
fn a_pilot_can_have_three_jobs_that_fit_in_the_hold() {
    let answer = |name: &str, change: &dyn Fn(&mut [u8])| {
        let mut player = bar_with(name, change);
        player.ask_about(name);
        player.tap(A);
        player.wait(2);
        (0..3).any(|slot| player.job(slot).0 == key(name))
    };
    let two = |save: &mut [u8]| {
        give(save, 0, "crates", (GOING, 11, 500, 3, SMUGGLING));
        give(save, 1, "hunt", (GOING, 1, 900, 0, BOUNTY));
    };
    assert!(answer("parcel", &two));
    assert!(!answer("heavy", &two), "3 and 9 tons do not fit in 10");
    let three = |save: &mut [u8]| {
        two(save);
        give(save, 2, "guard", (GOING, 0, 800, 0, ESCORT));
    };
    assert!(!answer("parcel", &three));
    assert!(!offered("guard", three), "it is already taken");
}

#[test]
fn the_same_people_stay_all_day() {
    let mut save = pilot_at(0, 0, 1, 4, false);
    let seats = |save: &[u8], wait| {
        let mut player = resume(save, wait);
        player.enter_bar();
        let seats = player.seats();
        // Nobody sits in two seats, and only those who come here do.
        let mut people: Vec<u8> = seats.iter().map(|(person, _)| *person).filter(|person| *person != 255).collect();
        people.sort();
        // A picture in each seat that is taken, and nothing in the others.
        let sprites = Player::address("sprites");
        assert_eq!(
            [0, 1, 2].map(|seat| player.peek(sprites + seat * 8 + 4) != 0),
            seats.map(|(person, _)| person != 255)
        );
        assert!(people.len() >= 2 && people.windows(2).all(|two| two[0] != two[1]) && people[people.len() - 1] < 5);
        player.point_at(KEEPER);
        player.tap(A);
        player.listen();
        assert_eq!(player.byte("bar_state"), 0);
        player.leave();
        player.enter_bar();
        assert_eq!(player.seats(), seats);
        seats
    };
    let mut met = Vec::new();
    for day in 1..20 {
        save[8] = day;
        let today = seats(&save, 0);
        assert_eq!(seats(&save, 5), today, "whatever else is random");
        met.extend(today.map(|(person, _)| person));
    }
    met.sort();
    met.dedup();
    assert_eq!(met, [0, 1, 2, 3, 4, 255], "everyone comes some day, and some days a seat is empty");

    // A place without a bar has nothing behind that line.
    let mut player = resume(&pilot_at(7, 12, 1, 4, false), 0);
    player.choose(BAR_LINE);
    assert_eq!(player.byte("mode"), LANDED);
}

#[test]
fn giving_a_job_up_costs_twice_what_it_would_have_earned() {
    let mut save = pilot_at(0, 0, 1, 4, false);
    give(&mut save, 1, "parcel", (GOING, 1, 300, 4, DELIVERY));
    let mut player = resume(&save, 0);
    player.take_off();
    player.tap(START);
    player.wait(2);
    player.tap(RIGHT);
    player.tap(RIGHT);
    player.tap(A);
    player.tap(B); // not sure
    assert_eq!((player.byte("mode"), player.job(1).1), (PAUSE, GOING));
    player.tap(A);
    player.tap(A);
    assert_eq!((player.job(1).1, player.job(1).4), (FAILED, 0));
    player.tap(RIGHT);
    player.tap(RIGHT);
    player.tap(B);
    player.wait(2);
    let credits = player.credits();
    player.fly_to(player.place(0));
    player.tap(Y);
    player.wait(3);
    assert_eq!(player.byte("mode"), BAR);
    // The Unset would have minded, but they gain nothing from a failure.
    assert_eq!((player.standing(), player.credits()), ([-10, 0, 0, -50], credits));
    assert_eq!(player.machine.save()[FINISHED], 0);
}

#[test]
fn the_wanted_ship_is_found_and_paid_for() {
    let mut save = pilot_at(0, 0, 5, 8, false);
    give(&mut save, 0, "hunt", (GOING, 1, 900, 0, BOUNTY));
    let mut player = resume(&save, 0);
    player.take_off();
    let quarry = player.role(1).expect("it is in this system");
    assert_eq!((quarry.hull, quarry.side, quarry.hostile), (2, SKIMMER, true));
    assert_eq!(player.others().iter().filter(|ship| player.peek(ship.address + 41) == 8).count(), 1, "its friend");
    player.wait(125);
    assert_eq!(player.message(), "Found Quarry.");
    for _ in 0..8 {
        if player.job(0).1 != GOING {
            break;
        }
        fight(&mut player, 1, true);
    }
    assert_eq!(player.job(0).1, DONE);
    let credits = player.credits();
    // Any port will do.
    player.fly_to(player.place(0));
    player.tap(Y);
    player.wait(3);
    assert_eq!((player.byte("mode"), player.credits()), (BAR, credits + 900));
    assert_eq!(player.late(), 0);
}

/// Take off with an escort and fight whoever comes. Returns how it ended.
fn guard(wait: u32) -> u8 {
    let mut save = pilot_at(0, 0, 5, 8, false);
    give(&mut save, 0, "guard", (GOING, 0, 800, 0, ESCORT));
    let mut player = resume(&save, wait);
    player.take_off();
    let charge = player.role(4).expect("it takes off too");
    assert_eq!((charge.hull, charge.side, charge.hostile, charge.shield), (3, CIVIL, false, 140));
    // The player cannot leave it, by landing or by jumping.
    player.tap(Y);
    player.wait(2);
    assert_eq!((player.byte("mode"), player.message()), (FLY, "Wait.".into()));
    player.set_course(1);
    player.tap(R);
    assert_eq!((player.byte("warp_state"), player.message()), (0, "Wait.".into()));
    let mut attacked = false;
    for count in 0..4000 {
        let Some(me) = player.ship(0) else { return 0 };
        attacked |= player.message() == "Attack.";
        let state = player.job(0).1;
        if state != GOING {
            assert_eq!(player.message(), if state == DONE { "Safe." } else { "Lost." });
            assert!(player.role(4).is_none() && attacked);
            assert_eq!(player.late(), 0);
            return state;
        }
        let charge = player.role(4).unwrap();
        assert_ne!(me.target, charge.address, "nobody aims at a friend");
        let foe = player.others().into_iter().find(|ship| ship.address == me.target && ship.hostile);
        let goal = foe.unwrap_or(charge);
        let (x, y) = (goal.at.0 - me.at.0, goal.at.1 - me.at.1);
        let off = turn_between(me.heading, heading(x, y)).abs();
        let mut held = player.toward(heading(x, y));
        held |= if x.hypot(y) > 70.0 && off < 24.0 { UP } else { 0 };
        held |= if foe.is_some() && off < 12.0 { A } else { 0 };
        held |= if count % 20 == 0 && foe.is_none() { X } else { 0 };
        player.frame(held);
    }
    panic!("it never got anywhere");
}

#[test]
fn an_escorted_ship_gets_there_if_someone_fights_for_it() {
    let ends = std::thread::scope(|scope| {
        let runs: Vec<_> = (0..6).map(|wait| scope.spawn(move || guard(wait))).collect();
        runs.into_iter().map(|run| run.join().unwrap()).collect::<Vec<_>>()
    });
    assert!(ends.iter().filter(|end| **end == DONE).count() >= 3, "{ends:?}");
}

/// At Set Point with crates, until customs have made up their mind. None if nobody came.
fn customs(wait: u32, hidden: u8) -> Option<Player> {
    let mut save = pilot_at(4, 11, 5, 4, false);
    save[4..8].copy_from_slice(&5000_u32.to_le_bytes());
    save[25] = if hidden > 0 { 0 } else { 2 }; // Ferment
    save[usize::from(PARTS) + 9] = hidden;
    give(&mut save, 0, "crates", (GOING, 9, 500, 3, SMUGGLING));
    stand(&mut save, [0, 0, 0, 0]); // and the Skimmers leave everyone be
    let mut player = resume(&save, wait);
    player.take_off();
    for _ in 0..4000 {
        player.frame(0);
        if player.byte("mode") == HAIL || player.message() == "Clear." {
            return Some(player);
        }
        player.ship(0)?;
    }
    None
}

#[test]
fn customs_take_what_they_find_or_shoot() {
    let mut player = (0..8).find_map(|wait| customs(wait, 0)).expect("a patrol comes by");
    // 200, and 100 for each of 5 tons.
    assert_eq!((player.byte("mode"), player.hail_price()), (HAIL, 700));
    let mut other = Player { machine: player.machine.clone() };
    player.tap(A);
    player.wait(3);
    assert_eq!((player.byte("mode"), player.message()), (FLY, "Fined.".into()));
    assert_eq!((player.credits(), player.cargo()[5], player.job(0).1), (4300, 0, FAILED));
    assert_eq!(player.standing()[0], -2);
    assert!(player.others().iter().all(|ship| ship.side != ACCORD || !ship.hostile));

    other.tap(DOWN);
    other.tap(A);
    other.wait(3);
    assert_eq!((other.byte("mode"), other.message()), (FLY, "Ran.".into()));
    assert_eq!((other.credits(), other.cargo()[5], other.job(0).1), (5000, 2, GOING));
    assert_eq!(other.standing()[0], -8);
    let me = other.me().address;
    assert!(other.others().iter().any(|ship| ship.side == ACCORD && ship.hostile && ship.target == me));
}

#[test]
fn a_hidden_hold_fools_most_patrols() {
    let found = std::thread::scope(|scope| {
        let runs: Vec<_> = (0..4)
            .map(|run| {
                scope.spawn(move || (run * 10..run * 10 + 10).filter_map(|wait| customs(wait, 1)).collect::<Vec<_>>())
            })
            .collect();
        runs.into_iter()
            .flat_map(|run| run.join().unwrap())
            .map(|player| player.byte("mode") == HAIL)
            .collect::<Vec<_>>()
    });
    let caught = found.iter().filter(|caught| **caught).count();
    // One in five.
    assert!(found.len() >= 20 && caught >= 1 && caught * 5 <= found.len() * 2, "{caught} of {}", found.len());
}

#[test]
fn a_port_that_hates_the_pilot_wants_a_bribe() {
    let mut save = pilot_at(4, 11, 5, 4, false);
    save[4..8].copy_from_slice(&1000_u32.to_le_bytes());
    stand(&mut save, [-45, 0, 0, 0]);
    let mut player = resume(&save, 0);
    player.take_off();
    assert!(player.others().iter().all(|ship| ship.side != ACCORD || ship.hostile), "its patrols attack");
    player.tap(Y);
    player.wait(3);
    assert_eq!((player.byte("mode"), player.hail_price()), (HAIL, 450));
    player.tap(B);
    player.wait(3);
    assert_eq!((player.byte("mode"), player.credits()), (FLY, 1000));
    player.tap(Y);
    player.wait(3);
    player.tap(A);
    player.wait(3);
    assert_eq!((player.byte("mode"), player.credits(), player.standing()[0]), (HAIL, 550, -35));
    player.tap(A);
    player.wait(3);
    assert_eq!((player.byte("mode"), player.machine.save()[11]), (LANDED, 11));

    // Without the money there is no way in.
    save[4..8].copy_from_slice(&449_u32.to_le_bytes());
    let mut player = resume(&save, 0);
    player.take_off();
    player.tap(Y);
    player.wait(3);
    player.tap(A);
    player.wait(3);
    assert_eq!((player.byte("mode"), player.credits()), (HAIL, 449));

    // At -29 they only grumble.
    stand(&mut save, [-29, 0, 0, 0]);
    let mut player = resume(&save, 0);
    player.take_off();
    assert!(player.others().iter().all(|ship| !ship.hostile));
    player.tap(Y);
    player.wait(3);
    assert_eq!(player.byte("mode"), LANDED);
}

#[test]
fn skimmers_can_be_talked_out_of_shooting() {
    let skimmers = |standing: i8| {
        let mut save = pilot_at(14, 22, 5, 4, false);
        stand(&mut save, [0, 0, 0, standing]);
        let mut player = resume(&save, 0);
        player.take_off();
        let ships: Vec<Ship> = player.others().into_iter().filter(|ship| ship.side == SKIMMER).collect();
        assert!(!ships.is_empty());
        ships.iter().filter(|ship| ship.hostile).count() * 2 > ships.len()
    };
    assert!(skimmers(-50) && skimmers(-30) && !skimmers(-29));
}

#[test]
fn factions_remember_whom_the_pilot_shoots() {
    // Fight at the Skimmers' home until some are gone: they mind, and the others do not.
    let mut save = pilot_at(14, 22, 5, 8, false);
    stand(&mut save, [0, 19, 20, -50]);
    let mut player = resume(&save, 0);
    player.take_off();
    let kills = fight(&mut player, 2, true) as i8;
    assert_eq!(player.standing(), [kills, 20, 20, -50 - 2 * kills]);

    // One shot at an honest ship is enough for the Accord to hear of it.
    let mut player = Player::flying(0);
    let honest = loop {
        player.tap(X);
        let target = player.me().target;
        match player.others().into_iter().find(|ship| ship.address == target) {
            Some(ship) if ship.side == CIVIL => break ship.address,
            _ => player.wait(5),
        }
    };
    for _ in 0..6000 {
        let me = player.me();
        let Some(foe) = player.others().into_iter().find(|ship| ship.address == honest) else { break };
        if foe.hostile || me.target != honest {
            break;
        }
        let (x, y) = (foe.at.0 - me.at.0, foe.at.1 - me.at.1);
        let time = x.hypot(y) / 3.5;
        let to = heading(x + (foe.speed.0 - me.speed.0) * time, y + (foe.speed.1 - me.speed.1) * time);
        let close = if x.hypot(y) > 60.0 { UP } else { 0 };
        player.frame(player.toward(to) | close | A);
    }
    assert_eq!(player.standing()[0], -1);
}

#[test]
fn a_pilot_from_before_there_were_jobs_carries_on() {
    let mut save = vec![0xFF; 8192];
    save[..136].copy_from_slice(&pilot_at(0, 1, 3, 4, false)[..136]);
    save[2] = 2;
    save[26..35].copy_from_slice(&[1, 0, 2, 0, 0, 1, 1, 0, 1]);
    let mut player = resume(&save, 0);
    assert_eq!((player.byte("mode"), player.pilot(2)), (LANDED, 3));
    let parts: Vec<u8> = (0..16).map(|part| player.pilot(PARTS + part)).collect();
    assert_eq!(parts, [1, 0, 2, 0, 0, 1, 1, 0, 1, 0, 0, 0, 0, 0, 0, 0]);
    assert_eq!((player.standing(), player.job(0).0, player.pilot(FINISHED as u16)), ([0, 0, 0, -50], 0, 0));
    player.enter_bar();
}

#[test]
fn a_job_that_is_no_longer_in_the_file_is_forgotten() {
    let mut save = pilot_at(0, 0, 1, 4, false);
    give(&mut save, 0, "a-job-from-long-ago", (GOING, 1, 300, 4, DELIVERY));
    give(&mut save, 1, "crates", (GOING, 11, 500, 3, SMUGGLING));
    let player = resume(&save, 0);
    assert_eq!(player.byte("mode"), LANDED);
    assert_eq!((player.job(0), player.job(1).0), ((0, 0, 0, 0, 0), key("crates")));
}

#[test]
fn someone_who_hates_the_pilot_sends_hunters_now_and_then() {
    let hunted = |wait: u32, standing: i8| {
        let mut save = pilot_at(0, 0, 5, 4, false);
        stand(&mut save, [0, standing, 0, 0]);
        let mut player = resume(&save, wait);
        player.take_off();
        player.set_course(1);
        player.jump();
        let hunters: Vec<Ship> =
            player.others().into_iter().filter(|ship| player.peek(ship.address + 41) == 8).collect();
        assert!(hunters.iter().all(|ship| ship.side == 2 && ship.hostile), "{hunters:?}");
        !hunters.is_empty()
    };
    let count = |standing: i8| {
        std::thread::scope(|scope| {
            let runs: Vec<_> = (0..4)
                .map(|run| scope.spawn(move || (0..10).filter(|wait| hunted(run * 10 + wait, standing)).count()))
                .collect();
            runs.into_iter().map(|run| run.join().unwrap()).sum::<usize>()
        })
    };
    // One time in six.
    assert!((2..=14).contains(&count(-60)));
    assert_eq!(count(-59), 0);
}

#[test]
fn mashing_buttons_in_bars_never_stops_the_machine() {
    let mash = |seed: u32| {
        let mut state = seed;
        let mut save = pilot_at(0, 0, 5, 4, false);
        busy(&mut save, seed, 0);
        save[JOBS + 2] = 2 + (seed % 2) as u8; // one is over, for better or worse
        for _ in 0..12 {
            save[8] = random(&mut state) as u8;
            let mut player = resume(&save, 0);
            for _ in 0..250 {
                let held =
                    [LEFT, RIGHT, RIGHT, UP, DOWN, DOWN, A, A, A, A, B, X, START][random(&mut state) as usize % 13];
                player.hold(held, 1 + random(&mut state) % 3);
                player.wait(random(&mut state) % 4);
                match player.byte("mode") {
                    FLY => break,
                    LANDED if player.byte("port_choice") != BAR_LINE => player.choose(BAR_LINE),
                    _ => (),
                }
            }
        }
    };
    std::thread::scope(|scope| (0..8).for_each(|seed| drop(scope.spawn(move || mash(seed)))));
}
