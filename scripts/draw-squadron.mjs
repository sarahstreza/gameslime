// Draws the art for games/2/squadron.asm. Usage: node scripts/draw-squadron.mjs [folder]
//
// Writes PNG files to games/2/squadron/art, and games/2/squadron/art.asm, which declares them along
// with their palettes. A test checks that they match this script.
import { mkdirSync, writeFileSync } from "node:fs";
import { join } from "node:path";
import { fileURLToPath } from "node:url";
import { Canvas, box, both, chooseColors, clamp, fit, line, mix, oval, poly, randomizer, rgb, round, sag, smooth, without } from "./galaxy-paint.mjs";
import { encodePng } from "./png.mjs";

const folder = process.argv[2] ?? fileURLToPath(new URL("../games/2/squadron", import.meta.url));
mkdirSync(join(folder, "art"), { recursive: true });

const FINE = 5;
const DARK = "#1c1230";
const WHITE = "#fffdf4";
const hex = (color) => (typeof color === "string" ? rgb(color) : color);

// ---- Paints: functions from a point to a color

/** A ball lit from the top left, with this middle and these radii. */
const ball = (dark, base, light, cx, cy, rx, ry = rx) => {
  const [low, mid, high] = [dark, base, light].map(hex);
  return (x, y) => {
    const [nx, ny] = [(x - cx) / rx, (y - cy) / ry];
    const lit = 0.62 * Math.sqrt(Math.max(0, 1 - nx * nx - ny * ny)) - nx * 0.42 - ny * 0.66;
    return lit < 0.42 ? mix(low, mid, clamp((lit + 0.25) / 0.67)) : mix(mid, high, clamp((lit - 0.42) / 0.55) ** 1.4);
  };
};
/** From one color at the top to another at the bottom. */
const down = (top, bottom, from, to) => (x, y) => mix(hex(top), hex(bottom), clamp((y - from) / (to - from)));
/** A post or pipe that stands up, lit from the left. */
const post = (dark, base, light, cx, half) => (x) => {
  const at = clamp((x - cx) / half, -1, 1);
  return at < -0.4 ? mix(hex(base), hex(light), clamp(1 - Math.abs(at + 0.6) / 0.4)) : mix(hex(base), hex(dark), clamp((at + 0.4) / 1.4) ** 1.2);
};

/** Two angry eyes that look to the left. */
const glare = (c, x, y, gap, size, white = WHITE, pupil = DARK) => {
  for (const side of [-1, 1]) {
    const cx = x + (side * gap) / 2;
    const eye = both(oval(cx, y, size, size * 1.1), { bounds: [cx - size, y - size * 1.2, cx + size, y + size * 1.2], inside: (px, py) => py > y - size * 0.55 - (px - x) * side * 0.35 + (side * (cx - x)) * 0.35 });
    c.fill(eye, white).fill(both(eye, oval(cx - size * 0.35, y + size * 0.15, size * 0.5)), pupil);
    c.fill(line(size * 0.45, [cx - side * size * 1.1, y - size * 0.2], [cx + side * size * 1.2, y - size * 1.05]), DARK);
  }
};

// ---- Pictures of things that move. Each is drawn on a canvas and gets a dark outline.

/** Images of one size, side by side: `draw` gets a canvas and the number of the image. */
function actor(width, height, draw, { count = 1, outline = DARK } = {}) {
  const images = Array.from({ length: count }, (_, i) => {
    const canvas = new Canvas(width, height, FINE);
    draw(canvas, i);
    const pixels = canvas.pixels();
    if (!outline) return pixels;
    const solid = (x, y) => x >= 0 && y >= 0 && x < width && y < height && pixels[y * width + x];
    return pixels.map((color, at) => {
      const [x, y] = [at % width, Math.floor(at / width)];
      return color ?? (solid(x - 1, y) || solid(x + 1, y) || solid(x, y - 1) || solid(x, y + 1) ? rgb(outline) : null);
    });
  });
  return { width, height, count, images };
}

