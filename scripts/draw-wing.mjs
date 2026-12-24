// Makes the models, textures and pictures of games/2/wing.asm. Usage: node scripts/draw-wing.mjs [folder]
//
// Writes OBJ and PNG files to games/2/wing/art, and games/2/wing/art.asm, which declares them along with
// the paints of the models. A test checks that they match this script.
import { mkdirSync, writeFileSync } from "node:fs";
import { join } from "node:path";
import { fileURLToPath } from "node:url";
import { Canvas, both, box, clamp, line, mix, oval, poly, randomizer, rgb, round, sag, smooth } from "./galaxy-paint.mjs";
import { Model } from "./models.mjs";
import { encodePng } from "./png.mjs";

const folder = process.argv[2] ?? fileURLToPath(new URL("../games/2/wing", import.meta.url));
mkdirSync(join(folder, "art"), { recursive: true });

const TURN = Math.PI * 2;
const { abs, atan, cos, floor, hypot, max, min, sin, sqrt } = Math;
const written = ["; The art of wing.asm. `node scripts/draw-wing.mjs` writes this file; do not edit it."];
const say = (...lines) => written.push(...lines);

// ---- Paints. Each is a material, and the models name them.

/** Colors that take light, with one light for each triangle. */
const PLAIN = {
  WHITE: "#ececf6", STEEL: "#9094b0", DARK: "#3a3350", BLACK: "#14101e",
  LID: "#e0483e", NOSE: "#f0884c", GOLD: "#ffc060", RIM: "#ffe8a8", GOO: "#58d850",
  BERRY: "#e060a8", BERRY_LIGHT: "#ffb0d8", BLUE: "#4a84e8", BLUE_LIGHT: "#a8d0ff",
  CRUST: "#c47a3a", CRUST_DARK: "#8a4c24", SALT: "#f0f2ff", SALT_SHADE: "#a4b0e0",
  CRACKER: "#e8b868", CRACKER_DARK: "#a87030", CHIP: "#ffd24c", CHIP_DARK: "#d89428",
  ROCK: "#d8a8b0", ROCK_DARK: "#a87890", PEAK: "#9c8cc8", PEAK_DARK: "#7868a8", SNOW: "#f4e8f4",
};
/** Colors that give their own light. */
const BRIGHT = {
  BOLT: "#b4ff50", BOLT_CORE: "#f8ffd8", GRAIN: "#ff70c0", GRAIN_CORE: "#fff0fa",
  FLAME: "#ffa030", FLAME_CORE: "#fff4c0", LAMP: "#ff4040", COIN: "#ffd84c", COIN_DARK: "#e09020",
};
/** A color, its mode, how much of it covers what is behind, and its texture. */
const SPECIAL = {
  GLASS: ["#a8dcff", "BLEND_MIX | MATERIAL_FLAT", 64, 120], SHADOW: ["#100818", "BLEND_MIX", 130, 0],
  GLOW_HOT: ["#fff0b0", "GLOW", 256, 256], GLOW_WARM: ["#ff9030", "GLOW", 230, 256], GLOW_DIM: ["#a03018", "GLOW", 200, 256],
  GLOW_GOO: ["#80ff40", "GLOW", 200, 256], GLOW_SALT: ["#ff80d0", "GLOW", 220, 256],
  CHROME: ["#ffffff", "CHROME", 0, 210], GROUND: ["#ffffff", "GROUND", 0, 256],
  SKY: ["#ffffff", "SKY", 0, 256], SUN: ["#ffffff", "SUN", 256, 256],
};
const PAINTS = [...Object.keys(PLAIN), ...Object.keys(BRIGHT), ...Object.keys(SPECIAL)];

// ---- Models made of flat faces

/** The middle of some points. */
const middle = (points) => [0, 1, 2].map((k) => points.reduce((sum, point) => sum + point[k], 0) / points.length);

class Shape extends Model {
  triangles = 0;

  constructor() {
    super("draw-wing.mjs");
  }

  paint(name) {
    if (!PAINTS.includes(name)) throw new Error(`there is no paint ${name}`);
    if (this.painted !== name) this.material(`PAINT_${name}`);
    this.painted = name;
    return this;
  }

  /** A face that is seen from the side away from a point. */
  outward(points, inside, corners = points.map((point) => this.corner(point))) {
    const [a, b, c] = points;
    const [u, v] = [b, c].map((point) => point.map((x, k) => x - a[k]));
    const normal = [u[1] * v[2] - u[2] * v[1], u[2] * v[0] - u[0] * v[2], u[0] * v[1] - u[1] * v[0]];
    const out = middle(points).reduce((sum, x, k) => sum + (x - inside[k]) * normal[k], 0);
    // Clockwise corners, with z into the distance, have a normal that points to the viewer.
    this.face(...(out < 0 ? [...corners].reverse() : corners));
    this.triangles += points.length - 2;
  }

  /**
   * A solid that bulges outward everywhere, through rings with the same number of points, or one point for a tip. `ends`
   * says which ends are closed. `paints` can have one for each side of a ring.
   */
  solid(paints, rings, { ends = [true, true], endPaint } = {}) {
    const inside = middle(rings.map(middle));
    const corners = rings.map((ring) => ring.map((point) => this.corner(point)));
    const sides = max(...rings.map((ring) => ring.length));
    const paintOf = (side) => (Array.isArray(paints) ? paints[side % paints.length] : paints);
    const order = Array.from({ length: sides }, (_, side) => side).sort((a, b) => (paintOf(a) < paintOf(b) ? -1 : paintOf(a) > paintOf(b) ? 1 : a - b));
    for (const side of order) {
      this.paint(paintOf(side));
      for (let i = 1; i < rings.length; i++) {
        const [a, b] = [rings[i - 1], rings[i]];
        const pick = [[a, i - 1, side], [a, i - 1, side + 1], [b, i, side + 1], [b, i, side]]
          .map(([ring, at, k]) => [ring[k % ring.length], corners[at][k % ring.length]])
          .filter(([, corner], at, all) => all.findIndex(([, other]) => other === corner) === at);
        this.outward(pick.map(([point]) => point), inside, pick.map(([, corner]) => corner));
      }
    }
    for (const [closed, at] of [[ends[0], 0], [ends[1], rings.length - 1]]) {
      if (!closed || rings[at].length < 3) continue;
      if (endPaint) this.paint(endPaint);
      this.outward(rings[at], inside, corners[at]);
    }
    return this;
  }

