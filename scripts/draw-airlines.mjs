// Makes the textures, the models and the instrument panel of Slime Airlines, and the file that includes
// them. Run it after changing it:
//
//     node scripts/draw-airlines.mjs [folder]    the folder is `games/2/airlines` if it is left out
import { fileURLToPath } from "node:url";
import { mkdirSync, writeFileSync } from "node:fs";
import { NAMES } from "./airlines-land.mjs";
import { Model } from "./models.mjs";
import { encodePng } from "./png.mjs";

const HOME = process.argv[2] ?? fileURLToPath(new URL("../games/2/airlines", import.meta.url));
const OUT = `${HOME}/art`;
mkdirSync(OUT, { recursive: true });
const { abs, cos, floor, hypot, max, min, round, sin, PI } = Math;
const save = (name, width, height, pixels) => writeFileSync(`${OUT}/${name}.png`, encodePng(width, height, pixels));

// ---- Noise that repeats ----

/** A number from 0 to 1 for a point, always the same. */
function random(x, y, seed) {
  let n = Math.imul(x, 374_761_393) ^ Math.imul(y, 668_265_263) ^ Math.imul(seed + 1, 1_274_126_177);
  n = Math.imul(n ^ (n >>> 13), 1_103_515_245);
  return ((n ^ (n >>> 16)) >>> 0) / 2 ** 32;
}
const wrap = (x, size) => ((x % size) + size) % size;
/** Soft hills between random numbers, `cells` of them across a picture of `size`. */
function hills(x, y, size, cells, seed) {
  const [u, v] = [(x / size) * cells, (y / size) * cells];
  const [i, j] = [floor(u), floor(v)];
  const at = (a, b) => random(wrap(i + a, cells), wrap(j + b, cells), seed);
  const ease = (t) => t * t * (3 - 2 * t);
  const [a, b] = [ease(u - i), ease(v - j)];
  return (at(0, 0) * (1 - a) + at(1, 0) * a) * (1 - b) + (at(0, 1) * (1 - a) + at(1, 1) * a) * b;
}
const rough = (x, y, size, cells, seed) => hills(x, y, size, cells, seed) * 0.55 + hills(x, y, size, cells * 2, seed + 1) * 0.3 + hills(x, y, size, cells * 4, seed + 2) * 0.15;
const blend = (a, b, share) => a.map((value, i) => value + (b[i] - value) * share);
const shade = (color, by) => color.map((value) => max(0, min(255, round(value * by))));
const pick = (list, number) => list[min(list.length - 1, floor(number * list.length))];

/** A picture from a function that gives the color of a pixel. */
const paint = (name, width, height, color) => save(name, width, height, Array.from({ length: width * height }, (_, i) => color(i % width, floor(i / width))));

// ---- Land: one texture for each kind, 128 pixels for 305 m from north to south ----

const LAND = 128;
/** Blobs such as the tops of trees: the light and the number of the one at a point. */
function blobs(x, y, step, seed) {
  let best = [-1, 0];
  const cells = LAND / step;
  for (let j = -1; j <= 1; j++) {
    for (let i = -1; i <= 1; i++) {
      const [a, b] = [floor(x / step) + i, floor(y / step) + j];
      const [u, v] = [wrap(a, cells), wrap(b, cells)];
      const [cx, cy] = [(a + random(u, v, seed)) * step, (b + random(u, v, seed + 1)) * step];
      const reach = step * (0.55 + 0.35 * random(u, v, seed + 2));
      const away = hypot(x + 0.5 - cx, y + 0.5 - cy) / reach;
      // Light comes from the upper left.
      const light = 1 - away * 0.8 - ((x + 0.5 - cx) + (y + 0.5 - cy)) / reach * 0.3;
      if (away < 1 && light > best[0]) best = [light, random(u, v, seed + 3)];
    }
  }
  return best;
}
const forest = (step, seed, dark, colors) => (x, y) => {
  const [light, which] = blobs(x, y, step, seed);
  const tone = 0.85 + 0.3 * rough(x, y, LAND, 3, seed);
  return shade(light < 0 ? dark : shade(pick(colors, which), 0.72 + 0.5 * light), tone);
};
const ground = (cells, seed, low, high, grain = 0.12) => (x, y) => shade(blend(low, high, rough(x, y, LAND, cells, seed)), 1 - grain / 2 + grain * random(x, y, seed + 9));

/** Streets in a grid with something in each block. */
const streets = (across, down, wide, road, lot) => (x, y) => {
  const [a, b] = [x % across, y % down];
  if (a < wide || b < wide) return shade(road, 0.95 + 0.1 * random(x, y, 5));
  return lot(a - wide, b - wide, floor(x / across), floor(y / down), x, y);
};
const lawn = ground(6, 21, [84, 108, 66], [104, 126, 78]);
/** Houses with gardens and trees. */
const houses = (x, y, block, row, px, py) => {
  const [i, j] = [floor(x / 7), floor(y / 7)];
  const [u, v] = [x % 7, y % 7];
  const which = random(block * 9 + i, row * 9 + j, 31);
  if (which < 0.62 && u >= 1 && u <= 4 && v >= 1 && v <= 4) {
    const roof = pick([[132, 118, 110], [110, 104, 104], [146, 112, 92], [168, 160, 150], [92, 88, 94]], random(block * 9 + i, row * 9 + j, 32));
    return shade(roof, v < 3 ? 1.12 : 0.82);
  }
  if (which > 0.5 && hypot(u - 5, v - 5) < 1.6 + which) return shade([52, 84, 48], u + v < 10 ? 1.15 : 0.85);
  return lawn(px, py);
};
/** Large roofs with a shadow next to them. */
const roofs = (sizes, colors, seed) => (x, y, block, row) => {
  const [i, j] = [floor(x / sizes), floor(y / sizes)];
  const [u, v] = [x % sizes, y % sizes];
  const which = random(block * 5 + i, row * 5 + j, seed);
  const roof = pick(colors, random(block * 5 + i, row * 5 + j, seed + 1));
  if (which < 0.12) return shade([92, 92, 92], random(x, y, seed) < 0.3 ? 1.5 : 1); // cars
  if (u === sizes - 1 || v === sizes - 1) return [62, 64, 68];
  if (u === 0 || v === 0) return shade(roof, 1.15);
  return shade(roof, which > 0.7 && u > 2 && u < 6 && v > 2 && v < 5 ? 0.75 : 1);
};
/** Fields of all sizes, with hedges between them. */
const fields = (x, y) => {
  const rows = [0, 38, 70, 108, 128];
  const row = rows.findIndex((end) => y < end) - 1;
  const columns = [[0, 50, 90, 128], [0, 34, 62, 104, 128], [0, 70, 128], [0, 44, 88, 128]][row];
  const column = columns.findIndex((end) => x < end) - 1;
  if (x === columns[column] || y === rows[row]) return shade([66, 88, 50], 0.8 + 0.4 * random(x, y, 41));
  const which = random(column, row, 42);
  const color = pick([[142, 148, 78], [118, 138, 70], [170, 158, 96], [98, 122, 62], [134, 116, 80], [152, 160, 90]], which);
  const line = which > 0.5 ? x : y;
  return shade(color, (line % 3 === 0 ? 0.92 : 1.02) * (0.94 + 0.12 * rough(x, y, LAND, 5, 43)));
};

const LOOKS = {
  water: (x, y) => shade(blend([34, 66, 98], [44, 82, 112], rough(x, y, LAND, 7, 1)), 1 + 0.1 * (rough(x, y * 2, LAND, 16, 3) - 0.5)),
  snow: ground(5, 51, [214, 222, 236], [250, 252, 255], 0.03),
  rock: ground(7, 61, [92, 86, 82], [142, 134, 126], 0.2),
  desert: ground(4, 71, [200, 164, 108], [226, 194, 138], 0.06),
  grass: ground(4, 81, [92, 114, 62], [128, 138, 80]),
  savanna: ground(6, 91, [150, 136, 74], [178, 162, 96]),
  farmland: fields,
  broadleaf: forest(8, 101, [34, 52, 28], [[74, 104, 48], [86, 116, 54], [66, 94, 46], [98, 118, 58]]),
  conifer: forest(4, 111, [20, 36, 28], [[42, 72, 48], [36, 64, 44], [50, 80, 50], [44, 68, 54]]),
  rainforest: forest(8, 121, [16, 44, 20], [[34, 92, 40], [44, 108, 44], [28, 82, 42], [70, 116, 48]]),
  swamp: (x, y) => (rough(x, y, LAND, 6, 131) > 0.56 ? [48, 66, 70] : shade(blend([74, 92, 60], [104, 116, 72], random(x, y, 132)), 1)),
  tundra: ground(8, 141, [118, 120, 92], [158, 154, 124], 0.16),
  suburb: streets(64, 32, 2, [120, 120, 122], houses),
  city: streets(32, 32, 3, [104, 106, 110], roofs(9, [[152, 150, 146], [128, 126, 126], [174, 170, 162], [140, 112, 96], [112, 122, 116]], 151)),
  downtown: streets(32, 32, 4, [82, 84, 90], roofs(13, [[122, 124, 130], [146, 146, 150], [98, 102, 112], [134, 122, 112]], 161)),
  airfield: (x, y) => shade(blend([96, 120, 62], [112, 134, 70], rough(x, y, LAND, 4, 171)), (floor(x / 8) % 2 ? 0.97 : 1.03) * (0.96 + 0.08 * random(x, y, 172))),
};
for (const name of NAMES) paint(`land_${name}`, LAND, LAND, LOOKS[name]);

// ---- Runways and what is around them ----

const asphalt = (x, y, seed) => shade([74, 76, 80], 0.9 + 0.2 * random(x, y, seed));
const WHITE = [232, 232, 226];
// Only the ground. What is painted on it is made of shapes, further below, so that its edges stay sharp.
paint("strip", 64, 64, (x, y) => {
  // Slabs, with a dark seam between them, and patches of other ages.
  const seam = x === 0 || y === 0 ? 0.86 : 1;
  return shade(asphalt(x, y, 201), seam * (0.94 + 0.12 * rough(x, y, 64, 4, 202)));
});
// 0 to 9, L, C and R, in 8 columns each.
const GLYPHS = {
  0: ["0110", "1001", "1001", "1001", "1001", "1001", "0110"], 1: ["0010", "0110", "0010", "0010", "0010", "0010", "0111"],
  2: ["0110", "1001", "0001", "0010", "0100", "1000", "1111"], 3: ["1110", "0001", "0001", "0110", "0001", "0001", "1110"],
  4: ["1001", "1001", "1001", "1111", "0001", "0001", "0001"], 5: ["1111", "1000", "1000", "1110", "0001", "0001", "1110"],
  6: ["0110", "1000", "1000", "1110", "1001", "1001", "0110"], 7: ["1111", "0001", "0010", "0010", "0100", "0100", "0100"],
  8: ["0110", "1001", "1001", "0110", "1001", "1001", "0110"], 9: ["0110", "1001", "1001", "0111", "0001", "0001", "0110"],
  L: ["1000", "1000", "1000", "1000", "1000", "1000", "1111"], C: ["0110", "1001", "1000", "1000", "1000", "1001", "0110"],
  R: ["1110", "1001", "1001", "1110", "1010", "1001", "1001"],
};
paint("runway_digits", 128, 16, (x, y) => {
  const glyph = GLYPHS["0123456789LCR"[floor(x / 8)]];
  return glyph?.[floor((y - 1) / 2)]?.[floor((x % 8) / 2)] === "1" ? WHITE : undefined;
});
paint("concrete", 64, 64, (x, y) => (x % 16 === 0 || y % 16 === 0 ? [138, 138, 134] : shade([166, 166, 160], 0.95 + 0.1 * random(x, y, 211) - (rough(x, y, 64, 4, 212) > 0.62 ? 0.06 : 0))));

