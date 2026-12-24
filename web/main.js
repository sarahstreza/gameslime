import { Console, FrameClock } from "./console.js";
import { gameAt, showGames } from "./directory.js";
import { Commands, Gamepads } from "./gamepads.js";
import { Pad } from "./pad.js";
import { gameId, readSave, writeSave } from "./saves.js";
import { readSetting, writeSetting } from "./settings.js";
import { Speaker } from "./speaker.js";

const element = (id) => document.getElementById(id);
const show = (id, text) => {
  if (element(id).textContent !== text) element(id).textContent = text;
};

const canvas = element("screen");
const screen = canvas.getContext("2d");
const draw = (game) => screen.putImageData(new ImageData(game.picture, game.width), 0, 0);

/** Make the screen as large as fits, with every pixel the same whole number of device pixels. */
const resize = () => {
  const space = document.querySelector("main").getBoundingClientRect();
  const fits = Math.min(space.width / canvas.width, space.height / canvas.height) * devicePixelRatio;
  const scale = Math.max(1, Math.floor(fits)) / devicePixelRatio;
  canvas.style.width = `${canvas.width * scale}px`;
  canvas.style.height = `${canvas.height * scale}px`;
};
new ResizeObserver(resize).observe(document.querySelector("main"));

/** The address of a file in the folder this script is in, so that it comes from the same build. */
const address = (path) => new URL(path, import.meta.url).href;

const load = async (path) => {
  const response = await fetch(address(path));
  if (!response.ok) throw new Error(`could not load ${path}: ${response.status}`);
  return response.arrayBuffer();
};

/** Some browsers throw when a page so much as mentions this, so `saves.js` asks for it when needed. */
const storage = () => localStorage;

/**
 * The page's one speaker, once a tap has allowed sound. It resolves to undefined if this browser
 * cannot play it.
 */
let speaker;
const allowSound = () => {
  speaker ??= Speaker.start().catch((error) => console.warn("No sound:", error));
};

const gamepads = new Gamepads();

