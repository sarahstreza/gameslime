// Keeps each game's save RAM in the browser, filed under the game's ID.

const key = (id) => `gameslime.save.${id}`;

/** The ID in a cartridge's header. */
export const gameId = (cartridge) => {
  const bytes = new Uint8Array(cartridge).subarray(0x18, 0x20);
  return String.fromCharCode(...bytes.filter((byte) => byte !== 0));
};

/** The save for a game, or `undefined` if there is none that can be read. `Console.start` checks its size. */
export const readSave = (id, storage) => {
  try {
    const text = storage().getItem(key(id));
    if (text === null) return undefined;
    return Uint8Array.from(atob(text), (character) => character.charCodeAt(0));
  } catch (error) {
    console.warn("Could not read the save:", error);
    return undefined;
  }
};

/** Keep a save. A browser that refuses to store it does not stop the game. */
export const writeSave = (id, save, storage) => {
  try {
    storage().setItem(key(id), btoa(String.fromCharCode(...save)));
  } catch (error) {
    console.warn("Could not keep the save:", error);
  }
};