// ---- Trees and buildings ----

// Four trees next to each other: two conifers, a round one and a palm, 32 pixels wide each.
paint("trees", 128, 64, (x, y) => {
  const [tree, u] = [floor(x / 32), (x % 32) - 15.5];
  const from = 63 - y; // up from the ground
  const speck = random(x, y, 221);
  if (tree < 2) {
    if (from < 6) return abs(u) < 1.5 ? [72, 56, 44] : undefined;
    const step = (from - 6) % 10;
    const wide = (1 - (from - 6) / 58) * (tree ? 11 : 14) * (1.1 - step * 0.045) + (speck - 0.5) * 3;
    if (abs(u) > wide) return undefined;
    return shade(tree ? [50, 82, 56] : [40, 72, 48], 0.72 + step * 0.035 - u * 0.012 + speck * 0.2);
  }
  if (tree === 2) {
    if (from < 22 && abs(u) < 2) return [92, 74, 56];
    const away = hypot(u / 15, (from - 38) / 23) + (hills(x, y, 128, 32, 222) - 0.5) * 0.35;
    return away < 0.95 ? shade([84, 116, 54], 0.75 - u * 0.012 + (from - 38) * 0.011 + speck * 0.25) : undefined;
  }
  if (from < 48 && abs(u - sin(from / 30) * 3) < 1.4) return shade([128, 104, 78], from % 4 < 2 ? 1 : 0.85);
  const [a, b] = [u - 3, from - 48];
  const reach = hypot(a, b);
  const droop = b + reach * reach * 0.03;
  return reach < 16 && abs(sin(Math.atan2(droop, a) * 3.5)) > 0.55 ? shade([70, 122, 52], 0.8 + speck * 0.4) : undefined;
});
// Walls: windows of an office, and the sides of a low building.
paint("office", 32, 32, (x, y) => (x % 4 === 0 || y % 4 === 3 ? [166, 168, 172] : shade([64, 86, 112], 0.75 + 0.6 * random(floor(x / 4), floor(y / 4), 231))));
// The same at night: dark, but for the windows where somebody still works.
paint("office_night", 32, 32, (x, y) => {
  if (x % 4 === 0 || y % 4 === 3) return [18, 18, 26];
  const lit = random(floor(x / 4), floor(y / 4), 241);
  return lit > 0.62 ? shade([255, 214, 130], 0.6 + lit * 0.4) : [14, 18, 30];
});
// And the streets from above. Seen from far away, these become the glow of a town.
const street = (every, lamp, seed, share, base) => (x, y) => {
  const [a, b] = [x % every, y % every];
  if ((a === 0 && y % lamp === 0) || (b === 0 && x % lamp === 0)) return random(x, y, seed) < 0.8 ? [255, 190, 96] : [255, 236, 200];
  if (a === 0 || b === 0) return shade([124, 82, 46], 0.8 + 0.5 * random(x, y, seed + 1));
  return random(x, y, seed + 2) < share ? pick([[255, 220, 150], [220, 200, 170], [255, 170, 90]], random(x, y, seed + 3)) : shade(base, 0.8 + 0.4 * random(x, y, seed + 4));
};
paint("suburb_night", LAND, LAND, street(32, 4, 251, 0.03, [14, 17, 22]));
paint("city_night", LAND, LAND, street(16, 2, 261, 0.09, [26, 23, 28]));
paint("downtown_night", LAND, LAND, street(16, 2, 271, 0.22, [40, 34, 38]));
// ---- The sky ----
// Blending needs something behind it, and there the sky is not part of the 3D picture. So soft edges are dots, in this order.
const DOTS = [0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5];
const dots = (x, y, share) => share * 16 > DOTS[(y % 4) * 4 + (x % 4)] + 0.5;
/** Four clouds: heaps of balls with a flat floor. */
const heaps = [0, 1, 2, 3].map((i) => Array.from({ length: 13 }, (_, k) => {
  const [a, b, c] = [1, 2, 3].map((j) => random(k, j, 281 + i));
  const x = 64 + (a - 0.5) * 84;
  const size = (11 + c * 10) * (1 - abs(x - 64) / 95);
  return [x, 50 - size * 0.4 - b * (26 - abs(x - 64) * 0.42), size];
}));
paint("clouds", 256, 128, (px, py) => {
  const heap = heaps[floor(px / 128) + 2 * floor(py / 64)];
  const [x, y] = [px % 128, py % 64];
  const rag = (rough(px, py, 256, 32, 291) - 0.5) * 9;
  let [deep, light] = [-9, 0];
  for (const [cx, cy, size] of heap) {
    const inside = size - hypot(x - cx, (y - cy) * 1.15) + rag;
    deep = max(deep, inside);
    if (inside > 0) light = max(light, 0.5 + ((cy - y) / size) * 0.42 + ((cx - x) / size) * 0.16);
  }
  deep = min(deep, (54 + rag * 0.25 - y) * 1.6); // the floor
  if (x < 2 || x > 125 || y < 2 || !dots(px, py, deep / 5)) return undefined;
  const high = max(0, min(1, light * 0.75 + (50 - y) / 110 + (random(px, py, 292) - 0.5) * 0.05));
  return blend([150, 158, 176], [255, 255, 255], high);
});
paint("cloud_sheet", LAND, LAND, (x, y) => shade(blend([176, 182, 194], [236, 238, 242], rough(x, y, LAND, 4, 301)), 0.97 + 0.06 * random(x, y, 302)));
// Between them and a sky without a sheet there are holes in it.
paint("cloud_broken", LAND, LAND, (x, y) => {
  const deep = rough(x, y, LAND, 4, 301) + (rough(x, y, LAND, 16, 303) - 0.5) * 0.3 - 0.47;
  return dots(x, y, 0.5 + deep * 9) ? shade(blend([196, 202, 212], [250, 250, 252], min(1, max(0, deep * 3))), 0.97 + 0.06 * random(x, y, 302)) : undefined;
});
paint("sun", 64, 64, (x, y) => {
  const away = hypot(x - 31.5, y - 31.5);
  if (away < 7.5) return [255, 255, 255];
  return dots(x, y, 0.8 * (1 - (away - 6) / 25) ** 2.2 + 0.0) && away < 31 ? [255, 244, 222] : undefined;
});
paint("moon", 32, 32, (x, y) => (hypot(x - 15.5, y - 15.5) < 7 ? shade([232, 232, 220], 0.8 + 0.3 * rough(x, y, 32, 4, 311)) : undefined));
paint("rain_drop", 3, 14, (x, y) => (x === floor((13 - y) / 5) ? [190, 204, 222] : undefined));

paint("glow", 16, 16, (x, y) => shade([255, 255, 255], max(0, 1 - hypot(x - 7.5, y - 7.5) / 7.5)));

const model = () => new Model("draw-airlines.mjs");
const write = (shape, name) => shape.save(`${OUT}/${name}.obj`);