const ship = (c) => {
  // The far wing and the fin.
  c.fill(poly([14, 9], [6, 1], [17, 1], [28, 9]), down("#ff9a4c", "#b84828", 1, 10));
  // The lid of the jar, with the engine on it.
  c.fill(round(1, 12, 7, 23, 2), post("#38304c", "#6c6484", "#b8b0cc", 4, 4));
  c.fill(round(5, 7, 12, 28, 2), down("#ff7a5c", "#8c2038", 7, 28));
  for (const x of [7, 9.4]) c.fill(box(x, 8, x + 0.8, 27), "#7c1c34", 0.6);
  // The jar, and who flies it.
  const jar = round(11, 5, 43, 29, 8);
  c.fill(jar, down("#d8f4ff", "#7cb4e0", 5, 29));
  c.fill(both(jar, oval(27, 21, 13.5, 10.5)), ball("#1c8440", "#4cd050", "#d4ff90", 27, 21, 14, 11));
  for (const x of [29, 35.4]) c.fill(oval(x, 16.6, 2.5, 3.3), WHITE).fill(oval(x + 0.9, 17, 1.4, 2.1), DARK);
  c.fill(sag(1.1, [29.6, 22], [35.6, 22], 1.8), "#14542c");
  c.fill(both(jar, line(2, [15, 9.4], [34, 8.2])), "#ffffff", 0.75);
  c.fill(both(jar, line(1.6, [38, 10.5], [40.6, 16])), "#ffffff", 0.6);
  // The nose.
  c.fill(both(oval(43, 17, 11, 11.4), box(42, 0, 56, 32)), ball("#a03c30", "#f0884c", "#ffe0a0", 44, 15, 11, 12));
  c.fill(round(40.6, 5, 43.4, 29, 1), post("#8c2038", "#ff7a5c", "#ffc890", 42, 2));
  // The near wing and the gun under it.
  c.fill(round(26, 25.4, 47, 29.4, 2), down("#b8b0cc", "#4c4464", 25.4, 29.4));
  c.fill(poly([18, 22], [36, 22], [22, 31], [8, 31]), down("#ffc060", "#e05c34", 22, 31));
  c.fill(poly([18, 22], [36, 22], [34.6, 23.2], [17, 23.2]), "#ffe8a8");
};

const flame = (c, i) => {
  const long = [20, 24, 17][i];
  for (const [color, scale] of [["#a02c10", 1], ["#e87818", 0.78], ["#ffd860", 0.55], ["#fffbe0", 0.3]]) {
    const reach = 25 - long * scale;
    c.fill({ bounds: [reach, 0, 26, 14], inside: (x, y) => Math.abs(y - 7 - Math.sin(x * 0.7 + i * 2) * 0.5) < 5.4 * scale * Math.sqrt(clamp((x - reach) / (26 - reach))) }, color);
  }
};

const glob = (c) => {
  c.fill(poly([1, 5], [10, 1.6], [10, 8.4]), "#2ca048").fill(oval(11.4, 5, 4.2, 3.9), ball("#2ca048", "#80f050", "#f8ffd8", 11.4, 5, 4.4));
};

/** Points along a smooth curve through these. */
const curve = (...points) => points.slice(1, -2).flatMap((_, i) => {
  const [a, b, d, e] = points.slice(i, i + 4);
  return Array.from({ length: 9 }, (_, step) => {
    const t = step / 9;
    return [0, 1].map((k) => 0.5 * (2 * b[k] + (d[k] - a[k]) * t + (2 * a[k] - 5 * b[k] + 4 * d[k] - e[k]) * t * t + (3 * b[k] - a[k] - 3 * d[k] + e[k]) * t ** 3));
  });
});
const pretzel = (c) => {
  const rope = curve([5, 30], [9, 26], [17.5, 17], [25, 7], [32, 11], [28.6, 23], [18, 30], [7.4, 23], [4, 11], [11, 7], [18.5, 17], [27, 26], [31, 30]);
  const half = Math.ceil(rope.length / 2);
  // The first half goes over the second.
  for (const part of [rope.slice(half - 1), rope.slice(0, half + 1)])
    for (const [width, color, up] of [[7.6, "#5c2814", 0], [5.8, "#a85820", 0], [3.6, "#d88c38", -0.7], [1.3, "#ffd080", -1.5]]) c.fill(line(width, ...part.map(([x, y]) => [x + up * 0.7, y + up])), color);
  const random = randomizer(5);
  for (let i = 2; i < rope.length; i += 6) c.fill(box(rope[i][0] - 1 + random(), rope[i][1] - 1.2, rope[i][0] + 0.6 + random(), rope[i][1] + 0.4), "#ffffff");
};

