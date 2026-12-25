// The bodies of the people in games/2/soccer.asm and how they move. Used by draw-soccer.mjs.
//
// A body has 11 parts, which hang on each other. Here all of them hang straight down or stand
// straight up, with a person looking along z, away from the viewer, and their right hand at larger x.
import { writeFileSync } from "node:fs";

const TURN = Math.PI * 2;
const { cos, hypot, sin, round } = Math;

/** Each part with its parent, and where its joint is on a person of 1.8 m who stands. */
export const PARTS = [
  ["PELVIS", "PELVIS", [0, 0.95, 0]],
  ["CHEST", "PELVIS", [0, 1.03, 0]],
  ["HEAD", "CHEST", [0, 1.5, 0]],
  ["LEFT_ARM", "CHEST", [-0.2, 1.43, 0]],
  ["LEFT_HAND", "LEFT_ARM", [-0.23, 1.16, 0]],
  ["RIGHT_ARM", "CHEST", [0.2, 1.43, 0]],
  ["RIGHT_HAND", "RIGHT_ARM", [0.23, 1.16, 0]],
  ["LEFT_LEG", "PELVIS", [-0.1, 0.91, 0]],
  ["LEFT_FOOT", "LEFT_LEG", [-0.105, 0.5, 0]],
  ["RIGHT_LEG", "PELVIS", [0.1, 0.91, 0]],
  ["RIGHT_FOOT", "RIGHT_LEG", [0.105, 0.5, 0]],
];
const part = (name) => PARTS.findIndex(([other]) => other === name);

/** What people are made of. Each person has a material for every one of these. */
export const CLOTHES = ["SHIRT", "SLEEVE", "FOREARM", "HAND", "SHORTS", "SOCK", "BOOT", "SKIN", "HAIR", "FACE", "NUMBER"];

/** Collects the corners of a body, sorted by part, and faces that can join two of them. */
class Body {
  corners = [];
  faces = [];

  corner(name, at, normal, place) {
    const joint = PARTS[part(name)][2];
    const size = hypot(...normal);
    this.corners.push({ name, at, local: at.map((x, k) => x - joint[k]), normal: normal.map((x) => x / size), place });
    return this.corners.length - 1;
  }

  /** A face that looks the way its normals do. */
  face(clothes, ...corners) {
    const [a, b, c] = corners.map((corner) => this.corners[corner]);
    const [u, v] = [b, c].map(({ at }) => at.map((x, k) => x - a.at[k]));
    const way = [u[1] * v[2] - u[2] * v[1], u[2] * v[0] - u[0] * v[2], u[0] * v[1] - u[1] * v[0]];
    const out = corners.reduce((sum, corner) => sum + this.corners[corner].normal.reduce((s, x, k) => s + x * way[k], 0), 0);
    this.faces.push([clothes, out < 0 ? [...corners].reverse() : corners]);
  }

  /**
   * A limb through rings, from the top down. A ring has its part, middle, reach to the side and ahead, and the clothes
   * between it and the next one. One without a reach is a tip.
   */
  limb(sides, turn, rings, { place, frontClothes } = {}) {
    const rows = rings.map(({ on, at: [x, y, z], reach, up = 0 }) => {
      const spot = (px, py) => place?.(px, py);
      if (!reach) return [this.corner(on, [x, y, z], [0, up || 1, 0.001], spot(x, y))];
      return Array.from({ length: sides }, (_, side) => {
        const angle = ((side + turn) / sides) * TURN;
        const [s, c] = [sin(angle), cos(angle)];
        const at = [x + s * reach[0], y + (reach[2] ?? 0) * c, z + c * reach[1]];
        return this.corner(on, at, [s / reach[0] * 0.1, up, c / reach[1] * 0.1], spot(at[0], at[1]));
      });
    });
    for (let row = 1; row < rows.length; row++) {
      const [above, below] = [rows[row - 1], rows[row]];
      const { wears } = rings[row - 1];
      for (let side = 0; side < sides; side++) {
        const pick = [above[side % above.length], above[(side + 1) % above.length], below[(side + 1) % below.length], below[side % below.length]];
        const corners = pick.filter((corner, at) => pick.indexOf(corner) === at);
        const middle = ((side + 0.5 + turn) / sides) * TURN;
        const front = frontClothes?.[row - 1] && cos(middle) > 0.3;
        if (corners.length > 2) this.face(front ? frontClothes[row - 1] : wears, ...corners);
      }
    }
  }

