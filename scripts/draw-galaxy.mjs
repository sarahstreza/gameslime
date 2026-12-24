// Draws the art for games/galaxy.asm. Usage: node scripts/draw-galaxy.mjs [folder]
//
// Writes PNG files to games/galaxy/art, and games/galaxy/art.asm, which declares them along with
// the palettes, maps and letter widths. A test checks that they match this script.
import { mkdirSync, writeFileSync } from "node:fs";
import { join } from "node:path";
import { fileURLToPath } from "node:url";
import { deflateSync } from "node:zlib";
import { BARS, HEIGHT, WIDTH, barPicture } from "./galaxy-bars.mjs";
import { GLYPHS } from "./galaxy-font.mjs";
import { chooseColors, fit } from "./galaxy-paint.mjs";
import { keepers, PEOPLE, portrait } from "./galaxy-people.mjs";

const folder = process.argv[2] ?? fileURLToPath(new URL("../games/galaxy", import.meta.url));
for (const part of ["bars", "people"]) mkdirSync(join(folder, "art", part), { recursive: true });

// ---- Palettes. Entry 0 of each is never drawn.

const rgb = (hex) => [1, 3, 5].map((at) => parseInt(hex.slice(at, at + 2), 16));

/** Palette entries 0-31: text, stars, gauges, shots and fire. The names are for this script. */
const SCENE = {
  space: "#04050c",
  white: "#f0f4e8", gray: "#7c8a94", lime: "#8cf060", red: "#ff6a50", // the four inks for text
  farStar: "#3c4660", star: "#8c98b8", nearStar: "#e8ecff",
  shield: "#50b0ff", armor: "#f0a838", fuel: "#c884ff", gauge: "#20283c", panel: "#0c1020",
  boltCore: "#f4ffe0", bolt: "#a0ff50", boltEdge: "#3ca030",
  cloud1: "#0a0a18", cloud2: "#10101f", cloud3: "#181828", cloud4: "#202034", // replaced in each system
  foeCore: "#fff0e0", foe: "#ff7840", foeEdge: "#a82820",
  fire1: "#ffffe8", fire2: "#ffe870", fire3: "#ffa030", fire4: "#e04820", fire5: "#7c2030", fire6: "#382038",
  goo1: "#d8ffa0", goo2: "#78d848", goo3: "#2c7838",
};
const sceneColors = Object.values(SCENE).map(rgb);
const sceneIndex = (name) => Object.keys(SCENE).indexOf(name);

/** Hull shadow, hull, hull light, trim shadow, trim, slime, slime light. */
const LIVERIES = {
  civil: "#4c5464 #8c96a4 #c4ccd4 #8c6420 #e0b040 #58b878 #b0f0b8",
  accord: "#7c6c50 #d0c090 #fff4cc #8c3030 #d85048 #e8a848 #ffe8a0",
  unset: "#184858 #2c8ca0 #70d8d8 #a04c10 #ff9830 #50c8f0 #c8f8ff",
  bloom: "#502858 #9048a0 #d890d8 #386820 #90d040 #f078b0 #ffd0e8",
  skimmer: "#3c2024 #883830 #c86848 #282830 #60606c #b0c030 #f0ff80",
  player: "#3c5068 #90b0c8 #f0f8ff #207048 #40d888 #80f050 #e0ffb8",
  flash: "#ffffff #ffffff #ffffff #ffffff #ffffff #ffffff #ffffff",
};
const liveryColors = Object.values(LIVERIES).flatMap((colors) => ["#000000", ...colors.split(" ")].map(rgb));

/** Stands in for colors that the game chooses: palette entries 1 to 15. */
const CODES = Array.from({ length: 16 }, (_, i) => [i * 17, (i * 53) % 256, 255 - i * 17]);

// ---- Pictures

class Picture {
  constructor(width, height) {
    Object.assign(this, { width, height, pixels: new Uint8Array(width * height) });
  }
  get(x, y) {
    return this.pixels[y * this.width + x];
  }
  set(x, y, index) {
    if (x >= 0 && y >= 0 && x < this.width && y < this.height) this.pixels[y * this.width + x] = index;
  }
  /** Copy a picture to a place in this one. */
  put(picture, left, top) {
    for (let y = 0; y < picture.height; y++)
      for (let x = 0; x < picture.width; x++) this.set(left + x, top + y, picture.get(x, y));
  }
}

/** Pictures of one size, side by side. */
function strip(pictures) {
  const [{ width, height }] = pictures;
  const all = new Picture(width * pictures.length, height);
  pictures.forEach((picture, i) => all.put(picture, i * width, 0));
  return all;
}

const CRC = Array.from({ length: 256 }, (_, n) => {
  for (let k = 0; k < 8; k++) n = n & 1 ? 0xedb88320 ^ (n >>> 1) : n >>> 1;
  return n >>> 0;
});

function writePng(name, picture, colors) {
  const chunk = (type, data) => {
    const body = Buffer.concat([Buffer.from(type), data]);
    const crc = ~body.reduce((sum, byte) => CRC[(sum ^ byte) & 255] ^ (sum >>> 8), ~0) >>> 0;
    const ends = [Buffer.alloc(4), Buffer.alloc(4)];
    ends[0].writeUInt32BE(data.length);
    ends[1].writeUInt32BE(crc);
    return Buffer.concat([ends[0], body, ends[1]]);
  };
  const header = Buffer.alloc(13);
  header.writeUInt32BE(picture.width, 0);
  header.writeUInt32BE(picture.height, 4);
  header.set([8, 6], 8); // 8 bits each of red, green, blue and alpha
  const rows = Buffer.alloc(picture.height * (1 + picture.width * 4));
  for (let y = 0, at = 0; y < picture.height; y++) {
    at++; // no filter
    for (let x = 0; x < picture.width; x++, at += 4) {
      const index = picture.get(x, y);
      if (index) rows.set([...colors[index], 255], at);
    }
  }
  const signature = Buffer.from([0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a]);
  const parts = [signature, chunk("IHDR", header), chunk("IDAT", deflateSync(rows)), chunk("IEND", Buffer.alloc(0))];
  writeFileSync(join(folder, "art", `${name}.png`), Buffer.concat(parts));
}

