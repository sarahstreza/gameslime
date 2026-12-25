// The crests of the clubs in games/2/soccer.asm, and clubs.asm with everything about them. Used by
// draw-soccer.mjs.
import { writeFileSync } from "node:fs";
import { join } from "node:path";
import { Canvas, both, box, line, oval, poly, randomizer, rgb, without } from "./galaxy-paint.mjs";
import { COUNTRIES, NAMES } from "./soccer-clubs.mjs";
import { encode } from "./soccer-letters.mjs";

const TURN = Math.PI * 2;
const { cos, floor, max, min, round, sin } = Math;
const SIZE = 32;

const star = (cx, cy, far, near, tips = 5) => poly(...Array.from({ length: tips * 2 }, (_, k) => {
  const [angle, reach] = [(k / tips / 2) * TURN - TURN / 4, k % 2 ? near : far];
  return [cx + cos(angle) * reach, cy + sin(angle) * reach];
}));

/** What a crest shows, in a box from 0 to 16. `ink` is its color and `back` that of the field. */
const CHARGES = {
  CROWN: (c, ink) => c.fill(poly([1, 4], [4.5, 8], [8, 2], [11.5, 8], [15, 4], [13.5, 13], [2.5, 13]), ink),
  BIRD: (c, ink) => c.fill(poly([8, 2], [10, 5], [16, 3], [13.5, 8], [10.5, 10], [11, 14], [8, 12], [5, 14], [5.5, 10], [2.5, 8], [0, 3], [6, 5]), ink),
  TREE: (c, ink) => c.fill(poly([8, 0], [13, 6], [10.5, 6], [15, 11.5], [9.4, 11.5], [9.4, 15.5], [6.6, 15.5], [6.6, 11.5], [1, 11.5], [5.5, 6], [3, 6]), ink),
  WAVES: (c, ink) => [4, 8, 12].forEach((y) => c.fill(line(2.1, [0.5, y + 1], [3, y - 1], [5.5, y + 1], [8, y - 1], [10.5, y + 1], [13, y - 1], [15.5, y + 1]), ink)),
  BRIDGE: (c, ink) => [["M", 0]].forEach(() => { c.fill(without(box(0, 5, 16, 12), oval(4.5, 13, 3)), ink).fill(box(7.2, 5, 8.8, 13), ink).fill(box(0, 3, 2, 8), ink).fill(box(14, 3, 16, 8), ink); }),
  ANCHOR: (c, ink) => c.fill(line(2, [8, 3], [8, 14]), ink).fill(line(1.8, [4.5, 5.6], [11.5, 5.6]), ink).fill(line(2, [2, 9], [3.5, 13], [8, 14.6], [12.5, 13], [14, 9]), ink).fill(without(oval(8, 2.6, 2.4), oval(8, 2.6, 1)), ink),
  SUN: (c, ink) => c.fill(star(8, 8, 8, 5, 10), ink),
  WHEEL: (c, ink) => { c.fill(without(oval(8, 8, 7.6), oval(8, 8, 5.4)), ink).fill(oval(8, 8, 2), ink); for (let k = 0; k < 4; k++) c.fill(line(1.5, [8 - cos((k / 8) * TURN) * 6, 8 - sin((k / 8) * TURN) * 6], [8 + cos((k / 8) * TURN) * 6, 8 + sin((k / 8) * TURN) * 6]), ink); },
  PEAK: (c, ink) => c.fill(poly([0, 13.5], [5.5, 3], [8.4, 8.4], [10.4, 5.4], [16, 13.5]), ink),
  TOWER: (c, ink) => c.fill(poly([3, 1.5], [5, 1.5], [5, 3.5], [7, 3.5], [7, 1.5], [9, 1.5], [9, 3.5], [11, 3.5], [11, 1.5], [13, 1.5], [13, 6], [12, 6], [12, 15], [9.4, 15], [9.4, 11], [6.6, 11], [6.6, 15], [4, 15], [4, 6], [3, 6]), ink),
  FOX: (c, ink) => c.fill(poly([1, 1], [5.5, 4.5], [10.5, 4.5], [15, 1], [14, 9], [8, 15.5], [2, 9]), ink),
  HAMMER: (c, ink) => c.fill(line(2.2, [3, 14.5], [10.6, 5]), ink).fill(poly([6.5, 1], [15.5, 6], [13, 10], [4.4, 4.4]), ink),
  BELL: (c, ink) => c.fill(poly([6.6, 1], [9.4, 1], [12, 5], [12.6, 10], [15, 12.6], [1, 12.6], [3.4, 10], [4, 5]), ink).fill(oval(8, 14, 1.8), ink),
  STAR: (c, ink) => c.fill(star(8, 8.6, 8.4, 3.5), ink),
  FISH: (c, ink) => c.fill(oval(7, 8, 6, 3.6), ink).fill(poly([11, 8], [16, 3.6], [16, 12.4]), ink),
  FLOWER: (c, ink, back) => { for (let k = 0; k < 6; k++) c.fill(oval(8 + cos((k / 6) * TURN) * 4.4, 8 + sin((k / 6) * TURN) * 4.4, 3), ink); c.fill(oval(8, 8, 1.8), back); },
  PALM: (c, ink) => c.fill(line(1.8, [7, 15.5], [8.6, 7]), ink).fill(line(2, [1, 7.5], [4, 4], [8.6, 5.4], [13, 3.4], [15.6, 7]), ink).fill(line(1.8, [4.6, 11], [6, 7.6], [8.6, 5.4], [11.6, 7.4], [12.6, 11]), ink),
  FLAME: (c, ink, back) => c.fill(poly([8.6, 0], [10, 4.6], [13.4, 7], [14, 11], [11, 15.4], [5, 15.4], [2, 11], [3.4, 6.4], [5.6, 7.6]), ink).fill(poly([8, 8], [10.6, 11.6], [8, 15.4], [5.4, 11.6]), back),
  MOON: (c, ink) => c.fill(without(oval(7.4, 8, 7.4), oval(11, 6.6, 6)), ink).fill(star(11.6, 6.6, 3, 1.2), ink),
  FROG: (c, ink, back) => c.fill(oval(8, 9.6, 7.2, 5), ink).fill(oval(4, 4.6, 2.8), ink).fill(oval(12, 4.6, 2.8), ink).fill(oval(4, 4.6, 1.1), back).fill(oval(12, 4.6, 1.1), back).fill(line(1, [4, 10.6], [8, 12], [12, 10.6]), back),
};
const SHAPES = {
  SHIELD: (grow) => poly([3 - grow, 2 - grow], [29 + grow, 2 - grow], [29 + grow, 17], [24.5 + grow * 0.7, 25 + grow * 0.7], [16, 30.5 + grow], [7.5 - grow * 0.7, 25 + grow * 0.7], [3 - grow, 17]),
  ROUND: (grow) => oval(16, 16, 14 + grow),
  DIAMOND: (grow) => poly([16, 0.8 - grow * 1.3], [30.6 + grow * 1.2, 16], [16, 31.2 + grow * 1.3], [1.4 - grow * 1.2, 16]),
  PENNANT: (grow) => poly([4 - grow, 2 - grow], [28 + grow, 2 - grow], [28 + grow, 23 + grow * 0.6], [16, 31 + grow], [4 - grow, 23 + grow * 0.6]),
};

