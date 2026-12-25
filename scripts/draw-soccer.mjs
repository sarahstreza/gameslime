// Makes the models, moves, textures and pictures of games/2/soccer.asm. Usage: node scripts/draw-soccer.mjs [folder]
//
// Writes files to games/2/soccer/art, and games/2/soccer/art.asm, which declares them. The people are in
// soccer-people.mjs and the letters in soccer-letters.mjs. A test checks that the files match these scripts.
import { mkdirSync, writeFileSync } from "node:fs";
import { join } from "node:path";
import { fileURLToPath } from "node:url";
import { Canvas, box, clamp, line, mix, oval, poly, randomizer, rgb, smooth } from "./galaxy-paint.mjs";
import { Model } from "./models.mjs";
import { encodePng } from "./png.mjs";
import { CLOTHES, PARTS, body, clips, words } from "./soccer-people.mjs";
import { fonts } from "./soccer-letters.mjs";
import { crests } from "./soccer-crests.mjs";

const folder = process.argv[2] ?? fileURLToPath(new URL("../games/2/soccer", import.meta.url));
mkdirSync(join(folder, "art"), { recursive: true });

const TURN = Math.PI * 2;
const { abs, cos, floor, hypot, max, min, sin, sqrt } = Math;
const written = ["; The art of soccer.asm. `node scripts/draw-soccer.mjs` writes this file; do not edit it."];
const say = (...lines) => written.push(...lines);
const show = (...text) => process.env.VERBOSE && console.log(...text);

// ---- People

say("", "; ---- People: their parts and clothes, as the models name them", "");
say(...PARTS.map(([name], at) => `PART_${name} = ${at}`), `PARTS = ${PARTS.length}`, "");
say(...CLOTHES.map((name, at) => `WEAR_${name} = ${at}`), `CLOTHES = ${CLOTHES.length}`, "");
say("; For each part, the one that it hangs on, and where its joint is there.", "joints:");
for (const [, parent, at] of PARTS) {
  const [, , from] = PARTS.find(([name]) => name === parent);
  say(`        .word PART_${parent}`, `        .float ${at.map((x, k) => (parent === "PELVIS" && at === PARTS[0][2] ? 0 : +(x - from[k]).toFixed(4)).toFixed(4)).join(", ")}`);
}
say("");
["plain", "usual", "fine"].forEach((name, detail) => {
  const made = body(detail);
  made.save(join(folder, "art", `person_${name}.obj`));
  say(`        .asset person_${name}, mesh, file="art/person_${name}.obj", parts=1, radius=2.2`);
  show(`person_${name}`, made.triangles, "triangles", made.corners.length, "corners");
});

{
  const list = clips();
  say("", "; ---- Moves", "");
  say(...list.map(({ name }, at) => `MOVE_${name} = ${at}`), "", `POSE_WORDS = ${1 + PARTS.length * 3}`, "");
  say("; For each move: where its poses are, how many there are, and the frame in which the ball leaves.", "MOVE_SIZE = 8", "moves:");
  let start = 0;
  for (const { name, frames, at } of list) {
    say(`        .long poses + ${start}          ; ${name}`, `        .word ${frames.length}, ${at}`);
    start += frames.length * (1 + PARTS.length * 3) * 2;
  }
  const data = Buffer.alloc(start);
  list.flatMap(({ frames }) => frames.flatMap(words)).forEach((word, at) => data.writeUInt16LE(word, at * 2));
  writeFileSync(join(folder, "art/poses.bin"), data);
  say("", '        .asset poses, data, file="art/poses.bin"');
  show("moves", list.length, start, "bytes");
}

// ---- Things made of flat faces

