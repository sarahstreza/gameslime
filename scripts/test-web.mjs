// Checks the built web console without a browser. Run scripts/build-web.sh first.
import assert from "node:assert/strict";
import { execFileSync } from "node:child_process";
import { copyFileSync, mkdtempSync, readFileSync, readdirSync, rmSync } from "node:fs";
import { tmpdir } from "node:os";
import { join } from "node:path";
import { test } from "node:test";
import { fileURLToPath } from "node:url";
import { runInNewContext } from "node:vm";
import { inflateSync } from "node:zlib";

const site = new URL("../target/site/", import.meta.url);
const page = readFileSync(new URL("index.html", site), "utf8");
/** The folder of the page's own build. */
const build = new URL(page.match(/src="([^"]+\/)main\.js"/)[1], site);
const module = (name) => import(new URL(name, build));
const { cartridgeTitle, checkCartridge } = await module("cartridges.js");
const { Console, Effort, FrameClock } = await module("console.js");
const { DISK_SIZE, PIECE, checkDisk, diskFile, piecesOf } = await module("disk.js");
const { gameAt } = await module("directory.js");
const { Network } = await module("network.js");
const { SampleQueue, TARGET } = await module("queue.js");
const { Painters, paintersFor } = await module("painters.js");
const { Resampler } = await module("resampler.js");
const { gameId, readSave, writeSave } = await module("saves.js");
const { Commands, Gamepads } = await module("gamepads.js");
const { readSetting, writeSetting } = await module("settings.js");
const { ACTIONS, KEY_NUMBERS, keyEvent, typedBetween } = await module("keyboard.js");
const { BUTTONS, crossButtons, diamondButtons, furthest, gamepadButtons, stickAt } = await module("pad.js");

const file = (name) => readFileSync(new URL(name, build));
const wasm = file("slime.wasm");
const hello = file("hello.slime");

// Otherwise a browser could run a new page with an old script it has kept.
test("only index.html has the same address in every build", () => {
  const commit = page.match(/<span id="build">(\w+)<\/span>/)[1];
  assert.deepEqual(readdirSync(site).sort(), [commit, "index.html"].sort());
  const addresses = [...page.matchAll(/(?:src|href)="([^"]+)"/g)].map(([, address]) => address);
  assert.deepEqual(addresses, ["data:,", "#", `${commit}/main.js`]);
});

test("hello world runs", async () => {
  const game = await Console.start(wasm, hello);
  assert.equal(game.log, "");
  for (let frame = 0; frame < 120; frame++) game.runFrame();
  assert.equal(game.log, "Hello, world!");
});

const games = JSON.parse(file("games.json"));
/** The screen of each machine, by the folder of its cartridges. */
const SCREENS = { "": [128, 128], 2: [320, 240], station: [640, 480] };

test("every game in the directory starts, and has what its entry shows", async () => {
  assert.ok(games.length >= 2);
  for (const { name, title, about, controls, cartridge, computer, picture, size } of games) {
    assert.match(name, /^[a-z0-9-]+$/, "a name goes in the page's address as it is");
    // Only the computer starts without a cartridge.
    assert.equal(computer, picture.startsWith("station/"));
    if (cartridge) assert.equal(cartridgeTitle(file(cartridge)), title);
    else assert.equal(name, "station");
    assert.ok(about && controls.every(([keys, action]) => keys && action));
    const png = file(picture);
    assert.deepEqual([png.toString("latin1", 1, 4), png.readUInt32BE(16), png.readUInt32BE(20)], ["PNG", ...size]);
    const game = computer ? await Console.computer(wasm, cartridge && file(cartridge)) : await Console.start(wasm, file(cartridge));
    assert.deepEqual([game.width, game.height], size);
    assert.deepEqual(size, SCREENS[picture.match(/^(?:(.*)\/)?/)[1] ?? ""]);
    for (let frame = 0; frame < 60; frame++) game.runFrame();
  }
});

/** What a PNG holds. Versions of Node may compress the same picture differently. */
const pixels = (png) => {
  const parts = [];
  for (let at = 8; at < png.length; at += 12 + png.readUInt32BE(at)) {
    const [type, data] = [png.toString("latin1", at + 4, at + 8), png.subarray(at + 8, at + 8 + png.readUInt32BE(at))];
    parts.push(type, type === "IDAT" ? inflateSync(data) : data);
  }
  return parts;
};

for (const [name, folder] of [["galaxy", "galaxy"], ["squadron", "2/squadron"], ["miri", "2/miri"]]) test(`the art of ${name} is what its script draws`, (t) => {
  const drawn = mkdtempSync(join(tmpdir(), `${name}-`));
  t.after(() => rmSync(drawn, { recursive: true }));
  execFileSync(process.execPath, [fileURLToPath(new URL(`draw-${name}.mjs`, import.meta.url)), drawn]);
  const kept = fileURLToPath(new URL(`../games/${folder}`, import.meta.url));
  const read = (...path) => readFileSync(join(...path));
  assert.equal(read(kept, "art.asm").toString(), read(drawn, "art.asm").toString());
  const pictures = (folder) => readdirSync(join(folder, "art"), { recursive: true }).sort();
  const names = pictures(drawn);
  assert.deepEqual(pictures(kept), names);
  for (const name of names.filter((name) => name.endsWith(".png"))) assert.deepEqual(pixels(read(kept, "art", name)), pixels(read(drawn, "art", name)), name);
});

/** The packs of land, which make-world.mjs writes next to the art of Slime Airlines. */
const isPack = (name) => /\.(land|pack)$/.test(name);

