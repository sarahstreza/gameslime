// The people in the bars of games/galaxy.asm. Each is drawn on 64x64 units, resting on the bottom
// edge: at that size when they talk, and at half of it in their seat. Used by draw-galaxy.mjs.
//
// To add someone, add them here, run the script, and use their name as a `face` in quests.yaml.
import { Canvas, box, both, clamp, line, mix, oval, poly, rgb, round, sag, without } from "./galaxy-paint.mjs";

const DARK = "#14101c";

/** A slime's body: a dome that is `width` wide at y = 64. `square` flattens its top. */
function dome(cx, top, width, square = 2, lean = 0) {
  const [half, tall] = [width / 2, 65 - top];
  return {
    bounds: [cx - half - 6, top, cx + half + 6, 64],
    inside: (x, y) => {
      const up = (65 - y) / tall;
      return Math.abs((x - cx - lean * up) / half) ** 2.3 * (0.86 + 0.14 * up) + clamp(up) ** (square * 1.25) <= 1;
    },
  };
}

/** Fill a body with jelly: light from the upper left, and a glow where it comes out again. */
function jelly(canvas, shape, [dark, main, light], cx, top, width) {
  const [d, m, l] = [dark, main, light].map(rgb);
  const outline = { bounds: shape.bounds.map((at, i) => at + (i < 2 ? -1.4 : 1.4)), inside: (x, y) => [[1.3, 0], [-1.3, 0], [0, 1.3], [0.9, 0.9], [-0.9, 0.9], [0, 0]].some(([dx, dy]) => shape.inside(x + dx, y + dy)) };
  canvas.fill(outline, mix(d, rgb(DARK), 0.72));
  canvas.fill(shape, (x, y) => {
    const [u, v] = [(x - cx) / (width / 2), (y - top) / (64 - top)];
    const lit = clamp(0.62 - u * 0.42 - v * 0.38);
    const through = clamp((u * 0.75 + v * 0.8 - 0.62) * 1.5) * 0.55;
    const base = lit > 0.5 ? mix(m, l, (lit - 0.5) * 1.5) : mix(d, m, lit * 2);
    return mix(base, l, through);
  });
  // A darker heart, seen through the jelly.
  canvas.fill(both(oval(cx + width * 0.1, top + (64 - top) * 0.72, width * 0.24, (64 - top) * 0.2), shape), mix(d, m, 0.35), 0.3);
  // The shine.
  canvas.fill(both(oval(cx - width * 0.24, top + (64 - top) * 0.2, width * 0.1, (64 - top) * 0.07), shape), mix(l, [255, 255, 255], 0.75), 0.9);
  canvas.fill(both(oval(cx - width * 0.35, top + (64 - top) * 0.36, width * 0.035, (64 - top) * 0.045), shape), mix(l, [255, 255, 255], 0.6), 0.8);
}

/** Two eyes. `lid` closes them from the top, and `look` turns them. */
function eyes(canvas, cx, y, { gap = 9, size = 4, lid = 0, look = 0, white = true, iris = DARK } = {}) {
  for (const side of [-1, 1]) {
    const x = cx + side * gap;
    const eye = oval(x, y, size, size * 1.2);
    if (white) {
      canvas.fill(oval(x, y, size + 1, size * 1.2 + 1), DARK, 0.55);
      canvas.fill(eye, "#fbfbf0");
      canvas.fill(both(oval(x + look, y + 0.6, size * 0.62, size * 0.78), eye), iris);
      canvas.fill(both(oval(x + look, y + 0.6, size * 0.36, size * 0.5), eye), DARK);
    } else canvas.fill(eye, DARK);
    canvas.fill(oval(x + look - size * 0.25, y - size * 0.35, size * 0.26), "#ffffff");
    if (lid) canvas.fill(both(box(x - size - 1, y - size * 1.3 - 1, x + size + 1, y - size * 1.2 + size * 2.4 * lid), oval(x, y, size + 1, size * 1.2 + 1)), lidColor);
  }
}
let lidColor = DARK; // each person sets it to a shade of their own

