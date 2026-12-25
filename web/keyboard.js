// The keyboard of a computer: real keys, and the ones that a tablet shows on its screen.

/** The first keys have numbers in this order, from 4 on, as USB keyboards count them. */
const IN_ORDER = [
  ..."ABCDEFGHIJKLMNOPQRSTUVWXYZ".split("").map((letter) => `Key${letter}`), ..."1234567890".split("").map((digit) => `Digit${digit}`),
  "Enter", "Escape", "Backspace", "Tab", "Space", "Minus", "Equal", "BracketLeft", "BracketRight", "Backslash", undefined,
  "Semicolon", "Quote", "Backquote", "Comma", "Period", "Slash", "CapsLock",
  "F1", "F2", "F3", "F4", "F5", "F6", "F7", "F8", "F9", "F10", "F11", "F12",
  "PrintScreen", "ScrollLock", "Pause", "Insert", "Home", "PageUp", "Delete", "End", "PageDown",
  "ArrowRight", "ArrowLeft", "ArrowDown", "ArrowUp",
  "NumLock", "NumpadDivide", "NumpadMultiply", "NumpadSubtract", "NumpadAdd", "NumpadEnter",
  "Numpad1", "Numpad2", "Numpad3", "Numpad4", "Numpad5", "Numpad6", "Numpad7", "Numpad8", "Numpad9", "Numpad0", "NumpadDecimal",
  "IntlBackslash", "ContextMenu",
];
const MODIFIER_KEYS = ["ControlLeft", "ShiftLeft", "AltLeft", "MetaLeft", "ControlRight", "ShiftRight", "AltRight", "MetaRight"];

/** The number of each key, by the name that browsers have for its place. */
export const KEY_NUMBERS = new Map([
  ...IN_ORDER.map((code, index) => [code, index + 4]).filter(([code]) => code), ...MODIFIER_KEYS.map((code, index) => [code, index + 224]),
]);

/** What `Console.addKey` takes as an action. */
export const ACTIONS = { press: 0, repeat: 1, release: 2 };

const BACKSPACE = 8;
/** The characters of keys that a browser gives a name in place of a character. */
const NAMED = { Enter: 10, Escape: 27, Backspace: BACKSPACE, Tab: 9, Delete: 127 };

const modifiersOf = ({ shiftKey, ctrlKey, altKey, metaKey }) => shiftKey * 1 + ctrlKey * 2 + altKey * 4 + metaKey * 8;

/**
 * What a browser's `keydown` or `keyup` means to the machine. It is `undefined` if the browser does
 * not know yet what is typed, as with accents that wait for their letter and with some keyboards on
 * the screen. Then the text field will say it.
 */
export function keyEvent(event) {
  const key = KEY_NUMBERS.get(event.code) ?? 0;
  const modifiers = modifiersOf(event);
  if (event.type === "keyup") return key ? { key, action: ACTIONS.release, character: 0, modifiers } : undefined;
  if (event.isComposing || ["Dead", "Process", "Unidentified"].includes(event.key)) return undefined;
  const [first, ...more] = event.key;
  const character = NAMED[event.key] ?? (more.length === 0 ? first.codePointAt(0) : 0);
  if (!key && !character) return undefined;
  return { key, action: event.repeat ? ACTIONS.repeat : ACTIONS.press, character: character > 0xffff ? 0 : character, modifiers };
}

/** The characters that turn one text into another, if they are typed at its end. 8 removes one. */
export function typedBetween(before, after) {
  const [old, now] = [[...before], [...after]];
  let same = 0;
  while (same < old.length && old[same] === now[same]) same++;
  return [...old.slice(same).map(() => BACKSPACE), ...now.slice(same).map((character) => character.codePointAt(0))]
    .filter((character) => character <= 0xffff);
}

/** What the text field holds when nothing is typed, so that there is something to remove. */
const RESTING = "    ";
/** Milliseconds until a key of the page that is held repeats, and between repeats. */
const REPEAT_AFTER = 400;
const REPEAT_EVERY = 50;
/** The browser keeps these, because people expect them to work on any page. */
const BROWSER_KEYS = ["F5", "F11", "F12"];

