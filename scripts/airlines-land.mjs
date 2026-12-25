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
export const TILE = 32;
/** Meters around the world. */
export const AROUND = 40_030_000;
export const METERS = AROUND / CELLS;

/** Where a corner of a region's grid is, in degrees. Row 0 of a picture is the north edge. */
export const longitude = (region, x) => ((region.column * TILE + x) * 2 ** region.level * 360) / CELLS;
export const latitude = (region, y) => (((region.row + region.down) * TILE - y) * 2 ** region.level * 360) / CELLS;
export const width = (region) => region.across * TILE + 1;
export const height = (region) => region.down * TILE + 1;

/**
 * How rugged the land of the whole world can be, in feet: how far its hills and valleys usually are from the mean.
 * The game grows them, because its cells are too large to have any. The blue of `world-heights.png` is
 * the place in this list × 32.
 */
export const RELIEF = [0, 40, 110, 260, 550, 1000, 1700, 2600];

/**
 * The regions with their tiles. One that names airports `around` which it lies gets enough tiles to have some land on each
 * side of them.
 */
export function withTiles(regions, airports) {
  return regions.map((region) => {
    if (!region.around) return region;
    const places = region.around.map((code) => {
      const airport = airports.find((airport) => airport.code === code);
      if (!airport) throw new Error(`${region.name} is around ${code}, which is not in airports.json`);
      const [lat, lon] = airport.runways[0].from;
      return [lon, lat].map((degrees) => (degrees * CELLS) / 360 / TILE);
    });
    const [[column, across], [row, down]] = [0, 1].map((i) => {
      const [least, most] = [Math.min, Math.max].map((pick) => pick(...places.map((place) => place[i])));
      const first = Math.round((least + most) / 2 - Math.max(4, Math.ceil(most - least + 2.6)) / 2);
      return [first, Math.max(4, Math.ceil(most - least + 2.6))];
    });
    return { ...region, column, row, across, down };
  });
}