  save(path) {
    const lines = ["# Written by scripts/draw-soccer.mjs. Do not edit by hand."];
    const number = (x) => +x.toFixed(4) + 0;
    const order = [];
    PARTS.forEach(([name]) => {
      lines.push(`o PART_${name}`);
      this.corners.forEach((corner, at) => {
        if (corner.name !== name) return;
        const [x, y, z] = corner.local;
        lines.push(`v ${number(x)} ${number(y)} ${number(-z)}`);
        order[at] = lines.filter((line) => line.startsWith("v ")).length;
      });
    });
    const places = [];
    const spot = ({ place }) => {
      if (!place) return "";
      const text = `vt ${number(place[0])} ${number(1 - place[1])}`;
      if (!places.includes(text)) places.push(text);
      return places.indexOf(text) + 1;
    };
    const normals = [];
    const way = ({ normal: [x, y, z] }) => {
      const text = `vn ${number(x)} ${number(y)} ${number(-z)}`;
      if (!normals.includes(text)) normals.push(text);
      return normals.indexOf(text) + 1;
    };
    const faces = [];
    for (const clothes of CLOTHES) {
      const mine = this.faces.filter(([name]) => name === clothes);
      if (mine.length) faces.push(`usemtl WEAR_${clothes}`);
      for (const [, corners] of mine) {
        const text = corners.map((at) => `${order[at]}/${spot(this.corners[at])}/${way(this.corners[at])}`);
        faces.push(`f ${[text[0], ...text.slice(1).reverse()].join(" ")}`);
      }
    }
    lines.push(...places, ...normals, ...faces);
    writeFileSync(path, `${lines.join("\n")}\n`);
  }

  get triangles() {
    return this.faces.reduce((sum, [, corners]) => sum + corners.length - 2, 0);
  }
}

/** Where a point of a shirt is in its picture. The back has the same picture as the front. */
const cloth = (x, y) => [0.5 + x / 0.56, (1.5 - y) / 0.62];
/** Where a point of a face is in its picture. */
const features = (x, y) => [0.5 + x / 0.24, (1.77 - y) / 0.27];

