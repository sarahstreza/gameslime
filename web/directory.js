// The list of games. scripts/make-directory.mjs writes the facts it shows.

/** The game a page's address names, as in `#breakout`, or `undefined` for the list of games. */
export const gameAt = (hash, games) => games.find(({ name }) => hash === `#${name}`);

const make = (tag, properties, ...children) => {
  const element = Object.assign(document.createElement(tag), properties);
  element.append(...children);
  return element;
};

/** Fill `list` with a link to each game. `address` gives the address of a file in this build. */
export const showGames = (list, games, address) => {
  list.replaceChildren(...games.map(({ name, title, about, controls, picture, size: [width, height] }) => {
    const buttons = controls.map(([keys, action]) => make("li", {}, make("kbd", { textContent: keys }), ` ${action}`));
    return make("li", {}, make("a", { className: "game", href: `#${name}` },
      // A larger picture is made smaller, which needs smoothing.
      make("img", { src: address(picture), alt: "", width: 128, height: (128 * height) / width, className: width > 128 ? "smooth" : "" }),
      make("div", {}, make("h2", { textContent: title }), make("p", { textContent: about })),
      ...(buttons.length > 0 ? [make("ul", { className: "controls" }, ...buttons)] : [])));
  }));
};
