// Fetches real land and airports for Slime Airlines, and writes them as files that people can edit:
// for each region in `games/2/airlines/world/regions.json`, a picture of its heights and one of its kinds
// of land, and `airports.json`, `radio.json` and `beacons.json`. Then run make-world.mjs, which turns them into what
// the game reads.
//
// It needs the internet, and overwrites those files. Changes that should last belong in `edits.json`.
//
//     node scripts/fetch-world.mjs                everything
//     node scripts/fetch-world.mjs airports       only the airports
//     node scripts/fetch-world.mjs radio          only their radio frequencies, and the beacons
//     node scripts/fetch-world.mjs london paris   only these regions
//
// Behind a proxy, set NODE_USE_ENV_PROXY=1. The sources, which README.md in that folder credits:
// heights from Terrain Tiles, land from ESA WorldCover 2021, airports from OurAirports.
import { readFileSync, writeFileSync } from "node:fs";
import { inflateSync } from "node:zlib";
import { CELLS, KINDS, RELIEF, height, latitude, longitude, width, withTiles } from "./airlines-land.mjs";
import { decodePng, encodePng } from "./png.mjs";

const HOME = new URL("../games/2/airlines/world/", import.meta.url);
const HEIGHTS = "https://s3.amazonaws.com/elevation-tiles-prod/terrarium";
const COVER = "https://esa-worldcover.s3.eu-central-1.amazonaws.com/v200/2021/map";
const AIRPORTS = "https://raw.githubusercontent.com/davidmegginson/ourairports-data/main";
const FEET = 1 / 0.3048;

const read = (name) => JSON.parse(readFileSync(new URL(name, HOME)));

/** The bytes at an address, or nothing if there is no such file. */
async function get(url, from, to) {
  for (let tries = 0; ; tries++) {
    try {
      const answer = await fetch(url, from === undefined ? {} : { headers: { Range: `bytes=${from}-${to}` } });
      if (answer.status === 404 || answer.status === 403) return undefined;
      if (!answer.ok) throw new Error(`${answer.status} for ${url}`);
      return Buffer.from(await answer.arrayBuffer());
    } catch (error) {
      if (tries === 4) throw error;
      await new Promise((done) => setTimeout(done, 500 * 2 ** tries));
    }
  }
}

/** Do something for each entry, 12 at a time. */
async function each(list, work) {
  const left = [...list];
  await Promise.all(Array.from({ length: 12 }, async () => {
    while (left.length) await work(left.shift());
  }));
}

// ---- Heights ----

/** A function that gives the height in meters of a place, from tiles of this zoom. */
async function heights(region, zoom) {
  const across = 256 * 2 ** zoom;
  const column = (degrees) => ((degrees + 360) % 360 >= 180 ? ((degrees + 360) % 360) - 180 : ((degrees + 360) % 360) + 180) / 360 * across;
  const line = (degrees) => (1 - Math.asinh(Math.tan((degrees * Math.PI) / 180)) / Math.PI) / 2 * across;
  const tiles = new Map();
  const margin = 2 ** region.level * 360 / CELLS;
  const world = across / 256;
  const [west, east, north, south] = region.level ? [0, world - 1, 0, world - 1] : [column(longitude(region, 0) - margin) / 256, column(longitude(region, width(region)) + margin) / 256, line(latitude(region, 0) + margin) / 256, line(latitude(region, height(region)) - margin) / 256].map(Math.floor);
  for (let x = west; x <= east; x++) {
    for (let y = north; y <= south; y++) tiles.set(`${x}/${y}`);
  }
  await each(tiles.keys(), async (at) => tiles.set(at, decodePng(await get(`${HEIGHTS}/${zoom}/${at}.png`)).pixels));
  return (lon, lat) => {
    const [x, y] = [Math.floor(column(lon)), Math.floor(line(lat))];
    // The maps end at 85 degrees. There is sea at one end, and ice at the other.
    if (y < 0) return 0;
    if (y >= across) return 2800;
    const [r, g, b] = tiles.get(`${((x + across) % across) >> 8}/${y >> 8}`)[(y & 255) * 256 + (x & 255)];
    return r * 256 + g + b / 256 - 32768;
  };
}

// ---- Kinds of land ----

