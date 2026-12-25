// Draws the art for games/2/miri.asm. Usage: node scripts/draw-miri.mjs [folder]
//
// Writes PNG files to games/2/miri/art, and games/2/miri/art.asm, which declares them along with
// their palettes and says where Miri's hair hangs from in each pose. A test checks that they match
// this script.
//
// Miri is a skeleton: each pose below is a set of angles, and `miri` paints her over it.
import { mkdirSync, writeFileSync } from "node:fs";
import { join } from "node:path";
import { fileURLToPath } from "node:url";
import { Canvas, both, box, chooseColors, clamp, fit, line, mix, oval, poly, rgb, round, sag } from "./galaxy-paint.mjs";
import { encodePng } from "./png.mjs";

const folder = process.argv[2] ?? fileURLToPath(new URL("../games/2/miri", import.meta.url));
mkdirSync(join(folder, "art"), { recursive: true });

const FINE = 5;
const DARK = "#120c38";
const WHITE = "#f4fff8";
const SKIN = "#5ce4bc";
const SKIN_DARK = "#2ca8a4";
const HAIR = "#1cacb8";
const HAIR_LIGHT = "#5ce8dc";
const HAIR_DARK = "#1c6ca4";
const VIOLET = "#7c44dc";
const SHIRT = "#2c2058";
const PINK = "#f45cd0";
const YELLOW = "#ffd84c";
const EYE = "#5420b0";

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

// ---- Miri, who looks to the right

const SIZE = 56;
const FEET = 53; // the line that she stands on, and the wheels of her blades with her

/** The point this far from another. 0 degrees is straight down, and 90 is ahead. */
const reach = ([x, y], degrees, length) => [x + Math.sin((degrees * Math.PI) / 180) * length, y + Math.cos((degrees * Math.PI) / 180) * length];