/** How bright a color looks, from 0 to 255. */
const bright = (hex) => { const [r, g, b] = rgb(hex); return r * 0.3 + g * 0.59 + b * 0.11; };
const apart = (a, b) => { const [x, y] = [rgb(a), rgb(b)]; return Math.hypot(...x.map((c, k) => (c - y[k]) * [1, 1.3, 0.8][k])); };

export function crests({ folder, say, picture }) {
  const list = COUNTRIES.flatMap(({ clubs }) => clubs.flat());
  const pixels = [];
  for (const { name, first, second, shape, charge, pattern } of list) {
    const canvas = new Canvas(SIZE, SIZE, 4);
    const outer = SHAPES[shape];
    const edge = bright(first) > 200 ? second : "#f4f4f4";
    canvas.fill(outer(0.8), "#181828").fill(outer(-0.4), edge).fill(outer(-2.2), first);
    const field = outer(-2.2);
    if (["HALVES", "SIDES"].includes(pattern)) canvas.fill(both(field, box(16, 0, 32, 32)), second);
    if (["STRIPES", "THIN", "CENTER"].includes(pattern)) [6, 14, 22].forEach((x) => canvas.fill(both(field, box(x, 0, x + 4, 32)), second));
    if (["HOOPS", "BAND", "YOKE", "TIP"].includes(pattern)) canvas.fill(both(field, box(0, 0, 32, 9)), second);
    if (pattern === "SASH") canvas.fill(both(field, line(6, [0, 30], [32, 2])), second);
    const plain = pattern === "PLAIN" || pattern === "CHECKS";
    // On a field in two colors, what it shows is on a disc.
    const disc = plain ? first : bright(first) < bright(second) ? first : second;
    if (!plain) canvas.fill(oval(16, 16, 9.8), disc);
    const ink = [second, first, "#f8f8f8", "#f8d048", "#181828"].find((color) => apart(color, disc) > 150);
    if (!CHARGES[charge]) throw new Error(`${name}: there is no ${charge}`);
    canvas.at(8.4, 7.6, 0.95, (c) => CHARGES[charge](c, ink, disc));
    pixels.push(...canvas.pixels().map((color) => color && color.map((x) => floor((round((min(max(x, 0), 255) / 255) * 31) * 255) / 31))));
  }
  say("", "; ---- Crests: 32 by 32, one below the other, in the order of the clubs", "", `CREST_SIDE = ${SIZE}`, `CREST_BYTES = ${SIZE * SIZE * 2}`);
  picture("crests", SIZE, SIZE * list.length, pixels, "direct");
  writeFileSync(join(folder, "clubs.asm"), clubs(list));
  writeFileSync(join(folder, "art/players.bin"), players(list));
}

