// The cartridges that a person can put in the computer's reader.

const MAGIC = "SLIM";
const MAGIC_AT = 0x08;
const [TITLE_AT, TITLE_SIZE] = [0x20, 0x20];

/** Throws if the bytes of a file are not a cartridge. The computer itself says if one is damaged. */
export const checkCartridge = (bytes) => {
  const magic = new TextDecoder("latin1").decode(bytes.subarray(MAGIC_AT, MAGIC_AT + MAGIC.length));
  if (magic !== MAGIC || bytes.length < TITLE_AT + TITLE_SIZE) throw new Error("this file is not a cartridge");
};

/** The title in a cartridge's header. */
export const cartridgeTitle = (bytes) => new TextDecoder().decode(bytes.subarray(TITLE_AT, TITLE_AT + TITLE_SIZE)).replace(/\0.*$/s, "");

/** What a cartridge is made for, by the folder that it is in. */
const MACHINES = { "": "Game Slime", 2: "Game Slime 2", station: "Slime Station 1" };

/** Fill `list` with a button for each of `games` that has a cartridge. `choose` hears which one is wanted. */
export const showCartridges = (list, games, choose) => {
  list.replaceChildren(...games.filter(({ cartridge }) => cartridge).map((game) => {
    const button = document.createElement("button");
    const machine = document.createElement("small");
    machine.textContent = MACHINES[game.cartridge.match(/^(?:(.*)\/)?/)[1] ?? ""];
    button.append(game.title, " ", machine);
    button.addEventListener("click", () => choose(game));
    return button;
  }));
};