/** One of the smaller copies in a GeoTIFF of land cover, about `size` pixels across. */
async function readCover(url, size) {
  const head = await get(url, 0, 65_535);
  if (!head) return undefined;
  const more = async (at, count) => (at + count <= head.length ? head.subarray(at, at + count) : get(url, at, at + count - 1));
  for (let at = head.readUInt32LE(4); at;) {
    const count = head.readUInt16LE(at);
    const tags = {};
    for (let i = 0; i < count; i++) {
      const entry = at + 2 + i * 12;
      const short = head.readUInt16LE(entry + 2) === 3;
      tags[head.readUInt16LE(entry)] = { count: head.readUInt32LE(entry + 4), value: short ? head.readUInt16LE(entry + 8) : head.readUInt32LE(entry + 8) };
    }
    at = head.readUInt32LE(at + 2 + count * 12);
    const across = tags[256].value;
    if (across > size) continue;
    const side = tags[322].value;
    const list = async ({ count, value }) => {
      if (count === 1) return [value];
      const bytes = await more(value, count * 4);
      return Array.from({ length: count }, (_, i) => bytes.readUInt32LE(i * 4));
    };
    const [starts, sizes] = [await list(tags[324]), await list(tags[325])];
    const pixels = new Uint8Array(across * across);
    const wide = Math.ceil(across / side);
    for (const [i, start] of starts.entries()) {
      if (!sizes[i]) continue;
      const tile = inflateSync(await more(start, sizes[i]));
      const [left, top] = [(i % wide) * side, Math.floor(i / wide) * side];
      for (let y = 0; y < side && top + y < across; y++) {
        pixels.set(tile.subarray(y * side, y * side + Math.min(side, across - left)), (top + y) * across + left);
      }
    }
    return { across, pixels };
  }
  throw new Error(`${url} has no copy that is ${size} pixels across or less`);
}

/** A function that gives the class of land cover at a place. */
async function covers(region, size) {
  const files = new Map();
  const file = (lon, lat) => {
    const [west, south] = [Math.floor(lon / 3) * 3, Math.floor(lat / 3) * 3];
    const two = (value, digits) => String(Math.abs(value)).padStart(digits, "0");
    return `${south < 0 ? "S" : "N"}${two(south, 2)}${west < 0 ? "W" : "E"}${two(west, 3)}`;
  };
  for (let y = 0; y <= height(region); y += region.level ? 1 : 4) {
    for (let x = 0; x <= width(region); x += region.level ? 1 : 4) files.set(file(Math.min(179.9, longitude(region, x)), latitude(region, y)));
  }
  await each(files.keys(), async (name) => files.set(name, await readCover(`${COVER}/ESA_WorldCover_10m_2021_v200_${name}_Map.tif`, size)));
  return (lon, lat) => {
    const found = files.get(file(lon >= 180 ? lon - 360 : lon, lat));
    if (!found) return lat < -60 ? 70 : 80; // there are no files for the open sea and for Antarctica
    const at = (degrees) => Math.min(found.across - 1, Math.floor((degrees / 3 - Math.floor(degrees / 3)) * found.across));
    return found.pixels[(found.across - 1 - at(lat)) * found.across + at(lon)];
  };
}

/** The kind of land for how much of a cell each class covers, from 0 to 1. The classes know trees, but not which. */
function kindOf(share, feet, latitude, lon) {
  // No border in nature is a straight line.
  const lat = latitude + 1.8 * Math.sin(lon / 4) + 1.2 * Math.sin(lon * 0.9 + latitude * 0.7) + 0.8 * Math.sin(lon * 2.3);
  const america = lon < -30;
  const wet = Math.abs(lat) < 12 || (Math.abs(lat) < 20 && ((lon > 90 && lon < 130) || (lon > -95 && lon < -60)));
  // Conifers grow in the north, in the west of North America, and up in the mountains.
  const cold = lat > 57 || (lat > 42 && lon < -100) || (lat > 46 && america) || (lat > 50 && lon > 40) || feet > (Math.abs(lat) > 42 ? 2500 : 5000);
  const of = (code) => share.get(code) ?? 0;
  const warm = Math.abs(lat) < 23;
  if (of(80) + of(0) >= 0.5) return "water";
  if (of(50) >= 0.75) return "city";
  if (of(50) >= 0.2) return "suburb";
  const [code] = [...share].filter(([code]) => code !== 80 && code !== 0).sort((a, b) => b[1] - a[1])[0];
  switch (code) {
    case 10: return wet && feet < 6000 ? "rainforest" : cold ? "conifer" : "broadleaf";
    case 20: return warm ? "savanna" : "grass";
    case 30: return feet > 5500 && Math.abs(lat) > 40 ? "tundra" : warm ? "savanna" : "grass";
    case 40: return "farmland";
    case 50: return "suburb";
    case 60: return feet > 9000 || Math.abs(lat) > 50 || (america && lat > 42) ? "rock" : "desert";
    case 70: return "snow";
    case 90: return "swamp";
    case 95: return "rainforest";
    default: return "tundra";
  }
}

