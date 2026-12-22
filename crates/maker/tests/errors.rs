//! Every mistake is reported on its line, with a suggested fix.

mod common;

use common::{project, room, try_build};

/// Check the one error that a script gives, as `problem / fix`. The script is `on start`.
fn script_error(line: &str, expected: &str) {
    script_errors(&format!("      {line}\n"), expected);
}

fn script_errors(lines: &str, expected: &str) {
    let objects = format!(
        "object Thing\n  variable goal = Main\n  script\n    on start\n{lines}object Gem\n  variable worth = 1\n"
    );
    let text = project("  variable score = 0\n", &format!("{objects}{}", room(&[], "  place Thing 8 8\n")));
    check(&text, expected);
}

fn section_error(sections: &str, expected: &str) {
    check(&project("", &format!("{sections}{}", room(&[], ""))), expected);
}

fn check(text: &str, expected: &str) {
    let errors = match try_build(text) {
        Ok(_) => panic!("this built, but should say {expected}\n{text}"),
        Err(errors) => errors,
    };
    let shown: Vec<String> =
        errors.iter().map(|error| error.split_once("error: ").unwrap().1.replace("\n  fix: ", " / ")).collect();
    assert_eq!(shown.join("\n"), expected);
}

#[test]
fn mistakes_in_the_form_of_scripts() {
    for (line, expected) in [
        ("if score = 3", "`if score = 3` sets a value instead of asking / use `==` to ask if two values are equal"),
        ("score == 3", "`score == 3` asks instead of setting a value / use a single `=` to set it"),
        ("score++", "`++` has no meaning in a script / write `+= 1`"),
        ("score", "`score` does nothing / write `score = 0` to set it, or `score()` to do it"),
        ("score + 1", "`score + 1` does nothing / write `score = 0` to set it, or `score()` to do it"),
        ("score = ", "`score =` stops too soon / finish it with a value, such as a number"),
        ("score = (1 + 2", "`score = (1 + 2` has a `(` that is never closed / add a `)`"),
        ("score = 1 2", "`2` is not expected in `score = 1 2` / remove it, or start a new line"),
        ("score = 1 && 2", "`&&` has no meaning in a script / write `and`"),
        ("score = !score", "`!` has no meaning in a script / write `not`"),
        (
            "score = 1 < 2 < 3",
            "`score = 1 < 2 < 3` compares three things at once / compare them two at a time, as in `x > 10 and x < 20`",
        ),
        ("score = 40000", "40000 is too large / use numbers from -32768 to 32767"),
        ("write(0, 0, \"HI)", "this text has no end / add a `\"` after it"),
        ("write(0, 0, 'HI')", "`'` has no meaning in a script / put text in double quotes, as in \"SCORE\""),
        ("score = $5", "`$` has no meaning in a script / remove it"),
        ("var n = 5", "`var` has no meaning in a script / leave it out; setting a variable makes it"),
        ("return", "`return` has no meaning in a script / write `stop`"),
        ("score = 5:", "`score = 5:` ends with a `:` / remove the `:`; indenting the next lines is enough"),
        ("other.go()", "`other.go(` has no meaning in a script / use a variable, as in `other.x`"),
    ] {
        script_error(line, expected);
    }
    script_errors(
        "      if score == 1\n      else\n        score = 1\n",
        "`if score == 1` has nothing to do / add lines under it, indented by 2 spaces",
    );
    script_errors("      score = 1\n        score = 2\n", "nothing can go under `score = 1` / indent this line less");
    script_errors("      else\n        score = 2\n", "`else` does not follow an `if` / line it up with its `if`");
    script_errors(
        "      if score == 1\n        stop\n      else\n        stop\n      else\n        stop\n",
        "`else` does not follow an `if` / line it up with its `if`",
    );
    script_errors(
        "      score = 1\n    on start\n      score = 2\n",
        "there is already an `on start` on line 10 / put the lines of both under one of them",
    );
    script_errors(
        "      score = 1\n    on jump\n      score = 2\n",
        "`on jump` is not something that happens / use `on start`, `on update`, `on touch Name`, `on timer` or `on leave`",
    );
    script_errors(
        "      score = 1\n    on update:\n      score = 2\n",
        "`on update:` ends with a `:` / remove the `:`; indenting the next lines is enough",
    );
    script_errors(
        "      score = 1\n    func bounce\n      score = 2\n",
        "`func` has no meaning in a script / write `to` and a name, as in `to bounce`",
    );
    script_errors(
        "      score = 1\n    on update\n",
        "`on update` has nothing to do / add lines under it, indented by 2 spaces",
    );
}