  /** Around a line along z: `profile` has pairs of z and radius. */
  along(paints, profile, sides, { at = [0, 0, 0], turn = 0.5, flat = 1, ...rest } = {}) {
    return this.solid(paints, profile.map(([z, radius]) => (radius === 0 ? [[at[0], at[1], at[2] + z]] : Array.from({ length: sides }, (_, k) => {
      const angle = ((k + turn) / sides) * TURN;
      return [at[0] + cos(angle) * radius, at[1] + sin(angle) * radius * flat, at[2] + z];
    }))), rest);
  }

  /** The same around a line that goes up: pairs of a height and a radius. */
  upright(paints, profile, sides, { at = [0, 0, 0], turn = 0.5, ...rest } = {}) {
    return this.solid(paints, profile.map(([y, radius]) => (radius === 0 ? [[at[0], at[1] + y, at[2]]] : Array.from({ length: sides }, (_, k) => {
      const angle = ((k + turn) / sides) * TURN;
      return [at[0] + cos(angle) * radius, at[1] + y, at[2] + sin(angle) * radius];
    }))), rest);
  }

  /** A box from one corner to the opposite one. */
  box(paints, [ax, ay, az], [bx, by, bz], rest) {
    return this.solid(paints, [ay, by].map((y) => [[ax, y, az], [bx, y, az], [bx, y, bz], [ax, y, bz]]), rest);
  }

  /** A flat piece with some thickness. `outline` has points with x, y and z. */
  plate(paint, outline, thickness, edge = paint) {
    return this.solid(edge, [1, -1].map((side) => outline.map(([x, y, z]) => [x, y + (side * thickness) / 2, z])), { endPaint: paint });
  }

  /** A fin that stands along z. */
  fin(paint, outline, thickness, edge = paint) {
    return this.solid(edge, [1, -1].map((side) => outline.map(([x, y, z]) => [x + (side * thickness) / 2, y, z])), { endPaint: paint });
  }
}

let triangles = 0;
/** Write a model and declare it. */
function model(name, build) {
  const shape = new Shape();
  build(shape);
  shape.save(join(folder, "art", `${name}.obj`));
  say(`        .asset ${name}_mesh, mesh, file="art/${name}.obj"`);
  triangles += shape.triangles;
  if (process.env.VERBOSE) console.log(name, shape.triangles);
}

/** Both sides of something: `make` gets 1 for the right and -1 for the left. */
const pair = (make) => [1, -1].forEach(make);

say("", "; ---- Models");

// The heroes fly jam jars that lie on their sides, with the engine on the lid.
const fighter = (wing, wingLight, tip, lid) => (s) => {
  s.along(lid, [[-1.75, 0.72], [-1.6, 0.86], [-1.2, 0.86]], 8);
  s.along("DARK", [[-2.1, 0.42], [-1.75, 0.56]], 6);
  s.along("FLAME_CORE", [[-2.12, 0.3], [-2.11, 0.3]], 6, { ends: [true, false] });
  s.along(tip, [[0.95, 0.82], [1.5, 0.7], [2.1, 0.4], [2.5, 0]], 8, { ends: [true, false] });
  // The one who flies it, and their eyes.
  s.along("GOO", [[-1.15, 0.6], [-0.6, 0.74], [0.2, 0.68], [0.8, 0.4]], 6);
  pair((side) => {
    s.along("WHITE", [[0.3, 0], [0.5, 0.16], [0.66, 0]], 4, { at: [side * 0.27, 0.5, 0] });
    s.solid([wingLight, wing], [
      [[side * 0.6, 0.02, 0.7], [side * 0.6, 0.16, -0.4], [side * 0.6, 0.02, -1.35], [side * 0.6, -0.14, -0.4]],
      [[side * 2.9, -0.3, -0.95], [side * 2.9, -0.25, -1.3], [side * 2.9, -0.3, -1.65], [side * 2.9, -0.35, -1.3]],
    ]);
    s.fin(tip, [[side * 2.9, 0.35, -1.85], [side * 2.9, -0.3, -0.7], [side * 2.9, -0.75, -1.7]], 0.12);
    // The guns.
    s.along("STEEL", [[-0.7, 0.12], [0.9, 0.09]], 4, { at: [side * 1.5, -0.16, 0] });
  });
  s.fin(wing, [[0, 0.8, -0.7], [0, 1.65, -1.7], [0, 0.8, -1.55]], 0.12);
};
model("ship", fighter("GOLD", "RIM", "NOSE", "LID"));
model("berry_ship", fighter("BERRY", "BERRY_LIGHT", "WHITE", "GOLD"));
model("sky_ship", fighter("BLUE", "BLUE_LIGHT", "GOLD", "STEEL"));
model("ship_glass", (s) => s.along("GLASS", [[-1.2, 0.8], [-0.9, 0.86], [0.8, 0.86], [0.95, 0.82]], 8, { ends: [false, false] }));
model("ship_shadow", (s) => s.paint("SHADOW").outward([[0, 0, 2.5], [2.9, 0, -0.9], [2.9, 0, -1.7], [0.8, 0, -1.8], [-0.8, 0, -1.8], [-2.9, 0, -1.7], [-2.9, 0, -0.9]], [0, -1, 0]));
model("flame", (s) => {
  s.along("FLAME", [[-1.6, 0], [-0.3, 0.5], [0, 0.36]], 6, { ends: [false, true] });
  s.along("FLAME_CORE", [[-2.4, 0], [-0.3, 0.33]], 6, { ends: [false, false] });
});

