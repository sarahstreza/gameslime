// Makes the models and textures of games/2/chrome.asm. Usage: node scripts/draw-chrome.mjs [folder]
//
// Writes OBJ and PNG files to games/2/chrome. A test checks that they match this script.
import { writeFileSync } from "node:fs";
import { join } from "node:path";
import { fileURLToPath } from "node:url";
import { encodePng } from "./png.mjs";

const folder = process.argv[2] ?? fileURLToPath(new URL("../games/2/chrome", import.meta.url));

const TURN = Math.PI * 2;
const { sin, cos, hypot, sqrt, abs, max, min, floor } = Math;
const clamp = (x, low = 0, high = 1) => min(high, max(low, x));
const mix = (a, b, t) => a.map((x, i) => x + (b[i] - x) * t);
const ease = (t) => t * t * (3 - 2 * t);

/** The color of something between stops, each a place and a color. */
function ramp(stops, at) {
  const next = stops.findIndex(([place]) => place >= at);
  if (next < 0) return stops.at(-1)[1];
  if (next === 0) return stops[0][1];
  const [[from, a], [to, b]] = [stops[next - 1], stops[next]];
  return mix(a, b, (at - from) / (to - from));
}

// ---- The evening that everything stands in

/** The sky, from the horizon up to straight above. The fog of chrome.asm has the first color. */
const SKY = [
  [0, [255, 140, 90]], [0.07, [250, 105, 100]], [0.2, [185, 70, 130]], [0.4, [95, 50, 135]],
  [0.65, [40, 32, 100]], [1, [14, 14, 56]],
];
const sky = (height) => ramp(SKY, abs(height));

// ---- Models

/** Collects the lines of an OBJ file. Points have z into the distance here, as on the console. */
class Model {
  lines = ["# Written by scripts/draw-chrome.mjs. Do not edit by hand."];
  counts = { v: 0, vt: 0, vn: 0 };
  known = new Map();

  add(kind, numbers) {
    // Four digits are finer than the console keeps, and the same on every computer.
    const text = `${kind} ${numbers.map((x) => +x.toFixed(4) + 0).join(" ")}`;
    // Positions belong to the part that they stand under, so they are not shared.
    if (kind !== "v" && this.known.has(text)) return this.known.get(text);
    this.lines.push(text);
    this.known.set(text, ++this.counts[kind]);
    return this.counts[kind];
  }

  part(name) {
    this.lines.push(`o ${name}`);
  }

  material(name) {
    this.lines.push(`usemtl ${name}`);
  }

  /** A corner for `face`. */
  corner([x, y, z], { place, normal: n, color } = {}) {
    const v = this.add("v", [x, y, -z, ...(color ? color.map((c) => c / 255) : [])]);
    const t = place ? this.add("vt", [place[0], 1 - place[1]]) : "";
    const size = n && hypot(...n);
    return `${v}/${t}/${n ? this.add("vn", [n[0] / size, n[1] / size, -n[2] / size]) : ""}`;
  }

  /** Corners go clockwise, seen from the front. */
  face(...corners) {
    this.lines.push(`f ${[corners[0], ...corners.slice(1).reverse()].join(" ")}`);
  }

  /**
   * Faces between rows of corners. A row goes around to the right, seen from outside, and the next row
   * is below it. `closed` ones have their first corner again at the end.
   */
  skin(rows) {
    for (let i = 1; i < rows.length; i++) {
      for (let j = 1; j < max(rows[i].length, rows[i - 1].length); j++) {
        const [above, below] = [rows[i - 1], rows[i]];
        const corners = [above[j - 1] ?? above[0], above[j] ?? above[0], below[j] ?? below[0], below[j - 1] ?? below[0]];
        this.face(...corners.filter((corner, at) => corners.indexOf(corner) === at));
      }
    }
  }

  /** A round shape: `profile` gives [radius, height, normal out, normal up] from top to bottom. */
  lathe(profile, sides, { at = [0, 0, 0], stretch = [1, 1, 1], place, color } = {}) {
    this.skin(profile.map(([radius, height, out, up], row) => {
      const corner = (side) => {
        const angle = (side / sides) * TURN;
        const point = [cos(angle) * radius, height, sin(angle) * radius];
        const normal = [cos(angle) * out, up, sin(angle) * out];
        return this.corner(point.map((x, i) => x * stretch[i] + at[i]), {
          normal: normal.map((x, i) => x / stretch[i]), color, place: place?.(side / sides, height, row),
        });
      };
      // The tip is one corner.
      return radius === 0 ? [corner(0)] : Array.from({ length: sides + 1 }, (_, side) => corner(place ? side : side % sides));
    }));
  }