const color = (hex) => `rgb(${rgb(hex).join(", ")})`;
const text = (string) => `.byte ${[...encode(string), 0].join(", ")}`;

function clubs(list) {
  const lines = [
    "; The countries, clubs and names of players. `node scripts/draw-soccer.mjs` writes this file from",
    "; scripts/soccer-clubs.mjs; do not edit it.",
    "", `COUNTRIES = ${COUNTRIES.length}`, "DIVISIONS = 2", "LEAGUES = COUNTRIES * DIVISIONS", `LEAGUE_CLUBS = ${COUNTRIES[0].clubs[0].length}`, "CLUBS = LEAGUES * LEAGUE_CLUBS", `CLUB_PLAYERS = ${SQUAD.length}`,
    "", "country_names: .long " + COUNTRIES.map((_, at) => `country_${at}`).join(", "),
    ...COUNTRIES.map(({ name }, at) => `country_${at}: ${text(name)}`),
    "league_names: .long " + COUNTRIES.flatMap((_, at) => [0, 1].map((k) => `league_${at}_${k}`)).join(", "),
    ...COUNTRIES.flatMap(({ leagues }, at) => leagues.map((name, k) => `league_${at}_${k}: ${text(name)}`)),
    "", "; A club: its name, three letters, how good it is, and two kits. A kit has the two colors of the shirt, its",
    "; pattern, the shorts, the socks, the sleeves and the numbers.",
    "CLUB_NAME = 0", "CLUB_SHORT = 4", "CLUB_STRENGTH = 8", "CLUB_HOME = 12", "CLUB_AWAY = 26", "CLUB_SIZE = 40",
    "KIT_FIRST = 0", "KIT_SECOND = 2", "KIT_PATTERN = 4", "KIT_SHORTS = 6", "KIT_SOCKS = 8", "KIT_SLEEVE = 10", "KIT_INK = 12", "KIT_SIZE = 14",
    "clubs:",
  ];
  const strings = [];
  list.forEach(({ name, short, strength, first, second, pattern, shorts, socks, away }, at) => {
    const mixed = ["STRIPES", "HOOPS", "HALVES", "CHECKS"].includes(pattern);
    // The number has to be seen on both colors of a shirt.
    const inkOn = (...colors) => ["#f8f8f8", "#181828", "#f8d828"].sort((a, b) => min(...colors.map((c) => apart(b, c))) - min(...colors.map((c) => apart(a, c))))[0];
    const sleeve = ["YOKE", "SIDES"].includes(pattern) ? second : first;
    const trim = apart(away, first) > 120 ? first : "#181828";
    lines.push(`        .long club_${at}`, `        ${text(short)}`, `        .word ${strength}, 0`,
      `        .word ${color(first)}, ${color(second)}, PATTERN_${pattern}, ${color(shorts)}, ${color(socks)}, ${color(sleeve)}, ${color(inkOn(first, mixed || pattern === "CENTER" ? second : first))}`,
      `        .word ${color(away)}, ${color(trim)}, PATTERN_YOKE, ${color(away)}, ${color(away)}, ${color(away)}, ${color(inkOn(away))}`);
    strings.push(`club_${at}: ${text(name)}`);
  });
  lines.push(...strings, "", "; Family names: 64 for each country, and then those of players from elsewhere.", "family_names:");
  const names = NAMES.map((some) => {
    if (some.length < 64) throw new Error(`${some[0]}: only ${some.length} names`);
    return some.slice(0, 64);
  });
  names.forEach((some, at) => lines.push(...Array.from({ length: 8 }, (_, k) => `        .long ${some.slice(k * 8, k * 8 + 8).map((_, i) => `name_${at}_${k * 8 + i}`).join(", ")}`)));
  names.forEach((some, at) => some.forEach((name, k) => lines.push(`name_${at}_${k}: ${text(name)}`)));
  lines.push("", "; Everybody who plays, in the order of the clubs. people.asm explains the records.", '        .asset players, data, file="art/players.bin"');
  return `${lines.join("\n")}\n`;
}