// ---- Shapes. A shape is a test of whether a point is inside it, with a palette entry.

/** Corners on the right half; the left half mirrors it. */
const mirrored = (index, ...corners) => ({ index, inside: (x, y) => inPolygon(corners, Math.abs(x), y) });
const oval = (index, cx, cy, rx, ry = rx) => ({
  index, inside: (x, y) => ((Math.abs(x) - cx) / rx) ** 2 + ((y - cy) / ry) ** 2 <= 1,
});

function inPolygon(corners, x, y) {
  let inside = false;
  for (let i = 0, j = corners.length - 1; i < corners.length; j = i++) {
    const [[xi, yi], [xj, yj]] = [corners[i], corners[j]];
    if (yi > y !== yj > y && x < ((xj - xi) * (y - yi)) / (yj - yi) + xi) inside = !inside;
  }
  return inside;
}

const SAMPLES = 8;

/** Draw shapes, later ones on top, turned clockwise by `turn` 32nds of a circle about the center. */
function render(shapes, size, turn = 0) {
  const picture = new Picture(size, size);
  const angle = (turn * Math.PI) / 16;
  const [sin, cos] = [Math.sin(angle), Math.cos(angle)];
  for (let py = 0; py < size; py++) {
    for (let px = 0; px < size; px++) {
      const votes = new Map();
      for (let s = 0; s < SAMPLES * SAMPLES; s++) {
        const x = px + ((s % SAMPLES) + 0.5) / SAMPLES - size / 2;
        const y = py + (Math.floor(s / SAMPLES) + 0.5) / SAMPLES - size / 2;
        const shape = shapes.findLast(({ inside }) => inside(x * cos + y * sin, y * cos - x * sin));
        const index = shape?.index ?? 0;
        votes.set(index, (votes.get(index) ?? 0) + 1);
      }
      if ((votes.get(0) ?? 0) > SAMPLES * SAMPLES * 0.55) continue;
      votes.delete(0);
      picture.set(px, py, [...votes].sort((a, b) => b[1] - a[1] || a[0] - b[0])[0][0]);
    }
  }
  return picture;
}

/** The 9 headings from up to right. The game mirrors them for the rest. */
const headings = (shapes, size) => strip(Array.from({ length: 9 }, (_, turn) => render(shapes, size, turn)));

// ---- Ships, with their noses up. Colors: 1-3 hull, 4-5 trim, 6-7 slime.

const SHIPS = {
  // A pod that is mostly windshield.
  droplet: [
    mirrored(4, [1.2, 3], [3.4, 2.6], [3.4, 6.2], [1.4, 6.2]),
    mirrored(5, [2.6, -0.5], [5.6, 4.4], [3, 4]),
    mirrored(1, [0, -6.4], [2.2, -4], [3.9, 0], [3.9, 2.8], [2.4, 5], [0, 5.4]),
    mirrored(2, [0, -5.6], [1.6, -3.6], [2.9, 0], [2.9, 2.4], [1.8, 4.2], [0, 4.4]),
    oval(6, 0, -1.4, 2.1, 2.9),
    oval(7, 0, -2.4, 1, 1.3),
  ],
  // A needle with swept wings.
  dart: [
    mirrored(4, [0, 3], [2, 3], [1.8, 7], [0, 7]),
    mirrored(1, [0.8, -1.5], [6.8, 4.6], [6.8, 6], [1.2, 4.6]),
    mirrored(5, [4.4, 2.2], [6.8, 4.6], [6.8, 6], [4.8, 5.4]),
    mirrored(2, [0, -7.6], [1.3, -4], [1.9, 1], [1.7, 5], [0, 5]),
    mirrored(3, [0, -7.6], [0.7, -4], [0.6, -3], [0, -3]),
    oval(6, 0, -0.6, 1.2, 2.2),
    oval(7, 0, -1.4, 0.6, 0.9),
  ],
  // A round belly full of cargo, pleated at the front.
  dumpling: [
    mirrored(4, [2.2, 4], [4.4, 3.4], [4.6, 7.2], [2.6, 7.2]),
    oval(1, 0, 0.6, 6.2, 6),
    oval(2, 0, 0.4, 5.1, 5),
    mirrored(1, [1.7, 1], [2.3, 0.8], [3.4, 4.6], [2.7, 5]),
    mirrored(5, [3.6, -1.6], [6, -0.4], [6, 1.6], [3.8, 0.6]),
    mirrored(3, [0, -7.2], [1.6, -5.4], [2.4, -3.4], [0, -2.6]),
    oval(6, 0, -3.4, 1.6, 1.5),
    oval(7, 0, -3.8, 0.8, 0.7),
    mirrored(3, [0, 0], [0.9, 0.4], [0.8, 4.4], [0, 4.4]),
  ],
  // A long spine with a tank on each side.
  ladle: [
    mirrored(4, [0.6, 5.4], [2.6, 5.4], [2.6, 7.6], [0.8, 7.6]),
    oval(1, 3.9, 1.4, 2.4, 4.6),
    oval(5, 3.9, 1.2, 1.4, 3.5),
    oval(3, 3.7, -0.4, 0.7, 1.2),
    mirrored(1, [0, -4], [1.9, -4], [1.9, 6.2], [0, 6.2]),
    mirrored(2, [0, -4], [1.1, -4], [1.1, 5.6], [0, 5.6]),
    oval(2, 0, -5, 2.7, 2.6),
    oval(6, 0, -5.4, 1.7, 1.6),
    oval(7, 0, -5.9, 0.8, 0.7),
  ],
  // A gunship with a broad flat edge forward.
  cleaver: [
    mirrored(4, [1.6, 4], [4, 4], [3.8, 7.4], [1.8, 7.4]),
    mirrored(1, [0, -4.6], [5, -3], [7.4, 0.4], [6.2, 4.4], [2, 5.8], [0, 5.8]),
    mirrored(2, [0, -3.8], [4.4, -2], [6, 0.6], [5, 3.2], [1.4, 4.6], [0, 4.6]),
    mirrored(5, [4.6, -5.6], [5.8, -5.6], [6.2, 1.6], [4.8, 1.6]),
    mirrored(3, [0, -6.4], [1.5, -4.2], [1.7, -2.4], [0, -2.4]),
    oval(6, 0, 0.2, 1.8, 2.3),
    oval(7, 0, -0.7, 0.9, 0.9),
  ],
};

