// Paints pictures in full color, then fits each to a few colors. For the bars and the people in
// them, which need softer light than the game's other art. Used by draw-galaxy.mjs.

export const rgb = (hex) => [1, 3, 5].map((at) => parseInt(hex.slice(at, at + 2), 16));
export const mix = (a, b, t) => [a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t, a[2] + (b[2] - a[2]) * t];
export const clamp = (value, low = 0, high = 1) => Math.max(low, Math.min(high, value));

/** Numbers that look random but are the same every time. */
export function randomizer(seed) {
  return () => {
    seed = (seed + 0x6d2b79f5) | 0;
    let t = Math.imul(seed ^ (seed >>> 15), 1 | seed);
    t = (t + Math.imul(t ^ (t >>> 7), 61 | t)) ^ t;
    return ((t ^ (t >>> 14)) >>> 0) / 4294967296;
  };
}

/** Smooth noise from 0 to 1. */
export function smooth(seed) {
  const grid = Float64Array.from({ length: 4096 }, randomizer(seed));
  const at = (x, y) => grid[((x & 63) + (y & 63) * 64) & 4095];
  const ease = (t) => t * t * (3 - 2 * t);
  return (x, y) => {
    const ix = Math.floor(x);
    const iy = Math.floor(y);
    const fx = ease(x - ix);
    const top = at(ix, iy) + (at(ix + 1, iy) - at(ix, iy)) * fx;
    const bottom = at(ix, iy + 1) + (at(ix + 1, iy + 1) - at(ix, iy + 1)) * fx;
    return top + (bottom - top) * ease(y - iy);
  };
}

// ---- Shapes: whether a point is inside, and the box to look in

export const box = (left, top, right, bottom) => ({ bounds: [left, top, right, bottom], inside: () => true });
export const oval = (cx, cy, rx, ry = rx) => ({
  bounds: [cx - rx, cy - ry, cx + rx, cy + ry], inside: (x, y) => ((x - cx) / rx) ** 2 + ((y - cy) / ry) ** 2 <= 1,
});
export const poly = (...corners) => ({
  bounds: [Math.min(...corners.map(([x]) => x)), Math.min(...corners.map(([, y]) => y)), Math.max(...corners.map(([x]) => x)), Math.max(...corners.map(([, y]) => y))],
  inside: (x, y) => {
    let inside = false;
    for (let i = 0, j = corners.length - 1; i < corners.length; j = i++) {
      const xi = corners[i][0];
      const yi = corners[i][1];
      const xj = corners[j][0];
      const yj = corners[j][1];
      if (yi > y !== yj > y && x < ((xj - xi) * (y - yi)) / (yj - yi) + xi) inside = !inside;
    }
    return inside;
  },
});
export const round = (left, top, right, bottom, r) => ({
  bounds: [left, top, right, bottom],
  inside: (x, y) => Math.hypot(Math.max(left + r - x, x - right + r, 0), Math.max(top + r - y, y - bottom + r, 0)) <= r,
});
/** A line through some points. */
export const line = (width, ...points) => ({
  bounds: [Math.min(...points.map(([x]) => x)) - width, Math.min(...points.map(([, y]) => y)) - width, Math.max(...points.map(([x]) => x)) + width, Math.max(...points.map(([, y]) => y)) + width],
  inside: (x, y) => {
    for (let i = 1; i < points.length; i++) {
      const ax = points[i - 1][0];
      const ay = points[i - 1][1];
      const dx = points[i][0] - ax;
      const dy = points[i][1] - ay;
      const t = clamp(((x - ax) * dx + (y - ay) * dy) / (dx * dx + dy * dy || 1));
      if ((x - ax - dx * t) ** 2 + (y - ay - dy * t) ** 2 <= (width / 2) ** 2) return true;
    }
    return false;
  },
});
export const both = (a, b) => ({ bounds: a.bounds, inside: (x, y) => a.inside(x, y) && inBounds(b, x, y) && b.inside(x, y) });
export const without = (a, b) => ({ bounds: a.bounds, inside: (x, y) => a.inside(x, y) && !(inBounds(b, x, y) && b.inside(x, y)) });
const inBounds = ({ bounds }, x, y) => x >= bounds[0] && x <= bounds[2] && y >= bounds[1] && y <= bounds[3];

/** A hanging curve from one point to another. */
export const sag = (width, [ax, ay], [bx, by], drop) =>
  line(width, ...Array.from({ length: 13 }, (_, i) => [ax + ((bx - ax) * i) / 12, ay + ((by - ay) * i) / 12 + drop * (1 - ((i - 6) / 6) ** 2)]));

// ---- The canvas: several points to a pixel, each with its own color