// The fleet of the salt.
model("twist", (s) => {
  // A pretzel: two strands of dough that cross each other.
  const loops = [
    [[-1.3, -1.35], [-0.2, -0.3], [0.45, 0.75], [1.15, 1.25], [1.85, 0.55], [1.8, -0.55], [0.9, -1.35], [-0.1, -1.55]],
    [[1.3, -1.35], [0.2, -0.3], [-0.45, 0.75], [-1.15, 1.25], [-1.85, 0.55], [-1.8, -0.55], [-0.9, -1.35], [0.1, -1.55]],
  ];
  loops.forEach((loop, k) => {
    for (let i = 1; i < loop.length; i++) {
      const [a, b] = [loop[i - 1], loop[i]];
      const [dx, dy] = [b[0] - a[0], b[1] - a[1]];
      const long = hypot(dx, dy);
      const [nx, ny] = [(-dy / long) * 0.3, (dx / long) * 0.3];
      const depth = k ? 0.12 : -0.12;
      const ring = ([x, y]) => [[x + nx, y + ny, depth], [x, y, depth - 0.3], [x - nx, y - ny, depth], [x, y, depth + 0.3]];
      s.solid(["CRUST", "CRUST", "CRUST_DARK", "CRUST_DARK"], [ring(a), ring(b)], { ends: [false, false] });
    }
  });
  for (const [x, y] of [[1.5, 0.9], [-1.5, 0.9], [1.5, -0.95], [-1.5, -0.95], [0, -1.5]]) {
    s.solid("SALT", [[[x, y, -0.62]], [[x + 0.16, y, -0.4], [x, y + 0.16, -0.4], [x - 0.16, y, -0.4], [x, y - 0.16, -0.4]]], { ends: [false, false] });
  }
  // Its engine.
  s.along("LAMP", [[-0.3, 0.24], [0.3, 0.24]], 4, { at: [0, 0.05, 0] });
});
model("cracker", (s) => {
  s.box(["CRACKER_DARK"], [-1.5, -1.5, -0.2], [1.5, 1.5, 0.2]);
  s.solid("CRACKER", [[[-1.3, -1.3, -0.32], [1.3, -1.3, -0.32], [1.3, 1.3, -0.32], [-1.3, 1.3, -0.32]], [[-1.4, -1.4, 0.32], [1.4, -1.4, 0.32], [1.4, 1.4, 0.32], [-1.4, 1.4, 0.32]]]);
  for (const z of [-0.34, 0.34]) for (const [x, y] of [[-0.7, -0.7], [0.7, -0.7], [-0.7, 0.7], [0.7, 0.7]]) {
    s.paint("CRACKER_DARK").outward([[x - 0.16, y - 0.16, z], [x + 0.16, y - 0.16, z], [x + 0.16, y + 0.16, z], [x - 0.16, y + 0.16, z]], [x, y, 0]);
  }
  s.along("LAMP", [[-0.5, 0], [-0.33, 0.3], [0.33, 0.3], [0.5, 0]], 4);
});
model("chip", (s) => {
  // A wing of fried potato, bent along its middle.
  const edge = [[0, 1.9], [1.3, 1], [2.2, -0.4], [1.2, -1.5], [0, -1.2], [-1.2, -1.5], [-2.2, -0.4], [-1.3, 1]];
  const bend = (x, up) => up + abs(x) * 0.38;
  for (let i = 0; i < edge.length; i++) {
    const [[ax, az], [bx, bz]] = [edge[i], edge[(i + 1) % edge.length]];
    const [top, low] = [[0, 0.28, 0], [0, -0.1, 0]];
    const [a, b] = [[ax, bend(ax, 0), az], [bx, bend(bx, 0), bz]];
    s.paint(i % 2 ? "CHIP" : "CHIP_DARK").outward([top, a, b], [0, -9, 0]);
    s.paint("CHIP_DARK").outward([low, a, b], [0, 9, 0]);
  }
  s.along("LAMP", [[-0.5, 0], [0, 0.26], [0.7, 0]], 4, { at: [0, 0.2, 0.2] });
});
model("shaker", (s) => {
  // A salt shaker that stands on the ground and shoots.
  s.upright(["SALT", "SALT_SHADE"], [[0, 1.5], [0.5, 1.7], [3.2, 1.1]], 8, { ends: [false, false] });
  s.upright("STEEL", [[3.2, 1.3], [3.7, 1.3], [4.5, 0.8], [4.8, 0]], 8, { ends: [true, false] });
  s.upright("LAMP", [[1.4, 1.75], [1.9, 1.62]], 8, { ends: [false, false] });
});
model("crystal", (s) => {
  const random = randomizer(5);
  const rows = [[-1.9, 0], [-1.1, 1.3], [0.2, 1.75], [1.2, 1.1], [1.9, 0]];
  s.solid(["SALT", "SALT_SHADE", "SALT"], rows.map(([y, radius], row) => (radius ? Array.from({ length: 6 }, (_, k) => {
    const [angle, far] = [((k + (row % 2) / 2) / 6) * TURN, radius * (0.8 + 0.4 * random())];
    return [cos(angle) * far, y + (random() - 0.5) * 0.4, sin(angle) * far];
  }) : [[0, y, 0]])));
});
model("pillar", (s) => {
  // Salt that grew out of the ground.
  s.upright(["ROCK", "ROCK_DARK", "ROCK"], [[-1, 5], [9, 3.4], [22, 2.6], [30, 1.8], [36, 0]], 6, { ends: [false, false] });
  s.upright(["SALT_SHADE", "SALT"], [[-1, 2.4], [8, 1.8], [13, 0]], 5, { at: [4, 0, -2.5], ends: [false, false] });
  s.upright(["ROCK_DARK", "ROCK"], [[-1, 2.6], [11, 1.8], [17, 0]], 5, { at: [-4, 0, 1], ends: [false, false] });
});
model("arch", (s) => {
  // Wide enough to fly through: the legs are 13 from the middle.
  pair((side) => s.upright(["ROCK", "ROCK_DARK", "ROCK"], [[-1, 4.6], [10, 3.3], [20, 3.6]], 6, { at: [side * 13, 0, 0], ends: [false, false] }));
  const row = (x, y, tall, deep) => [[x, y + tall, 0], [x, y, deep], [x, y - tall, 0], [x, y, -deep]];
  s.solid(["ROCK", "ROCK_DARK", "ROCK_DARK", "ROCK"], [row(-18, 20, 2.6, 3), row(-9, 24, 3.2, 4), row(9, 24, 3.2, 4), row(18, 20, 2.6, 3)]);
});
model("refinery", (s) => {
  s.box(["STEEL", "DARK"], [-5, 0, -4], [5, 7, 4], { endPaint: "WHITE", ends: [false, true] });
  for (const [x, z, tall] of [[-3, 0, 15], [0.5, 1.5, 12], [3.4, -1, 17]]) {
    s.upright(["WHITE", "STEEL"], [[6, 1.5], [tall, 1.2]], 6, { at: [x, 0, z], ends: [false, true], endPaint: "DARK" });
    s.upright("LID", [[tall - 2, 1.36], [tall - 1, 1.32]], 6, { at: [x, 0, z], ends: [false, false] });
  }
  s.box("LAMP", [-4, 3, -4.1], [4, 4, -4.05], { ends: [false, false] });
});
model("ring", (s) => {
  const [SIDES, WIDE] = [8, 2.6];
  for (let k = 0; k < SIDES; k++) {
    const ring = (at) => {
      const [c, d] = [cos((at / SIDES) * TURN), sin((at / SIDES) * TURN)];
      return [[c * (WIDE + 0.45), d * (WIDE + 0.45), 0], [c * WIDE, d * WIDE, 0.4], [c * (WIDE - 0.45), d * (WIDE - 0.45), 0], [c * WIDE, d * WIDE, -0.4]];
    };
    s.solid(["COIN_DARK", "COIN_DARK", "COIN", "COIN"], [ring(k), ring(k + 1)], { ends: [false, false] });
  }
});
model("crate", (s) => {
  // Missiles to pick up.
  s.box(["LID", "NOSE"], [-0.9, -0.9, -0.9], [0.9, 0.9, 0.9], { endPaint: "GOLD" });
  s.box("WHITE", [-0.95, -0.25, -0.95], [0.95, 0.25, 0.95], { ends: [false, false] });
});