/** A warship, drawn on 32x32 pixels. */
const TUREEN = [
  mirrored(4, [1, 10], [3.6, 10], [3.4, 15], [1.2, 15]),
  mirrored(4, [5.4, 8], [8, 8], [7.8, 13], [5.6, 13]),
  mirrored(1, [0, -13.6], [3.4, -10], [5, -4], [9.6, 0], [11, 6], [8.8, 10], [3, 12], [0, 12]),
  mirrored(2, [0, -12.4], [2.4, -9.4], [3.8, -3.4], [8.2, 0.8], [9.4, 5.6], [7.6, 8.6], [2.6, 10.4], [0, 10.4]),
  mirrored(3, [0, -12.4], [1.3, -9.4], [1.6, -4], [0, -4]),
  mirrored(5, [8.4, -5.6], [10, -5.6], [10.6, 3.6], [8.6, 3.6]),
  mirrored(1, [2.6, 0.6], [3.4, 0.6], [4.4, 8.6], [3.4, 9.2]),
  mirrored(5, [4.8, 3], [7.4, 4], [7, 6.2], [5.2, 6]),
  oval(1, 0, 1, 3, 4),
  oval(6, 0, 0.8, 2.3, 3.3),
  oval(7, 0, -0.6, 1.1, 1.2),
];

// ---- Shots and pointers, 8x8 at 9 headings, in the scene's colors

const scene = (name, ...rest) => ({ ...rest.pop(), index: sceneIndex(name) });
const boltShape = (core, body, edge) => [
  scene(edge, oval(0, 0, 0, 1.3, 3.9)), scene(body, oval(0, 0, -0.3, 1, 3.3)), scene(core, oval(0, 0, -0.9, 0.6, 1.9)),
];
const POINTED = [
  ["bolt", boltShape("boltCore", "bolt", "boltEdge")],
  ["foe_bolt", boltShape("foeCore", "foe", "foeEdge")],
  ["missile", [
    scene("red", mirrored(0, [0.6, 1.2], [2.4, 3.6], [0.6, 3.2])),
    scene("gray", mirrored(0, [0, -3.8], [1.2, -2.2], [1.2, 3], [0, 3])),
    scene("white", mirrored(0, [0, -3.8], [0.6, -2.4], [0.6, 2], [0, 2])),
  ]],
  ["pointer", [scene("white", mirrored(0, [0, -4], [2.7, 2.6], [0, 2.6]))]],
];

// ---- Effects

/** Numbers that look random but are the same every time. */
function randomizer(seed) {
  return () => {
    seed = (seed + 0x6d2b79f5) | 0;
    let t = Math.imul(seed ^ (seed >>> 15), 1 | seed);
    t = (t + Math.imul(t ^ (t >>> 7), 61 | t)) ^ t;
    return ((t ^ (t >>> 14)) >>> 0) / 4294967296;
  };
}

/** Smooth noise from 0 to 1 that repeats every `period` steps in x and y. */
function noise(seed, period = 256) {
  const random = randomizer(seed);
  const grid = Array.from({ length: 65536 }, random);
  const at = (x, y, z) => grid[((((x % period) + period) % period) * 73 + (((y % period) + period) % period) * 179 + z * 283) & 65535];
  const ease = (t) => t * t * (3 - 2 * t);
  const mix = (a, b, t) => a + (b - a) * t;
  return (x, y, z = 0) => {
    const [ix, iy, iz] = [x, y, z].map(Math.floor);
    const [fx, fy, fz] = [ease(x - ix), ease(y - iy), ease(z - iz)];
    const plane = (k) => mix(mix(at(ix, iy, k), at(ix + 1, iy, k), fx), mix(at(ix, iy + 1, k), at(ix + 1, iy + 1, k), fx), fy);
    return mix(plane(iz), plane(iz + 1), fz);
  };
}

