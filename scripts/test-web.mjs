// Checks the built web console without a browser. Run scripts/build-web.sh first.
import assert from "node:assert/strict";
import { readFileSync } from "node:fs";
import { test } from "node:test";
import { Console, FrameClock } from "../target/site/console.js";

const file = (name) => readFileSync(new URL(`../target/site/${name}`, import.meta.url));
const wasm = file("slime.wasm");
const hello = file("hello.slime");

test("hello world runs", async () => {
  const game = await Console.start(wasm, hello);
  assert.equal(game.log, "");
  for (let frame = 0; frame < 120; frame++) game.runFrame();
  assert.equal(game.log, "Hello, world!");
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

test("the clock runs 60 frames per second on any display", () => {
  for (const refresh of [30, 60, 90, 120]) {
    const clock = new FrameClock();
    let frames = 0;
    for (let i = 0; i <= refresh * 10; i++) frames += clock.tick((i * 1000) / refresh);
    assert.ok(Math.abs(frames - 600) <= 1, `${frames} frames at ${refresh} Hz`);
  }
  const clock = new FrameClock();
  clock.tick(0);
  assert.equal(clock.tick(60_000), 1, "a long pause does not cause a rush to catch up");
});