for (const [name, art, ...lists] of [
  ["chrome", ""], ["wing", "art", "art.asm"], ["airlines", "art", "art.asm"], ["soccer", "art", "art.asm", "clubs.asm"],
]) test(`the models and textures of ${name} are what their script makes`, (t) => {
  const drawn = mkdtempSync(join(tmpdir(), `${name}-`));
  t.after(() => rmSync(drawn, { recursive: true }));
  execFileSync(process.execPath, [fileURLToPath(new URL(`draw-${name}.mjs`, import.meta.url)), drawn]);
  const home = fileURLToPath(new URL(`../games/2/${name}`, import.meta.url));
  const [kept, made] = [home, drawn].map((folder) => join(folder, art));
  const text = (...path) => readFileSync(join(...path)).toString();
  for (const list of lists) assert.equal(text(home, list), text(drawn, list), list);
  assert.deepEqual(readdirSync(kept).filter((name) => !isPack(name)).sort(), readdirSync(made).sort());
  for (const name of readdirSync(made)) {
    const [a, b] = [kept, made].map((folder) => readFileSync(join(folder, name)));
    if (name.endsWith(".obj")) assert.equal(a.toString(), b.toString(), name);
    else if (name.endsWith(".bin")) assert.deepEqual(a, b, name);
    else assert.deepEqual(pixels(a), pixels(b), name);
  }
});

test("the world of airlines is what its script makes of the files that people edit", (t) => {
  const home = mkdtempSync(join(tmpdir(), "world-"));
  t.after(() => rmSync(home, { recursive: true }));
  const made = join(home, "art");
  execFileSync(process.execPath, [fileURLToPath(new URL("make-world.mjs", import.meta.url)), made]);
  const kept = fileURLToPath(new URL("../games/2/airlines/art", import.meta.url));
  assert.equal(readFileSync(join(kept, "../world_packs.asm"), "utf8"), readFileSync(join(home, "world_packs.asm"), "utf8"));
  assert.deepEqual(readdirSync(kept).filter(isPack).sort(), readdirSync(made).sort());
  for (const name of readdirSync(made)) assert.ok(readFileSync(join(kept, name)).equals(readFileSync(join(made, name))), `${name} is old: run scripts/make-world.mjs`);
});

test("the game and the scripts agree about the kinds of land", async () => {
  const { NAMES } = await import(new URL("airlines-land.mjs", import.meta.url));
  const source = readFileSync(new URL("../games/2/airlines/kinds.asm", import.meta.url), "utf8");
  const kinds = [...source.matchAll(/^([A-Z]+) += (\d+)$/gm)].filter(([, name]) => NAMES.includes(name.toLowerCase()));
  assert.deepEqual(kinds.map(([, name, number]) => [name.toLowerCase(), +number]), NAMES.map((name, i) => [name, i]));
});

for (const [what, script, folder] of [
  ["the drums and blasts", "make-sounds.mjs", "shared/sounds"], ["the crowd of soccer", "make-soccer-sounds.mjs", "soccer/sounds"],
  ["the radio of airlines", "make-airlines-sounds.mjs", "airlines/sounds"],
]) test(`${what}: the sounds are what their script makes`, (t) => {
  const made = mkdtempSync(join(tmpdir(), "sounds-"));
  t.after(() => rmSync(made, { recursive: true }));
  execFileSync(process.execPath, [fileURLToPath(new URL(script, import.meta.url)), made]);
  const kept = fileURLToPath(new URL(`../games/2/${folder}`, import.meta.url));
  assert.deepEqual(readdirSync(kept).sort(), readdirSync(made).sort());
  for (const name of readdirSync(made)) {
    const [a, b] = [kept, made].map((folder) => readFileSync(join(folder, name)));
    assert.deepEqual(a.subarray(0, 44), b.subarray(0, 44), name);
    // Versions of Node may round a sine differently.
    for (let at = 44; at < b.length; at += 2) assert.ok(Math.abs(a.readInt16LE(at) - b.readInt16LE(at)) <= 1, name);
  }
});

test("each game has its own address, and any other address shows the list", () => {
  for (const game of games) assert.equal(gameAt(`#${game.name}`, games), game);
  for (const hash of ["", "#", "#hop", "#%"]) assert.equal(gameAt(hash, games), undefined);
});

test("games keep their saves apart", () => {
  // What runs on the computer shares its settings and its disk, so the page looks at no ID there.
  const consoles = games.filter(({ picture }) => !picture.startsWith("station/"));
  assert.ok(consoles.length < games.length);
  const ids = consoles.map(({ cartridge }) => gameId(new Uint8Array(file(cartridge)).buffer));
  assert.equal(new Set(ids).size, consoles.length);
});

test("hop draws its scene", async () => {
  const game = await Console.start(wasm, file("hop.slime"));
  for (let frame = 0; frame < 10; frame++) game.runFrame();
  const { picture } = game;
  const pixel = (x, y) => [...picture.subarray((y * 128 + x) * 4, (y * 128 + x) * 4 + 4)];
  assert.equal(picture.length, 128 * 128 * 4);
  assert.deepEqual(pixel(0, 0), [0x10, 0x20, 0x38, 255], "the sky");
  assert.notDeepEqual(pixel(40, 24), pixel(0, 0), "the first letter");
  assert.notDeepEqual(pixel(0, 96), pixel(0, 0), "the ground");
});

test("the slime walks where the pad says", async () => {
  const game = await Console.start(wasm, file("hop.slime"));
  const { up, down, left, right } = BUTTONS;
  /** The left edge of the slime, which is the only thing in the air just above the ground. */
  const slime = () => {
    for (let x = 0; x < 128; x++) if (game.picture[(94 * 128 + x) * 4 + 1] !== 0x20) return x;
  };
  const play = (held, frames) => {
    game.setPad({ held });
    for (let frame = 0; frame < frames; frame++) game.runFrame();
  };
  play(0, 5);
  const start = slime();
  play(right, 10);
  play(up | down, 2);
  assert.equal(slime(), start + 10);
  play(left, 30);
  play(0, 2);
  assert.equal(slime(), start - 20);
});

test("the cross holds one arm, or two between arms", () => {
  const { up, down, left, right } = BUTTONS;
  assert.equal(crossButtons(0, 0), 0, "the center");
  assert.equal(crossButtons(0.8, 0.1), right);
  assert.equal(crossButtons(-0.8, -0.1), left);
  assert.equal(crossButtons(0.1, -0.8), up);
  assert.equal(crossButtons(-0.1, 0.8), down);
  assert.equal(crossButtons(0.7, -0.7), up | right);
  assert.equal(crossButtons(-0.7, 0.7), down | left);
});