async function fetchRegion(region) {
  const height_at = await heights(region, 10 - region.level);
  const cover_at = await covers(region, region.level ? 562 : 2250);
  const cell = (2 ** region.level * 360) / CELLS;
  const [across, down] = [width(region), height(region)];
  const [high, land] = [[], []];
  for (let y = 0; y < down; y++) {
    for (let x = 0; x < across; x++) {
      const [lon, lat] = [longitude(region, x), latitude(region, y)];
      // The mean of 25 points around the corner, half a cell to each side.
      const share = new Map();
      let [sum, squares] = [0, 0];
      for (let i = -2; i <= 2; i++) {
        for (let j = -2; j <= 2; j++) {
          const [east, north] = [lon + (i * cell) / 5, lat + (j * cell) / 5];
          const meters = Math.max(0, height_at(east, north));
          sum += meters / 25;
          squares += meters ** 2 / 25;
          const code = cover_at(east, north);
          share.set(code, (share.get(code) ?? 0) + 1 / 25);
        }
      }
      const feet = Math.round(sum * FEET);
      const kind = kindOf(share, feet, lat, lon);
      // The sea is flat. What is a lake keeps its height.
      const level = kind === "water" && feet < 8 ? 0 : feet;
      // The mean of so few points hides some of how rugged it is.
      const rough = Math.sqrt(Math.max(0, squares - sum ** 2)) * FEET * 1.3;
      const relief = RELIEF.reduce((best, most, i) => (Math.abs(most - rough) < Math.abs(RELIEF[best] - rough) ? i : best), 0);
      high.push([level >> 8, level & 255, region.level && kind !== "water" ? relief * 32 : 0]);
      land.push(KINDS[kind]);
    }
  }
  writeFileSync(new URL(`${region.name}-heights.png`, HOME), encodePng(across, down, high));
  writeFileSync(new URL(`${region.name}-land.png`, HOME), encodePng(across, down, land));
  console.log(`${region.name}: ${across} × ${down}`);
}

// ---- Airports ----

/** The rows of a CSV file, as objects. */
function readCsv(text) {
  const rows = [[""]];
  let quoted = false;
  for (let i = 0; i < text.length; i++) {
    const row = rows.at(-1);
    if (text[i] === '"') {
      if (quoted && text[i + 1] === '"') row[row.length - 1] += text[i++];
      else quoted = !quoted;
    } else if (quoted || !",\r\n".includes(text[i])) row[row.length - 1] += text[i];
    else if (text[i] === ",") row.push("");
    else if (text[i] === "\n") rows.push([""]);
  }
  const names = rows.shift();
  return rows.filter((row) => row.length === names.length).map((row) => Object.fromEntries(row.map((value, i) => [names[i], value])));
}

/**
 * Where a runway begins and ends. A few have a typing error in one of the two, so if that does not fit its length, it is
 * drawn anew: from the middle of the airport, along its heading.
 */
function ends(airport, runway, variation) {
  const from = [+runway.le_latitude_deg, +runway.le_longitude_deg];
  const to = [+runway.he_latitude_deg, +runway.he_longitude_deg];
  const [north, east] = [111_320, 111_320 * Math.cos((from[0] * Math.PI) / 180)];
  const wanted = runway.length_ft * 0.3048;
  const long = Math.hypot((to[0] - from[0]) * north, (((((to[1] - from[1] + 540) % 360) + 360) % 360) - 180) * east);
  if (long > wanted * 0.6 && long < wanted * 1.6) return { from, to };
  const heading = ((+runway.le_heading_degT || parseInt(runway.le_ident) * 10 + variation) * Math.PI) / 180;
  const [lat, lon] = [+airport.latitude_deg, +airport.longitude_deg];
  const half = [(Math.cos(heading) * wanted) / 2 / north, (Math.sin(heading) * wanted) / 2 / east];
  const end = (way) => [lat + way * half[0], lon + way * half[1]].map((degrees) => Math.round(degrees * 1e6) / 1e6);
  return { from: end(-1), to: end(1) };
}

