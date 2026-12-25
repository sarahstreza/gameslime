// Writes PNG files, for the scripts that draw the games' art, and reads them.
import { deflateSync, inflateSync } from "node:zlib";

const CRC = Array.from({ length: 256 }, (_, n) => {
  for (let k = 0; k < 8; k++) n = n & 1 ? 0xedb88320 ^ (n >>> 1) : n >>> 1;
  return n >>> 0;
});

function chunk(type, data) {
  const body = Buffer.concat([Buffer.from(type), data]);
  const crc = ~body.reduce((sum, byte) => CRC[(sum ^ byte) & 255] ^ (sum >>> 8), ~0) >>> 0;
  const ends = [Buffer.alloc(4), Buffer.alloc(4)];
  ends[0].writeUInt32BE(data.length);
  ends[1].writeUInt32BE(crc);
  return Buffer.concat([ends[0], body, ends[1]]);
}

/** The bytes of a PNG. `pixels` has a color for each pixel as red, green and blue, or nothing for a clear one. */
export function encodePng(width, height, pixels) {
  const header = Buffer.alloc(13);
  header.writeUInt32BE(width, 0);
  header.writeUInt32BE(height, 4);
  header.set([8, 6], 8); // 8 bits each of red, green, blue and alpha
  const rows = Buffer.alloc(height * (1 + width * 4));
  for (let y = 0, at = 0; y < height; y++) {
    at++; // no filter
    for (let x = 0; x < width; x++, at += 4) {
      const color = pixels[y * width + x];
      if (color) rows.set([...color, 255], at);
    }
  }
  const signature = Buffer.from([0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a]);
  return Buffer.concat([signature, chunk("IHDR", header), chunk("IDAT", deflateSync(rows)), chunk("IEND", Buffer.alloc(0))]);
}

/** The pixels of a PNG with 8 bits a channel, as `{ width, height, pixels }`, with [red, green, blue] for each. */
export function decodePng(bytes) {
  let [width, height, step] = [0, 0, 0];
  const parts = [];
  for (let at = 8; at < bytes.length;) {
    const size = bytes.readUInt32BE(at);
    const type = bytes.toString("latin1", at + 4, at + 8);
    const data = bytes.subarray(at + 8, at + 8 + size);
    if (type === "IHDR") {
      [width, height, step] = [data.readUInt32BE(0), data.readUInt32BE(4), { 2: 3, 6: 4 }[data[9]]];
      if (data[8] !== 8 || !step || data[12]) throw new Error("only plain PNGs with 8 bits of red, green and blue are read");
    } else if (type === "IDAT") parts.push(data);
    at += size + 12;
  }
  const rows = inflateSync(Buffer.concat(parts));
  const line = width * step;
  const out = new Uint8Array(line * height);
  for (let y = 0; y < height; y++) {
    const filter = rows[y * (line + 1)];
    for (let x = 0; x < line; x++) {
      const left = x < step ? 0 : out[y * line + x - step];
      const above = y ? out[(y - 1) * line + x] : 0;
      const corner = y && x >= step ? out[(y - 1) * line + x - step] : 0;
      const guess = left + above - corner;
      const [a, b, c] = [left, above, corner].map((value) => Math.abs(guess - value));
      const add = [0, left, above, (left + above) >> 1, a <= b && a <= c ? left : b <= c ? above : corner][filter];
      out[y * line + x] = rows[y * (line + 1) + 1 + x] + add;
    }
  }
  return { width, height, pixels: Array.from({ length: width * height }, (_, i) => [...out.subarray(i * step, i * step + 3)]) };
}