/** A body with more or fewer faces. 2 is for looking at closely, 1 for a match and 0 for a crowded one. */
export function body(detail) {
  const s = new Body();
  const pick = (...choices) => choices[detail];
  const round = pick(4, 6, 8);
  // From the shoulders down to the hem of the shirt, over the hips and into the shorts.
  s.limb(round, pick(0.5, 0.5, 0.5), [
    ...pick([], [], [{ on: "CHEST", at: [0, 1.53, 0], reach: [0.07, 0.07], up: 0.8, wears: "SHIRT" }]),
    { on: "CHEST", at: [0, 1.5, 0], reach: pick([0.15, 0.1], [0.13, 0.09], [0.15, 0.09]), up: 0.8, wears: "SHIRT" },
    ...pick([], [{ on: "CHEST", at: [0, 1.4, 0], reach: [0.23, 0.13], up: 0.2, wears: "SHIRT" }], [{ on: "CHEST", at: [0, 1.42, 0], reach: [0.22, 0.12], up: 0.25, wears: "SHIRT" }, { on: "CHEST", at: [0, 1.27, 0.005], reach: [0.215, 0.135], wears: "SHIRT" }]),
    { on: "CHEST", at: [0, 1.12, 0], reach: [0.185, 0.12], wears: "SHIRT" },
    { on: "PELVIS", at: [0, 0.93, 0], reach: [0.205, 0.135], up: -0.1, wears: "SHORTS" },
    { on: "PELVIS", at: [0, pick(0.8, 0.82, 0.82), 0], reach: [0.15, 0.1], up: -0.6, wears: "SHORTS" },
  ], { place: cloth });
  // The neck and the head. The hair is the upper part and the back.
  if (detail === 2) {
    s.limb(6, 0.5, [
      { on: "CHEST", at: [0, 1.5, 0], reach: [0.06, 0.06], wears: "SKIN" },
      { on: "HEAD", at: [0, 1.58, 0.005], reach: [0.055, 0.055], wears: "SKIN" },
    ]);
    s.limb(8, 0.5, [
      { on: "HEAD", at: [0, 1.805, -0.005], up: 1, wears: "HAIR" },
      { on: "HEAD", at: [0, 1.785, -0.005], reach: [0.07, 0.085], up: 1, wears: "HAIR" },
      { on: "HEAD", at: [0, 1.735, 0], reach: [0.098, 0.118], up: 0.3, wears: "HAIR" },
      { on: "HEAD", at: [0, 1.67, 0], reach: [0.097, 0.115], wears: "HAIR" },
      { on: "HEAD", at: [0, 1.6, 0.012], reach: [0.082, 0.1], up: -0.2, wears: "SKIN" },
      { on: "HEAD", at: [0, 1.545, 0.03], reach: [0.045, 0.06], up: -0.8, wears: "SKIN" },
      { on: "HEAD", at: [0, 1.54, 0.02], up: -1, wears: "SKIN" },
    ], { place: features, frontClothes: [null, null, "FACE", "FACE", "FACE", null] });
    // A nose and ears.
    const nose = [[0, 1.69, 0.112], [0.018, 1.635, 0.112], [-0.018, 1.635, 0.112], [0, 1.64, 0.14]].map((at) => s.corner("HEAD", at, [at[0] * 20, -0.2, 1]));
    s.face("SKIN", nose[0], nose[1], nose[3]);
    s.face("SKIN", nose[0], nose[3], nose[2]);
    for (const side of [-1, 1]) {
      const ear = [[0.09, 1.69, -0.01], [0.118, 1.69, -0.025], [0.115, 1.64, -0.02], [0.088, 1.635, -0.005]].map(([x, y, z]) => s.corner("HEAD", [x * side, y, z], [side * 0.3, 0, 1]));
      s.face("SKIN", ...ear);
    }
  } else {
    s.limb(pick(4, 5), 0, [
      { on: "HEAD", at: [0, 1.81, 0], up: 1, wears: "HAIR" },
      { on: "HEAD", at: [0, pick(1.72, 1.74), 0], reach: [0.115, 0.13], up: 0.3, wears: pick("SKIN", "HAIR") },
      ...pick([], [{ on: "HEAD", at: [0, 1.64, 0.01], reach: [0.105, 0.12], up: -0.1, wears: "SKIN" }]),
      { on: "CHEST", at: [0, 1.49, 0], ...pick({}, { reach: [0.06, 0.06] }), up: -1, wears: "SKIN" },
    ], { frontClothes: pick([], [null, "SKIN"]) });
  }
  for (const [side, arm, hand, leg, foot] of [[-1, "LEFT_ARM", "LEFT_HAND", "LEFT_LEG", "LEFT_FOOT"], [1, "RIGHT_ARM", "RIGHT_HAND", "RIGHT_LEG", "RIGHT_FOOT"]]) {
    const turn = 0.5;
    s.limb(pick(3, 4, 6), turn, [
      ...pick([], [], [{ on: arm, at: [side * 0.185, 1.485, 0], up: 1, wears: "SLEEVE" }]),
      { on: arm, at: [side * pick(0.2, 0.195, 0.2), pick(1.47, 1.47, 1.45), 0], reach: pick([0.05, 0.06], [0.055, 0.06], [0.062, 0.07]), up: 0.7, wears: "SLEEVE" },
      ...pick([], [], [{ on: arm, at: [side * 0.225, 1.34, 0], reach: [0.062, 0.066], wears: "SLEEVE" }]),
      { on: arm, at: [side * 0.23, 1.22, 0], reach: pick([0.05, 0.05], [0.058, 0.06], [0.064, 0.066]), wears: "FOREARM" },
      { on: hand, at: [side * 0.235, 1.12, 0], reach: [0.042, 0.045], wears: pick("HAND", "FOREARM", "FOREARM") },
      ...pick([], [{ on: hand, at: [side * 0.235, 0.96, 0], reach: [0.034, 0.038], wears: "HAND" }], [{ on: hand, at: [side * 0.235, 0.95, 0], reach: [0.028, 0.032], wears: "HAND" }, { on: hand, at: [side * 0.235, 0.89, 0.005], reach: [0.026, 0.045], wears: "HAND" }]),
      { on: hand, at: [side * 0.235, 0.83, 0.005], up: -1, wears: "HAND" },
    ]);
    s.limb(pick(3, 4, 6), turn, [
      { on: "PELVIS", at: [side * 0.1, 0.92, 0], reach: [0.095, 0.115], up: 0.1, wears: "SHORTS" },
      { on: leg, at: [side * 0.11, 0.63, 0], reach: pick([0.09, 0.1], [0.095, 0.105], [0.105, 0.115]), wears: "SKIN" },
      ...pick([], [], [{ on: leg, at: [side * 0.108, 0.63, 0], reach: [0.075, 0.085], wears: "SKIN" }]),
      { on: foot, at: [side * 0.106, 0.48, 0.008], reach: [0.058, 0.066], wears: pick("SOCK", "SOCK", "SKIN") },
      ...pick([], [], [{ on: foot, at: [side * 0.106, 0.42, 0.006], reach: [0.054, 0.06], wears: "SOCK" }, { on: foot, at: [side * 0.106, 0.33, -0.012], reach: [0.058, 0.068], wears: "SOCK" }]),
      { on: foot, at: [side * 0.106, 0.1, -0.01], reach: [0.036, 0.042], wears: "BOOT" },
    ]);
    // The boot: a wedge.
    const x = side * 0.106;
    const [wide, up, tip] = [0.048, 0.11, pick(0.17, 0.18, 0.19)];
    const spots = [[-wide, 0.0, -0.075], [wide, 0.0, -0.075], [wide * 0.8, 0.0, tip], [-wide * 0.8, 0.0, tip], [-wide * 0.8, up, -0.06], [wide * 0.8, up, -0.06], [wide * 0.7, 0.05, tip], [-wide * 0.7, 0.05, tip]];
    const c = spots.map(([a, y, z]) => s.corner(foot, [x + a, y, z], [a * 10, y ? 0.7 : -0.7, z > 0 ? 0.5 : -0.5]));
    s.face("BOOT", c[4], c[5], c[6], c[7]);
    s.face("BOOT", c[1], c[5], c[6], c[2]);
    s.face("BOOT", c[0], c[4], c[7], c[3]);
    if (detail) s.face("BOOT", c[2], c[6], c[7], c[3]);
    if (detail) s.face("BOOT", c[0], c[1], c[5], c[4]);
    if (detail === 2) s.face("BOOT", c[0], c[1], c[2], c[3]);
  }
  if (detail === 2) {
    // The number on the back.
    const spots = [[-0.12, 1.42, 0, 0], [0.12, 1.42, 1, 0], [0.12, 1.16, 1, 1], [-0.12, 1.16, 0, 1]];
    s.face("NUMBER", ...spots.map(([x, y, u, v]) => s.corner("CHEST", [x, y, -0.139], [0, 0, -1], [u, v])));
  }
  return s;
}