  save(name) {
    writeFileSync(join(folder, `${name}.obj`), `${this.lines.join("\n")}\n`);
  }
}

/** The profile of a ball. */
const ball = (rows, radius = 1) => Array.from({ length: rows + 1 }, (_, row) => {
  const angle = (row / rows) * (TURN / 2);
  const [out, up] = [row === 0 || row === rows ? 0 : sin(angle), cos(angle)];
  return [out * radius, up * radius, out, up];
});

{
  // A slime: a drop that has settled, with two eyes.
  const slime = new Model();
  const ROWS = 10;
  const point = (t) => {
    const angle = t * 0.62 * (TURN / 2);
    const belly = 1 + 0.34 * ease(clamp(t * 1.15));
    return [t === 0 ? 0 : 1.12 * sin(angle) * belly, 1.62 * (cos(angle) - cos(0.62 * (TURN / 2))) / (1 - cos(0.62 * (TURN / 2)))];
  };
  const profile = Array.from({ length: ROWS + 1 }, (_, row) => {
    const t = row / ROWS;
    const [a, b] = [point(max(0, t - 0.01)), point(min(1, t + 0.01))];
    return [...point(t), row === 0 ? 0 : a[1] - b[1], b[0] - a[0]];
  });
  slime.material("CHROME");
  // It is closed below, which shows when it hops.
  slime.lathe([...profile, [profile.at(-1)[0], 0, 0, -1], [0, 0, 0, -1]], 18);
  slime.material("EYES");
  const EYE = 0.95;
  const [wide] = profile.find(([, height]) => height <= EYE);
  for (const side of [-0.4, 0.4]) {
    slime.lathe(ball(6), 8, { at: [sin(side) * wide, EYE, -cos(side) * wide], stretch: [0.17, 0.28, 0.13] });
  }
  slime.save("slime");
}

{
  // A snake of 16 parts. Each part has a ring at its joint, and the skin goes from ring to ring.
  const snake = new Model();
  const [PARTS, SIDES, GAP] = [16, 8, 0.52];
  snake.material("GOLD");
  const radius = (part) => 0.33 * (part === 0 ? 0.9 : 1 - ((part - 1) / (PARTS - 1)) ** 2);
  const rings = [];
  for (let part = 0; part < PARTS; part++) {
    snake.part(`JOINT${part}`);
    const ring = (size, z, lean) => Array.from({ length: SIDES + 1 }, (_, side) => {
      const angle = (-side / SIDES) * TURN;
      const [x, y] = [cos(angle), sin(angle)];
      return snake.corner([x * size, y * size, z], { normal: [x, y, lean] });
    }).map((corner, side, all) => (side === SIDES ? all[0] : corner));
    if (part === 0) {
      // The head goes ahead of its joint.
      const nose = snake.corner([0, 0, 0.95], { normal: [0, 0, 1] });
      rings.push([nose], ring(0.26, 0.85, 0.8), ring(0.44, 0.45, 0.2), ring(radius(0), 0, -0.2));
      snake.material("EYES");
      for (const side of [-1, 1]) snake.lathe(ball(4), 6, { at: [side * 0.3, 0.27, 0.55], stretch: [0.12, 0.12, 0.12] });
      snake.material("GOLD");
    } else if (part === PARTS - 1) {
      rings.push([snake.corner([0, 0, 0], { normal: [0, 0, -1] })]);
    } else {
      rings.push(ring(radius(part), 0, -0.1));
    }
  }
  snake.skin(rings);
  snake.lines.splice(1, 0, `# Its joints are ${GAP} apart.`);
  snake.save("snake");
}

{
  // A column with a foot and a head. The texture goes around it twice.
  const column = new Model();
  column.material("STONE");
  const flat = (radius, height, up) => [radius, height, 0, up];
  const wall = (radius, height) => [radius, height, 1, 0];
  const place = (around, height) => [around * 2, (4.6 - height) / 2.3];
  for (const rows of [
    [flat(0, 4.6, 1), flat(0.85, 4.6, 1)], [wall(0.85, 4.6), wall(0.85, 4.25)], [[0.85, 4.25, 0.7, -0.7], [0.56, 3.95, 0.7, -0.7]],
    [wall(0.56, 3.95), wall(0.58, 2.1), wall(0.6, 0.35)],
    [flat(0.6, 0.35, 1), flat(0.85, 0.35, 1)], [wall(0.85, 0.35), wall(0.85, 0)],
  ]) column.lathe(rows, 8, { place });
  column.save("column");
}