// Angles in degrees: `lean` of her back, and for each limb the upper and the lower half. `near` ones
// are on the side of the viewer. `lift` is how far above the ground her lowest foot is.
const run = [
  { near: [42, 8], far: [-22, -72], arms: [[-50, 30], [48, 120]] },
  { near: [22, -4], far: [-6, -92], arms: [[-34, 46], [30, 104]] },
  { near: [-6, -26], far: [30, -64], arms: [[-8, 70], [4, 84]] },
  { near: [-26, -48], far: [50, -12], arms: [[24, 100], [-26, 56]], lift: 2 },
  { near: [-22, -72], far: [42, 8], arms: [[48, 120], [-50, 30]] },
  { near: [-6, -92], far: [22, -4], arms: [[30, 104], [-34, 46]] },
  { near: [30, -64], far: [-6, -26], arms: [[4, 84], [-8, 70]] },
  { near: [50, -12], far: [-26, -48], arms: [[-26, 56], [24, 100]], lift: 2 },
].map((pose) => ({ lean: 12, ...pose }));
const POSES = {
  idle: [
    { near: [6, 0], far: [-8, -6], arms: [[-14, 14], [16, 30]] },
    { near: [9, -3], far: [-11, -3], arms: [[-18, 14], [20, 30]] },
  ],
  // What she does when nobody plays: she sits down, looks around, and blinks.
  sit: [
    { lean: -8, near: [88, 62], far: [80, 74], arms: [[-34, -14], [30, 50]] },
    { lean: -3, near: [88, 72], far: [80, 62], arms: [[-30, -12], [34, 54]] },
    { lean: 4, near: [88, 62], far: [80, 74], arms: [[-28, -8], [38, 58]], smile: 1 },
    { lean: -3, near: [88, 72], far: [80, 62], arms: [[-30, -12], [34, 54]], blink: 1 },
  ],
  run,
  rise: [{ lean: 4, near: [48, -30], far: [-8, -40], arms: [[-130, -160], [120, 160]], lift: 2, smile: 1 }],
  fall: [{ lean: -4, near: [24, 4], far: [-22, -40], arms: [[-110, -130], [105, 130]], lift: 2 }],
  // The same on her blades: she rolls a little to and fro, with her hands on her hips.
  rock: [
    { blades: 1, lean: 5, near: [16, 2], far: [-12, -16], arms: [[-52, 38], [50, -34]], smile: 1 },
    { blades: 1, lean: 0, near: [4, -6], far: [-2, -10], arms: [[-52, 38], [50, -34]], smile: 1 },
    { blades: 1, lean: -5, near: [-6, -14], far: [14, 2], arms: [[-52, 38], [50, -34]], smile: 1 },
    { blades: 1, lean: 0, near: [4, -6], far: [-2, -10], arms: [[-52, 38], [50, -34]], smile: 1, blink: 1 },
  ],
  // On her hands, which the game turns upside down: first with her blades and then without. Slime stretches.
  hands: [
    { blades: 1, lean: 0, near: [24, -30], far: [-20, -34], arms: [[-138, -178], [138, 178]], stretch: 2.5, smile: 1 },
    { blades: 1, lean: 0, near: [-16, -40], far: [28, -20], arms: [[-138, -178], [138, 178]], stretch: 2.5, smile: 1 },
    { lean: 0, near: [24, -30], far: [-20, -34], arms: [[-138, -178], [138, 178]], stretch: 2.5, smile: 1 },
    { lean: 0, near: [-16, -40], far: [28, -20], arms: [[-138, -178], [138, 178]], stretch: 2.5, smile: 1, blink: 1 },
  ],
  glide: [
    { blades: 1, lean: 20, near: [38, -20], far: [14, -48], arms: [[-50, -30], [40, 80]] },
    { blades: 1, lean: 22, near: [42, -22], far: [10, -52], arms: [[-56, -36], [44, 84]] },
  ],
  push: [
    { blades: 1, lean: 24, near: [44, -10], far: [-34, -46], arms: [[-60, -30], [60, 110]] },
    { blades: 1, lean: 28, near: [48, -14], far: [-50, -66], arms: [[-74, -40], [74, 120]] },
    { blades: 1, lean: 24, near: [-34, -46], far: [44, -10], arms: [[60, 110], [-60, -30]] },
    { blades: 1, lean: 28, near: [-50, -66], far: [48, -14], arms: [[74, 120], [-74, -40]] },
  ],
  brake: [{ blades: 1, lean: -16, near: [40, 20], far: [22, -10], arms: [[-70, -50], [70, 60]] }],
  leap: [{ blades: 1, lean: 8, near: [58, -40], far: [-20, -70], arms: [[-120, -140], [110, 150]], lift: 2, smile: 1 }],
  grind: [{ blades: 1, lean: 10, near: [52, -12], far: [-30, 14], arms: [[-96, -110], [92, 104]], smile: 1 }],
  tuck: [{ blades: 1, lean: 48, near: [104, -44], far: [92, -56], arms: [[52, 14], [60, 20]], lift: 7, smile: 1 }],
  grab: [{ blades: 1, lean: 34, near: [96, -30], far: [70, -60], arms: [[24, 40], [-120, -140]], lift: 5, smile: 1 }],
  spin: [{ blades: 1, lean: 0, near: [14, -16], far: [-10, -30], arms: [[-30, 60], [30, -60]], lift: 3, smile: 1 }],
  splat: [{ blades: 1, lean: 84, near: [-70, -96], far: [-84, -60], arms: [[60, 100], [80, 92]], hurt: 1, drop: 5 }],
  hurt: [{ lean: -26, near: [44, 20], far: [20, 40], arms: [[70, 100], [100, 120]], hurt: 1, lift: 3 }],
};

const UPPER_LEG = 7;
const LOWER_LEG = 7;
const BACK = 9;