/** A box without a floor. `top` makes the roof smaller or larger. Colors are for the walls and the roof. */
function box(shape, [x, z], [wide, high, deep], wall, roof, { base = 0, top = 1, tile } = {}) {
  const corner = (i, up) => {
    const [a, b] = [[-1, 1], [1, 1], [1, -1], [-1, -1]][i % 4];
    const by = up ? top : 1;
    return [x + (a * wide * by) / 2, base + (up ? high : 0), z + (b * deep * by) / 2];
  };
  for (let i = 0; i < 4; i++) {
    const [a, b] = [corner(i, true), corner(i + 1, true)];
    const [c, d] = [corner(i + 1, false), corner(i, false)];
    const across = i % 2 ? deep : wide;
    const place = tile ? [[0, 0], [across / tile, 0], [across / tile, high / tile], [0, high / tile]] : [];
    if (tile) shape.material("OFFICE_PAINT");
    // Seen from outside, the next corner is to the left.
    shape.face(...[b, a, d, c].map((point, n) => shape.corner(point, { color: wall, place: place[n] })));
  }
  if (tile) shape.material("FLAT_PAINT");
  if (roof) shape.face(...[0, 1, 2, 3].map((i) => shape.corner(corner(i, true), { color: roof })));
}
/** A house with a pitched roof along x. */
function house(shape, [x, z], [wide, high, deep], wall, roof) {
  box(shape, [x, z], [wide, high, deep], wall);
  const [l, r, f, b, up, top] = [x - wide / 2 - 0.4, x + wide / 2 + 0.4, z - deep / 2 - 0.5, z + deep / 2 + 0.5, high - 0.1, high + deep * 0.42];
  const face = (points, color) => shape.face(...points.map((point) => shape.corner(point, { color })));
  face([[l, top, z], [r, top, z], [r, up, f], [l, up, f]], roof);
  face([[r, top, z], [l, top, z], [l, up, b], [r, up, b]], shade(roof, 0.9));
  face([[l, top, z], [l, up, f], [l, up, b]], wall);
  face([[r, top, z], [r, up, b], [r, up, f]], wall);
}
/** Two pictures of a tree that cross each other. */
function tree(shape, [x, z], tall, kind) {
  const wide = tall * 0.25;
  const [left, end] = [kind / 4, (kind + 1) / 4];
  for (const [a, b] of [[wide, 0], [0, wide]]) {
    const at = (side, high, u, v) => shape.corner([x + a * side, high, z + b * side], { place: [u, v], normal: [0, 1, 0], color: [255, 255, 255] });
    shape.face(at(-1, tall, left, 0), at(1, tall, end, 0), at(1, -tall * 0.06, end, 1), at(-1, -tall * 0.06, left, 1));
  }
}
const spread = (seed, i, reach) => [(random(i, 1, seed) - 0.5) * reach, (random(i, 2, seed) - 0.5) * reach];
for (const [name, seed, kinds, tall] of [["conifers", 301, [0, 1], 24], ["round_trees", 311, [2], 15], ["palms", 321, [3, 2], 20]]) {
  const shape = model();
  shape.material("TREE_PAINT");
  for (let i = 0; i < 5; i++) tree(shape, spread(seed, i, 90), tall * (0.75 + 0.6 * random(i, 3, seed)), kinds[i % kinds.length]);
  write(shape, name);
}
{
  const shape = model();
  shape.material("FLAT_PAINT");
  const walls = [[226, 220, 206], [198, 206, 210], [214, 196, 170], [184, 200, 180], [232, 232, 228]];
  const tops = [[122, 92, 80], [96, 96, 104], [140, 104, 84], [104, 90, 88], [88, 94, 100]];
  for (let i = 0; i < 5; i++) house(shape, [(i - 2) * 23, i % 2 ? 14 : -14], [11 + 3 * random(i, 1, 331), 5 + 2 * random(i, 2, 331), 9], walls[i], tops[i]);
  write(shape, "houses");
}
{
  const shape = model();
  for (const [at, size, wall] of [[[-28, -20], [34, 22, 24], [190, 180, 168]], [[22, -24], [28, 34, 28], [178, 186, 196]], [[-18, 26], [44, 14, 26], [206, 190, 170]], [[32, 24], [22, 44, 24], [170, 170, 178]]]) {
    box(shape, at, size, wall, [120, 120, 122], { tile: 24 });
  }
  write(shape, "blocks");
}
{
  const shape = model();
  shape.material("FLAT_PAINT");
  house(shape, [0, 0], [26, 7, 14], [150, 62, 50], [112, 108, 106]);
  shape.lathe([[0, 15, 0, 1], [3.2, 12.6, 0.7, 0.7], [3.2, 0, 1, 0]], 8, { at: [18, 0, 3], color: [196, 196, 192] });
  write(shape, "barn");
}
{
  // Seen from far away, so these are only as many walls as a real skyline needs to be known.
  const shape = model();
  const towers = [
    [0, 0, 46, 284, 46, [58, 60, 72]], [-120, 90, 44, 230, 40, [150, 164, 178]], [90, 120, 40, 222, 40, [176, 150, 138]],
    [-60, -130, 44, 188, 44, [168, 172, 180]], [130, -60, 38, 176, 38, [120, 136, 156]], [-210, -20, 42, 170, 36, [188, 184, 176]],
    [40, 240, 40, 184, 40, [140, 156, 170]], [-150, 230, 38, 150, 44, [172, 164, 150]], [180, 260, 40, 140, 36, [154, 160, 172]],
    [-30, 390, 42, 160, 42, [132, 146, 166]], [-240, 380, 46, 124, 40, [180, 174, 166]], [110, 420, 36, 146, 36, [164, 170, 178]],
    [60, -260, 44, 116, 40, [176, 162, 144]], [-130, -290, 50, 98, 44, [150, 150, 158]], [200, -220, 40, 90, 40, [186, 178, 166]],
    [10, 540, 44, 128, 40, [150, 166, 182]], [-160, 560, 40, 104, 44, [170, 168, 170]],
  ];
  for (const [x, z, wide, high, deep, wall] of towers) box(shape, [x, z], [wide, high, deep], wall, shade(wall, 0.7), { tile: 48, base: -20 });
  shape.material("FLAT_PAINT");
  box(shape, [250, 60], [30, 130, 30], [222, 214, 198], undefined, { base: -20 });
  box(shape, [250, 60], [30, 34, 30], [222, 214, 198], undefined, { base: 110, top: 0.02 });
  write(shape, "skyline");
}
{
  // The Space Noodle: three legs, a saucer, and a noodle that never lies down.
  const shape = model();
  shape.material("SOFT_PAINT");
  const bone = [236, 232, 218];
  shape.lathe([[9, 168, 0.4, 1], [21, 158, 0.6, 0.8], [21, 154, 1, -0.2], [8, 148, 0.4, -1]], 12, { color: [232, 150, 60] });
  shape.lathe([[7, 176, 0, 1], [9, 168, 1, 0.2]], 12, { color: bone });
  shape.lathe([[2.5, 150, 1, 0], [2.5, -6, 1, 0]], 6, { color: bone });
  for (let leg = 0; leg < 3; leg++) {
    const angle = (leg / 3) * 2 * PI;
    const rows = [[8, 150], [4.5, 92], [9, 40], [17, -8]].map(([out, high]) => [0, 1, 2, 3].map((i) => {
      const [a, b] = [[-1.6, 1.6], [1.6, 1.6], [1.6, -1.6], [-1.6, -1.6]][3 - (i % 4)];
      const [x, z] = [a, out + b];
      const point = [x * cos(angle) + z * sin(angle), high, z * cos(angle) - x * sin(angle)];
      return shape.corner(point, { color: bone, normal: [a * cos(angle) + b * sin(angle), 0.2, b * cos(angle) - a * sin(angle)] });
    })).map((row) => [...row, row[0]]);
    shape.skin(rows);
  }
  const noodle = [];
  for (let i = 0; i <= 14; i++) {
    const [x, y, z] = [sin(i * 0.9) * (3.4 - i * 0.2), 175 + i * 1.5, cos(i * 0.9) * (3.4 - i * 0.2)];
    noodle.push([0, 1, 2, 0].map((side) => {
      const angle = (-side / 3) * 2 * PI;
      return shape.corner([x + cos(angle) * 0.7, y, z + sin(angle) * 0.7], { color: [250, 214, 110], normal: [cos(angle), 0.3, sin(angle)] });
    }));
  }
  shape.skin(noodle.reverse());
  write(shape, "noodle");
}
{
  const shape = model();
  shape.material("SOFT_PAINT");
  shape.lathe([[3.4, 20, 1, 0], [4, 0, 1, 0]], 8, { color: [206, 204, 196] });
  shape.lathe([[6, 20.2, 1, -0.2], [3.4, 18.5, 0.2, -1]], 8, { color: [190, 188, 180] });
  shape.lathe([[6.6, 24.6, 1, 0], [5.6, 20.2, 1, 0]], 8, { color: [44, 74, 88] });
  shape.lathe([[0, 26.4, 0, 1], [7, 24.6, 0.3, 1]], 8, { color: [96, 176, 92] });
  shape.lathe([[0.2, 33, 1, 0], [0.2, 26, 1, 0]], 4, { color: [200, 60, 50] });
  write(shape, "tower");
}
{
  // Half a barrel, with the door toward +z, which is the front.
  const shape = model();
  shape.material("SOFT_PAINT");
  const arc = Array.from({ length: 9 }, (_, i) => [cos((i / 8) * PI) * 14, sin((i / 8) * PI) * 9.5, cos((i / 8) * PI), sin((i / 8) * PI)]);
  const row = (z) => arc.map(([x, y, a, b]) => shape.corner([x, y, z], { color: [172, 180, 184], normal: [a, b, 0] }));
  shape.skin([row(-12), row(12)]);
  shape.material("FLAT_PAINT");
  for (const [z, order] of [[12, arc], [-12, [...arc].reverse()]]) shape.face(...order.map(([x, y]) => shape.corner([x, y, z], { color: [134, 142, 148] })));
  shape.face(...[[9, 6.2], [9, 0], [-9, 0], [-9, 6.2]].map(([x, y]) => shape.corner([x, y, 12.1], { color: [70, 78, 88] })));
  write(shape, "hangar");
}
{
  const shape = model();
  box(shape, [0, 0], [150, 13, 34], [206, 212, 216], [186, 188, 188], { tile: 19 });
  shape.material("FLAT_PAINT");
  box(shape, [0, 2], [158, 1.8, 42], [96, 176, 92], [226, 228, 226], { base: 13 });
  write(shape, "terminal");
}

// ---- Flat things: one unit wide and long, around 0 ----

function flat(name, material, pieces) {
  const shape = model();
  shape.material(material);
  for (const [[left, near, right, far], [u, v, u2, v2]] of pieces) {
    const at = (x, z, a, b) => shape.corner([x, 0, z], { place: [a, b], normal: [0, 1, 0], color: [255, 255, 255] });
    shape.face(at(left, far, u, v), at(right, far, u2, v), at(right, near, u2, v2), at(left, near, u, v2));
  }
  write(shape, name);
}
const whole = [-0.5, -0.5, 0.5, 0.5];
/** Ground of asphalt, with these columns from left to right and how light each edge is at the near and the far end. */
function asphaltMesh(columns, segments, across, along) {
  const shape = model();
  shape.material("STRIP_PAINT");
  for (let k = 0; k < segments; k++) {
    // The texture starts again in each segment, since it can only repeat a few times.
    const corner = ([x, near, far], end) => {
      const part = (k + end) / segments;
      const light = 255 * (near + (far - near) * min(1, part * 1.6));
      return shape.corner([x, 0, part - 0.5], { place: [(x + 0.5) * across, (1 - end) * along], normal: [0, 1, 0], color: [light, light, light] });
    };
    for (let i = 1; i < columns.length; i++) shape.face(corner(columns[i - 1], 1), corner(columns[i], 1), corner(columns[i], 0), corner(columns[i - 1], 0));
  }
  return shape;
}
write(asphaltMesh([[-0.5, 1, 1], [0.5, 1, 1]], 2, 3, 7), "strip_mesh");
write(asphaltMesh([[-0.5, 0.96, 0.96], [0.5, 0.96, 0.96]], 1, 1, 7), "far_strip_mesh");
// Where planes touch down, their tires leave the middle dark.
write(asphaltMesh([[-0.5, 1, 1], [-0.22, 1, 0.94], [0, 1, 0.62], [0.22, 1, 0.94], [0.5, 1, 1]], 2, 3, 7), "strip_end_mesh");

/** What is painted on the ground, 1 above it, as rectangles: left and right as parts of the width, near and far in meters. */
function marks(name, long, boxes, color = WHITE) {
  const shape = model();
  shape.material("FLAT_PAINT");
  for (const [left, right, near, far] of boxes) {
    const at = (x, meters) => shape.corner([x, 1, meters / long - 0.5], { normal: [0, 1, 0], color });
    shape.face(at(left, far), at(right, far), at(right, near), at(left, near));
  }
  write(shape, name);
}
const both = ([left, right, near, far]) => [[left, right, near, far], [-right, -left, near, far]];
const dashes = (first, count) => Array.from({ length: count }, (_, i) => [-0.01, 0.01, first + i * 61, first + i * 61 + 36]);
const sides = (long) => both([0.465, 0.485, 0, long]);
marks("strip_marks", 427, [...dashes(12, 7), ...sides(427)]);
marks("small_strip_marks", 427, dashes(12, 7));
marks("small_end_marks", 330, dashes(110, 4).map(([left, right, near, far]) => [left, right, near, min(far, 330)]));
marks("strip_end_marks", 330, [
  ...dashes(110, 4).map(([left, right, near, far]) => [left, right, near, min(far, 330)]), ...sides(330),
  [-0.465, 0.465, 0, 3], // where it starts
  ...[0.07, 0.17, 0.27, 0.37].flatMap((x) => both([x, x + 0.055, 7, 47])),
  ...[0.17, 0.23, 0.29].flatMap((x) => both([x, x + 0.035, 152, 174])),
  ...both([0.17, 0.29, 262, 308]), // to aim for
]);
flat("apron_mesh", "CONCRETE_PAINT", [[whole, [0, 0, 5, 7]]]);
{
  // The yellow line lies between two halves of asphalt.
  const shape = asphaltMesh([[-0.5, 1, 1], [-0.025, 1, 1]], 1, 1, 7);
  const add = (x, x2, place, color) => {
    const at = (x, z) => shape.corner([x, 0, z], { place: place && [x + 0.5, (0.5 - z) * 7], normal: [0, 1, 0], color });
    shape.face(at(x, 0.5), at(x2, 0.5), at(x2, -0.5), at(x, -0.5));
  };
  add(0.025, 0.5, true, [255, 255, 255]);
  shape.material("FLAT_PAINT");
  add(-0.025, 0.025, false, [222, 180, 40]);
  write(shape, "taxiway_mesh");
}
for (let i = 0; i < 13; i++) flat(`digit_${"0123456789LCR"[i].toLowerCase()}`, "DIGIT_PAINT", [[whole, [i / 16, 0, (i + 1) / 16, 1]]]);
{
  // A lamp that is seen from every side.
  for (const [name, color] of [["white_lamp", [255, 255, 240]], ["red_lamp", [255, 50, 40]], ["green_lamp", [60, 255, 110]]]) {
    const shape = model();
    shape.material("LAMP_PAINT");
    shape.lathe([[0, 0.5, 0, 1], [0.5, 0, 1, 0], [0, -0.5, 0, -1]], 4, { color });
    write(shape, name);
  }
}

