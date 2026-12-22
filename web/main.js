import { Console, FrameClock } from "./console.js";

const show = (id, text) => {
  const element = document.getElementById(id);
  if (element.textContent !== text) element.textContent = text;
};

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
  const game = await Console.start(...(await Promise.all([load("slime.wasm"), load("hello.slime")])));
  const clock = new FrameClock();
  let frames = 0;
  const update = (now) => {
    try {
      for (let due = clock.tick(now); due > 0; due--, frames++) game.runFrame();
    } catch (error) {
      show("log", game.log);
      return fail(error);
    }
    show("log", game.log);
    show("status", `Running, ${Math.floor(frames / 60)} seconds`);
    requestAnimationFrame(update);
  };
  requestAnimationFrame(update);
} catch (error) {
  fail(error);
}