const PAINTS = { POST: "#f4f4f8", NET: "", BOARD: "", CROWD: "", CONCRETE: "", ROOF: "", BALL: "", SHADOW: "", DIRT: "", WALL: "" };
class Shape extends Model {
  triangles = 0;
  constructor() {
    super("draw-soccer.mjs");
  }
  paint(name) {
    if (!(name in PAINTS)) throw new Error(`there is no paint ${name}`);
    if (this.painted !== name) this.material(`PAINT_${name}`);
    this.painted = name;
    return this;
  }
  /** A face that is seen from a point. `places` are those in its texture. */
  toward(eye, points, places) {
    const [a, b, c] = points;
    const [u, v] = [b, c].map((point) => point.map((x, k) => x - a[k]));
    const normal = [u[1] * v[2] - u[2] * v[1], u[2] * v[0] - u[0] * v[2], u[0] * v[1] - u[1] * v[0]];
    const seen = normal.reduce((sum, x, k) => sum + x * (eye[k] - a[k]), 0);
    const facing = seen < 0 ? normal.map((x) => -x) : normal;
    const corners = points.map((point, at) => this.corner(point, { place: places?.[at], normal: facing }));
    this.face(...(seen < 0 ? corners.reverse() : corners));
    this.triangles += points.length - 2;
  }
}
const model = (name, build, options = "") => {
  const shape = new Shape();
  build(shape);
  shape.save(join(folder, "art", `${name}.obj`));
  say(`        .asset ${name}_mesh, mesh, file="art/${name}.obj"${options}`);
  show(name, shape.triangles, "triangles");
};
const pair = (make) => [1, -1].forEach(make);

/** Half the length and width of the pitch, and of the grass around it. */
const PITCH = [52.5, 34];
const GRASS = [60, 42];

say("", "; ---- The stadium", "");
for (const [i, j] of [[0, 0], [1, 0], [0, 1], [1, 1]]) {
  // One quarter of the pitch in four pictures, and the others are its mirror images. Their materials are a
  // list of their own, so these names only count from 0 to 3.
  model(`grass_${i}${j}`, (s) => pair((sx) => pair((sz) => {
    const [w, h] = [GRASS[0] / 2, GRASS[1] / 2];
    s.paint(["POST", "NET", "BOARD", "CROWD"][i + 2 * j]).toward([0, 99, 0], [[i, j], [i + 1, j], [i + 1, j + 1], [i, j + 1]].map(([x, z]) => [sx * x * w, 0, sz * z * h]), [[0, 0], [1, 0], [1, 1], [0, 1]]);
  })));
}
model("around", (s) => {
  // The track between the grass and the seats, and the boards along it.
  const [gx, gz] = GRASS;
  const eye = [0, 99, 0];
  s.paint("DIRT");
  pair((side) => {
    s.toward(eye, [[-gx - 11, 0, side * gz], [gx + 11, 0, side * gz], [gx + 11, 0, side * (gz + 9)], [-gx - 11, 0, side * (gz + 9)]]);
    s.toward(eye, [[side * gx, 0, -gz], [side * (gx + 11), 0, -gz], [side * (gx + 11), 0, gz], [side * gx, 0, gz]]);
  });
});
model("boards", (s) => {
  s.paint("BOARD");
  // The picture has two rows with four signs each.
  const board = (a, b, eye, from, row) => {
    const [top, low] = [row / 2 + 0.01, row / 2 + 0.49];
    s.toward(eye, [[a[0], 0, a[1]], [b[0], 0, b[1]], [b[0], 1, b[1]], [a[0], 1, a[1]]], [[from, low], [from + 1, low], [from + 1, top], [from, top]]);
  };
  const [x, z] = [57.5, 39];
  for (let k = 0; k < 4; k++) {
    // The writing reads from the left for whoever looks at it from the pitch.
    board([-54 + k * 27, z], [-27 + k * 27, z], [0, 1, 0], k * 0.25, k % 2);
    board([54 - k * 27, -z], [27 - k * 27, -z], [0, 1, 0], k * 0.25 + 0.5, (k + 1) % 2);
  }
  for (let k = 0; k < 2; k++) pair((side) => {
    board([x, 34 - k * 27], [x, 7 - k * 27], [0, 1, 0], k * 0.25, k % 2);
    board([-x, -34 + k * 27], [-x, -7 + k * 27], [0, 1, 0], k * 0.25 + 0.5, (k + 1) % 2);
  });
});
/** One stand along x, seen from the pitch. The others are the same one turned. */
const stand = (long, tiers, roof) => (s) => {
  const eye = [0, 4, -60];
  s.paint("WALL").toward(eye, [[-long, 0, 0], [long, 0, 0], [long, 1.6, 0], [-long, 1.6, 0]]);
  let [y, z] = [1.6, 0];
  for (let tier = 0; tier < tiers; tier++) {
    const [up, deep] = [7.5 + tier * 2, 13];
    const across = long / 9;
    s.paint("CROWD").toward([0, 60, -40], [[-long, y, z], [long, y, z], [long, y + up, z + deep], [-long, y + up, z + deep]], [[0, 1], [across, 1], [across, 0], [0, 0]]);
    y += up;
    z += deep;
    if (tier + 1 < tiers) {
      s.paint("WALL").toward(eye, [[-long, y - 1.6, z - 2], [long, y - 1.6, z - 2], [long, y + 2.4, z - 2], [-long, y + 2.4, z - 2]]);
      y += 2.4;
      z -= 2;
    }
  }
  s.paint("CONCRETE").toward(eye, [[-long, y, z], [long, y, z], [long, y + 4.5, z], [-long, y + 4.5, z]]);
  if (roof) {
    s.paint("ROOF").toward([0, -90, 0], [[-long, y + 4.5, z], [long, y + 4.5, z], [long, y + 6, z - 17], [-long, y + 6, z - 17]]);
    s.paint("WALL").toward(eye, [[-long, y + 5.4, z - 17], [long, y + 5.4, z - 17], [long, y + 7, z - 17], [-long, y + 7, z - 17]]);
  }
};
model("stand_small", stand(58, 1, false));
model("stand_large", stand(66, 2, true));
model("end_small", stand(40, 1, false));
model("end_large", stand(46, 2, true));