export class Canvas {
  constructor(width, height, fine = 3) {
    Object.assign(this, { width, height, fine });
    this.across = width * fine;
    this.colors = new Float32Array(this.across * height * fine * 3);
    this.solid = new Uint8Array(this.across * height * fine);
    this.move = [0, 0, 1];
  }
  /** Draw at another place and scale for a while. */
  at(x, y, scale, draw) {
    const before = this.move;
    this.move = [before[0] + x * before[2], before[1] + y * before[2], before[2] * scale];
    draw(this);
    this.move = before;
  }
  each({ bounds, inside }, paint) {
    const [mx, my, scale] = this.move;
    const { fine } = this;
    const from = (at, move) => Math.max(0, Math.floor((at * scale + move) * fine));
    const to = (at, move, most) => Math.min(most, Math.ceil((at * scale + move) * fine) + 1);
    const [left, right] = [from(bounds[0], mx), to(bounds[2], mx, this.across)];
    const [top, bottom] = [from(bounds[1], my), to(bounds[3], my, this.height * fine)];
    for (let j = top; j < bottom; j++) {
      const y = ((j + 0.5) / fine - my) / scale;
      if (y < bounds[1] || y > bounds[3]) continue;
      for (let i = left; i < right; i++) {
        const x = ((i + 0.5) / fine - mx) / scale;
        if (x < bounds[0] || x > bounds[2] || !inside(x, y)) continue;
        paint(j * this.across + i, x, y);
      }
    }
  }
  /** Fill a shape with a color, or with what a function says for each point. */
  fill(shape, paint, strength = 1) {
    const flat = typeof paint === "string" ? rgb(paint) : paint;
    this.each(shape, (at, x, y) => {
      const wanted = typeof flat === "function" ? flat(x, y) : flat;
      if (!wanted) return;
      const color = typeof wanted === "string" ? rgb(wanted) : wanted;
      const old = strength < 1 && this.solid[at] ? strength : 1;
      const c = this.colors;
      c[at * 3] += (color[0] - c[at * 3]) * old;
      c[at * 3 + 1] += (color[1] - c[at * 3 + 1]) * old;
      c[at * 3 + 2] += (color[2] - c[at * 3 + 2]) * old;
      this.solid[at] = 1;
    });
    return this;
  }
  /** Make what is there brighter or darker. */
  light(shape, amount) {
    this.each(shape, (at, x, y) => {
      const by = typeof amount === "function" ? amount(x, y) : amount;
      for (let i = 0; i < 3; i++) this.colors[at * 3 + i] *= by;
    });
    return this;
  }
  /** Add soft light around a point. */
  glow(cx, cy, radius, color, strength = 0.6) {
    const [r, g, b] = rgb(color);
    this.each(oval(cx, cy, radius), (at, x, y) => {
      if (!this.solid[at]) return;
      const near = (1 - Math.hypot(x - cx, y - cy) / radius) ** 2 * strength;
      [r, g, b].forEach((part, i) => (this.colors[at * 3 + i] += (255 - this.colors[at * 3 + i] * 0.6) * (part / 255) * near));
    });
    return this;
  }
  /** One color for each pixel, or null where most of it is empty. */
  pixels() {
    const { fine } = this;
    return Array.from({ length: this.width * this.height }, (_, at) => {
      const [left, top] = [(at % this.width) * fine, Math.floor(at / this.width) * fine];
      const sum = [0, 0, 0];
      let count = 0;
      for (let j = 0; j < fine; j++)
        for (let i = 0; i < fine; i++) {
          const point = (top + j) * this.across + left + i;
          if (!this.solid[point]) continue;
          count++;
          for (let k = 0; k < 3; k++) sum[k] += clamp(this.colors[point * 3 + k], 0, 255);
        }
      return count * 2 > fine * fine ? sum.map((part) => part / count) : null;
    });
  }
}

// ---- Fitting to a few colors

/** How different two colors look, roughly. */
const apart = (a, b) => 2 * (a[0] - b[0]) ** 2 + 4 * (a[1] - b[1]) ** 2 + 3 * (a[2] - b[2]) ** 2;
const nearest = (colors, [r, g, b]) => {
  let best = 0;
  let least = Infinity;
  for (let i = 0; i < colors.length; i++) {
    const color = colors[i];
    const distance = 2 * (color[0] - r) ** 2 + 4 * (color[1] - g) ** 2 + 3 * (color[2] - b) ** 2;
    if (distance < least) {
      best = i;
      least = distance;
    }
  }
  return best;
};

/** Choose colors for some pixels: spread out first, then moved to the middle of what they stand for. */
export function chooseColors(pixels, count) {
  const all = pixels.filter(Boolean);
  const seen = all.filter((_, i) => i % Math.ceil(all.length / 4000) === 0); // enough to tell
  const colors = [seen[0]];
  const gaps = seen.map(() => Infinity);
  while (colors.length < count) {
    let far = 0;
    seen.forEach((color, i) => {
      gaps[i] = Math.min(gaps[i], apart(color, colors.at(-1)));
      if (gaps[i] > gaps[far]) far = i;
    });
    colors.push(seen[far]);
  }
  for (let round = 0; round < 10; round++) {
    const sums = colors.map(() => [0, 0, 0, 0]);
    for (const color of seen) {
      const sum = sums[nearest(colors, color)];
      for (let k = 0; k < 3; k++) sum[k] += color[k];
      sum[3]++;
    }
    sums.forEach((sum, i) => sum[3] && (colors[i] = sum.slice(0, 3).map((part) => part / sum[3])));
  }
  return colors.map((color) => color.map(Math.round));
}

const BAYER = [0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5];

/** The number of the color for each pixel, counted from 1, with 0 for an empty one. */
export const fit = (pixels, width, colors, grain) =>
  pixels.map((color, at) => {
    if (!color) return 0;
    const step = (BAYER[(Math.floor(at / width) & 3) * 4 + ((at % width) & 3)] / 16 - 0.47) * grain;
    return 1 + nearest(colors, color.map((part) => part + step));
  });
