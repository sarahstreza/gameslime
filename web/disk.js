// Keeps the computer's disk in the browser, in pieces of 64 KB, so that a change writes only a little.

/** Bytes in a piece. The machine counts its changes in these too. */
export const PIECE = 65_536;
/** What the hard drive holds. */
export const DISK_SIZE = 40 << 20;
const MAGIC = "SLIMDISK";
const STORE = "pieces";
/** The key of what says that there is a disk, beside the numbers of its pieces. */
const READY = "ready";

/** The pieces of a disk that are not all 0, as pairs of a number and its bytes. */
export const piecesOf = (bytes) => {
  const pieces = [];
  for (let at = 0; at < bytes.length; at += PIECE) {
    const piece = bytes.subarray(at, at + PIECE);
    if (piece.some((byte) => byte !== 0)) pieces.push([at / PIECE, piece]);
  }
  return pieces;
};

/** A disk as a file, without the zeros at its end. */
export const diskFile = (bytes) => bytes.subarray(0, bytes.findLastIndex((byte) => byte !== 0) + 1);

/** Throws if the bytes of a file are not a disk that fits the computer. */
export const checkDisk = (bytes) => {
  if (new TextDecoder("latin1").decode(bytes.subarray(0, MAGIC.length)) !== MAGIC) throw new Error("this file is not a disk of Slime Station 1");
  if (bytes.length > DISK_SIZE) throw new Error(`this disk has more than the ${DISK_SIZE >> 20} MB that the computer's drive takes`);
};

const finished = (request) => new Promise((resolve, reject) => {
  request.onsuccess = () => resolve(request.result);
  request.onerror = () => reject(request.error);
});

/** The last disk of this page. Another opens only after it has let go. */
let last = Promise.resolve();

/**
 * The disk as this browser keeps it. Only one tab can have it at a time, because two computers that
 * write on one disk would ruin it.
 */
export class Disk {
  #database;
  #letGo;
  #closed = new Promise((resolve) => (this.#letGo = resolve));
  /** Resolves when everything so far is written. */
  #written = Promise.resolve();
  /** Whether the browser was asked to keep it for good. */
  #asked = false;
  /** Why nothing is kept, or `undefined`. */
  problem;
  /** What was on it when it was opened, as `piecesOf` gives it. */
  pieces = [];

  /** `deliver` gives the bytes of a new disk, for the first time. `warn` hears if it is not kept. */
  static async open(deliver, warn) {
    const disk = new Disk();
    const before = last;
    last = disk.#closed;
    try {
      await before;
      await disk.#open(deliver);
    } catch (error) {
      console.warn("Could not use the disk that this browser keeps:", error);
      disk.problem = "This browser does not keep the disk, so changes on it are lost. Save it as a file to keep them.";
      disk.pieces = piecesOf(await deliver());
    }
    if (disk.problem) warn(disk.problem);
    return disk;
  }

  async #open(deliver) {
    const free = await this.#lock();
    const request = indexedDB.open("gameslime.disk", 1);
    request.onupgradeneeded = () => request.result.createObjectStore(STORE);
    this.#database = await finished(request);
    const store = this.#database.transaction(STORE).objectStore(STORE);
    const [keys, values] = await Promise.all([finished(store.getAllKeys()), finished(store.getAll())]);
    if (keys.includes(READY)) {
      this.pieces = keys.map((key, at) => [key, values[at]]).filter(([key]) => key !== READY);
    } else {
      const bytes = await deliver();
      this.pieces = piecesOf(bytes);
      if (free) await this.#replace(this.pieces);
    }
    if (!free) this.problem = "The computer is already on in another tab, which keeps its disk. Changes made here are lost.";
  }

  /** Take the disk for this tab until `close`. Resolves to whether that worked. */
  #lock() {
    if (!navigator.locks) return true;
    return new Promise((resolve, reject) => {
      navigator.locks.request("gameslime.disk", { ifAvailable: true }, (lock) => {
        resolve(lock !== null);
        return lock ? this.#closed : undefined;
      }).catch(reject);
    });
  }

  #fail(problem, warn) {
    if (this.problem) return;
    this.problem = problem;
    warn(problem);
  }

  /** Change what is kept with one transaction, so that it happens as a whole or not at all. */
  #change(work) {
    return new Promise((resolve, reject) => {
      const transaction = this.#database.transaction(STORE, "readwrite");
      transaction.oncomplete = resolve;
      transaction.onabort = () => reject(transaction.error);
      work(transaction.objectStore(STORE));
    });
  }

  #replace(pieces) {
    return this.#change((store) => {
      store.clear();
      store.put(true, READY);
      // A copy, because a part of a larger buffer would be kept with all of it.
      for (const [number, bytes] of pieces) store.put(bytes.slice(), number);
    });
  }

  /** Keep pieces that have changed. */
  write(pieces, warn) {
    if (this.problem || pieces.length === 0) return;
    // Browsers may delete what pages keep if space is short, unless they agree not to.
    if (!this.#asked) navigator.storage?.persist?.().catch(() => {});
    this.#asked = true;
    this.#written = this.#change((store) => {
      for (const [number, bytes] of pieces) store.put(bytes, number);
    }).catch((error) => {
      console.warn("Could not keep the disk:", error);
      this.#fail("This browser has stopped keeping the disk. Save it as a file to keep what is on it.", warn);
    });
  }

  /** Put another disk in the place of this one. Throws if the browser cannot keep it. */
  async replace(bytes) {
    if (this.problem) throw new Error(this.problem);
    await this.#written;
    await this.#replace(piecesOf(bytes));
  }

  /** Let another computer have the disk, once everything is written. */
  async close() {
    await this.#written;
    this.#database?.close();
    this.#letGo();
  }
}
