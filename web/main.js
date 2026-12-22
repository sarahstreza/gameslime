import { Console, FrameClock, SCREEN } from "./console.js";
import { Pad } from "./pad.js";
import { gameId, readSave, writeSave } from "./saves.js";
import { Speaker } from "./speaker.js";

const element = (id) => document.getElementById(id);
const show = (id, text) => {
  if (element(id).textContent !== text) element(id).textContent = text;
};

const canvas = element("screen");
const screen = canvas.getContext("2d");
const draw = (game) => screen.putImageData(new ImageData(game.picture, SCREEN), 0, 0);

/** Make the screen as large as fits, with every pixel the same whole number of device pixels. */
const resize = () => {
  const space = document.querySelector("main").getBoundingClientRect();
  const pixels = Math.min(space.width, space.height) * devicePixelRatio;
  const side = (Math.max(1, Math.floor(pixels / SCREEN)) * SCREEN) / devicePixelRatio;
  canvas.style.width = canvas.style.height = `${side}px`;
};
new ResizeObserver(resize).observe(document.querySelector("main"));

/** Load a file from the folder this script is in, so that it comes from the same build. */
const load = async (path) => {
  const response = await fetch(new URL(path, import.meta.url));
  if (!response.ok) throw new Error(`could not load ${path}: ${response.status}`);
  return response.arrayBuffer();
};

const fail = (error) => show("error", error.message);

/** Some browsers throw when a page so much as mentions this, so `saves.js` asks for it when needed. */
const storage = () => localStorage;

/** Play a loaded game until it stops. `speaker` is undefined if this browser cannot play its sound. */
const play = (game, id, speaker) => {
  const pad = new Pad(element("pad"));
  const clock = new FrameClock();
  const update = (now) => {
    let error;
    try {
      for (let due = clock.tick(now, speaker?.speed); due > 0; due--) {
        game.setPad(pad.held);
        game.runFrame();
        speaker?.play(game.samples);
      }
    } catch (stopped) {
      error = stopped;
    }
    const save = game.takeSave();
    if (save) writeSave(id, save, storage);
    draw(game);
    show("log", game.log);
    if (error) fail(error);
    else requestAnimationFrame(update);
  };
  requestAnimationFrame(update);
};

try {
  const [wasm, cartridge] = await Promise.all([load("slime.wasm"), load("breakout.slime")]);
  const id = gameId(cartridge);
  const game = await Console.start(wasm, cartridge, readSave(id, storage));
  const button = element("play");
  button.disabled = false;
  button.addEventListener("click", async () => {
    button.hidden = true;
    const speaker = await Speaker.start().catch((error) => console.warn("No sound:", error));
    play(game, id, speaker);
  }, { once: true });
} catch (error) {
  fail(error);
}
