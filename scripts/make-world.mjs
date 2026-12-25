// Turns the land and the airports of Slime Airlines into the two packs that the game reads. The files in
// `games/2/airlines/world` are what to edit; its README says how. Run this after any change there.
//
//     node scripts/make-world.mjs [folder]    the folder is `games/2/airlines/art` if it is left out
import { mkdirSync, readFileSync, writeFileSync } from "node:fs";
import { pathToFileURL } from "node:url";
import { AROUND, CELLS, KINDS, METERS, NAMES, TILE, height, latitude, longitude, width, withTiles } from "./airlines-land.mjs";
import { decodePng } from "./png.mjs";

const HOME = new URL("../games/2/airlines/world/", import.meta.url);
const OUT = process.argv[2] ? pathToFileURL(`${process.argv[2]}/`) : new URL("../games/2/airlines/art/", import.meta.url);
const read = (name) => JSON.parse(readFileSync(new URL(name, HOME)));
const [edits, airports] = ["edits.json", "airports.json"].map(read);
const regions = withTiles(read("regions.json"), airports);
const { abs, cos, floor, hypot, imul, max, min, round, sin, sqrt } = Math;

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
const kept = airports.filter((airport) => !airports.some((other) => rank[other.size] > rank[airport.size] && abs(other.at[0] - airport.at[0]) < 0.03 && hypot(...between(airport.at, other.at)) < 2500));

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
  region.feet = high.pixels.map(([r, g]) => r << 8 | g);
  region.relief = high.pixels.map(([, , b]) => b >> 5);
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
    // What is smaller than half a cell gets one corner, but only on the finest maps.
    if (region.level && km * 1000 < cell / 2) continue;
    every((place, i) => {
      if (hypot(...between(at, place)) > max(km * 1000, cell / 2)) return;
      if (number !== undefined) region.kinds[i] = number;
      if (feet !== undefined) region.feet[i] = feet;
    });
  }
  // The water of a lake is as high everywhere.
  const seen = new Set();
  for (let start = 0; start < region.kinds.length; start++) {
    if (region.kinds[start] !== 0 || seen.has(start)) continue;
    const lake = [start];
    seen.add(start);
    for (const i of lake) {
      const x = i % width(region);
      for (const next of [x > 0 && i - 1, x < width(region) - 1 && i + 1, i - width(region), i + width(region)]) {
        if (next === false || region.kinds[next] !== 0 || seen.has(next)) continue;
        seen.add(next);
        lake.push(next);
      }
    }
    // Rivers run down, so only what is almost flat is a lake.
    const feet = lake.map((i) => region.feet[i]).sort((a, b) => a - b);
    const level = feet[floor(feet.length / 2)];
    if (level < 8 || feet.at(-1) - feet[0] < 150) for (const i of lake) region.feet[i] = level < 8 ? 0 : level;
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

/** How a pack writes heights. DESIGN.md has the two encodings. */
const ENCODINGS = {
  fine: { number: 1, sample: (feet) => min(4095, round(sqrt(feet * 512))) },
  world: { number: 2, sample: (feet, relief) => (relief << 9) | min(511, round(sqrt(feet * 8))) },
};

/** A pack of land: a header, the places of its tiles, and the tiles from the southwest on. DESIGN.md has the fields. */
function landPack(region) {
  const pack = new Pack();
  const encoding = region.level ? ENCODINGS.world : ENCODINGS.fine;
  pack.bytes.push(...Buffer.from("LAND"));
  pack.word(2, encoding.number, region.level, region.across, region.down, 0);
  pack.long(region.column, region.row);
  const tiles = [];
  for (let row = region.down - 1; row >= 0; row--) {
    for (let column = 0; column < region.across; column++) {
      const tile = [];
      for (let y = TILE; y >= 0; y--) {
        for (let x = 0; x <= TILE; x++) {
          const at = (row * TILE + y) * width(region) + column * TILE + x;
          tile.push((region.kinds[at] << 12) | encoding.sample(region.feet[at], region.relief[at]));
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
    if (there) start += (TILE + 1) ** 2 * 2;
  }
  // Longs have to be at even places, and 33 x 33 words fill half a long too few. That is fine for words.
  tiles.filter((_, i) => present[i]).forEach((tile) => pack.word(...tile));
  pack.save(`${region.name}.land`);
}

// ---- Hills for the land between ----

/** Two squares of 256 x 256 bytes that repeat without a seam: soft hills, and ridges with valleys between them. */
function noisePack() {
  const SIDE = 256;
  const random = (x, y, seed) => {
    let h = imul(x, 374761393) + imul(y, 668265263) + imul(seed, 1442695041);
    h = imul(h ^ (h >>> 13), 1274126177);
    return ((h ^ (h >>> 16)) >>> 0) / 2 ** 31 - 1;
  };
  const smooth = (t) => t * t * (3 - 2 * t);
  const layer = (x, y, step, seed) => {
    const [i, j] = [floor(x / step), floor(y / step)];
    const [u, v] = [smooth(x / step - i), smooth(y / step - j)];
    const at = (a, b) => random((i + a) % (SIDE / step), (j + b) % (SIDE / step), seed);
    return (at(0, 0) * (1 - u) + at(1, 0) * u) * (1 - v) + (at(0, 1) * (1 - u) + at(1, 1) * u) * v;
  };
  const make = (shape) => {
    const values = Array.from({ length: SIDE ** 2 }, (_, i) => shape(i % SIDE, floor(i / SIDE)));
    const mean = values.reduce((a, b) => a + b) / values.length;
    const wide = sqrt(values.reduce((sum, value) => sum + (value - mean) ** 2, 0) / values.length);
    return values.map((value) => min(255, max(0, round(128 + ((value - mean) / wide) * 42))));
  };
  const steps = [64, 32, 16, 8, 4];
  const pack = new Pack();
  pack.bytes.push(...Buffer.from("HILL"));
  pack.word(1, 0);
  for (const value of make((x, y) => steps.reduce((sum, step, i) => sum + layer(x, y, step, i) * 0.55 ** i, 0))) pack.bytes.push(value);
  for (const value of make((x, y) => steps.reduce((sum, step, i) => sum + (1 - 2 * abs(layer(x, y, step, i + 9))) * 0.55 ** i, 0))) pack.bytes.push(value);
  pack.save("hills.pack");
}

// ---- What stands around ----

/** The things that a map can name, with their numbers in the game's table in `things.asm`. */
const THINGS = ["apron", "taxiway", "tower", "hangar", "terminal", "parked", "skyline", "noodle", "small", "medium", "large"];

/** Buildings and taxiways for an airport, next to its longest runway and away from the others. */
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
  // The buildings are a group, which looks at the runway. The game has a list of what is in one of each size.
  const front = main.heading + (way > 0 ? -90 : 90);
  things.push({ thing: airport.size, at: place(near, middle), heading: front, scale: [1, 1, 1] });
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
  return things;
}

const turn32 = (degrees) => round((degrees / 360) * 2 ** 32) | 0;
const turn16 = (degrees) => round((degrees / 360) * 65_536) & 0xffff;

/** A pack of airports: where they are, their runways and what stands there. */
function airportPack() {
  const pack = new Pack();
  // Sorted by the square of the map they are in, so that the game finds those around a place.
  const [COLUMNS, ROWS] = [128, 64];
  const square = (airport) => ((turn32(airport.at[0]) + 2 ** 30) >>> 25) * COLUMNS + (turn32(airport.at[1]) >>> 25);
  const list = [...kept].sort((a, b) => square(a) - square(b) || rank[b.size] - rank[a.size] || (a.code < b.code ? -1 : 1));
  const landmarks = edits.things.map((entry) => ({ scale: [1, 1, 1], heading: 0, ...entry }));
  for (const airport of list) airport.things = furnish(airport);
  pack.bytes.push(...Buffer.from("PORT"));
  // The well-known ones, which the menu goes through.
  const known = regions.flatMap((region) => region.around ?? region.airports ?? []).map((code) => {
    const number = list.findIndex((airport) => airport.code === code);
    if (number < 0) throw new Error(`regions.json names the airport ${code}, which is not in airports.json`);
    return number;
  });
  const [RECORD, RUNWAY, THING] = [64, 32, 24];
  const HEADER = 24;
  let next = HEADER + list.length * RECORD;
  pack.word(2, list.length, landmarks.length, known.length);
  const after = next + list.reduce((sum, airport) => sum + airport.runways.length * RUNWAY + airport.things.length * THING, 0);
  const squares = after + landmarks.length * THING;
  pack.long(after, squares, squares + (COLUMNS * ROWS + 1) * 2);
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
  // How many airports there are before each square.
  const counts = new Uint16Array(COLUMNS * ROWS + 1);
  for (const airport of list) counts[square(airport) + 1]++;
  for (let i = 0, sum = 0; i <= COLUMNS * ROWS; i++) pack.word(sum += counts[i]);
  pack.word(...known);
  pack.save("airports.pack");
}

/** The list of all packs, for the assembler. */
function packList() {
  const [fine, coarse] = [regions.filter((region) => !region.level), regions.filter((region) => region.level)];
  if (coarse.length !== 1) throw new Error("regions.json needs one region of the whole world, with a level over 0");
  writeFileSync(new URL("../world_packs.asm", OUT), `; Generated by scripts/make-world.mjs; do not edit by hand.
${regions.map((region) => `        .asset ${region.name}_land, data, file="art/${region.name}.land"\n`).join("")}        .asset hill_pack, data, file="art/hills.pack"
        .asset airport_pack, data, file="art/airports.pack"

fine_packs:
${fine.map((region) => `        .long ${region.name}_land\n`).join("")}FINE_PACKS = ${fine.length}
coarse_pack:
        .long ${coarse[0].name}_land
`);
}

mkdirSync(OUT, { recursive: true });
regions.forEach(landPack);
noisePack();
airportPack();
packList();