const GOAL = [3.66, 2.44, 2.1];
model("goal", (s) => {
  // The one at larger x. The other is the same one turned.
  const [wide, tall, deep] = GOAL;
  const bar = (a, b, thick) => {
    // A beam with four sides.
    const way = b.map((x, k) => x - a[k]);
    const sides = abs(way[1]) > abs(way[2]) + abs(way[0]) ? [[1, 0, 0], [0, 0, 1]] : abs(way[2]) > abs(way[0]) ? [[1, 0, 0], [0, 1, 0]] : [[0, 1, 0], [0, 0, 1]];
    const spots = [[1, 0], [0, 1], [-1, 0], [0, -1]].map(([p, q]) => [0, 1, 2].map((k) => (sides[0][k] * p + sides[1][k] * q) * thick));
    for (let k = 0; k < 4; k++) {
      const [m, n] = [spots[k], spots[(k + 1) % 4]];
      const points = [a, a, b, b].map((end, at) => end.map((x, i) => x + (at === 0 || at === 3 ? m : n)[i]));
      const eye = [0, 1, 2].map((i) => (a[i] + b[i]) / 2 + (m[i] + n[i]) * 40);
      s.toward(eye, points);
    }
  };
  s.paint("POST");
  pair((side) => bar([0, 0, side * (wide + 0.06)], [0, tall + 0.06, side * (wide + 0.06)], 0.085));
  bar([0, tall + 0.06, -wide - 0.12], [0, tall + 0.06, wide + 0.12], 0.085);
  pair((side) => bar([0.05, tall, side * wide], [deep * 0.5, tall, side * wide], 0.03));
  pair((side) => bar([deep * 0.5, tall, side * wide], [deep, 0, side * wide], 0.03));
});
model("net", (s) => {
  const [wide, tall, deep] = GOAL;
  s.paint("NET");
  const cell = 1.6;
  const eye = [-50, 1, 0];
  s.toward([deep, 99, 0], [[0, tall, -wide], [0, tall, wide], [deep * 0.5, tall, wide], [deep * 0.5, tall, -wide]], [[0, 0], [wide * 2 / cell, 0], [wide * 2 / cell, 0.7], [0, 0.7]]);
  s.toward(eye, [[deep * 0.5, tall, -wide], [deep * 0.5, tall, wide], [deep, 0, wide], [deep, 0, -wide]], [[0, 0], [wide * 2 / cell, 0], [wide * 2 / cell, 1.7], [0, 1.7]]);
  pair((side) => s.toward([1, 1, 0], [[0, 0, side * wide], [0, tall, side * wide], [deep * 0.5, tall, side * wide], [deep, 0, side * wide]], [[0, 1.6], [0, 0], [0.7, 0], [1.3, 1.6]]));
});
model("ball", (s) => {
  // An icosahedron cut finer once. Its 12 old corners are black, which makes the pattern of a ball.
  s.paint("BALL");
  const g = (1 + sqrt(5)) / 2;
  const old = [[-1, g, 0], [1, g, 0], [-1, -g, 0], [1, -g, 0], [0, -1, g], [0, 1, g], [0, -1, -g], [0, 1, -g], [g, 0, -1], [g, 0, 1], [-g, 0, -1], [-g, 0, 1]];
  const ball = (p) => p.map((x) => x / hypot(...p) * 0.11);
  const faces = [[0, 11, 5], [0, 5, 1], [0, 1, 7], [0, 7, 10], [0, 10, 11], [1, 5, 9], [5, 11, 4], [11, 10, 2], [10, 7, 6], [7, 1, 8], [3, 9, 4], [3, 4, 2], [3, 2, 6], [3, 6, 8], [3, 8, 9], [4, 9, 5], [2, 4, 11], [6, 2, 10], [8, 6, 7], [9, 8, 1]];
  const add = (points, colors) => {
    const corners = points.map((p, k) => s.corner(ball(p), { normal: p, color: colors[k] }));
    const [a, b, c] = points;
    const [u, v] = [b, c].map((p) => p.map((x, k) => x - a[k]));
    const way = [u[1] * v[2] - u[2] * v[1], u[2] * v[0] - u[0] * v[2], u[0] * v[1] - u[1] * v[0]];
    s.face(...(way.reduce((sum, x, k) => sum + x * a[k], 0) < 0 ? corners.reverse() : corners));
    s.triangles++;
  };
  const [dark, light] = [[20, 20, 34], [255, 255, 255]];
  for (const face of faces) {
    const [a, b, c] = face.map((k) => old[k]);
    const half = (p, q, t) => p.map((x, k) => x + (q[k] - x) * t);
    const [ab, bc, ca] = [half(a, b, 0.5), half(b, c, 0.5), half(c, a, 0.5)];
    add([a, ab, ca], [dark, light, light]);
    add([b, bc, ab], [dark, light, light]);
    add([c, ca, bc], [dark, light, light]);
    add([ab, bc, ca], [light, light, light]);
  }
});
model("ball_plain", (s) => {
  s.paint("BALL");
  const [dark, light] = [[90, 90, 110], [255, 255, 255]];
  const ring = [0, 1, 2, 3, 4].map((k) => [cos((k / 5) * TURN), 0.1, sin((k / 5) * TURN)]);
  for (const tip of [[0, 1, 0], [0, -1, 0]]) for (let k = 0; k < 5; k++) {
    const points = [tip, ring[k], ring[(k + 1) % 5]];
    const corners = points.map((p, at) => s.corner(p.map((x) => x * 0.115), { normal: p, color: at ? light : (tip[1] > 0 ? light : dark) }));
    s.face(...(tip[1] > 0 ? corners.reverse() : corners));
    s.triangles++;
  }
});
/** Shadows: one from the sun, or four from the lights at night. */
const spread = (s, angle, long, wide) => {
  const [dx, dz] = [sin(angle), cos(angle)];
  const at = (far, side) => [dx * far + dz * side, 0, dz * far - dx * side];
  s.paint("SHADOW").toward([0, 9, 0], [at(-0.12, -wide * 0.7), at(-0.12, wide * 0.7), at(long * 0.75, wide), at(long, wide * 0.4), at(long, -wide * 0.4), at(long * 0.75, -wide)]);
};
model("shadow_day", (s) => spread(s, 0.9, 1.25, 0.19));
model("shadow_night", (s) => [0.62, 2.52, 3.76, 5.66].forEach((angle) => spread(s, angle, 0.95, 0.15)));
model("shadow_ball", (s) => s.paint("SHADOW").toward([0, 9, 0], [0, 1, 2, 3, 4, 5].map((k) => [cos((k / 6) * TURN) * 0.14, 0, sin((k / 6) * TURN) * 0.14])));
model("marker", (s) => {
  // What hangs above the player with the pad: a pyramid on its tip.
  s.paint("POST");
  const top = [[-0.24, 0.42, -0.24], [0.24, 0.42, -0.24], [0.24, 0.42, 0.24], [-0.24, 0.42, 0.24]];
  s.toward([0, 9, 0], top);
  top.forEach((point, k) => s.toward([(point[0] + top[(k + 1) % 4][0]) * 9, 0, (point[2] + top[(k + 1) % 4][2]) * 9], [point, top[(k + 1) % 4], [0, 0, 0]]));
});
model("aim", (s) => {
  // An arrow on the grass, one long, for free kicks and the like.
  s.paint("POST").toward([0, 9, 0], [[-0.09, 0, 0.6], [-0.09, 0, 0.85], [0.09, 0, 0.85], [0.09, 0, 0.6]]);
  s.toward([0, 9, 0], [[-0.26, 0, 0.85], [0, 0, 1.15], [0.26, 0, 0.85]]);
});

