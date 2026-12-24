// The bar at every place to land in games/galaxy.asm, 128x88. Used by draw-galaxy.mjs.
//
// People sit along the front counter, whose top is at y = 78, about x = 20, 64 and 108. The
// keeper stands behind them, between two seats.
import { Canvas, both, box, clamp, line, mix, oval, poly, randomizer, rgb, round, sag, smooth, without } from "./galaxy-paint.mjs";
import { DARK, cloth, keeper, shaded } from "./galaxy-people.mjs";

export const [WIDTH, HEIGHT] = [128, 88];
const ALL = box(0, 0, WIDTH, HEIGHT);
const BLACK = [6, 6, 14];

// ---- Materials: functions from a point to a color

const down = (top, bottom, from = 0, to = HEIGHT) => {
  const [a, b] = [rgb(top), rgb(bottom)];
  return (x, y) => mix(a, b, clamp((y - from) / (to - from)));
};
/** Boards. `size` is how wide each is. */
const boards = (color, size, seed, upright = true) => {
  const [base, grain] = [rgb(color), smooth(seed)];
  return (x, y) => {
    const across = upright ? x : y;
    const along = upright ? y : x;
    const board = Math.floor(across / size);
    const edge = across - board * size;
    const tone = 0.86 + grain(board * 7.3, 3) * 0.3 + (grain(across * 1.7, along * 0.09 + board * 9) - 0.5) * 0.34;
    return base.map((part) => part * (edge < 0.9 ? 0.5 : edge < 1.7 ? tone * 1.18 : tone));
  };
};
const blocks = (color, width, height, seed) => {
  const [base, rough] = [rgb(color), smooth(seed)];
  return (x, y) => {
    const row = Math.floor(y / height);
    const shifted = x + (row % 2) * (width / 2);
    const [u, v] = [shifted - Math.floor(shifted / width) * width, y - row * height];
    const tone = 0.8 + rough(Math.floor(shifted / width) * 5.1, row * 3.7) * 0.32 + (rough(x * 0.7, y * 0.7) - 0.5) * 0.16;
    return base.map((part) => part * (u < 0.8 || v < 0.8 ? 0.55 : v < 1.6 ? tone * 1.16 : tone));
  };
};
const plates = (color, width, height, seed) => {
  const [base, rough] = [rgb(color), smooth(seed)];
  return (x, y) => {
    const [column, row] = [Math.floor(x / width), Math.floor(y / height)];
    const [u, v] = [x - column * width, y - row * height];
    if ([[2, 2], [width - 2, 2], [2, height - 2], [width - 2, height - 2]].some(([a, b]) => Math.hypot(u - a, v - b) < 0.8)) return base.map((part) => part * 1.35);
    const tone = 0.84 + rough(column * 3.3, row * 4.1) * 0.26 + (rough(x * 0.25, y * 0.9) - 0.5) * 0.16;
    return base.map((part) => part * (u < 0.8 || v < 0.8 ? 0.5 : u < 1.6 || v < 1.6 ? tone * 1.2 : tone));
  };
};
const cloudy = (dark, light, seed, scale = 0.08, stretch = 1) => {
  const [a, b, one, two] = [rgb(dark), rgb(light), smooth(seed), smooth(seed + 1)];
  return (x, y) => mix(a, b, clamp(one(x * scale, y * scale * stretch) * 0.65 + two(x * scale * 3, y * scale * 3 * stretch) * 0.35));
};

// ---- Things in many bars

const space = (seed, tint = "#141c3c", count = 60) => (c, shape) => {
  c.fill(shape, cloudy("#04050e", tint, seed, 0.05));
  const random = randomizer(seed);
  for (let i = 0; i < count; i++) {
    const [x, y, r] = [random() * WIDTH, random() * 70, 0.35 + random() ** 3 * 0.55];
    c.fill(both(oval(x, y, r), shape), mix(rgb("#8090c0"), [255, 255, 255], random()));
  }
};
const planet = (c, x, y, r, dark, light, seed, shape = ALL, bands = false) => {
  const rough = smooth(seed);
  c.fill(both(oval(x, y, r), shape), (px, py) => {
    const [u, v] = [(px - x) / r, (py - y) / r];
    const z = Math.sqrt(Math.max(0, 1 - u * u - v * v));
    const lit = clamp(-u * 0.55 - v * 0.55 + z * 0.62);
    const spots = bands ? Math.sin(v * 13 + rough(u * 2 + 5, v * 3) * 4) * 0.12 : (rough(u * 3 + 9, v * 3 + 9) - 0.5) * 0.7;
    return mix(rgb(dark).map((part) => part * 0.35), rgb(light), clamp(lit * (1 + spots) + spots * 0.12));
  });
};
/** A frame around whatever is drawn inside it. */
const windowed = (c, shape, frame, color, inside) => {
  c.fill(frame, shaded(color, (frame.bounds[0] + frame.bounds[2]) / 2, (frame.bounds[1] + frame.bounds[3]) / 2, frame.bounds[2] - frame.bounds[0], 0.6));
  inside(c, shape);
  const [left, top] = shape.bounds;
  c.each(shape, (at, x, y) => { if (x - left < 1.2 || y - top < 1.2 || !shape.inside(x - 1.2, y - 1.2)) for (let i = 0; i < 3; i++) c.colors[at * 3 + i] *= 0.6; });
};
const bottle = (c, x, y, tall, color, wide = 3.4) => {
  c.fill(line(1.5, [x, y - tall], [x, y - tall * 0.6]), mix(rgb(color), BLACK, 0.3));
  c.fill(round(x - wide / 2, y - tall * 0.66, x + wide / 2, y, 1), shaded(color, x, y - tall * 0.35, tall * 0.8, 0.8));
  c.fill(line(0.7, [x - wide * 0.24, y - tall * 0.55], [x - wide * 0.24, y - 1.4]), mix(rgb(color), [255, 255, 255], 0.75));
};
const jar = (c, x, y, wide, tall, color, lid = "#d8d0c0") => {
  c.fill(round(x - wide / 2, y - tall, x + wide / 2, y, 1.4), shaded(color, x, y - tall / 2, wide * 1.4, 0.8));
  c.fill(box(x - wide / 2, y - tall - 1.4, x + wide / 2, y - tall + 0.4), lid);
  c.fill(line(0.8, [x - wide * 0.28, y - tall * 0.75], [x - wide * 0.28, y - 1.6]), "#ffffff", 0.7);
};
/** A shelf with bottles or jars, chosen at random from some colors. */
const shelf = (c, left, right, y, seed, colors, wood = "#5c3c24", kind = "both") => {
  const random = randomizer(seed);
  for (let x = left + 3; x < right - 2; x += 4.6 + random() * 1.8) {
    const color = colors[Math.floor(random() * colors.length)];
    if (kind === "jars" || (kind === "both" && random() > 0.6)) jar(c, x, y, 4.2, 5 + random() * 2, color);
    else bottle(c, x, y, 7.5 + random() * 3.5, color);
  }
  c.fill(box(left, y, right, y + 1.8), shaded(wood, (left + right) / 2, y, right - left, 0.4)).fill(box(left, y + 1.8, right, y + 3), BLACK, 0.4);
};
const lamp = (c, x, y, color, cord = 0, strength = 0.5, radius = 34) => {
  if (y > cord) c.fill(line(0.8, [x, cord], [x, y - 3]), "#18141c");
  c.fill(poly([x - 2, y - 4], [x + 2, y - 4], [x + 5, y], [x - 5, y]), shaded("#484450", x, y - 2, 9));
  c.fill(oval(x, y + 0.4, 3.4, 1.8), mix(rgb(color), [255, 255, 255], 0.65));
  c.glow(x, y + 3, radius, color, strength);
};
const bulb = (c, x, y, color, radius = 12, strength = 0.5) => c.fill(oval(x, y, 1.4), mix(rgb(color), [255, 255, 255], 0.6)).glow(x, y, radius, color, strength);
/** The counter at the front: a top, its edge and what is under it. */
const counter = (c, top, front, edge) => {
  c.fill(box(0, 74, 128, 79), BLACK, 0.4);
  c.fill(box(0, 77, 128, 81), top).fill(box(0, 80.6, 128, 81.8), edge).fill(box(0, 81.8, 128, 88), front);
  c.light(box(0, 81.8, 128, 88), (x, y) => 0.85 - (y - 81.8) * 0.05);
};
const glass = (c, x, color, y = 78.4) => {
  c.fill(poly([x - 2, y - 5.5], [x + 2, y - 5.5], [x + 1.4, y], [x - 1.4, y]), "#d8e8f0", 0.45).fill(poly([x - 1.8, y - 3.8], [x + 1.8, y - 3.8], [x + 1.4, y], [x - 1.4, y]), color);
};
const flag = (c, x, y, wide, tall, colors) => {
  c.fill(poly([x, y], [x + wide, y], [x + wide, y + tall], [x + wide / 2, y + tall - 3], [x, y + tall]), shaded(colors[0], x + wide / 2, y + tall / 2, tall));
  c.fill(poly([x + wide / 2, y + 3], [x + wide - 2, y + tall * 0.4], [x + wide / 2, y + tall * 0.7], [x + 2, y + tall * 0.4]), colors[1]);
};
/** Darken the edges, to keep the eye on the middle. */
const dim = (c, amount = 0.4) => c.light(box(0, 0, 128, 77), (x, y) => 1 - amount * clamp(Math.hypot((x - 64) / 78, (y - 36) / 60) - 0.35) * 1.6);

// ---- The bars, by the name of their place