/** A blast in 6 pictures: a flash that swells, breaks up and cools. */
function blast(frame) {
  const picture = new Picture(16, 16);
  const rough = noise(5);
  const heat = ["fire1", "fire2", "fire3", "fire4", "fire5", "fire6"].map(sceneIndex);
  const radius = [3.4, 5.6, 7, 7.6, 7.8, 7.8][frame];
  for (let y = 0; y < 16; y++) {
    for (let x = 0; x < 16; x++) {
      const distance = Math.hypot(x - 7.5, y - 7.5) / radius;
      const lump = rough(x * 0.45 + frame * 0.7, y * 0.45 + 9, frame * 0.4);
      if (distance + (lump - 0.5) * 0.9 > 1 || lump < frame * 0.105) continue;
      const cool = distance * 2.2 + frame * 0.75 + (lump - 0.5) * 2;
      picture.set(x, y, heat[Math.max(0, Math.min(5, Math.floor(cool)))]);
    }
  }
  return picture;
}

const picture = (key, rows) => {
  const result = new Picture(rows[0].length, rows.length);
  rows.forEach((row, y) => [...row].forEach((c, x) => c !== "." && result.set(x, y, sceneIndex(key[c]))));
  return result;
};
const fires = { 1: "fire1", 2: "fire2", 3: "fire3", 4: "fire4", 5: "fire5", 6: "fire6" };
const goos = { a: "goo1", b: "goo2", c: "goo3" };
/** 4x4 pictures, each kind in the order it ages. */
const SMALL = {
  puff: [["....", ".12.", ".21.", "...."], [".23.", "2333", "3334", ".34."], [".4..", "45.4", "4.55", ".55."], ["....", ".5.6", "6...", "..6."]]
    .map((rows) => picture(fires, rows)),
  goo: [[".bb.", "babb", "bbbc", ".cc."], [".bb.", "babc", ".cc.", "...."], ["....", ".bc.", ".cc.", "...."], ["....", "..c.", "....", "...."]]
    .map((rows) => picture(goos, rows)),
  spark: [[".1..", "121.", ".1..", "...."], ["....", ".2..", "....", "...."], ["....", ".3..", "....", "...."], ["....", ".4..", "....", "...."]]
    .map((rows) => picture(fires, rows)),
  // The dots and corners below are white, and the game offsets them to another ink.
  mark: [["w...", "....", "....", "...."], ["ww..", "ww..", "....", "...."], ["www.", "w...", "w...", "...."], [".w..", "w.w.", ".w..", "...."]]
    .map((rows) => picture({ w: "white" }, rows)),
};

/** The same picture, a quarter turn clockwise. */
function quarterTurn(from) {
  const turned = new Picture(from.height, from.width);
  for (let y = 0; y < from.height; y++) for (let x = 0; x < from.width; x++) turned.set(from.height - 1 - y, x, from.get(x, y));
  return turned;
}

/** A tumbling jar of goods, 8x8, for half a turn. The game turns the pictures over for the rest. */
const JARS = [
  ["..gggg..", "..gggg..", ".w....w.", "w.abba.w", "w.bbbb.w", "w.bbbc.w", "w.bccc.w", ".wwwwww."],
  ["....ggg.", "...w.ggg", "..w.a.gg", ".w.abb.g", "w.abbb.w", "w.bbbcw.", ".w.bcw..", "..www..."],
].map((rows) => picture({ g: "gray", w: "white", ...goos }, rows));
const JAR_PICTURES = [...JARS, ...JARS.map(quarterTurn)];

// ---- Planets and stations, 64x64, in 3 materials of 5 shades each: entries 1-5, 6-10 and 11-15

const BAYER = [0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5];
/** A material's entry for a brightness from 0 to 1, dithered between shades. */
const shade = (material, light, x, y) =>
  1 + material * 5 + Math.max(0, Math.min(4, Math.floor(light * 4.6 + (BAYER[(y & 3) * 4 + (x & 3)] / 16 - 0.5) * 0.8)));

/** A lit ball. `surface` gives the material and a change in height at a point on it. */
function ball(radius, surface) {
  const picture = new Picture(64, 64);
  for (let y = 0; y < 64; y++) {
    for (let x = 0; x < 64; x++) {
      const [nx, ny] = [(x - 31.5) / radius, (y - 31.5) / radius];
      const flat = nx * nx + ny * ny;
      if (flat > 1) continue;
      const nz = Math.sqrt(1 - flat);
      const { material, bump = 0 } = surface(nx, ny, nz);
      const light = Math.max(0, nx * -0.52 + ny * -0.52 + nz * 0.68);
      picture.set(x, y, shade(material, light * 0.95 + 0.06 + bump, x, y));
    }
  }
  return picture;
}

const layered = (seed) => {
  const rough = noise(seed);
  return (x, y, z, scale) =>
    rough(x * scale + 40, y * scale + 40, z * scale + 40) * 0.55 +
    rough(x * scale * 2 + 80, y * scale * 2 + 80, z * scale * 2 + 80) * 0.3 +
    rough(x * scale * 4 + 20, y * scale * 4 + 20, z * scale * 4 + 20) * 0.15;
};