// What is shot.
model("bolts", (s) => pair((side) => s.along("BOLT", [[-3.4, 0], [0, 0.24], [2.6, 0]], 4, { at: [side * 1.5, -0.16, 0] })));
model("missile", (s) => {
  s.along("WHITE", [[-0.9, 0.24], [0.5, 0.24], [1.1, 0]], 5, { ends: [true, false], endPaint: "FLAME_CORE" });
  pair((side) => s.plate("LID", [[side * 0.2, 0, -0.3], [side * 0.7, 0, -0.95], [side * 0.2, 0, -0.9]], 0.06));
});
model("grain", (s) => {
  s.solid(["GRAIN", "GRAIN_CORE"], [[[0, 0.75, 0]], [[0.6, 0, 0], [0, 0, 0.6], [-0.6, 0, 0], [0, 0, -0.6]], [[0, -0.75, 0]]]);
});
model("shard", (s) => s.solid(["FLAME", "SALT_SHADE", "SALT"], [[[0, 0.6, 0]], [[0.5, -0.3, 0.3], [-0.5, -0.2, 0.3], [0, -0.3, -0.5]]]));

// The boss: a pepper mill of chrome that went over to the salt.
model("mill_body", (s) => {
  s.paint("CHROME");
  const rows = [[-9, 0, 0.1, -1], [-8.4, 3.4, 0.8, -0.6], [-6, 4.6, 1, 0], [-3, 3.2, 1, 0.3], [0, 2.1, 1, 0], [2.4, 3.3, 0.8, -0.5], [4, 3.9, 1, 0], [5.5, 3.2, 0.6, 0.8], [6.4, 1.4, 0.5, 0.9]];
  const SIDES = 12;
  s.skin([...rows].reverse().map(([y, radius, out, up]) => {
    if (radius === 0) return [s.corner([0, y, 0], { normal: [0, -1, 0] })];
    const row = Array.from({ length: SIDES }, (_, k) => {
      const angle = (k / SIDES) * TURN;
      return s.corner([cos(angle) * radius, y, sin(angle) * radius], { normal: [cos(angle) * out, up, sin(angle) * out] });
    });
    return [...row, row[0]];
  }));
  s.triangles += SIDES * 15;
  s.upright("LID", [[-3.4, 3.7], [-2.4, 3.3]], 12, { ends: [false, false] });
  s.upright(["GOLD", "RIM"], [[6.3, 1.5], [7, 1.9], [7.8, 1.2], [8.2, 0]], 6, { ends: [true, false] });
  // Angry eyes that look at the player.
  pair((side) => {
    s.paint("LAMP").outward([[side * 0.5, 3.6, -4.1], [side * 2.6, 5, -3.2], [side * 2.4, 3, -3.6]], [0, 4, 0]);
  });
});
model("mill_crank", (s) => {
  s.box(["STEEL", "DARK"], [-0.4, 7.6, -0.4], [7, 8.3, 0.4]);
  s.upright(["LID", "NOSE"], [[8.2, 0.5], [8.8, 1], [10, 0.9], [10.5, 0]], 6, { at: [6.4, 0, 0] });
});
model("mill_pod", (s) => {
  s.upright(["SALT", "SALT_SHADE"], [[-2, 0], [-0.9, 1.5], [0.9, 1.5], [2, 0]], 6);
  s.upright("LAMP", [[-0.3, 1.62], [0.3, 1.62]], 6, { ends: [false, false] });
});
model("mill_core", (s) => {
  s.along(["LAMP", "GRAIN"], [[-2, 0], [0, 1.7], [2, 0]], 6);
});