export const BARS = {
  // The Jam Jar: warm boards, orchards through the window, and shelves of everything they grow.
  pectin(c) {
    c.fill(ALL, boards("#94582c", 9, 3));
    windowed(c, round(38, 7, 90, 38, 3), round(35, 4, 93, 41, 4), "#e8d0a0", (d, view) => {
      d.fill(view, down("#f8b868", "#ffe8b0", 7, 30)).fill(both(oval(74, 18, 5), view), "#fff8d8").glow(74, 18, 20, "#ffd080", 0.5);
      d.fill(both(oval(50, 44, 34, 18), view), "#8cac48").fill(both(oval(84, 46, 32, 18), view), "#6c9038");
      for (let row = 0; row < 4; row++) for (let i = 0; i < 9; i++) {
        const [x, y, r] = [36 + i * 7 + (row % 2) * 3, 27.5 + row * 3.4, 1.6 + row * 0.5];
        d.fill(both(oval(x, y, r), view), row % 2 ? "#3c6c28" : "#4c7c2c").fill(both(oval(x + 0.5, y - 0.3, 0.6), view), "#f86040");
      }
    });
    c.fill(box(63, 6, 65, 39), "#e8d0a0").fill(box(37, 21, 91, 22.6), "#e8d0a0");
    for (const [y, seed] of [[16, 1], [29, 2], [42, 3]]) { shelf(c, 2, 32, y, seed, ["#e05028", "#f09030", "#a82848", "#f0c040"], "#6c3c1c", "jars"); shelf(c, 96, 126, y, seed + 9, ["#e05028", "#f09030", "#78a030", "#a82848"], "#6c3c1c", "jars"); }
    lamp(c, 22, 6, "#ffc070", 0, 0.45); lamp(c, 106, 6, "#ffc070", 0, 0.45);
    c.fill(box(0, 60, 128, 78), boards("#6c3c1c", 11, 8));
    keeper(c, 42, 68, 27, ["#7c2018", "#e06048", "#ffc8a0"], (d) => cloth(d, poly([14, 64], [20, 50], [44, 50], [50, 64]), "#f4ead0", 32, 58, 26));
    dim(c, 0.3);
    counter(c, boards("#c88848", 30, 5, false), boards("#7c4420", 14, 6), "#e8b070");
    jar(c, 42, 78.6, 6, 7, "#f08828"); glass(c, 86, "#e85038");
  },
  // The Rind: inside a turning wheel, with cheese to match.
  curd_station(c) {
    c.fill(ALL, plates("#58687c", 22, 17, 4));
    windowed(c, oval(64, 24, 21), oval(64, 24, 25), "#c8b060", (d, view) => {
      space(12)(d, view); planet(d, 74, 34, 13, "#285078", "#90d0f0", 6, view);
      for (let i = 0; i < 5; i++) d.fill(both(line(1.4, [64, 60], [64 + Math.cos(-2.5 + i * 0.45) * 70, 60 + Math.sin(-2.5 + i * 0.45) * 70]), view), "#8898a8");
      d.fill(both(without(oval(64, 62, 58), oval(64, 62, 53)), view), "#a0b0bc");
    });
    for (let i = 0; i < 12; i++) c.fill(oval(64 + Math.cos(i * Math.PI / 6) * 23, 24 + Math.sin(i * Math.PI / 6) * 23, 0.9), "#fff0b0");
    for (const [x, y, r, color] of [[16, 32, 9, "#f0c040"], [31, 35, 6, "#e89038"], [100, 31, 10, "#f0d068"], [118, 35, 6, "#d86030"]]) {
      c.fill(oval(x, y, r), shaded(color, x, y, r * 2.2)).fill(without(oval(x, y, r), oval(x, y, r - 1.4)), mix(rgb(color), BLACK, 0.4));
      for (const [dx, dy] of [[-0.3, -0.2], [0.35, 0.1], [-0.05, 0.45], [0.2, -0.45]]) c.fill(oval(x + dx * r, y + dy * r, r * 0.13), mix(rgb(color), BLACK, 0.5));
    }
    c.fill(box(3, 41, 40, 43.4), "#8c6c30").fill(box(88, 41, 125, 43.4), "#8c6c30");
    for (const x of [8, 24, 40, 88, 104, 120]) bulb(c, x, 6, "#ffe090", 16, 0.4);
    c.fill(box(0, 58, 128, 78), plates("#38465a", 16, 10, 7));
    keeper(c, 86, 69, 27, ["#806020", "#f0e0a0", "#ffffe0"], (d) => d.fill(box(12, 20, 52, 25), "#c04838"));
    dim(c);
    counter(c, "#d0b050", plates("#4c5a70", 18, 12, 9), "#fff0a0");
    c.fill(poly([36, 78.4], [48, 78.4], [48, 73]), "#f8d048").fill(oval(44, 76.8, 0.8), "#c89020"); glass(c, 86, "#f8f8f0");
  },
  // Low Tide: cranes at dusk, salt lamps, nets.
  brine(c) {
    c.fill(ALL, boards("#406468", 10, 13));
    windowed(c, box(10, 8, 118, 40), box(7, 5, 121, 43), "#b8c8b8", (d, view) => {
      d.fill(view, down("#305878", "#f0a070", 8, 32)).fill(both(box(0, 31, 128, 60), view), down("#78a0a0", "#205060", 31, 41));
      for (let i = 0; i < 26; i++) d.fill(both(box(12 + ((i * 37) % 100), 32 + (i % 8), 17 + ((i * 37) % 100), 32.6 + (i % 8)), view), "#ffd8a8", 0.7);
      for (const [x, tall, way] of [[28, 20, 1], [58, 24, 1], [98, 21, -1]]) {
        for (const leg of [-3.5, 3.5]) d.fill(both(line(1.3, [x + leg, 34], [x + leg * 0.6, 34 - tall]), view), "#1c2c3c");
        d.fill(both(line(1.2, [x - 8 * way, 34 - tall], [x + 17 * way, 34 - tall - 2]), view), "#1c2c3c").fill(both(line(0.7, [x, 34 - tall - 5], [x + 15 * way, 34 - tall - 2]), view), "#1c2c3c").fill(both(line(0.5, [x + 13 * way, 34 - tall], [x + 13 * way, 26]), view), "#1c2c3c");
        d.fill(both(box(x + 13 * way - 2.5, 26, x + 13 * way + 2.5, 29), view), way > 0 ? "#d85838" : "#e0b048");
      }
    });
    for (const x of [46, 82]) c.fill(box(x - 1, 7, x + 1, 41), "#b8c8b8");
    for (let i = 0; i < 9; i++) { c.fill(line(0.6, [i * 6, 0], [i * 6 + 12, 12]), "#d8c898", 0.7).fill(line(0.6, [i * 6 + 12, 0], [i * 6, 12]), "#d8c898", 0.7); }
    for (const [x, y] of [[14, 9], [33, 11], [48, 7]]) c.fill(oval(x, y, 2.6), shaded("#d86048", x, y, 6));
    for (const x of [14, 112]) { c.fill(poly([x - 6, 58], [x - 4, 50], [x + 1, 47], [x + 5, 51], [x + 6, 58]), shaded("#ff9c70", x, 53, 12)); c.glow(x, 52, 30, "#ff9050", 0.65); }
    c.fill(box(0, 58, 128, 78), boards("#2c484c", 12, 15));
    keeper(c, 42, 69, 27, ["#0c5058", "#50c0b0", "#d8fff0"], (d) => cloth(d, poly([12, 22], [22, 10], [44, 10], [52, 22]), "#f0f0e8", 32, 16, 34));
    dim(c, 0.3);
    counter(c, boards("#90a898", 34, 17, false), boards("#38585c", 12, 18), "#d0e0c8");
    glass(c, 42, "#f0f8f8"); c.fill(oval(86, 77.6, 5, 1.6), "#f8f8f8").fill(oval(86, 76.4, 3, 1.2), "#d0dce0");
  },
  // The Long Wait: a price board that never stops, and seats made for sitting it out.
  salt_exchange(c) {
    c.fill(ALL, down("#383040", "#584438", 0, 60));
    for (const x of [2, 44, 84, 126]) c.fill(box(x - 4, 0, x + 4, 60), shaded("#907860", x, 20, 40, 0.5)).fill(box(x - 5, 42, x + 5, 45), "#b89c78");
    c.fill(box(8, 5, 120, 39), "#18141c").fill(box(9.5, 6.5, 118.5, 37.5), "#0c1410");
    const random = randomizer(77);
    for (let row = 0; row < 7; row++) {
      const y = 9 + row * 4.1;
      for (let x = 12; x < 40; x += 2.2) if (random() > 0.25) c.fill(box(x, y, x + 1.5, y + 2.2), "#f0c860");
      for (const [left, color] of [[48, "#80e078"], [66, "#f07058"], [84, "#80e078"], [102, "#f0c860"]]) for (let x = left; x < left + 12; x += 2.4) if (random() > 0.2) c.fill(box(x, y, x + 1.7, y + 2.2), random() > 0.75 ? "#f07058" : color);
      if (row % 2) c.fill(box(10, y - 1, 118, y + 3), "#ffffff", 0.05);
    }
    c.glow(64, 26, 60, "#a0d880", 0.16);
    c.fill(poly([50, 0], [78, 0], [74, 5], [54, 5]), "#c0a058");
    c.fill(oval(64, 48, 5.6), "#c0a058").fill(oval(64, 48, 4.4), "#f8f4e0").fill(line(0.8, [64, 48], [64, 45]), DARK).fill(line(0.8, [64, 48], [66.4, 49]), DARK);
    for (const [x, y] of [[20, 56], [34, 59], [100, 57], [114, 59]]) c.fill(poly([x - 8, y + 4], [x, y - 7], [x + 8, y + 4]), shaded("#e8ecec", x, y - 1, 12, 0.6));
    c.fill(box(0, 60, 128, 78), boards("#5c3828", 16, 21));
    keeper(c, 86, 69, 27, ["#605848", "#c8b890", "#fff8e0"], (d) => d.fill(poly([32, 56], [22, 52], [22, 61]), "#a03838").fill(poly([32, 56], [42, 52], [42, 61]), "#a03838"));
    lamp(c, 26, 46, "#ffd080", 40, 0.35, 26); lamp(c, 104, 46, "#ffd080", 40, 0.35, 26);
    dim(c);
    counter(c, "#d8d0c0", blocks("#786858", 20, 10, 22), "#ffffff");
    glass(c, 42, "#d8a040"); c.fill(poly([82, 78.4], [86, 73.4], [90, 78.4]), "#ffffff");
  },
  // The Umbrella: every one of them open, because the ceiling is not to be trusted.
  weep(c) {
    c.fill(ALL, blocks("#4c5c80", 15, 8, 31));
    const damp = smooth(33);
    c.light(box(0, 0, 128, 60), (x, y) => 0.75 + damp(x * 0.14, y * 0.03) * 0.5);
    c.fill(round(47, 12, 81, 60, 16), "#141c34").fill(round(50, 15, 78, 60, 14), down("#101830", "#5088b0", 15, 58));
    for (let i = 0; i < 9; i++) c.fill(line(0.7, [51 + i * 3.2, 16 + (i % 3) * 4], [51 + i * 3.2, 58]), "#b0e0ff", 0.55);
    c.glow(64, 50, 30, "#70c0f0", 0.4);
    const colors = ["#d84848", "#f0c040", "#48a868", "#e07830", "#a050b0", "#40a0c0"];
    for (const [x, y, r, i] of [[12, 10, 14, 0], [34, 6, 13, 1], [58, 9, 11, 5], [82, 5, 13, 2], [103, 10, 13, 3], [122, 5, 12, 4]]) {
      const top = both(oval(x, y + 4, r, r * 0.72), box(-20, -20, 150, y + 4));
      c.fill(line(1, [x, y], [x, y + 14]), "#c0a078"); cloth(c, top, colors[i], x, y, r * 1.8);
      for (const rib of [-0.5, 0, 0.5]) c.fill(both(line(0.6, [x, y - r], [x + rib * r * 1.2, y + 4]), top), BLACK, 0.45);
      c.fill(sag(1, [x, y + 14], [x + 3, y + 14], 1.4), "#c0a078");
    }
    for (let i = 0; i < 20; i++) c.fill(oval((i * 47) % 128, 22 + ((i * 29) % 40), 0.6, 1.5), "#c8ecff");
    c.fill(box(0, 60, 128, 78), blocks("#303c5c", 20, 9, 35));
    for (const x of [26, 100]) { c.fill(poly([x - 6, 56], [x + 6, 56], [x + 5, 64], [x - 5, 64]), shaded("#a0a8b0", x, 60, 12)).fill(oval(x, 56, 6, 1.4), "#88c8f0"); }
    keeper(c, 42, 69, 27, ["#283058", "#8098d8", "#e8f4ff"], (d) => cloth(d, poly([6, 20], [18, 8], [46, 8], [58, 20]), "#f0d040", 32, 14, 40));
    dim(c);
    counter(c, "#7890b0", blocks("#404c70", 18, 7, 36), "#c8e0f8");
    c.fill(oval(86, 78, 7, 1), "#c8ecff"); glass(c, 42, "#80c8f0");
  },
  // Soup of the Day: one big pot under a wall of listening dishes.
  whey_point(c) {
    c.fill(ALL, plates("#4c5850", 26, 20, 41));
    windowed(c, box(6, 6, 122, 32), box(4, 4, 124, 34), "#808c80", (d, view) => {
      space(43, "#1c2c40")(d, view);
      for (const [x, r, lean] of [[24, 9, -0.5], [58, 12, 0.3], [94, 10, -0.3], [114, 6, 0.4]]) {
        d.fill(both(line(1.4, [x, 34], [x, 24]), view), "#a0a8a8");
        d.at(x, 20, 1, (e) => { e.fill(poly([-r, -2 + lean * r], [r, -2 - lean * r], [r * 0.5, 6 - lean * 4], [-r * 0.5, 6 + lean * 4]), shaded("#c8d0c8", 0, 0, r * 2)).fill(line(0.8, [0, 2], [-lean * 6, -8]), "#d8e0d8").fill(oval(-lean * 6, -8, 1), "#ff6050"); });
      }
    });
    for (const x of [44, 84]) c.fill(box(x - 1, 5, x + 1, 33), "#808c80");
    for (const [x, seed] of [[4, 1], [98, 2]]) {
      c.fill(box(x, 38, x + 26, 58), "#283430");
      for (let i = 0; i < 18; i++) c.fill(oval(x + 3 + (i % 6) * 4, 41 + Math.floor(i / 6) * 3.6, 0.9), ["#f0c050", "#60d080", "#304840", "#f07050"][(i * 7 + seed) % 4]);
      c.fill(sag(0.9, [x + 3, 53], [x + 23, 53], 4 * (seed === 1 ? 1 : -0.6)), "#80f0a0");
    }
    c.fill(box(0, 60, 128, 78), boards("#584838", 14, 45));
    c.fill(line(1, [64, 34], [64, 45]), "#202020");
    c.fill(sag(1.2, [52, 50], [76, 50], -7), "#303030");
    c.fill(round(48, 50, 80, 72, 9), shaded("#404850", 64, 58, 30)).fill(oval(64, 50, 17, 3.6), "#606c74").fill(oval(64, 50, 14.6, 2.6), "#e8b050");
    for (const [x, y] of [[57, 50], [66, 49.4], [72, 50.6]]) c.fill(oval(x, y, 1.6, 0.8), "#c86830");
    for (const [x, drift] of [[57, 3], [65, -3], [72, 2]]) c.fill(sag(1.6, [x, 47], [x + drift, 36], 0), "#f0f4e8", 0.22);
    keeper(c, 88, 66, 26, ["#405048", "#a8c0a0", "#f0ffe0"], (d) => cloth(d, poly([16, 20], [18, 4], [46, 4], [48, 20]), "#f8f4e8", 32, 12, 30));
    lamp(c, 36, 40, "#ffd890", 34, 0.4, 26);
    dim(c);
    counter(c, boards("#a88858", 28, 47, false), plates("#4c5850", 24, 14, 48), "#d8b880");
    for (const x of [42, 86]) c.fill(poly([x - 6, 74.6], [x + 6, 74.6], [x + 3.6, 78.6], [x - 3.6, 78.6]), "#e8e0d0").fill(oval(x, 74.6, 6, 1.3), "#e8a840");
  },
  // The Layer Below: strata of offices above, one respectable room beneath.
  terrine(c) {
    const layers = ["#e0b878", "#b86048", "#f0d8a0", "#985038", "#d8a060", "#7c3c30"];
    const wave = smooth(51);
    c.fill(ALL, (x, y) => { const at = y / 8.4 + wave(x * 0.03, 2) * 0.7; const color = rgb(layers[Math.floor(at) % layers.length]); return color.map((part) => part * (at % 1 < 0.1 ? 0.65 : 0.9 + wave(x * 0.6, y * 0.6) * 0.14)); });
    for (const x of [8, 45, 83, 120]) { c.fill(box(x - 4.5, 0, x + 4.5, 62), shaded("#f0e4c8", x, 28, 34, 0.5)); for (const groove of [-2, 0.4, 2.6]) c.fill(box(x + groove, 6, x + groove + 0.8, 58), "#b09c78"); c.fill(box(x - 6, 0, x + 6, 5), "#fff8e0").fill(box(x - 6, 57, x + 6, 62), "#fff8e0"); }
    flag(c, 18, 6, 18, 32, ["#a82830", "#f0d068"]); flag(c, 92, 6, 18, 32, ["#a82830", "#f0d068"]);
    c.fill(oval(64, 22, 14), "#c89c48").fill(oval(64, 22, 12), shaded("#fff0c8", 64, 22, 26, 0.3));
    for (let i = 0; i < 4; i++) c.fill(round(56 + i * 1.6, 27 - i * 4, 72 - i * 1.6, 30.4 - i * 4, 1), i % 2 ? "#d85048" : "#a82830");
    for (const x of [27, 101]) { c.fill(box(x - 0.6, 44, x + 0.6, 50), "#c89c48"); bulb(c, x, 43, "#ffe0a0", 22, 0.5); }
    c.fill(box(0, 62, 128, 78), blocks("#8c5840", 24, 8, 54));
    keeper(c, 86, 68, 27, ["#7c2c28", "#d07860", "#ffd8b8"], (d) => d.fill(poly([22, 64], [32, 52], [42, 64]), "#f8f4e8").fill(poly([32, 56], [24, 52], [24, 60]), DARK).fill(poly([32, 56], [40, 52], [40, 60]), DARK));
    dim(c, 0.35);
    counter(c, "#f8ecd0", blocks("#b89868", 32, 14, 55), "#c89c48");
    glass(c, 42, "#a82830"); glass(c, 86, "#a82830");
  },
  // The Cooling Rack: molds on every wall, and nobody wriggles until last orders.
  the_mold(c) {
    c.fill(ALL, plates("#b89c68", 32, 30, 61));
    const shape = { star: (x, y, r) => poly(...Array.from({ length: 10 }, (_, i) => [x + Math.sin(i * Math.PI / 5) * r * (i % 2 ? 0.5 : 1), y - Math.cos(i * Math.PI / 5) * r * (i % 2 ? 0.5 : 1)])), dome: (x, y, r) => both(oval(x, y + r * 0.6, r, r * 1.5), box(0, 0, 128, y + r * 0.6)), square: (x, y, r) => round(x - r * 0.85, y - r * 0.85, x + r * 0.85, y + r * 0.85, 2), flower: (x, y, r) => ({ bounds: [x - r, y - r, x + r, y + r], inside: (px, py) => Math.hypot(px - x, py - y) < r * (0.78 + 0.2 * Math.cos(Math.atan2(py - y, px - x) * 6)) }) };
    const kinds = Object.values(shape);
    for (let row = 0; row < 2; row++) for (let i = 0; i < 6; i++) {
      const [x, y, make] = [12 + i * 20.8, 14 + row * 23, kinds[(i + row * 3) % 4]];
      c.fill(make(x, y, 9.4), "#fff0c0").fill(make(x + 0.5, y + 0.6, 8.2), "#604828").fill(make(x + 0.9, y + 1.2, 7), shaded((i + row) % 3 ? "#806038" : "#e07060", x, y, 14));
    }
    for (const y of [25.6, 48.6]) c.fill(box(0, y, 128, y + 1.8), "#887048").fill(box(0, y, 128, y + 0.6), "#fff0c0");
    for (const x of [22, 64, 106]) lamp(c, x, 4, "#ffe8b0", 0, 0.32, 36);
    c.fill(box(0, 56, 128, 78), plates("#786040", 21, 11, 64));
    for (let i = 0; i < 5; i++) { const x = 8 + i * 28; c.fill(both(oval(x, 64, 7, 8), box(0, 0, 128, 63)), shaded(["#e07060", "#70b080", "#e0b040"][i % 3], x, 58, 12)).fill(box(x - 8, 63, x + 8, 64.4), "#d8d8d0"); }
    keeper(c, 86, 69, 27, ["#805020", "#f0c878", "#fff8d8"], (d) => { d.fill(box(10, 18, 54, 23), "#fff8e0"); for (let i = 0; i < 6; i++) d.fill(poly([12 + i * 7, 18], [15.5 + i * 7, 9], [19 + i * 7, 18]), "#fff8e0"); });
    dim(c, 0.35);
    counter(c, "#d8d8d0", plates("#907850", 32, 14, 66), "#ffffff");
    c.fill(both(oval(42, 78.6, 5, 6), box(0, 0, 128, 78.6)), shaded("#f07868", 42, 75, 8)); glass(c, 88, "#f0d060");
  },
  // Clear Ice: the records of the Accord, frozen in the walls, and drinks that never warm.
  isinglass(c) {
    c.fill(ALL, cloudy("#5888b8", "#e8f8ff", 71, 0.07));
    const cracks = randomizer(72);
    for (let i = 0; i < 16; i++) { const [x, y] = [cracks() * 128, cracks() * 60]; c.fill(line(0.6, [x, y], [x + cracks() * 24 - 12, y + cracks() * 16], [x + cracks() * 40 - 20, y + 16 + cracks() * 10]), "#ffffff", 0.75); }
    for (let row = 0; row < 3; row++) for (let i = 0; i < 9; i++) if ((i + row) % 5 !== 3) { const [x, y] = [6 + i * 14 + row * 3, 8 + row * 15]; c.at(x, y, 1, (d) => d.fill(poly([-4, -4.6], [3, -5.4], [4, 4.4], [-3, 5.2]), "#d8c890", 0.55).fill(line(0.6, [-2, -2], [2, -2.4]), "#806840", 0.6).fill(line(0.6, [-2, 0], [2.4, -0.4]), "#806840", 0.6).fill(oval(1.4, 2.6, 1), "#c04040", 0.6)); }
    c.fill(poly([0, 0], [0, 26], [7, 9], [13, 20], [20, 5], [28, 16], [36, 3], [46, 12], [52, 0]), "#f4fcff", 0.8).fill(poly([128, 0], [128, 30], [121, 10], [114, 22], [106, 6], [97, 14], [88, 3], [78, 10], [72, 0]), "#f4fcff", 0.8);
    c.glow(64, 26, 44, "#a0e8ff", 0.4);
    c.fill(box(0, 58, 128, 78), cloudy("#305880", "#90c0e0", 74, 0.1));
    for (const x of [12, 30, 98, 116]) { c.fill(poly([x - 6, 66], [x - 5, 54], [x + 1, 51], [x + 6, 55], [x + 6, 66]), shaded("#c0e8f8", x, 58, 12, 0.7)); }
    for (const [x, color] of [[12, "#60c0f0"], [30, "#f0f8ff"], [98, "#80e0e0"], [116, "#60c0f0"]]) bottle(c, x, 54, 10, color);
    keeper(c, 42, 69, 28, ["#385890", "#b8e0f8", "#ffffff"], (d) => { cloth(d, poly([8, 64], [12, 52], [32, 58], [52, 52], [56, 64]), "#f8f8ff", 32, 58, 40, 0.7); d.fill(oval(32, 12, 22, 7), "#f0f0f8"); });
    dim(c, 0.25);
    counter(c, "#e8faff", cloudy("#6090c0", "#c8ecff", 76, 0.12), "#ffffff");
    glass(c, 42, "#a0e0f8"); c.fill(poly([83, 78.6], [83, 73.6], [88, 73], [89, 78.6]), "#ffffff");
  },
  // The Level Lawn: a pink conservatory, where noise is by appointment.
  blancmange(c) {
    c.fill(ALL, down("#ffd8e0", "#ffb8c8", 0, 60));
    windowed(c, round(12, 6, 116, 74, 34), round(8, 2, 120, 78, 36), "#fffaf0", (d, view) => {
      d.fill(view, down("#b8d8f8", "#ffe8e8", 6, 40)).fill(both(box(0, 42, 128, 80), view), "#98cc80").fill(both(box(0, 42, 128, 43.4), view), "#c0e8a0");
      for (let i = 0; i < 8; i += 2) d.fill(both(box(i * 16, 43.4, i * 16 + 16, 80), view), "#88c074");
      for (const [x, r] of [[24, 6], [38, 5], [92, 5], [106, 6]]) d.fill(both(oval(x, 38, r, r * 1.1), view), shaded("#60a060", x, 37, r * 2)).fill(both(box(x - 0.8, 42, x + 0.8, 46), view), "#806050");
      d.fill(both(poly([56, 42], [58, 30], [64, 24], [70, 30], [72, 42]), view), shaded("#ffc8d0", 64, 34, 18)).fill(both(box(62.6, 20, 65.4, 25), view), "#e87890");
    });
    for (const x of [38, 64, 90]) c.fill(box(x - 0.9, 3, x + 0.9, 60), "#fffaf0"); c.fill(box(10, 24, 118, 25.6), "#fffaf0");
    for (const x of [4, 124]) for (let i = 0; i < 6; i++) { c.fill(oval(x + Math.sin(i * 2) * 4, 54 - i * 7, 5), shaded("#60a868", x, 50 - i * 7, 9)).fill(oval(x + Math.cos(i * 3) * 3, 52 - i * 7, 1.8), i % 2 ? "#ff80a0" : "#fff0f4"); }
    c.fill(box(0, 60, 128, 78), blocks("#f0b0bc", 16, 9, 83));
    keeper(c, 42, 69, 27, ["#a05870", "#ffc8d8", "#fffaff"], (d) => { d.fill(oval(32, 15, 17, 6), "#f8f8f8"); d.fill(poly([24, 60], [32, 54], [40, 60], [40, 64], [24, 64]), "#ffffff"); });
    counter(c, "#fffaf4", blocks("#e8a0b0", 32, 14, 84), "#ffd0d8");
    c.fill(round(82, 72.4, 91, 78.6, 2), "#fffaf4").fill(line(0.9, [91, 74], [93, 75], [91, 77]), "#e8a0b0").fill(sag(1, [86, 71], [87, 65], 0), "#ffffff", 0.5); glass(c, 42, "#ffb0c0");
  },
  // The Slipway: a hull on the stocks outside, and sparks to drink by.
  skin_yard(c) {
    c.fill(ALL, plates("#605848", 24, 18, 91));
    windowed(c, box(5, 6, 123, 46), box(2, 3, 126, 49), "#a09070", (d, view) => {
      space(92, "#28202c", 40)(d, view);
      for (let i = 0; i < 9; i++) d.fill(both(line(1.2, [i * 17 - 4, 46], [i * 17 + 8, 6]), view), "#4c4640").fill(both(line(1.2, [i * 17 + 8, 46], [i * 17 - 4, 6]), view), "#3c3834");
      d.fill(both(poly([10, 28], [30, 17], [84, 14], [116, 26], [104, 37], [34, 39]), view), shaded("#d8c898", 60, 26, 76, 0.55)).fill(both(poly([46, 15.6], [84, 14], [98, 19.4], [90, 38], [58, 38.6]), view), "#584c40");
      for (let i = 0; i < 7; i++) d.fill(both(line(1.2, [50 + i * 7, 15.6 + i * 0.4], [58 + i * 5.6, 38]), view), "#e8a048");
      d.fill(both(line(1, [46, 27], [98, 27]), view), "#e8a048").fill(both(box(16, 27, 40, 29), view), "#b83830").fill(both(oval(104, 26, 3.4, 2.4), view), "#ffd070");
    });
    for (const [x, y] of [[61, 19], [85, 33], [36, 22]]) { bulb(c, x, y, "#a0e0ff", 13, 0.9); for (let i = 0; i < 7; i++) c.fill(line(0.6, [x + Math.cos(i * 2.2) * 3, y + Math.sin(i * 2.2) * 3], [x + Math.cos(i * 2.2) * 6, y + Math.sin(i * 2.2) * 6 + 2]), "#ffe8a0"); }
    c.fill(box(0, 54, 128, 78), plates("#483c34", 18, 12, 95));
    for (let i = 0; i < 17; i++) c.fill(poly([i * 8, 50], [i * 8 + 4, 50], [i * 8 + 1, 54], [i * 8 - 3, 54]), i % 1 ? "#202020" : "#e0b030");
    keeper(c, 86, 69, 27, ["#503828", "#c89868", "#ffe8c0"], (d) => { cloth(d, poly([14, 26], [16, 10], [48, 10], [50, 26]), "#606870", 32, 16, 30); d.fill(box(19, 16, 45, 22), "#182430"); });
    dim(c);
    counter(c, "#a8a090", plates("#5c5040", 22, 14, 96), "#e8dcc0");
    glass(c, 42, "#e8a030"); c.fill(line(1.8, [82, 78], [90, 76]), "#889098").fill(oval(90.4, 75.8, 1.8), "#889098");
  },
  // The Spirit Level: every surface ruled, and a bubble in the middle to check it by.
  set_point(c) {
    c.fill(ALL, blocks("#707c78", 32, 12, 101));
    for (let i = 0; i <= 64; i++) c.fill(box(i * 2, 0, i * 2 + 0.7, i % 5 ? 2.4 : 5), "#181c1c");
    for (let i = 0; i <= 30; i++) for (const side of [0, 1]) c.fill(box(side ? 128 - (i % 5 ? 2.4 : 5) : 0, i * 2, side ? 128 : i % 5 ? 2.4 : 5, i * 2 + 0.7), "#181c1c");
    c.fill(round(18, 13, 110, 27, 7), shaded("#c89838", 64, 18, 60, 0.5)).fill(round(21, 15.6, 107, 24.4, 4.4), "#285018").fill(round(21.6, 16.2, 106.4, 23.8, 3.8), down("#a0e840", "#50a020", 16, 24));
    c.fill(round(55, 16.8, 71, 21, 2.2), "#e8ffc0").fill(box(52, 15.6, 53, 24.4), "#142008").fill(box(74, 15.6, 75, 24.4), "#142008");
    c.glow(64, 20, 34, "#a0f050", 0.24);
    windowed(c, box(12, 34, 44, 54), box(10, 32, 46, 56), "#c0c8c0", (d, view) => { space(104)(d, view); planet(d, 24, 58, 15, "#606050", "#d8d8b0", 9, view); d.fill(both(line(1, [28, 40], [44, 37]), view), "#ff5040"); });
    windowed(c, box(84, 34, 116, 54), box(82, 32, 118, 56), "#c0c8c0", (d, view) => { space(107)(d, view); d.fill(both(poly([92, 44], [102, 40], [108, 44], [102, 48]), view), "#c8c0a0").fill(both(box(88, 43, 93, 45), view), "#b04030"); });
    c.fill(box(0, 60, 128, 78), blocks("#48524e", 32, 9, 108)).fill(box(0, 59, 128, 60.6), "#c83830");
    keeper(c, 86, 69, 27, ["#484c40", "#b0b890", "#f8ffd8"], (d) => { d.fill(box(8, 24, 56, 27), "#c89838"); for (let i = 0; i < 9; i++) d.fill(box(11 + i * 5, 24, 12 + i * 5, 26), DARK); });
    dim(c);
    counter(c, "#b0b8b0", blocks("#58625e", 32, 14, 109), "#e8f0e8");
    for (let i = 0; i <= 32; i++) c.fill(box(i * 4, 77, i * 4 + 0.7, i % 5 ? 78.4 : 79.6), "#282c2c");
    glass(c, 42, "#a0e040"); glass(c, 86, "#a0e040");
  },
  // The Raft: no walls, some lanterns, and an ocean that curls up at the edges.
  meniscus(c) {
    c.fill(ALL, down("#182858", "#f09878", 0, 44));
    const random = randomizer(111);
    for (let i = 0; i < 34; i++) c.fill(oval(random() * 128, random() * 20, 0.5), "#e8f0ff");
    planet(c, 100, 15, 8, "#6c5890", "#f8e0d0", 12);
    const sea = { bounds: [0, 26, 128, 88], inside: (x, y) => y > 44 - ((x - 64) / 64) ** 4 * 16 };
    c.fill(sea, down("#58a0c0", "#103860", 30, 72));
    for (let i = 0; i < 60; i++) { const [x, y] = [random() * 128, 46 + random() * 20]; c.fill(both(oval(x, y, 1.5 + random() * 4, 0.5), sea), random() > 0.5 ? "#ffc0a0" : "#90d8e8", 0.8); }
    for (const [x, y, s] of [[34, 45, 0.7], [90, 47, 0.9]]) c.at(x, y, s, (d) => d.fill(poly([-9, 0], [9, 0], [7, 3], [-7, 3]), "#503020").fill(line(0.9, [0, 0], [0, -11]), "#402818").fill(poly([1, -11], [8, -3], [1, -2]), "#e87830").fill(oval(-4, -2.4, 1.6), "#40b0a8"));
    for (const x of [5, 123]) c.fill(line(3, [x, 0], [x, 78]), shaded("#785030", x, 40, 60));
    c.fill(poly([0, 0], [128, 0], [128, 4], [96, 9], [64, 4], [32, 9], [0, 4]), shaded("#e07830", 50, 0, 90, 0.6));
    for (let i = 1; i < 8; i += 2) c.fill(poly([i * 16 - 8, 0], [i * 16, 0], [i * 16, 6], [i * 16 - 8, 6]), "#f8e8c8", 0.75);
    c.fill(sag(0.7, [5, 9], [64, 7], 8), "#201820").fill(sag(0.7, [64, 7], [123, 9], 8), "#201820");
    for (const [x, y, color] of [[20, 16, "#ffd060"], [35, 19, "#ff8050"], [50, 16, "#80e8c0"], [78, 16, "#ff8050"], [93, 19, "#ffd060"], [108, 16, "#80e8c0"]]) { c.fill(round(x - 2.6, y - 2, x + 2.6, y + 4.6, 2), mix(rgb(color), [255, 255, 255], 0.35)); c.glow(x, y + 1, 15, color, 0.55); }
    c.fill(box(0, 66, 128, 78), boards("#6c4830", 9, 113, false));
    keeper(c, 42, 70, 27, ["#0c5468", "#38b8c0", "#c8fff0"], (d) => cloth(d, poly([10, 24], [16, 14], [48, 14], [54, 24], [32, 20]), "#e87830", 32, 18, 36));
    counter(c, boards("#b07c48", 40, 114, false), boards("#5c3c28", 7, 115), "#e0a868");
    c.fill(sag(1.4, [0, 83], [64, 83], 3), "#d8c090").fill(sag(1.4, [64, 83], [128, 83], 3), "#d8c090"); glass(c, 86, "#50d8d0");
  },
  // The Argument: cables overhead, neon, and a different sign over every table.
  surface_tension(c) {
    c.fill(ALL, plates("#243c4c", 19, 15, 121));
    for (let i = 0; i < 9; i++) c.fill(sag(1.2 + (i % 3) * 0.7, [-4, 2 + i * 1.7], [132, 1 + ((i * 5) % 13)], 7 + ((i * 7) % 12)), shaded(["#d86828", "#184858", "#58a0a8", "#101820"][i % 4], 40, 6, 90));
    const neon = (color, ...lines) => { for (const [ax, ay, bx, by] of lines) c.glow((ax + bx) / 2, (ay + by) / 2, 17, color, 0.3); for (const [ax, ay, bx, by] of lines) c.fill(line(1.7, [ax, ay], [bx, by]), color).fill(line(0.7, [ax, ay], [bx, by]), "#ffffff"); };
    neon("#ff7828", [14, 42, 20, 28], [20, 28, 26, 42], [16.6, 37, 23.4, 37]); neon("#30e8e0", [34, 28, 34, 38], [34, 41.6, 34, 42]);
    neon("#ff4080", [52, 30, 60, 34], [60, 34, 52, 38], [62, 42, 72, 42]); neon("#a0f050", [88, 35, 96, 27], [96, 27, 104, 35], [104, 35, 96, 43], [96, 43, 88, 35]); neon("#30e8e0", [112, 28, 120, 28], [116, 28, 116, 42]);
    for (const [x, y, color, turn] of [[10, 50, "#e8e0c8", -0.1], [30, 52, "#f0b060", 0.12], [98, 51, "#e8e0c8", 0.08], [118, 53, "#90d8c8", -0.14]]) c.fill(poly([x - 7, y - 4 + turn * 14], [x + 7, y - 4 - turn * 14], [x + 7, y + 4 - turn * 14], [x - 7, y + 4 + turn * 14]), color).fill(line(0.8, [x - 4, y - 1.4], [x + 4, y - 1.4]), DARK).fill(line(0.8, [x - 4, y + 1.2], [x + 2, y + 1.2]), DARK);
    c.fill(box(0, 59, 128, 78), plates("#182834", 14, 10, 124));
    for (const x of [12, 118]) c.fill(round(x - 7, 58, x + 7, 76, 2), shaded("#c86020", x, 64, 18)).fill(box(x - 7, 63, x + 7, 64.4), "#40200c").fill(box(x - 7, 70, x + 7, 71.4), "#40200c");
    keeper(c, 86, 69, 27, ["#601c08", "#f08038", "#ffd8a0"], (d) => { d.fill(line(3, [14, 30], [20, 14], [44, 14], [50, 30]), "#30e8e0"); d.fill(oval(14, 32, 5), "#203840").fill(oval(50, 32, 5), "#203840"); });
    dim(c);
    counter(c, "#3c6470", plates("#203440", 17, 14, 126), "#50d8d8");
    glass(c, 42, "#30e8c0"); glass(c, 88, "#ff8030");
  },
  // No Questions: shutters, dust in the light, and a great deal of nothing outside.
  slack(c) {
    c.fill(ALL, cloudy("#5c3c24", "#a87848", 131, 0.09, 2));
    const slats = box(30, 8, 98, 46);
    c.fill(box(27, 5, 101, 49), shaded("#684428", 64, 26, 70)).fill(slats, down("#ffe0a0", "#e8a058", 8, 46));
    c.fill(both(poly([26, 46], [44, 36], [58, 40], [76, 33], [102, 46]), slats), "#c07c48").fill(both(oval(82, 18, 5), slats), "#fffbe0").glow(82, 18, 30, "#ffe8a0", 0.5);
    for (let i = 0; i < 9; i++) c.fill(poly([30, 9 + i * 4.3], [98, 9 + i * 4.3], [98, 11 + i * 4.3], [30, 11 + i * 4.3]), shaded("#7c5030", 64, 9 + i * 4.3, 90));
    c.fill(box(63, 6, 65, 48), "#684428");
    for (let i = 0; i < 5; i++) c.each(poly([34 + i * 13, 48], [40 + i * 13, 48], [20 + i * 13, 78], [8 + i * 13, 78]), (at) => { for (let k = 0; k < 3; k++) c.colors[at * 3 + k] += [46, 32, 14][k]; });
    const random = randomizer(134);
    shelf(c, 3, 23, 24, 5, ["#a87840", "#587048", "#905030"], "#50301c", "bottles"); shelf(c, 3, 23, 41, 6, ["#a87840", "#c0a070"], "#50301c", "bottles"); shelf(c, 105, 125, 24, 7, ["#905030", "#587048", "#c0a070"], "#50301c", "bottles");
    c.fill(box(107, 32, 123, 47), "#e8d8b0").fill(box(109, 34, 121, 40), "#a88860").fill(line(0.9, [109, 43], [121, 43]), "#604028").fill(oval(115, 37, 2.4), "#604028");
    c.fill(box(0, 60, 128, 78), boards("#64402a", 13, 136));
    for (let i = 0; i < 46; i++) c.fill(oval(random() * 128, random() * 74, 0.5), "#ffe8b8", 0.7);
    keeper(c, 42, 69, 27, ["#443020", "#b08c60", "#f8e0b0"], (d) => { cloth(d, oval(32, 20, 29, 5), "#b04830", 32, 18, 44); cloth(d, poly([17, 19], [21, 3], [43, 3], [47, 19]), "#b04830", 32, 11, 26); d.fill(box(17.6, 14, 46.4, 18), "#f0d8a0"); });
    dim(c, 0.35);
    counter(c, boards("#a07044", 26, 137, false), boards("#583824", 10, 138), "#d0a068");
    glass(c, 86, "#c88838"); c.fill(oval(44, 78, 2, 0.8), "#f0c040");
  },
  // The Gutter: green cloud pouring past, and every courier's best time chalked up.
  runnel(c) {
    c.fill(ALL, plates("#2c5448", 30, 22, 141));
    windowed(c, round(6, 7, 88, 45, 5), round(3, 4, 91, 48, 6), "#70a888", (d, view) => {
      const flow = smooth(142);
      d.fill(view, (x, y) => { const at = y * 0.3 + Math.sin(x * 0.05 + 1) * 1.6; return mix(rgb("#0c4838"), rgb("#a0f8b8"), clamp(flow(x * 0.03 + 2, at * 1.6) * 0.8 + Math.sin(at * 2.6) * 0.24 + 0.1)); });
      d.fill(both(poly([54, 22], [68, 18], [74, 20], [68, 24], [58, 25]), view), "#e8f0f0").fill(both(poly([54, 22], [58, 25], [50, 25.4]), view), "#e87830").fill(both(line(1, [28, 26.6], [50, 24]), view), "#ffffff", 0.6);
      d.fill(both(poly([20, 36], [28, 34], [32, 35], [28, 37.4]), view), "#d8e8d8").fill(both(line(0.8, [8, 38], [19, 36.4]), view), "#ffffff", 0.6);
    });
    c.fill(box(96, 5, 125, 47), "#a07848").fill(box(98, 7, 123, 45), "#1c3428");
    const random = randomizer(143);
    for (let row = 0; row < 8; row++) { const y = 11 + row * 4.4; c.fill(line(0.9, [100, y], [107 + random() * 5, y]), "#e8f8e8", 0.85).fill(line(0.9, [115, y], [121, y]), row === 0 ? "#f0d050" : "#e8f8e8", 0.85); }
    for (const x of [24, 70]) lamp(c, x, 5, "#d0ffb0", 0, 0.3, 26);
    for (const [y, color] of [[50, "#1c3c34"], [54, "#48806c"]]) c.fill(box(0, y, 128, y + 3), color);
    c.fill(box(0, 58, 128, 78), plates("#1c3830", 16, 10, 145));
    for (const [x, color] of [[8, "#e87830"], [20, "#f0d050"], [104, "#e87830"], [118, "#50b0d8"]]) c.fill(round(x - 5.4, 60, x + 5.4, 72, 2), shaded(color, x, 65, 12)).fill(box(x - 5.4, 64, x + 5.4, 65.4), BLACK, 0.5);
    keeper(c, 42, 69, 27, ["#0c4838", "#48c890", "#d0ffd8"], (d) => { d.fill(box(10, 22, 54, 26), "#403028"); for (const x of [23, 41]) d.fill(oval(x, 24, 7, 6), "#a07848").fill(oval(x, 24, 4.8, 4), "#b0f8ff"); });
    dim(c);
    counter(c, "#68b090", plates("#2c5448", 20, 14, 147), "#b8f0c8");
    glass(c, 42, "#a0f070"); glass(c, 86, "#a0f070");
  },
  // The Fifth Quarter: where four welded ships meet, and none of the walls agree.
  loose_ends(c) {
    c.fill(box(0, 0, 40, 88), plates("#70402c", 14, 12, 151)).fill(poly([40, 0], [76, 0], [66, 88], [34, 88]), plates("#486870", 11, 18, 152)).fill(poly([76, 0], [104, 0], [98, 88], [66, 88]), boards("#786850", 7, 153)).fill(poly([104, 0], [128, 0], [128, 88], [98, 88]), plates("#50583c", 17, 9, 154));
    for (const [a, b] of [[[40, 0], [34, 78]], [[76, 0], [66, 78]], [[104, 0], [98, 78]]]) for (let i = 0; i < 26; i++) c.fill(oval(a[0] + ((b[0] - a[0]) * i) / 25, a[1] + ((b[1] - a[1]) * i) / 25, 1.5), i % 2 ? "#a8a098" : "#686460");
    flag(c, 6, 4, 13, 22, ["#b83830", "#f0e0b0"]); flag(c, 48, 3, 13, 22, ["#2890a0", "#ff9840"]); flag(c, 83, 4, 12, 22, ["#e0b840", "#704018"]); flag(c, 111, 3, 12, 22, ["#7048a0", "#e0e0f0"]);
    windowed(c, oval(28, 36, 8), oval(28, 36, 10), "#a87050", (d, view) => space(155)(d, view));
    windowed(c, round(44, 30, 62, 46, 2), round(42, 28, 64, 48, 3), "#90b0b8", (d, view) => { space(156)(d, view); planet(d, 58, 44, 8, "#405830", "#b0e090", 5, view); });
    windowed(c, poly([80, 32], [92, 32], [94, 46], [77, 46]), poly([78, 30], [94, 30], [97, 48], [74, 48]), "#a08858", (d, view) => space(157)(d, view));
    c.fill(sag(1.6, [100, 38], [128, 34], 6), "#d0782c"); bulb(c, 114, 41, "#ffc060", 22, 0.7); bulb(c, 37, 14, "#ffc060", 18, 0.5); bulb(c, 72, 14, "#ffc060", 18, 0.5);
    c.fill(box(0, 60, 128, 78), plates("#383430", 20, 11, 158));
    keeper(c, 86, 69, 27, ["#3c3830", "#a8a088", "#f4f0d8"], (d) => { d.fill(poly([14, 20], [30, 12], [30, 24], [12, 28]), "#2890a0").fill(poly([30, 12], [50, 18], [52, 28], [30, 24]), "#b83830"); d.fill(line(1, [38, 40], [46, 46]), DARK).fill(line(1, [39, 45], [45, 41]), DARK); });
    dim(c);
    c.fill(box(0, 74, 128, 79), BLACK, 0.4);
    c.fill(box(0, 77, 44, 81), "#c08850").fill(box(44, 77, 92, 81), "#a0b0b8").fill(box(92, 77, 128, 81), "#c8b058").fill(box(0, 81, 44, 88), boards("#5c3820", 9, 159)).fill(box(44, 81, 92, 88), plates("#40505c", 12, 9, 160)).fill(box(92, 81, 128, 88), boards("#605028", 6, 161, false));
    glass(c, 42, "#70f0b0"); glass(c, 88, "#ff9040");
  },
  // The Drink: under the violet sea, where things swim past and look in.
  undertow(c) {
    c.fill(ALL, down("#0c1038", "#1c1c50", 0, 60));
    windowed(c, round(4, 5, 124, 52, 22), round(0, 1, 128, 56, 25), "#6058a0", (d, view) => {
      d.fill(view, down("#6858d0", "#101040", 0, 52));
      for (let i = 0; i < 6; i++) d.fill(both(poly([20 + i * 18, 0], [28 + i * 18, 0], [14 + i * 20, 56], [0 + i * 20, 56]), view), "#b0a0ff", 0.13);
      for (const [x, tall] of [[12, 20], [20, 28], [104, 30], [114, 22], [96, 14]]) d.fill(both({ bounds: [x - 6, 52 - tall, x + 6, 54], inside: (px, py) => Math.abs(px - x - Math.sin(py * 0.3 + x) * 2.4) < 1.6 }, view), "#30a088");
      for (const [x, y, s, color] of [[44, 17, 1, "#f0a0e0"], [54, 23, 0.7, "#f0a0e0"], [37, 26, 0.6, "#f0a0e0"], [88, 38, 0.8, "#80f0f0"]]) d.at(x, y, s, (e) => e.fill(oval(0, 0, 5, 2.6), color).fill(poly([-4, 0], [-8.4, -3.4], [-8.4, 3.4]), color).fill(oval(2.8, -0.6, 0.8), DARK));
      const beast = "#241850";
      d.fill(both(oval(84, 23, 20, 9), view), beast).fill(both(poly([102, 22], [116, 13], [114, 24], [117, 33]), view), beast).fill(both(oval(72, 20.6, 2.8), view), "#f8e870").fill(both(oval(72, 20.6, 1.2, 2.2), view), DARK).glow(72, 20.6, 10, "#f8e870", 0.6);
    });
    for (const x of [34, 64, 94]) c.fill(box(x - 1.2, 2, x + 1.2, 56), "#6058a0");
    for (const [x, y, r] of [[27, 40, 1.4], [28.6, 34, 1], [26.6, 29, 0.8], [58, 42, 1.2], [57, 36, 0.9]]) c.fill(without(oval(x, y, r), oval(x, y, r * 0.5)), "#d8d0ff");
    c.fill(box(0, 59, 128, 78), cloudy("#181440", "#383078", 175, 0.1));
    for (const [x, color] of [[8, "#f0a0e0"], [22, "#80f0f0"], [106, "#80f0f0"], [120, "#f0a0e0"]]) { c.fill(both(oval(x, 66, 6, 7), box(0, 0, 128, 64)), color, 0.6); for (let i = -2; i <= 2; i++) c.fill(sag(0.9, [x + i * 2, 64], [x + i * 2.4, 74], 0), color, 0.6); c.glow(x, 62, 16, color, 0.5); }
    keeper(c, 86, 69, 27, ["#301c68", "#9070e0", "#e0d0ff"], (d) => { d.fill(line(1.6, [32, 16], [36, 2], [44, 4]), "#9070e0").fill(oval(45, 5, 4), "#f0ffb0").glow(45, 5, 20, "#f0ffb0", 0.8); });
    counter(c, "#4c48a0", cloudy("#141038", "#302868", 176, 0.14), "#a0a0f0");
    glass(c, 42, "#d080ff"); glass(c, 86, "#80f0f0");
  },
  // The Mouth: the planet has made you a room, and is thrilled you like it.
  agar(c) {
    const flesh = smooth(181);
    c.fill(ALL, (x, y) => { const vein = Math.abs(flesh(x * 0.055, y * 0.055) - 0.5); return vein < 0.035 ? rgb("#a0e858") : mix(rgb("#78285c"), rgb("#f090c8"), clamp(vein * 1.8 + 0.24 - y * 0.003)); });
    windowed(c, oval(64, 25, 33, 18), oval(64, 25, 38, 23), "#ffb0d8", (d, view) => {
      d.fill(view, down("#ffd890", "#ff90a0", 8, 44)).fill(both(oval(44, 46, 24, 13), view), "#c84890").fill(both(oval(86, 48, 24, 16), view), "#a83878");
      for (const [x, y, r] of [[48, 24, 4], [60, 17, 3], [76, 26, 5], [84, 15, 2.4]]) d.fill(both(oval(x, y, r), view), "#c8f880").fill(both(line(0.8, [x, y], [x + 1, y + 16]), view), "#80b040");
    });
    for (let i = 0; i < 11; i++) { const angle = Math.PI * (1.1 + i * 0.08); c.at(64 + Math.cos(angle) * 34, 25 + Math.sin(angle) * 19.6, 1, (d) => d.fill(round(-2.6, -2, 2.6, 4.4, 2), "#fffaf0")); }
    for (const [x, y, r] of [[12, 16, 6], [112, 12, 7], [18, 44, 5], [108, 44, 6]]) { c.fill(oval(x, y, r + 1), "#602048").fill(oval(x, y, r), "#fffaf4").fill(oval(x + (64 - x) * 0.03, y + 1, r * 0.55), "#70b830").fill(oval(x + (64 - x) * 0.03, y + 1, r * 0.3), DARK).fill(oval(x - r * 0.25, y - r * 0.3, r * 0.2), "#ffffff"); }
    c.fill(box(0, 58, 128, 78), cloudy("#581c48", "#b04c88", 184, 0.12));
    for (let i = 0; i < 8; i++) c.fill(oval(8 + i * 16, 60, 9, 4), shaded("#e078b0", 8 + i * 16, 58, 16));
    keeper(c, 42, 69, 27, ["#7c2868", "#ff98d0", "#ffe8f8"], (d) => { for (const x of [20, 32, 44]) d.fill(line(2, [x, 20], [x + 1, 8]), "#a0e858").fill(oval(x + 1, 7, 3.4), "#d8ff90"); });
    dim(c, 0.3);
    counter(c, "#ff9cc0", cloudy("#90305c", "#d8608c", 186, 0.16), "#ffd0e0");
    glass(c, 86, "#b0f060");
  },
  // The Bud: a glass roof, warm walls, and small round regulars still growing.
  the_dish(c) {
    c.fill(ALL, cloudy("#a890b8", "#f0e0f4", 191, 0.06));
    windowed(c, both(oval(64, 40, 60, 38), box(0, 0, 128, 40)), both(oval(64, 41, 64, 41), box(0, 0, 128, 43)), "#d8c8e8", (d, view) => {
      space(192, "#301c48")(d, view); planet(d, 94, 26, 14, "#702860", "#f0a0d8", 14, view);
      for (const [x, y, r, color] of [[34, 28, 9, "#b0e870"], [50, 18, 5, "#ffb0d0"], [22, 34, 5, "#ffb0d0"], [62, 32, 6, "#f8e090"], [74, 14, 3.4, "#b0e870"]]) { d.fill(both(oval(x, y, r), view), color, 0.55).fill(both(without(oval(x, y, r), oval(x, y, r - 1)), view), color); for (let i = 0; i < 5; i++) d.fill(both(oval(x + Math.cos(i * 2.4) * r * 0.5, y + Math.sin(i * 2.4) * r * 0.5, r * 0.13), view), "#ffffff", 0.7); }
    });
    for (const angle of [-2.6, -2.1, -1.57, -1.04, -0.54]) c.fill(both(line(1, [64, 40], [64 + Math.cos(angle) * 62, 40 + Math.sin(angle) * 40]), box(0, 0, 128, 40)), "#d8c8e8", 0.6);
    for (const [x, y, r, color] of [[8, 54, 6, "#f0a8d0"], [21, 56, 4, "#b8e880"], [104, 55, 5, "#b8e880"], [119, 53, 7, "#f0a8d0"], [33, 57, 3, "#f0a8d0"]]) c.fill(oval(x, y, r), shaded(color, x, y, r * 2, 0.8)).fill(oval(x - r * 0.3, y, r * 0.12), DARK).fill(oval(x + r * 0.3, y, r * 0.12), DARK).fill(oval(x - r * 0.35, y - r * 0.4, r * 0.16), "#ffffff");
    c.fill(box(0, 59, 128, 78), cloudy("#806890", "#c0a0c8", 195, 0.09));
    keeper(c, 86, 69, 27, ["#504070", "#c8b0f0", "#ffffff"], (d) => { d.fill(oval(51, 22, 7), "#f0a8d0").fill(oval(49, 21, 1), DARK).fill(oval(53, 21, 1), DARK); });
    c.glow(64, 44, 50, "#ffd8f0", 0.2);
    counter(c, "#f8f0ff", cloudy("#a080b0", "#e0c8e8", 197, 0.12), "#ffffff");
    c.fill(oval(42, 77.6, 6, 1.7), "#ffffff").fill(oval(42, 77.2, 4.6, 1.1), "#b0e870"); glass(c, 86, "#ffb0d8");
  },
  // The Party Line: threads in the walls, humming with what you did last week.
  mycel(c) {
    c.fill(ALL, cloudy("#2c2018", "#6c5034", 201, 0.08));
    const random = randomizer(202);
    const nodes = Array.from({ length: 17 }, (_, i) => [((i * 53) % 124) + 2, 5 + ((i * 31) % 52)]);
    for (const [i, from] of nodes.entries()) for (const to of nodes.slice(i + 1)) if (Math.hypot(from[0] - to[0], from[1] - to[1]) < 38) c.fill(sag(0.8, from, to, random() * 6), "#e8e0b0", 0.6);
    for (const [x, y] of nodes) bulb(c, x, y, "#d8f880", 9, 0.55);
    for (const [x, tall, wide, color] of [[13, 38, 17, "#d85888"], [112, 42, 19, "#c04878"], [94, 26, 11, "#e8a050"], [34, 24, 10, "#e8a050"]]) {
      c.fill(poly([x - wide * 0.17, 62 - tall], [x + wide * 0.17, 62 - tall], [x + wide * 0.26, 64], [x - wide * 0.26, 64]), shaded("#f0e4c0", x, 50, 28));
      const cap = both(oval(x, 63 - tall, wide, wide * 0.72), box(-20, 0, 150, 63 - tall)); cloth(c, cap, color, x, 60 - tall, wide * 1.8);
      for (const [dx, dy] of [[-0.5, -0.2], [0.05, -0.46], [0.5, -0.22], [-0.16, -0.14]]) c.fill(both(oval(x + dx * wide, 63 - tall + dy * wide, wide * 0.1), cap), "#fff4d8"); c.fill(oval(x, 63 - tall, wide, 1.6), "#8c5c48");
    }
    c.fill(round(54, 26, 74, 46, 9), "#1c1410").fill(round(56, 28, 72, 46, 7), "#f0c868").glow(64, 38, 24, "#f8c860", 0.45);
    for (const y of [32, 37, 42]) c.fill(line(1, [58, y], [70, y]), "#80502c");
    c.fill(box(0, 60, 128, 78), cloudy("#20180e", "#584028", 205, 0.1));
    keeper(c, 42, 69, 27, ["#705828", "#d8c078", "#fff8d0"], (d) => { const cap = both(oval(32, 20, 27, 17), box(0, 0, 64, 20)); cloth(d, cap, "#d85888", 32, 12, 46); for (const [x, y] of [[18, 13], [32, 8], [45, 14]]) d.fill(oval(x, y, 2.8), "#fff4d8"); });
    dim(c, 0.3);
    counter(c, boards("#b89460", 36, 206, false), cloudy("#38281a", "#705434", 207, 0.12), "#e8d098");
    glass(c, 42, "#d8f070"); c.fill(box(85.4, 74, 87, 78.6), "#f0e4c0").fill(both(oval(86.2, 74.4, 4, 3), box(0, 0, 128, 74.6)), "#d85888");
  },
  // After Rain: ferns, wet glass, and the smell everyone came for.
  petrichor(c) {
    c.fill(ALL, boards("#50584c", 8, 211));
    windowed(c, box(8, 6, 120, 50), box(5, 3, 123, 53), "#a8a088", (d, view) => {
      d.fill(view, down("#708098", "#c0c8c8", 6, 40)).fill(both(oval(30, 52, 50, 18), view), "#5c7860").fill(both(oval(100, 54, 52, 22), view), "#48664c");
      d.fill(both(without(oval(76, 48, 34), oval(76, 48, 32.6)), view), "#f0a0a0", 0.55).fill(both(without(oval(76, 48, 32.6), oval(76, 48, 31.2)), view), "#f0e090", 0.55).fill(both(without(oval(76, 48, 31.2), oval(76, 48, 29.8)), view), "#90d0e8", 0.55);
      for (let i = 0; i < 12; i++) d.fill(both(line(1.1, [12 + i * 10, 50], [12 + i * 10, 38 - (i % 3) * 4]), view), "#34483c").fill(both(oval(12 + i * 10, 36 - (i % 3) * 4, 4.4, 5.6), view), i % 2 ? "#98687c" : "#4c7450");
      const random = randomizer(214);
      for (let i = 0; i < 46; i++) { const [x, y] = [random() * 128, random() * 50]; d.fill(both(oval(x, y, 0.9, 1.2), view), "#f0f8ff", 0.8); if (i % 6 === 0) d.fill(both(line(0.7, [x, y], [x + 0.4, y + 10]), view), "#f0f8ff", 0.5); }
    });
    for (const x of [45, 83]) c.fill(box(x - 1, 4, x + 1, 52), "#a8a088");
    for (const [x, way] of [[0, 1], [128, -1]]) for (let i = 0; i < 6; i++) { const [tx, ty] = [x + way * (12 + i * 4), 26 + i * i * 1.5]; c.fill(sag(1, [x, 62], [tx, ty], 0), "#2c5c34"); for (let k = 1; k < 8; k++) { const [px, py] = [x + ((tx - x) * k) / 8, 62 + ((ty - 62) * k) / 8]; c.fill(line(1.3, [px, py], [px + way * 2.6, py + 3.4 - k * 0.2]), k % 2 ? "#58a050" : "#407c40").fill(line(1.3, [px, py], [px - way * 0.8, py - 4 + k * 0.2]), "#68b45c"); } }
    c.fill(box(0, 60, 128, 78), boards("#3c4238", 12, 216));
    lamp(c, 64, 10, "#ffe0a0", 0, 0.35, 30);
    keeper(c, 42, 69, 27, ["#405030", "#98c078", "#f0ffd0"], (d) => { d.fill(line(1.6, [32, 16], [32, 6]), "#407c40").fill(oval(27, 6, 5.4, 2.8), "#68b45c").fill(oval(37, 5, 5.4, 2.8), "#58a050"); });
    dim(c, 0.3);
    counter(c, boards("#a49c80", 30, 217, false), boards("#484c3c", 9, 218), "#d8d0b0");
    c.fill(poly([82, 78.6], [81, 73], [91, 73], [90, 78.6]), "#b86840"); for (const x of [-4, -1.4, 1.4, 4]) c.fill(sag(1, [86, 73], [86 + x, 66 + Math.abs(x) * 0.4], 0), "#68b45c"); glass(c, 42, "#c0b0d8");
  },
  // Bottom of the Barrel: the ends of casks, red light, and sticky floors.
  the_dregs(c) {
    c.fill(ALL, cloudy("#1c100c", "#50281c", 221, 0.09));
    for (const [x, y, r] of [[17, 17, 15], [49, 15, 14.4], [80, 16, 14.6], [112, 17, 15.4], [33, 42, 13.6], [96, 43, 14]]) {
      c.fill(oval(x, y, r + 1.2), "#100808").fill(oval(x, y, r), boards("#94552c", 5, 222 + Math.round(x))).light(oval(x, y, r), (px, py) => 1.12 - (Math.hypot(px - x + 3, py - y + 3) / r) * 0.5);
      c.fill(without(oval(x, y, r), oval(x, y, r - 1.8)), shaded("#686058", x, y, r * 2)).fill(oval(x, y + r * 0.5, 1.8), "#d0a040").fill(box(x - 0.7, y + r * 0.5, x + 0.7, y + r * 0.5 + 4), "#d0a040").fill(oval(x, y + r * 0.5 + 6, 0.7, 1.2), "#c8e040");
    }
    c.fill(oval(17, 13, 3.6, 3.2), "#e8e0c8").fill(oval(15.6, 13, 1), DARK).fill(oval(18.4, 13, 1), DARK).fill(line(1, [12, 19], [22, 16]), "#e8e0c8").fill(line(1, [12, 16], [22, 19]), "#e8e0c8");
    for (const x of [33, 96]) { lamp(c, x, 8, "#ff4020", 0, 0.7, 42); }
    c.fill(box(0, 60, 128, 78), boards("#38201a", 11, 226));
    c.fill(oval(14, 75, 13, 2), "#a0b830", 0.6).fill(oval(108, 72, 10, 1.6), "#a0b830", 0.6);
    keeper(c, 86, 70, 28, ["#401810", "#b86038", "#ffc080"], (d) => { d.fill(poly([18, 28], [31, 29], [29, 41], [20, 40]), DARK).fill(line(2, [10, 26], [54, 32]), DARK); d.fill(line(1.4, [44, 46], [50, 54]), "#ffc080"); });
    c.glow(64, 60, 40, "#ff5020", 0.18); dim(c, 0.35);
    counter(c, boards("#7c4424", 24, 227, false), boards("#34180f", 9, 228), "#b87038");
    c.fill(poly([38, 72.4], [46, 72.4], [46, 78.6], [38, 78.6]), "#8c8478").fill(oval(42, 72.2, 4, 1.8), "#f4ecc0").fill(line(1.1, [46, 74], [48.4, 75], [46, 77]), "#8c8478"); glass(c, 88, "#c8e040");
  },
  // The Ring: a dirty window with the best view in the lane of everyone else's cargo.
  scumline(c) {
    c.fill(ALL, plates("#3c4028", 21, 16, 231));
    windowed(c, box(4, 7, 124, 49), box(1, 4, 127, 52), "#787c48", (d, view) => {
      space(232, "#282c18", 70)(d, view); planet(d, 22, 54, 26, "#505020", "#d8d878", 15, view);
      d.fill(both(line(3.4, [0, 47], [70, 24], [128, 10]), view), "#d8d880", 0.18).fill(both(line(1.4, [0, 50], [70, 27], [128, 13]), view), "#f0f0a0", 0.25);
      for (const [x, y, s, color] of [[58, 27, 1, "#c8c0a0"], [78, 21, 0.8, "#90b0c0"], [94, 18, 0.7, "#d0a060"], [110, 14.6, 0.55, "#c8c0a0"], [40, 34, 0.5, "#90b0c0"]]) d.at(x, y, s, (e) => e.fill(oval(0, 0, 8, 3), shaded(color, 0, 0, 12)).fill(box(-4, -4.4, 1, -2), "#b05030").fill(oval(5, -0.4, 1.6, 1.2), "#80f0ff").fill(line(1, [-8, 0], [-14, 2.4]), "#ffb050"));
    });
    c.fill(without(oval(58, 27, 11, 9), oval(58, 27, 10, 8)), "#ff5030").fill(line(0.8, [58, 15], [58, 21]), "#ff5030").fill(line(0.8, [58, 33], [58, 39]), "#ff5030").fill(line(0.8, [44, 27], [50, 27]), "#ff5030").fill(line(0.8, [66, 27], [72, 27]), "#ff5030");
    const grime = smooth(234); c.each(box(4, 7, 124, 49), (at, x, y) => { const by = clamp(grime(x * 0.09, y * 0.09) - 0.56) * 1.5; for (let k = 0; k < 3; k++) c.colors[at * 3 + k] += ([120, 116, 60][k] - c.colors[at * 3 + k]) * by; });
    c.fill(line(1.6, [104, 49], [112, 38], [122, 34]), shaded("#c8a040", 112, 40, 16)).fill(line(3, [111, 39], [122, 34.4]), shaded("#c8a040", 114, 36, 12));
    c.fill(box(0, 59, 128, 78), plates("#282c1c", 15, 10, 236));
    for (const [x, color] of [[10, "#905030"], [26, "#607048"], [104, "#607048"], [118, "#905030"]]) c.fill(box(x - 7, 60, x + 7, 74), shaded(color, x, 66, 16)).fill(line(1, [x - 7, 60], [x + 7, 74]), BLACK, 0.5).fill(line(1, [x + 7, 60], [x - 7, 74]), BLACK, 0.5);
    keeper(c, 86, 69, 27, ["#404010", "#c0c050", "#ffffa8"], (d) => { d.fill(poly([12, 24], [18, 10], [46, 10], [52, 24]), "#b84028").fill(oval(20, 13, 2), "#ffffff").fill(oval(32, 16, 2), "#ffffff").fill(oval(43, 13, 2), "#ffffff"); });
    bulb(c, 64, 3, "#f0f080", 26, 0.4); dim(c);
    counter(c, "#909458", plates("#34381f", 26, 14, 238), "#d0d488");
    glass(c, 42, "#e0e050"); glass(c, 88, "#b05030");
  },
};

export function barPicture(name) {
  const canvas = new Canvas(WIDTH, HEIGHT);
  BARS[name](canvas);
  return canvas.pixels();
}