const cracker = (c) => {
  const edge = { bounds: [1, 1, 35, 35], inside: (x, y) => {
    const wave = (t) => 15.2 + Math.cos(t * 1.24) * 1.1;
    return Math.abs(x - 18) < wave(y - 18) && Math.abs(y - 18) < wave(x - 18);
  } };
  const noise = smooth(3);
  c.fill(edge, (x, y) => mix(mix(rgb("#ffe8a8"), rgb("#e0a048"), clamp((x + y) / 60 - 0.1 + noise(x * 0.3, y * 0.3) * 0.25)), rgb("#a85c20"), clamp((Math.max(Math.abs(x - 18), Math.abs(y - 18)) - 12) / 6)));
  for (const x of [8, 18, 28]) for (const y of [7, 27]) c.fill(oval(x, y, 1.3), "#8c4c1c");
  for (const [x, y] of [[13, 5], [24, 8], [5, 13], [31, 20], [14, 30], [22, 25], [6, 23], [31, 11]]) c.fill(box(x, y, x + 1.5, y + 1.5), "#ffffff");
  glare(c, 17, 15, 11, 3.8);
  c.fill(line(1.8, [12, 23], [15, 21.6], [18, 22.8], [21, 21.6], [23, 23]), DARK);
};

const chip = (c) => {
  const shape = { bounds: [1, 1, 39, 25], inside: (x, y) => ((x - 20) / 18.4) ** 2 + ((y - 13 + ((x - 20) / 18) ** 2 * 7 - 3) / 8.2) ** 2 <= 1 };
  c.fill(shape, (x, y) => {
    const bend = y + ((x - 20) / 18) ** 2 * 7;
    const ridge = Math.sin(x * 1.05 + bend * 0.22);
    return mix(mix(rgb("#c87818"), rgb("#ffd850"), clamp(0.62 + ridge * 0.32 - (bend - 12) * 0.045)), rgb("#fff6b0"), clamp(ridge - 0.72 - (bend - 13) * 0.08) * 2);
  });
  const random = randomizer(9);
  for (let i = 0; i < 9; i++) c.fill(both(shape, oval(6 + random() * 28, 8 + random() * 10, 0.7)), "#8c4c1c");
  glare(c, 13, 12, 8.6, 3);
};

const shaker = (c) => {
  const glass = poly([11, 21], [33, 21], [39, 60], [5, 60]);
  c.fill(both(glass, round(4, 18, 40, 61, 3)), post("#7c94c0", "#c0dcf4", "#ffffff", 22, 18));
  c.fill(both(glass, { bounds: [4, 38, 40, 61], inside: (x, y) => y > 39 + Math.sin(x * 0.5) * 1.1 }), (x, y) => mix(rgb("#ffffff"), rgb("#c8bce0"), clamp((x - 14) / 26 + (y - 40) / 60)));
  for (const [top, bottom] of [[17.6, 12.5], [26.4, 31.5]]) c.fill(line(0.8, [top, 22], [bottom, 60]), "#8cacd4", 0.8);
  c.fill(round(4, 57.6, 40, 62, 2), down("#a8c4e8", "#5c74a4", 57, 62));
  // The cap, with its holes to the front.
  c.fill(both(oval(22, 18, 13, 15), box(0, 0, 44, 19)), ball("#4c4468", "#a8a0c0", "#ffffff", 20, 14, 14, 14));
  c.fill(round(8, 17, 36, 23, 2), post("#4c4468", "#a8a0c0", "#ffffff", 22, 15));
  for (const [x, y] of [[13, 11], [18, 7], [24, 6], [16.6, 13.4], [22, 11.4], [28, 10]]) c.fill(oval(x, y, 1.3), DARK);
  glare(c, 20, 32, 13, 4.6);
  c.fill(sag(1.8, [13, 45], [27, 45], -3.4), DARK);
};

/** Salt, as a cube seen from one corner. Three of them, turned a little further each time. */
const crystal = (c, i) => {
  const at = Array.from({ length: 6 }, (_, k) => [18 + Math.cos((k * Math.PI) / 3 + 0.12 * i + 0.5) * 15.6, 18 + Math.sin((k * Math.PI) / 3 + 0.12 * i + 0.5) * 15.6]);
  const middle = [17 + i, 17 - i * 0.6];
  const side = (from, light, dark) => c.fill(poly(middle, at[from], at[(from + 1) % 6], at[(from + 2) % 6]), (x, y) => mix(rgb(light), rgb(dark), clamp(Math.hypot(x - middle[0], y - middle[1]) / 18)));
  side(0, "#a890d8", "#7c68b8");
  side(2, "#f0e0f8", "#c0acdc");
  side(4, "#ffffff", "#f4e8ff");
  for (const k of [0, 2, 4]) c.fill(line(0.9, middle, at[k]), "#ffffff");
  c.fill(line(1.2, [11, 12], [14, 9]), "#ffffff").fill(line(1, [22, 24], [26, 21]), "#d8c8f0");
};