const PLANETS = {
  /** Land and sea, with caps of the third material. */
  land: (seed, radius, sea = 0.5, scale = 2) => {
    const rough = layered(seed);
    return ball(radius, (x, y, z) => {
      const height = rough(x, y, z, scale);
      if (Math.abs(y) + (height - 0.5) * 0.7 > 0.84) return { material: 2 };
      return height > sea ? { material: 1, bump: (height - sea) * 0.7 - 0.05 } : { material: 0, bump: (height - 0.5) * 0.3 };
    });
  },
  /** Bands of cloud. */
  bands: (seed, radius, count = 7) => {
    const rough = layered(seed);
    return ball(radius, (x, y, z) => {
      const wave = Math.sin((y * 0.95 - x * 0.18 + (rough(x, y, z, 2.4) - 0.5) * 0.5) * count);
      return { material: wave > 0.35 ? 1 : wave < -0.72 ? 2 : 0, bump: (rough(x, y * 3, z, 4) - 0.5) * 0.25 };
    });
  },
  /** Bare rock with craters. */
  craters: (seed, radius, count = 26) => {
    const [rough, random] = [layered(seed), randomizer(seed)];
    const holes = Array.from({ length: count }, () => [random() * 2 - 1, random() * 2 - 1, 0.06 + random() ** 2 * 0.24]);
    return ball(radius, (x, y, z) => {
      const height = rough(x, y, z, 2.6);
      for (const [cx, cy, size] of holes) {
        const away = Math.hypot(x - cx, y - cy) / size;
        if (away < 0.8) return { material: 1, bump: ((x - cx + y - cy) / size) * 0.16 - 0.1 };
        if (away < 1) return { material: 0, bump: 0.16 };
      }
      return { material: height > 0.62 ? 2 : 0, bump: (height - 0.5) * 0.5 };
    });
  },
  /** A living thing: veins across a wet surface. */
  living: (seed, radius) => {
    const rough = layered(seed);
    return ball(radius, (x, y, z) => {
      const vein = Math.abs(rough(x, y, z, 2.2) - 0.5);
      const shine = Math.hypot(x + 0.42, y + 0.45) < 0.17 ? 0.3 : 0;
      if (vein < 0.03) return { material: 1, bump: 0.1 };
      return { material: rough(x, y, z, 5) > 0.63 ? 2 : 0, bump: (vein - 0.1) * 0.9 + shine };
    });
  },
};

/** Shade a shape with a light from the upper left, as if it were a low relief. */
function relief(shapes) {
  const picture = new Picture(64, 64);
  for (let y = 0; y < 64; y++) {
    for (let x = 0; x < 64; x++) {
      const [cx, cy] = [x - 31.5, y - 31.5];
      const { index } = shapes.findLast(({ inside }) => inside(cx, cy)) ?? {};
      if (index === undefined) continue;
      const top = (dx, dy) => shapes.findLast(({ inside }) => inside(cx + dx, cy + dy))?.index;
      const edge = (top(-1, -1) !== index ? 0.34 : 0) - (top(1, 1) !== index ? 0.3 : 0);
      picture.set(x, y, shade(index, 0.56 + edge - (cx + cy) * 0.006, x, y));
    }
  }
  return picture;
}
const ring = (index, outer, inner, cx = 0, cy = 0) => ({
  index, inside: (x, y) => {
    const away = Math.hypot(x - cx, y - cy);
    return away <= outer && away >= inner;
  },
});
const box = (index, left, top, right, bottom) => ({ index, inside: (x, y) => x >= left && x < right && y >= top && y < bottom });
const bar = (index, angle, from, to, half) => ({
  index, inside: (x, y) => {
    const [along, across] = [x * Math.cos(angle) + y * Math.sin(angle), y * Math.cos(angle) - x * Math.sin(angle)];
    return along >= from && along <= to && Math.abs(across) <= half;
  },
});
const around = (count, make) => Array.from({ length: count }, (_, i) => make((i / count) * Math.PI * 2));

const STATIONS = {
  wheel: relief([
    ...around(6, (angle) => bar(0, angle, 4, 24, 1.6)), ring(0, 26, 20), ring(1, 24.2, 21.8),
    ...around(6, (angle) => bar(2, angle, 20.5, 28.5, 3)), ring(0, 9, 0), ring(2, 5, 0),
  ]),
  mold: relief([
    ...around(8, (angle) => ring(0, 8.5, 0, Math.cos(angle) * 18, Math.sin(angle) * 18)), ring(0, 19, 0),
    ...around(8, (angle) => ring(1, 5.5, 0, Math.cos(angle) * 17, Math.sin(angle) * 17)), ring(1, 14, 0), ring(0, 10, 0), ring(2, 7, 0),
  ]),
  dock: relief([
    box(0, -28, -3, 28, 3), ...[-22, -8, 8, 22].flatMap((x) => [box(1, x - 4, -20, x + 4, -5), box(1, x - 4, 5, x + 4, 20)]),
    ...[-22, -8, 8, 22].flatMap((x) => [box(2, x - 3, -20, x + 3, -16), box(2, x - 3, 16, x + 3, 20)]), ring(0, 8, 0), ring(2, 4, 0),
  ]),
  dish: relief([ring(0, 27, 0), ring(1, 24.5, 0), ...[[-10, -8, 7], [9, -11, 5], [11, 8, 8], [-7, 11, 6], [1, 0, 4]].flatMap(([x, y, r]) => [ring(2, r, 0, x, y), ring(1, r * 0.45, 0, x, y)])]),
  web: relief([
    ...around(5, (angle) => bar(0, angle, 0, 27, 1.2)), ring(0, 18, 16.6), ring(0, 27, 25.8),
    ...around(5, (angle) => ring(1, 5, 0, Math.cos(angle) * 26, Math.sin(angle) * 26)), ...around(5, (angle) => ring(2, 2.4, 0, Math.cos(angle) * 26, Math.sin(angle) * 26)),
    ring(1, 9, 0), ring(2, 5, 0),
  ]),
  scrap: relief([
    bar(0, 0.4, -26, 24, 4), bar(1, 2.1, -22, 20, 5), bar(0, 1.3, -18, 25, 3), box(1, -17, -8, -4, 6), box(2, -14, -5, -8, 1),
    box(0, 3, -14, 16, -3), box(2, 6, -11, 10, -7), ring(1, 8, 0, 8, 10), ring(2, 4, 0, 8, 10),
  ]),
};