// ---- The land

model("mountains", (s) => {
  // A ring of peaks that always stays as far away.
  const random = randomizer(77);
  const [COUNT, FAR] = [30, 900];
  const at = (k, y, far = FAR) => [cos((k / COUNT) * TURN) * far, y, sin((k / COUNT) * TURN) * far];
  for (let k = 0; k < COUNT; k++) {
    const tall = 55 + 95 * random() ** 2;
    const lean = 0.5 + (random() - 0.5) * 0.4;
    const [left, right] = [at(k - 0.35, -4), at(k + 1.35, -4)];
    const [top, foot] = [at(k + lean, tall), at(k + lean + 0.25, -4, FAR - 60)];
    s.paint("PEAK_DARK").outward([top, left, foot], top.map((x) => x * 9));
    s.paint("PEAK").outward([top, foot, right], top.map((x) => x * 9));
    if (tall > 95) {
      const part = (point, t) => point.map((x, i) => (top[i] + (x - top[i]) * t) * (i === 1 ? 1 : 0.995));
      const cap = [top, part(left, 0.3), part(foot, 0.22), part(right, 0.3)];
      s.paint("SNOW").outward([cap[0], cap[1], cap[2]], top.map((x) => x * 9));
      s.outward([cap[0], cap[2], cap[3]], top.map((x) => x * 9));
    }
  }
});
/** Angles above the horizon, in degrees. The sky has a color for each, and blends them in between. */
const SKY_ANGLES = [90, 60, 28, 12, 4, 0, -12];
model("sky", (s) => {
  // A dome around the camera, with a row of the texture at each angle.
  s.paint("SKY");
  const [SIDES, FAR] = [16, 1000];
  s.skin(SKY_ANGLES.map((angle, row) => {
    const [flat, y] = [cos((angle / 360) * TURN) * FAR, sin((angle / 360) * TURN) * FAR];
    return Array.from({ length: SIDES + 1 }, (_, k) => s.corner([-cos((k / SIDES) * TURN) * flat, y, sin((k / SIDES) * TURN) * flat], { normal: [0, 1, 0], place: [0.5, (row + 0.5) / 8] }));
  }));
  s.triangles += SIDES * 11;
});
model("ground", (s) => {
  // Cells of 64, each with the whole texture.
  s.paint("GROUND");
  const CELLS = 7;
  const rows = Array.from({ length: CELLS * 2 + 1 }, (_, row) => Array.from({ length: CELLS * 2 + 1 }, (_, column) =>
    s.corner([(column - CELLS) * 64, 0, (CELLS - row) * 64], { normal: [0, 1, 0], place: [column - CELLS, row - CELLS] })));
  s.skin(rows);
  s.triangles += CELLS * CELLS * 8;
});
for (const name of ["glow_hot", "glow_warm", "glow_dim", "glow_goo", "glow_salt", "sun"]) {
  model(name, (s) => {
    s.paint(name.toUpperCase());
    const corner = (x, y) => s.corner([x, y, 0], { normal: [0, 0, -1], place: [(x + 1) / 2, (1 - y) / 2] });
    s.face(corner(-1, 1), corner(1, 1), corner(1, -1), corner(-1, -1));
  });
}

// ---- Textures and pictures

say("", "; ---- Textures, and pictures for the screen");
/** The colors of the console have 5 bits for each channel. */
const shown = (color) => color.map((part) => floor(clamp(part / 255) * 31 + 0.5) * 8);

function image(name, width, height, pixels, type = "direct") {
  writeFileSync(join(folder, "art", `${name}.png`), encodePng(width, height, pixels));
  say(`        .asset ${name}, ${type}, file="art/${name}.png"${name === "ground_art" ? ", levels=8" : ""}`);
}
/** `paint` gets a place from 0 to 1, and is asked for 9 points of each pixel. */
const texture = (name, width, height, paint) => image(name, width, height, Array.from({ length: width * height }, (_, at) => {
  const sum = [0, 0, 0];
  for (let i = 0; i < 9; i++) {
    paint(((at % width) + ((i % 3) + 0.5) / 3) / width, (floor(at / width) + (floor(i / 3) + 0.5) / 3) / height).forEach((x, k) => { sum[k] += clamp(x, 0, 255) / 9; });
  }
  return shown(sum);
}));