const mill = (c) => {
  const wood = (cx, half) => {
    const lit = post("#38142c", "#8c3c3c", "#e88c5c", cx, half);
    const grain = smooth(8);
    return (x, y) => mix(lit(x), rgb("#2c1024"), clamp(grain(x * 0.5, y * 0.05) - 0.55) * 1.1);
  };
  const metal = (cx, half) => post("#3c3458", "#a49cbc", "#ffffff", cx, half);
  // From the top: a knob, a dome, the neck, the body and the grinder at its foot.
  c.fill(oval(48, 9, 7), ball("#3c3458", "#c8b468", "#fffce0", 48, 9, 7));
  c.fill(both(oval(48, 38, 27, 23), box(0, 14, 96, 36)), ball("#3c3458", "#a49cbc", "#ffffff", 46, 34, 28, 24));
  c.fill(round(18, 34, 78, 41, 3), metal(48, 30));
  const body = { bounds: [8, 41, 88, 112], inside: (x, y) => Math.abs(x - 48) < 24 + 13 * Math.sin(((y - 41) / 71) * Math.PI) ** 1.6 + (y - 41) * 0.05 };
  c.fill(body, wood(48, 37));
  c.fill(round(15, 108, 81, 121, 4), wood(48, 33)).fill(round(19, 118, 77, 126, 3), metal(48, 29));
  c.fill(box(16, 110, 80, 111.4), "#f0a868", 0.6);
  // A face in the wood: burning eyes, and teeth that grind.
  for (const side of [-1, 1]) {
    const x = 42 + side * 13;
    c.fill(poly([x - 9, 62 + side * 4], [x + 9, 62 - side * 4], [x + 6, 74], [x - 6, 74]), DARK);
    c.fill(both(oval(x - 1, 69, 6.4, 5.6), poly([x - 9, 64 + side * 4], [x + 9, 64 - side * 4], [x + 6, 75], [x - 6, 75])), ball("#c02020", "#ff6828", "#fff8a0", x - 1, 69, 6.4));
    c.fill(oval(x - 2.6, 69.6, 1.6, 2.6), DARK);
  }
  const mouth = round(20, 84, 64, 101, 6);
  c.fill(mouth, DARK);
  for (let i = 0; i < 7; i++) {
    c.fill(both(mouth, poly([20 + i * 6.4, 84], [26 + i * 6.4, 84], [23 + i * 6.4, 91.6])), down("#ffffff", "#b8a8d0", 84, 92));
    c.fill(both(mouth, poly([17 + i * 6.8, 101], [23 + i * 6.8, 101], [20 + i * 6.8, 93.4])), down("#b8a8d0", "#ffffff", 93, 101));
  }
};

/** The mill's crank: its axle is in the middle, and the arm goes to the right. */
const crank = (c) => {
  c.fill(line(5, [56, 14], [100, 14]), down("#ffffff", "#5c5478", 11.5, 16.5));
  c.fill(oval(56, 14, 7), ball("#3c3458", "#a49cbc", "#ffffff", 56, 14, 7));
  c.fill(round(95, 3, 109, 21, 5), ball("#701c30", "#d84838", "#ffc890", 102, 11, 9, 11));
};

/** What the foes shoot. It has to be plain to see over everything. */
const grain = (c) => c.fill(oval(6, 6, 4.9), "#e01c70").fill(oval(6, 6, 3.5), "#ffa0c8").fill(oval(5.8, 5.8, 2.4), "#ffffff");

/** The slime's core, the only part of the ship that can be hit. Its size is what counts, so it is round. */
const core = (c) => c.fill(oval(6, 6, 3.9), "#ffb020").fill(oval(6, 6, 2.6), "#fff080").fill(oval(5.6, 5.6, 1.5), "#ffffff");

const bits = (c, i) => {
  [
    () => c.fill(poly([2, 4], [5, 2], [8, 4.4], [5.4, 7.6]), "#ffffff").fill(poly([5, 5], [8, 4.4], [5.4, 7.6]), "#b8a4dc"), // salt
    () => c.fill(oval(5, 5, 3, 2.4), "#d08838").fill(oval(4.4, 4.4, 1.5, 1), "#ffd880"), // a crumb
    () => c.fill(oval(5, 5, 3.4), ball("#1c8440", "#58d850", "#e8ffb0", 5, 5, 3.4)), // goo
    () => c.fill(poly([5, 0.6], [6.2, 3.8], [9.4, 5], [6.2, 6.2], [5, 9.4], [3.8, 6.2], [0.6, 5], [3.8, 3.8]), "#fff8c0"), // a spark
  ][i]();
};