/** Paint a pose, and return where the ends of her hair hang from, as steps from the middle of the image. */
function miri(c, { lean = 0, near, far, arms, blades = 0, lift = 0, drop = 0, smile = 0, hurt = 0, blink = 0, stretch = 1 }) {
  const leg = ([upper, lower]) => {
    const knee = reach([0, 0], upper, UPPER_LEG);
    return [[0, 0], knee, reach(knee, lower, LOWER_LEG)];
  };
  const legs = [near, far].map(leg);
  const sole = blades ? 5.4 : 2.6;
  const low = Math.max(...legs.map((points) => points[2][1]));
  const hip = [27 - lean * 0.06, FEET - lift - sole - low + drop];
  const neck = reach(hip, 180 - lean, BACK);
  const head = reach(neck, 180 - lean * 0.45, 8.4);
  const at = ([x, y]) => [x + hip[0], y + hip[1]];

  const drawLeg = (points, dark) => {
    const [top, knee, foot] = points.map(at);
    c.fill(line(5, top, knee), dark ? SKIN_DARK : SKIN).fill(line(4.4, knee, foot), dark ? SKIN_DARK : SKIN);
    c.fill(line(5.6, top, mix([...top, 0], [...knee, 0], 0.55)), dark ? "#4c2ca0" : VIOLET); // her shorts
    // The shoe points along the sole, a little less than her shin does.
    const tilt = (Math.atan2(foot[0] - knee[0], foot[1] - knee[1]) * 180) / Math.PI * 0.4;
    const [heel, toe] = [reach(foot, tilt - 90, 1.8), reach(foot, tilt + 90, 4)];
    c.fill(line(4.6, heel, toe), dark ? "#a83c98" : PINK);
    c.fill(line(1.2, reach(heel, tilt, 1.8), reach(toe, tilt, 1.8)), WHITE);
    if (!blades) return;
    for (const t of [0, 0.5, 1]) {
      const wheel = reach([heel[0] + (toe[0] - heel[0]) * t, heel[1] + (toe[1] - heel[1]) * t], tilt, 3.9);
      c.fill(oval(...wheel, 1.6), dark ? "#c89c30" : YELLOW);
    }
  };
  const shoulder = reach(hip, 180 - lean, BACK - 1.6);
  const drawArm = ([upper, lower], dark) => {
    const elbow = reach(shoulder, upper, 6 * stretch);
    c.fill(line(3.4, shoulder, elbow, reach(elbow, lower, 6.4 * stretch)), dark ? SKIN_DARK : SKIN);
    c.fill(line(4.8, shoulder, reach(shoulder, upper, 2.6)), dark ? "#1c1440" : SHIRT);
  };

  drawArm(arms[1], true);
  drawLeg(legs[1], true);
  // Her hair behind everything.
  const turn = lean * 0.45;
  const on = (x, y) => {
    const [s, k] = [Math.sin((turn * Math.PI) / 180), Math.cos((turn * Math.PI) / 180)];
    return [head[0] + x * k - y * s, head[1] + x * s + y * k];
  };
  c.fill(oval(...on(-3, 2), 10, 10.5), (x, y) => mix(rgb(HAIR_DARK), rgb(VIOLET), clamp((y - head[1]) / 14)));
  c.fill(line(5, on(-8, 4), on(-9.5, 12)), VIOLET);
  drawLeg(legs[0], false);
  c.fill(line(8, hip, reach(hip, 180 - lean, BACK - 2.6)), SHIRT);
  c.fill(line(3, neck, head), SKIN_DARK);
  c.fill(oval(...reach(hip, 170 - lean, 5), 1.9, 1.6), HAIR); // the slime on her shirt
  drawArm(arms[0], false);
  // Her head and face.
  c.fill(oval(...on(1.5, 1), 8.6, 7.8), SKIN);
  for (const x of [1.4, 7]) {
    if (hurt) c.fill(line(1.1, on(x - 1.6, 0.4), on(x + 1.2, 1.8), on(x - 1.6, 3.2)), DARK);
    else if (blink) c.fill(sag(1.1, on(x - 1.8, 2.2), on(x + 1.8, 2.2), 1), DARK);
    else {
      c.fill(oval(...on(x, 1.4), 2.1, 2.9), DARK).fill(oval(...on(x, 1.9), 1.5, 2.1), EYE);
      c.fill(oval(...on(x + 0.3, 2.4), 0.8, 0.9), PINK).fill(oval(...on(x - 0.5, 0.2), 0.8), WHITE);
    }
  }
  if (smile) c.fill(both(oval(...on(4.6, 5), 2.7, 2.6), box(0, on(0, 4.8)[1], SIZE, SIZE)), EYE);
  else if (hurt) c.fill(oval(...on(4.6, 6), 1.3), EYE);
  else c.fill(sag(1, on(2.8, 5), on(6.4, 5), 1.2), DARK);
  // Her hair in front: a cap, a lock between the eyes, and one down the side of her face.
  c.fill(poly(on(-8.5, 4), on(-10, -3), on(-6, -8.6), on(0.5, -10.4), on(6, -8.6), on(9.6, -4), on(9.8, 0.6), on(7, -3), on(5, -1.6), on(4, 0.8), on(2.4, -2.4), on(-2, -1.6), on(-3.2, 3), on(-4, 9), on(-7, 9.4)), HAIR);
  c.fill(line(1.8, on(-3, -7.4), on(1.6, -8.4)), HAIR_LIGHT).fill(oval(...on(-6, -3), 1.1, 2), HAIR_LIGHT);
  c.fill(line(2, on(0.6, -10), on(1.6, -14), on(-1.6, -15), on(-3, -13)), HAIR);
  c.fill(oval(...on(-5.4, 1.6), 1.7), YELLOW).fill(line(1.6, on(-2.4, -4.4), on(0, -5.2)), PINK);
  return on(-7, 6).map((place) => Math.round(place - SIZE / 2));
}