// ---- Moves

/** Everything that a pose can say, in degrees, and 0 for what it leaves out:
 *
 * | Name | Meaning |
 * |---|---|
 * | `up` | How much higher the hips are than when standing, in meters |
 * | `pitch`, `yaw`, `roll` | Turns the whole body: back, right and right |
 * | `lean`, `twist`, `bend` | The same for the chest, but `lean` is forward |
 * | `nod`, `look` | The head: down, right |
 * | `la`, `ra` | Left and right arm: forward, out, and the elbow's bend |
 * | `ll`, `rl` | Left and right leg: forward, out, and the knee's bend |
 */
const NAMES = ["up", "pitch", "yaw", "roll", "lean", "twist", "bend", "nod", "look"];
const LIMBS = ["la", "ra", "ll", "rl"];
const full = (pose) => ({
  ...Object.fromEntries(NAMES.map((name) => [name, pose[name] ?? 0])),
  ...Object.fromEntries(LIMBS.map((name) => [name, [0, 1, 2].map((k) => pose[name]?.[k] ?? 0)])),
});
const blend = (a, b, t) => ({
  ...Object.fromEntries(NAMES.map((name) => [name, a[name] + (b[name] - a[name]) * t])),
  ...Object.fromEntries(LIMBS.map((name) => [name, a[name].map((x, k) => x + (b[name][k] - x) * t)])),
});
/** The same with left and right the other way round. */
const mirrored = (pose) => {
  const { yaw, roll, twist, bend, look, la, ra, ll, rl } = pose;
  return { ...pose, yaw: -yaw, roll: -roll, twist: -twist, bend: -bend, look: -look, la: ra, ra: la, ll: rl, rl: ll };
};
/** Frames, one for every second frame of the game, through poses with their times in frames of the game. */
const through = (...keys) => {
  const last = keys.at(-1)[0];
  return Array.from({ length: Math.floor(last / 2) + 1 }, (_, frame) => {
    const time = frame * 2;
    const next = Math.max(1, keys.findIndex(([at]) => at >= time));
    const [[from, a], [to, b]] = [keys[next - 1], keys[next]];
    const t = (time - from) / (to - from);
    return blend(full(a), full(b), t * t * (3 - 2 * t));
  });
};