{
  // A crust of salt: plates with cracks between them.
  const random = randomizer(9);
  const COUNT = 7;
  const seeds = Array.from({ length: COUNT * COUNT }, (_, i) => [((i % COUNT) + 0.15 + 0.7 * random()) / COUNT, (floor(i / COUNT) + 0.15 + 0.7 * random()) / COUNT, random()]);
  const noise = smooth(4);
  texture("ground_art", 256, 256, (u, v) => {
    let [first, second, tone] = [9, 9, 0];
    for (const [x, y, shade] of seeds) {
      const far = hypot(abs(((u - x + 1.5) % 1) - 0.5), abs(((v - y + 1.5) % 1) - 0.5));
      if (far < first) [first, second, tone] = [far, first, shade];
      else if (far < second) second = far;
    }
    const edge = (second - first) * COUNT;
    const grain = noise(u * 64, v * 64) * 0.5 + noise(u * 32, v * 32) * 0.5;
    const plate = mix([206, 142, 150], [238, 186, 176], tone * 0.8 + grain * 0.35);
    return edge < 0.1 ? [250, 232, 226] : edge < 0.2 ? mix([168, 104, 128], plate, 0.35) : plate;
  });
}
texture("glow_art", 32, 32, (u, v) => Array(3).fill(255 * clamp(1 - hypot(u - 0.5, v - 0.5) * 2) ** 1.6));

/** A color for each of the angles of the sky. */
const SKIES = { flats: ["#2450a8", "#3c78d0", "#8cb4e4", "#f4b0b4", "#ffd2a4", "#ffe9b8", "#e8a8a0"] };
const between = (stops, at) => {
  const next = stops.findIndex(([place]) => place >= at);
  if (next < 1) return rgb(stops.at(next)[1]);
  const [[from, a], [to, b]] = [stops[next - 1], stops[next]];
  return mix(rgb(a), rgb(b), (at - from) / (to - from));
};
for (const [name, colors] of Object.entries(SKIES)) {
  const sky = SKY_ANGLES.map((angle, row) => [angle, colors[row]]).slice(0, -1).reverse();
  texture(`${name}_sky`, 8, 8, (_, v) => rgb(colors[min(floor(v * 8), 6)]));
  // What chrome reflects there: above and below the horizon.
  texture(`${name}_around`, 64, 128, (u, v) => {
    const side = v < 0.5 ? 1 : -1;
    const [x, z] = [((u * 2 - 1) * 4) / 3, ((1 - ((v * 2) % 1) * 2) * 4) / 3];
    const up = (side * (1 - x * x - z * z)) / (1 + x * x + z * z);
    const angle = (Math.asin(clamp(up, -1, 1)) / TURN) * 360;
    if (angle < 0) return mix([150, 80, 110], [255, 214, 190], clamp(1 + angle / 40) ** 2);
    const peak = 5 + 4 * sin(Math.atan2(z, x) * 9) + 2 * sin(Math.atan2(z, x) * 23);
    return angle < peak ? rgb(PLAIN.PEAK_DARK) : between(sky, angle);
  });
}

/** A picture drawn on a canvas, with a dark line around it if `outline` is set. */
function drawing(name, width, height, draw, { outline } = {}) {
  const canvas = new Canvas(width, height, 5);
  draw(canvas);
  const pixels = canvas.pixels();
  const solid = (x, y) => x >= 0 && y >= 0 && x < width && y < height && pixels[y * width + x];
  image(name, width, height, pixels.map((color, at) => {
    const [x, y] = [at % width, floor(at / width)];
    if (color) return shown(color);
    return outline && (solid(x - 1, y) || solid(x + 1, y) || solid(x, y - 1) || solid(x, y + 1)) ? shown(rgb(outline)) : null;
  }));
}

const down = (top, bottom, from, to) => (x, y) => mix(rgb(top), rgb(bottom), clamp((y - from) / (to - from)));
const INK = "#1c1230";
/** A round thing lit from the top left. */
const orb = (dark, base, light, cx, cy, rx, ry = rx) => (x, y) => {
  const [nx, ny] = [(x - cx) / rx, (y - cy) / ry];
  const lit = 0.62 * sqrt(max(0, 1 - nx * nx - ny * ny)) - nx * 0.42 - ny * 0.66;
  return lit < 0.42 ? mix(rgb(dark), rgb(base), clamp((lit + 0.25) / 0.67)) : mix(rgb(base), rgb(light), clamp((lit - 0.42) / 0.55) ** 1.4);
};

