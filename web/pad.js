// The standard pad: touch, keyboard and gamepads, all as one.

/** The bit of each button in PORT1_HELD. */
export const BUTTONS = {
  up: 1, down: 2, left: 4, right: 8, a: 16, b: 32, x: 64, y: 128,
  l: 256, r: 512, start: 1024, select: 2048, l2: 4096, r2: 8192,
};
const { up, down, left, right, a, b, x, y, l, r, start, select, l2, r2 } = BUTTONS;

/**
 * The buttons for a touch on a cross-shaped control. `dx` and `dy` run from -1 to 1 across it.
 * Each arm covers a bit more than a quarter turn, so between two arms a touch holds both.
 */
export function crossButtons(dx, dy) {
  if (Math.hypot(dx, dy) < 0.2) return 0;
  const [across, along] = [Math.abs(dx), Math.abs(dy)];
  const OVERLAP = 0.5; // the smaller direction counts from half of the larger one
  let held = 0;
  if (across >= along * OVERLAP) held |= dx < 0 ? left : right;
  if (along >= across * OVERLAP) held |= dy < 0 ? up : down;
  return held;
}

/** How much of the way to the edge of the drawn stick a finger must go to push it fully. */
const REACH = 0.7;

const DIAMOND = [[x, 0, -1], [y, -1, 0], [a, 1, 0], [b, 0, 1]];

/** The button for a touch on the A, B, X, Y diamond: the nearest one, or two between neighbors. */
export function diamondButtons(dx, dy) {
  const near = DIAMOND.map(([bit, bx, by]) => [bit, Math.hypot(dx - bx * 0.62, dy - by * 0.62)]).sort((p, q) => p[1] - q[1]);
  const [[first, distance], [second, next]] = near;
  return next - distance < 0.12 && Math.hypot(dx, dy) > 0.3 ? first | second : first;
}

const KEYS = {
  ArrowUp: up, ArrowDown: down, ArrowLeft: left, ArrowRight: right,
  Digit1: l2, Digit2: r2, KeyX: a, KeyZ: b, KeyS: x, KeyA: y, KeyQ: l, KeyW: r, Enter: start, ShiftRight: select, ShiftLeft: select,
};

// Button numbers in the browsers' standard gamepad layout, which goes by position.
const GAMEPAD = [b, a, y, x, l, r, l2, r2, select, start, 0, 0, up, down, left, right];
/** How far a stick must go to count as an arm of the cross. */
const STICK = 0.5;
/** A stick this near its center is at rest, since few come back to it exactly. */
const REST = 0.15;

/** Where a stick is, given how far it is pushed: 0 at rest, and up to 1 in any direction. */
export function stickAt(dx = 0, dy = 0) {
  const pushed = Math.hypot(dx, dy);
  if (pushed <= REST) return [0, 0];
  const scale = Math.min(1, (pushed - REST) / (1 - REST)) / pushed;
  return [dx * scale, dy * scale];
}

/** The one of several sticks that is pushed furthest. */
export const furthest = (...sticks) => sticks.reduce((most, stick) => (Math.hypot(...stick) > Math.hypot(...most) ? stick : most), [0, 0]);

/** Trade A with B and X with Y, which are neighbors in `BUTTONS`. */
const swap = (held) => (held & ~(a | b | x | y)) | ((held & (a | x)) << 1) | ((held & (b | y)) >> 1);

/**
 * The buttons held on one of the browser's gamepads. Some gamepads are labeled the other way round
 * from what the browser takes them for, so `swapped` trades A with B and X with Y. For a game that
 * does not use `sticks`, the left one is the cross.
 */
export function gamepadButtons(gamepad, swapped = false, sticks = false) {
  let held = 0;
  gamepad.buttons.forEach((button, index) => {
    if (button.pressed) held |= GAMEPAD[index] ?? 0;
  });
  if (!sticks) {
    held &= ~(l2 | r2);
    const [stickX = 0, stickY = 0] = gamepad.axes;
    if (stickX < -STICK) held |= left;
    if (stickX > STICK) held |= right;
    if (stickY < -STICK) held |= up;
    if (stickY > STICK) held |= down;
  }
  return swapped ? swap(held) : held;
}

/**
 * Follows the pad drawn in `element`, whose controls have `data-control` attributes, until
 * `signal` aborts, along with `gamepads` and, unless `keys` is false, the keyboard. Until then it
 * takes the keys it uses, so the page cannot scroll with them.
 */