/** 16 frames of a step with each leg. */
const gait = ({ reach, back, lift, lean, arms, elbow, bob, sink, out = 2, sway = 4 }) => {
  const curve = (points) => (phase) => {
    const t = ((phase % 1) + 1) % 1;
    const next = points.findIndex(([at]) => at > t);
    const [a, b] = [points[(next < 0 ? points.length : next) - 1], next < 0 ? [1, points[0][1]] : points[next]];
    const k = (t - a[0]) / (b[0] - a[0]);
    return a[1] + (b[1] - a[1]) * k * k * (3 - 2 * k);
  };
  // 0 is when the foot meets the ground.
  const thigh = curve([[0, reach], [0.18, reach * 0.35], [0.38, -back], [0.5, -back * 0.7], [0.72, reach * 0.75], [0.88, reach * 1.15]]);
  const knee = curve([[0, lift * 0.12], [0.14, lift * 0.3], [0.36, lift * 0.12], [0.62, lift], [0.76, lift * 0.75], [0.93, lift * 0.1]]);
  return Array.from({ length: 16 }, (_, frame) => {
    const t = frame / 16;
    const swing = cos(TURN * (t + 0.02));
    return full({
      up: -sink + bob * -cos(2 * TURN * (t - 0.12)), lean, twist: sway * swing, yaw: -sway * 0.6 * swing, nod: -lean * 0.6,
      ll: [thigh(t), out, knee(t)], rl: [thigh(t + 0.5), out, knee(t + 0.5)],
      la: [-arms * swing - 5, 8, elbow + swing * -10], ra: [arms * swing - 5, 8, elbow + swing * 10],
    });
  });
};

const STAND = { up: -0.01, lean: 3, nod: 4, la: [2, 9, 14], ra: [2, 9, 14], ll: [2, 4, 5], rl: [2, 4, 5] };
const READY = { up: -0.12, lean: 22, nod: -12, la: [22, 30, 55], ra: [22, 30, 55], ll: [32, 11, 52], rl: [32, 11, 52] };
const RUNNING = { up: -0.03, lean: 10, la: [-30, 12, 70], ra: [30, 12, 70], ll: [25, 3, 20], rl: [-20, 3, 40] };
/** Lying on the front, the back and the right side. */
const FRONT = { up: -0.8, pitch: -86, la: [150, 30, 40], ra: [140, 35, 50], ll: [-4, 8, 8], rl: [2, 8, 20], nod: -30 };
const BACK = { up: -0.8, pitch: 84, la: [20, 60, 30], ra: [30, 50, 40], ll: [20, 10, 50], rl: [5, 10, 12], nod: 15 };
const DOWN = { up: -0.42, lean: 45, nod: -20, la: [40, 10, 10], ra: [40, 14, 10], ll: [80, 6, 110], rl: [-5, 6, 85] };

/** Each move with its poses, for the right foot or side. The first ones repeat, and go on with the distance. */
export const MOVES = {
  STAND: [...Array(16)].map((_, k) => blend(full(STAND), full({ ...STAND, up: -0.016, lean: 5, la: [3, 11, 16], ra: [3, 11, 16] }), 0.5 - 0.5 * cos((k / 16) * TURN))),
  WALK: gait({ reach: 24, back: 20, lift: 48, lean: 3, arms: 20, elbow: 22, bob: 0.012, sink: 0.02 }),
  JOG: gait({ reach: 34, back: 26, lift: 82, lean: 8, arms: 32, elbow: 75, bob: 0.03, sink: 0.035 }),
  SPRINT: gait({ reach: 52, back: 38, lift: 112, lean: 15, arms: 52, elbow: 92, bob: 0.035, sink: 0.05, sway: 8 }),
  // Facing the play while moving to a side or back.
  SHUFFLE: [...Array(16)].map((_, k) => {
    const wave = sin((k / 16) * TURN);
    return full({ ...READY, up: -0.08 + 0.02 * abs2(wave), ll: [22, 10 + 12 * wave, 42 - 14 * wave], rl: [22, 10 - 12 * wave, 42 + 14 * wave] });
  }),
  READY: [...Array(16)].map((_, k) => blend(full(READY), full({ ...READY, up: -0.14, la: [26, 34, 60], ra: [26, 34, 60] }), 0.5 - 0.5 * cos((k / 8) * TURN))),
};
function abs2(x) {
  return Math.abs(x);
}

