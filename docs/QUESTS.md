# Quest files

A quest file holds the people, jobs and conversations of a game, apart from its code. It is a [YAML](https://yaml.org) file. `.include "quests.yaml"` turns it into tables and texts when the game is built, and mistakes in it are reported like those in code, with the line and a fix.

*Galaxy of Slime* uses this format. Its file is [`games/galaxy/quests.yaml`](../games/galaxy/quests.yaml). To change what someone says, or to add a job, edit only that file.

The examples on this page are parts of one complete file. A test builds it.

## Writing text

- Write text as it is. Long text can go below its name, after `>-`, and line breaks there become spaces.
- **Put quotes around text that has `: ` or ` #` in it, or that starts with a symbol.** Either kind works. Inside `'single quotes'`, write `''` for an apostrophe.
- The game shows plain English letters, digits and symbols. Curly quotes, long dashes and `…` are turned into plain ones.
- Each text has a most it can hold, given below in letters. Longer text is an error, not cut off.
- Some texts can have **slots**, which the game fills in: `Take {tons} t to {place}.`

| Slot | Becomes |
|---|---|
| `{place}` | Where the job goes. For an escort, the place it leaves from |
| `{system}` | The system that place is in |
| `{pay}` | What the job pays, such as `950 cr` |
| `{tons}` | The number of tons |
| `{cargo}` | The job's `cargo` |
| `{ship}` | The name of the job's ship |
| `{price}` | A bribe or a fine. Only in `radio` |

## Bars

One for each place, by the place's short name.

```yaml
bars:
  pectin:
    name: The Jam Jar
    keeper: Preserva
    says:
      - Sit anywhere that isn't sticky. So, stand.
      - The jam is fresh. The news isn't.
    to-friends: For you, the good jar.
    to-enemies: I'll serve you. I won't enjoy it.
```

| Name | Letters | Meaning |
|---|---|---|
| `name` | 24 | The name of the bar |
| `keeper` | 14 | Who stands behind the counter |
| `says` | 480 each | What the keeper may say. One text or a list. Each day, one is chosen |
| `to-friends` | 480 each | Said instead to those who the place's faction trusts. Optional |
| `to-enemies` | 480 each | Said instead to those it does not want there. Optional |

## People

Everyone who can take a seat. Up to three are in a bar at a time, and they change from day to day.

```yaml
people:
  marmalade:
    name: Aunt Marmalade
    about: Exporter of jams
    face: marmalade
    bars: [pectin, brine, salt-exchange]
    says:
      - No errands today, dear. Eat something.
```

| Name | Letters | Meaning |
|---|---|---|
| `name` | 20 | Who they are |
| `about` | 24 | One line below the name |
| `face` | | Their picture. [`scripts/galaxy-people.mjs`](../scripts/galaxy-people.mjs) draws them all |
| `bars` | | The places where they may be, or `anywhere` |
| `says` | 480 each | What they may say when they have no job to offer. One text or a list |

## Jobs

By a short name of your choice. Saved games remember jobs by that name, so everything else about a job can change later, but a job with a new name is a new job.

```yaml
jobs:
  jam-run:
    kind: delivery
    from: marmalade
    title: Jam for the front
    to: [curd-station, weep, terrine]
    tons: 4
    cargo: Marmalade
    pay: 300
    pay-per-jump: 150
    standing: {accord: 3}
    offer: >-
      Four tons of marmalade, dear, for {place} in {system}. I pay {pay}, and you may lick the lids.
    ask:
      - say: Why not post it?
        reply: The post arrives thinner than it left.
    yes: I'll carry it.
    no: I have no room.
    taken: Lovely. Keep it upright.
    done: Not a jar short! Here is {pay}.
    failed: All of it? On the floor of space? Oh, dear.

  the-jam-thief:
    kind: bounty
    from: marmalade
    title: The jam thief
    after: jam-run
    once: yes
    to: [slack]
    ship: {name: Sticky Finger, hull: tureen, side: skimmers}
    foes: {count: 1}
    pay: 1800
    standing: {accord: 4, skimmers: -2}
    offer: The {ship} took my best jars, and it hides in {system}. Would you have a word?
    done: He won't be spreading anything now. {pay}, as promised.
    failed: He sent me an empty jar. It was cruel.

  the-shy-barge:
    kind: escort
    from: marmalade
    title: The shy barge
    ship: {name: Slow Pour, hull: terrine}
    foes: {count: 2, side: skimmers}
    pay: 900
    offer: My barge, the {ship}, is leaving {place}, and she is being watched. See her off safely?
    done: Every jar is safe.
    failed: She was only a barge.
```

| Name | Letters | Meaning |
|---|---|---|
| `kind` | | See below |
| `from` | | Who offers it, from `people` |
| `title` | 24 | Shown in the list of jobs |
| `to` | | Where it goes: one place, or a list to choose from. Every kind but `escort` |
| `tons`, `cargo` | 20 | How much is carried, 1 to 90, and what. `delivery`, `passengers` and `smuggling` |
| `ship` | 20 | Its `name`, `hull` and `side`. `bounty` and `escort`. Without `side`, it is independent |
| `foes` | | Ships that attack: a `count` of 1 to 5 and their `side`. Needed for `escort`, optional for `bounty`, where they fly with the target |
| `pay` | | Credits, up to 60,000 |
| `pay-per-jump` | | Credits added for each jump there. Optional |
| `standing` | | How much each faction's opinion changes when it is done, −100 to 100. Optional |
| `needs` | | The least opinion of each faction for it to be offered. Optional |
| `after` | | One or two jobs that must have been done before. Optional |
| `once` | | `yes` if it is never offered again once done. Optional |
| `offer` | 480 | How they ask |
| `ask` | 23, 480 | Up to two questions: what the player can `say`, and the `reply`. Optional |
| `yes`, `no` | 23 | How the player answers. Optional |
| `taken` | 480 | Said after a yes. Optional |
| `done`, `failed` | 480 | Said at the end |

| Kind | What the player does |
|---|---|
| `delivery` | Takes cargo to a place. It fills the hold until then |
| `passengers` | The same with people, who take up tons too |
| `smuggling` | The same with cargo that patrols of the Accord look for |
| `bounty` | Destroys a ship in the system of `to`, then lands anywhere to be paid |
| `escort` | Flies along with a ship that takes off with the player, until it is safe |

**Factions** are `accord`, `unset`, `bloom` and `skimmers`, and for ships also `independents`. Opinions go from −100 to 100 and start at 0, but at −50 for Skimmers. From −30 down a faction's patrols attack, and from 30 up it trusts the player.

**A job that fails pays nothing**, and costs twice the opinion it would have earned.

## Radio

What is said in flight, at the bottom of the screen. Every line is needed.

```yaml
radio:
  accord:
    refused: You are not in the approved shape. A donation of {price} could be a mold.
    bribed: Your paperwork has improved.
    hunters: By order of the Accord, hold still.
  unset:
    refused: We know what you did. {price} would help us forget it.
    bribed: Water under the hull.
    hunters: This one's for the ships you popped.
  bloom:
    refused: You hurt us. We are still sore. {price} would be soothing.
    bribed: We feel better. So do you.
    hunters: We only want a hug.
  skimmers:
    refused: Parking is {price}. Not parking is worse.
    bribed: Welcome to the scum.
    hunters: That's them! Skim the lot!
  customs:
    scanning: Customs. Hold still, please.
    clear: Nothing to declare. Carry on.
    lost: Come back here!
    caught: We found something. Drop it and pay {price}, or explain it to our guns.
    fined: The Accord thanks you.
    ran: Stop that ship!
  escort:
    attack: They're here! Help!
    safe: We're clear. Thank you!
    lost: Oh, no.
    wait: Your escort still needs you.
  bounty:
    found: The {ship} is here.
```

| Name | Letters | When |
|---|---|---|
| `refused` | 110 | A place will not let the player land, unless they pay |
| `bribed` | 38 | They paid |
| `hunters` | 38 | Ships sent after the player arrive |
| `customs` `scanning`, `clear`, `lost` | 38 | A patrol looks into the hold, finds nothing, or is left behind |
| `customs` `caught` | 110 | It found something |
| `customs` `fined`, `ran` | 38 | The player paid, or did not |
| `escort` `attack`, `safe`, `lost`, `wait` | 38 | On an escort. `wait` is for trying to land too early |
| `bounty` `found` | 38 | In the system of a bounty |

## What the game gets

The names after `bars`, `to`, `face` and `hull` stand for constants that the game defines: `curd-station` is `PLACE_CURD_STATION`, and there are `FACE_` and `HULL_` in the same way. The factions are `SIDE_CIVIL`, `SIDE_ACCORD`, `SIDE_UNSET`, `SIDE_BLOOM` and `SIDE_SKIMMER`.

All texts are in one asset, `quest_text`. Each ends in 0, and the tables hold offsets in it, where 0 means that there is no text. A slot is one byte: 1 `{place}`, 2 `{system}`, 3 `{pay}`, 4 `{tons}`, 5 `{cargo}`, 6 `{ship}`, 7 `{price}`.

The tables go into the current bank. `QUEST_BARS` is the number of rows in `quest_bars`, and `QUEST_BARS_SIZE` the size of each, and the others are named in the same way. Offsets are in bytes, and `w` marks a word. A list is the address of a table in the same bank, or 0.

| Table | Row |
|---|---|
| `quest_bars` | 0 place, 2w `name`, 4w `keeper`, then lists of texts: 6w `says`, 8w `to-friends`, 10w `to-enemies` |
| `quest_people` | 0w `name`, 2w `about`, 4w list of texts `says`, 6w list of places `bars` (0 is anywhere), 8 `face` |
| `quest_jobs` | 0w key, 2 kind, 3 `from`, 4 `once`, 5 `tons`, 6w `pay`, 8w `pay-per-jump`, 10 `standing` for each faction, 14 `needs` (−128 is none), 18w and 20w keys of `after`, 22w list of places `to`, 24 hull, 25 side, 26 count of `foes`, 27 their side, 28w `title`, 30w `cargo`, 32w ship's name, 34w `offer`, 36w `say`, 38w `reply`, 40w and 42w the second question, 44w `yes`, 46w `no`, 48w `taken`, 50w `done`, 52w `failed` |
| `quest_radio` | 0w text. `RADIO_ACCORD_REFUSED` and so on are the rows |

A list of texts is a word with their number, then the offset of each. A list of places is a byte for each, then 255. The kinds are `QUEST_DELIVERY` to `QUEST_ESCORT`, in the order above. A key is a number made from the job's short name, for saved games.
