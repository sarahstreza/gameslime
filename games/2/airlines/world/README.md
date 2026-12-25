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
| A larger piece | The `-land.png` of its region, or `world-land.png` for what is outside of them, with any program that paints without smoothing. Each kind of land has its color |
| Heights, or how rugged the land of the world is | The `-heights.png` next to it |
| What a kind of land looks like and what grows there | [`../kinds.asm`](../kinds.asm), and `land_` pictures in [`scripts/draw-airlines.mjs`](../../../../scripts/draw-airlines.mjs) |
| How the land between the regions is grown | `land_mixes` in [`../kinds.asm`](../kinds.asm), and [`../ground.asm`](../ground.asm) |
| Where the land is real | `regions.json`: add a line with a `name` and the codes of airports that the region is `around`, and get its pictures with `node scripts/fetch-world.mjs <name>` |
| Which airports the menu goes through | The same: those are the ones that `regions.json` names |

`fetch-world.mjs` overwrites the pictures of the regions it is called with, or `airports.json` with `airports`, or `radio.json` and `beacons.json` with `radio`, or everything without a name. So what should last belongs in `edits.json`. The picture of the whole world needs 7 GB of memory: `node --max-old-space-size=8000 scripts/fetch-world.mjs world`.

A pixel is a corner between cells, which are 611 m from north to south, and 19.5 km in the pictures of `world`. North is up. Heights are in feet: red × 256 + green. What is lower than the sea is drawn at its level. In `world-heights.png` blue is how rugged the land is, from 0 to 7 × 32. An edit in `edits.json` that is much smaller than a cell of the world is only for the regions.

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

The game makes the ground level around each runway, and puts `airfield` there by itself.

## To change airports and landmarks

- `airports.json` has the runways, with the latitude and longitude of both ends.
- `edits.json` has the `things` that stand somewhere, such as a skyline. `THINGS` in [`scripts/make-world.mjs`](../../../../scripts/make-world.mjs) lists what there is. `heading` is in degrees, and `scale` makes it larger to the right, up and ahead.
- `airports` in the same file says on which side of its longest runway the buildings of an airport stand, seen from its first end. Without that, the script finds a side with room.
- `radio.json` says who answers on the radio and on which frequency, in MHz. `country` decides how they talk. To change that, put a `radio` with the same names into `edits.json`, next to `side`. `call` there is what one calls the airport. Where the file has nothing, but there must be somebody, the script picks a frequency that is usual for that, and it picks all those of the landing beams, because the source has none.
- `beacons.json` has the radio beacons to fly by.

## Where it is from

- **Heights**: [Terrain Tiles](https://registry.opendata.aws/terrain-tiles/), from Mapzen's data. It is made of these:
  - ArcticDEM terrain data DEM(s) were created from DigitalGlobe, Inc., imagery and funded under National Science Foundation awards 1043681, 1559691, and 1542736
  - Australia terrain data © Commonwealth of Australia (Geoscience Australia) 2017
  - Austria terrain data © offene Daten Österreichs – Digitales Geländemodell (DGM) Österreich
  - Canada terrain data contains information licensed under the Open Government Licence – Canada
  - Europe terrain data produced using Copernicus data and information funded by the European Union - EU-DEM layers
  - Global ETOPO1 terrain data U.S. National Oceanic and Atmospheric Administration
  - Mexico terrain data source: INEGI, Continental relief, 2016
  - New Zealand terrain data Copyright 2011 Crown copyright (c) Land Information New Zealand and the New Zealand Government (All rights reserved)
  - Norway terrain data © Kartverket
  - United Kingdom terrain data © Environment Agency copyright and/or database right 2015. All rights reserved
  - United States 3DEP (formerly NED) and global GMTED2010 and SRTM terrain data courtesy of the U.S. Geological Survey
- **Kinds of land**: © ESA WorldCover project 2021 / Contains modified Copernicus Sentinel data (2021) processed by ESA WorldCover consortium. The license is [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/). It was changed: each cell has the kind that covers most of it, and height and latitude decide which forest or grass it is.
- **Airports, frequencies and beacons**: [OurAirports](https://ourairports.com/data/), public domain.

The game shows the credit for the land in its menu. **It is not for real navigation.**