// ---- Textures

const picture = (name, width, height, pixels, options) => {
  writeFileSync(join(folder, "art", `${name}.png`), encodePng(width, height, pixels));
  say(`        .asset ${name}, ${options}, file="art/${name}.png"`);
};
/** A color for the console: each channel is one of 32 levels. */
const level = (color) => color && color.map((x) => (Math.round((clamp(x, 0, 255) / 255) * 31) * 255) / 31).map((x) => floor(x));
const texture = (name, width, height, paint, { levels = 5 } = {}) => {
  const pixels = Array.from({ length: width * height }, (_, at) => level(paint((at % width) + 0.5, floor(at / width) + 0.5)));
  picture(name, width, height, pixels, `direct${levels ? `, levels=${levels}` : ""}`);
};

say("", "; ---- Textures", "");
{
  const noise = smooth(11);
  const blades = randomizer(23);
  const LINE = 0.075;
  const [px, pz] = PITCH;
  /** How much of a point is chalk. */
  const chalk = (x, z) => {
    const near = (value, line) => abs(value - line) < LINE;
    if (near(x, 0) && z < pz + LINE) return true;
    if (near(x, px) && z < pz + LINE) return true;
    if (near(z, pz) && x < px + LINE) return true;
    if (abs(hypot(x, z) - 9.15) < LINE || hypot(x, z) < 0.22) return true;
    if (hypot(px - 11 - x, z) < 0.22) return true;
    if (x < px + LINE && ((near(z, 20.16) && x > px - 16.5 - LINE) || (near(x, px - 16.5) && z < 20.16 + LINE))) return true;
    if (x < px + LINE && ((near(z, 9.16) && x > px - 5.5 - LINE) || (near(x, px - 5.5) && z < 9.16 + LINE))) return true;
    if (x < px - 16.5 && abs(hypot(px - 11 - x, z) - 9.15) < LINE) return true;
    return x < px && z < pz && abs(hypot(px - x, pz - z) - 1) < LINE;
  };
  for (const [i, j] of [[0, 0], [1, 0], [0, 1], [1, 1]]) {
    texture(`turf_${i}${j}`, 256, 256, (u, v) => {
      const at = (value, k, half) => ((value / 256 + k) * half) / 2;
      const [x, z] = [at(u, i, GRASS[0]), at(v, j, GRASS[1])];
      const FINE = 5;
      let white = 0;
      for (let a = 0; a < FINE; a++) for (let b = 0; b < FINE; b++) white += chalk(at(u - 0.5 + (a + 0.5) / FINE, i, GRASS[0]), at(v - 0.5 + (b + 0.5) / FINE, j, GRASS[1])) ? 1 : 0;
      // Mown in bands, up and down.
      const band = floor((x + 2.625) / 5.25) % 2;
      const inside = x < px + 1.5 && z < pz + 1.5;
      let green = inside && band ? [66, 134, 44] : inside ? [84, 156, 54] : [70, 138, 46];
      const patch = (noise(x * 0.35, z * 0.35) - 0.5) * 12 + (blades() - 0.5) * 13;
      // The mouth of the goal and the spot are worn.
      const worn = clamp(1.1 - hypot((px - 1.5 - x) / 3.2, z / 4.2)) * 0.5 * noise(x * 2, z * 2);
      green = mix(green.map((c, k) => c + patch * [0.8, 1, 0.5][k]), [146, 132, 78], worn);
      // A thin line covers part of a pixel. Making it a little stronger keeps it visible from afar.
      return mix(green, [246, 250, 240], min(1, (white / FINE / FINE) * 1.35));
    });
  }
}
texture("net_art", 32, 32, (u, v) => {
  const grid = (x) => (x + 1) % 8 < 1.5;
  return grid(u) || grid(v) ? [250, 250, 255] : null;
}, { levels: 0 });
// The same from far away, with ropes so thick that a pixel cannot miss them.
texture("net_far", 32, 32, (u, v) => {
  const grid = (x) => (x + 1) % 8 < 3;
  return grid(u) || grid(v) ? [220, 222, 236] : null;
}, { levels: 0 });
{
  // People on seats: a head and a body each. The second picture has their arms up. The first four colors are the
  // shirts of the home club, which the game changes.
  const colors = [[200, 200, 200], [170, 170, 170], [232, 232, 232], [140, 140, 140], [190, 60, 60], [60, 80, 160], [230, 210, 120], [50, 50, 60], [240, 240, 240], [90, 130, 90], [240, 190, 150], [214, 158, 118], [150, 100, 70], [100, 66, 48], [58, 60, 78], [40, 42, 60], [48, 50, 68]].map(level);
  picture("crowd_colors", colors.length, 1, colors, "palette");
  for (const [name, cheer] of [["crowd_calm", false], ["crowd_cheer", true]]) {
    const random = randomizer(77);
    const pixels = Array.from({ length: 128 * 64 }, (_, at) => colors[(at >> 7) % 8 > 5 ? 14 : (at >> 7) % 16 < 8 ? 15 : 16]);
    const put = (x, y, color) => (pixels[clamp(y, 0, 63) * 128 + ((x + 128) % 128)] = colors[color]);
    for (let row = 0; row < 8; row++) for (let seat = 0; seat < 32; seat++) {
      const [empty, shirt, skin, lift] = [random() < 0.06, random(), random(), random()];
      if (empty) continue;
      const cloth = shirt < 0.66 ? floor(shirt * 6) : 4 + floor((shirt - 0.66) * 17.6);
      const face = 10 + floor(skin * skin * 4);
      const x = seat * 4 + (row % 2) * 2;
      const y = row * 8 + 1 - (cheer && lift < 0.7 ? 1 : 0);
      for (const dx of [0, 1]) for (const dy of [0, 1]) put(x + dx, y + dy, face);
      for (const dx of [-1, 0, 1, 2]) for (const dy of [2, 3, 4]) put(x + dx, y + dy, cloth);
      if (cheer && lift < 0.7) for (const dx of [-1, 2]) for (const dy of [-1, 0, 1]) put(x + dx, y + dy, face);
    }
    picture(name, 128, 64, pixels, "indexed, palette=crowd_colors, levels=4");
  }
}
texture("face_art", 32, 32, (u, v) => {
  // It is multiplied by the color of the skin.
  const x = abs(u - 16);
  const y = v;
  if (x > 3 && x < 7 && y > 7.2 && y < 9) return [70, 60, 60];
  if (x > 3.2 && x < 6.8 && y > 9.8 && y < 12.6) return x > 4.4 && x < 6 ? [30, 30, 40] : [255, 255, 255];
  if (x < 4.2 && y > 20 && y < 21.6) return [170, 90, 90];
  if (x < 3 && y > 21.6 && y < 22.6) return [220, 140, 130];
  if (x > 1 && x < 3 && y > 16.4 && y < 17.6) return [200, 180, 180];
  return [255, 255, 255];
}, { levels: 3 });