/**
 * Every place to land, in the order of the table `places` in atlas.asm: its picture, then a dark and a
 * light color for each material.
 */
const PLACES = [
  ["Pectin", PLANETS.land(11, 27, 0.5), "#1c4470 #78c8f0", "#285028 #a8d868", "#8090a0 #ffffff"],
  ["Curd Station", STATIONS.wheel, "#30384c #b8c4d0", "#5c4820 #f0c860", "#184838 #80f0a0"],
  ["Brine", PLANETS.land(23, 29, 0.6, 2.6), "#083850 #40c8c0", "#605830 #f0e0a0", "#406070 #e0ffff"],
  ["Salt Exchange", STATIONS.dock, "#404048 #d8d8d0", "#583c28 #d89858", "#604010 #ffe060"],
  ["Weep", PLANETS.living(31, 24), "#283860 #90b0e8", "#102040 #4070b0", "#506080 #d8e8ff"],
  ["Whey Point", STATIONS.web, "#383c40 #b0b8b0", "#304848 #90c8c0", "#504818 #f0e890"],
  ["Terrine", PLANETS.bands(42, 30, 8), "#704820 #f0c880", "#803830 #f09070", "#906830 #fff0c0"],
  ["The Mold", STATIONS.mold, "#685838 #fff0c0", "#703028 #e87860", "#806020 #ffe870"],
  ["Isinglass", PLANETS.craters(53, 25, 18), "#506888 #f0f8ff", "#385070 #a8d0f0", "#7088a0 #ffffff"],
  ["Blancmange", PLANETS.bands(64, 28, 5), "#806870 #fff0e8", "#905868 #ffc8d0", "#887078 #ffffff"],
  ["Skin Yard", STATIONS.dock, "#605038 #f0e0b0", "#703830 #e08068", "#405060 #b0d8f0"],
  ["Set Point", STATIONS.mold, "#484c50 #c8d0c8", "#604820 #e0b060", "#702020 #ff7060"],
  ["Meniscus", PLANETS.land(77, 30, 0.68, 2), "#0c3868 #58b8f8", "#205858 #70e0c0", "#305880 #c0f0ff"],
  ["Surface Tension", STATIONS.web, "#184050 #70d0d8", "#803c10 #ffa040", "#205870 #c0ffff"],
  ["Slack", PLANETS.craters(81, 23, 30), "#483828 #c8a070", "#302420 #907050", "#584030 #e8c898"],
  ["Runnel", PLANETS.bands(95, 26, 12), "#184840 #60d0a0", "#0c3038 #389898", "#306850 #c0ffc8"],
  ["Loose Ends", STATIONS.scrap, "#283c48 #88b8c0", "#703810 #f09040", "#205040 #70f0b0"],
  ["Undertow", PLANETS.land(103, 28, 0.56, 3), "#101c48 #4868c8", "#381c50 #9860c0", "#404878 #b8c0ff"],
  ["Agar", PLANETS.living(112, 30), "#502048 #e880c0", "#304810 #a0e050", "#682858 #ffb8e0"],
  ["The Dish", STATIONS.dish, "#584868 #e0d0f0", "#603850 #f0b8d0", "#284818 #90d850"],
  ["Mycel", PLANETS.living(127, 26), "#384818 #b0c860", "#602848 #e070a8", "#485820 #e8f0a0"],
  ["Petrichor", PLANETS.land(134, 27, 0.44, 2.4), "#303858 #98a8d0", "#382838 #a87898", "#304828 #a0d080"],
  ["The Dregs", STATIONS.scrap, "#302424 #a07860", "#402018 #b85838", "#404010 #d0d840"],
  ["Scumline", PLANETS.craters(148, 24, 34), "#303420 #98a058", "#1c2018 #586038", "#404828 #c8d078"],
];

/** A material's 5 shades: from its dark color, a little darker still, to its light one. */
function ramp(colors) {
  const [dark, light] = colors.split(" ").map(rgb);
  return [-0.25, 0.1, 0.42, 0.72, 1].map((t) => dark.map((from, i) => Math.round(Math.max(0, t < 0 ? from * (1 + t * 2) : from + (light[i] - from) * t))));
}

// ---- The sky

const STAR_TILES = [[], ["farStar"], ["farStar"], ["star"], ["star"], ["nearStar"], ["nearStar", "star"]].map(([main, arms], i) => {
  const tile = new Picture(8, 8);
  const [x, y] = [[0, 0], [2, 5], [6, 1], [5, 6], [1, 2], [4, 3], [3, 4]][i];
  if (main) tile.set(x, y, sceneIndex(main));
  if (arms) for (const [dx, dy] of [[0, 1], [1, 0], [0, -1], [-1, 0]]) tile.set(x + dx, y + dy, sceneIndex("farStar"));
  return tile;
});

/** A 32x32 map with stars in some cells, chosen from the given tiles and flipped at random. */
function starMap(seed, chance, tiles) {
  const random = randomizer(seed);
  return Array.from({ length: 1024 }, () => {
    if (random() > chance) return 0;
    return tiles[Math.floor(random() * tiles.length)] + 0x400 * Math.floor(random() * 4);
  });
}