/** What people call an airport: some only have a number of the list's own, which nobody would say on the radio. */
const codeOf = (airport) => [airport.ident, airport.icao_code, airport.gps_code, airport.iata_code, airport.local_code].find((code) => /^[A-Z0-9]{3,4}$/.test(code ?? ""));
const readCsvs = (...names) => Promise.all(names.map(async (name) => readCsv((await get(`${AIRPORTS}/${name}.csv`)).toString())));

/** All airports of the world with a runway for airliners, and the small ones where the game begins. */
async function fetchAirports() {
  const [airports, runways, beacons] = await readCsvs("airports", "runways", "navaids");
  const [first] = read("regions.json");
  const inside = (lat, lon) => {
    const edge = 0.03;
    return lon > longitude(first, 0) + edge && lon < longitude(first, width(first) - 1) - edge
      && lat < latitude(first, 0) - edge && lat > latitude(first, height(first) - 1) + edge;
  };
  const byAirport = Map.groupBy(runways, (runway) => runway.airport_ident);
  const known = beacons.filter((beacon) => beacon.magnetic_variation_deg);
  const sizes = { large_airport: "large", medium_airport: "medium", small_airport: "small" };
  const found = [];
  for (const airport of airports) {
    const size = sizes[airport.type];
    if (!size || (size === "small" && !inside(+airport.latitude_deg, +airport.longitude_deg))) continue;
    const strips = (byAirport.get(airport.ident) ?? []).filter((runway) => runway.closed === "0"
      && runway.le_latitude_deg && runway.he_latitude_deg && +runway.length_ft >= 1900 && (size !== "small" || /^(ASP|CON|BIT|PEM)/i.test(runway.surface)));
    const code = codeOf(airport);
    // At the poles themselves there is no east or west to fly to.
    if (!strips.length || !code || Math.abs(airport.latitude_deg) > 84) continue;
    // How far magnetic north is to the east of true north, from the closest radio beacon that says so.
    const away = (beacon) => Math.hypot(beacon.latitude_deg - airport.latitude_deg, beacon.longitude_deg - airport.longitude_deg);
    const beacon = known.reduce((a, b) => (away(b) < away(a) ? b : a));
    found.push({
      code,
      name: airport.name.replace(/^.* Airport - /, "").replace(/\s*\(.*\)$/, "").replace(/ (International )?Airport$| Air(field|park)$/, "").replace(/[–—]/g, "-"),
      size,
      feet: Math.round(+airport.elevation_ft),
      variation: Math.round(+beacon.magnetic_variation_deg * 10) / 10,
      runways: strips.map((runway) => ({
        names: [runway.le_ident, runway.he_ident],
        ...ends(airport, runway, +beacon.magnetic_variation_deg),
        width: Math.min(+runway.width_ft || 100, 300), // some have none, and some a typing error
      })),
    });
  }
  const order = ["large", "medium", "small"];
  found.sort((a, b) => order.indexOf(a.size) - order.indexOf(b.size) || (a.code < b.code ? -1 : 1));
  // One line for each, which is easy to find and to change.
  writeFileSync(new URL("airports.json", HOME), `[\n${found.map((airport) => `  ${JSON.stringify(airport)}`).join(",\n")}\n]\n`);
  console.log(`${found.length} airports`);
}

// ---- Radio ----