#[test]
fn mistakes_in_names_and_kinds() {
    for (line, expected) in [
        ("score = scroe", "nothing is called `scroe` / did you mean `score`?"),
        ("score = banana", "nothing is called `banana` / set it first, as in `banana = 0` under `on start`"),
        ("score = Small", "`Small` is an image, not a variable / write `image = Small` to show it"),
        ("Gem = 5", "`Gem` is an object, not a variable / use one of its variables, as in `Gem.x`"),
        ("score = Gem.wort", "`Gem` has no variable `wort` / did you mean `Gem.worth`?"),
        ("score = Gen.worth", "there is no object called `Gen` / did you mean `Gem`?"),
        ("score = other.x", "there is no `other` here / use it under `on touch Name`, for what is touched"),
        ("new.x = 5", "it is not certain what `new` is here / use it after `spawn`, with nothing indented in between"),
        ("on_ground = 1", "`on_ground` cannot be set / the game works it out; you can only read it"),
        (
            "image = 5",
            "5 is a number, and this needs an image / use the name of an image, or a variable that holds one",
        ),
        ("image = Smal", "there is no image called `Smal` / did you mean `Small`?"),
        (
            "image = goal",
            "`goal` is a room, and this needs an image / use the name of an image, or a variable that holds one",
        ),
        ("score = goal + 1", "`goal` is a room, and this needs a number / use a number, or a variable that holds one"),
        (
            "if room == 1\n        stop",
            "1 is a number, and this needs a room / use the name of a room, or a variable that holds one",
        ),
        ("score = \"HI\"", "\"HI\" is text, and this needs a number / use a number, or a variable that holds one"),
        (
            "score = tile_at(x, y)",
            "`tile_at(...)` is a tile, and this needs a number / use a number, or a variable that holds one",
        ),
        ("score = play(Beep)", "`play` gives no value / write `play(sound)` on a line of its own"),
        (
            "random(5)",
            "`random` gives a value, and nothing uses it / put it in a condition or a variable, as in `n = random(n)`",
        ),
        ("spwan(Gem, 1, 2)", "nothing is called `spwan(` / did you mean `spawn`?"),
        ("explode()", "nothing is called `explode(` / add `to explode` to this script, with what it does under it"),
        ("spawn(Gem, 1)", "`spawn` takes 3 values, not 2 / write it as `spawn(object, x, y)`"),
        ("spawn(5, 1, 2)", "`spawn` needs the name of an object / use one of these: `Thing`, `Gem`"),
        ("score = held(Z)", "there is no button called `Z` / did you mean `A`?"),
        (
            "score = held(1)",
            "`held` needs a button / use one of these: `Up`, `Down`, `Left`, `Right`, `A`, `B`, `X`, `Y`, `L`, `R`, `Start`, `Select`",
        ),
        ("score = touching(Gm)", "no object or tile is called `Gm` / did you mean `Gem`?"),
        ("remove(5)", "`remove` needs an object / write `remove(self)` or `remove(other)`"),
        ("score = 5 / 0", "this divides by 0 / divide by another number"),
        (
            "write(0, 0)",
            "`write` has nothing to write / add text or a number after the row, as in `write(0, 0, \"HELLO\")`",
        ),
        ("write(0, 0, \"é\")", "the font has no `É` / use English letters, digits and the marks up to `@`"),
        ("n = 5\n      n = Small", "`Small` is an image, not a variable / write `image = Small` to show it"),
    ] {
        script_error(line, expected);
    }
    script_errors(
        "      stop\n    on touch Gme\n      stop\n",
        "no object or tile is called `Gme` / did you mean `Gem`?",
    );
    script_errors(
        "      stop\n    on touch Coin\n      other.x = 5\n",
        "`other.x` cannot be set / the game works it out; you can only read it",
    );
    script_errors(
        "      stop\n    on touch Coin\n      score = other.worth\n",
        "`other` is a tile here / use only its `x` and `y`, or `remove(other)`",
    );
    script_errors(
        "      stop\n    to pop\n      stop\n    on update\n      pop(1)\n",
        "`pop` takes nothing in its parentheses / write `pop()`",
    );
    // After an `if` that may spawn something else, `new` could be either.
    script_errors(
        "      spawn(Gem, 1, 1)\n      if score > 1\n        spawn(Thing, 1, 1)\n      new.worth = 2\n",
        "it is not certain what `new` is here / use it after `spawn`, with nothing indented in between",
    );
}