const mouth = (canvas, cx, y, width, bend, thick = 1.6) => canvas.fill(sag(thick, [cx - width / 2, y], [cx + width / 2, y], bend), DARK);
const grin = (canvas, cx, y, width, tall) => {
  const shape = both(oval(cx, y, width / 2, tall), box(cx - width, y, cx + width, y + tall));
  canvas.fill(shape, "#3c1420").fill(both(shape, box(cx - width, y, cx + width, y + tall * 0.32)), "#fdf6e4");
};
const brows = (canvas, cx, y, gap, slope, color = DARK, width = 1.8) => {
  for (const side of [-1, 1]) canvas.fill(line(width, [cx + side * (gap - 4), y - slope], [cx + side * (gap + 4), y + slope]), color);
};
/** Shade that suits cloth, wood or metal: lighter at the upper left. */
const shaded = (color, cx, cy, size, depth = 0.5) => {
  const base = rgb(color);
  return (x, y) => {
    const by = clamp(0.5 - ((x - cx) + (y - cy)) / size / 2.4);
    return by > 0.5 ? mix(base, [255, 255, 250], (by - 0.5) * depth) : mix(base, rgb(DARK), (0.5 - by) * depth * 1.8);
  };
};
const cloth = (canvas, shape, color, cx, cy, size, depth) => {
  canvas.fill(shape, shaded(color, cx, cy, size, depth));
  return canvas;
};
const glasses = (canvas, cx, y, gap, size, frame, tint) => {
  for (const side of [-1, 1]) {
    canvas.fill(without(oval(cx + side * gap, y, size), oval(cx + side * gap, y, size - 1.5)), frame);
    if (tint) canvas.fill(oval(cx + side * gap, y, size - 1.5), tint, 0.35);
    canvas.fill(line(1.1, [cx + side * gap - size * 0.4, y - size * 0.1], [cx + side * gap, y - size * 0.55]), "#ffffff", 0.7);
  }
  canvas.fill(line(1.4, [cx - gap + size, y], [cx + gap - size, y]), frame);
};

