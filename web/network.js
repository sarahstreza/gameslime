// Connects the computers in the windows of this browser with each other, without a server.
//
// Each of the 4 places on the network is a lock of the browser. So no two windows can have the same one, and
// a window that closes or crashes gives its place back. Messages go through a channel that all windows hear.

const NAME = "gameslime.network";
const PLACES = 4;
/** Whom a message is for, if it is for all others. */
const TO_ALL = 0xffff;
/** The most bytes in a message. */
const MOST_BYTES = 256;
/** Milliseconds between two looks at who is there. */
const LOOK = 500;
/** So many messages wait only if the program does not listen. The computer leaves the network then. */
const MOST_WAITING = 1024;

const nameOf = (place) => `${NAME}.${place}`;
const isMessage = (message) => {
  const { from, to, bytes } = message ?? {};
  return Number.isInteger(from) && from >= 0 && from < PLACES && Number.isInteger(to) &&
    bytes instanceof Uint8Array && bytes.length > 0 && bytes.length <= MOST_BYTES;
};

/** The last place of this page. A computer that starts again waits until it is free, to get the same one. */
let last = Promise.resolve();

export class Network {
  #game;
  #locks;
  #channel;
  #isShown;
  /** Which place this computer has, or `undefined`. */
  #place;
  #letGo;
  /** Resolves when the lock of that place is free again. */
  #freed;
  /** The look at who is there that is under way. */
  #looking;
  #timer;
  #isClosed = false;
  /** Whether so many messages waited that this computer does not come back. */
  #isDeaf = false;

  /** Connect a computer, or return `undefined` if this browser cannot. */
  static open(game) {
    if (!navigator.locks || !globalThis.BroadcastChannel) return undefined;
    return new Network(game, navigator.locks, new BroadcastChannel(NAME), () => !document.hidden);
  }

  /** `isShown` says whether the computer runs. In a hidden window it stands still, so it is not there. */
  constructor(game, locks, channel, isShown) {
    [this.#game, this.#locks, this.#channel, this.#isShown] = [game, locks, channel, isShown];
    channel.onmessage = ({ data }) => this.#receive(data);
    this.#timer = setInterval(() => this.look(), LOOK);
    this.look();
  }

  /** Take or leave a place, and find out who has the others. */
  look() {
    this.#looking ??= this.#look()
      .catch((error) => console.warn("Could not look at the network:", error))
      .finally(() => (this.#looking = undefined));
    return this.#looking;
  }

  async #look() {
    await last;
    if (this.#wants && this.#place === undefined) {
      for (let place = 0; place < PLACES && !(await this.#take(place)); place++);
    }
    const { held } = await this.#locks.query();
    if (!this.#wants) this.#leave();
    if (this.#place === undefined) return this.#game.join(0, 0);
    let present = 1 << this.#place;
    for (let place = 0; place < PLACES; place++) {
      if (held.some(({ name }) => name === nameOf(place))) present |= 1 << place;
    }
    this.#game.join(this.#place, present);
  }

  /** Whether this computer should be on the network now. It is not while an older console runs in it. */
  get #wants() {
    return !this.#isClosed && !this.#isDeaf && this.#isShown() && this.#game.hasNetwork;
  }

  /** Resolves to whether the place was free, and is this computer's now. */
  #take(place) {
    return new Promise((resolve, reject) => {
      const lock = this.#locks.request(nameOf(place), { ifAvailable: true }, (lock) => {
        resolve(lock !== null);
        if (!lock) return undefined;
        this.#place = place;
        return new Promise((letGo) => (this.#letGo = letGo));
      });
      lock.catch(reject);
      this.#freed = lock;
    });
  }

  #leave() {
    if (this.#place === undefined) return;
    this.#place = undefined;
    this.#letGo();
    last = this.#freed.catch(() => {});
  }

  #receive(message) {
    // Another window can hold another build of this page.
    if (this.#place === undefined || !isMessage(message)) return;
    const { from, to, bytes } = message;
    if (from === this.#place || (to !== this.#place && to !== TO_ALL)) return;
    if (this.#game.waitingMessages >= MOST_WAITING) this.#isDeaf = true;
    else this.#game.addMessage(from, bytes);
  }

  /** Send what the computer has for others. Call it after each frame. */
  send() {
    for (const { to, bytes } of this.#game.takeMessages()) {
      if (this.#place !== undefined) this.#channel.postMessage({ from: this.#place, to, bytes });
    }
  }

  close() {
    this.#isClosed = true;
    clearInterval(this.#timer);
    this.#channel.close();
    this.#leave();
  }
}