#[test]
fn mistakes_in_sections() {
    for (section, expected) in [
        ("objekt Slime\n", "there is no section called `objekt` / did you mean `object`?"),
        ("object\n", "this object has no name / write `object Slime`, or another name"),
        ("object 2nd\n", "`2nd` cannot be a name / use letters, digits and `_`, with a letter first and no spaces"),
        (
            "object My Slime\n",
            "`My Slime` cannot be a name / use letters, digits and `_`, with a letter first and no spaces",
        ),
        ("object a__b\n", "`a__b` cannot be a name / use a single `_`, and only between other letters"),
        ("object room\n", "`room` already means something in scripts / use another name"),
        ("object A\nobject A\n", "there is already an object called `A`, on line 6 / use another name"),
        ("object A\n  imgae Small\n", "`object` has no `imgae` / did you mean `image`?"),
        ("object A\n  image Smll\n", "there is no image called `Smll` / did you mean `Small`?"),
        ("object A\n  image\n", "`image` is empty / write its value after it, on the same line"),
        ("object A\n  image Small\n  image Big\n", "there is already a `image` here / keep one of them"),
        (
            "object A\n  box 1 2 3\n",
            "`1 2 3` is not a box / write its left, top, width and height in pixels, inside 32 by 32, as in `box 2 4 12 12`",
        ),
        ("object A\n  depth top\n", "`top` is not one of the choices / use one of these: `behind`, `normal`, `front`"),
        (
            "object A\n  behavior fly\n",
            "`fly` is not one of the choices / use one of these: `platformer`, `walker`, `patrol`, `falls`, `solid`",
        ),
        (
            "object A\n  behavior walker jump=3\n",
            "`jump=3` is not a setting of `walker` / use `speed`, as in `speed=1`",
        ),
        ("object A\n  behavior solid speed=3\n", "`speed=3` is not a setting of `solid` / it has none"),
        ("object A\n  behavior walker speed=9\n", "`speed` cannot be 9 / use 0 to 8 pixels a frame"),
        (
            "object A\n  behavior walker\n  behavior falls\n",
            "this object already has a behavior that moves it / keep one of them",
        ),
        ("object A\n  variable n\n", "the variable `n` has no first value / write `variable n = 0`"),
        (
            "object A\n  variable n = Nope\n",
            "nothing is called `Nope` / use a number, or the name of an image, tile, room or sound",
        ),
        ("object A\n  variable x = 5\n", "`x` already means something in scripts / use another name"),
        ("object A\n  variable n = 5\n  variable n = 6\n", "`n` is already a variable, on line 7 / use another name"),
        ("sound A\n  note H4\n", "`H4` is not a note / use C0 to G9, with `#` for a sharp, as in `F#4`"),
        ("sound A\n  slide 30\n", "a slide of 30 is too fast / use -24 to 24 semitones a frame"),
        ("sound A\n  length 0\n", "`0` does not fit here / use a whole number from 1 to 255"),
        ("image A\n", "`image A` has no picture / add `picture`, with 16 rows of 16 characters under it"),
        (
            "image A\n  size 7\n",
            "`image A` has no picture / add `picture`, with 16 rows of 16 characters under it\n`7` is not one of the choices / use one of these: `4`, `8`, `16`, `32`",
        ),
        (
            "image A\n  size 4\n  colors a=9\n  picture\n    aaaa\n    aaa\n    aaab\n    aaaa\n",
            "this row has 3 characters, not 4 / use the same number in every row, with `.` where there is nothing\n`b` has no meaning here / add it to `colors`, or use one that is there",
        ),
        (
            "image A\n  size 4\n  colors a=9\n  picture\n    aaaa\n",
            "this picture has 1 rows, not 4 / draw 4 rows of 4 characters under it",
        ),
        (
            "image A\n  size 4\n  colors .=9\n  picture\n    ....\n    ....\n    ....\n    ....\n",
            "`.` always means nothing is there / use another character",
        ),
        (
            "image A\n  size 4\n  colors a=9 a=8\n  picture\n    ....\n    ....\n    ....\n    ....\n",
            "`a` already has a meaning / use another character",
        ),
        (
            "image A\n  size 4\n  colors b:5\n  picture\n    ....\n    ....\n    ....\n    ....\n",
            "`b:5` does not say what a character stands for / write one character, `=` and its meaning, with no spaces, as in `g=77`",
        ),
        (
            "image A\n  size 4\n  colors c=300\n  picture\n    ....\n    ....\n    ....\n    ....\n",
            "`300` does not fit here / use a whole number from 1 to 255",
        ),
    ] {
        section_error(section, expected);
    }
}