/** Moves that happen once. The ball leaves in the frame that `at` gives. `both` makes a mirrored one too. */
export const ACTIONS = {
  PASS: { both: true, at: 8, keys: [[0, RUNNING], [5, { up: -0.03, lean: 6, twist: -12, la: [35, 25, 40], ra: [-30, 20, 40], ll: [8, 3, 16], rl: [-32, 4, 62] }], [8, { up: -0.03, lean: 10, twist: 6, la: [10, 35, 35], ra: [10, 25, 40], ll: [-2, 3, 14], rl: [18, 2, 16] }], [13, { up: -0.02, lean: 6, twist: 16, la: [-20, 30, 40], ra: [30, 20, 45], ll: [-12, 3, 12], rl: [42, -4, 18] }], [22, RUNNING]] },
  SHOOT: { both: true, at: 10, keys: [[0, RUNNING], [6, { up: -0.05, lean: -8, twist: -26, bend: -6, la: [62, 48, 25], ra: [-45, 38, 35], ll: [22, 5, 22], rl: [-52, 9, 108] }], [10, { up: -0.05, lean: 16, twist: 12, nod: 14, la: [10, 58, 25], ra: [-5, 42, 40], ll: [-3, 4, 16], rl: [24, 3, 14] }], [16, { up: 0.02, lean: 12, twist: 34, la: [-38, 42, 35], ra: [44, 32, 40], ll: [-18, 4, 10], rl: [82, -8, 12] }], [30, RUNNING]] },
  LOB: { both: true, at: 10, keys: [[0, RUNNING], [6, { up: -0.05, lean: -12, twist: -30, bend: -10, la: [50, 60, 15], ra: [-40, 45, 30], ll: [20, 8, 18], rl: [-46, 16, 88] }], [10, { up: -0.05, lean: -12, twist: 14, bend: -10, la: [0, 72, 15], ra: [0, 45, 35], ll: [2, 8, 14], rl: [32, 8, 8] }], [16, { up: 0.0, lean: -4, twist: 38, la: [-34, 55, 25], ra: [34, 35, 40], ll: [-12, 4, 12], rl: [74, -14, 10] }], [30, RUNNING]] },
  HEAD: { at: 10, keys: [[0, RUNNING], [5, { up: -0.14, lean: 12, la: [-40, 25, 50], ra: [-40, 25, 50], ll: [34, 4, 66], rl: [28, 4, 60] }], [8, { up: 0.02, lean: -22, nod: -24, la: [70, 50, 70], ra: [70, 50, 70], ll: [-18, 6, 44], rl: [-12, 6, 60] }], [12, { up: 0.02, lean: 26, nod: 16, la: [-10, 48, 60], ra: [-10, 48, 60], ll: [16, 6, 26], rl: [10, 6, 34] }], [24, { up: -0.12, lean: 14, la: [10, 34, 50], ra: [10, 34, 50], ll: [30, 6, 56], rl: [30, 6, 56] }], [32, STAND]] },
  TACKLE: { both: true, at: 8, keys: [[0, RUNNING], [8, { up: -0.16, lean: 18, twist: 14, la: [20, 58, 30], ra: [-30, 44, 40], ll: [6, 5, 60], rl: [58, 4, 18] }], [15, { up: -0.17, lean: 22, twist: 18, la: [10, 54, 30], ra: [-20, 44, 40], ll: [-8, 5, 54], rl: [50, 0, 14] }], [28, RUNNING]] },
  SLIDE: { both: true, at: 12, keys: [[0, RUNNING], [8, { up: -0.56, pitch: 42, lean: 10, la: [-60, 40, 10], ra: [30, 60, 20], ll: [40, 8, 100], rl: [66, 2, 12], nod: 30 }], [16, { up: -0.78, pitch: 62, roll: -12, lean: 16, la: [-70, 35, 6], ra: [30, 68, 20], ll: [36, 14, 108], rl: [40, 0, 4], nod: 40 }], [36, { up: -0.78, pitch: 58, roll: -10, lean: 22, la: [-70, 30, 4], ra: [40, 50, 30], ll: [40, 14, 110], rl: [36, 0, 8], nod: 36 }], [48, DOWN], [60, STAND]] },
  FALL: { at: 0, keys: [[0, RUNNING], [8, { up: -0.3, pitch: -40, lean: 14, la: [95, 30, 30], ra: [110, 30, 30], ll: [-30, 6, 50], rl: [-14, 6, 80] }], [16, FRONT], [44, { ...FRONT, roll: 14 }], [62, DOWN], [80, STAND]] },
  STUMBLE: { at: 0, keys: [[0, RUNNING], [6, { up: -0.14, lean: 42, la: [40, 60, 30], ra: [-20, 70, 30], ll: [52, 6, 60], rl: [-30, 6, 60] }], [16, { up: -0.1, lean: 28, la: [-20, 50, 40], ra: [40, 50, 40], ll: [-20, 6, 60], rl: [48, 6, 50] }], [28, RUNNING]] },
  THROW: { at: 18, keys: [[0, { ...STAND, la: [165, 6, 45], ra: [165, 6, 45], lean: 0 }], [11, { up: -0.03, lean: -24, nod: -6, la: [172, 4, 85], ra: [172, 4, 85], ll: [14, 6, 14], rl: [-14, 6, 18] }], [18, { up: -0.01, lean: 16, la: [130, 6, 22], ra: [130, 6, 22], ll: [10, 6, 6], rl: [-18, 6, 22] }], [26, { up: -0.02, lean: 26, la: [64, 8, 14], ra: [64, 8, 14], ll: [12, 6, 10], rl: [-20, 6, 26] }], [40, STAND]] },
  HOLD_UP: { at: 0, keys: [[0, { ...STAND, la: [165, 6, 45], ra: [165, 6, 45], lean: 0 }], [2, { ...STAND, la: [165, 6, 45], ra: [165, 6, 45], lean: 0 }]] },
  // The keeper's. A dive to the right turns the body on its side in the air.
  DIVE: { both: true, at: 0, keys: [[0, READY], [6, { up: -0.2, roll: 24, lean: 8, bend: 16, la: [110, 20, 30], ra: [120, 40, 20], ll: [18, 26, 20], rl: [44, 4, 70] }], [14, { up: -0.12, roll: 72, bend: 8, la: [172, -8, 10], ra: [176, 14, 6], ll: [8, 14, 16], rl: [26, 2, 40] }], [26, { up: -0.62, roll: 86, la: [170, -8, 14], ra: [174, 10, 10], ll: [14, 12, 24], rl: [26, 2, 44] }], [48, { up: -0.78, roll: 90, la: [120, -6, 40], ra: [130, 6, 40], ll: [22, 10, 40], rl: [34, 2, 60] }], [66, DOWN], [80, READY]] },
  DIVE_LOW: { both: true, at: 0, keys: [[0, READY], [7, { up: -0.5, roll: 42, lean: 12, la: [90, 10, 20], ra: [100, 20, 10], ll: [10, 24, 26], rl: [56, 4, 96] }], [16, { up: -0.78, roll: 82, la: [150, -8, 10], ra: [160, 4, 6], ll: [6, 14, 18], rl: [30, 2, 60] }], [44, { up: -0.79, roll: 88, la: [100, -6, 50], ra: [110, 4, 50], ll: [22, 10, 40], rl: [34, 2, 60] }], [60, DOWN], [74, READY]] },
  CATCH: { at: 0, keys: [[0, READY], [6, { up: -0.06, lean: 4, la: [112, 4, 24], ra: [112, 4, 24], ll: [10, 6, 16], rl: [10, 6, 16] }], [14, { up: -0.1, lean: 18, la: [58, -4, 88], ra: [58, -4, 88], ll: [22, 6, 36], rl: [22, 6, 36] }], [26, { up: -0.04, lean: 12, la: [48, -6, 96], ra: [48, -6, 96], ll: [8, 5, 14], rl: [8, 5, 14] }]] },
  LEAP: { at: 0, keys: [[0, READY], [6, { up: -0.24, lean: 20, la: [60, 14, 60], ra: [60, 14, 60], ll: [50, 8, 88], rl: [44, 8, 80] }], [12, { up: 0.02, lean: -6, nod: -20, la: [174, 2, 14], ra: [174, 2, 14], ll: [6, 4, 20], rl: [40, 4, 80] }], [24, { up: 0, lean: 6, la: [120, 0, 60], ra: [120, 0, 60], ll: [10, 5, 30], rl: [26, 5, 50] }], [36, { up: -0.1, lean: 14, la: [52, -6, 94], ra: [52, -6, 94], ll: [24, 6, 44], rl: [24, 6, 44] }]] },
  HOLD: { at: 0, keys: [[0, { up: -0.02, lean: 8, la: [44, -6, 98], ra: [44, -6, 98], ll: [4, 5, 9], rl: [4, 5, 9] }], [2, { up: -0.02, lean: 8, la: [44, -6, 98], ra: [44, -6, 98], ll: [4, 5, 9], rl: [4, 5, 9] }]] },
  ROLL: { at: 16, keys: [[0, { up: -0.02, lean: 8, la: [44, -6, 98], ra: [44, -6, 98], ll: [4, 5, 9], rl: [4, 5, 9] }], [9, { up: -0.1, lean: 14, twist: 26, la: [50, 20, 30], ra: [-62, 14, 10], ll: [30, 4, 30], rl: [-14, 4, 26] }], [16, { up: -0.34, lean: 44, twist: -6, la: [-20, 30, 30], ra: [34, 6, 6], ll: [66, 4, 82], rl: [-26, 4, 60] }], [24, { up: -0.28, lean: 30, twist: -16, la: [-30, 30, 30], ra: [84, 4, 10], ll: [54, 4, 66], rl: [-22, 4, 50] }], [40, STAND]] },
  // After the whistle.
  ARMS_OUT: { at: 0, keys: [[0, RUNNING], [12, { up: -0.03, lean: 12, bend: 14, la: [10, 92, 4], ra: [10, 92, 4], ll: [40, 3, 60], rl: [-24, 3, 40] }], [24, { up: -0.03, lean: 12, bend: -14, la: [10, 92, 4], ra: [10, 92, 4], ll: [-24, 3, 40], rl: [40, 3, 60] }], [36, { up: -0.03, lean: 12, bend: 14, la: [10, 92, 4], ra: [10, 92, 4], ll: [40, 3, 60], rl: [-24, 3, 40] }]] },
  FIST: { at: 0, keys: [[0, STAND], [10, { up: -0.16, lean: 24, la: [-20, 16, 100], ra: [-34, 16, 110], ll: [34, 8, 62], rl: [28, 8, 56] }], [18, { up: 0.06, lean: -10, nod: -16, la: [20, 20, 110], ra: [168, 8, 34], ll: [-10, 6, 26], rl: [24, 6, 62] }], [30, { up: -0.1, lean: 16, la: [-10, 16, 100], ra: [100, 14, 100], ll: [26, 8, 46], rl: [24, 8, 44] }], [40, { up: 0.05, lean: -8, nod: -14, la: [20, 20, 110], ra: [170, 8, 30], ll: [24, 6, 62], rl: [-10, 6, 26] }], [56, STAND]] },
  KNEES: { at: 0, keys: [[0, RUNNING], [10, { up: -0.4, lean: -8, la: [30, 60, 30], ra: [30, 60, 30], ll: [20, 8, 90], rl: [20, 8, 90] }], [18, { up: -0.52, pitch: 14, lean: -6, nod: -14, la: [40, 74, 80], ra: [40, 74, 80], ll: [22, 10, 118], rl: [22, 10, 118] }], [54, { up: -0.52, pitch: 10, nod: -20, la: [130, 50, 40], ra: [130, 50, 40], ll: [20, 10, 114], rl: [20, 10, 114] }], [90, { up: -0.52, pitch: 4, nod: 10, la: [60, 60, 90], ra: [60, 60, 90], ll: [12, 10, 108], rl: [12, 10, 108] }]] },
  SAD: { at: 0, keys: [[0, STAND], [16, { up: -0.03, lean: 14, nod: 30, la: [110, 40, 138], ra: [110, 40, 138], ll: [6, 7, 10], rl: [4, 7, 8] }], [56, { up: -0.03, lean: 20, nod: 34, la: [106, 38, 140], ra: [106, 38, 140], ll: [6, 7, 10], rl: [4, 7, 8] }], [80, { up: -0.06, lean: 38, nod: 20, la: [10, 34, 80], ra: [10, 34, 80], ll: [16, 8, 24], rl: [16, 8, 24] }]] },
  // The referee's.
  POINT: { at: 0, keys: [[0, STAND], [10, { ...STAND, ra: [92, 10, 4], la: [70, 20, 130] }], [50, { ...STAND, ra: [92, 10, 4], la: [70, 20, 130] }], [64, STAND]] },
  CARD: { at: 0, keys: [[0, STAND], [12, { ...STAND, ra: [40, 0, 120] }], [24, { ...STAND, ra: [165, 6, 8], lean: -2 }], [70, { ...STAND, ra: [165, 6, 8], lean: -2 }], [84, STAND]] },
};