// ---- Far away in the sky ----

{
  // Something flat that the game turns to the camera, 2 wide around 0. Its texture is a part of a picture.
  const board = (name, material, [u, v, u2, v2], [wide, low, high]) => {
    const shape = model();
    shape.material(material);
    const at = (x, y, a, b) => shape.corner([x, y, 0], { place: [a, b], normal: [0, 0, -1], color: [255, 255, 255] });
    shape.face(at(-wide, high, u, v), at(wide, high, u2, v), at(wide, low, u2, v2), at(-wide, low, u, v2));
    write(shape, name);
  };
  board("sun_board", "SUN_PAINT", [0, 0, 1, 1], [1, -1, 1]);
  board("moon_board", "MOON_PAINT", [0, 0, 1, 1], [1, -1, 1]);
  for (let i = 0; i < 4; i++) board(`cloud_${i}`, "CLOUD_PAINT", [(i % 2) / 2, floor(i / 2) / 2, (i % 2) / 2 + 0.5, floor(i / 2) / 2 + 0.5], [1, 0, 1]);
  const stars = model();
  stars.material("STAR_PAINT");
  for (let i = 0; i < 150; i++) {
    const [turn, up] = [random(i, 1, 321) * 2 * PI, 0.02 + 0.96 * random(i, 2, 321)];
    const out = Math.sqrt(1 - up * up);
    const to = [sin(turn) * out, up, cos(turn) * out];
    const [a, b] = [[cos(turn), 0, -sin(turn)], [-sin(turn) * up, out, -cos(turn) * up]];
    const light = 90 + 165 * random(i, 3, 321) ** 2;
    const color = shade(pick([[255, 255, 255], [220, 230, 255], [255, 236, 210]], random(i, 4, 321)), light / 255);
    const half = light > 190 ? 0.0032 : 0.0022;
    const at = (x, y) => stars.corner(to.map((value, k) => (value + a[k] * x * half + b[k] * y * half) * 100), { normal: [0, 1, 0], color });
    stars.face(at(-1, 1), at(1, 1), at(1, -1), at(-1, -1));
  }
  write(stars, "stars");
  // The clouds of a gray day: one sheet, 8 of its textures wide.
  const sheet = model();
  sheet.material("SHEET_PAINT");
  const grid = Array.from({ length: 5 }, (_, j) => Array.from({ length: 5 }, (_, i) => sheet.corner([i / 4 - 0.5, 0, j / 4 - 0.5], { place: [i * 1.75, 7 - j * 1.75], normal: [0, 1, 0], color: [255, 255, 255] })));
  for (let j = 0; j < 4; j++) for (let i = 0; i < 4; i++) sheet.face(grid[j + 1][i], grid[j + 1][i + 1], grid[j][i + 1], grid[j][i]);
  write(sheet, "sheet");
}

// ---- The Sessile 172 ----

const [CREAM, SLIME, DEEP, GLASS, DARK, TIRE] = [[240, 240, 232], [104, 196, 88], [46, 120, 66], [48, 74, 96], [70, 74, 80], [36, 36, 40]];
/** The hull is a skin around frames: how far back, half its width, its floor, its roof, and how square it is. */
const FRAMES = [
  [2.02, 0.12, -0.12, 0.14, 1], [1.92, 0.36, -0.42, 0.3, 0.9], [1.2, 0.5, -0.58, 0.36, 0.8], [0.72, 0.54, -0.62, 0.42, 0.7],
  [0.2, 0.56, -0.62, 0.95, 0.65], [-0.9, 0.56, -0.6, 0.98, 0.65], [-1.7, 0.46, -0.5, 0.8, 0.75], [-3.4, 0.24, -0.22, 0.42, 0.9], [-5.3, 0.07, 0.02, 0.3, 1],
];
function hull(shape, sides) {
  const ring = ([z, wide, floor_, roof, square], glass) => {
    const [middle, tall] = [(floor_ + roof) / 2, (roof - floor_) / 2];
    return Array.from({ length: sides + 1 }, (_, i) => {
      // Around to the right, seen from ahead.
      const angle = (i / sides) * 2 * PI + PI / 2;
      const power = (value) => Math.sign(value) * abs(value) ** square;
      const [a, b] = [power(cos(angle)), power(sin(angle))];
      const y = middle + b * tall;
      const color = glass && y > 0.36 && y < 0.92 ? GLASS : y < -0.3 ? DEEP : y < 0.02 ? SLIME : CREAM;
      return { point: [a * wide, y, z], normal: [cos(angle), sin(angle), 0.1], color };
    });
  };
  for (let i = 1; i < FRAMES.length; i++) {
    const glass = i >= 4 && i <= 6;
    // Windows have hard edges, so each strip has corners of its own.
    const rows = [FRAMES[i - 1], FRAMES[i]].map((frame) => ring(frame, glass));
    for (let j = 0; j < sides; j++) {
      const strip = [rows[1][j], rows[1][j + 1], rows[0][j + 1], rows[0][j]];
      const high = strip.reduce((sum, { point }) => sum + point[1], 0) / 4;
      const seen = glass && high > 0.4 && high < (i === 4 ? 0.95 : 0.8) && !(i === 6 && j % 2);
      const color = seen ? GLASS : undefined;
      shape.face(...strip.map(({ point, normal, color: own }) => shape.corner(point, { normal, color: color ?? (own === GLASS ? CREAM : own) })));
    }
  }
}
/** A flat box from a line in front to one behind: both have a left and a right end, and a thickness. */
function blade(shape, front, back, thick, color, under = color, edge = color) {
  const up = (point, by) => [point[0], point[1] + by, point[2]];
  const [a, b] = front, [c, d] = back;
  const face = (points, paint) => shape.face(...points.map((point) => shape.corner(point, { color: paint })));
  const [t, s] = [thick / 2, thick / 6];
  face([up(a, t), up(b, t), up(d, s), up(c, s)], color);
  face([up(b, -t), up(a, -t), up(c, -s), up(d, -s)], under);
  face([up(b, t), up(a, t), up(a, -t), up(b, -t)], edge);
  face([up(b, t), up(b, -t), up(d, -s), up(d, s)], edge);
  face([up(a, -t), up(a, t), up(c, s), up(c, -s)], edge);
}
const HINGE = -0.95; // where flaps and ailerons begin, along z
/** A model that stands so high over its own ground. */
const standing = (up) => {
  const shape = model();
  const { corner } = shape;
  shape.corner = ([x, y, z], rest) => corner.call(shape, [x, y + up, z], rest);
  return shape;
};
/** What turns in front of an engine, around 0. */
function propeller(shape, color, long) {
  shape.material("SOFT_PAINT");
  const cone = Array.from({ length: 7 }, (_, i) => (-i / 6) * 2 * PI);
  const circle = (r, z, n) => cone.map((angle) => shape.corner([cos(angle) * r, sin(angle) * r, z], { color, normal: [cos(angle), sin(angle), n] }));
  shape.skin([[shape.corner([0, 0, 0.3], { color, normal: [0, 0, 1] })], circle(0.15, 0, 0.4)].map((row) => [...row].reverse()));
  // Turning blades are a disc that one sees through, with two darker ones in it.
  shape.material("DISC_PAINT");
  const disc = Array.from({ length: 14 }, (_, i) => [cos((-i / 14) * 2 * PI) * long, sin((-i / 14) * 2 * PI) * long, 0.02]);
  shape.face(...disc.map((point) => shape.corner(point, { color: [214, 224, 234], normal: [0, 0, 1] })));
  for (const way of [1, -1]) {
    shape.face(...[[0.06, 0], [0.1, 0.5], [0.05, long - 0.01], [-0.05, long - 0.01], [-0.06, 0]].map(([x, y]) => shape.corner([x * way, y * way, 0.03], { color: [30, 30, 34], normal: [0, 0, 1] })));
  }
}
function plane(parts, sides) {
  const shape = parts ? model() : standing(1.38);
  if (parts) shape.part("HULL_PART");
  shape.material("SOFT_PAINT");
  hull(shape, sides);
  shape.material("FLAT_PAINT");
  const wing = (side) => {
    const at = (x, z) => [side * x, 0.98 + x * 0.03, z];
    const [root, bend, tip] = [0, 2.7, 5.5];
    const pair = (a, b) => (side > 0 ? [a, b] : [b, a]);
    const back = parts ? HINGE : -1.35;
    blade(shape, pair(at(root, 0.42), at(bend, 0.42)), pair(at(root, back), at(bend, back)), 0.2, CREAM, CREAM);
    blade(shape, pair(at(bend, 0.42), at(tip, 0.3)), pair(at(bend, back), at(tip, parts ? HINGE : -0.8)), 0.17, CREAM, CREAM);
    blade(shape, pair(at(tip - 0.02, 0.3), at(tip + 0.12, 0.2)), pair(at(tip - 0.02, -0.8), at(tip + 0.12, -0.75)), 0.13, SLIME);
    // The strut, from the floor of the cabin to the wing.
    const [low, high] = [[side * 0.52, -0.45, 0.02], [side * 2.45, 0.98, -0.1]];
    const near = (point, z) => [point[0], point[1], point[2] + z];
    const strut = [near(low, 0.07), near(high, 0.07), near(high, -0.07), near(low, -0.07)];
    for (const order of [strut, [...strut].reverse()]) shape.face(...order.map((point) => shape.corner(point, { color: CREAM })));
  };
  wing(1);
  wing(-1);
  // The tail. The fin is a blade that stands up.
  const stab = (side) => {
    const at = (x, z) => [side * x, 0.2, z];
    const pair = (a, b) => (side > 0 ? [a, b] : [b, a]);
    blade(shape, pair(at(0, -4.5), at(1.7, -4.75)), pair(at(0, parts ? -5.2 : -5.65), at(1.7, parts ? -5.2 : -5.6)), 0.09, CREAM);
  };
  stab(1);
  stab(-1);
  const fin = [[0, 0.3, -3.7], [0, 1.62, -5.0], [0, 1.62, parts ? -5.3 : -5.75], [0, 0.18, parts ? -5.2 : -5.6]];
  const both = (points, color) => {
    for (const [order, x] of [[points, 0.04], [[...points].reverse(), -0.04]]) shape.face(...order.map(([a, y, z]) => shape.corner([a + (x > 0 ? -x : -x), y, z], { color })));
  };
  both(fin, SLIME);
  // The wheels, with a cover over each, and their legs.
  for (const [x, z] of [[-1.22, -0.35], [1.22, -0.35], [0, 1.28]]) {
    box(shape, [x, z], [0.2, 0.34, 0.62], CREAM, CREAM, { base: -1.22, top: 0.7 });
    box(shape, [x, z], [0.13, 0.16, 0.3], TIRE, undefined, { base: -1.38 });
    const top = [x * 0.38, -0.5, z];
    const foot = [x, -1.0, z];
    const leg = [[top[0], top[1], z + 0.07], [foot[0], foot[1], z + 0.05], [foot[0], foot[1], z - 0.05], [top[0], top[1], z - 0.07]];
    for (const order of [leg, [...leg].reverse()]) shape.face(...order.map((point) => shape.corner(point, { color: CREAM })));
  }
  if (!parts) return shape;
  // What moves. Each has its joint at 0.
  for (const side of [-1, 1]) {
    const pair = (a, b) => (side > 0 ? [a, b] : [b, a]);
    shape.part(side < 0 ? "LEFT_FLAP_PART" : "RIGHT_FLAP_PART");
    const rise = (x) => x * 0.03;
    blade(shape, pair([side * 0.55, rise(0.55), 0], [side * 2.68, rise(2.68), 0]), pair([side * 0.55, rise(0.55), -0.42], [side * 2.68, rise(2.68), -0.42]), 0.09, CREAM);
    shape.part(side < 0 ? "LEFT_AILERON_PART" : "RIGHT_AILERON_PART");
    blade(shape, pair([side * 2.74, rise(2.74), 0], [side * 5.4, rise(5.4), 0]), pair([side * 2.74, rise(2.74), -0.4], [side * 5.4, rise(5.4), -0.08]), 0.08, CREAM);
  }
  shape.part("ELEVATOR_PART");
  blade(shape, [[-1.7, 0, 0], [1.7, 0, 0]], [[-1.65, 0, -0.42], [1.65, 0, -0.42]], 0.07, SLIME);
  shape.part("RUDDER_PART");
  both([[0, 1.42, -0.1], [0, 1.42, -0.55], [0, -0.05, -0.42], [0, -0.02, 0]].map(([x, y, z]) => [x, y, z]), DEEP);
  shape.part("PROPELLER_PART");
  propeller(shape, DEEP, 0.95);
  return shape;
}
// ---- Planes with jet engines ----

