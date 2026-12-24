; The art of wing.asm. `node scripts/draw-wing.mjs` writes this file; do not edit it.

; ---- Models
        .asset ship_mesh, mesh, file="art/ship.obj"
        .asset berry_ship_mesh, mesh, file="art/berry_ship.obj"
        .asset sky_ship_mesh, mesh, file="art/sky_ship.obj"
        .asset ship_glass_mesh, mesh, file="art/ship_glass.obj"
        .asset ship_shadow_mesh, mesh, file="art/ship_shadow.obj"
        .asset flame_mesh, mesh, file="art/flame.obj"
        .asset twist_mesh, mesh, file="art/twist.obj"
        .asset cracker_mesh, mesh, file="art/cracker.obj"
        .asset chip_mesh, mesh, file="art/chip.obj"
        .asset shaker_mesh, mesh, file="art/shaker.obj"
        .asset crystal_mesh, mesh, file="art/crystal.obj"
        .asset pillar_mesh, mesh, file="art/pillar.obj"
        .asset arch_mesh, mesh, file="art/arch.obj"
        .asset refinery_mesh, mesh, file="art/refinery.obj"
        .asset ring_mesh, mesh, file="art/ring.obj"
        .asset crate_mesh, mesh, file="art/crate.obj"
        .asset bolts_mesh, mesh, file="art/bolts.obj"
        .asset missile_mesh, mesh, file="art/missile.obj"
        .asset grain_mesh, mesh, file="art/grain.obj"
        .asset shard_mesh, mesh, file="art/shard.obj"
        .asset mill_body_mesh, mesh, file="art/mill_body.obj"
        .asset mill_crank_mesh, mesh, file="art/mill_crank.obj"
        .asset mill_pod_mesh, mesh, file="art/mill_pod.obj"
        .asset mill_core_mesh, mesh, file="art/mill_core.obj"
        .asset mountains_mesh, mesh, file="art/mountains.obj"
        .asset sky_mesh, mesh, file="art/sky.obj"
        .asset ground_mesh, mesh, file="art/ground.obj"
        .asset glow_hot_mesh, mesh, file="art/glow_hot.obj"
        .asset glow_warm_mesh, mesh, file="art/glow_warm.obj"
        .asset glow_dim_mesh, mesh, file="art/glow_dim.obj"
        .asset glow_goo_mesh, mesh, file="art/glow_goo.obj"
        .asset glow_salt_mesh, mesh, file="art/glow_salt.obj"
        .asset sun_mesh, mesh, file="art/sun.obj"

; ---- Textures, and pictures for the screen
        .asset ground_art, direct, file="art/ground_art.png", levels=8
        .asset glow_art, direct, file="art/glow_art.png"
        .asset flats_sky, direct, file="art/flats_sky.png"
        .asset flats_around, direct, file="art/flats_around.png"
        .asset mama_face_0, direct, file="art/mama_face_0.png"
        .asset mama_face_1, direct, file="art/mama_face_1.png"
        .asset pip_face_0, direct, file="art/pip_face_0.png"
        .asset pip_face_1, direct, file="art/pip_face_1.png"
        .asset dollop_face_0, direct, file="art/dollop_face_0.png"
        .asset dollop_face_1, direct, file="art/dollop_face_1.png"
        .asset grinder_face_0, direct, file="art/grinder_face_0.png"
        .asset grinder_face_1, direct, file="art/grinder_face_1.png"
        .asset shield_strip, direct, file="art/shield_strip.png"
        .asset hull_strip, direct, file="art/hull_strip.png"
        .asset low_strip, direct, file="art/low_strip.png"
        .asset boost_strip, direct, file="art/boost_strip.png"
        .asset frame_strip, direct, file="art/frame_strip.png"
        .asset near_sight, direct, file="art/near_sight.png"
        .asset far_sight, direct, file="art/far_sight.png"
        .asset lock_sight, direct, file="art/lock_sight.png"
        .asset shield_sign, direct, file="art/shield_sign.png"
        .asset hull_sign, direct, file="art/hull_sign.png"
        .asset boost_sign, direct, file="art/boost_sign.png"
        .asset missile_sign, direct, file="art/missile_sign.png"
        .asset sun_art, direct, file="art/sun_art.png"
        .asset night_dot, direct, file="art/night_dot.png"
        .asset cockpit_art, direct, file="art/cockpit_art.png"
        .asset red_dot, direct, file="art/red_dot.png"
        .asset logo_art, direct, file="art/logo_art.png"