const poses = Object.values(POSES).flat();
const anchors = [];
const hero = actor(SIZE, SIZE, (c, i) => anchors.push(miri(c, poses[i])), { count: poses.length });

// ---- Miri as a ball: the slime on her shirt. It rolls with the first two, and
// wobbles with all of them when it is still.

const ball = actor(22, 20, (c, i) => {
  const [rx, ry] = [[8.4, 7.6], [9.6, 6.4], [7.4, 8.6], [8.4, 7.6]][i];
  const cy = 18.4 - ry;
  c.fill(oval(11, cy, rx, ry), (x, y) => mix(rgb(HAIR_LIGHT), rgb(HAIR_DARK), clamp((y - cy + ry) / (2.2 * ry))));
  if (i !== 1) c.fill(poly([7, 20 - 2 * ry], [10.4 + (i === 3 ? 2 : 0), Math.max(1, 16 - 2 * ry)], [14, 19.6 - 2 * ry]), HAIR);
  c.fill(oval(7.4, cy - ry * 0.45, 2, 1.3), WHITE);
  for (const x of [10.4, 16]) c.fill(i === 3 ? sag(1.1, [x - 1.5, cy + 0.6], [x + 1.5, cy + 0.6], -1.2) : oval(x, cy + 0.2, 1.4, 1.9), DARK);
  for (const x of [8, 18]) c.fill(oval(x, cy + 2.8, 1.2, 0.8), PINK);
  c.fill(sag(0.9, [11.6, cy + 2.4], [13.2, cy + 2.4], 0.9), DARK).fill(sag(0.9, [13.2, cy + 2.4], [14.8, cy + 2.4], 0.9), DARK);
}, { count: 4 });

// ---- The ends of her hair, from large to small, first their dark edges and then the hair itself

const HAIR_SIZES = [6.5, 5.6, 4.8, 3.8, 2.8];
const strand = actor(16, 16, (c, i) => {
  const size = HAIR_SIZES[i % 5];
  if (i < 5) return void c.fill(oval(8, 8, size + 1), DARK);
  c.fill(oval(8, 8, size), mix(rgb(HAIR), rgb(VIOLET), (i - 5) / 4));
  c.fill(oval(8 - size * 0.3, 8 - size * 0.45, size * 0.3), HAIR_LIGHT);
}, { count: 10, outline: null });

// ---- Small things: three drops of slime, a spark, a piece of a crate, a white block for bars, and a blade

const bits = actor(8, 8, (c, i) => {
  if (i < 3) return void c.fill(oval(4, 4, 3.4 - i * 0.8), HAIR_LIGHT).fill(oval(3.2, 3.2, 1), WHITE);
  if (i === 3) return void c.fill(poly([4, 0], [5, 3], [8, 4], [5, 5], [4, 8], [3, 5], [0, 4], [3, 3]), YELLOW);
  if (i === 4) return void c.fill(poly([1, 2], [6, 0], [8, 5], [3, 8]), "#b87c3c");
  if (i === 6) return void c.fill(box(0, 0, 4, 3), PINK).fill(box(0, 3, 8, 5), PINK).fill(box(0, 5, 8, 6), DARK).fill(box(0, 6, 2, 8), YELLOW).fill(box(3, 6, 5, 8), YELLOW).fill(box(6, 6, 8, 8), YELLOW);
  c.fill(box(0, 0, 8, 8), WHITE);
}, { count: 7, outline: null });

/** A piece of a rail, which the game turns and stretches. */
const rail = actor(16, 6, (c) => c.fill(box(0, 0, 16, 6), DARK).fill(box(0, 1, 16, 2), WHITE).fill(box(0, 2, 16, 4), PINK).fill(box(0, 4, 16, 5), "#a02c98"), { outline: null });

// ---- Blocks of 16×16. The first is empty and the next 16 are walls, with an edge on the sides whose
// bits are set: 1 above, 2 to the right, 4 below and 8 to the left.