const [STEEL, WING] = [[168, 174, 180], [206, 210, 212]];
/** A tube along z around [x, y]. A frame has its z, its radius, how high its middle is, and half its height. */
function tube(shape, frames, sides, paint, [x, y] = [0, 0]) {
  const rings = frames.map(([z, radius, middle = 0, tall = radius]) => Array.from({ length: sides + 1 }, (_, i) => {
    // Around to the right from the top, seen from ahead.
    const angle = PI / 2 + (i / sides) * 2 * PI;
    return { point: [x + cos(angle) * radius, y + middle + sin(angle) * tall, z], normal: [cos(angle), sin(angle), 0.05] };
  }));
  for (let i = 1; i < rings.length; i++) for (let j = 0; j < sides; j++) {
    const strip = [rings[i][j], rings[i][j + 1], rings[i - 1][j + 1], rings[i - 1][j]];
    const color = paint(i, strip.reduce((sum, { normal }) => sum + normal[1], 0) / 4);
    shape.face(...strip.map(({ point, normal }) => shape.corner(point, { normal, color })));
  }
}
/** A wing or a tail surface: ribs from the root to the tip, each with how far out, how high, and its front and back. */
function lifting(shape, ribs, thick, side, color, under) {
  for (let i = 1; i < ribs.length; i++) {
    const line = (at) => [ribs[i - 1], ribs[i]].map((rib) => [side * rib[0], rib[1], rib[at]]).sort((a, b) => a[0] - b[0]);
    blade(shape, line(2), line(3), thick, color, under);
  }
}
/**
 * A plane with jets, its wheels down. All measures are in meters from its middle, with its nose ahead.
 * `glass` is the piece of the hull with the windscreen. With `joints`, what moves is a part of its own: those
 * become the joint of each part, and how far its hinge is swept back.
 */
