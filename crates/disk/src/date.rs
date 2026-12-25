//! Dates as the computer counts them: seconds since 1995 began.

const DAY: u32 = 24 * 60 * 60;
const FIRST_YEAR: u32 = 1995;

fn days_in_year(year: u32) -> u32 {
    if is_leap(year) { 366 } else { 365 }
}

fn is_leap(year: u32) -> bool {
    year.is_multiple_of(4) && !year.is_multiple_of(100) || year.is_multiple_of(400)
}

fn days_in_month(year: u32, month: u32) -> u32 {
    match month {
        2 if is_leap(year) => 29,
        2 => 28,
        4 | 6 | 9 | 11 => 30,
        _ => 31,
    }
}

/// `1995-12-25 09:30:00`
pub fn to_text(seconds: u32) -> String {
    let (mut days, time) = (seconds / DAY, seconds % DAY);
    let mut year = FIRST_YEAR;
    while days >= days_in_year(year) {
        days -= days_in_year(year);
        year += 1;
    }
    let mut month = 1;
    while days >= days_in_month(year, month) {
        days -= days_in_month(year, month);
        month += 1;
    }
    format!("{year}-{month:02}-{:02} {:02}:{:02}:{:02}", days + 1, time / 3600, time / 60 % 60, time % 60)
}

/// Read a date such as `1995-12-25 09:30`, with or without seconds.
pub fn parse(text: &str) -> Result<u32, String> {
    let wrong = || format!("`{text}` is not a date from 1995 to 2130: write it as `1995-12-25 09:30`");
    let numbers = |text: &str, between: char| -> Option<Vec<u32>> {
        let good = |part: &str| part.bytes().all(|c| c.is_ascii_digit()) && part.len() <= 4;
        text.split(between).map(|part| part.parse().ok().filter(|_| good(part))).collect()
    };
    let (date, time) = text.split_once(' ').ok_or_else(wrong)?;
    let (date, time) = numbers(date, '-').zip(numbers(time, ':')).ok_or_else(wrong)?;
    let ([year, month, day], [hour, minute, rest @ ..]) = (&date[..], &time[..]) else { return Err(wrong()) };
    let second = match rest {
        [] => 0,
        [second] => *second,
        _ => return Err(wrong()),
    };
    let good = (FIRST_YEAR..=2130).contains(year)
        && (1..=12).contains(month)
        && (1..=days_in_month(*year, *month)).contains(day)
        && *hour < 24
        && *minute < 60
        && second < 60;
    if !good {
        return Err(wrong());
    }
    let years: u32 = (FIRST_YEAR..*year).map(days_in_year).sum();
    let months: u32 = (1..*month).map(|month| days_in_month(*year, month)).sum();
    Ok((years + months + day - 1) * DAY + hour * 3600 + minute * 60 + second)
}

#[test]
fn dates_are_right_and_come_back() {
    // From `date -u -d "$text" +%s`, less the 788918400 of 1995.
    for (text, seconds) in [
        ("1995-01-01 00:00:00", 0),
        ("1995-12-25 09:30:15", 30_965_415),
        ("1996-02-29 23:59:59", 36_719_999),
        ("2000-03-01 00:00:00", 162_950_400),
        ("2026-12-25 12:00:00", 1_009_281_600),
        ("2100-03-01 00:00:00", 3_318_624_000),
    ] {
        assert_eq!((parse(text), to_text(seconds)), (Ok(seconds), text.into()), "{text}");
    }
    assert_eq!(parse("1995-01-02 01:01"), Ok(DAY + 3660));
    for text in ["", "1995-12-25", "1994-12-31 00:00", "2131-01-01 00:00", "1995-02-29 00:00", "1995-13-01 00:00"] {
        assert!(parse(text).is_err(), "{text}");
    }
    for text in ["1995-01-01 24:00", "1995-01-01 00:60", "1995-01-01 1:2:3:4", "1995-01-+1 00:00", "a-b-c d:e"] {
        assert!(parse(text).is_err(), "{text}");
    }
}