#[test]
fn mistakes_in_rooms() {
    let gem = "object Gem\n  variable worth = 1\n  script\n    on start\n      size = 2\n";
    for (lines, expected) in [
        ("  place Gme 8 8\n", "there is no object called `Gme` / did you mean `Gem`?"),
        ("  place Gem 8\n", "`place Gem 8` is not complete / write an object, x and y, as in `place Slime 16 80`"),
        ("  place Gem 8 eight\n", "`eight` does not fit here / use a whole number from -128 to 1024"),
        ("  place Gem 8 8 wort=2\n", "`Gem` has no `variable` line for `wort` / did you mean `worth`?"),
        (
            "  place Gem 8 8 size=2\n",
            "`Gem` has no `variable` line for `size` / add `variable size = 0` to `object Gem`",
        ),
        ("  place Gem 8 8 worth=Main\n", "`Main` is not a number / this variable holds a number, so give it one"),
        (
            "  place Gem 8 8 5\n",
            "`5` does not set a variable / write a variable of the object, `=` and a value, with no spaces, as in `lives=2`",
        ),
        ("  follow Gme\n", "there is no object called `Gme` / did you mean `Gem`?"),
        ("  tiles x=Wal\n", "there is no tile called `Wal` / did you mean `Wall`?"),
        ("  tiles o=Wall\n", "`o` already has a meaning / use another character"),
    ] {
        check(&project("", &format!("{gem}{}", room(&[], lines))), expected);
    }
    check(
        &project("", &format!("{gem}{}", room(&[], &"  place Gem 8 8\n".repeat(65)))),
        "this room starts with 65 objects, and 64 is the most / make some of them tiles, or spread them over more rooms",
    );
    let short = project("", &format!("room Main\n  map\n{}", "    ................\n".repeat(15)));
    check(&short, "this map is 15 tiles high / use 16 to 64; a screen shows 16");
    check(&project("", "room Main\n"), "`room Main` has no `map` / add a line under it such as `map`");
}

#[test]
fn mistakes_in_the_game() {
    let build = |game: &str| format!("slime maker 1\n{game}{}{}", room(&[], ""), common::art());
    for (game, expected) in [
        ("", "the project has no `game` section / add `game`, with a `title`, an `id` and a `start` under it"),
        ("game\n  title T\n  id t\n  start Mian\n", "there is no room called `Mian` / did you mean `Main`?"),
        (
            "game\n  title T\n  id Big Game\n  start Main\n",
            "`Big Game` cannot be an ID / use 1 to 8 lowercase letters, digits, `-` or `_`",
        ),
        ("game\n  id t\n  start Main\n", "`game` has no `title` / add a line under it such as `title My Game`"),
    ] {
        check(&build(game), expected);
    }
    check("hello\n", "this is not a Slime Maker project / start with the line `slime maker 1`");
    check("", "this is not a Slime Maker project / start with the line `slime maker 1`");
}

/// Each error is on the line it is about, and all of them come in order.
#[test]
fn errors_name_their_lines() {
    let text = "slime maker 1\ngame\n  title T\n  id t\n  start Main\nobject A\n  script\n    on start\n      n = m\n      q()\nobject A\nroom Main\n  map\n";
    let errors = try_build(&(text.to_string() + &"    ................\n".repeat(16))).unwrap_err();
    let lines: Vec<&str> = errors.iter().map(|error| error.split(": ").next().unwrap()).collect();
    assert_eq!(lines, ["test.maker:9", "test.maker:10", "test.maker:11"]);
}
