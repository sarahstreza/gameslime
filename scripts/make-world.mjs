// Turns the land and the airports of Slime Airlines into the two packs that the game reads. The files in
// `games/2/airlines/world` are what to edit; its README says how. Run this after any change there.
//
//     node scripts/make-world.mjs [folder]    the folder is `games/2/airlines/art` if it is left out
import { mkdirSync, readFileSync, writeFileSync } from "node:fs";
import { pathToFileURL } from "node:url";
import { AROUND, CELLS, KINDS, METERS, NAMES, TILE, height, latitude, longitude, width } from "./airlines-land.mjs";
import { decodePng } from "./png.mjs";

const HOME = new URL("../games/2/airlines/world/", import.meta.url);
const OUT = process.argv[2] ? pathToFileURL(`${process.argv[2]}/`) : new URL("../games/2/airlines/art/", import.meta.url);
const read = (name) => JSON.parse(readFileSync(new URL(name, HOME)));
const [regions, edits, airports] = ["regions.json", "edits.json", "airports.json"].map(read);
const { abs, cos, floor, hypot, max, min, round, sin } = Math;

/** Meters for a degree of latitude. */
const DEGREE = AROUND / 360;
const RADIANS = Math.PI / 180;

/** Meters to the east and north from one place to another, both as [latitude, longitude]. */
const between = ([lat, lon], [to, east]) => [(east - lon) * DEGREE * cos(lat * RADIANS), (to - lat) * DEGREE];
/** The place that is so many meters to the east and north. */
const step = ([lat, lon], [east, north]) => [lat + north / DEGREE, lon + east / DEGREE / cos(lat * RADIANS)];
/** The direction with this heading, and the one to its right. */
const along = (heading) => [sin(heading * RADIANS), cos(heading * RADIANS)];
const right = (heading) => along(heading + 90);

// ---- Runways ----

for (const airport of airports) {
  for (const runway of airport.runways) {
    const [east, north] = between(runway.from, runway.to);
    runway.length = hypot(east, north);
    runway.heading = (Math.atan2(east, north) / RADIANS + 360) % 360;
    runway.middle = [0, 1].map((i) => (runway.from[i] + runway.to[i]) / 2);
    runway.meters = max(18, runway.width * 0.3048);
    // The game paints numbers. A strip whose ends are called something else, such as E and W, gets those of its heading.
    runway.names = runway.names.map((name, end) => {
      if (/^\d{1,2}[LCR]?$/.test(name)) return name;
      const tens = round((runway.heading + end * 180 - airport.variation) / 10);
      return `${((tens + 71) % 36) + 1}`.padStart(2, "0");
    });
  }
  airport.runways.sort((a, b) => b.length - a.length);
  airport.at = [0, 1].map((i) => airport.runways.reduce((sum, runway) => sum + runway.middle[i], 0) / airport.runways.length);
}
const rank = { large: 2, medium: 1, small: 0 };
// Two airports that share land would pull it up and down, so the smaller one gives way.
const kept = airports.filter((airport) => !airports.some((other) => rank[other.size] > rank[airport.size] && hypot(...between(airport.at, other.at)) < 2500));

/** How far a place is from a runway's middle line, and how far along it, both in meters. */
function onRunway(runway, place) {
  const [east, north] = between(runway.middle, place);
  const [[x, z], [a, b]] = [along(runway.heading), right(runway.heading)];
  return { ahead: east * x + north * z, side: east * a + north * b };
}
function awayFrom(runway, place) {
  const { ahead, side } = onRunway(runway, place);
  return hypot(max(0, abs(ahead) - runway.length / 2), side);
}

// ---- Land ----