; ---- Paints, as the models name them

PAINT_WHITE = 0
PAINT_STEEL = 1
PAINT_DARK = 2
PAINT_BLACK = 3
PAINT_LID = 4
PAINT_NOSE = 5
PAINT_GOLD = 6
PAINT_RIM = 7
PAINT_GOO = 8
PAINT_BERRY = 9
PAINT_BERRY_LIGHT = 10
PAINT_BLUE = 11
PAINT_BLUE_LIGHT = 12
PAINT_CRUST = 13
PAINT_CRUST_DARK = 14
PAINT_SALT = 15
PAINT_SALT_SHADE = 16
PAINT_CRACKER = 17
PAINT_CRACKER_DARK = 18
PAINT_CHIP = 19
PAINT_CHIP_DARK = 20
PAINT_ROCK = 21
PAINT_ROCK_DARK = 22
PAINT_PEAK = 23
PAINT_PEAK_DARK = 24
PAINT_SNOW = 25
PAINT_BOLT = 26
PAINT_BOLT_CORE = 27
PAINT_GRAIN = 28
PAINT_GRAIN_CORE = 29
PAINT_FLAME = 30
PAINT_FLAME_CORE = 31
PAINT_LAMP = 32
PAINT_COIN = 33
PAINT_COIN_DARK = 34
PAINT_GLASS = 35
PAINT_SHADOW = 36
PAINT_GLOW_HOT = 37
PAINT_GLOW_WARM = 38
PAINT_GLOW_DIM = 39
PAINT_GLOW_GOO = 40
PAINT_GLOW_SALT = 41
PAINT_CHROME = 42
PAINT_GROUND = 43
PAINT_SKY = 44
PAINT_SUN = 45
PAINTS = 46

