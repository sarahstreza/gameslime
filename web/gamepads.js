// Game controllers: what they hold, and how they work the page itself.
import { BUTTONS, furthest, gamepadButtons, stickAt } from "./pad.js";

const { up, down, left, right, a, b, start } = BUTTONS;

// The two buttons that leave a game together, in the browsers' standard layout: L2 and R2, which most
// games do not see, or SELECT and START for the games that use L2 and R2.
const LEAVE = [6, 7];
const LEAVE_WITH_STICKS = [8, 9];
/** How long they must be held to leave a game, in milliseconds. */
const LEAVE_TIME = 500;

/** All the browser's gamepads as one. `list` gives them, with `null` in the empty places. */
export class Gamepads {
  /** Whether A and B, and X and Y, trade places. */
  swapped = false;
  /** Whether the game being played uses the sticks, L2 and R2. */
  sticks = false;
  #list;

  constructor(list = () => navigator.getGamepads?.() ?? []) {
    this.#list = list;
  }

  get #all() {
    return [...this.#list()].filter((gamepad) => gamepad?.connected);
  }

  get connected() {
    return this.#all.length > 0;
  }

  /** Every button held now, as a sum of `BUTTONS`. */
  get held() {
    return this.#all.reduce((held, gamepad) => held | gamepadButtons(gamepad, this.swapped, this.sticks), 0);
  }

  /** Where the left stick is, and the right one. */
  get left() {
    return furthest(...this.#all.map(({ axes }) => stickAt(axes[0], axes[1])));
  }

  get right() {
    return furthest(...this.#all.map(({ axes }) => stickAt(axes[2], axes[3])));
  }

  /** Whether one of them holds both buttons that leave a game. */
  get leaving() {
    const both = this.sticks ? LEAVE_WITH_STICKS : LEAVE;
    return this.#all.some(({ buttons }) => both.every((index) => buttons[index]?.pressed));
  }
}

/** Turns what gamepads hold into commands for the page. Call `tick` often, with the time in milliseconds. */
export class Commands {
  #gamepads;
  #held = 0;
  /** When the buttons that leave a game went down together, or `Infinity` once that has counted. */
  #since;

  constructor(gamepads) {
    this.#gamepads = gamepads;
  }

  /**
   * What was asked for since the last call: whether any button went `down`, `move` as -1 or 1 to go
   * up or down a list, `choose`, and `leave`.
   */
  tick(now) {
    const { held, leaving } = this.#gamepads;
    const pressed = held & ~this.#held;
    this.#held = held;
    this.#since = leaving ? (this.#since ?? now) : undefined;
    const leave = now - this.#since >= LEAVE_TIME;
    if (leave) this.#since = Infinity;
    return {
      down: pressed !== 0,
      move: pressed & (down | right) ? 1 : pressed & (up | left) ? -1 : 0,
      // B counts too, because it may be the one labeled A until the player swaps them.
      choose: (pressed & (a | b | start)) !== 0,
      leave,
    };
  }
}