/** Which of the list's many types stand for a station of the game. The first one that an airport has counts. */
const STATIONS = {
  atis: ["ATIS", "D-ATIS", "ATIS-D", "ATIS DEP", "ATIS-A", "ATIS ARR", "AWOS", "ASOS"],
  delivery: ["CLD", "CLR", "DEL"],
  ground: ["GND"],
  tower: ["TWR"],
  traffic: ["CTAF", "ATF", "MF", "AFIS", "UNIC", "UNICOM", "INFO", "Info", "A/G", "RADIO", "Radio", "TRAFFIC"],
  approach: ["A/D", "APP", "ARR", "RDR", "TCA", "DIR", "DEP"],
  center: ["CNTR", "ACC", "CTR", "CTL", "CAC", "FIS"],
};
/** The name in a description such as "BOEING TOWER (Rwy 14L/32R)", if it has one. */
function nameIn(text) {
  const name = text.normalize("NFD").replace(/[^A-Za-z '.-]/g, "|").match(/^([A-Za-z][A-Za-z '.-]+?) (TOWER|TWR|GROUND|GND|APP|APPROACH|DEP|RADAR|CNTR|CENTER|CENTRE|CONTROL|ACC|ATIS|TRAFFIC|DEL|DELIVERY)\b/i)?.[1].toUpperCase().trim();
  return name && !/\b(CLNC|CLEARANCE|APN|APRON|NORTH|SOUTH|EAST|WEST|LCL|RWY|MAIN|INITIAL|PRIMARY|CITY|FINAL|TWR|TOWER|DIGITAL|LOCAL|ACFT|ALL|ALT|AREA|ZONE|INFO|GND|APP|MIL|CIV|NON|USAF|ARMY|NAVY|VFR|IFR)\b/.test(name) ? name : undefined;
}

/** On which frequencies one talks to whom, and the beacons to fly by. */
async function fetchRadio() {
  const [airports, frequencies, navaids] = await readCsvs("airports", "airport-frequencies", "navaids");
  const known = new Set(read("airports.json").map((airport) => airport.code));
  const byAirport = Map.groupBy(frequencies, (entry) => entry.airport_ident);
  const lines = [];
  for (const airport of airports) {
    const code = codeOf(airport);
    if (!known.delete(code)) continue;
    const entry = { code, country: airport.iso_country, city: airport.municipality.replace(/\s*[(,/].*$/, "") };
    const list = byAirport.get(airport.ident) ?? [];
    for (const [station, types] of Object.entries(STATIONS)) {
      // Civil ones are between 118 and 137 MHz.
      const fits = types.flatMap((type) => list.filter((one) => one.type === type && +one.frequency_mhz >= 118 && +one.frequency_mhz < 137));
      // One that serves all, or the main runway, is better than one for a part. So is one with a name.
      const best = fits.find((one) => /all/i.test(one.description)) ?? fits.find((one) => one.type === fits[0].type && nameIn(one.description)) ?? fits[0];
      if (!best) continue;
      entry[station] = Math.round(+best.frequency_mhz * 1000) / 1000;
      const name = fits.map((one) => nameIn(one.description)).find((name) => name);
      if (name && ["ground", "tower", "approach", "center"].includes(station)) entry[`${station}Name`] = name;
    }
    lines.push(entry);
  }
  lines.sort((a, b) => (a.code < b.code ? -1 : 1));
  const write = (name, list) => writeFileSync(new URL(name, HOME), `[\n${list.map((entry) => `  ${JSON.stringify(entry)}`).join(",\n")}\n]\n`);
  write("radio.json", lines);
  const beacons = navaids.filter((one) => /^(VOR|VOR-DME|VORTAC)$/.test(one.type) && /^[A-Z0-9]{2,3}$/.test(one.ident) && +one.frequency_khz >= 108_000 && +one.frequency_khz < 118_000 && Math.abs(one.latitude_deg) < 84).map((one) => ({
    code: one.ident,
    name: one.name,
    frequency: +one.frequency_khz / 1000,
    at: [+(+one.latitude_deg).toFixed(6), +(+one.longitude_deg).toFixed(6)],
    feet: Math.round(+one.elevation_ft),
    // Its north is the magnetic one of the year when it was set up.
    variation: +(+(one.slaved_variation_deg || one.magnetic_variation_deg)).toFixed(1),
    distance: one.type !== "VOR",
  }));
  beacons.sort((a, b) => (a.code < b.code ? -1 : a.code > b.code ? 1 : a.at[0] - b.at[0]));
  write("beacons.json", beacons);
  console.log(`${lines.length} airports with a radio, ${beacons.length} beacons`);
}

const wanted = process.argv.slice(2);
if (!wanted.length || wanted.includes("airports")) await fetchAirports();
if (!wanted.length || wanted.includes("radio")) await fetchRadio();
for (const region of withTiles(read("regions.json"), read("airports.json"))) {
  if (!wanted.length || wanted.includes(region.name)) await fetchRegion(region);
}