paints:
        .word MATERIAL_FLAT, 0, 0, 0, 0, 0, 0, 0, rgb(236, 236, 246), 0
        .word MATERIAL_FLAT, 0, 0, 0, 0, 0, 0, 0, rgb(144, 148, 176), 0
        .word MATERIAL_FLAT, 0, 0, 0, 0, 0, 0, 0, rgb(58, 51, 80), 0
        .word MATERIAL_FLAT, 0, 0, 0, 0, 0, 0, 0, rgb(20, 16, 30), 0
        .word MATERIAL_FLAT, 0, 0, 0, 0, 0, 0, 0, rgb(224, 72, 62), 0
        .word MATERIAL_FLAT, 0, 0, 0, 0, 0, 0, 0, rgb(240, 136, 76), 0
        .word MATERIAL_FLAT, 0, 0, 0, 0, 0, 0, 0, rgb(255, 192, 96), 0
        .word MATERIAL_FLAT, 0, 0, 0, 0, 0, 0, 0, rgb(255, 232, 168), 0
        .word MATERIAL_FLAT, 0, 0, 0, 0, 0, 0, 0, rgb(88, 216, 80), 0
        .word MATERIAL_FLAT, 0, 0, 0, 0, 0, 0, 0, rgb(224, 96, 168), 0
        .word MATERIAL_FLAT, 0, 0, 0, 0, 0, 0, 0, rgb(255, 176, 216), 0
        .word MATERIAL_FLAT, 0, 0, 0, 0, 0, 0, 0, rgb(74, 132, 232), 0
        .word MATERIAL_FLAT, 0, 0, 0, 0, 0, 0, 0, rgb(168, 208, 255), 0
        .word MATERIAL_FLAT, 0, 0, 0, 0, 0, 0, 0, rgb(196, 122, 58), 0
        .word MATERIAL_FLAT, 0, 0, 0, 0, 0, 0, 0, rgb(138, 76, 36), 0
        .word MATERIAL_FLAT, 0, 0, 0, 0, 0, 0, 0, rgb(240, 242, 255), 0
        .word MATERIAL_FLAT, 0, 0, 0, 0, 0, 0, 0, rgb(164, 176, 224), 0
        .word MATERIAL_FLAT, 0, 0, 0, 0, 0, 0, 0, rgb(232, 184, 104), 0
        .word MATERIAL_FLAT, 0, 0, 0, 0, 0, 0, 0, rgb(168, 112, 48), 0
        .word MATERIAL_FLAT, 0, 0, 0, 0, 0, 0, 0, rgb(255, 210, 76), 0
        .word MATERIAL_FLAT, 0, 0, 0, 0, 0, 0, 0, rgb(216, 148, 40), 0
        .word MATERIAL_FLAT, 0, 0, 0, 0, 0, 0, 0, rgb(216, 168, 176), 0
        .word MATERIAL_FLAT, 0, 0, 0, 0, 0, 0, 0, rgb(168, 120, 144), 0
        .word MATERIAL_FLAT, 0, 0, 0, 0, 0, 0, 0, rgb(156, 140, 200), 0
        .word MATERIAL_FLAT, 0, 0, 0, 0, 0, 0, 0, rgb(120, 104, 168), 0
        .word MATERIAL_FLAT, 0, 0, 0, 0, 0, 0, 0, rgb(244, 232, 244), 0
        .word 0, 0, 0, 0, 0, 0, 0, 0, rgb(180, 255, 80), 256
        .word 0, 0, 0, 0, 0, 0, 0, 0, rgb(248, 255, 216), 256
        .word 0, 0, 0, 0, 0, 0, 0, 0, rgb(255, 112, 192), 256
        .word 0, 0, 0, 0, 0, 0, 0, 0, rgb(255, 240, 250), 256
        .word 0, 0, 0, 0, 0, 0, 0, 0, rgb(255, 160, 48), 256
        .word 0, 0, 0, 0, 0, 0, 0, 0, rgb(255, 244, 192), 256
        .word 0, 0, 0, 0, 0, 0, 0, 0, rgb(255, 64, 64), 256
        .word 0, 0, 0, 0, 0, 0, 0, 0, rgb(255, 216, 76), 256
        .word 0, 0, 0, 0, 0, 0, 0, 0, rgb(224, 144, 32), 256
        .word BLEND_MIX | MATERIAL_FLAT, 0, 0, 0, 0, 0, 0, 64, rgb(168, 220, 255), 120
        .word BLEND_MIX, 0, 0, 0, 0, 0, 0, 130, rgb(16, 8, 24), 0
        .word MODE_DIRECT | BLEND_ADD | MATERIAL_CLAMP | MATERIAL_SMOOTH, 0
        .long GLOW_AT
        .word width(glow_art), height(glow_art), levels(glow_art), 256, rgb(255, 240, 176), 256
        .word MODE_DIRECT | BLEND_ADD | MATERIAL_CLAMP | MATERIAL_SMOOTH, 0
        .long GLOW_AT
        .word width(glow_art), height(glow_art), levels(glow_art), 230, rgb(255, 144, 48), 256
        .word MODE_DIRECT | BLEND_ADD | MATERIAL_CLAMP | MATERIAL_SMOOTH, 0
        .long GLOW_AT
        .word width(glow_art), height(glow_art), levels(glow_art), 200, rgb(160, 48, 24), 256
        .word MODE_DIRECT | BLEND_ADD | MATERIAL_CLAMP | MATERIAL_SMOOTH, 0
        .long GLOW_AT
        .word width(glow_art), height(glow_art), levels(glow_art), 200, rgb(128, 255, 64), 256
        .word MODE_DIRECT | BLEND_ADD | MATERIAL_CLAMP | MATERIAL_SMOOTH, 0
        .long GLOW_AT
        .word width(glow_art), height(glow_art), levels(glow_art), 220, rgb(255, 128, 208), 256
        .word MODE_DIRECT | MATERIAL_SHINY | MATERIAL_CLAMP | MATERIAL_SMOOTH, 0
        .long AROUND_AT
        .word width(flats_around), height(flats_around), levels(flats_around), 0, rgb(255, 255, 255), 210
        .word MODE_DIRECT, 0
        .long GROUND_AT
        .word width(ground_art), height(ground_art), levels(ground_art), 0, rgb(255, 255, 255), 256
        .word MODE_DIRECT | MATERIAL_CLAMP | MATERIAL_SMOOTH, 0
        .long SKY_AT
        .word width(flats_sky), height(flats_sky), levels(flats_sky), 0, rgb(255, 255, 255), 256
        .word MODE_DIRECT | BLEND_ADD | MATERIAL_CLAMP | MATERIAL_SMOOTH, 0
        .long SUN_AT
        .word width(sun_art), height(sun_art), levels(sun_art), 256, rgb(255, 255, 255), 256
