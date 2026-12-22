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