test("the diamond holds the nearest button, or two between neighbors", () => {
  const { a, b, x, y } = BUTTONS;
  assert.equal(diamondButtons(0.7, 0), a);
  assert.equal(diamondButtons(0, 0.7), b);
  assert.equal(diamondButtons(0, -0.7), x);
  assert.equal(diamondButtons(-0.7, 0), y);
  assert.equal(diamondButtons(0.45, 0.45), a | b);
  assert.equal(diamondButtons(-0.45, -0.45), x | y);
});

/** Something like the browser's gamepads, with these numbered buttons pressed. */
const pad = (pressed, axes) => ({
  connected: true, buttons: Array.from({ length: 17 }, (_, i) => ({ pressed: pressed.includes(i) })), axes,
});

test("gamepads map by position, with the stick as a cross", () => {
  assert.equal(gamepadButtons(pad([], [0, 0])), 0);
  assert.equal(gamepadButtons(pad([0, 1, 9, 16], [])), BUTTONS.b | BUTTONS.a | BUTTONS.start);
  assert.equal(gamepadButtons(pad([12, 13, 14, 15], [])), BUTTONS.up | BUTTONS.down | BUTTONS.left | BUTTONS.right);
  assert.equal(gamepadButtons(pad([], [-0.9, 0.9])), BUTTONS.left | BUTTONS.down);
  assert.equal(gamepadButtons(pad([], [0.2, -0.2])), 0, "a stick near its center");
});

test("a gamepad can trade A with B and X with Y, and nothing else", () => {
  const { up, l, r, start, a, b, x, y } = BUTTONS;
  for (const [index, button] of [[0, a], [1, b], [2, x], [3, y], [4, l], [5, r], [9, start], [12, up]]) {
    assert.equal(gamepadButtons(pad([index], []), true), button);
  }
  assert.equal(gamepadButtons(pad([0, 3, 4], []), true), a | y | l);
});

test("all gamepads count as one, and empty places do not", () => {
  let list = [null, null];
  const gamepads = new Gamepads(() => list);
  assert.deepEqual([gamepads.connected, gamepads.held, gamepads.leaving], [false, 0, false]);
  list = [null, pad([0], []), { ...pad([9], []), connected: false }, pad([12], [])];
  assert.deepEqual([gamepads.connected, gamepads.held], [true, BUTTONS.b | BUTTONS.up]);
  gamepads.swapped = true;
  assert.equal(gamepads.held, BUTTONS.a | BUTTONS.up);
  list = [pad([6], []), pad([7], [])];
  assert.equal(gamepads.leaving, false, "L2 and R2 on different gamepads");
  list = [pad([6, 7], [])];
  assert.deepEqual([gamepads.leaving, gamepads.held], [true, 0], "games do not see them");
  list = [{ connected: true, buttons: [], axes: [] }];
  assert.deepEqual([gamepads.held, gamepads.leaving], [0, false], "a gamepad with nothing on it");
});

test("a gamepad works the page once per press", () => {
  let pressed = [];
  const commands = new Commands(new Gamepads(() => [pad(pressed, [])]));
  const tick = (now, ...buttons) => {
    pressed = buttons;
    return commands.tick(now);
  };
  const nothing = { down: false, move: 0, choose: false, leave: false };
  assert.deepEqual(tick(0), nothing);
  assert.deepEqual(tick(16, 13), { ...nothing, down: true, move: 1 });
  assert.deepEqual(tick(32, 13), nothing, "still held");
  assert.deepEqual(tick(48, 12), { ...nothing, down: true, move: -1 });
  for (const button of [0, 1, 9]) {
    tick(64);
    assert.deepEqual(tick(80, button), { ...nothing, down: true, choose: true });
  }
});

test("holding L2 and R2 for half a second leaves, once", () => {
  let pressed = [];
  const commands = new Commands(new Gamepads(() => [pad(pressed, [])]));
  const leaves = (now, ...buttons) => {
    pressed = buttons;
    return commands.tick(now).leave;
  };
  assert.equal(leaves(1000, 6, 7), false);
  assert.equal(leaves(1499, 6, 7), false);
  assert.equal(leaves(1500, 7), false, "let go too soon");
  assert.equal(leaves(1600, 6, 7), false);
  assert.equal(leaves(2100, 6, 7), true);
  assert.equal(leaves(9000, 6, 7), false, "held on");
  assert.equal(leaves(9100), false);
  assert.equal(leaves(9200, 6, 7), false);
  assert.equal(leaves(9700, 6, 7), true);
});

test("a stick rests near its center and stops at its edge", () => {
  assert.deepEqual(stickAt(0.1, -0.1), [0, 0]);
  assert.deepEqual(stickAt(), [0, 0], "a gamepad without one");
  assert.deepEqual(stickAt(-1, 0), [-1, 0]);
  assert.deepEqual(stickAt(0, 7), [0, 1]);
  const [x, y] = stickAt(1, 1);
  assert.ok(Math.abs(Math.hypot(x, y) - 1) < 1e-9 && x === y, "a corner is as far as an edge");
  assert.ok(stickAt(0.16, 0)[0] < 0.02, "it starts gently");
  assert.deepEqual(furthest([0.1, 0], [0, -0.5], [0.3, 0.3]), [0, -0.5]);
  assert.deepEqual(furthest(), [0, 0]);
});

test("a game that uses the sticks sees all of a gamepad", () => {
  let pressed = [6, 7, 12];
  const gamepads = new Gamepads(() => [pad(pressed, [1, 0, 0, -1])]);
  assert.deepEqual([gamepads.held, gamepads.leaving], [BUTTONS.up | BUTTONS.right, true]);
  gamepads.sticks = true;
  assert.deepEqual([gamepads.held, gamepads.leaving], [BUTTONS.up | BUTTONS.l2 | BUTTONS.r2, false]);
  assert.deepEqual([gamepads.left, gamepads.right], [[1, 0], [0, -1]]);
  pressed = [8, 9];
  assert.equal(gamepads.leaving, true);
});