/** What to catch: more goo, a bomb, and another life. */
const prize = (c, i) => {
  const [dark, base, light] = [["#1c6cb0", "#50b8f0", "#e0f8ff"], ["#a83c20", "#ff9040", "#fff0b0"], ["#a02868", "#ff78b0", "#ffe0f0"]][i];
  c.fill(oval(12, 12, 10.6), ball(dark, base, light, 12, 12, 11));
  if (i === 0) for (const [x, y, r] of [[12, 13.6, 4.6]]) c.fill(poly([12, 4.4], [16, 11.6], [8, 11.6]), "#2ca048").fill(oval(x, y, r), ball("#2ca048", "#80f050", "#f8ffd8", x, y, r));
  if (i === 1) c.fill(oval(11.6, 13.6, 5), ball("#14102c", "#3c3464", "#c0b8e8", 11.6, 13.6, 5)).fill(line(1.4, [14.6, 9.6], [16.4, 7], [18, 7.4]), WHITE);
  if (i === 2) c.fill(oval(9.4, 10.4, 3.2), WHITE).fill(oval(14.6, 10.4, 3.2), WHITE).fill(poly([6.6, 12], [17.4, 12], [12, 18.4]), WHITE);
  c.fill(both(oval(12, 12, 9), without(oval(12, 12, 9), oval(13, 13.4, 9))), "#ffffff", 0.8);
};

/** Signs at the top of the screen: a life, a bomb, and a plain block for gauges. */
const signs = (c, i) => {
  [
    () => {
      c.fill(both(oval(6, 8, 5, 6), box(0, 0, 12, 10.6)), ball("#1c8440", "#4cd050", "#d4ff90", 6, 7, 5.4, 6));
      for (const x of [4.4, 7.8]) c.fill(oval(x, 6.8, 0.8, 1.3), DARK);
    },
    () => c.fill(oval(5.6, 7, 4), ball("#a83c20", "#ff9040", "#fff0b0", 5.6, 7, 4)).fill(line(1.3, [8, 4], [9.6, 2]), "#ffe8a8"),
    () => c.fill(box(0, 0, 12, 12), WHITE),
  ][i]();
};

// Letters as strokes on a grid 4 wide and 6 high.
const STROKES = {
  S: [[[4, 0.8], [2.6, 0], [0.8, 0.3], [0.2, 1.6], [1.2, 2.7], [2.8, 3.2], [3.9, 4.3], [3.3, 5.7], [1.6, 6], [0, 5.2]]],
  L: [[[0.3, 0], [0.2, 6], [3.8, 6]]], I: [[[1, 0], [1, 6]]], M: [[[0, 6], [0.3, 0], [2.4, 3.6], [4.5, 0], [4.8, 6]]],
  E: [[[3.8, 0], [0.3, 0], [0.3, 6], [3.8, 6]], [[0.3, 3], [3.2, 3]]],
  Q: [[[2, 0], [0.4, 1], [0, 3], [0.4, 5], [2, 6], [3.6, 5], [4, 3], [3.6, 1], [2, 0]], [[2.6, 4.4], [4.4, 6.6]]],
  U: [[[0, 0], [0, 4.4], [0.9, 5.8], [2.8, 5.8], [3.8, 4.4], [3.8, 0]]],
  A: [[[0, 6], [2.1, 0], [4.2, 6]], [[0.9, 4.2], [3.3, 4.2]]], D: [[[0.2, 0], [0.2, 6], [2, 6], [3.6, 4.9], [4, 3], [3.6, 1.1], [2, 0], [0.2, 0]]],
  R: [[[0.2, 6], [0.2, 0], [2.6, 0], [3.8, 1], [3.6, 2.6], [2.4, 3.2], [0.2, 3.2]], [[2, 3.2], [4, 6]]],
  O: [[[2, 0], [0.4, 1], [0, 3], [0.4, 5], [2, 6], [3.6, 5], [4, 3], [3.6, 1], [2, 0]]], N: [[[0, 6], [0.1, 0], [4, 6], [4.1, 0]]],
};
const WIDE = { I: 2, M: 4.8 };
/** Write a word with lines of this width. `gap` is between letters. */
const write = (c, word, left, top, size, gap, width, paint, drips = 0) => {
  let x = left;
  const random = randomizer(word.length);
  for (const letter of word) {
    for (const stroke of STROKES[letter]) c.fill(line(width, ...stroke.map(([px, py]) => [x + px * size, top + py * size])), paint);
    for (let i = 0; i < drips; i++) {
      const at = x + (0.2 + random() * 3) * size;
      const long = 3 + random() * 9;
      if (STROKES[letter][0].some(([px, py]) => py > 5.4 && Math.abs(x + px * size - at) < 5)) c.fill(line(4.4, [at, top + 6 * size], [at, top + 6 * size + long]), paint).fill(oval(at, top + 6 * size + long, 2.9, 3.4), paint);
    }
    x += ((WIDE[letter] ?? 4) + 0.2) * size + gap;
  }
};
const logo = (c) => {
  write(c, "SLIME", 34, 9, 6.4, 13, 14.4, DARK, 3);
  write(c, "SLIME", 34, 9, 6.4, 13, 10.4, down("#e4ff98", "#2c9c44", 6, 58), 3);
  write(c, "SLIME", 32.2, 7, 6.4, 13, 1.8, "#f8ffe0");
  write(c, "SQUADRON", 25, 69, 3.7, 9.6, 10, DARK);
  write(c, "SQUADRON", 25, 69, 3.7, 9.6, 6.4, down("#fff4b0", "#f0682c", 66, 94));
  write(c, "SQUADRON", 24, 68, 3.7, 9.6, 1.2, "#ffffff");
};