const WALL = "#241c5c";
const wall = (x, y) => ((x < 0.6 || y < 0.6) ? rgb("#30286c") : rgb(WALL));
const EDGE = "#3ce4c8";
const SIDE = "#6c44cc";

/** Ground whose top is `height(x)` above the bottom of the block. */
const slope = (height) => (c) => c.each(box(0, 0, 16, 16), (at, x, y) => {
  const below = y - (16 - height(x));
  if (below < 0) return;
  c.colors.set(rgb(below < 1 ? WHITE : below < 3 ? EDGE : below < 4 ? DARK : "#30286c"), at * 3);
  if (below >= 4) c.colors.set(wall(x, y), at * 3);
  c.solid[at] = 1;
});
const column = (x) => Math.floor(x) + 1;
const BLOCKS = [
  () => {},
  ...Array.from({ length: 16 }, (_, sides) => (c) => {
    c.fill(box(0, 0, 16, 16), wall);
    if (sides & 2) c.fill(box(14, 0, 16, 16), SIDE);
    if (sides & 8) c.fill(box(0, 0, 2, 16), SIDE);
    if (sides & 4) c.fill(box(0, 14, 16, 16), SIDE);
    if (sides & 1) c.fill(box(0, 0, 16, 3), EDGE).fill(box(0, 0, 16, 1), WHITE).fill(box(0, 3, 16, 4), DARK);
  }),
  slope((x) => column(x)),
  slope((x) => 17 - column(x)),
  slope((x) => Math.ceil(column(x) / 2)),
  slope((x) => 8 + Math.ceil(column(x) / 2)),
  slope((x) => 8 + Math.ceil((17 - column(x)) / 2)),
  slope((x) => Math.ceil((17 - column(x)) / 2)),
  (c) => c.fill(box(0, 0, 16, 6), DARK).fill(box(0, 1, 16, 5), PINK).fill(box(0, 1, 16, 2), WHITE), // a platform
  (c) => { // a grate
    c.fill(box(0, 0, 16, 16), "#0c0828");
    for (const x of [1, 5, 9, 13]) c.fill(box(x, 0, x + 2, 16), "#8c84b8").fill(box(x, 0, x + 1, 16), "#c8c4e8");
    c.fill(box(0, 1, 16, 3), "#c8c4e8").fill(box(0, 13, 16, 15), "#8c84b8");
  },
  (c) => { // spikes
    for (const x of [0, 5.33, 10.67]) c.fill(poly([x, 16], [x + 2.67, 3], [x + 5.33, 16]), "#e8e4f8").fill(poly([x + 2.67, 3], [x + 5.33, 16], [x + 3, 16]), "#8c84b8");
  },
  (c) => { // brambles
    c.fill(sag(2.4, [0, 14], [9, 13], -7), "#8c2c5c").fill(sag(2.4, [6, 14], [16, 14], -9), "#b03c6c");
    for (const [x, y] of [[4, 7], [8, 11], [11, 5], [14, 9]]) c.fill(poly([x - 1.4, y + 2], [x, y - 2.4], [x + 1.4, y + 2]), "#f088a8");
  },
  (c) => { // a wire under power
    c.fill(box(0, 12, 16, 16), "#443c68").fill(box(0, 12, 16, 13), "#8c84b8");
    c.fill(line(2.4, [0, 9], [3, 3], [6, 10], [9, 2], [12, 9], [16, 4]), "#fff08c").fill(line(1, [0, 9], [3, 3], [6, 10], [9, 2], [12, 9], [16, 4]), WHITE);
  },
  (c) => { // a glen
    c.fill(box(0, 9, 16, 16), (x, y) => mix(rgb("#8cffb4"), rgb("#1c9c78"), clamp((y - 9) / 7))).fill(box(0, 9, 16, 10), WHITE);
    for (const [x, y, size] of [[3, 5, 1.4], [8, 2, 1], [12, 6, 1.6]]) c.fill(oval(x, y, size), "#b4ffd0");
  },
  (c) => { // a crate
    c.fill(box(0, 0, 16, 16), DARK).fill(box(1, 1, 15, 15), "#b87c3c").fill(box(3, 3, 13, 13), "#8c5828");
    c.fill(line(2.4, [3, 3], [13, 13]), "#d89c54").fill(line(2.4, [13, 3], [3, 13]), "#d89c54");
  },
  ...["#584c98", EDGE].map((light) => (c) => { // a checkpoint before and after
    c.fill(box(7, 6, 9, 16), "#8c84b8").fill(round(3, 1, 13, 9, 2), DARK).fill(poly([8, 8.4], [4, 4.4], [5.4, 2], [8, 3.6], [10.6, 2], [12, 4.4]), light);
  }),
];
const blocks = actor(16, 16, (c, i) => BLOCKS[i](c), { count: BLOCKS.length, outline: null });