function jet({ frames, sides, glass, windows, wing, stab, fin, engines, wheels, paint = {}, deep = 1.1, thick = 0.4, up = 0 }, joints) {
  const shape = standing(up);
  const { hull = CREAM, belly = STEEL, tail = DEEP, cowl = SLIME, stripe } = paint;
  if (joints) shape.part("HULL_PART");
  shape.material("SOFT_PAINT");
  tube(shape, frames, sides, (i, up) => (i === glass && up > 0.3 && up < 0.95 ? GLASS : up < -0.45 ? belly : stripe && up < 0.1 ? stripe : hull));
  for (const [x, y, z, radius, long] of engines) for (const side of [-1, 1]) {
    tube(shape, [[z + long / 2, 0.01], [z + long / 2 - 0.05, radius * 0.95]], sides - 2, () => DARK, [side * x, y]);
    tube(shape, [[z + long / 2, radius * 0.95], [z, radius], [z - long / 2, radius * 0.55], [z - long / 2, 0.01]], sides - 2, (i) => (i === 3 ? DARK : cowl), [side * x, y]);
  }
  shape.material("FLAT_PAINT");
  for (const [front, back, x, y, tall] of windows) for (const side of [-1, 1]) {
    const row = [[side * x, y + tall, front], [side * x, y + tall, back], [side * x, y, back], [side * x, y, front]];
    shape.face(...(side > 0 ? row.reverse() : row).map((point) => shape.corner(point, { color: GLASS, normal: [side, 0, 0] })));
  }
  // The last quarter of the wing moves: flaps up to the bend, and ailerons on the outer half behind it.
  const hinge = ([x, y, front, back]) => [x, y, front, back + (front - back) * 0.26];
  for (const side of [-1, 1]) {
    lifting(shape, joints ? wing.map(hinge) : wing, thick, side, WING, STEEL);
    if (!joints) lifting(shape, stab, thick / 2, side, WING, STEEL);
  }
  // From behind one sees how thick the fin is.
  const half = joints ? thick * 0.45 : 0.08;
  for (const side of [1, -1]) {
    const points = side > 0 ? fin : [...fin].reverse();
    shape.face(...points.map(([y, z]) => shape.corner([-half * side, y, z], { color: tail, normal: [-side, 0, 0] })));
  }
  if (joints) {
    const [low, high, far, near] = fin;
    const edge = (a, b, normal) => shape.face(...[[-half, a], [-half, b], [half, b], [half, a]].map(([x, [y, z]]) => shape.corner([x, y, z], { color: tail, normal })));
    edge(near, far, [0, 0, -1]);
    edge(far, high, [0, 1, 0]);
    edge(high, low, [0, 0.6, 0.8]);
  }
  const legs = () => {
    for (const [x, z, floor_, wide] of wheels) for (const side of x ? [-1, 1] : [1]) box(shape, [side * x, z], [wide, -floor_ * 0.7, deep], TIRE, TIRE, { base: floor_ });
  };
  if (!joints) {
    legs();
    return shape;
  }
  joints.HULL_PART = [0, 0, 0, 0];
  const between = (a, b, by) => a.map((value, i) => value + (b[i] - value) * by);
  const flap = (name, side, near, far, color) => {
    // Turned back by its sweep, the hinge lies along x, and so the part can turn around it.
    const [root, tip] = [near, far].map((rib) => [rib[0], rib[1], hinge(rib)[3], rib[3]]);
    const sweep = Math.atan2(root[2] - tip[2], tip[0] - root[0]);
    joints[name] = [side * root[0], root[1], root[2], side * sweep];
    shape.part(name);
    const at = ([x, y, z]) => {
      const [out, back] = [x - root[0], z - root[2]];
      return [side * (out * cos(sweep) - back * Math.sin(sweep)), y - root[1], out * Math.sin(sweep) + back * cos(sweep)];
    };
    const pair = (a, b) => (side > 0 ? [a, b] : [b, a]);
    blade(shape, pair(at([root[0], root[1], root[2]]), at([tip[0], tip[1], tip[2]])), pair(at([root[0], root[1], root[3]]), at([tip[0], tip[1], tip[3]])), thick * 0.45, color, STEEL);
  };
  for (const side of [-1, 1]) {
    const which = side < 0 ? "LEFT" : "RIGHT";
    flap(`${which}_FLAP_PART`, side, wing[0], wing[1], WING);
    flap(`${which}_AILERON_PART`, side, between(wing[1], wing[2], 0.02), wing[2], WING);
  }
  // Its whole tailplane turns, around the middle of its root.
  const [, high, front, back] = stab[0];
  const middle = (front + back) / 2;
  joints.ELEVATOR_PART = [0, high, middle, 0];
  shape.part("ELEVATOR_PART");
  for (const side of [-1, 1]) lifting(shape, stab.map(([x, y, a, b]) => [x, y - high, a - middle, b - middle]), thick / 2, side, WING, STEEL);
  joints.WHEELS_PART = [0, 0, 0, 0];
  shape.part("WHEELS_PART");
  legs();
  return shape;
}
/** The same from far away: a hull with four sides, and everything else is flat. */
function farJet({ frames, wing, stab, fin, engines, up = 0 }) {
  const shape = standing(up);
  shape.material("SOFT_PAINT");
  tube(shape, [frames[0], frames[2], frames.at(-3), frames.at(-1)], 4, () => CREAM);
  shape.material("FLAT_PAINT");
  const flat = (points, color, normal) => {
    for (const order of [points, [...points].reverse()]) shape.face(...order.map((point) => shape.corner(point, { color, normal })));
  };
  for (const ribs of [wing, stab]) for (const side of [-1, 1]) {
    const [near, far] = [ribs[0], ribs.at(-1)];
    flat([[side * near[0], near[1], near[2]], [side * far[0], far[1], far[2]], [side * far[0], far[1], far[3]], [side * near[0], near[1], near[3]]], WING, [0, 1, 0]);
  }
  flat(fin.map(([y, z]) => [0, y, z]), DEEP, [1, 0, 0]);
  for (const [x, y, z, radius, long] of engines) for (const side of [-1, 1]) flat([[side * x, y + radius, z + long / 2], [side * x, y + radius, z - long / 2], [side * x, y - radius, z - long / 2], [side * x, y - radius, z + long / 2]], SLIME, [side, 0, 0]);
  return shape;
}
const BORING_737 = {
  frames: [[15.6, 0.1, -0.55], [14.8, 0.9, -0.45, 0.95], [13.2, 1.55, -0.15, 1.6], [11.6, 1.88, 0, 2], [-7, 1.88, 0, 2], [-13, 1.2, 0.5, 1.4], [-18.4, 0.25, 1.1, 0.5]],
  glass: 2,
  windows: [[11, -9, 1.9, 0.35, 0.4]],
  wing: [[1.2, -1.1, 4.4, -3.4], [5.6, -0.6, 1.6, -3.6], [17, 0.7, -5.2, -6.8]],
  stab: [[0.6, 1.1, -14.2, -17.6], [7, 1.7, -17.6, -19.1]],
  fin: [[1.6, -11.4], [8.2, -16.8], [8.2, -19.2], [1.3, -17.6]],
  engines: [[4.9, -1.9, 3.9, 1.05, 4.4]],
  wheels: [[2.8, -1.4, -3.4, 0.9], [0, 12, -3.4, 0.5]],
};
const LEARNT_45 = {
  frames: [[8.6, 0.05, -0.25], [7.7, 0.42, -0.1, 0.45], [6.3, 0.7, 0.08, 0.7], [5, 0.82, 0.2, 0.9], [-2, 0.82, 0.2, 0.9], [-5, 0.6, 0.35, 0.7], [-8.5, 0.12, 0.6, 0.25]],
  glass: 3,
  windows: [[3.9, -1.4, 0.84, 0.3, 0.3]],
  wing: [[0.5, -0.55, 1.9, -1.4], [2.6, -0.4, 0.75, -1.4], [7.3, 0.05, -1, -2]],
  stab: [[0, 2.5, -7.8, -9.2], [2.4, 2.52, -8.6, -9.5]],
  fin: [[0.9, -4.6], [2.55, -7.7], [2.55, -9.3], [0.8, -8.4]],
  engines: [[1.4, 0.6, -4, 0.46, 2.7]],
  wheels: [[1.35, -0.5, -1.55, 0.22], [0, 6, -1.55, 0.18]],
  paint: { belly: [58, 66, 110], tail: [58, 66, 110], cowl: CREAM, stripe: [214, 176, 84] },
  deep: 0.5,
  thick: 0.2,
};
const BORING_747 = {
  frames: [[33.4, 0.15, -1.5], [32, 1.7, -1.1, 1.9], [29, 2.8, 0.2, 3.3], [25.5, 3.2, 0.75, 4.15], [12, 3.25, 0.75, 4.15], [6.5, 3.25, 0, 3.4], [-16, 3.25, 0, 3.4], [-27, 2, 1, 2.3], [-35.5, 0.4, 2, 0.7]],
  glass: 3,
  windows: [[26, -20, 3.28, 0.2, 0.5], [23.5, 12.5, 2.55, 3.3, 0.45]],
  wing: [[2.4, -1.9, 11.4, -5.4], [12, -0.9, 3.4, -6.2], [31.5, 1.7, -13, -17]],
  stab: [[0.8, 1.6, -26.6, -33.6], [11, 2.7, -33.4, -36.2]],
  fin: [[3, -20.5], [13.4, -31.4], [13.4, -36], [2.4, -33.8]],
  engines: [[11.8, -3.2, 6.6, 1.35, 5.4], [21, -2.1, -1.8, 1.35, 5.4]],
  wheels: [[2, -2.6, -5.2, 1.3], [5.4, -0.6, -5.2, 1.3], [0, 23.5, -5.2, 1]],
  paint: { tail: [212, 82, 120], cowl: [212, 82, 120], stripe: [212, 82, 120] },
  deep: 2.6,
  thick: 0.9,
};
/** The Beachcomber twin: two propellers, a low straight wing, and wheels that go up. */
function twin(joints) {
  const shape = model();
  const [NAVY, SAND] = [[40, 62, 104], [232, 206, 150]];
  shape.part("HULL_PART");
  shape.material("SOFT_PAINT");
  tube(shape, [[3.7, 0.06, -0.1], [3.4, 0.3, -0.08, 0.28], [2.3, 0.52, 0, 0.5], [1.5, 0.6, 0.05, 0.6], [0.7, 0.62, 0.22, 0.8], [-1.2, 0.6, 0.2, 0.78], [-2.2, 0.46, 0.18, 0.6], [-5.2, 0.1, 0.25, 0.2]], 10, (i, up) => (((i === 4 && up > 0.3) || (i === 5 && up > 0.25 && up < 0.8)) ? GLASS : up < -0.45 ? NAVY : up < 0.05 ? SAND : CREAM));
  for (const side of [-1, 1]) tube(shape, [[2.15, 0.12], [2.0, 0.33], [1, 0.4], [-0.9, 0.12, 0.1]], 8, (i) => (i === 1 ? NAVY : CREAM), [side * 1.75, -0.2]);
  shape.material("FLAT_PAINT");
  const [HINGE_, wing] = [-0.62, [[0.4, -0.42, 0.95, -0.62], [2.9, -0.26, 0.7, -0.62], [5.75, -0.02, 0.28, -0.62]]];
  for (const side of [-1, 1]) lifting(shape, wing, 0.2, side, CREAM, SAND);
  for (const side of [1, -1]) {
    const points = [[0.35, -3.1], [1.75, -4.5], [1.75, -5.05], [0.3, -4.95]];
    shape.face(...(side > 0 ? points : [...points].reverse()).map(([y, z]) => shape.corner([-0.05 * side, y, z], { color: CREAM, normal: [-side, 0, 0] })));
    lifting(shape, [[0, 0.3, -4.1, -4.95], [2.3, 0.34, -4.45, -4.95]], 0.09, side, CREAM, SAND);
  }
  joints.HULL_PART = [0, 0, 0, 0];
  for (const side of [-1, 1]) {
    const which = side < 0 ? "LEFT" : "RIGHT";
    const pair = (a, b) => (side > 0 ? [a, b] : [b, a]);
    const rise = (x) => -0.42 + (x - 0.4) * 0.068;
    for (const [name, near, far, long, end, color] of [["FLAP", 0.62, 2.85, 0.42, 0.42, CREAM], ["AILERON", 2.92, 5.6, 0.4, 0.24, CREAM]]) {
      joints[`${which}_${name}_PART`] = [side * near, rise(near), HINGE_, 0];
      shape.part(`${which}_${name}_PART`);
      const tip = [side * (far - near), rise(far) - rise(near)];
      blade(shape, pair([0, 0, 0], [...tip, 0]), pair([0, 0, -long], [...tip, -end]), 0.09, color, SAND);
    }
  }
  joints.ELEVATOR_PART = [0, 0.32, -4.95, 0];
  shape.part("ELEVATOR_PART");
  blade(shape, [[-2.25, 0, 0], [2.25, 0, 0]], [[-2.2, 0, -0.4], [2.2, 0, -0.4]], 0.07, NAVY);
  joints.RUDDER_PART = [0, 0, -5.05, 0];
  shape.part("RUDDER_PART");
  const rudder = [[1.75, 0], [1.75, -0.4], [0.2, -0.5], [0.2, 0.05]];
  for (const side of [1, -1]) shape.face(...(side > 0 ? rudder : [...rudder].reverse()).map(([y, z]) => shape.corner([-0.04 * side, y, z], { color: NAVY, normal: [-side, 0, 0] })));
  for (const [name, side] of [["PROPELLER_PART", -1], ["PROPELLER_2_PART", 1]]) {
    joints[name] = [side * 1.75, -0.2, 2.2, 0];
    shape.part(name);
    propeller(shape, NAVY, 0.98);
  }
  joints.WHEELS_PART = [0, 0, 0, 0];
  shape.part("WHEELS_PART");
  shape.material("FLAT_PAINT");
  for (const [x, z] of [[-1.6, -0.3], [1.6, -0.3], [0, 2.4]]) {
    box(shape, [x, z], [0.07, 0.85, 0.09], CREAM, CREAM, { base: -1.2 });
    box(shape, [x, z], [0.16, 0.45, 0.45], TIRE, TIRE, { base: -1.45 });
  }
  return shape;
}
write(plane(true, 12), "sessile");
// Where the parts of a plane hang, for planes.asm: three numbers for the joint, and how far its hinge is swept.
const PLANE_PARTS = ["HULL_PART", "LEFT_FLAP_PART", "RIGHT_FLAP_PART", "LEFT_AILERON_PART", "RIGHT_AILERON_PART", "ELEVATOR_PART", "RUDDER_PART", "PROPELLER_PART", "PROPELLER_2_PART", "WHEELS_PART"];
const hangs = [];
const fleet = (name, make) => {
  const joints = {};
  write(make(joints), name);
  const number = (value) => (Number.isInteger(+value.toFixed(3)) ? value.toFixed(1) : String(+value.toFixed(3)));
  hangs.push(`${name}_joints:`, ...PLANE_PARTS.map((part) => `        .float ${(joints[part] ?? [0, 0, 0, 0]).map(number).join(", ")}`));
};
fleet("beachcomber", twin);
fleet("learnt", (joints) => jet({ ...LEARNT_45, sides: 10 }, joints));
fleet("boring_737", (joints) => jet({ ...BORING_737, sides: 12 }, joints));
fleet("boring_747", (joints) => jet({ ...BORING_747, sides: 12 }, joints));
writeFileSync(`${HOME}/joints.asm`, ["; Where the parts of the planes hang. Written by scripts/draw-airlines.mjs. Do not edit by hand.", ...hangs, ""].join("\n"));
write(plane(false, 6), "parked");
write(jet({ ...BORING_737, sides: 8, up: 3.4 }), "airliner");
write(farJet({ ...BORING_737, up: 3.4 }), "airliner_far");
{
  // What the plane's shadow looks like from above.
  const shape = model();
  shape.material("SHADOW_PAINT");
  const quad = (points) => shape.face(...points.map(([x, z]) => shape.corner([x, 0, z], { normal: [0, 1, 0], color: [0, 0, 0] })));
  quad([[-0.5, 2], [0.5, 2], [0.12, -5.6], [-0.12, -5.6]]);
  quad([[0.5, 0.42], [5.5, 0.3], [5.5, -0.9], [0.45, -1.35]]);
  quad([[-5.5, 0.3], [-0.5, 0.42], [-0.45, -1.35], [-5.5, -0.9]]);
  quad([[0.2, -4.6], [1.7, -4.8], [1.7, -5.6], [0.12, -5.6]]);
  quad([[-1.7, -4.8], [-0.2, -4.6], [-0.12, -5.6], [-1.7, -5.6]]);
  write(shape, "shadow");
}
{
  // The ball of the artificial horizon, as a card behind the panel. A degree is 0.05 high.
  const shape = model();
  shape.material("SOFT_PAINT");
  const quad = (left, low, wide, top, z, color) => {
    const at = (x, y) => shape.corner([x, y, z], { color, normal: [0, 0, -1] });
    shape.face(at(left, top), at(left + wide, top), at(left + wide, low), at(left, low));
  };
  quad(-3, 0, 6, 6, 0, [74, 148, 214]);
  quad(-3, -6, 6, 0, 0, [140, 94, 54]);
  quad(-3, -0.03, 6, 0.03, -0.01, [255, 255, 255]);
  for (const degrees of [10, 20, 30, -10, -20, -30]) quad(degrees % 20 ? -0.35 : -0.5, degrees * 0.05 - 0.025, degrees % 20 ? 0.7 : 1, degrees * 0.05 + 0.025, -0.01, [255, 255, 255]);
  for (const degrees of [5, 15, -5, -15]) quad(-0.18, degrees * 0.05 - 0.02, 0.36, degrees * 0.05 + 0.02, -0.01, [230, 230, 230]);
  write(shape, "horizon");
}

// ---- The panel ----