// ---- Shirts. Each is drawn in four colors of the club's palette: 1 and 2 are the club's, 3 is the first one in shade.

{
  const stripe = (wide) => (x) => (floor((x + wide / 2) / wide) % 2 ? 2 : 1);
  const PATTERNS = {
    PLAIN: () => 1,
    STRIPES: (x) => stripe(5)(x + 0.5),
    HOOPS: (x, y) => (floor(y / 6) % 2 ? 2 : 1),
    HALVES: (x) => (x < 16 ? 1 : 2),
    SASH: (x, y) => (abs(x - y * 0.85 - 2) < 4.2 ? 2 : 1),
    CENTER: (x) => (abs(x - 16) < 3.6 ? 2 : 1),
    BAND: (x, y) => (y > 9 && y < 16 ? 2 : 1),
    THIN: (x) => (floor(x) % 4 === 0 ? 2 : 1),
    CHECKS: (x, y) => ((floor(x / 5.4) + floor(y / 6)) % 2 ? 2 : 1),
    YOKE: (x, y) => (y < 9 ? 2 : 1),
    SIDES: (x) => (abs(x - 16) > 9 ? 2 : 1),
    TIP: (x, y) => (abs(y - 9 - abs(x - 16) * -0.55 - 5) < 2.4 ? 2 : 1),
  };
  say("", "; ---- Shirts: 32 by 32 for each pattern, in colors 1 and 2 of a palette. 3 is for the collar and the hem.", "");
  const names = Object.keys(PATTERNS);
  say(...names.map((name, at) => `PATTERN_${name} = ${at}`), `PATTERNS = ${names.length}`, "");
  const pixels = names.flatMap((name) => Array.from({ length: 1024 }, (_, at) => {
    const [x, y] = [(at % 32) + 0.5, floor(at / 32) + 0.5];
    return y > 30 || (y < 2.4 && abs(x - 16) < 5) ? 3 : PATTERNS[name](x, y);
  }));
  writeFileSync(join(folder, "art/shirts.bin"), Buffer.from(pixels));
  say('        .asset shirts, data, file="art/shirts.bin"');
  // Numbers for the backs: 16 by 16 each, from 0 on, in color 4.
  const numbers = Array.from({ length: 24 }, (_, number) => {
    const canvas = Array(256).fill(0);
    fonts.draw(canvas, 16, 0, 0, 16, 16, String(number), 1);
    // Drawn larger: each row and column of the 9 by 9 in the middle, stretched over the whole.
    const [left, wide] = number > 9 ? [4, 9] : [5, 6];
    return Array.from({ length: 256 }, (_, at) => {
      const x = floor(left + (((at % 16) + 0.5) / 16) * wide);
      return canvas[(floor((floor(at / 16) / 16) * 7) + 5) * 16 + x] ? 4 : 0;
    });
  });
  writeFileSync(join(folder, "art/numbers.bin"), Buffer.from(numbers.flat()));
  say('        .asset numbers, data, file="art/numbers.bin"');
}