/** Play a loaded game until it stops or `signal` aborts. */
const play = (game, id, speaker, signal) => {
  const pad = new Pad(element("pad"), gamepads, signal);
  const clock = new FrameClock();
  const update = (now) => {
    if (signal.aborted) return;
    let error;
    try {
      for (let due = clock.tick(now); due > 0; due--) {
        game.setPad(pad.state);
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
    if (error) show("error", error.message);
    else requestAnimationFrame(update);
  };
  requestAnimationFrame(update);
};

/** Draw the pad for a game that uses the sticks, L2 and R2, or for one that does not. */
const useSticks = (used) => {
  gamepads.sticks = used;
  element("pad").classList.toggle("sticks", used);
};

/** Load a game and play it. It waits for the Play button unless a tap has already allowed sound. */
const open = async ({ cartridge: file }, signal) => {
  const button = element("play");
  button.hidden = speaker !== undefined;
  button.disabled = true;
  show("log", "");
  show("error", "");
  screen.clearRect(0, 0, canvas.width, canvas.height);
  try {
    const [wasm, cartridge] = await Promise.all([load("slime.wasm"), load(file)]);
    const id = gameId(cartridge);
    const game = await Console.start(wasm, cartridge, readSave(id, storage));
    if (signal.aborted) return;
    useSticks(game.sticks);
    // This also clears it.
    [canvas.width, canvas.height] = [game.width, game.height];
    resize();
    if (!speaker) {
      button.disabled = false;
      await new Promise((resolve) => button.addEventListener("click", resolve, { once: true, signal }));
      button.hidden = true;
    }
    const sound = await speaker;
    if (!signal.aborted) play(game, id, sound, signal);
  } catch (error) {
    if (!signal.aborted) show("error", error.message);
  }
};

/** Call `change` with a setting now, and with its opposite each time its button is pressed. */
const setting = (name, button, change) => {
  let on = readSetting(name, storage);
  change(on);
  button.addEventListener("click", () => {
    on = !on;
    change(on);
    writeSetting(name, on, storage);
  });
};
setting("hide-pad", element("pad-toggle"), (hidden) => {
  element("pad").hidden = hidden;
  show("pad-toggle", hidden ? "Show controls" : "Hide controls");
});
setting("swap-buttons", element("swap"), (swapped) => {
  gamepads.swapped = swapped;
  element("swap").setAttribute("aria-pressed", swapped);
});

// Safari on iPhones has no full screen for pages.
const full = element("full");
full.hidden = !document.fullscreenEnabled;
full.addEventListener("click", () => {
  const change = document.fullscreenElement
    ? document.exitFullscreen()
    : document.documentElement.requestFullscreen({ navigationUI: "hide" });
  change.catch((error) => console.warn("Could not change to or from full screen:", error));
});
document.addEventListener("fullscreenchange", () => show("full", document.fullscreenElement ? "Exit full screen" : "Full screen"));

/** Let gamepads work the page. `leaveGame` goes from a game to the list. */
const followGamepads = (leaveGame) => {
  const commands = new Commands(gamepads);
  let following = false;
  const showHelp = (shown) => {
    for (const id of ["swap", "gamepad-help"]) element(id).hidden = !shown;
  };
  const follow = (now) => {
    following = gamepads.connected;
    if (!following) return showHelp(false);
    requestAnimationFrame(follow);
    const { down, move, choose, leave } = commands.tick(now);
    // Browsers that count a gamepad's button as a tap allow sound from here. In others the game
    // is silent until the screen is touched.
    if (down) speaker?.then((speaker) => speaker?.wake());
    if (!element("player").hidden) {
      if (leave) leaveGame();
      else if (choose && !element("play").hidden) element("play").click();
      return;
    }
    const links = [...element("games").querySelectorAll("a")];
    const at = links.indexOf(document.activeElement);
    if (at < 0 && (move || choose)) links[0]?.focus();
    else if (move) links[at + move]?.focus();
    else if (choose) links[at].click();
  };
  const begin = () => {
    if (following) return;
    following = true;
    showHelp(true);
    requestAnimationFrame(follow);
  };
  // Browsers keep a gamepad secret until one of its buttons is pressed, and then send this.
  addEventListener("gamepadconnected", begin);
  if (gamepads.connected) begin();
};

try {
  const games = JSON.parse(new TextDecoder().decode(await load("games.json")));
  showGames(element("games"), games, address);

  // This tap is the one that allows sound, so the game can start at once.
  element("games").addEventListener("click", (event) => {
    const elsewhere = event.ctrlKey || event.metaKey || event.shiftKey; // a new tab or window
    if (event.target.closest("a") && !elsewhere) allowSound();
  });
  element("play").addEventListener("click", allowSound);

  /** Stops the game being played. */
  let leave = new AbortController();
  /** Whether the list is the page before this one in the browser's history. */
  let listIsBehind = false;
  const route = () => {
    leave.abort();
    leave = new AbortController();
    useSticks(false);
    const game = gameAt(location.hash, games);
    listIsBehind = game !== undefined && !element("directory").hidden;
    element("directory").hidden = game !== undefined;
    element("player").hidden = game === undefined;
    document.body.classList.toggle("playing", game !== undefined);
    document.body.classList.toggle("no-controls", game?.controls.length === 0);
    document.title = game ? `${game.title} · Game Slime` : "Game Slime";
    if (game) open(game, leave.signal);
  };
  const leaveGame = () => {
    if (listIsBehind) history.back();
    else location.replace("#");
  };
  element("back").addEventListener("click", (event) => {
    event.preventDefault();
    leaveGame();
  });
  addEventListener("hashchange", route);
  route();
  followGamepads(leaveGame);
} catch (error) {
  show("failure", error.message);
}