/** The places in a squad: 0 for a keeper, 1 a defender, 2 a midfielder, 3 a forward, and how good that one is. */
const SQUAD = [[0, 1], [0, -8], [1, 1], [1, 3], [1, 2], [1, -1], [1, -6], [1, -9], [2, 0], [2, 4], [2, 2], [2, -1], [2, -6], [2, -8], [3, 4], [3, 1], [3, -6], [3, -9]];

function players(list) {
  const random = randomizer(2015);
  const between = (low, high) => low + floor(random() * (high - low + 1));
  const bytes = [];
  list.forEach(({ strength }, at) => {
    const nation = floor(at / 24);
    const used = new Set();
    for (const [place, better] of SQUAD) {
      const abroad = random() < 0.12 + strength / 400;
      const from = !abroad ? nation : random() < 0.55 ? 4 : (nation + between(1, 3)) % 4;
      let name;
      do name = between(0, 63); while (used.has(from * 64 + name));
      used.add(from * 64 + name);
      const age = min(37, 17 + floor((random() + random()) * 9.4) + (place === 0 ? 2 : 0));
      const now = max(38, min(96, strength + better + between(-3, 3) - (age < 20 ? 6 : 0)));
      const later = age > 28 ? now : min(97, now + floor(random() * random() * (31 - age) * 2.4));
      const skin = from === 4 ? between(0, 3) : random() < 0.72 ? between(0, 1) : between(1, 3);
      const hair = skin > 1 ? [0, 0, 1, 5][between(0, 3)] : between(0, 5);
      bytes.push(name, between(0, 25) | (from << 5), skin | (hair << 2), age, between(0, 7) | (place << 4), now, later, 0);
    }
  });
  return Buffer.from(bytes);
}