{
  // The floor has small squares where the lamps are, because light is worked out at corners.
  const floor = new Model();
  const half = [0, 1.5, 3, 4.5, 6, 9, 13.5, 21];
  const lines = [...half.slice(1).map((x) => -x).reverse(), ...half];
  floor.material("MARBLE");
  const rows = [...lines].reverse().map((z) => lines.map((x) => floor.corner([x, 0, z], { normal: [0, 1, 0], place: [x / 3, -z / 3] })));
  floor.skin(rows);
  floor.save("floor");
}

{
  // The inside of a ball with the colors of the sky. Below the horizon it is a mirror image, for the
  // floor to reflect. It starts farther down, because the floor ends a little below the horizon.
  const dome = new Model();
  dome.material("SKY");
  const heights = [1, 0.65, 0.4, 0.2, 0.07, 0, -0.14, -0.27, -0.45, -0.7, -1];
  dome.skin(heights.map((height) => {
    const radius = 40 * sqrt(1 - height * height);
    const corner = (side) => dome.corner([cos((side / 12) * TURN) * radius, height * 40, -sin((side / 12) * TURN) * radius], { color: sky(height < 0 ? min(0, height + 0.14) : height), normal: [0, 1, 0] });
    if (abs(height) === 1) return [corner(0)];
    const row = Array.from({ length: 12 }, (_, side) => corner(side));
    return [...row, row[0]];
  }));
  dome.save("sky");
}

{
  // A flat square in front of the camera.
  const flat = new Model();
  flat.material("ABOVE");
  const corner = (x, y) => flat.corner([x, y, 0], { normal: [0, 0, -1], place: [(x + 1) / 2, (1 - y) / 2] });
  flat.face(corner(-1, 1), corner(1, 1), corner(1, -1), corner(-1, -1));
  flat.save("flat");
}

{
  // Three lamps, and the glow around each. Part 0 has nothing, because the others hang on it.
  const [lamps, glows] = [new Model(), new Model()];
  lamps.part("JOINT0");
  glows.part("JOINT0");
  lamps.corner([0, 0, 0]);
  glows.corner([0, 0, 0]);
  for (const lamp of [1, 2, 3]) {
    lamps.part(`JOINT${lamp}`);
    lamps.material(`LAMP${lamp}`);
    lamps.lathe(ball(5, 0.15), 7);
    glows.part(`JOINT${lamp}`);
    glows.material(`GLOW${lamp}`);
    const corner = (x, y) => glows.corner([x * 0.95, y * 0.95, 0], { normal: [0, 0, -1], place: [(x + 1) / 2, (1 - y) / 2] });
    glows.face(corner(-1, 1), corner(1, 1), corner(1, -1), corner(-1, -1));
  }
  lamps.save("lamps");
  glows.save("glows");
}

// ---- Textures

/** A picture whose pixels are the mean of 16 points. `paint` gets a place from 0 to 1. */
function picture(name, size, paint) {
  const pixels = [];
  for (let y = 0; y < size; y++) {
    for (let x = 0; x < size; x++) {
      const sum = [0, 0, 0];
      for (let i = 0; i < 16; i++) {
        const color = paint((x + (i % 4) / 4 + 0.125) / size, (y + floor(i / 4) / 4 + 0.125) / size);
        color.forEach((value, channel) => { sum[channel] += clamp(value, 0, 255) / 16; });
      }
      pixels.push(sum.map(Math.round));
    }
  }
  writeFileSync(join(folder, `${name}.png`), encodePng(size, size, pixels));
}

/** Smooth random numbers from 0 to 1 that repeat after `size` steps. */
function noise(size, seed) {
  const at = (x, y) => {
    let n = ((x % size) + size) % size * 374761393 + (((y % size) + size) % size) * 668265263 + seed * 1274126177;
    n = Math.imul(n ^ (n >>> 13), 1274126177);
    return ((n ^ (n >>> 16)) >>> 0) / 2 ** 32;
  };
  return (x, y) => {
    const [left, top] = [floor(x), floor(y)];
    const [a, b] = [ease(x - left), ease(y - top)];
    return (at(left, top) * (1 - a) + at(left + 1, top) * a) * (1 - b) + (at(left, top + 1) * (1 - a) + at(left + 1, top + 1) * a) * b;
  };
}