/** Everyone, by the name they have as a `face`. */
export const PEOPLE = {
  // Jam exporter: headscarf, spectacles, and a smile that has made up its mind.
  marmalade(c) {
    lidColor = "#c05c10";
    jelly(c, dome(32, 13, 50), ["#a03c08", "#f08828", "#ffd878"], 32, 13, 50);
    const scarf = both(dome(32, 11, 53), poly([2, 4], [62, 4], [62, 34], [52, 25], [32, 21], [12, 25], [2, 34]));
    cloth(c, scarf, "#b83850", 32, 16, 40);
    for (const [x, y] of [[18, 20], [27, 15], [37, 16], [46, 21], [32, 19], [13, 27], [51, 28]]) c.fill(oval(x, y, 1.5), "#ffe8c0");
    cloth(c, poly([26, 63], [32, 57], [38, 63], [46, 64], [18, 64]), "#b83850", 32, 60, 20);
    eyes(c, 32, 36, { gap: 9, size: 3.6 });
    glasses(c, 32, 36, 9, 7, "#6c3418");
    mouth(c, 32, 48, 14, 4);
    c.fill(oval(17, 46, 3.4, 2), "#ff7050", 0.5).fill(oval(47, 46, 3.4, 2), "#ff7050", 0.5);
  },
  // Retired escort captain: peaked cap, and a moustache with its own rank.
  rennet(c) {
    lidColor = "#b8a880";
    jelly(c, dome(32, 15, 48, 2.3), ["#8c7850", "#e8dcb0", "#fffce8"], 32, 15, 48);
    cloth(c, poly([10, 19], [14, 8], [32, 4], [50, 8], [54, 19]), "#28405c", 32, 12, 36);
    c.fill(box(11, 17, 53, 21), "#101c30").fill(box(11, 18, 53, 19.2), "#e0b848");
    cloth(c, poly([13, 21], [51, 21], [46, 26], [32, 28], [18, 26]), "#182438", 32, 22, 30);
    c.fill(oval(32, 12, 3.6), "#e0b848").fill(oval(32, 12, 1.8), "#fff4b0");
    eyes(c, 32, 35, { gap: 9, size: 3.4, lid: 0.3 });
    for (const side of [-1, 1]) cloth(c, poly([32, 43], [32 + side * 8, 42], [32 + side * 17, 48], [32 + side * 21, 45], [32 + side * 17, 53], [32 + side * 7, 50], [32, 47]), "#a0a4a8", 32, 46, 26);
    mouth(c, 32, 55, 8, 0.5);
  },
  // Young courier, always about to leave: goggles pushed up, lopsided grin.
  drip(c) {
    lidColor = "#3890c0";
    jelly(c, dome(32, 16, 42, 1.7, 5), ["#1c5c94", "#60c0f0", "#d8f8ff"], 32, 16, 42);
    c.fill(oval(37, 13, 3, 4.6), "#7cd0f8").fill(oval(36, 11.6, 1, 1.6), "#ffffff");
    c.fill(box(12, 25, 54, 28.5), "#40302c");
    for (const x of [26, 43]) {
      cloth(c, oval(x, 26, 7.4, 6.4), "#8c6c3c", x, 26, 14);
      c.fill(oval(x, 26, 5.4, 4.6), "#183040").fill(oval(x - 1.6, 24.4, 2, 1.4), "#a0f0ff").fill(oval(x + 1.4, 27.6, 2.6, 1.4), "#386880");
    }
    eyes(c, 34, 40, { gap: 8, size: 4, look: 1 });
    c.fill(poly([26, 50], [44, 47.6], [42, 54], [33, 56]), "#3c1420").fill(poly([26, 50], [44, 47.6], [43.4, 50], [28, 52]), "#fdf6e4");
    cloth(c, poly([14, 58], [50, 58], [54, 64], [10, 64]), "#e06838", 32, 60, 34);
  },
  // Accord clerk, set in a mold: square, level, stamped.
  ashlar(c) {
    lidColor = "#c89c50";
    const body = { bounds: [8, 14, 56, 64], inside: (x, y) => round(9, 15, 55, 74, 7).inside(x, y) };
    jelly(c, body, ["#8c5c28", "#e0b860", "#fff0b8"], 32, 15, 46);
    for (const y of [24, 57]) c.fill(box(9.6, y, 54.4, y + 1.3), "#a87838", 0.6);
    c.fill(box(8, 25, 56, 28), "#304434");
    c.fill(poly([10, 28], [54, 28], [58, 35], [6, 35]), "#60a870", 0.72).fill(line(1, [14, 30], [40, 30]), "#d8ffd8", 0.6);
    eyes(c, 32, 40, { gap: 9, size: 3.4, lid: 0.42 });
    mouth(c, 32, 51, 12, 0);
    c.fill(poly([24, 64], [32, 57], [40, 64]), "#f4f0e0").fill(poly([30, 59], [34, 59], [35, 64], [29, 64]), "#a03030");
  },
  // Accord inspector: tall, monocled, and already writing this down.
  galantine(c) {
    lidColor = "#a04038";
    jelly(c, dome(32, 9, 38, 2.6), ["#6c1c20", "#c85850", "#ffb8a0"], 32, 9, 38);
    cloth(c, poly([12, 20], [17, 6], [32, 3], [47, 6], [52, 20]), "#d8c890", 32, 11, 34);
    c.fill(box(13, 17, 51, 21), "#7c2028");
    cloth(c, poly([15, 21], [49, 21], [44, 25], [20, 25]), "#40181c", 32, 22, 24);
    c.fill(poly([32, 7], [35, 11], [32, 15], [29, 11]), "#a02830");
    eyes(c, 32, 34, { gap: 8, size: 3.2, lid: 0.3, look: -0.6 });
    brows(c, 32, 28, 8, -1.4);
    c.fill(without(oval(40, 34, 6.4), oval(40, 34, 5)), "#f0d068").fill(line(0.9, [45, 38], [48, 52], [44, 64]), "#f0d068");
    c.fill(line(1.6, [24, 44.6], [32, 43], [40, 44.6]), "#401014");
    mouth(c, 32, 49, 9, -1.6);
    cloth(c, poly([10, 64], [17, 55], [32, 60], [47, 55], [54, 64]), "#d8c890", 32, 60, 34);
  },
  // Unset organizer: patched bandana, one raised brow, never quite the same outline twice.
  tenpenny(c) {
    lidColor = "#1c8c88";
    const body = dome(32, 14, 48, 1.9);
    const loose = { bounds: [2, 12, 62, 64], inside: (x, y) => body.inside(x + Math.sin(y * 0.42) * 2.1, y + Math.sin(x * 0.36) * 1.5) };
    jelly(c, loose, ["#0c4c58", "#30b0a8", "#b0fce0"], 32, 14, 48);
    cloth(c, both(loose, poly([0, 0], [64, 0], [64, 25], [48, 21], [32, 24], [16, 22], [0, 28])), "#e07828", 30, 18, 40);
    cloth(c, poly([50, 21], [61, 19], [57, 25], [62, 31], [50, 26]), "#e07828", 56, 25, 14);
    c.fill(poly([24, 14], [31, 13], [32, 20], [25, 21]), "#f8c070").fill(line(0.8, [23.4, 14], [31.6, 13]), "#803c10").fill(line(0.8, [25, 21], [32.4, 20]), "#803c10");
    eyes(c, 31, 36, { gap: 9, size: 4, look: 1.2, lid: 0.12 });
    c.fill(line(2, [18, 28.6], [26, 29.6]), DARK).fill(line(2, [36, 27.6], [44, 25.4]), DARK);
    c.fill(sag(1.7, [26, 49], [42, 46], 3), DARK);
  },
  // Unset raider: eye patch, notched by something that lost.
  riptide(c) {
    lidColor = "#284888";
    jelly(c, dome(32, 13, 50, 2.2, -2), ["#101c54", "#3c64b8", "#a8d0ff"], 32, 13, 50);
    c.fill(poly([48, 14], [54, 22], [46, 22]), "#14101c", 0.0);
    c.fill(line(2, [8, 25], [30, 30], [58, 22]), DARK);
    c.fill(poly([15, 28], [30, 30], [29, 40], [22, 44], [15, 39]), DARK).fill(line(1, [18, 31], [27, 33]), "#484058");
    c.fill(oval(42, 36, 5, 5.4), DARK, 0.55).fill(oval(42, 36, 4.1, 4.6), "#fbfbf0").fill(oval(41.4, 36.6, 2.4, 3), "#f07020").fill(oval(41.4, 36.6, 1.2, 1.9), DARK).fill(oval(40.4, 35, 0.9), "#ffffff");
    c.fill(line(2.4, [36, 30.4], [49, 27]), DARK);
    c.fill(line(1.2, [48, 42], [54, 50]), "#a8d0ff").fill(line(1, [49, 48], [53, 44]), "#a8d0ff");
    c.fill(sag(1.8, [24, 51], [41, 50], -2.4), DARK).fill(poly([37, 49], [40, 48.6], [38.8, 53]), "#fdf6e4");
    cloth(c, poly([8, 64], [14, 57], [30, 62], [50, 56], [56, 64]), "#e07828", 32, 60, 40);
  },
  // Envoy of the Bloom: mushrooms in place of hair, and all the time in the world.
  spore(c) {
    lidColor = "#c860a0";
    for (const [x, top, r] of [[17, 15, 6], [46, 13, 7], [31, 7, 9]]) {
      c.fill(poly([x - 2.4, top], [x + 2.4, top], [x + 3, 26], [x - 3, 26]), "#f4e0d0");
      const cap = both(oval(x, top + 1, r, r * 0.95), box(0, 0, 64, top + 2));
      cloth(c, cap, "#a0d850", x, top, r * 2.4);
      for (const [dx, dy] of [[-0.45, -0.3], [0.3, -0.5], [0.05, -0.1]]) c.fill(oval(x + dx * r, top + dy * r, r * 0.15), "#f8ffd0");
    }
    jelly(c, dome(32, 18, 48, 2), ["#7c2868", "#e880c0", "#ffd8f0"], 32, 18, 48);
    eyes(c, 32, 38, { gap: 10, size: 3.8, lid: 0.45, iris: "#60a020" });
    mouth(c, 32, 49, 16, 4.4);
    for (const x of [14, 50]) c.fill(oval(x, 48, 3.6, 2.2), "#ff60a0", 0.45);
    c.fill(line(1, [10, 60], [20, 56], [32, 60], [44, 56], [54, 60]), "#a0d850", 0.8);
  },
  // Three small mouths of the Bloom, finishing each other's sentences.
  chorus(c) {
    const colors = ["#7c2868", "#e880c0", "#ffd8f0"];
    lidColor = "#c860a0";
    jelly(c, dome(15, 32, 27, 1.9, -2), ["#4c6414", "#a8d850", "#f0ffb8"], 15, 32, 27);
    jelly(c, dome(50, 28, 26, 1.9, 2), ["#8c3c20", "#f8a078", "#ffe4d0"], 50, 28, 26);
    jelly(c, dome(32, 14, 32, 2), colors, 32, 14, 32);
    eyes(c, 31, 30, { gap: 7, size: 3.2 });
    eyes(c, 13, 45, { gap: 5, size: 2.4, look: 0.8 });
    eyes(c, 52, 42, { gap: 5, size: 2.4, look: -0.8 });
    grin(c, 32, 38, 12, 6);
    c.fill(oval(14, 53, 2.2, 2.8), "#3c1420").fill(sag(1.4, [48, 50], [56, 50], 2.6), DARK);
  },
  // Skimmer who has outlived three ships: tricorn, stubble, one gold tooth.
  scuttle(c) {
    lidColor = "#949038";
    jelly(c, dome(32, 15, 50, 2), ["#4c4c14", "#b8b048", "#f4f0a0"], 32, 15, 50);
    for (const [x, y] of [[14, 40], [50, 37], [46, 57], [20, 56]]) c.fill(oval(x, y, 1.9, 1.6), "#6c6820", 0.7);
    cloth(c, poly([3, 23], [14, 14], [24, 6], [32, 9], [41, 5], [50, 14], [61, 21], [44, 22], [32, 19], [20, 23]), "#4c2c24", 32, 14, 48);
    c.fill(line(1.2, [4, 22.6], [20, 21.6], [32, 17.6], [44, 20.6], [60, 20.6]), "#d8a840");
    c.fill(oval(32, 13, 2.8, 2.6), "#f0ece0").fill(oval(31, 13, 0.7), DARK).fill(oval(33.2, 13, 0.7), DARK);
    eyes(c, 32, 33, { gap: 9, size: 3.8, lid: 0.34, look: -1 });
    c.fill(line(2, [17, 27], [27, 29]), "#4c4c14").fill(line(2, [37, 28], [46, 26]), "#4c4c14");
    grin(c, 33, 44, 20, 8);
    c.fill(box(36, 44, 39, 47), "#ffc020");
    for (let i = 0; i < 9; i++) c.fill(oval(20 + i * 3, 56 - Math.abs(i - 4) * 0.7 + (i % 2) * 1.6, 0.6), "#4c4c14");
  },
  // Skimmer broker: a hat with more feathers than its bird had.
  madam(c) {
    lidColor = "#603090";
    for (const [x, y, color] of [[52, 2, "#ff70a0"], [57, 9, "#ffb050"], [46, 0, "#80e0d0"]]) c.fill(line(4, [42, 17], [(42 + x) / 2 + 3, (17 + y) / 2 - 3], [x, y]), shaded(color, x - 6, y + 6, 18));
    jelly(c, dome(32, 15, 44, 2.1), ["#341454", "#8c50c0", "#e8c0ff"], 32, 15, 44);
    cloth(c, oval(30, 19, 28, 5.4), "#281c38", 30, 18, 44);
    cloth(c, poly([16, 18], [20, 7], [42, 6], [46, 18]), "#281c38", 30, 12, 30);
    c.fill(box(17, 14, 45.4, 17), "#c03060");
    eyes(c, 31, 35, { gap: 8.6, size: 3.8, lid: 0.46, iris: "#d09020" });
    for (const side of [-1, 1]) c.fill(line(1.1, [31 + side * 12, 33], [31 + side * 16, 30.4]), DARK).fill(line(1.1, [31 + side * 12.6, 35], [31 + side * 17, 33.6]), DARK);
    c.fill(poly([26, 47], [29.4, 45.6], [31, 46.6], [32.6, 45.6], [36, 47], [31, 50.4]), "#e03860");
    c.fill(oval(41, 48, 0.9), DARK);
    for (let i = 0; i < 9; i++) c.fill(oval(17 + i * 3.6, 57 + 3 * (1 - ((i - 4) / 4) ** 2), 1.6), i === 4 ? "#ff6080" : "#f8f0e0");
  },
  // Trader of the Salt Exchange: crusted with stock, and top hatted.
  tare(c) {
    lidColor = "#a8b0b8";
    jelly(c, dome(32, 21, 46, 2.4), ["#606c78", "#d0d8dc", "#ffffff"], 32, 21, 46);
    for (let i = 0; i < 26; i++) { const [x, y] = [12 + ((i * 17) % 41), 44 + ((i * 11) % 20)]; c.fill(poly([x, y - 1.6], [x + 1.6, y], [x, y + 1.6], [x - 1.6, y]), i % 3 ? "#ffffff" : "#98a8b4", 0.8); }
    cloth(c, poly([20, 3], [46, 2], [44, 20], [21, 21]), "#24242c", 32, 11, 28);
    cloth(c, oval(32.4, 21, 19, 3.6), "#24242c", 32, 20, 34);
    c.fill(poly([20.6, 14], [44.8, 13.2], [44.3, 18], [20.9, 18.8]), "#38706c");
    eyes(c, 32, 34, { gap: 8.6, size: 3.2, lid: 0.24, look: 0.7 });
    brows(c, 32, 28.6, 9, 1, "#f8f8f8", 2.2);
    mouth(c, 32, 45, 11, 1.4);
    c.fill(poly([32, 54], [22, 50], [22, 59]), "#38706c").fill(poly([32, 54], [42, 50], [42, 59]), "#38706c").fill(oval(32, 54.4, 2.4), "#285450");
  },
  // Conductor of the Quivering Choir: bow tie, eyes shut, mid note.
  wobble(c) {
    lidColor = "#409848";
    jelly(c, dome(32, 13, 46, 1.8), ["#185028", "#58c060", "#d8ffb8"], 32, 13, 46);
    for (const side of [-1, 1]) c.fill(sag(1.8, [32 + side * 9 - 5, 32], [32 + side * 9 + 5, 32], -3.6), DARK);
    c.fill(oval(32, 45, 6, 7.4), "#3c1420").fill(oval(32, 49.6, 4, 2.6), "#e06070");
    for (const [x, y] of [[24, 13], [30, 9], [37, 10], [42, 15]]) c.fill(line(2.2, [x, y + 5], [x - 1, y], [x + 3, y - 4]), "#f0f0e8");
    c.fill(poly([32, 59], [20, 54], [20, 64]), "#a82848").fill(poly([32, 59], [44, 54], [44, 64]), "#a82848").fill(oval(32, 59, 2.8), "#701830");
    for (const [x, y] of [[54, 16], [8, 24]]) c.fill(oval(x, y, 2.6, 2), "#ffe870").fill(line(1.2, [x + 2.2, y], [x + 2.2, y - 9], [x + 6, y - 7]), "#ffe870");
  },
  // Professor of listening: lenses like bottle ends, antenna of her own design.
  emulsa(c) {
    lidColor = "#9088c8";
    c.fill(line(1.2, [36, 18], [44, 3]), "#c0c8d0").fill(oval(44, 3, 2.6), "#ff6050").fill(oval(43.2, 2.2, 0.9), "#ffd0c0");
    jelly(c, dome(32, 14, 46, 1.9), ["#484084", "#a8a0e8", "#ece8ff"], 32, 14, 46);
    for (const [x, y, r] of [[13, 24, 6], [20, 16, 6.4], [30, 13, 6.6], [41, 15, 6], [50, 23, 5.8]]) cloth(c, oval(x, y, r), "#e8e8f0", x, y, r * 2.6, 0.7);
    eyes(c, 32, 37, { gap: 9.6, size: 5, iris: "#5040a0" });
    glasses(c, 32, 37, 9.6, 8.6, "#403860", "#c0f0ff");
    c.fill(sag(1.6, [27, 51], [37, 51], 2.4), DARK);
    cloth(c, poly([10, 64], [16, 57], [29, 61], [32, 64]), "#f0f0f4", 20, 60, 20).fill(poly([54, 64], [48, 57], [35, 61], [32, 64]), shaded("#f0f0f4", 44, 60, 20));
  },
  // Cook: a hat taller than his patience.
  roux(c) {
    lidColor = "#884020";
    jelly(c, dome(32, 20, 50, 2.1), ["#501c10", "#b86038", "#ffc898"], 32, 20, 50);
    for (const [x, y, r] of [[21, 10, 8], [43, 10, 8], [32, 7, 9]]) cloth(c, oval(x, y, r), "#f4f0e8", x, y, r * 2.8, 0.7);
    cloth(c, poly([17, 11], [47, 11], [46, 25], [18, 25]), "#f4f0e8", 32, 18, 34, 0.7);
    for (const x of [24, 32, 40]) c.fill(line(0.8, [x, 14], [x, 24]), "#b8b0a8");
    eyes(c, 32, 35, { gap: 9, size: 3.4, look: -0.8 });
    brows(c, 32, 29.6, 9, -1.8, "#401408", 2.6);
    c.fill(poly([32, 42], [24, 43], [15, 40], [20, 47], [32, 46], [44, 47], [49, 40], [40, 43]), "#401408");
    mouth(c, 32, 51, 9, -1.4);
    cloth(c, poly([16, 64], [22, 57], [42, 57], [48, 64]), "#d84038", 32, 60, 24);
  },
  // Someone in a veil, who was here before you came in.
  vesper(c) {
    lidColor = "#302848";
    jelly(c, dome(32, 13, 42, 2), ["#141028", "#4c4478", "#a8a0e0"], 32, 13, 42);
    c.fill(without({ bounds: [4, 6, 60, 64], inside: (x, y) => dome(32, 7, 54, 1.9).inside(x, y) }, oval(32, 38, 15, 18)), shaded("#201830", 28, 24, 50, 0.55));
    c.fill(without(oval(32, 38, 15.6, 18.6), oval(32, 38, 14.4, 17.4)), "#8068b0");
    for (const side of [-1, 1]) c.fill(oval(32 + side * 6.6, 36, 3.8, 3), "#f0d8ff").fill(oval(32 + side * 6.6, 36.4, 1.4, 2.4), DARK).glow(32 + side * 6.6, 36, 7, "#c090ff", 0.5);
    c.fill(both(oval(32, 38, 14.4, 17.4), box(10, 43, 54, 64)), "#3c3060", 0.75);
    c.fill(sag(0.8, [18, 43], [46, 43], 3), "#b8a0e8");
    c.fill(poly([32, 13], [34.4, 17], [32, 21], [29.6, 17]), "#80f0e0").glow(32, 17, 8, "#80f0e0", 0.5);
  },
  // Stowaway: mostly eyes.
  nib(c) {
    lidColor = "#d8b030";
    jelly(c, dome(32, 27, 38, 1.8), ["#8c6408", "#f8d848", "#fffcc0"], 32, 27, 38);
    c.fill(line(2.6, [32, 28], [30, 20], [35, 16]), "#f8d848").fill(oval(35.6, 15.6, 2.6), "#ffee90");
    eyes(c, 32, 43, { gap: 8.4, size: 6.4, look: 0.8, iris: "#3870a0" });
    c.fill(oval(32, 55, 2, 2.2), "#3c1420");
    cloth(c, poly([13, 64], [17, 58.6], [32, 61], [47, 58.6], [51, 64]), "#5878a8", 32, 62, 34);
  },
  // Shipwright: welding mask up, ear pencil, opinions about your thrusters.
  gasket(c) {
    lidColor = "#688070";
    jelly(c, dome(32, 16, 52, 2.4), ["#2c4038", "#88a890", "#dcf4d8"], 32, 16, 52);
    cloth(c, poly([12, 24], [16, 6], [32, 2], [48, 6], [52, 24], [32, 20]), "#586070", 32, 12, 38);
    c.fill(round(20, 8, 44, 16, 2), "#141c28").fill(line(1.4, [23, 11], [34, 10]), "#58a0c0").fill(oval(13, 22, 3), "#383c48").fill(oval(51, 22, 3), "#383c48");
    eyes(c, 32, 35, { gap: 9.4, size: 3.6, lid: 0.16 });
    brows(c, 32, 29.4, 9.4, 0.6, "#2c4038", 2.4);
    c.fill(sag(1.8, [22, 47], [41, 49], 2.6), DARK).fill(line(1.6, [41, 48.6], [52, 45]), "#e0b040").fill(line(1.6, [51, 45.4], [53, 44.6]), "#e07080");
    c.fill(oval(19, 44, 3.4, 2), "#384840", 0.5).fill(oval(45, 57, 4.4, 2), "#384840", 0.45);
    cloth(c, poly([9, 64], [16, 58], [48, 58], [55, 64]), "#c07830", 32, 60, 40);
  },
  // Warden of the wells at Weep: umbrella up indoors, by habit.
  puddle(c) {
    lidColor = "#4878a8";
    c.fill(line(1.6, [50, 12], [50, 64]), "#806040");
    jelly(c, dome(29, 21, 46, 1.9), ["#203c70", "#6898d0", "#d8f0ff"], 29, 21, 46);
    const top = both(oval(34, 20, 31, 18), box(0, 0, 66, 20));
    cloth(c, top, "#d8b840", 32, 12, 50);
    for (const x of [14, 26, 43, 55]) c.fill(both(line(1, [34, 2], [x, 21]), top), "#8c7020");
    for (const x of [9, 22, 35, 48, 60]) c.fill(oval(x, 20.6, 6.2, 2.6), DARK, 0.0);
    c.fill(line(1.6, [34, 3], [34, 0]), "#806040");
    eyes(c, 28, 37, { gap: 9, size: 3.6, lid: 0.3 });
    brows(c, 28, 30, 9, 1.6, "#203c70");
    mouth(c, 28, 50, 13, -2.8);
    for (const [x, y] of [[6, 30], [59, 34], [57, 48], [4, 46]]) c.fill(oval(x, y, 1.2, 2), "#a8e0ff");
  },
  // Gambler, carbonated: eyeshade and a rising stream of bubbles.
  suds(c) {
    lidColor = "#d08098";
    jelly(c, dome(32, 16, 46, 2), ["#803048", "#f0a0b0", "#fff0f0"], 32, 16, 46);
    for (const [x, y, r] of [[14, 52, 2.6], [20, 58, 1.8], [48, 54, 3], [44, 60, 1.6], [51, 43, 1.8], [25, 8, 2.8], [38, 6, 3.4], [31, 3, 1.8], [45, 11, 2]]) c.fill(oval(x, y, r), "#ffe4e8", 0.75).fill(oval(x - r * 0.3, y - r * 0.3, r * 0.34), "#ffffff");
    c.fill(box(10, 23, 54, 26), "#184030");
    c.fill(poly([10, 26], [54, 26], [60, 33], [4, 33]), "#38b070", 0.78).fill(line(1, [14, 28.4], [36, 28.4]), "#d0ffe0", 0.7);
    eyes(c, 32, 38, { gap: 8.8, size: 3.6, look: -1.2, lid: 0.1 });
    c.fill(sag(1.8, [23, 48], [43, 46], 4), DARK);
    for (const [x, turn] of [[45, 0.1], [51, 0.35], [57, 0.6]]) c.at(x, 58, 1, (d) => d.fill(poly([-3 + turn * 4, -5], [3 + turn * 4, -4], [2, 5], [-4, 4]), "#fbf8ee").fill(oval(turn * 2, 0, 1.2), turn > 0.2 ? "#c02838" : DARK));
  },
};

/** Someone's picture, `size` pixels wide. */
export function portrait(name, size) {
  const canvas = new Canvas(size, size, size === 64 ? 3 : 5);
  canvas.at(0, 0, size / 64, PEOPLE[name]);
  return canvas.pixels();
}

/** Where each barkeeper stands: the middle and the top, in the order they were drawn. */
export const keepers = [];

/** A barkeeper, drawn into the picture of their bar. */
export function keeper(canvas, x, y, size, colors, wear) {
  keepers.push([x, y - size]);
  canvas.at(x - size / 2, y - size, size / 64, (c) => {
    lidColor = colors[1];
    jelly(c, dome(32, 16, 46), colors, 32, 16, 46);
    eyes(c, 32, 36, { gap: 9, size: 4.4 });
    mouth(c, 32, 49, 13, 3, 2.4);
    wear?.(c);
  });
}
export { cloth, shaded, DARK };