/** The wall far behind: lines every 32 pixels, with a few stars and hearts. */
const back = actor(128, 128, (c) => {
  c.fill(box(0, 0, 128, 128), "#0c0830");
  for (let at = 0; at < 128; at += 32) c.fill(box(at, 0, at + 1, 128), "#20145c").fill(box(0, at, 128, at + 1), "#20145c");
  for (const [x, y] of [[18, 20], [81, 44], [49, 107], [112, 85]]) c.fill(poly([x, y - 4], [x + 1, y - 1], [x + 4, y], [x + 1, y + 1], [x, y + 4], [x - 1, y + 1], [x - 4, y], [x - 1, y - 1]), "#3c2c98");
  for (const [x, y] of [[52, 14], [14, 76], [82, 112]]) c.fill(poly([x, y + 4], [x - 4, y], [x - 2.4, y - 3], [x, y - 1], [x + 2.4, y - 3], [x + 4, y]), "#58248c");
}, { outline: null });

// ---- Writing it all down

const written = ["; The art of miri.asm. `node scripts/draw-miri.mjs` writes this file; do not edit it."];
const palette = (name, colors) => {
  written.push("", `        .asset ${name}, palette`, "        .word 0");
  for (let i = 0; i < colors.length; i += 6) written.push(`        .word ${colors.slice(i, i + 6).map((color) => `rgb(${color.map(Math.round).join(", ")})`).join(", ")}`);
  written.push("        .endasset");
};
const sheet = (file, name, type, { width, height, count, images }, colors, colorName) => {
  const all = Array(width * count * height).fill(null);
  images.forEach((pixels, i) => fit(pixels, width, colors, 0).forEach((index, at) => {
    if (index) all[Math.floor(at / width) * width * count + i * width + (at % width)] = colors[index - 1];
  }));
  writeFileSync(join(folder, "art", `${file}.png`), encodePng(width * count, height, all));
  const size = type === "sprites" ? `, width=${width}, height=${height}` : "";
  written.push(`        .asset ${name}, ${type}${size}, file="art/${file}.png", palette=${colorName}`);
};
/** Colors as the console shows them, so that no two are the same there. */
const shown = (colors) => [...new Map(colors.map((color) => color.map((part) => Math.round((part * 31) / 255) * 8)).map((color) => [color.join(), color])).values()];

const sprites = { hero, ball, strand, bits, rail };
const plain = [DARK, WHITE, SKIN, SKIN_DARK, HAIR, HAIR_LIGHT, HAIR_DARK, VIOLET, SHIRT, PINK, YELLOW, EYE].map(rgb);
const colors = shown([...plain, ...chooseColors(Object.values(sprites).flatMap(({ images }) => images.flat()), 60)]);
palette("miri_colors", colors);
for (const [name, picture] of Object.entries(sprites)) sheet(name, `${name}_art`, "sprites", picture, colors, "miri_colors");
for (const [name, picture, type, count] of [["blocks", blocks, "tiles", 80], ["back", back, "indexed", 5]]) {
  const few = shown(chooseColors(picture.images.flat(), count));
  palette(`${name}_colors`, few);
  sheet(name, `${name}_art`, type, picture, few, `${name}_colors`);
}
written.push("", "; The number of each pose's first image.");
let first = 0;
for (const [name, images] of Object.entries(POSES)) {
  written.push(`POSE_${name.toUpperCase()}${" ".repeat(Math.max(1, 8 - name.length))}= ${first}`);
  first += images.length;
}
written.push(`POSES        = ${first}`, `BALLS        = ${ball.count}`, `BIT_KINDS    = ${bits.count}`, "", "; Where her hair hangs from in each pose: x and y from the middle of the image.", "hair_roots:");
for (let i = 0; i < anchors.length; i += 8) written.push(`        .word ${anchors.slice(i, i + 8).map((place) => place.join(", ")).join(",  ")}`);
writeFileSync(join(folder, "art.asm"), `${written.join("\n")}\n`);
console.log(`${poses.length} poses, ${BLOCKS.length} blocks, ${colors.length} colors`);