// Faces for the radio, each with its mouth closed and open.
const FACES = {
  // Mama Marmalade, who commands from the carrier.
  mama: { back: ["#50306c", "#241438"], body: ["#b84c10", "#ff9830", "#ffe48c"], eyes: "sharp", extra: (c) => {
    c.fill(poly([6, 15], [20, 3], [34, 15], [33, 18], [7, 18]), down("#4a5a9c", "#28305c", 3, 18)).fill(box(7, 15, 33, 18), "#ffc860").fill(oval(20, 10.5, 2.6), "#ffe8a0");
  } },
  // Pip, who is new and very keen.
  pip: { back: ["#2c5c84", "#123048"], body: ["#a82c78", "#f070b8", "#ffd0ec"], eyes: "wide", extra: (c) => {
    c.fill(line(1.2, [20, 11], [22, 4]), "#a82c78").fill(oval(22.4, 4, 2.4), orb("#a82c78", "#ff90cc", "#ffffff", 22.4, 4, 2.4));
  } },
  // Dollop, who has seen it all.
  dollop: { back: ["#3c6450", "#183024"], body: ["#204894", "#5088e8", "#c0dcff"], eyes: "tired", extra: (c) => {
    c.fill(line(1.4, [9, 30], [15, 28.5]), "#e8f4ff");
    c.fill(line(1.3, [27, 11], [31, 22]), "#183870");
  } },
  // The Grinder, who is not on our side.
  grinder: { back: ["#842038", "#30081c"], body: ["#4c5070", "#a8b0cc", "#ffffff"], eyes: "angry", extra: (c) => {
    c.fill(round(13, 1, 27, 10, 3), orb("#4c5070", "#c0c8e0", "#ffffff", 20, 5, 8, 5)).fill(box(8, 9, 32, 12), "#d84040");
  } },
};
for (const [name, { back, body, eyes, extra }] of Object.entries(FACES)) {
  for (const open of [0, 1]) {
    drawing(`${name}_face_${open}`, 40, 40, (c) => {
      c.fill(box(0, 0, 40, 40), down(back[0], back[1], 0, 40));
      for (let y = 1; y < 40; y += 4) c.fill(box(0, y, 40, y + 1), "#ffffff", 0.05);
      c.fill(poly([3, 40], [5, 27], [10, 16], [20, 11.5], [30, 16], [35, 27], [37, 40]), orb(...body, 20, 27, 17, 17));
      extra(c);
      for (const side of [-1, 1]) {
        const x = 20 + side * 6.4;
        const shape = { wide: oval(x, 23, 4.6, 5.4), sharp: oval(x, 23.4, 3.9, 4), tired: both(oval(x, 23, 4.4, 4.6), box(0, 22.4, 40, 40)), angry: both(oval(x, 22, 5, 4.6), { bounds: [0, 0, 40, 40], inside: (px, py) => py > 21.5 - (px - 20) * side * 0.42 }) }[eyes];
        c.fill(shape, eyes === "angry" ? "#ffd040" : "#fffdf4").fill(both(shape, oval(x + 0.6, 24, 2, 2.6)), INK);
        if (eyes !== "angry") c.fill(both(shape, oval(x - 0.4, 22.8, 0.9)), "#ffffff");
        if (eyes === "sharp") c.fill(line(0.9, [x - 4, 19.4 + side], [x + 4, 19.4 - side]), body[0]);
      }
      if (open) c.fill(oval(20, 33, 4.4, 3.4), INK).fill(both(oval(20, 33, 4.4, 3.4), oval(20, 36, 3, 2)), "#e85070");
      else c.fill(eyes === "angry" || eyes === "tired" ? sag(0.9, [16, 33.6], [24, 33.6], -1.4) : sag(0.9, [16, 32], [24, 32], 1.8), INK);
    });
  }
}

// The instruments.
const strip = (name, light, dark) => drawing(name, 96, 5, (c) => c.fill(box(0, 0, 96, 5), (x, y) => mix(rgb(light), rgb(dark), y < 1 ? 0 : y / 6 + ((x % 8) < 1 ? 0.45 : 0))));
strip("shield_strip", "#c0f8ff", "#1890e0");
strip("hull_strip", "#e0ffa0", "#38b838");
strip("low_strip", "#ffd0a0", "#e83030");
strip("boost_strip", "#fff0a0", "#f08020");
drawing("frame_strip", 100, 9, (c) => c.fill(box(0, 0, 100, 9), "#0c0818").fill(box(1, 1, 99, 8), "#5c548c").fill(box(2, 2, 98, 7), "#181028"));
const corners = (c, size, long, width, color) => {
  for (const [sx, sy] of [[0, 0], [1, 0], [0, 1], [1, 1]]) {
    const [x, y] = [sx * (size - long), sy * (size - long)];
    c.fill(box(x, sy ? size - width : 0, x + long, sy ? size : width), color).fill(box(sx ? size - width : 0, y, sx ? size : width, y + long), color);
  }
};
drawing("near_sight", 26, 26, (c) => corners(c, 26, 8, 2, "#80ff60"));
drawing("far_sight", 14, 14, (c) => corners(c, 14, 5, 2, "#d0ffb0"));
drawing("lock_sight", 30, 30, (c) => {
  corners(c, 30, 7, 2, "#ff5050");
  for (const points of [[[15, 5], [12, 1], [18, 1]], [[15, 25], [12, 29], [18, 29]]]) c.fill(poly(...points), "#ffb040");
});
drawing("shield_sign", 10, 10, (c) => c.fill(poly([1, 1.5], [5, 0], [9, 1.5], [8.6, 6], [5, 10], [1.4, 6]), down("#c0f8ff", "#1890e0", 0, 10)).fill(poly([5, 1.6], [7.6, 2.6], [7.2, 5.6], [5, 8]), "#1060b0"));
drawing("hull_sign", 10, 10, (c) => c.fill(box(2, 0, 8, 2), "#e0483e").fill(round(1, 2, 9, 10, 2), down("#e0ffa0", "#38b838", 1, 10)).fill(box(2.6, 3.4, 4, 7), "#f8ffe8"));
drawing("boost_sign", 10, 10, (c) => c.fill(poly([5, 0], [8.6, 5.6], [7.4, 9.4], [2.6, 9.4], [1.4, 5.6]), down("#fff0a0", "#f05820", 0, 10)).fill(oval(5, 7.2, 1.7, 2.2), "#fff8d8"));
drawing("missile_sign", 9, 16, (c) => {
  c.fill(poly([2, 6], [4.5, 1], [7, 6]), "#ff6050").fill(box(2, 6, 7, 13), down("#ffffff", "#9094b0", 6, 13)).fill(poly([2, 9], [0, 13], [2, 13]), "#e0483e").fill(poly([7, 9], [9, 13], [7, 13]), "#e0483e").fill(box(3, 13, 6, 15), "#ffc040");
});
texture("sun_art", 64, 64, (u, v) => {
  const far = hypot(u - 0.5, v - 0.5) * 2;
  return far < 0.24 ? [255, 250, 230] : [255, 226, 170].map((part) => part * clamp(1 - far) ** 2.4);
});
drawing("night_dot", 8, 8, (c) => c.fill(box(0, 0, 8, 8), "#180c30"));
drawing("cockpit_art", 320, 240, (c) => {
  // The mouth of the jar, seen from inside: a rim, two struts and the top of the panel.
  const metal = (x, y) => mix(rgb("#5c4a84"), rgb("#1c1230"), clamp((y - 40) / 200));
  pair((side) => {
    const at = (x) => 160 + side * x;
    c.fill(poly([at(161), 0], [at(161), 240], [at(146), 240], [at(128), 118], [at(150), 0]), metal);
    c.fill(line(1.6, [at(150), 0], [at(128), 118], [at(146), 240]), "#ffc060");
    c.fill(line(1, [at(153), 0], [at(131.5), 118], [at(149), 240]), "#2c2048");
    for (const [x, y] of [[148, 60], [139, 118], [149, 172]]) c.fill(oval(at(x), y, 2.6), orb("#8a4c24", "#ffc060", "#fff4c0", at(x), y, 2.6));
  });
  c.fill(poly([0, 240], [20, 235], [300, 235], [320, 240]), "#5c4a84");
});
drawing("red_dot", 8, 8, (c) => c.fill(box(0, 0, 8, 8), "#ff4030"));

