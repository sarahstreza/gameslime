// Makes models for the 3D unit as OBJ files. Used by draw-chrome.mjs and draw-wing.mjs.
import { writeFileSync } from "node:fs";

const TURN = Math.PI * 2;
const { cos, hypot, max, sin } = Math;

/** Collects the lines of an OBJ file. Points have z into the distance here, as on the console. */
export class Model {
  counts = { v: 0, vt: 0, vn: 0 };
  known = new Map();

  /** `script` is the one that writes the file. */
  constructor(script) {
    this.lines = [`# Written by scripts/${script}. Do not edit by hand.`];
  }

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

  save(path) {
    writeFileSync(path, `${this.lines.join("\n")}\n`);
  }
}

/** The profile of a ball. */
export const ball = (rows, radius = 1) => Array.from({ length: rows + 1 }, (_, row) => {
  const angle = (row / rows) * (TURN / 2);
  const [out, up] = [row === 0 || row === rows ? 0 : sin(angle), cos(angle)];
  return [out * radius, up * radius, out, up];
});