test("a jump makes a sound", async () => {
  const game = await Console.start(wasm, file("hop.slime"));
  const loudest = () => game.samples.reduce((peak, sample) => Math.max(peak, Math.abs(sample)), 0);
  game.runFrame();
  assert.equal(game.samples.length, 801 * 2, "the first frame also has the sample at its end");
  for (let frame = 0; frame < 5; frame++) game.runFrame();
  assert.equal(game.samples.length, 800 * 2);
  assert.equal(loudest(), 0);
  game.setPad({ held: BUTTONS.a });
  game.runFrame();
  assert.ok(loudest() > 1000, `the loudest sample is ${loudest()}`);
  for (let frame = 0; frame < 30; frame++) game.runFrame();
  assert.equal(loudest(), 0, "it fades away");
});

/** Pairs counting up from `first`, with the right side negative. */
const count = (first, size) => Int16Array.from({ length: size * 2 }, (_, i) => (i % 2 ? -1 : 1) * (first + (i >> 1)));
const pull = (queue, size) => {
  const [left, right] = [new Float32Array(size), new Float32Array(size)];
  queue.pull(left, right);
  return [Array.from(left, (value) => value * 32768), Array.from(right, (value) => value * 32768)];
};

test("the sound queue waits until it holds enough, then plays in order", () => {
  const queue = new SampleQueue();
  queue.push(count(1, TARGET - 1));
  assert.deepEqual(pull(queue, 2)[0], [0, 0]);
  queue.push(count(TARGET, 1));
  assert.deepEqual(pull(queue, 3), [[1, 2, 3], [-1, -2, -3]]);
  assert.equal(queue.size, TARGET - 3);
  // Run dry, and it waits again.
  assert.equal(pull(queue, TARGET)[0].at(-4), TARGET);
  queue.push(count(1, 10));
  assert.deepEqual(pull(queue, 2)[0], [0, 0]);
  assert.equal(queue.size, 10);
});

test("the sound queue drops the oldest when too much waits", () => {
  const queue = new SampleQueue();
  queue.push(count(1, 3 * TARGET));
  assert.equal(queue.size, 3 * TARGET);
  queue.push(count(3 * TARGET + 1, 1));
  assert.equal(queue.size, TARGET + 1);
  assert.equal(pull(queue, 1)[0][0], 2 * TARGET + 1);
});

/** A frame of a steady tone, as pairs, starting at sample `first`. The right side is its negative. */
const tone = (first, size) =>
  Int16Array.from({ length: size * 2 }, (_, i) => {
    const value = Math.round(10_000 * Math.sin(((first + (i >> 1)) * 2 * Math.PI * 440) / 48_000));
    return i % 2 ? -value : value;
  });
/** The most that tone changes from one sample to the next, with a little room for rounding. */
const TONE_STEP = 585;
const steepest = (samples) => samples.reduce((most, value, i) => (i ? Math.max(most, Math.abs(value - samples[i - 1])) : 0), 0);

test("the resampler changes nothing when the right amount of sound waits", () => {
  const resampler = new Resampler();
  const output = [0, 1, 2].flatMap((frame) => [...resampler.resample(tone(frame * 800, 800), TARGET)]);
  assert.deepEqual(output, [0, 0, 0, 0, ...tone(0, 2398)], "only 2 samples late");
});

test("the resampler makes up to 1% more or less, with no seams between frames", () => {
  for (const [waiting, expected] of [[0, 1.01], [TARGET / 2, 1.005], [TARGET, 1], [1.5 * TARGET, 0.995], [3 * TARGET, 0.99]]) {
    const resampler = new Resampler();
    const left = [];
    for (let frame = 0; frame < 100; frame++) {
      const pairs = resampler.resample(tone(frame * 800, 800), waiting);
      for (let i = 0; i < pairs.length; i += 2) {
        left.push(pairs[i]);
        assert.ok(Math.abs(pairs[i] + pairs[i + 1]) <= 1, "both sides are treated alike");
      }
    }
    assert.ok(Math.abs(left.length - 80_000 * expected) <= 2, `${left.length} samples with ${waiting} waiting`);
    assert.ok(steepest(left) <= TONE_STEP * 1.01, `a jump of ${steepest(left)} with ${waiting} waiting`);
    // Every sample lies on the same tone, played slightly slower or faster.
    const furthest = left.reduce((most, value, i) => {
      const at = Math.max(0, i / expected - 2);
      return Math.max(most, Math.abs(value - 10_000 * Math.sin((at * 2 * Math.PI * 440) / 48_000)));
    }, 0);
    assert.ok(furthest < 25, `${furthest} off the tone with ${waiting} waiting`);
  }
});

test("the resampler stays in range at the loudest", () => {
  const resampler = new Resampler();
  const square = Int16Array.from({ length: 1600 }, (_, i) => ((i >> 1) % 20 < 10 ? 32767 : -32768));
  // An overshoot that wrapped around would flip sign in the middle of a flat stretch.
  // The first few samples are still the silence before it.
  const output = resampler.resample(square, 0).filter((_, i) => i % 2 === 0).slice(4);
  const flips = output.reduce((flips, value, i) => flips + (i > 0 && value < 0 !== output[i - 1] < 0), 0);
  assert.equal(flips, 79, "between 80 half-waves");
});

test("a bad cartridge says what is wrong", async () => {
  await assert.rejects(Console.start(wasm, new Uint8Array(100)), /the ROM is 100 bytes/);
});

test("a stopped machine throws its report", async () => {
  const broken = Uint8Array.from(hello);
  broken[0x40] = 0;
  const game = await Console.start(wasm, broken);
  assert.throws(() => game.runFrame(), /stopped: \$00 is not an opcode\nat \$0040, bank 0/);
  assert.throws(() => game.runFrame(), /not an opcode/);
});

/** Something like `localStorage`. */
const memory = () => {
  const items = new Map();
  return () => ({ getItem: (key) => items.get(key) ?? null, setItem: (key, value) => items.set(key, value) });
};