for (const region of regions) {
  const picture = (what) => decodePng(readFileSync(new URL(`${region.name}-${what}.png`, HOME)));
  const [high, land] = [picture("heights"), picture("land")];
  for (const { width: across, height: down } of [high, land]) {
    if (across !== width(region) || down !== height(region)) throw new Error(`the pictures of ${region.name} must be ${width(region)} × ${height(region)}`);
  }
  const kinds = new Map(Object.values(KINDS).map((color, i) => [color.join(), i]));
  region.feet = high.pixels.map(([r, g]) => ((r << 8 | g) << 16) >> 16);
  region.kinds = land.pixels.map((color, i) => {
    const kind = kinds.get(color.join());
    if (kind === undefined) throw new Error(`${region.name}-land.png has a color that is no kind of land, ${color}, at ${i % width(region)}, ${floor(i / width(region))}`);
    return kind;
  });
  const cell = METERS * 2 ** region.level;
  const every = (work) => {
    for (let y = 0; y < height(region); y++) {
      for (let x = 0; x < width(region); x++) work([latitude(region, y), longitude(region, x)], y * width(region) + x);
    }
  };
  for (const { about, at, km, kind, feet } of edits.land) {
    const number = kind && NAMES.indexOf(kind);
    if (number === -1) throw new Error(`${about}: there is no kind of land "${kind}", only ${NAMES.join(", ")}`);
    every((place, i) => {
      if (hypot(...between(at, place)) > max(km * 1000, cell / 2)) return;
      if (number !== undefined) region.kinds[i] = number;
      if (feet !== undefined) region.feet[i] = feet;
    });
  }
  if (region.level > 0) continue;
  // The ground is flat around runways, out to where the buildings end, and then goes over into the land.
  const airfield = NAMES.indexOf("airfield");
  every((place, i) => {
    let [share, most] = [0, 0];
    for (const airport of kept) {
      if (abs(place[0] - airport.at[0]) > 0.06 || abs(place[1] - airport.at[1]) > 0.09) continue;
      const away = min(...airport.runways.map((runway) => awayFrom(runway, place)));
      const flat = [820, 1100, 1300][rank[airport.size]];
      const pull = min(1, max(0, 1 - (away - flat) / 1200));
      if (pull > most) [share, most] = [round(airport.feet * pull + region.feet[i] * (1 - pull)), pull];
      // Close to a runway there is no water, even if the shore is.
      if (away < 300 || (away < [480, 560, 700][rank[airport.size]] && region.kinds[i] !== 0)) region.kinds[i] = airfield;
    }
    if (most > 0) region.feet[i] = share;
  });
  // Every cell that a runway crosses has the airfield at all its corners, so that no part of one is on anything else.
  for (const { from, to, length } of kept.flatMap((airport) => airport.runways)) {
    const steps = Math.ceil(length / 25);
    for (let step = 0; step <= steps; step++) {
      const [lat, lon] = [0, 1].map((i) => from[i] + ((to[i] - from[i]) * step) / steps);
      const x = floor((lon * CELLS) / 360) - region.column * TILE;
      const y = (region.row + region.down) * TILE - floor((lat * CELLS) / 360) - 1;
      if (x < 0 || y < 0 || x > width(region) - 2 || y > height(region) - 2) continue;
      for (const corner of [0, 1, width(region), width(region) + 1]) region.kinds[y * width(region) + x + corner] = airfield;
    }
  }
}

/** The height of a place in a region, evenly between its corners. */
function heightIn(region, [lat, lon]) {
  const x = ((lon * CELLS) / 360 / 2 ** region.level) - region.column * TILE;
  const y = (region.row + region.down) * TILE - (lat * CELLS) / 360 / 2 ** region.level;
  const [i, j] = [min(floor(x), width(region) - 2), min(floor(y), height(region) - 2)];
  const at = (a, b) => region.feet[(j + b) * width(region) + i + a];
  const [u, v] = [x - i, y - j];
  return (at(0, 0) * (1 - u) + at(1, 0) * u) * (1 - v) + (at(0, 1) * (1 - u) + at(1, 1) * u) * v;
}

// Where fine land ends, it has the heights of the coarse land around it.
const byLevel = [...regions].sort((a, b) => a.level - b.level);
for (const region of byLevel) {
  const around = byLevel.find((other) => other.level > region.level);
  if (!around) continue;
  for (let y = 0; y < height(region); y++) {
    for (let x = 0; x < width(region); x++) {
      if (x % (width(region) - 1) && y % (height(region) - 1)) continue;
      region.feet[y * width(region) + x] = round(heightIn(around, [latitude(region, y), longitude(region, x)]));
    }
  }
}