export class Pad {
  /** What each finger does: `held` buttons, or the place of the `stick`. */
  #touches = new Map();
  #keys = new Map();
  #controls;
  #gamepads;
  /** Buttons gamepads have held since before this began, such as the one that chose the game. */
  #stale;

  constructor(element, gamepads, signal, { keys = true } = {}) {
    this.#gamepads = gamepads;
    this.#stale = gamepads.held;
    const listen = (target, name, listener) => target.addEventListener(name, listener, { signal });
    this.#controls = [...element.querySelectorAll("[data-control]")];
    const move = (event) => {
      event.preventDefault();
      this.#touches.set(event.pointerId, this.#touchAt(event.clientX, event.clientY, this.#touches.get(event.pointerId)?.stick));
      this.#show();
    };
    const end = (event) => {
      this.#touches.delete(event.pointerId);
      this.#show();
    };
    listen(element, "pointerdown", (event) => {
      // Keep following the finger wherever it goes, so it can slide between buttons.
      element.setPointerCapture(event.pointerId);
      move(event);
    });
    listen(element, "pointermove", (event) => {
      if (this.#touches.has(event.pointerId)) move(event);
    });
    for (const name of ["pointerup", "pointercancel", "lostpointercapture"]) listen(element, name, end);
    listen(element, "contextmenu", (event) => event.preventDefault());
    listen(window, "keydown", (event) => {
      if (!keys || !(event.code in KEYS) || event.ctrlKey || event.metaKey || event.altKey) return;
      event.preventDefault();
      this.#keys.set(event.code, KEYS[event.code]);
      this.#show();
    });
    listen(window, "keyup", (event) => {
      this.#keys.delete(event.code);
      this.#show();
    });
    const release = () => {
      this.#keys.clear();
      this.#touches.clear();
      this.#show();
    };
    // Nothing says when a key or finger lifts while the page is in the background.
    listen(window, "blur", release);
    signal.addEventListener("abort", release);
  }

  /** What is done now: every button `held`, as a sum of `BUTTONS`, and the `left` and `right` sticks. */
  get state() {
    const { held, left, right } = this.#gamepads;
    this.#stale &= held;
    return { held: this.#touchedOrTyped() | (held & ~this.#stale), left: furthest(this.#stick, left), right };
  }

  #touchedOrTyped() {
    const touched = [...this.#touches.values()].map(({ held = 0 }) => held);
    return [...touched, ...this.#keys.values()].reduce((held, buttons) => held | buttons, 0);
  }

  /** Where the drawn stick is. */
  get #stick() {
    return furthest(...[...this.#touches.values()].flatMap(({ stick }) => (stick ? [stick] : [])));
  }

  /**
   * What a finger at a point does. The nearest control decides, so a near miss still counts. A
   * finger that began on the stick stays with it, so that it can go past the edge.
   */
  #touchAt(clientX, clientY, onStick) {
    let [best, nearest] = [{}, 28]; // farther than this many pixels from every control is a miss
    for (const control of this.#controls) {
      const box = control.getBoundingClientRect();
      if (box.width === 0) continue; // this game does not have it
      if (onStick && control.dataset.control !== "stick") continue;
      const outside = Math.hypot(
        Math.max(box.left - clientX, 0, clientX - box.right),
        Math.max(box.top - clientY, 0, clientY - box.bottom),
      );
      if (outside >= nearest && !onStick) continue;
      nearest = outside;
      const dx = ((clientX - box.left) / box.width) * 2 - 1;
      const dy = ((clientY - box.top) / box.height) * 2 - 1;
      const name = control.dataset.control;
      if (name === "stick") best = { stick: stickAt(dx / REACH, dy / REACH) };
      else best = { held: name === "cross" ? crossButtons(dx, dy) : name === "diamond" ? diamondButtons(dx, dy) : BUTTONS[name] };
    }
    return best;
  }

  /** Light up what is held, and move the stick. */
  #show() {
    const held = this.#touchedOrTyped();
    const [x, y] = this.#stick;
    for (const control of this.#controls) {
      if (control.dataset.control === "stick") {
        const knob = control.firstElementChild;
        knob.style.transform = `translate(${x * 50}%, ${y * 50}%)`;
        knob.classList.toggle("held", x !== 0 || y !== 0);
      }
      for (const part of [control, ...control.querySelectorAll("[data-button]")]) {
        const bit = BUTTONS[part.dataset.button ?? part.dataset.control];
        if (bit) part.classList.toggle("held", (held & bit) !== 0);
      }
    }
  }
}