/**
 * Follows the keyboard until `signal` aborts. `field` is a text field that nobody sees: while it has
 * the focus, a tablet can show its keyboard, and what that types arrives there. `buttons` holds the
 * page's own buttons for keys that such a keyboard lacks, each with a browser's name for its key.
 */
export class Keyboard {
  #events = [];
  #field;
  #signal;
  /** Keys that are down, by their numbers. */
  #held = new Set();
  /** What the field held when it was last looked at. */
  #text = RESTING;

  constructor(field, buttons, signal) {
    this.#field = field;
    this.#signal = signal;
    const listen = (target, name, listener) => target.addEventListener(name, listener, { signal });
    listen(window, "keydown", (event) => this.#down(event));
    listen(window, "keyup", (event) => {
      this.#add(keyEvent(event));
      // While Command is down, a Mac does not say when other keys are let go.
      if (event.key === "Meta") this.#release((key) => key < 224);
    });
    listen(field, "input", (event) => {
      for (const character of typedBetween(this.#text, field.value)) this.#type(character);
      this.#text = field.value;
      if (!event.isComposing) this.#rest();
    });
    listen(field, "compositionend", () => this.#rest());
    // Nothing says when a key is let go while the page is in the background.
    listen(window, "blur", () => this.#release(() => true));
    for (const button of buttons.querySelectorAll("[data-key]")) this.#follow(button, listen);
    // Elsewhere on the page a tap lets the keyboard on the screen appear.
    listen(buttons, "click", (event) => event.stopPropagation());
    listen(buttons, "contextmenu", (event) => event.preventDefault());
    this.#rest();
    this.focus();
    // The keyboard on the screen goes away.
    signal.addEventListener("abort", () => field.blur(), { once: true });
  }

  /** Let the keyboard on the screen appear, if this is during a tap. */
  focus() {
    this.#field.focus({ preventScroll: true });
  }

  /** What has happened since the last call, in order, for `Console.addKey`. */
  take() {
    return this.#events.splice(0);
  }

  /** Make a button of the page a key. */
  #follow(button, listen) {
    const name = button.dataset.key;
    const key = KEY_NUMBERS.get(name);
    let timer;
    const press = (action, wait) => {
      this.#add({ key, action, character: NAMED[name] ?? 0, modifiers: 0 });
      timer = setTimeout(() => press(ACTIONS.repeat, REPEAT_EVERY), wait);
    };
    const release = () => {
      clearTimeout(timer);
      button.classList.remove("held");
      this.#add({ key, action: ACTIONS.release, character: 0, modifiers: 0 });
    };
    listen(button, "pointerdown", (event) => {
      clearTimeout(timer);
      button.setPointerCapture(event.pointerId);
      button.classList.add("held");
      press(ACTIONS.press, REPEAT_AFTER);
    });
    for (const end of ["pointerup", "pointercancel"]) listen(button, end, release);
    // The focus stays where it is, or the keyboard on the screen would go away.
    listen(button, "mousedown", (event) => event.preventDefault());
    listen(window, "blur", release);
    this.#signal.addEventListener("abort", release, { once: true });
  }

  #down(event) {
    if (event.target.closest?.("dialog")) return;
    // Command with a key is a shortcut of the browser or the system.
    if (BROWSER_KEYS.includes(event.code) || (event.metaKey && event.key !== "Meta")) return;
    const known = keyEvent(event);
    if (!known) return;
    event.preventDefault();
    this.#add(known);
  }

  #add(event) {
    if (!event) return;
    const { key, action } = event;
    if (action === ACTIONS.release) {
      if (!this.#held.delete(key)) return;
    } else if (key) this.#held.add(key);
    this.#events.push(event);
  }

  #type(character) {
    this.#add({ key: 0, action: ACTIONS.press, character, modifiers: 0 });
  }

  #release(which) {
    for (const key of [...this.#held].filter(which)) this.#add({ key, action: ACTIONS.release, character: 0, modifiers: 0 });
  }

  #rest() {
    this.#text = RESTING;
    this.#field.value = RESTING;
    this.#field.setSelectionRange(RESTING.length, RESTING.length);
  }
}
