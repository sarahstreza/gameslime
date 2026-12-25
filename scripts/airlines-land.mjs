// What Slime Airlines knows about land. Used by fetch-world.mjs and make-world.mjs.

/**
 * The kinds of land, by number, with their color in the pictures of `games/2/airlines/world`. The game's
 * own table, in `games/2/airlines/kinds.asm`, says what each looks like and what stands on it.
 */
export const KINDS = {
  water: [40, 80, 160],
  snow: [255, 255, 255],
  rock: [130, 120, 110],
  desert: [230, 200, 130],
  grass: [160, 200, 90],
  savanna: [200, 190, 80],
  farmland: [220, 220, 60],
  broadleaf: [60, 160, 60],
  conifer: [20, 100, 60],
  rainforest: [0, 130, 0],
  swamp: [80, 130, 130],
  tundra: [170, 180, 160],
  suburb: [230, 150, 150],
  city: [200, 80, 80],
  downtown: [120, 20, 60],
  airfield: [150, 150, 160],
};
export const NAMES = Object.keys(KINDS);

/** The smallest cells: 65,536 around the world, which is 611 m from north to south. */
export const CELLS = 65_536;
/** Cells along each side of a tile. */
export const TILE = 64;
/** Meters around the world. */
export const AROUND = 40_030_000;
export const METERS = AROUND / CELLS;

/** Where a corner of a region's grid is, in degrees. Row 0 of a picture is the north edge. */
export const longitude = (region, x) => ((region.column * TILE + x) * 2 ** region.level * 360) / CELLS;
export const latitude = (region, y) => (((region.row + region.down) * TILE - y) * 2 ** region.level * 360) / CELLS;
export const width = (region) => region.across * TILE + 1;
export const height = (region) => region.down * TILE + 1;