test("a cartridge for Game Slime 2 runs on that console", async () => {
  const game = await Console.start(wasm, file("2/islands.slime"));
  assert.deepEqual([game.width, game.height, game.picture.length], [320, 240, 320 * 240 * 4]);
  for (let frame = 0; frame < 200; frame++) {
    game.setPad({ held: BUTTONS.a, left: [1, 0] }); // it uses neither
    game.runFrame();
    assert.equal(game.samples.length, 800 * 2);
  }
  const pixel = (x, y) => [...game.picture.subarray((y * 320 + x) * 4, (y * 320 + x) * 4 + 4)];
  const row = (y) => Array.from({ length: 320 }, (_, x) => pixel(x, y));
  assert.ok(row(100).every(([, , , alpha]) => alpha === 255));
  const [top, haze] = [row(0), row(84)].map((colors) => Math.min(...colors.map(([red]) => red)));
  assert.ok(top < 100 && haze > 150, `the least red is ${top} at the top, and ${haze} at the horizon`);
  const hello2 = await Console.start(wasm, file("2/hello.slime"));
  hello2.runFrame();
  assert.equal(hello2.log.trim(), "Hello from Game Slime 2!");
});

test("Slime Squadron starts, and uses the stick", async () => {
  // A short flight that ends with the stick at `left`.
  const fly = async (left) => {
    const game = await Console.start(wasm, file("2/squadron.slime"));
    assert.equal(game.sticks, true);
    for (const [frames, pad] of [[30, { held: 0 }], [2, { held: BUTTONS.start }], [60, { held: 0 }], [20, { held: 0, left }]]) {
      game.setPad(pad);
      for (let frame = 0; frame < frames; frame++) game.runFrame();
    }
    assert.ok(game.samples.some((sample) => Math.abs(sample) > 1000), "there is music");
    return Buffer.from(game.picture);
  };
  const [level, again, up] = await Promise.all([[0, 0], [0, 0], [0, -1]].map(fly));
  assert.ok(level.equals(again));
  assert.ok(!level.equals(up));
});

/** Slime Station 1 with its disk, after `frames` frames. */
const startComputer = async (frames, cartridge) => {
  const computer = await Console.computer(wasm, cartridge);
  computer.insertDisk(piecesOf(new Uint8Array(file("station/station.disk"))));
  computer.setClock(new Date(1995, 11, 25, 9, 30));
  for (let frame = 0; frame < frames; frame++) computer.runFrame();
  return computer;
};

test("Slime Station 1 answers its keyboard", async () => {
  const start = async (events) => {
    const computer = await startComputer(300);
    assert.equal(computer.keyboard, true);
    for (const event of events) computer.addKey(event);
    for (let frame = 0; frame < 5; frame++) computer.runFrame();
    return Buffer.from(computer.picture);
  };
  const press = (key, character) => ({ key, action: ACTIONS.press, character, modifiers: 0 });
  const [nothing, a, same, b] = await Promise.all([
    [], [press(KEY_NUMBERS.get("KeyA"), 97)], [press(KEY_NUMBERS.get("KeyA"), 97)], [press(0, 98)],
  ].map(start));
  assert.ok(a.equals(same));
  assert.ok(!a.equals(nothing) && !b.equals(nothing) && !a.equals(b));
  assert.equal((await Console.start(wasm, file("2/hello.slime"))).keyboard, false);
});

/** Type a letter for each frame on a computer. */
const type = (computer, text) => {
  for (const character of text) {
    computer.addKey({ key: 0, action: ACTIONS.press, character: character === "\n" ? 10 : character.charCodeAt(0), modifiers: 0 });
    computer.runFrame();
  }
  for (let frame = 0; frame < 20; frame++) computer.runFrame();
};

/** What the network uses of a browser's locks, which Node does not have yet. */
class Locks {
  #held = new Set();