/** The clips in the order of their numbers: a name, frames, and when the ball leaves. */
export function clips() {
  const list = Object.entries(MOVES).map(([name, frames]) => ({ name, frames, at: 0 }));
  for (const [name, { both, at, keys }] of Object.entries(ACTIONS)) {
    const frames = through(...keys);
    list.push({ name, frames, at });
    if (both) list.push({ name: `${name}_LEFT`, frames: frames.map(mirrored), at });
  }
  return list;
}

/** A frame as words: how high the hips are in millimeters, and then three angles for each part. */
export function words(pose) {
  const { up, pitch, yaw, roll, lean, twist, bend, nod, look, la, ra, ll, rl } = pose;
  // A joint that bends is a second part, which only turns around x.
  const arm = ([ahead, out, elbow], side) => [[ahead, 0, -side * out], [elbow, 0, 0]];
  const leg = ([ahead, out, knee], side) => [[ahead, 0, -side * out], [-knee, 0, 0]];
  const angles = [[pitch, yaw, roll], [-lean, twist, bend], [-nod, look, 0], ...arm(la, -1), ...arm(ra, 1), ...leg(ll, -1), ...leg(rl, 1)];
  return [round((PARTS[0][2][1] + up) * 1000), ...angles.flat().map((x) => round((x / 360) * 65536) & 0xffff)];
}
