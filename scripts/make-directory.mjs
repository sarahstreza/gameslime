// Writes what the page's directory shows: games.json, and a picture of each game.
// Usage: node scripts/make-directory.mjs <folder with the cartridges>
//
// games/directory.json lists the games in order. The title comes from the cartridge, and the
// picture from playing games/pictures/<game>.input, if there is one, up to the frame the list gives.
import { execFileSync } from "node:child_process";
import { existsSync, readFileSync, writeFileSync } from "node:fs";
import { basename, join } from "node:path";
import { fileURLToPath } from "node:url";

const root = fileURLToPath(new URL("..", import.meta.url));
const folder = process.argv[2];
const list = JSON.parse(readFileSync(join(root, "games/directory.json"), "utf8"));

const games = list.map(({ game, title, disk, about, controls, pictureFrame }) => {
  const picture = `${game}.png`;
  // With a title and a disk, it is the computer and has no cartridge.
  const cartridge = title ? undefined : `${game}.slime`;
  title ??= readFileSync(join(folder, cartridge)).toString("utf8", 0x20, 0x40).replace(/\0+$/, "");
  const input = join(root, "games/pictures", `${game}.input`);
  execFileSync(join(root, "target/release/slime"), [
    "run", ...(cartridge ? [join(folder, cartridge)] : []), ...(disk ? ["--disk", join(folder, disk)] : []), "--frames", String(pictureFrame), "--png", join(folder, picture),
    ...(existsSync(input) ? ["--input", input] : []),
  ], { stdio: ["ignore", "ignore", "inherit"] });
  // A PNG says its width and height near its start.
  const png = readFileSync(join(folder, picture));
  const size = [png.readUInt32BE(16), png.readUInt32BE(20)];
  return { name: basename(game), title, about, controls, cartridge, computer: disk !== undefined, picture, size };
});
writeFileSync(join(folder, "games.json"), JSON.stringify(games));