// ---- Letters, crests and signs

fonts({ folder, say, picture });
crests({ folder, say, picture });

{
  // What the boards say. No real brands.
  const signs = [["SLIME COLA", "#d02838", "#ffffff"], ["JAM JAR", "#f8d020", "#3a1a60"], ["GOO MOTORS", "#1838a0", "#ffffff"], ["PRETZEL AIR", "#ffffff", "#c02020"], ["VEROPOLI", "#107840", "#ffffff"], ["WOBBLE", "#201838", "#58e850"], ["SALT BANK", "#e8ecf4", "#204080"], ["GELATO NOVA", "#f07828", "#ffffff"]];
  const { draw } = fonts;
  const canvas = Array(256 * 32).fill(null);
  signs.forEach(([text, back, ink], at) => {
    const [left, top] = [(at % 4) * 64, floor(at / 4) * 16];
    for (let y = 0; y < 16; y++) for (let x = 0; x < 64; x++) canvas[(top + y) * 256 + left + x] = level(rgb(back));
    draw(canvas, 256, left, top, 64, 16, text, level(rgb(ink)));
  });
  texture("board_art", 256, 32, (u, v) => canvas[floor(v) * 256 + floor(u)], { levels: 4 });
}

say("", "; ---- Paints of things, as the models name them", "", ...Object.keys(PAINTS).map((name, at) => `PAINT_${name} = ${at}`), `PAINTS = ${Object.keys(PAINTS).length}`);
writeFileSync(join(folder, "art.asm"), `${written.join("\n")}\n`);