const ACTORS = {
  ship: actor(56, 34, ship), flame: actor(28, 14, flame, { count: 3, outline: null }), glob: actor(18, 10, glob, { outline: "#0c4c34" }),
  pretzel: actor(36, 36, pretzel), cracker: actor(36, 36, cracker), chip: actor(40, 28, chip), shaker: actor(44, 64, shaker),
  crystal: actor(36, 36, crystal, { count: 3 }), mill: actor(96, 128, mill), crank: actor(112, 24, crank),
  grain: actor(12, 12, grain, { outline: "#480c3c" }), core: actor(12, 12, core), bits: actor(10, 10, bits, { count: 4, outline: null }),
  prize: actor(24, 24, prize, { count: 3 }), signs: actor(12, 12, signs, { count: 3, outline: null }), logo: actor(240, 100, logo),
};

// ---- The land: a salt desert under clouds

const LAND = 512;
/** The first row of the mountains, and the first below them. */
const [PEAKS, FOOT] = [100, 190];

/** A sum of waves that repeats every `LAND` pixels. */
const waves = (seed, first, count) => {
  const random = randomizer(seed);
  const parts = Array.from({ length: count }, (_, i) => [first * (i + 1) + Math.floor(random() * 3), random() * LAND, 1 / (i + 1)]);
  const total = parts.reduce((sum, [, , size]) => sum + size, 0);
  // Triangles, which make sharp peaks.
  return (x) => parts.reduce((sum, [times, shift, size]) => sum + (1 - Math.abs((((x + shift) * times) / LAND) % 1 - 0.5) * 2) * size, 0) / total;
};