const TINY = {
  0: "757557", 1: "262227", 2: "717447", 3: "717117", 4: "557111", 5: "747117", 6: "747557", 7: "711222", 8: "757557", 9: "757117",
  N: "577755", E: "747447", S: "747117", W: "555775", K: "556655", T: "722222", F: "747444", M: "577555", A: "757755", L: "444447", R: "757655", P: "757444", U: "555557", X: "552255", I: "722227", D: "655556", G: "745557", H: "557755", O: "755557", V: "555552", "-": "007000",
};
TINY[0] = "755557";
TINY[8] = "757577";
/** A picture that is drawn with 4 × 4 points for each pixel, so that small round things look round. */
class Sheet {
  constructor(width, height, fill) {
    Object.assign(this, { width, height });
    this.points = Array(width * height * 16).fill(fill);
  }
  /** Color every point inside, where `inside` gets its place in pixels. */
  draw([left, top, right_, bottom], color, inside = () => true) {
    for (let j = max(0, floor(top * 4)); j < min(this.height * 4, bottom * 4); j++) {
      for (let i = max(0, floor(left * 4)); i < min(this.width * 4, right_ * 4); i++) {
        const [x, y] = [(i + 0.5) / 4, (j + 0.5) / 4];
        if (inside(x, y)) this.points[j * this.width * 4 + i] = typeof color === "function" ? color(x, y) : color;
      }
    }
  }
  disc(x, y, radius, color, hole = 0) {
    this.draw([x - radius, y - radius, x + radius, y + radius], color, (a, b) => { const away = hypot(a - x, b - y); return away <= radius && away >= hole; });
  }
  /** A line from one distance to another from a middle, at an angle that is 0 at the top. */
  ray(x, y, degrees, from, to, wide, color) {
    const [a, b] = [sin((degrees * PI) / 180), -cos((degrees * PI) / 180)];
    this.draw([x - to, y - to, x + to, y + to], color, (u, v) => {
      const out = (u - x) * a + (v - y) * b;
      return out >= from && out <= to && abs((u - x) * b - (v - y) * a) <= wide / 2;
    });
  }
  text(text, x, y, color) {
    [...String(text)].forEach((letter, i) => {
      [...(TINY[letter] ?? "000000")].forEach((row, line) => {
        for (let k = 0; k < 3; k++) if (row & (4 >> k)) this.draw([x + i * 4 + k, y + line, x + i * 4 + k + 1, y + line + 1], color);
      });
    });
  }
  save(name) {
    paint(name, this.width, this.height, (x, y) => {
      const points = [];
      for (let j = 0; j < 4; j++) for (let i = 0; i < 4; i++) points.push(this.points[(y * 4 + j) * this.width * 4 + x * 4 + i]);
      const solid = points.filter(Boolean);
      return solid.length > 8 ? [0, 1, 2].map((c) => round(solid.reduce((sum, color) => sum + color[c], 0) / solid.length)) : undefined;
    });
  }
}
const [FACE, MARK, RIM] = [[22, 24, 28], [236, 236, 228], [58, 62, 70]];
const PANEL = { width: 320, height: 104 };
{
  const sheet = new Sheet(PANEL.width, PANEL.height);
  // The top of the panel is a soft curve, with a padded edge.
  const edge = (x) => 1 + 7 * abs(x / 160 - 1) ** 2.4;
  sheet.draw([0, 0, 320, 104], (x, y) => shade([92, 98, 104], 1 - y / 400 + 0.03 * random(floor(x), floor(y), 401)), (x, y) => y > edge(x));
  sheet.draw([0, 0, 320, 14], [34, 36, 40], (x, y) => y > edge(x) && y < edge(x) + 3);
  const dial = (x, y) => {
    sheet.disc(x, y, 24.5, RIM);
    sheet.disc(x, y, 23, FACE);
  };
  const numbers = (x, y, list, radius = 13.5) => {
    for (const [text, degrees] of list) sheet.text(text, round(x + sin((degrees * PI) / 180) * radius - (String(text).length * 4 - 1) / 2), round(y - cos((degrees * PI) / 180) * radius - 3), MARK);
  };
  const [ROW1, ROW2] = [28, 78];
  const [ONE, TWO, THREE, FOUR] = [28, 79, 130, 181];
  // Speed in knots: 2 degrees each. White for the flaps, green to fly, yellow for calm air, red for never.
  dial(ONE, ROW1);
  for (const [from, to, color, out, into] of [[48, 129, [70, 190, 80], 22.5, 20.5], [129, 163, [236, 200, 50], 22.5, 20.5], [40, 85, MARK, 20.2, 19]]) {
    for (let knots = from; knots < to; knots += 0.5) sheet.ray(ONE, ROW1, knots * 2, into, out, 1.2, color);
  }
  sheet.ray(ONE, ROW1, 326, 17, 22.5, 1.5, [230, 50, 40]);
  for (let knots = 40; knots <= 170; knots += 10) sheet.ray(ONE, ROW1, knots * 2, knots % 20 ? 20 : 18, 22, 0.8, MARK);
  numbers(ONE, ROW1, [[40, 80], [80, 160], [120, 240], [160, 320]]);
  // The horizon shows through a hole.
  sheet.disc(TWO, ROW1, 24.5, RIM);
  sheet.disc(TWO, ROW1, 21, undefined);
  for (const degrees of [-60, -30, 0, 30, 60]) sheet.ray(TWO, ROW1, degrees, 21, 24, 1.4, MARK);
  // Height: a turn is 1,000 feet for the long hand and 10,000 for the short one.
  dial(THREE, ROW1);
  for (let i = 0; i < 50; i++) sheet.ray(THREE, ROW1, i * 7.2, i % 5 ? 20.5 : 18.5, 22, 0.8, MARK);
  numbers(THREE, ROW1, Array.from({ length: 10 }, (_, i) => [i, i * 36]), 14.5);
  // How fast it turns: the wings of the little plane reach a mark for 3 degrees a second.
  dial(ONE, ROW2);
  for (const degrees of [-90, -110, 90, 110]) sheet.ray(ONE, ROW2, degrees, 17, 22, 1.6, MARK);
  sheet.text("L", ONE - 17, ROW2 + 11, MARK);
  sheet.text("R", ONE + 14, ROW2 + 11, MARK);
  sheet.draw([ONE - 10, ROW2 + 11, ONE + 10, ROW2 + 17], [196, 200, 180]);
  for (const x of [-3.2, 3.2]) sheet.draw([ONE + x - 0.4, ROW2 + 11, ONE + x + 0.4, ROW2 + 17], FACE);
  // The compass card turns, and is a sprite.
  dial(TWO, ROW2);
  // Climb in hundreds of feet a minute, up to 20 both ways. 0 is on the left.
  dial(THREE, ROW2);
  for (let i = -20; i <= 20; i += 1) sheet.ray(THREE, ROW2, 270 + i * 8.5, i % 5 ? 20.5 : 18, 22, 0.8, MARK);
  numbers(THREE, ROW2, [[0, 270], [10, 355], [20, 80], [10, 185]], 13.5);
  // Turns of the engine, in hundreds a minute.
  dial(FOUR, ROW2);
  for (let i = 5; i <= 30; i += 1) sheet.ray(FOUR, ROW2, (i - 17.5) * 10, i % 5 ? 20.5 : 18, 22, 0.8, i > 27 ? [230, 50, 40] : i >= 21 ? [70, 190, 80] : MARK);
  numbers(FOUR, ROW2, [[5, -125], [15, -25], [25, 75]], 13.5);
  sheet.text("RPM", FOUR - 5, ROW2 + 13, [150, 150, 150]);
  // A screen for text, whose letters stand on whole tiles, and levers below it.
  sheet.draw([164, 11, 316, 51], RIM);
  sheet.draw([166, 13, 314, 49], [14, 30, 26]);
  for (const [x, name] of [[222, "PWR"], [252, "FLAP"], [284, "TRIM"]]) {
    sheet.text(name, x, 54, MARK);
    sheet.draw([x + 1, 62, x + 13, 100], FACE);
    sheet.draw([x + 6, 64, x + 8, 98], RIM);
  }
  for (let i = 0; i < 4; i++) sheet.draw([266, 65 + i * 10, 270, 66 + i * 10], MARK);
  sheet.draw([298, 80.5, 302, 81.5], MARK);
  sheet.save("panel");
}
{
  // The panel of the jets has three screens instead of dials. What moves on them are signs and letters.
  const sheet = new Sheet(PANEL.width, PANEL.height);
  const edge = (x) => 1 + 7 * abs(x / 160 - 1) ** 2.4;
  sheet.draw([0, 0, 320, 104], (x, y) => shade([112, 104, 92], 1 - y / 400 + 0.03 * random(floor(x), floor(y), 402)), (x, y) => y > edge(x));
  sheet.draw([0, 0, 320, 14], [34, 36, 40], (x, y) => y > edge(x) && y < edge(x) + 3);
  const [GLASS_, LINE, DIM] = [[8, 10, 16], [120, 130, 150], [30, 36, 50]];
  const screen = (box) => {
    sheet.draw([box[0] - 2, box[1] - 2, box[2] + 2, box[3] + 2], RIM);
    sheet.draw(box, GLASS_);
  };
  const [ROW1, ROW2] = [28, 78];
  const [ONE, TWO, THREE, FOUR] = [28, 79, 130, 181];
  // The flight: speed on the left, the horizon in the middle, height on the right.
  screen([12, 5, 158, 101]);
  sheet.draw([TWO - 22, 6, TWO + 22, 50], undefined);
  for (const degrees of [-45, -30, 0, 30, 45]) sheet.ray(TWO, ROW1, degrees, 21, 24, 1.2, MARK);
  sheet.draw([24, 6, 51, 50], DIM);
  sheet.draw([107, 6, 154, 50], DIM);
  // The numbers now stand in boxes across the tapes, on whole tiles.
  for (const [left, right] of [[22, 50], [109, 154]]) {
    sheet.draw([left, 22, right, 34], LINE);
    sheet.draw([left + 1, 23, right - 1, 33], GLASS_);
  }
  sheet.text("KT", 14, 8, LINE);
  sheet.text("FT", 147, 8, LINE);
  // The way: the compass, and below it nothing else.
  sheet.disc(TWO, ROW2, 23, RIM);
  sheet.disc(TWO, ROW2, 22, FACE);
  sheet.text("FT-MIN", 118, 57, LINE);
  // The engines: how fast they turn, in percent.
  screen([163, 55, 210, 101]);
  for (let i = 0; i <= 110; i += 2) sheet.ray(FOUR, ROW2, i * 2 - 110, 18, i % 10 ? 20 : 21.5, 1.6, i > 101 ? [230, 50, 40] : i % 10 ? [70, 80, 100] : MARK);
  sheet.text("N1", 200, 58, LINE);
  // The screen for text and the levers are where they are in the small planes.
  sheet.draw([164, 11, 316, 51], RIM);
  sheet.draw([166, 13, 314, 49], [10, 22, 34]);
  for (const [x, name] of [[222, "PWR"], [252, "FLAP"], [284, "TRIM"]]) {
    sheet.text(name, x, 54, MARK);
    sheet.draw([x + 1, 62, x + 13, 100], FACE);
    sheet.draw([x + 6, 64, x + 8, 98], RIM);
  }
  for (let i = 0; i < 4; i++) sheet.draw([266, 65 + i * 10, 270, 66 + i * 10], MARK);
  sheet.draw([298, 80.5, 302, 81.5], MARK);
  sheet.save("glass_panel");
  // The marks that run behind the numbers. Each is 10 pixels from the next.
  for (const [name, side] of [["speed_tape", 0], ["height_tape", 1]]) {
    const tape = new Sheet(6, 54);
    for (let i = 0; i < 6; i++) tape.draw(side ? [0, i * 10 + 1, i % 2 ? 4 : 6, i * 10 + 2] : [i % 2 ? 2 : 0, i * 10 + 1, 6, i * 10 + 2], MARK);
    tape.save(name);
  }
  // Wheels that go up have three lamps, which are green once they are out, and yellow on the way.
  for (const [name, color] of [["wheels_up_lamps", [60, 64, 70]], ["wheels_way_lamps", [255, 190, 50]], ["wheels_out_lamps", [90, 240, 110]]]) {
    const lamps = new Sheet(16, 34);
    lamps.text("GEAR", 0, 0, MARK);
    lamps.draw([1, 9, 15, 33], FACE);
    for (const [x, y] of [[8, 14.5], [4.7, 24], [11.3, 24]]) lamps.disc(x, y, 2.6, color);
    lamps.save(name);
  }
}
{
  const card = new Sheet(43, 43);
  card.disc(21.5, 21.5, 21.4, FACE);
  for (let i = 0; i < 36; i++) card.ray(21.5, 21.5, i * 10, i % 3 ? 19 : 17, 21, 0.9, MARK);
  for (const [letter, x, y] of [["N", 20, 6], ["E", 34, 19], ["S", 20, 31], ["W", 6, 19]]) card.text(letter, x, y, letter === "N" ? [255, 120, 80] : MARK);
  card.save("compass_card");
  // Hands turn around the middle of their picture, so only one half of it shows something.
  const hand = (name, long, wide, color, tail = 4) => {
    const sheet = new Sheet(9, 43);
    sheet.draw([0, 21.5 - long, 9, 21.5 + tail], color, (x, y) => abs(x - 4.5) < (wide / 2) * min(1, (y - (21.5 - long)) / 5 + 0.25));
    sheet.disc(4.5, 21.5, 2.4, RIM);
    sheet.save(name);
  };
  hand("long_hand", 19, 2.2, MARK);
  hand("short_hand", 12, 4, MARK);
  const turner = new Sheet(43, 43);
  turner.draw([3, 20, 40, 21.8], MARK);
  turner.disc(21.5, 21, 3, MARK);
  turner.draw([20.8, 13, 22.2, 21], MARK);
  turner.save("turn_plane");
  const wings = new Sheet(43, 43);
  for (const [a, b] of [[7, 17], [26, 36]]) wings.draw([a, 20.5, b, 22.5], [255, 160, 40]);
  wings.draw([20.5, 20.5, 22.5, 22.5], [255, 160, 40]);
  wings.draw([18, 0, 25, 7], [255, 160, 40], (x, y) => abs(x - 21.5) < (y - 1) * 0.5 && y < 6);
  wings.save("fixed_wings");
  const nose = new Sheet(43, 43);
  nose.draw([18, 0, 25, 6], [255, 160, 40], (x, y) => abs(x - 21.5) < (5 - y) * 0.6);
  nose.draw([20.7, 14, 22.3, 29], [255, 160, 40]);
  nose.draw([14, 19, 29, 21], [255, 160, 40]);
  nose.draw([18, 27, 25, 28.5], [255, 160, 40]);
  nose.save("fixed_plane");
  const slip = new Sheet(5, 5);
  slip.disc(2.5, 2.5, 2.4, [20, 20, 22]);
  slip.save("slip_ball");
  const knob = new Sheet(12, 5);
  knob.draw([0, 0, 12, 5], [28, 28, 30]);
  knob.draw([1, 1, 11, 3], [214, 214, 206]);
  knob.save("knob");
  // For the map: the middle, and the airport there.
  const cross = new Sheet(9, 9);
  for (const [grow, color] of [[0, [20, 24, 40]], [1, [255, 255, 255]]]) for (const box of [[3, 0, 6, 9], [0, 3, 9, 6]]) cross.draw(box.map((at, i) => at + (i < 2 ? grow : -grow)), color, (x, y) => hypot(x - 4.5, y - 4.5) > 1.5);
  cross.save("map_cross");
  const ring = new Sheet(13, 13);
  ring.draw([0, 0, 13, 13], [20, 24, 40], (x, y) => abs(hypot(x - 6.5, y - 6.5) - 5) < 1.5);
  ring.draw([0, 0, 13, 13], [255, 150, 60], (x, y) => abs(hypot(x - 6.5, y - 6.5) - 5) < 0.75);
  ring.save("map_ring");
  // The way to the airport that was chosen there: a mark over it, and one that goes around the compass.
  const mark = new Sheet(13, 13);
  const point = (sheet, x, tip, high, half, color) => sheet.draw([x - half, tip - high, x + half, tip], color, (a, b) => abs(a - x) < (tip - b) * (half / high));
  point(mark, 6.5, 12.5, 11, 6.4, [12, 40, 28]);
  point(mark, 6.5, 10.6, 7.6, 4.4, [120, 255, 130]);
  mark.save("goal_mark");
  const way = new Sheet(43, 43);
  way.draw([16, 0, 27, 9], [12, 40, 28], (x, y) => abs(x - 21.5) < (y + 1) * 0.65);
  way.draw([17, 0, 26, 8], [120, 255, 130], (x, y) => abs(x - 21.5) < (y - 0.5) * 0.6);
  way.save("goal_way_mark");
  // What leads without a view: two bars to keep crossed, the arrow of a beam or a beacon, and the glide path.
  const [PINK, EDGE] = [[255, 110, 240], [70, 16, 66]];
  const across = new Sheet(3, 29);
  across.draw([0, 0, 3, 29], EDGE);
  across.draw([0.6, 0.6, 2.4, 28.4], PINK);
  across.save("bar_across");
  const along = new Sheet(29, 3);
  along.draw([0, 0, 29, 3], EDGE);
  along.draw([0.6, 0.6, 28.4, 2.4], PINK);
  along.save("bar_along");
  const arrow = new Sheet(43, 43);
  arrow.draw([20.6, 4, 22.4, 12], PINK);
  arrow.draw([18, 2, 25, 8], PINK, (x, y) => abs(x - 21.5) < (y - 1.6) * 0.6);
  arrow.draw([20.6, 31, 22.4, 40], PINK);
  for (const x of [-12, -6, 6, 12]) arrow.disc(21.5 + x, 21.5, 1, MARK);
  arrow.save("course_arrow");
  const middle = new Sheet(43, 43);
  middle.draw([20.5, 13, 22.5, 30], PINK);
  middle.save("course_middle");
  const glide = new Sheet(5, 5);
  glide.draw([0, 0, 5, 5], EDGE, (x, y) => abs(x - 2.5) + abs(y - 2.5) < 2.6);
  glide.draw([0, 0, 5, 5], PINK, (x, y) => abs(x - 2.5) + abs(y - 2.5) < 1.8);
  glide.save("glide_mark");
}
paint("shade", 8, 8, () => [10, 16, 24]);