/** Several sizes of noise together, that repeat from 0 to 1. */
const clouds = (seed, first = 4) => {
  const layers = [0, 1, 2, 3].map((i) => noise(first << i, seed + i));
  return (u, v) => layers.reduce((sum, layer, i) => sum + layer(u * (first << i), v * (first << i)) / 2 ** (i + 1), 0) / 0.9375;
};

{
  // Four tiles of marble, two of each color.
  const [veins, grain] = [clouds(3), clouds(9, 8)];
  picture("marble", 128, (u, v) => {
    const dark = (floor(u * 2) + floor(v * 2)) % 2;
    const vein = clamp(1 - abs(sin((u + v * 0.5 + veins(u, v) * 1.6 + dark * 0.3) * TURN)) * 5);
    const base = dark ? [52, 40, 74] : [205, 190, 196];
    const color = mix(base.map((c) => c * (0.86 + 0.28 * grain(u, v))), dark ? [120, 96, 140] : [140, 118, 138], vein * 0.7);
    const edge = min(u * 2 % 1, 1 - (u * 2 % 1), v * 2 % 1, 1 - (v * 2 % 1));
    return edge < 0.016 ? [34, 26, 46] : color;
  });
}
{
  // Blocks of stone, each row shifted by half a block.
  const [grain, stains] = [clouds(21, 8), clouds(33)];
  picture("stone", 64, (u, v) => {
    const row = floor(v * 4);
    const along = u * 2 + (row % 2) / 2;
    const [x, y] = [along % 1, (v * 4) % 1];
    const block = noise(8, 5)(floor(along % 2) + 0.01, row + 0.01);
    const light = 0.72 + 0.35 * grain(u, v) + 0.16 * block - 0.22 * stains(u, v);
    const seam = x < 0.035 || y < 0.07 ? 0.5 : y < 0.14 || x < 0.07 ? 1.14 : y > 0.93 ? 0.8 : 1;
    return [196, 172, 158].map((c) => c * light * seam);
  });
}
// A soft round light.
picture("glow", 32, (u, v) => {
  const far = hypot(u - 0.5, v - 0.5) * 2;
  return Array(3).fill(255 * clamp(1 - far) ** 2.2);
});
{
  // What stands around the slime, for shiny materials. The spec says which direction each place is. One
  // picture is for what is above the horizon and one for what is below.
  const HEIGHT = 0.9; // of the slime's middle
  const COLUMNS = [[8, 3.2], [3.2, 8], [-3.2, 8], [-8, 3.2], [-8, -3.2], [-3.2, -8], [3.2, -8], [8, -3.2]];
  const color = (x, up, z) => {
    const flat = max(hypot(x, z), 1e-6);
    for (const [cx, cz] of COLUMNS) {
      const far = hypot(cx, cz);
      const aside = (x * cz - z * cx) / far / flat * far; // from the middle of the column
      const height = HEIGHT + (up / flat) * far;
      if (x * cx + z * cz < 0 || height < 0 || height > 4.6) continue;
      const wide = height > 4.1 || height < 0.35 ? 0.85 : 0.58;
      if (abs(aside) < wide) return mix([150, 92, 104], [70, 40, 78], (abs(aside) / wide) ** 2);
    }
    if (up < 0) {
      const [right, ahead] = [(x / -up) * HEIGHT, (z / -up) * HEIGHT];
      const dark = (floor(right / 1.5) + floor(-ahead / 1.5)) & 1;
      return mix(dark ? [60, 44, 78] : [176, 150, 160], sky(0), clamp((hypot(right, ahead) - 5) / 14));
    }
    const sun = clamp(1 - hypot(x / flat + 0.514, z / flat - 0.857, (up - 0.26) * 1.6) * 1.9);
    return mix(sky(up).map((c) => c * 1.12 + 18), [255, 250, 225], ease(clamp(sun * 1.8)));
  };
  for (const [name, side] of [["above", 1], ["below", -1]]) {
    picture(name, 128, (u, v) => {
      const [x, z] = [(u * 2 - 1) * 4 / 3, (1 - v * 2) * 4 / 3];
      const square = x * x + z * z;
      return color(2 * x / (1 + square), side * (1 - square) / (1 + square), 2 * z / (1 + square));
    });
  }
}