{
  // The title, in letters that lean forward.
  const LETTERS = {
    S: [[[4, 0.6], [1, 0.6], [0.6, 2], [3.6, 3.2], [3.2, 5.4], [0, 5.4]]], L: [[[0.6, 0], [0.6, 5.4], [3.8, 5.4]]], I: [[[0.6, 0], [0.6, 6]]],
    M: [[[0.6, 6], [0.6, 0.4], [2.6, 3.4], [4.6, 0.4], [4.6, 6]]], E: [[[3.8, 0.6], [0.6, 0.6], [0.6, 5.4], [3.8, 5.4]], [[0.6, 3], [3.2, 3]]],
    W: [[[0.6, 0], [1.4, 5.4], [3, 2.2], [4.6, 5.4], [5.4, 0]]], N: [[[0.6, 6], [0.6, 0.4], [3.8, 5.6], [3.8, 0]]], G: [[[4, 0.6], [1, 0.6], [0.6, 3], [1, 5.4], [3.8, 5.4], [3.8, 3.2], [2.4, 3.2]]],
  };
  const WIDE = { S: 4.8, L: 4.4, I: 1.8, M: 5.8, E: 4.5, W: 6.4, N: 5, G: 5 };
  const word = (text, left, top, size) => {
    const lines = [];
    let x = 0;
    for (const letter of text) {
      for (const points of LETTERS[letter]) lines.push(points.map(([px, py]) => [left + (x + px + (6 - py) * 0.22) * size, top + py * size]));
      x += WIDE[letter];
    }
    return lines;
  };
  drawing("logo_art", 240, 96, (c) => {
    const [first, second] = [word("SLIME", 40, 8, 7), word("WING", 62, 52, 6)];
    for (const [dx, dy, wide, color] of [[2.4, 3, 9.5, "#1c1230"], [0, 0, 9, "#1c1230"], [0, 0, 5.8, null]]) {
      for (const points of first) c.fill(line(wide, ...points.map(([x, y]) => [x + dx, y + dy])), color ?? down("#f0ffb0", "#30b040", 8, 52));
      for (const points of second) c.fill(line(wide * 0.86, ...points.map(([x, y]) => [x + dx, y + dy])), color ?? down("#fff4b0", "#f06030", 52, 90));
    }
    // Wings of light at both sides of the lower word.
    pair((side) => [0, 1, 2].forEach((i) => c.fill(poly([120 + side * (74 - i * 3), 60 + i * 10], [120 + side * (112 - i * 14), 56 + i * 11], [120 + side * (74 - i * 3), 66 + i * 10]), ["#ffe8a0", "#ffb050", "#f07038"][i])));
  });
}

// ---- The paints as materials

say("", "; ---- Paints, as the models name them", "", ...PAINTS.map((name, i) => `PAINT_${name} = ${i}`), `PAINTS = ${PAINTS.length}`, "");
const color = (hex) => `rgb(${rgb(hex).join(", ")})`;
const plain = (mode, alpha, hex, glow) => `        .word ${mode}, 0, 0, 0, 0, 0, 0, ${alpha}, ${color(hex)}, ${glow}`;
const special = ([hex, mode, alpha, glow]) => {
  const art = { GLOW: ["GLOW_AT", "glow_art", "MODE_DIRECT | BLEND_ADD | MATERIAL_CLAMP | MATERIAL_SMOOTH"], CHROME: ["AROUND_AT", "flats_around", "MODE_DIRECT | MATERIAL_SHINY | MATERIAL_CLAMP | MATERIAL_SMOOTH"], GROUND: ["GROUND_AT", "ground_art", "MODE_DIRECT"], SKY: ["SKY_AT", "flats_sky", "MODE_DIRECT | MATERIAL_CLAMP | MATERIAL_SMOOTH"], SUN: ["SUN_AT", "sun_art", "MODE_DIRECT | BLEND_ADD | MATERIAL_CLAMP | MATERIAL_SMOOTH"] }[mode];
  if (!art) return plain(mode, alpha, hex, glow);
  const [at, name, bits] = art;
  return `        .word ${bits}, 0\n        .long ${at}\n        .word width(${name}), height(${name}), levels(${name}), ${alpha}, ${color(hex)}, ${glow}`;
};
say("paints:", ...Object.values(PLAIN).map((hex) => plain("MATERIAL_FLAT", 0, hex, 0)), ...Object.values(BRIGHT).map((hex) => plain("0", 0, hex, 256)), ...Object.values(SPECIAL).map(special));
say("; The same while something is hit.", "hit_paints:", ...PAINTS.map(() => plain("0", 0, "#ffffff", 256)));

writeFileSync(join(folder, "art.asm"), `${written.join("\n")}\n`);
console.log(`${triangles} triangles and ${PAINTS.length} paints`);