const land = (() => {
  const c = new Canvas(LAND, 240, 2);
  const around = (draw) => [-LAND, 0, LAND].forEach((x) => c.at(x, 0, 1, () => draw()));
  // Clouds in three bands. The game moves each band at its own speed.
  const random = randomizer(77);
  // Each kind is a list of puffs: how far across, how far up, and the radius, for a cloud of size 1. What
  // is below 0 is cut off, so that clouds are flat below.
  const some = (count, puff) => Array.from({ length: count }, (_, i) => puff((i / (count - 1)) * 2 - 1, random() * 0.12));
  const KINDS = {
    heap: () => some(7, (at, more) => { const r = 0.34 + 0.4 * (1 - at * at) + more; return [at * 1.9, r * 0.55, r]; }),
    // It leans to one side, where it is as high as the band allows.
    tower: () => [...some(6, (at, more) => [at * 1.5, 0.2, 0.36 + more]), [0.1, 0.6, 0.46], [0.75, 0.62, 0.48], [0.5, 1, 0.4], [-0.55, 0.42, 0.4], [0.8, 1.12, 0.28]],
    // Long and low, with a hump at each end.
    bank: () => [...some(12, (at, more) => [at * 2.7, 0.12, 0.27 + more]), [-1.5, 0.36, 0.42], [-0.95, 0.3, 0.36], [1.3, 0.34, 0.38], [1.75, 0.44, 0.44], [2.2, 0.26, 0.32]],
    // Small and round, with a scrap that came off.
    puff: () => [[-0.55, 0.26, 0.34], [0, 0.42, 0.46], [0.5, 0.24, 0.32], [1.25, 0.22, 0.17], [1.48, 0.2, 0.13]],
    // Thin, and pulled apart by the wind.
    wisp: () => [[0, 0.14, 1.7, 0.13], [0.7, 0.4, 1.1, 0.1], [-0.5, 0.58, 0.6, 0.07]].flatMap(([x, up, half, thick]) => some(40, (at) => [x + at * half, up + Math.sin(at * 4 + x) * 0.04, thick * (1.1 - at * at) + 0.015])),
  };
  const cloud = (x, floor, size, shape) => {
    const puffs = shape.map(([across, up, r]) => [x + across * size, floor - up * size, r * size]);
    const top = Math.min(...puffs.map(([, cy, r]) => cy - r));
    const [left, right] = [Math.min(...puffs.map(([cx, , r]) => cx - r)), Math.max(...puffs.map(([cx, , r]) => cx + r))];
    const inside = (px, py) => puffs.some(([cx, cy, r]) => (px - cx) ** 2 + (py - cy) ** 2 < r * r);
    around(() => c.fill({ bounds: [left, top, right, floor], inside }, (px, py) => {
      const lit = Math.max(...puffs.filter(([cx, cy, r]) => (px - cx) ** 2 + (py - cy) ** 2 < r * r).map(([cx, cy, r]) => (-(px - cx) * 0.4 - (py - cy) * 0.9) / r));
      return mix(rgb("#a8a4d8"), rgb("#ffffff"), clamp(0.55 + lit * 0.62 - ((py - top) / (floor - top)) * 0.35));
    }));
  };
  // The kinds in each band, from left to right. Some are mirrored, and none has the same height as the next.
  for (const [floor, size, lift, kinds] of [
    [46, 27, 9, "heap wisp tower puff bank"],
    [82, 17, 7, "tower bank puff heap wisp tower puff bank"],
    [98, 7.5, 3, "puff bank heap wisp tower bank puff heap wisp bank tower puff heap"],
  ]) {
    const shapes = kinds.split(" ").map((kind, i) => {
      const grown = size * (0.78 + random() * 0.2);
      const mirror = random() < 0.5 ? -1 : 1;
      const shape = KINDS[kind]().map(([across, up, r]) => [across * mirror, up, r]);
      const [from, to] = [Math.min(...shape.map(([across, , r]) => across - r)) * grown, Math.max(...shape.map(([across, , r]) => across + r)) * grown];
      // Low clouds have room to float higher.
      const free = { puff: 1, wisp: 1.6, bank: 0.5 }[kind] ?? 0;
      return { grown, shape, from, to, floor: Math.round(floor - lift * free * (0.5 + random() * 0.5) - (i % 2)) };
    });
    const gap = (LAND - shapes.reduce((sum, { from, to }) => sum + to - from, 0)) / shapes.length;
    let x = random() * LAND;
    for (const { grown, shape, from, to, floor } of shapes) {
      cloud((x - from) % LAND, floor, grown, shape);
      x += to - from + gap * (0.6 + random() * 0.8);
    }
  }
  // Two ranges of salt mountains.
  for (const [seed, first, low, high, light, dark] of [[4, 4, 172, 70, "#d4d8f8", "#a0a4dc"], [21, 7, 186, 46, "#ffffff", "#9c98cc"]]) {
    const ridge = waves(seed, first, 5);
    const rough = waves(seed + 1, 31, 4);
    const top = Float64Array.from({ length: LAND * 2 + 40 }, (_, i) => low - (ridge(i / 2) ** 1.5 * high + rough(i / 2) * 5));
    c.fill({ bounds: [0, PEAKS + 2, LAND, FOOT], inside: (x, y) => y > top[Math.floor(x * 2)] }, (x, y) => {
      const i = Math.floor(x * 2);
      const depth = y - top[i];
      // Which way the slope above this point faces, a little further along for points further down.
      const slope = top[(i + Math.floor(depth * 0.7) + 14) % (LAND * 2)] - top[(i + Math.floor(depth * 0.7)) % (LAND * 2)];
      return mix(mix(rgb(dark), rgb(light), clamp(0.5 - slope * 0.16)), rgb("#c8bce8"), clamp(depth / 80) * 0.6);
    });
  }
  return { width: LAND, height: 240, count: 1, images: [c.pixels()] };
})();

/** The ground from above: a crust of salt in plates, with pools of brine. It repeats both ways. */
const ground = (() => {
  const [size, cells] = [256, 9];
  const random = randomizer(12);
  const points = Array.from({ length: cells * cells }, (_, i) => [((i % cells) + random() * 0.9) * (size / cells), (Math.floor(i / cells) + random() * 0.9) * (size / cells), random()]);
  const wrap = (d) => d - Math.round(d / size) * size;
  const pixels = Array.from({ length: size * size }, (_, at) => {
    const [x, y] = [at % size, Math.floor(at / size)];
    let [first, second, plate] = [Infinity, Infinity, 0];
    for (const [px, py, tint] of points) {
      const distance = Math.hypot(wrap(x - px), wrap(y - py));
      if (distance < first) [first, second, plate] = [distance, first, tint];
      else if (distance < second) second = distance;
    }
    const edge = second - first;
    if (edge < 2.2) return rgb("#ffffff");
    if (plate > 0.84) return mix(rgb("#8ce0e0"), rgb("#3c98c0"), clamp((edge - 2) / 12));
    return mix(mix(rgb("#ecdcf4"), rgb("#f8d4dc"), plate), rgb("#c4b0dc"), clamp(1 - (edge - 2) / 5) * 0.7);
  });
  return { width: size, height: size, count: 1, images: [pixels] };
})();

