import { Console, FrameClock, SCREEN } from "./console.js";
import { Pad } from "./pad.js";

const element = (id) => document.getElementById(id);
const show = (id, text) => {
  if (element(id).textContent !== text) element(id).textContent = text;
};

const canvas = element("screen");
const screen = canvas.getContext("2d");
const draw = (game) => screen.putImageData(new ImageData(game.picture, SCREEN), 0, 0);

/** Make the screen as large as fits, with every pixel the same whole number of device pixels. */
const resize = () => {
  const space = canvas.parentElement.getBoundingClientRect();
  const pixels = Math.min(space.width, space.height) * devicePixelRatio;
  const side = (Math.max(1, Math.floor(pixels / SCREEN)) * SCREEN) / devicePixelRatio;
  canvas.style.width = canvas.style.height = `${side}px`;
};
new ResizeObserver(resize).observe(canvas.parentElement);

const load = async (path) => {
  const response = await fetch(path);
  if (!response.ok) throw new Error(`could not load ${path}: ${response.status}`);
  return response.arrayBuffer();
};

const fail = (error) => show("error", error.message);

try {
  const pad = new Pad(element("pad"));
  const game = await Console.start(...(await Promise.all([load("slime.wasm"), load("hop.slime")])));
  const clock = new FrameClock();
  const update = (now) => {
    try {
      for (let due = clock.tick(now); due > 0; due--) {
        game.setPad(pad.held);
        game.runFrame();
      }
    } catch (error) {
      draw(game);
      show("log", game.log);
      return fail(error);
    }
    draw(game);
    show("log", game.log);
    requestAnimationFrame(update);
  };
  requestAnimationFrame(update);
} catch (error) {
  fail(error);
}