; The same while something is hit.
hit_paints:
        .word 0, 0, 0, 0, 0, 0, 0, 0, rgb(255, 255, 255), 256
        .word 0, 0, 0, 0, 0, 0, 0, 0, rgb(255, 255, 255), 256
        .word 0, 0, 0, 0, 0, 0, 0, 0, rgb(255, 255, 255), 256
        .word 0, 0, 0, 0, 0, 0, 0, 0, rgb(255, 255, 255), 256
        .word 0, 0, 0, 0, 0, 0, 0, 0, rgb(255, 255, 255), 256
        .word 0, 0, 0, 0, 0, 0, 0, 0, rgb(255, 255, 255), 256
        .word 0, 0, 0, 0, 0, 0, 0, 0, rgb(255, 255, 255), 256
        .word 0, 0, 0, 0, 0, 0, 0, 0, rgb(255, 255, 255), 256
        .word 0, 0, 0, 0, 0, 0, 0, 0, rgb(255, 255, 255), 256
        .word 0, 0, 0, 0, 0, 0, 0, 0, rgb(255, 255, 255), 256
        .word 0, 0, 0, 0, 0, 0, 0, 0, rgb(255, 255, 255), 256
        .word 0, 0, 0, 0, 0, 0, 0, 0, rgb(255, 255, 255), 256
        .word 0, 0, 0, 0, 0, 0, 0, 0, rgb(255, 255, 255), 256
        .word 0, 0, 0, 0, 0, 0, 0, 0, rgb(255, 255, 255), 256
        .word 0, 0, 0, 0, 0, 0, 0, 0, rgb(255, 255, 255), 256
        .word 0, 0, 0, 0, 0, 0, 0, 0, rgb(255, 255, 255), 256
        .word 0, 0, 0, 0, 0, 0, 0, 0, rgb(255, 255, 255), 256
        .word 0, 0, 0, 0, 0, 0, 0, 0, rgb(255, 255, 255), 256
        .word 0, 0, 0, 0, 0, 0, 0, 0, rgb(255, 255, 255), 256
        .word 0, 0, 0, 0, 0, 0, 0, 0, rgb(255, 255, 255), 256
        .word 0, 0, 0, 0, 0, 0, 0, 0, rgb(255, 255, 255), 256
        .word 0, 0, 0, 0, 0, 0, 0, 0, rgb(255, 255, 255), 256
        .word 0, 0, 0, 0, 0, 0, 0, 0, rgb(255, 255, 255), 256
        .word 0, 0, 0, 0, 0, 0, 0, 0, rgb(255, 255, 255), 256
        .word 0, 0, 0, 0, 0, 0, 0, 0, rgb(255, 255, 255), 256
        .word 0, 0, 0, 0, 0, 0, 0, 0, rgb(255, 255, 255), 256
        .word 0, 0, 0, 0, 0, 0, 0, 0, rgb(255, 255, 255), 256
        .word 0, 0, 0, 0, 0, 0, 0, 0, rgb(255, 255, 255), 256
        .word 0, 0, 0, 0, 0, 0, 0, 0, rgb(255, 255, 255), 256
        .word 0, 0, 0, 0, 0, 0, 0, 0, rgb(255, 255, 255), 256
        .word 0, 0, 0, 0, 0, 0, 0, 0, rgb(255, 255, 255), 256
        .word 0, 0, 0, 0, 0, 0, 0, 0, rgb(255, 255, 255), 256
        .word 0, 0, 0, 0, 0, 0, 0, 0, rgb(255, 255, 255), 256
        .word 0, 0, 0, 0, 0, 0, 0, 0, rgb(255, 255, 255), 256
        .word 0, 0, 0, 0, 0, 0, 0, 0, rgb(255, 255, 255), 256
        .word 0, 0, 0, 0, 0, 0, 0, 0, rgb(255, 255, 255), 256
        .word 0, 0, 0, 0, 0, 0, 0, 0, rgb(255, 255, 255), 256
        .word 0, 0, 0, 0, 0, 0, 0, 0, rgb(255, 255, 255), 256
        .word 0, 0, 0, 0, 0, 0, 0, 0, rgb(255, 255, 255), 256
        .word 0, 0, 0, 0, 0, 0, 0, 0, rgb(255, 255, 255), 256
        .word 0, 0, 0, 0, 0, 0, 0, 0, rgb(255, 255, 255), 256
        .word 0, 0, 0, 0, 0, 0, 0, 0, rgb(255, 255, 255), 256
        .word 0, 0, 0, 0, 0, 0, 0, 0, rgb(255, 255, 255), 256
        .word 0, 0, 0, 0, 0, 0, 0, 0, rgb(255, 255, 255), 256
        .word 0, 0, 0, 0, 0, 0, 0, 0, rgb(255, 255, 255), 256
        .word 0, 0, 0, 0, 0, 0, 0, 0, rgb(255, 255, 255), 256