// ---- The name of the game ----

{
  const LETTERS = {
    S: ["01111", "11000", "11000", "01110", "00011", "00011", "11110"], L: ["11000", "11000", "11000", "11000", "11000", "11000", "11111"],
    I: ["1111", "0110", "0110", "0110", "0110", "0110", "1111"], M: ["1100011", "1110111", "1111111", "1101011", "1100011", "1100011", "1100011"],
    E: ["11111", "11000", "11000", "11110", "11000", "11000", "11111"], A: ["01110", "11011", "11011", "11111", "11011", "11011", "11011"],
    R: ["11110", "11011", "11011", "11110", "11110", "11011", "11011"], N: ["110011", "111011", "111111", "110111", "110011", "110011", "110011"],
  };
  const [WIDE, HIGH] = [256, 80];
  const sheet = new Sheet(WIDE, HIGH);
  const word = (text, left, top, size, colors) => {
    const cells = [];
    let at = 0;
    for (const letter of text) {
      LETTERS[letter].forEach((row, y) => [...row].forEach((on, x) => on === "1" && cells.push([at + x, y])));
      at += LETTERS[letter][0].length + 1;
    }
    // Leaning forward, with an edge all around.
    const lay = (grow, color, dx = 0, dy = 0) => {
      for (const [x, y] of cells) {
        const lean = (6 - y) * size * 0.28;
        const [a, b] = [left + x * size + lean + dx, top + y * size + dy];
        sheet.draw([a - grow, b - grow, a + size + grow, b + size + grow], color);
      }
    };
    lay(3, [18, 44, 60], 1.5, 2);
    lay(2, [250, 250, 240]);
    lay(0, (_, y) => blend(colors[0], colors[1], (y - top) / (7 * size)));
  };
  word("SLIME", 50, 6, 4.6, [[176, 240, 120], [48, 150, 72]]);
  word("AIRLINES", 6, 47, 4, [[255, 236, 160], [240, 140, 50]]);
  sheet.save("logo");
}

// ---- The list of all of it ----

const lines = ["; The art of Slime Airlines. Written by scripts/draw-airlines.mjs. Do not edit by hand.", ""];
const direct = (name, levels) => lines.push(`        .asset ${name}, direct, file="art/${name}.png"${levels ? `, levels=${levels}` : ""}`);
for (const name of NAMES) direct(`land_${name}`, 7);
direct("strip", 6);
direct("runway_digits", 3);
direct("concrete", 6);
direct("trees", 4);
direct("office", 5);
direct("office_night", 5);
for (const name of ["suburb", "city", "downtown"]) direct(`${name}_night`, 7);
direct("clouds", 5);
direct("cloud_sheet", 7);
direct("cloud_broken", 7);
for (const name of ["sun", "moon", "rain_drop"]) direct(name);
for (const name of ["glow", "panel", "glass_panel", "speed_tape", "height_tape", "wheels_up_lamps", "wheels_way_lamps", "wheels_out_lamps", "compass_card", "long_hand", "short_hand", "turn_plane", "fixed_wings", "fixed_plane", "slip_ball", "knob", "shade", "logo", "map_cross", "map_ring", "goal_mark", "goal_way_mark", "bar_across", "bar_along", "course_arrow", "course_middle", "glide_mark"]) direct(name);
lines.push("");
const meshes = ["conifers", "round_trees", "palms", "houses", "blocks", "barn", "skyline", "noodle", "tower", "hangar", "terminal", "parked", "airliner", "airliner_far", "shadow", "horizon", "white_lamp", "red_lamp", "green_lamp", "sun_board", "moon_board", "cloud_0", "cloud_1", "cloud_2", "cloud_3", "stars", "sheet"];
for (const name of meshes) lines.push(`        .asset ${name}, mesh, file="art/${name}.obj"`);
for (const name of ["strip_mesh", "strip_end_mesh", "far_strip_mesh", "strip_marks", "strip_end_marks", "small_strip_marks", "small_end_marks", "apron_mesh", "taxiway_mesh", ...[..."0123456789lcr"].map((digit) => `digit_${digit}`)]) lines.push(`        .asset ${name}, mesh, file="art/${name}.obj"`);
for (const [name, radius] of [["sessile", 6.5], ["beachcomber", 7], ["learnt", 11], ["boring_737", 26], ["boring_747", 48]]) lines.push(`        .asset ${name}, mesh, file="art/${name}.obj", parts=1, radius=${radius}`);
lines.push("");
writeFileSync(`${HOME}/art.asm`, lines.join("\n"));
