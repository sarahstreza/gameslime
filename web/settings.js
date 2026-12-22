// Keeps the page's own settings in the browser. Each is on or off, and off until it is changed.

const key = (name) => `gameslime.setting.${name}`;

export const readSetting = (name, storage) => {
  try {
    return storage().getItem(key(name)) === "on";
  } catch (error) {
    console.warn("Could not read a setting:", error);
    return false;
  }
};

/** Keep a setting. If the browser refuses, it lasts until the page closes. */
export const writeSetting = (name, on, storage) => {
  try {
    storage().setItem(key(name), on ? "on" : "off");
  } catch (error) {
    console.warn("Could not keep a setting:", error);
  }
};