/** Clouds that repeat every 256 pixels, as tiles and a map of them. Mirroring one quarter saves tiles. */
function clouds(firstTile) {
  const [broad, fine] = [noise(9), noise(10)];
  const tiles = [];
  const quarter = Array.from({ length: 256 }, (_, cell) => {
    const [left, top] = [(cell % 16) * 8, Math.floor(cell / 16) * 8];
    const tile = new Picture(8, 8);
    for (let y = 0; y < 8; y++) {
      for (let x = 0; x < 8; x++) {
        const thick = broad((left + x) / 42, (top + y) / 42) * 0.68 + fine((left + x) / 14, (top + y) / 14) * 0.32;
        const level = (thick - 0.6) * 15 + (BAYER[(y & 3) * 4 + (x & 3)] / 16 - 0.5) * 0.9;
        if (level > 0) tile.set(x, y, sceneIndex("cloud1") + Math.min(3, Math.floor(level)));
      }
    }
    return tile.pixels.some(Boolean) ? firstTile + tiles.push(tile) - 1 : 0;
  });
  const map = Array.from({ length: 1024 }, (_, cell) => {
    const [column, row] = [cell % 32, Math.floor(cell / 32)];
    const tile = quarter[Math.min(row, 31 - row) * 16 + Math.min(column, 31 - column)];
    return tile && tile + (column > 15 ? 0x400 : 0) + (row > 15 ? 0x800 : 0);
  });
  return { tiles, map };
}

// ---- The title: letters blown up, then softened until they run together like slime

function logo() {
  const SCALE = 4;
  const all = new Picture(128, 64);
  const field = new Float32Array(128 * 64);
  const word = (text, left, top, scale) => {
    for (const c of text) {
      const rows = GLYPHS[c.charCodeAt(0)];
      rows.forEach((row, gy) => [...row].forEach((dot, gx) => {
        if (dot !== "#") return;
        for (let y = 0; y < scale; y++) for (let x = 0; x < scale; x++) field[(top + gy * scale + y) * 128 + left + gx * scale + x] = 1;
      }));
      left += (rows[0].length + 1) * scale;
    }
  };
  const width = (text, scale) => [...text].reduce((sum, c) => sum + (GLYPHS[c.charCodeAt(0)][0].length + 1) * scale, -scale);
  const centered = (text, top, scale) => word(text, Math.floor((128 - width(text, scale)) / 2), top, scale);
  centered("GALAXY", 2, SCALE);
  centered("SLIME", 34, SCALE);
  // Drips below some letters.
  for (const [x, y, length] of [[21, 25, 5], [48, 25, 4], [98, 25, 6], [30, 57, 5], [66, 57, 4], [94, 57, 6]])
    for (let i = 0; i < length; i++) for (let w = 0; w < (i < length - 2 ? 2 : 3); w++) field[(y + i) * 128 + x + w] = 1;
  const soft = (x, y) => {
    let [sum, weight] = [0, 0];
    for (let dy = -2; dy <= 2; dy++)
      for (let dx = -2; dx <= 2; dx++) {
        const w = Math.exp(-(dx * dx + dy * dy) / 2.6);
        weight += w;
        sum += w * (x + dx < 0 || x + dx > 127 || y + dy < 0 || y + dy > 63 ? 0 : field[(y + dy) * 128 + x + dx]);
      }
    return sum / weight;
  };
  const [dark, body, light, white] = ["goo3", "goo2", "goo1", "white"].map(sceneIndex);
  const thick = (x, y) => soft(x, y) > 0.46;
  for (let y = 0; y < 64; y++) {
    for (let x = 0; x < 128; x++) {
      if (thick(x, y)) {
        const [above, below] = [!thick(x, y - 1) || !thick(x - 1, y), !thick(x, y + 1) || !thick(x + 1, y)];
        all.set(x, y, above && !below ? light : below ? dark : !thick(x - 2, y - 2) && !thick(x, y - 2) ? white : body);
      }
    }
  }
  // A small "of", in the gap.
  [..."of"].reduce((left, c) => {
    const rows = GLYPHS[c.charCodeAt(0)];
    rows.forEach((row, y) => [...row].forEach((dot, x) => dot === "#" && all.set(left + x, 27 + y, white)));
    return left + rows[0].length + 1;
  }, 60);
  return all;
}

// ---- Write everything

const palette = (name, colors, type = "palette") => [`        .asset ${name}, ${type}`, ...colors.map((color) => `        .byte ${color.join(", ")}, 0`), "        .endasset", ""];
const words = (name, map) => [
  `        .asset ${name}, tilemap, width=32, height=32`,
  ...Array.from({ length: 32 }, (_, row) => `        .word ${map.slice(row * 32, row * 32 + 32).join(", ")}`), "        .endasset", "",
];

writePng("ships", strip(Object.values(SHIPS).map((shapes) => headings(shapes, 16))), liveryColors);
writePng("tureen", headings(TUREEN, 32), liveryColors);
writePng("pointed", strip(POINTED.map(([, shapes]) => headings(shapes, 8))), sceneColors);
writePng("blast", strip(Array.from({ length: 6 }, (_, frame) => blast(frame))), sceneColors);
writePng("small", strip(Object.values(SMALL).flat()), sceneColors);
writePng("jar", strip(JAR_PICTURES), sceneColors);
writePng("logo", logo(), sceneColors);

const places = new Picture(64, 64 * PLACES.length);
PLACES.forEach(([, picture], i) => places.put(picture, 0, i * 64));
writePng("places", places, CODES);

