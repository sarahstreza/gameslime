# The world of Slime Airlines

These files are the land and the airports. After any change, run

```sh
node scripts/make-world.mjs
```

which writes what the game reads into `../art`. If something in the files cannot work, it says what.

## To change the land

| To change | Edit |
|---|---|
| What is at one place | `edits.json`, under `land`: a place, how many kilometers around it, and a `kind`, or `feet` for its height, or both |
| A larger piece | `seattle-land.png`, with any program that paints without smoothing. Each kind of land has its color |
| What a kind of land looks like and what grows there | [`../kinds.asm`](../kinds.asm), and `land_` pictures in [`scripts/draw-airlines.mjs`](../../../../scripts/draw-airlines.mjs) |
| Which part of the world is there | `regions.json`, and then `node scripts/fetch-world.mjs`, which gets new pictures from the Internet |

`fetch-world.mjs` overwrites the pictures and `airports.json`, so what should last belongs in `edits.json`.

A pixel is a corner between cells. In the pictures of `seattle` a cell is 611 m from north to south, and in those of `northwest` 4.9 km. North is up. Heights are in feet: red × 256 + green, and what is below the sea counts down from 65,536.

| Kind | Red, green, blue | Kind | Red, green, blue |
|---|---|---|---|
| `water` | 40, 80, 160 | `conifer` | 20, 100, 60 |
| `snow` | 255, 255, 255 | `rainforest` | 0, 130, 0 |
| `rock` | 130, 120, 110 | `swamp` | 80, 130, 130 |
| `desert` | 230, 200, 130 | `tundra` | 170, 180, 160 |
| `grass` | 160, 200, 90 | `suburb` | 230, 150, 150 |
| `savanna` | 200, 190, 80 | `city` | 200, 80, 80 |
| `farmland` | 220, 220, 60 | `downtown` | 120, 20, 60 |
| `broadleaf` | 60, 160, 60 | `airfield` | 150, 150, 160 |

The script makes the ground flat around each runway, and puts `airfield` there by itself.

## To change airports and landmarks

- `airports.json` has the runways, with the latitude and longitude of both ends.
- `edits.json` has the `things` that stand somewhere, such as a skyline. `THINGS` in [`scripts/make-world.mjs`](../../../../scripts/make-world.mjs) lists what there is. `heading` is in degrees, and `scale` makes it larger to the right, up and ahead.
- `airports` in the same file says on which side of its longest runway the buildings of an airport stand, seen from its first end. Without that, the script finds a side with room.

## Where it is from

- **Heights**: [Terrain Tiles](https://registry.opendata.aws/terrain-tiles/), from Mapzen's data. For this region it is made of 3DEP and SRTM data, courtesy of the U.S. Geological Survey, and ETOPO1 data from NOAA, among others.
- **Kinds of land**: © ESA WorldCover project 2021 / Contains modified Copernicus Sentinel data (2021) processed by ESA WorldCover consortium. The license is [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/). It was changed: each cell has the kind that covers most of it.
- **Airports**: [OurAirports](https://ourairports.com/data/), public domain.

The game shows the credit for the land in its menu. **It is not for real navigation.**