/** Collects bytes. */
class Pack {
  bytes = [];
  word(...values) { for (const value of values) this.bytes.push(value & 255, (value >> 8) & 255); }
  long(...values) { for (const value of values) this.word(value & 0xffff, (value >>> 16) & 0xffff); }
  float(...values) { for (const value of values) this.bytes.push(...new Uint8Array(new Float32Array([value]).buffer)); }
  text(text, size) {
    const clean = text.toUpperCase().normalize("NFD").replace(/[^A-Z0-9!.,'?\-:/ ]/g, "").slice(0, size - 1);
    for (let i = 0; i < size; i++) this.bytes.push(i < clean.length ? clean.charCodeAt(i) : 0);
  }
  get size() { return this.bytes.length; }
  save(name) { writeFileSync(new URL(name, OUT), Buffer.from(this.bytes)); console.log(`${name}: ${this.size} bytes`); }
}

/** A pack of land: a header, the places of its tiles, and the tiles from the southwest on. DESIGN.md has the fields. */
function landPack(region) {
  const pack = new Pack();
  pack.bytes.push(...Buffer.from("LAND"));
  pack.word(1, 0, region.level, region.across, region.down, 0);
  pack.long(region.column, region.row);
  const at = (x, y) => y * width(region) + x;
  const tiles = [];
  for (let row = region.down - 1; row >= 0; row--) {
    for (let column = 0; column < region.across; column++) {
      const tile = [];
      for (let y = TILE; y >= 0; y--) {
        for (let x = 0; x <= TILE; x++) {
          const [i, j] = [column * TILE + x, row * TILE + y];
          const clampX = (value) => min(width(region) - 1, max(0, value));
          const clampY = (value) => min(height(region) - 1, max(0, value));
          const feet = region.feet[at(i, j)];
          // How much it rises to the east and to the north, in 64 feet for each of the smallest cells.
          const slope = (a, b, cells) => min(31, max(-32, round((b - a) / max(1, cells) / 2 ** region.level / 64))) & 63;
          const [west, east, south, north] = [clampX(i - 1), clampX(i + 1), clampY(j + 1), clampY(j - 1)];
          const x64 = slope(region.feet[at(west, j)], region.feet[at(east, j)], east - west);
          const z64 = slope(region.feet[at(i, south)], region.feet[at(i, north)], south - north);
          tile.push(((z64 << 26) | (x64 << 20) | (region.kinds[at(i, j)] << 16) | (feet & 0xffff)) >>> 0);
        }
      }
      tiles.push(tile);
    }
  }
  let start = pack.size + tiles.length * 4;
  // A tile that is all sea is not there.
  const present = tiles.map((tile) => tile.some((value) => value !== 0));
  for (const there of present) {
    pack.long(there ? start : 0);
    if (there) start += (TILE + 1) ** 2 * 4;
  }
  tiles.filter((_, i) => present[i]).forEach((tile) => pack.long(...tile));
  pack.save(`${region.name}.land`);
}

// ---- What stands around ----

/** The things that a map can name, with their numbers in the game's table in `things.asm`. */
const THINGS = ["apron", "taxiway", "tower", "hangar", "terminal", "parked", "skyline", "noodle"];

/** Buildings for an airport, next to its longest runway and away from the others. */
function furnish(airport) {
  const [main] = airport.runways;
  const size = rank[airport.size];
  const [depth, wide] = [[70, 110, 180][size], [170, 320, 900][size]];
  const gap = [55, 100, 170][size];
  const { side: wanted } = edits.airports[airport.code] ?? {};
  const place = (side, ahead) => {
    const [[x, z], [a, b]] = [along(main.heading), right(main.heading)];
    return step(main.middle, [x * ahead + a * side, z * ahead + b * side]);
  };
  // Try both sides, and places farther along and out, until no runway is in the way.
  let found;
  for (const out of [0, 100, 200, 300, 450, 600]) {
    for (const ahead of [0, -0.2, 0.2, -0.35, 0.35]) {
      for (const way of { left: [-1], right: [1] }[wanted] ?? [1, -1]) {
        const near = way * (main.meters / 2 + gap + out);
        const middle = ahead * main.length;
        const free = airport.runways.every((runway) => {
          for (let i = -4; i <= 4; i++) {
            for (let j = 0; j <= 4; j++) {
              if (awayFrom(runway, place(near + way * (depth + 90) * (j / 4), middle + (wide / 2 + 30) * (i / 4))) < runway.meters / 2 + 35) return false;
            }
          }
          return true;
        });
        if (free) found ??= { way, near, middle };
      }
    }
  }
  if (!found) return [];
  const { way, near, middle } = found;
  const things = [];
  const front = main.heading + (way > 0 ? -90 : 90); // facing the runway
  const put = (thing, side, ahead, heading, scale = [1, 1, 1]) => things.push({ thing, at: place(near + way * side, middle + ahead), heading, scale });
  put("apron", depth / 2, 0, main.heading, [depth, 1, wide]);
  if (size > 0) {
    // A taxiway along the whole runway, and one across at each end and in the middle.
    const taxi = near - way * 25;
    const strip = (from, to) => {
      const [[a, b], [c, d]] = [from, to];
      things.push({ thing: "taxiway", at: place((a + c) / 2, (b + d) / 2), heading: main.heading + (a === c ? 0 : 90), scale: [18, 1, max(abs(a - c), abs(b - d))] });
    };
    const clear = (side, ahead) => airport.runways.slice(1).every((runway) => awayFrom(runway, place(side, ahead)) > runway.meters / 2 + 12);
    const ends = main.length / 2 - 15;
    if ([-1, -0.5, 0, 0.5, 1].every((part) => clear(taxi, part * ends))) {
      strip([taxi, -ends], [taxi, ends]);
      for (const part of [-1, 0, 1]) strip([way * main.meters / 2, part * ends], [taxi, part * ends]);
    }
  } else for (const part of [-1, 1]) things.push({ thing: "taxiway", at: place(near / 2 + way * main.meters / 4, middle + part * wide * 0.4), heading: main.heading + 90, scale: [12, 1, abs(near) - main.meters / 2] });
  put("tower", depth + 25, wide * 0.42, front, size === 2 ? [1.5, 2.2, 1.5] : size ? [1, 1.2, 1] : [0.7, 0.6, 0.7]);
  if (size === 2) for (const part of [-0.3, 0, 0.3]) put("terminal", depth + 10, part * wide, front, [1.6, 1, 1.2]);
  else if (size === 1) put("terminal", depth + 14, wide * 0.05, front, [0.6, 0.55, 0.6]);
  const hangars = [2, 3, 3][size];
  for (let i = 0; i < hangars; i++) put("hangar", depth + 18, (size === 2 ? -0.46 - i * 0.07 : -0.42 + i * 0.16) * wide, front, size ? [1.3, 1.2, 1.3] : [0.8, 0.8, 0.8]);
  const parked = [3, 5, 6][size];
  for (let i = 0; i < parked; i++) put("parked", depth * 0.62, (i / parked - 0.35) * wide * 0.8, front + 180, size === 2 ? [2.4, 2.4, 2.4] : [1, 1, 1]);
  return things;
}

const turn32 = (degrees) => round((degrees / 360) * 2 ** 32) | 0;
const turn16 = (degrees) => round((degrees / 360) * 65_536) & 0xffff;

/** A pack of airports: where they are, their runways and what stands there. */
function airportPack() {
  const pack = new Pack();
  const list = [...kept].sort((a, b) => rank[b.size] - rank[a.size] || (a.name < b.name ? -1 : 1));
  const landmarks = edits.things.map((entry) => ({ scale: [1, 1, 1], heading: 0, ...entry }));
  for (const airport of list) airport.things = furnish(airport);
  pack.bytes.push(...Buffer.from("PORT"));
  const [RECORD, RUNWAY, THING] = [64, 32, 24];
  let next = 16 + list.length * RECORD;
  pack.word(1, list.length, landmarks.length, 0);
  const after = next + list.reduce((sum, airport) => sum + airport.runways.length * RUNWAY + airport.things.length * THING, 0);
  pack.long(after);
  for (const airport of list) {
    pack.long(turn32(airport.at[1]), turn32(airport.at[0]));
    pack.word(airport.feet, rank[airport.size], turn16(airport.variation), airport.runways.length);
    pack.long(next);
    next += airport.runways.length * RUNWAY;
    pack.long(next);
    next += airport.things.length * THING;
    pack.word(airport.things.length, 0);
    pack.text(airport.code, 6);
    pack.text(airport.name, 30);
  }
  const putThing = ({ about, thing, at, heading, scale }) => {
    const number = THINGS.indexOf(thing);
    if (number < 0) throw new Error(`${about}: there is no thing "${thing}", only ${THINGS.join(", ")}`);
    pack.long(turn32(at[1]), turn32(at[0]));
    pack.word(number, turn16(heading));
    pack.float(...scale);
  };
  for (const airport of list) {
    for (const runway of airport.runways) {
      pack.long(turn32(runway.middle[1]), turn32(runway.middle[0]));
      pack.float(runway.length / 2, runway.meters / 2);
      pack.word(turn16(runway.heading), 0);
      for (const name of runway.names) pack.text(name.replace(/^0/, ""), 4);
      pack.long(0);
    }
    airport.things.forEach(putThing);
  }
  landmarks.forEach(putThing);
  pack.save("airports.pack");
}

mkdirSync(OUT, { recursive: true });
regions.forEach(landPack);
airportPack();
