// Writes what the page's directory shows: games.json, and a picture of each game.
// Usage: node scripts/make-directory.mjs <folder with the cartridges>
//
// games/directory.json lists the games in order. The title comes from the cartridge, and the
// picture from playing games/pictures/<game>.input up to the frame the list gives.
import { execFileSync } from "node:child_process";
import { readFileSync, writeFileSync } from "node:fs";
import { join } from "node:path";
import { fileURLToPath } from "node:url";

const root = fileURLToPath(new URL("..", import.meta.url));
const folder = process.argv[2];
const list = JSON.parse(readFileSync(join(root, "games/directory.json"), "utf8"));

const games = list.map(({ game, about, controls, pictureFrame }) => {
  const [cartridge, picture] = [`${game}.slime`, `${game}.png`];
  const header = readFileSync(join(folder, cartridge));
  const title = header.toString("utf8", 0x20, 0x40).replace(/\0+$/, "");
  execFileSync(join(root, "target/release/slime"), [
    "run", join(folder, cartridge), "--frames", String(pictureFrame),
    "--input", join(root, "games/pictures", `${game}.input`), "--png", join(folder, picture),
  ], { stdio: ["ignore", "ignore", "inherit"] });
  return { name: game, title, about, controls, cartridge, picture };
});
writeFileSync(join(folder, "games.json"), JSON.stringify(games));
