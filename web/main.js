import { Console, FrameClock, SCREEN } from "./console.js";

const show = (id, text) => {
  const element = document.getElementById(id);
  if (element.textContent !== text) element.textContent = text;
};

const screen = document.getElementById("screen").getContext("2d");
const draw = (game) => screen.putImageData(new ImageData(game.picture, SCREEN), 0, 0);

const load = async (path) => {
  const response = await fetch(path);
  if (!response.ok) throw new Error(`could not load ${path}: ${response.status}`);
  return response.arrayBuffer();
};

const fail = (error) => {
  show("status", "Stopped");
  show("error", error.message);
};

try {
  const game = await Console.start(...(await Promise.all([load("slime.wasm"), load("hop.slime")])));
  const clock = new FrameClock();
  const update = (now) => {
    try {
      for (let due = clock.tick(now); due > 0; due--) game.runFrame();
    } catch (error) {
      draw(game);
      show("log", game.log);
      return fail(error);
    }
    draw(game);
    show("log", game.log);
    show("status", "Running");
    requestAnimationFrame(update);
  };
  requestAnimationFrame(update);
} catch (error) {
  fail(error);
}