// ---- Soft lights, which the game adds to the picture: 31 steps from dark to bright

const light = (strength) => {
  const images = [Array.from({ length: 64 * 64 }, (_, at) => {
    const step = Math.round(clamp(strength(Math.hypot((at % 64) - 31.5, Math.floor(at / 64) - 31.5) / 32)) * 31);
    return step ? [step * 8, step * 8, step * 8] : null;
  })];
  return { width: 64, height: 64, count: 1, images };
};
const glow = light((r) => (1 - r) ** 1.5 * 1.15);
const ring = light((r) => 1 - Math.abs(r - 0.78) / 0.2);

// ---- Writing it all down

const written = ["; The art of squadron.asm. `node scripts/draw-squadron.mjs` writes this file; do not edit it."];
const palette = (name, colors) => {
  written.push("", `        .asset ${name}, palette`, "        .word 0");
  for (let i = 0; i < colors.length; i += 6) written.push(`        .word ${colors.slice(i, i + 6).map((color) => `rgb(${color.map(Math.round).join(", ")})`).join(", ")}`);
  written.push("        .endasset");
};
/** Write a sheet and declare it as the asset `name`, with the images side by side and only colors from `colors`. */
const sheet = (file, name, { width, height, count, images }, colors, colorName, { type = "sprites", grain = 0 } = {}) => {
  const all = Array(width * count * height).fill(null);
  images.forEach((pixels, i) => fit(pixels, width, colors, grain).forEach((index, at) => {
    if (index) all[Math.floor(at / width) * width * count + i * width + (at % width)] = colors[index - 1];
  }));
  writeFileSync(join(folder, "art", `${file}.png`), encodePng(width * count, height, all));
  const size = type === "sprites" ? `, width=${width}, height=${height}` : "";
  written.push(`        .asset ${name}, ${type}${size}, file="art/${file}.png", palette=${colorName}`);
};

/** Colors as the console shows them, so that no two are the same there. */
const shown = (colors) => [...new Map(colors.map((color) => color.map((part) => Math.round((part * 31) / 255) * 8)).map((color) => [color.join(), color])).values()];

const actorColors = shown([rgb(DARK), rgb(WHITE), ...chooseColors(Object.values(ACTORS).flatMap(({ images }) => images.flat()), 190)]);
palette("actor_colors", actorColors);
for (const [name, picture] of Object.entries(ACTORS)) sheet(name, `${name}_art`, picture, actorColors, "actor_colors");
for (const [name, picture, count] of [["land", land, 40], ["ground", ground, 24]]) {
  const colors = shown(chooseColors(picture.images[0], count));
  palette(`${name}_colors`, colors);
  sheet(name, name, picture, colors, `${name}_colors`, { type: "indexed", grain: name === "land" ? 14 : 0 });
}
const steps = Array.from({ length: 31 }, (_, i) => (i + 1) / 31);
palette("light_steps", steps.map((at) => [at * 248, at * 248, at * 248]));
sheet("glow", "glow_art", glow, steps.map((at) => Array(3).fill(Math.round(at * 248))), "light_steps");
sheet("ring", "ring_art", ring, steps.map((at) => Array(3).fill(Math.round(at * 248))), "light_steps");
/** Through these colors, from dark to bright. */
const ramp = (...colors) => steps.map((at) => mix(rgb(colors[Math.floor(at * (colors.length - 1.001))]), rgb(colors[Math.floor(at * (colors.length - 1.001)) + 1]), (at * (colors.length - 1.001)) % 1));
palette("fire_colors", ramp("#000000", "#902010", "#f07020", "#ffd860", "#ffffff"));
palette("goo_colors", ramp("#000000", "#105828", "#48d848", "#d0ff80", "#ffffff"));
palette("salt_colors", ramp("#000000", "#482070", "#d868c0", "#ffc8f0", "#ffffff"));
writeFileSync(join(folder, "art.asm"), `${written.join("\n")}\n`);
console.log(`${Object.keys(ACTORS).length} sheets with ${actorColors.length} colors, and the land`);