  async request(name, { ifAvailable }, work) {
    assert.ok(ifAvailable);
    if (this.#held.has(name)) return work(null);
    this.#held.add(name);
    try {
      return await work({ name });
    } finally {
      this.#held.delete(name);
    }
  }

  async query() {
    return { held: [...this.#held].map((name) => ({ name })) };
  }
}

test("windows take the places on the network, and pass messages on", async (t) => {
  const locks = new Locks();
  const windows = [];
  const open = async () => {
    const window = { isShown: true, networkName: "game", waitingMessages: 0, got: [], out: [] };
    window.join = (number, present) => (window.joined = [number, present]);
    window.addMessage = (from, bytes) => window.got.push([from, ...bytes]);
    window.takeMessages = () => window.out.splice(0);
    window.network = new Network(window, locks, new BroadcastChannel("test"), () => window.isShown);
    t.after(() => window.network.close());
    windows.push(window);
    await window.network.look();
    return window;
  };
  const look = async () => {
    for (const { network } of windows) await network.look();
    return windows.map(({ joined }) => joined);
  };
  const send = async (window, ...messages) => {
    window.out.push(...messages.map(([to, ...bytes]) => ({ to, bytes: new Uint8Array(bytes) })));
    window.network.send();
    await new Promise((resolve) => setTimeout(resolve, 20));
    return windows.map(({ got }) => got.splice(0));
  };
  const [first, second, third] = [await open(), await open(), await open()];
  assert.deepEqual(await look(), [[0, 0b111], [1, 0b111], [2, 0b111]]);
  assert.deepEqual(await send(first, [1, 5], [2, 6, 7], [0xffff, 8], [3, 9]), [[], [[0, 5], [0, 8]], [[0, 6, 7], [0, 8]]]);
  // Whoever is hidden or plays another game is away, and gets the same place again.
  first.isShown = false;
  second.networkName = "other";
  assert.deepEqual((await look()).at(-1), [2, 0b100]);
  assert.deepEqual([first.joined, second.joined], [[0, 0], [0, 1]]);
  assert.deepEqual(await send(first, [0xffff, 1]), [[], [], []]);
  assert.deepEqual(await send(second, [0xffff, 1]), [[], [], []]);
  second.networkName = undefined;
  assert.deepEqual((await look())[1], [0, 0]);
  first.isShown = true;
  second.networkName = "game";
  await look();
  assert.deepEqual(await look(), [[0, 0b111], [1, 0b111], [2, 0b111]]);
  // The fifth computer finds no place until one is free.
  await open();
  const fifth = await open();
  assert.deepEqual(fifth.joined, [0, 0]);
  second.network.close();
  await fifth.network.look();
  assert.deepEqual(fifth.joined, [1, 0b1111]);
  // What does not listen leaves, and another build cannot send nonsense.
  third.waitingMessages = 5000;
  assert.deepEqual((await send(first, [2, 1]))[2], []);
  await third.network.look();
  assert.deepEqual(third.joined, [0, 0]);
  const other = new BroadcastChannel("test");
  t.after(() => other.close());
  for (const data of [undefined, { from: 9, bytes: new Uint8Array(1) }, { from: 1, bytes: new Uint8Array(257) }, { from: 1, bytes: [1] }]) {
    other.postMessage(data && { network: "game", to: 0, ...data });
  }
  assert.deepEqual((await send(first))[0], []);
});

test("one computer visits the bulletin board of another", async (t) => {
  const locks = new Locks();
  const [host, guest] = [await startComputer(300), await startComputer(300)];
  assert.equal(host.networkName, "Slime Station");
  assert.equal((await Console.start(wasm, file("2/chrome.slime"))).networkName, undefined);
  const networks = [];
  for (const computer of [host, guest]) {
    const network = new Network(computer, locks, new BroadcastChannel("board"), () => true);
    t.after(() => network.close());
    await network.look();
    networks.push(network);
  }
  await networks[0].look();
  const board = async (command) => {
    type(host, command);
    type(guest, "visit\n");
    for (let frame = 0; frame < 60; frame++) {
      for (const computer of [host, guest]) computer.runFrame();
      for (const network of networks) network.send();
      await new Promise((resolve) => setTimeout(resolve, 2));
    }
    return Buffer.from(guest.picture);
  };
  const page = await board("board\n");
  // The blue bar over a page, and the first page's green stripe.
  const colorAt = (x, y) => [...page.subarray((y * 640 + x) * 4, (y * 640 + x) * 4 + 3)];
  assert.deepEqual(colorAt(4, 24), colorAt(200, 24));
  assert.notDeepEqual(colorAt(4, 24), colorAt(4, 40));
  assert.deepEqual(colorAt(4, 56), colorAt(4, 88));
  assert.notDeepEqual(colorAt(4, 56), colorAt(4, 104));
});

test("the computer's disk goes in and out in pieces", async () => {
  const computer = await startComputer(300);
  const before = computer.disk.slice();
  assert.equal(before.length, DISK_SIZE);
  assert.deepEqual(computer.takeDiskChanges(), []);
  type(computer, "echo Hello > hello\n");
  const changes = computer.takeDiskChanges();
  assert.ok(changes.length > 0 && changes.length < 4);
  assert.deepEqual(computer.takeDiskChanges(), []);
  for (const [number, bytes] of changes) before.set(bytes, number * PIECE);
  assert.ok(Buffer.from(before).equals(Buffer.from(computer.disk)));

  const saved = diskFile(before);
  checkDisk(saved);
  assert.ok(saved.length < 1_000_000, "the empty rest of the disk is left out");
  assert.ok(Buffer.from(saved).includes("Hello"));
  const pieces = piecesOf(saved);
  const again = new Uint8Array(DISK_SIZE);
  for (const [number, bytes] of pieces) again.set(bytes, number * PIECE);
  assert.ok(Buffer.from(again).equals(Buffer.from(before)));
  assert.throws(() => checkDisk(new TextEncoder().encode("a picture")), /not a disk/);
  const large = new Uint8Array(DISK_SIZE + 1);
  large.set(saved);
  assert.throws(() => checkDisk(large), /40 MB/);
});

test("a cartridge starts before the computer's disk, and the settings are kept", async () => {
  const [disk, cartridge] = await Promise.all([startComputer(300), startComputer(300, file("station/hello.slime"))]);
  assert.equal(cartridge.keyboard, true);
  assert.ok(!Buffer.from(disk.picture).equals(Buffer.from(cartridge.picture)));
  const computer = await Console.computer(wasm);
  assert.equal(computer.disk.length, 0);
  computer.loadSave(new Uint8Array(256).fill(1));
  assert.equal(computer.takeSave(), undefined);
});

test("the computer plays the games of the older consoles", async () => {
  for (const [name, sticks] of [["hop", false], ["2/squadron", true]]) {
    const computer = await startComputer(300, file(`${name}.slime`));
    assert.deepEqual([computer.keyboard, computer.sticks], [false, sticks], name);
    assert.deepEqual([computer.width, computer.height], [640, 480]);
    const held = async (pad) => {
      const computer = await startComputer(300, file(`${name}.slime`));
      computer.setPad(pad);
      for (let frame = 0; frame < 30; frame++) computer.runFrame();
      return Buffer.from(computer.picture);
    };
    assert.ok(!(await held({ held: 0 })).equals(await held({ held: BUTTONS.start | BUTTONS.right })), name);
  }
});

test("a cartridge in the computer keeps its own save, which its own console can read", async (t) => {
  const cartridge = buildTest(t, "test-save.asm");
  let save;
  for (const expected of ["1", "2"]) {
    const computer = await Console.computer(wasm, cartridge);
    computer.loadCartridgeSave(save);
    save = undefined;
    for (let frame = 0; frame < 260; frame++) {
      computer.runFrame();
      save = computer.takeCartridgeSave() ?? save;
    }
    assert.equal(computer.log, expected);
    assert.equal(computer.takeSave(), undefined, "the computer's settings are apart from it");
  }
  const game = await Console.start(wasm, cartridge, save);
  game.runFrame();
  assert.equal(game.log, "3");
});

/** The browser's `Worker` as far as painters.js needs it, on this thread. Messages arrive a little later. */
class WorkerHere {
  constructor(address) {
    const inside = { WebAssembly, Uint8Array, postMessage: (data) => setImmediate(() => this.onmessage({ data })) };
    runInNewContext(readFileSync(address, "utf8"), inside);
    this.postMessage = (data) => setImmediate(() => inside.onmessage({ data }));
  }
  terminate() {}
}

test("workers draw the computer's 3D as it does without them", async (t) => {
  t.after(() => delete globalThis.Worker);
  globalThis.Worker = WorkerHere;
  const cartridge = file("2/chrome.slime");
  const alone = await startComputer(0, cartridge);
  const shared = await startComputer(0, cartridge);
  const painters = await Painters.start(wasm, 3);
  assert.equal(painters.count, 3);
  let messages = 0;
  painters.onrows = (rows) => (messages++, shared.addRows(rows));
  shared.share(painters);
  let waited = 0;
  for (let frame = 0; frame < 320; frame++) {
    alone.runFrame();
    while (!shared.runFrame()) {
      waited++;
      await new Promise((resolve) => setImmediate(resolve));
    }
    if (frame < 200) continue;
    assert.ok(Buffer.from(alone.picture).equals(Buffer.from(shared.picture)), `frame ${frame}`);
    assert.deepEqual(alone.samples, shared.samples);
  }
  assert.ok(messages > 100 && waited > 0);

  delete globalThis.Worker;
  t.mock.method(console, "warn", () => {});
  assert.equal(await Painters.start(wasm, 2), undefined, "a browser without workers still plays");
  assert.deepEqual([undefined, 1, 2, 4, 16].map((threads) => paintersFor(threads)), [2, 0, 2, 3, 4]);
});

test("a slow device only enlarges the picture", async () => {
  const [finer, enlarged] = await Promise.all([0, 1].map(() => startComputer(300, file("2/chrome.slime"))));
  assert.equal(enlarged.drawEnlarged(), true);
  assert.equal(enlarged.drawEnlarged(), false);
  for (const computer of [finer, enlarged]) for (let frame = 0; frame < 3; frame++) computer.runFrame();
  assert.ok(!Buffer.from(finer.picture).equals(Buffer.from(enlarged.picture)));
  assert.equal((await Console.start(wasm, hello)).drawEnlarged(), false);

  const frames = (times) => {
    const effort = new Effort();
    return times.findIndex((time) => effort.add(time));
  };
  assert.equal(frames(Array(600).fill(12)), -1);
  assert.equal(frames([...Array(100).fill(5), 2000, 3000, ...Array(100).fill(5)]), -1, "a pause is not a slow device");
  const waits = (work, total) => {
    const effort = new Effort();
    return Array(600).fill(0).some(() => effort.add(work, total));
  };
  assert.equal(waits(5, 15), false, "the page can use the time in which it waits for workers");
  assert.equal(waits(5, 17), true);
  const slow = frames(Array(600).fill(20));
  assert.ok(slow > 60 && slow < 120, slow);
});

test("only a cartridge goes in the computer's reader", () => {
  checkCartridge(hello);
  checkCartridge(file("station/hello.slime"));
  checkCartridge(file("station/ooze.slime"));
  for (const bytes of [new Uint8Array(0), new TextEncoder().encode("a picture"), hello.subarray(0, 40), file("station/station.disk")]) {
    assert.throws(() => checkCartridge(bytes), /not a cartridge/);
  }
});

test("the keys have the numbers and the names that the assembler gives them", () => {
  const table = readFileSync(new URL("../docs/station/ASM.md", import.meta.url), "utf8");
  for (const [name, code] of [["A", "KeyA"], ["Z", "KeyZ"]]) assert.match(table, new RegExp(`KEY_${name}\\b`), code);
  const numbers = { KeyA: 4, KeyZ: 29, Digit1: 30, Digit0: 39, Enter: 40, Backslash: 49, Semicolon: 51, CapsLock: 57, F1: 58, F12: 69,
    PrintScreen: 70, PageDown: 78, ArrowRight: 79, ArrowUp: 82, NumLock: 83, NumpadEnter: 88, Numpad1: 89, NumpadDecimal: 99,
    IntlBackslash: 100, ContextMenu: 101, ControlLeft: 224, MetaRight: 231 };
  for (const [code, number] of Object.entries(numbers)) assert.equal(KEY_NUMBERS.get(code), number, code);
});

test("keys carry their characters in the person's own layout", () => {
  const event = (changes) => ({ type: "keydown", code: "KeyQ", key: "a", repeat: false, isComposing: false,
    shiftKey: false, ctrlKey: false, altKey: false, metaKey: false, ...changes });
  assert.deepEqual(keyEvent(event({})), { key: 20, action: 0, character: 97, modifiers: 0 });
  assert.deepEqual(keyEvent(event({ key: "A", shiftKey: true, ctrlKey: true, repeat: true })), { key: 20, action: 1, character: 65, modifiers: 3 });
  assert.deepEqual(keyEvent(event({ type: "keyup" })), { key: 20, action: 2, character: 0, modifiers: 0 });
  assert.deepEqual(keyEvent(event({ code: "F1", key: "F1" })), { key: 58, action: 0, character: 0, modifiers: 0 });
  assert.deepEqual(keyEvent(event({ code: "", key: "Enter" })), { key: 0, action: 0, character: 10, modifiers: 0 });
  assert.equal(keyEvent(event({ key: "Dead" })), undefined);
  assert.equal(keyEvent(event({ code: "", key: "Unidentified" })), undefined);
  assert.equal(keyEvent(event({ code: "", key: "Shift" })), undefined);
});

test("text from a keyboard on the screen becomes characters", () => {
  assert.deepEqual(typedBetween("  ", "  hi"), [104, 105]);
  assert.deepEqual(typedBetween("  teh", "  the "), [8, 8, 104, 101, 32]);
  assert.deepEqual(typedBetween("  ", " "), [8]);
  assert.deepEqual(typedBetween("´", "é\n"), [8, 233, 10]);
  assert.deepEqual(typedBetween("", "a😀"), [97]);
});

test("a save of another size is left alone", async () => {
  for (const [cartridge, size] of [["hello.slime", 8192], ["2/hello.slime", 32_768]]) {
    for (const wrong of [0, 5, size === 8192 ? 32_768 : 8192]) await Console.start(wasm, file(cartridge), new Uint8Array(wrong));
    await Console.start(wasm, file(cartridge), new Uint8Array(size));
  }
});

/** Build a program that is only for tests, from the folder this file is in. `t` is the test. */
const buildTest = (t, name) => {
  const folder = mkdtempSync(join(tmpdir(), "slime-"));
  t.after(() => rmSync(folder, { recursive: true }));
  copyFileSync(new URL(name, import.meta.url), join(folder, "test.asm"));
  execFileSync(fileURLToPath(new URL("../target/release/slime", import.meta.url)), ["asm", "test.asm"], { cwd: folder });
  return new Uint8Array(readFileSync(join(folder, "test.slime"))).buffer;
};

test("the sticks, L2 and R2 reach a game that uses them", async (t) => {
  const game = await Console.start(wasm, buildTest(t, "test-sticks.asm"));
  assert.equal(game.sticks, true);
  game.setPad({ held: BUTTONS.a | BUTTONS.r2, left: [-1, 0.5], right: [0, 1] });
  game.runFrame();
  game.runFrame();
  assert.equal(game.log, "06482");
  for (const other of ["hop.slime", "2/islands.slime"]) assert.equal((await Console.start(wasm, file(other))).sticks, false);
});

test("a save comes back in the next session", async (t) => {
  // This game adds 1 to the first byte of save RAM, then writes it to the log.
  const cartridge = buildTest(t, "test-save.asm");
  const id = gameId(cartridge);
  assert.equal(id, "testsave");
  const storage = memory();
  for (const expected of ["1", "2", "3"]) {
    const game = await Console.start(wasm, cartridge, readSave(id, storage));
    assert.equal(game.takeSave(), undefined);
    game.runFrame();
    assert.equal(game.log, expected);
    writeSave(id, game.takeSave(), storage);
    assert.equal(game.takeSave(), undefined, "nothing new to keep");
  }
  assert.equal(readSave("other", storage), undefined);
});

test("a setting is off until it is changed, and is kept", (t) => {
  const storage = memory();
  assert.equal(readSetting("a", storage), false);
  writeSetting("a", true, storage);
  assert.deepEqual([readSetting("a", storage), readSetting("b", storage)], [true, false]);
  writeSetting("a", false, storage);
  assert.equal(readSetting("a", storage), false);
  t.mock.method(console, "warn", () => {});
  const refuse = () => {
    throw new Error("denied");
  };
  writeSetting("a", true, refuse);
  assert.equal(readSetting("a", refuse), false);
});

test("a browser that cannot keep saves still plays", (t) => {
  t.mock.method(console, "warn", () => {});
  const refuse = () => {
    throw new Error("denied");
  };
  assert.equal(readSave("a", refuse), undefined);
  writeSave("a", new Uint8Array(8192), refuse);
  const damaged = () => ({ getItem: () => "%%%" });
  assert.equal(readSave("a", damaged), undefined);
});

/**
 * Run the clock, the resampler and the sound queue together, as the page does, for `seconds`.
 * `round` rounds the times the browser reports, in milliseconds, with 0 for exact times.
 * Returns the frames each tick ran, and the left side of what the speaker played.
 */
const simulate = ({ refresh, round, rate, seconds }) => {
  const [clock, resampler, queue] = [new FrameClock(), new Resampler(), new SampleQueue()];
  const [frames, heard] = [[], []];
  let [waiting, made] = [TARGET, 0];
  for (let tick = 0; tick < refresh * seconds; tick++) {
    const time = (tick * 1000) / refresh;
    // The speaker takes 128 samples at a time, at its own rate.
    while (((heard.length + 128) * 1000) / rate <= time) heard.push(...pull(queue, 128)[0]);
    const now = 1234.567 + time;
    const due = clock.tick(round ? Math.round(now / round) * round : now);
    for (let i = 0; i < due; i++) {
      queue.push(resampler.resample(tone(made, 800), waiting));
      made += 800;
      waiting = queue.size;
    }
    frames.push(due);
  }
  return { frames, heard };
};

for (const round of [0, 0.1, 1]) {
  const times = round ? `times rounded to ${round} ms` : "exact times";
  for (const rate of [47_980, 48_000, 48_010]) {
    test(`60 Hz runs one frame per tick and never drops sound: ${times}, speaker at ${rate} Hz`, () => {
      const { frames, heard } = simulate({ refresh: 60, round, rate, seconds: 30 });
      assert.deepEqual([...new Set(frames.slice(1))], [1]);
      // Silence, lost samples or a seam would all break the tone.
      const steady = heard.slice(rate);
      assert.ok(steepest(steady) <= TONE_STEP * 1.01, `a jump of ${steepest(steady)}`);
      const crossings = steady.filter((value, i) => i > 0 && value >= 0 && steady[i - 1] < 0).length;
      assert.ok(Math.abs(crossings - (440 * steady.length) / 48_000) < 5, `${crossings} waves`);
    });
  }

  test(`30, 90 and 120 Hz run frames evenly: ${times}`, () => {
    for (const [refresh, gaps] of [[30, [0, 1]], [90, [1, 2]], [120, [2]]]) {
      const { frames, heard } = simulate({ refresh, round, rate: 48_000, seconds: 30 });
      const total = frames.reduce((sum, count) => sum + count);
      assert.ok(Math.abs(total - 1800) <= 2, `${total} frames at ${refresh} Hz`);
      // How many ticks after the last frame each one runs.
      const ticks = frames.flatMap((count, tick) => Array(count).fill(tick));
      const seen = new Set(ticks.slice(1).map((tick, i) => tick - ticks[i]));
      assert.deepEqual([...seen].sort(), gaps, `ticks between frames at ${refresh} Hz`);
      assert.ok(steepest(heard.slice(48_000)) <= TONE_STEP * 1.01, `sound at ${refresh} Hz`);
    }
  });
}

test("a missed tick is made up, and a long pause is not", () => {
  const clock = new FrameClock();
  const ticks = [0, 1, 3, 6, 10, 11].map((frame) => clock.tick((frame * 1000) / 60));
  assert.deepEqual(ticks, [0, 1, 2, 3, 4, 1]);
  assert.equal(clock.tick(60_000), 1);
  assert.equal(clock.tick(60_000 + 1000 / 60), 1);
});