/** Write a painted picture, whose pixels are colors already fitted to `colors`. */
function writePainted(name, pixels, width, colors, grain) {
  const picture = new Picture(width, pixels.length / width);
  fit(pixels, width, colors, grain).forEach((index, at) => index && picture.set(at % width, Math.floor(at / width), index));
  writePng(name, picture, [[0, 0, 0], ...colors]);
}
const bars = Object.keys(BARS).map((name) => {
  const pixels = barPicture(name);
  const colors = chooseColors(pixels, 63);
  writePainted(`bars/${name}`, pixels, WIDTH, colors, 6);
  return [name, colors];
});
const people = Object.keys(PEOPLE).map((name) => {
  const pixels = portrait(name, 64);
  const colors = chooseColors(pixels, 15);
  writePainted(`people/${name}`, pixels, 64, colors, 8);
  writePainted(`people/${name}_seated`, portrait(name, 32), 32, colors, 0);
  return [name, colors];
});

const FIRST_CLOUD = STAR_TILES.length;
const { tiles: cloudTiles, map: cloudMap } = clouds(FIRST_CLOUD);
writePng("sky", strip([...STAR_TILES, ...cloudTiles]), sceneColors);

const FIRST_GLYPH = 32;
const glyphs = GLYPHS.slice(FIRST_GLYPH).map((rows) => {
  const tile = new Picture(8, 8);
  rows.forEach((row, y) => [...row].forEach((c, x) => c === "#" && tile.set(x, y, 1)));
  return tile;
});
writePng("font", strip(glyphs), sceneColors);

const lines = [
  "; Written by scripts/draw-galaxy.mjs. Do not edit by hand.", "",
  "; ---- Palettes", "",
  ...palette("scene_colors", sceneColors),
  "; 8 for each faction, then white for a ship that has just been hit.",
  ...palette("livery_colors", liveryColors),
  "; 16 for each place. Too many for one palette, so this is plain data.",
  ...palette("place_colors", PLACES.flatMap(([, , ...materials]) => [[0, 0, 0], ...materials.flatMap(ramp)]), "data"),
  "; What stands for entries 0-15 in places.png.",
  ...palette("code_colors", CODES),
  ...palette("white_ink", [sceneColors[1]]),
  "; ---- Pictures", "",
  '        .asset ship_images, sprites, size=16, file="art/ships.png", palette=livery_colors',
  '        .asset tureen_images, sprites, size=32, file="art/tureen.png", palette=livery_colors',
  '        .asset pointed_images, sprites, size=8, file="art/pointed.png", palette=scene_colors',
  '        .asset blast_images, sprites, size=16, file="art/blast.png", palette=scene_colors',
  '        .asset small_images, sprites, size=4, file="art/small.png", palette=scene_colors',
  '        .asset jar_images, sprites, size=8, file="art/jar.png", palette=scene_colors',
  '        .asset place_images, sprites, size=32, file="art/places.png", palette=code_colors',
  '        .asset logo_images, sprites, size=32, file="art/logo.png", palette=scene_colors',
  '        .asset sky_tiles, tiles, file="art/sky.png", palette=scene_colors', "",
  "; ---- Bars: colors and picture for each place, in the order of `places` in atlas.asm", "",
  ...bars.flatMap(([name, colors]) => [
    ...palette(`bar_${name}_colors`, [[0, 0, 0], ...colors]).slice(0, -1),
    `        .asset bar_${name}, tiles, file="art/bars/${name}.png", palette=bar_${name}_colors`,
  ]), "",
  "; ---- People: colors, face and seated for each, in the order of the numbers below", "",
  ...people.flatMap(([name, colors], i) => [
    `FACE_${name.toUpperCase()} = ${i}`,
    ...palette(`${name}_colors`, [[0, 0, 0], ...colors]).slice(0, -1),
    ...["", "_seated"].map((pose) => `        .asset ${name}${pose || "_face"}, sprites, size=32, file="art/people/${name}${pose}.png", palette=${name}_colors`),
  ]), "",
  "; The same letters in palette entries 1 to 4, in this order.",
  ...["white", "gray", "lime", "red"].map((ink, i) => `        .asset font_${ink}, tiles, file="art/font.png", palette=white_ink, base=${i + 1}`), "",
  "; ---- Maps", "",
  ...words("cloud_map", cloudMap),
  ...words("far_map", starMap(3, 0.13, [1, 2, 3, 4])),
  ...words("near_map", starMap(4, 0.035, [3, 4, 5, 6])),
  "; The picture of a bar in the top left corner, from tile 512 on.",
  ...words("bar_map", Array.from({ length: 1024 }, (_, i) => (i % 32 < WIDTH / 8 && i < (HEIGHT / 8) * 32 ? 512 + (i % 32) + (i >> 5) * (WIDTH / 8) : 0))),
  "; ---- Where the keeper of each bar stands: the middle, then the top", "",
  "bar_keepers:",
  ...keepers.map((at, i) => `        .byte ${at.join(", ")} ; ${PLACES[i][0]}`), "",
  "; ---- Pixels from the start of each letter to the next", "",
  `FIRST_GLYPH  = ${FIRST_GLYPH}`,
  "glyph_widths:",
  ...Array.from({ length: Math.ceil(glyphs.length / 16) }, (_, row) =>
    `        .byte ${GLYPHS.slice(FIRST_GLYPH + row * 16, FIRST_GLYPH + row * 16 + 16).map((rows) => rows[0].length + 1).join(", ")}`), "",
];
writeFileSync(join(folder, "art.asm"), lines.join("\n"));
console.log(`${STAR_TILES.length + cloudTiles.length} sky tiles, ${glyphs.length} letters, ${PLACES.length} places, ${people.length} people`);
