; The art of wing.asm. `node scripts/draw-wing.mjs` writes this file; do not edit it.

; ---- Models
        .asset ship_mesh, mesh, file="art/ship.obj"
        .asset berry_ship_mesh, mesh, file="art/berry_ship.obj"
        .asset sky_ship_mesh, mesh, file="art/sky_ship.obj"
        .asset ship_glass_mesh, mesh, file="art/ship_glass.obj"
        .asset ship_shadow_mesh, mesh, file="art/ship_shadow.obj"
        .asset flame_mesh, mesh, file="art/flame.obj"
        .asset twist_mesh, mesh, file="art/twist.obj"
        .asset baron_mesh, mesh, file="art/baron.obj"
        .asset cracker_mesh, mesh, file="art/cracker.obj"
        .asset chip_mesh, mesh, file="art/chip.obj"
        .asset shaker_mesh, mesh, file="art/shaker.obj"
        .asset crystal_mesh, mesh, file="art/crystal.obj"
        .asset pillar_mesh, mesh, file="art/pillar.obj"
        .asset arch_mesh, mesh, file="art/arch.obj"
        .asset refinery_mesh, mesh, file="art/refinery.obj"
        .asset pump_mesh, mesh, file="art/pump.obj"
        .asset carrier_mesh, mesh, file="art/carrier.obj"
        .asset shaft_mesh, mesh, file="art/shaft.obj"
        .asset tunnel_mesh, mesh, file="art/tunnel.obj"
        .asset trench_mesh, mesh, file="art/trench.obj"
        .asset mast_mesh, mesh, file="art/mast.obj"
        .asset mouth_mesh, mesh, file="art/mouth.obj"
        .asset wall_mesh, mesh, file="art/wall.obj"
        .asset port_mesh, mesh, file="art/port.obj"
        .asset cellar_mesh, mesh, file="art/cellar.obj"
        .asset slab_mesh, mesh, file="art/slab.obj"
        .asset post_mesh, mesh, file="art/post.obj"
        .asset drain_mesh, mesh, file="art/drain.obj"
        .asset eye_mesh, mesh, file="art/eye.obj"
        .asset beam_mesh, mesh, file="art/beam.obj"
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
        .asset candy_mesh, mesh, file="art/candy.obj"
        .asset boulder_mesh, mesh, file="art/boulder.obj"
        .asset cookie_mesh, mesh, file="art/cookie.obj"
        .asset donut_mesh, mesh, file="art/donut.obj"
        .asset snow_mesh, mesh, file="art/snow.obj"
        .asset speck_mesh, mesh, file="art/speck.obj"
        .asset frigate_mesh, mesh, file="art/frigate.obj"
        .asset tanker_mesh, mesh, file="art/tanker.obj"
        .asset tower_mesh, mesh, file="art/tower.obj"
        .asset vent_mesh, mesh, file="art/vent.obj"
        .asset space_mesh, mesh, file="art/space.obj"
        .asset night_mesh, mesh, file="art/night.obj"
        .asset mountains_mesh, mesh, file="art/mountains.obj"
        .asset sky_mesh, mesh, file="art/sky.obj"
        .asset ground_mesh, mesh, file="art/ground.obj"
        .asset glow_hot_mesh, mesh, file="art/glow_hot.obj"
        .asset glow_warm_mesh, mesh, file="art/glow_warm.obj"
        .asset glow_dim_mesh, mesh, file="art/glow_dim.obj"
        .asset glow_goo_mesh, mesh, file="art/glow_goo.obj"
        .asset glow_salt_mesh, mesh, file="art/glow_salt.obj"
        .asset sun_mesh, mesh, file="art/sun.obj"
        .asset lake_land_4_mesh, mesh, file="art/lake_land_4.obj"
        .asset lake_land_5_mesh, mesh, file="art/lake_land_5.obj"
        .asset lake_land_9_mesh, mesh, file="art/lake_land_9.obj"
        .asset lake_land_10_mesh, mesh, file="art/lake_land_10.obj"
        .asset lake_land_11_mesh, mesh, file="art/lake_land_11.obj"
        .asset lake_land_12_mesh, mesh, file="art/lake_land_12.obj"
        .asset lake_land_13_mesh, mesh, file="art/lake_land_13.obj"
        .asset lake_land_14_mesh, mesh, file="art/lake_land_14.obj"
        .asset lake_land_17_mesh, mesh, file="art/lake_land_17.obj"
        .asset lake_land_18_mesh, mesh, file="art/lake_land_18.obj"
        .asset lake_land_19_mesh, mesh, file="art/lake_land_19.obj"
        .asset lake_land_20_mesh, mesh, file="art/lake_land_20.obj"
        .asset lake_land_21_mesh, mesh, file="art/lake_land_21.obj"
        .asset lake_land_22_mesh, mesh, file="art/lake_land_22.obj"
        .asset lake_land_24_mesh, mesh, file="art/lake_land_24.obj"
        .asset lake_land_25_mesh, mesh, file="art/lake_land_25.obj"
        .asset lake_land_26_mesh, mesh, file="art/lake_land_26.obj"
        .asset lake_land_28_mesh, mesh, file="art/lake_land_28.obj"
        .asset lake_land_29_mesh, mesh, file="art/lake_land_29.obj"
        .asset lake_land_30_mesh, mesh, file="art/lake_land_30.obj"
        .asset lake_land_31_mesh, mesh, file="art/lake_land_31.obj"
        .asset lake_land_32_mesh, mesh, file="art/lake_land_32.obj"
        .asset lake_land_33_mesh, mesh, file="art/lake_land_33.obj"
        .asset lake_land_34_mesh, mesh, file="art/lake_land_34.obj"
        .asset lake_land_36_mesh, mesh, file="art/lake_land_36.obj"
        .asset lake_land_37_mesh, mesh, file="art/lake_land_37.obj"
        .asset lake_land_38_mesh, mesh, file="art/lake_land_38.obj"
        .asset lake_land_39_mesh, mesh, file="art/lake_land_39.obj"
        .asset lake_land_40_mesh, mesh, file="art/lake_land_40.obj"
        .asset lake_land_41_mesh, mesh, file="art/lake_land_41.obj"
        .asset lake_land_42_mesh, mesh, file="art/lake_land_42.obj"
        .asset lake_land_43_mesh, mesh, file="art/lake_land_43.obj"
        .asset lake_land_44_mesh, mesh, file="art/lake_land_44.obj"
        .asset lake_land_45_mesh, mesh, file="art/lake_land_45.obj"
        .asset lake_land_46_mesh, mesh, file="art/lake_land_46.obj"
        .asset lake_land_47_mesh, mesh, file="art/lake_land_47.obj"
        .asset lake_land_48_mesh, mesh, file="art/lake_land_48.obj"
        .asset lake_land_49_mesh, mesh, file="art/lake_land_49.obj"
        .asset lake_land_50_mesh, mesh, file="art/lake_land_50.obj"
        .asset lake_land_51_mesh, mesh, file="art/lake_land_51.obj"
        .asset lake_land_52_mesh, mesh, file="art/lake_land_52.obj"
        .asset lake_land_53_mesh, mesh, file="art/lake_land_53.obj"
        .asset lake_land_54_mesh, mesh, file="art/lake_land_54.obj"
        .asset lake_land_56_mesh, mesh, file="art/lake_land_56.obj"
        .asset lake_land_57_mesh, mesh, file="art/lake_land_57.obj"
        .asset lake_land_58_mesh, mesh, file="art/lake_land_58.obj"
        .asset lake_land_59_mesh, mesh, file="art/lake_land_59.obj"
        .asset lake_land_60_mesh, mesh, file="art/lake_land_60.obj"
        .asset lake_land_61_mesh, mesh, file="art/lake_land_61.obj"
lake_land:
        .long lake_heights, lake_chunks
lake_chunks:
        .long 0, 0, 0, 0
        .long lake_land_4_mesh, lake_land_5_mesh, 0, 0
        .long 0, lake_land_9_mesh, lake_land_10_mesh, lake_land_11_mesh
        .long lake_land_12_mesh, lake_land_13_mesh, lake_land_14_mesh, 0
        .long 0, lake_land_17_mesh, lake_land_18_mesh, lake_land_19_mesh
        .long lake_land_20_mesh, lake_land_21_mesh, lake_land_22_mesh, 0
        .long lake_land_24_mesh, lake_land_25_mesh, lake_land_26_mesh, 0
        .long lake_land_28_mesh, lake_land_29_mesh, lake_land_30_mesh, lake_land_31_mesh
        .long lake_land_32_mesh, lake_land_33_mesh, lake_land_34_mesh, 0
        .long lake_land_36_mesh, lake_land_37_mesh, lake_land_38_mesh, lake_land_39_mesh
        .long lake_land_40_mesh, lake_land_41_mesh, lake_land_42_mesh, lake_land_43_mesh
        .long lake_land_44_mesh, lake_land_45_mesh, lake_land_46_mesh, lake_land_47_mesh
        .long lake_land_48_mesh, lake_land_49_mesh, lake_land_50_mesh, lake_land_51_mesh
        .long lake_land_52_mesh, lake_land_53_mesh, lake_land_54_mesh, 0
        .long lake_land_56_mesh, lake_land_57_mesh, lake_land_58_mesh, lake_land_59_mesh
        .long lake_land_60_mesh, lake_land_61_mesh, 0, 0
; From the lowest x and z on, 33 numbers for each row along x.
lake_heights:
        .float -14.00, -14.00, -14.00, -14.00, -14.00, -14.00, -14.00, -14.00, -14.00, -14.00, -14.00, -14.00, -14.00, -14.00, -14.00, -14.00, -14.00, -14.00, -14.00, -14.00, -14.00, -14.00, -14.00, -14.00, -14.00, -14.00, -14.00, -14.00, -14.00, -14.00, -14.00, -14.00, -14.00
        .float -14.00, -14.00, -14.00, -14.00, -14.00, -14.00, -14.00, -14.00, -14.00, -14.00, -14.00, -14.00, -14.00, -14.00, -14.00, -14.00, -14.00, -14.00, -14.00, -14.00, -14.00, -14.00, -14.00, -14.00, -14.00, -14.00, -14.00, -14.00, -14.00, -14.00, -14.00, -14.00, -14.00
        .float -14.00, -14.00, -14.00, -14.00, -14.00, -14.00, -14.00, -14.00, -14.00, -14.00, -14.00, -14.00, -14.00, -14.00, -14.00, -14.00, -14.00, -14.00, -14.00, -14.00, -14.00, -14.00, -14.00, -14.00, -14.00, -14.00, -14.00, -14.00, -14.00, -14.00, -14.00, -14.00, -14.00
        .float -14.00, -14.00, -14.00, -14.00, -14.00, -14.00, -14.00, -14.00, -14.00, -14.00, -14.00, -14.00, -14.00, -14.00, -14.00, -14.00, -14.00, -14.00, -14.00, -14.00, -14.00, -14.00, -14.00, -14.00, -14.00, -14.00, -14.00, -14.00, -14.00, -14.00, -14.00, -14.00, -14.00
        .float -14.00, -14.00, -14.00, -14.00, -14.00, -14.00, -14.00, -14.00, -14.00, -14.00, -14.00, -14.00, -12.25, -13.50, -14.00, -14.00, -9.75, -14.00, -3.00, 22.00, 26.25, 27.25, 23.50, 4.00, -14.00, -14.00, -14.00, -14.00, -14.00, -14.00, -14.00, -14.00, -14.00
        .float -14.00, -14.00, -14.00, -14.00, -14.00, -14.00, -14.00, -14.00, -14.00, -14.00, -14.00, 2.75, 18.00, 23.50, 13.50, 5.00, 5.25, 0.00, 8.75, 23.50, 24.25, 34.00, 34.25, 39.00, 11.50, -14.00, -14.00, -14.00, -14.00, -14.00, -14.00, -14.00, -14.00
        .float -14.00, -14.00, -14.00, -14.00, -14.00, -14.00, -14.00, -14.00, -7.25, -9.75, -7.00, 8.75, 22.75, 32.50, 22.50, 14.75, 10.25, 6.00, 6.00, 6.00, 16.00, 22.00, 23.00, 46.25, 40.00, -7.00, -14.00, -14.00, -14.00, -14.00, -14.00, -14.00, -14.00
        .float -14.00, -14.00, -14.00, -14.00, -14.00, -14.00, -4.50, -5.50, 15.75, 21.25, -0.75, 5.25, 11.50, 23.25, 15.25, 17.75, 22.50, 6.00, 6.00, 6.00, 6.25, 13.75, 19.75, 33.75, 32.75, 23.00, -1.75, -14.00, -14.00, -14.00, -14.00, -14.00, -14.00
        .float -14.00, -14.00, -14.00, -14.00, -14.00, -14.00, -5.25, 3.50, 30.75, 37.75, 10.00, 2.00, -5.00, -5.00, 11.75, 28.00, 29.25, 6.00, 6.00, 6.00, -7.00, -14.00, 1.75, 32.25, 33.25, 21.50, -14.00, -14.00, -14.00, -14.00, -14.00, -14.00, -14.00
        .float -14.00, -14.00, -14.00, -14.00, -14.00, -14.00, -9.75, 8.00, 34.50, 41.50, 15.00, 4.25, -7.25, -14.00, 10.75, 31.00, 30.00, 14.00, -6.75, -7.00, -7.00, -14.00, -3.50, 26.75, 28.00, 17.00, -14.00, -14.00, -14.00, -14.00, -14.00, -14.00, -14.00
        .float -14.00, -14.00, -14.00, -14.00, -11.25, 15.00, 17.25, 14.00, 29.50, 34.25, 18.25, 15.50, 6.25, -4.75, 4.25, 13.25, 17.50, 21.00, 0.25, -14.00, -14.00, -14.00, -1.25, -10.00, -9.75, -3.25, 12.50, 2.50, -14.00, -14.00, -14.00, -14.00, -14.00
        .float -14.00, -14.00, -14.00, -14.00, -8.50, 18.25, 25.75, 31.00, 27.25, 24.25, 13.25, 9.50, -2.50, -14.00, -14.00, -14.00, -14.00, -11.75, -0.25, 0.25, -5.50, -9.50, -6.25, -14.00, -14.00, -3.75, 19.00, 16.75, -14.00, -14.00, -14.00, -14.00, -14.00
        .float -14.00, -14.00, -14.00, -14.00, -4.00, 18.50, 24.50, 28.25, 18.75, 14.25, 12.25, 1.25, -13.00, -14.00, -14.00, -14.00, -14.00, -14.00, 0.75, 30.00, 19.00, 0.75, -11.00, -14.00, -14.00, -3.50, 23.50, 27.00, 0.00, -14.00, -14.00, -14.00, -14.00
        .float -14.00, -14.00, -14.00, -14.00, 5.00, 24.25, 7.00, 7.00, 7.00, 8.00, 15.25, -14.00, -14.00, -12.75, -14.00, -14.00, -14.00, -14.00, -9.50, 39.50, 16.75, -1.00, -5.75, -14.00, -7.00, 3.00, 10.25, 13.75, 3.75, -14.00, -14.00, -14.00, -14.00
        .float -14.00, -14.00, -14.00, -14.00, -12.25, 14.50, 7.00, 7.00, 7.00, 0.00, -8.75, -14.00, -14.00, -14.00, -14.00, -14.00, -14.00, -14.00, -14.00, -2.50, 14.00, 6.75, -8.25, -13.75, -6.75, 6.00, 6.00, 6.00, 12.50, 0.75, -14.00, -14.00, -14.00
        .float -14.00, -14.00, -14.00, -12.50, -14.00, 5.00, 7.00, 7.00, 7.00, -6.50, -14.00, -14.00, -14.00, -14.00, -14.00, -14.00, -14.00, -14.00, -14.00, -14.00, -4.25, 3.50, 2.50, 11.50, 5.75, 6.00, 6.00, 6.00, 13.25, 12.75, -14.00, -14.00, -14.00
        .float -14.00, -14.00, -14.00, -8.25, -1.00, -5.50, -6.50, -6.50, -6.50, -6.50, -14.00, -14.00, -14.00, -14.00, -14.00, -14.00, -14.00, -14.00, -14.00, -14.00, -14.00, -9.75, 11.25, 32.25, 16.75, 6.00, 6.00, 6.00, 8.00, -3.75, -14.00, -14.00, -14.00
        .float -14.00, -14.00, -14.00, -11.25, 18.00, -5.00, -14.00, -4.00, -14.00, -14.00, -14.00, -14.00, -14.00, -14.00, -14.00, -14.00, -14.00, -14.00, -14.00, -14.00, -14.00, -2.25, 12.25, 17.25, 9.50, 0.50, -5.50, -7.00, -1.50, 17.50, -1.25, -14.00, -14.00
        .float -14.00, -14.00, -14.00, -8.00, 24.25, 4.00, -6.25, 5.25, -1.00, -7.50, -14.00, -14.00, -14.00, -14.00, -14.00, -14.00, -14.00, -14.00, -14.00, -14.00, -9.75, -0.75, 9.75, 18.25, 12.00, -6.00, -14.00, -14.00, -14.00, 19.25, 5.50, -14.00, -14.00
        .float -14.00, -14.00, -14.00, -2.25, 19.00, 16.75, 13.50, 2.25, 9.75, 15.00, 12.25, -14.00, -14.00, -14.00, -14.00, -14.00, -14.00, -14.00, -14.00, 10.50, -8.25, -6.50, 0.75, 33.50, 24.25, -12.50, -14.00, -14.00, -14.00, 10.25, -0.25, -14.00, -14.00
        .float -14.00, -14.00, -14.00, 0.75, 7.50, -1.25, -6.50, -13.00, -6.50, -0.25, 4.25, -13.25, -14.00, -14.00, -14.00, -14.00, -14.00, -14.00, -3.50, 10.00, -8.75, 0.75, 25.50, 31.75, 17.25, -14.00, -14.00, -14.00, -9.75, -8.75, -14.00, -14.00, -14.00
        .float -14.00, -14.00, -14.00, -14.00, -14.00, 2.25, 15.75, 20.50, 15.75, 2.25, 1.50, 1.00, -2.50, -7.00, -2.75, -14.00, -14.00, -14.00, -7.75, -2.75, -11.00, 1.25, 25.00, 21.25, 9.50, -11.50, -14.00, -10.50, 0.25, -14.00, -14.00, -14.00, -14.00
        .float -14.00, -14.00, -14.00, -14.00, 11.00, 35.50, 52.50, 58.75, 52.50, 35.50, 9.25, 6.00, 6.00, 6.00, 6.00, -0.75, -14.00, -14.00, -14.00, -14.00, -9.50, 4.25, 15.25, 6.25, 0.75, -1.50, 4.00, 14.25, 8.00, -14.00, -14.00, -14.00, -14.00
        .float -14.00, -14.00, -14.00, 2.25, 35.50, 65.50, 77.50, 63.00, 77.50, 65.50, 25.00, 6.00, 6.00, 6.00, 5.00, -2.50, -7.75, -14.00, -14.00, -14.00, -6.25, -5.25, 7.50, 13.25, 14.50, 24.50, 40.25, 34.75, -4.00, -14.00, -14.00, -14.00, -14.00
        .float -14.00, -14.00, -14.00, 15.75, 52.50, 77.50, 27.50, 8.00, 27.50, 77.50, 36.00, 6.00, 6.00, 6.00, 1.00, -6.25, -2.00, -14.00, -14.00, -14.00, -6.25, 8.00, 8.00, 8.00, 12.75, 19.75, 37.00, 14.75, -14.00, -14.00, -14.00, -14.00, -14.00
        .float -14.00, -14.00, -14.00, 20.50, 58.75, 63.00, 8.00, 8.00, 8.00, 63.00, 40.00, 15.25, 11.75, 3.75, -3.00, -7.00, 6.25, -2.50, -7.25, -8.25, 0.00, 8.00, 8.00, 8.00, 3.25, 1.00, -1.50, -14.00, -14.00, -14.00, -14.00, -14.00, -14.00
        .float -14.00, -14.00, -14.00, 15.75, 52.50, 77.50, 27.50, 8.00, 27.50, 77.50, 52.50, 15.75, 14.25, 20.50, 12.50, 16.50, 26.25, 32.50, 32.25, 25.25, 16.00, 8.00, 8.00, 8.00, 6.50, -6.00, 4.25, -14.00, -14.00, -14.00, -14.00, -14.00, -14.00
        .float -14.00, -14.00, -14.00, 2.25, 35.50, 65.50, 77.50, 63.00, 77.50, 65.50, 35.50, 2.25, 6.75, 17.50, 17.25, 22.75, 25.00, 38.50, 40.00, 29.00, 21.25, 18.00, 13.50, 8.50, -1.50, -14.00, -14.00, -14.00, -14.00, -14.00, -14.00, -14.00, -14.00
        .float -14.00, -14.00, -14.00, -14.00, 11.00, 35.50, 52.50, 58.75, 52.50, 35.50, 11.00, -13.75, -0.25, 10.25, 18.75, 21.50, 10.25, 30.75, 33.75, 19.00, 29.00, 24.50, 12.25, 0.50, -14.00, -14.00, -14.00, -14.00, -14.00, -14.00, -14.00, -14.00, -14.00
        .float -14.00, -14.00, -14.00, -14.00, -14.00, 2.25, 15.75, 20.50, 15.75, 2.25, -14.00, -14.00, -11.00, -12.00, -7.75, -6.25, -11.25, -2.00, 2.00, -0.50, 7.50, -0.75, -13.75, -14.00, -14.00, -14.00, -14.00, -14.00, -14.00, -14.00, -14.00, -14.00, -14.00
        .float -14.00, -14.00, -14.00, -14.00, -14.00, -14.00, -14.00, -14.00, -14.00, -14.00, -14.00, -14.00, -14.00, -14.00, -14.00, -14.00, -14.00, -14.00, -14.00, -14.00, -14.00, -14.00, -14.00, -14.00, -14.00, -14.00, -14.00, -14.00, -14.00, -14.00, -14.00, -14.00, -14.00
        .float -14.00, -14.00, -14.00, -14.00, -14.00, -14.00, -14.00, -14.00, -14.00, -14.00, -14.00, -14.00, -14.00, -14.00, -14.00, -14.00, -14.00, -14.00, -14.00, -14.00, -14.00, -14.00, -14.00, -14.00, -14.00, -14.00, -14.00, -14.00, -14.00, -14.00, -14.00, -14.00, -14.00
        .float -14.00, -14.00, -14.00, -14.00, -14.00, -14.00, -14.00, -14.00, -14.00, -14.00, -14.00, -14.00, -14.00, -14.00, -14.00, -14.00, -14.00, -14.00, -14.00, -14.00, -14.00, -14.00, -14.00, -14.00, -14.00, -14.00, -14.00, -14.00, -14.00, -14.00, -14.00, -14.00, -14.00

; ---- Textures, and pictures for the screen
        .asset ground_art, direct, file="art/ground_art.png", levels=8
        .asset hull_art, direct, file="art/hull_art.png", levels=8
        .asset lake_art, direct, file="art/lake_art.png", levels=8
        .asset land_art, direct, file="art/land_art.png", levels=6
        .asset glow_art, direct, file="art/glow_art.png"
        .asset flats_sky, direct, file="art/flats_sky.png"
        .asset flats_around, direct, file="art/flats_around.png"
        .asset lake_sky, direct, file="art/lake_sky.png"
        .asset lake_around, direct, file="art/lake_around.png"
        .asset belt_sky, direct, file="art/belt_sky.png"
        .asset belt_around, direct, file="art/belt_around.png"
        .asset milky_sky, direct, file="art/milky_sky.png"
        .asset milky_around, direct, file="art/milky_around.png"
        .asset cellar_sky, direct, file="art/cellar_sky.png"
        .asset cellar_around, direct, file="art/cellar_around.png"
        .asset mama_face_0, direct, file="art/mama_face_0.png"
        .asset mama_face_1, direct, file="art/mama_face_1.png"
        .asset pip_face_0, direct, file="art/pip_face_0.png"
        .asset pip_face_1, direct, file="art/pip_face_1.png"
        .asset dollop_face_0, direct, file="art/dollop_face_0.png"
        .asset dollop_face_1, direct, file="art/dollop_face_1.png"
        .asset grinder_face_0, direct, file="art/grinder_face_0.png"
        .asset grinder_face_1, direct, file="art/grinder_face_1.png"
        .asset saltine_face_0, direct, file="art/saltine_face_0.png"
        .asset saltine_face_1, direct, file="art/saltine_face_1.png"
        .asset baron_face_0, direct, file="art/baron_face_0.png"
        .asset baron_face_1, direct, file="art/baron_face_1.png"
        .asset sodium_face_0, direct, file="art/sodium_face_0.png"
        .asset sodium_face_1, direct, file="art/sodium_face_1.png"
        .asset drain_face_0, direct, file="art/drain_face_0.png"
        .asset drain_face_1, direct, file="art/drain_face_1.png"
        .asset shield_strip, direct, file="art/shield_strip.png"
        .asset hull_strip, direct, file="art/hull_strip.png"
        .asset low_strip, direct, file="art/low_strip.png"
        .asset boost_strip, direct, file="art/boost_strip.png"
        .asset frame_strip, direct, file="art/frame_strip.png"
        .asset radar_art, direct, file="art/radar_art.png"
        .asset way_sign, direct, file="art/way_sign.png"
        .asset goal_dot, direct, file="art/goal_dot.png"
        .asset foe_dot, direct, file="art/foe_dot.png"
        .asset home_dot, direct, file="art/home_dot.png"
        .asset near_sight, direct, file="art/near_sight.png"
        .asset far_sight, direct, file="art/far_sight.png"
        .asset mark_sight, direct, file="art/mark_sight.png"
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
PAINT_STAR = 30
PAINT_STAR_WARM = 31
PAINT_STAR_BLUE = 32
PAINT_SPECK = 33
PAINT_FLAME = 34
PAINT_FLAME_CORE = 35
PAINT_LAMP = 36
PAINT_COIN = 37
PAINT_COIN_DARK = 38
PAINT_BEAM = 39
PAINT_GLASS = 40
PAINT_SHADOW = 41
PAINT_GLOW_HOT = 42
PAINT_GLOW_WARM = 43
PAINT_GLOW_DIM = 44
PAINT_GLOW_GOO = 45
PAINT_GLOW_SALT = 46
PAINT_CHROME = 47
PAINT_GROUND = 48
PAINT_SAND = 49
PAINT_SAND_2 = 50
PAINT_GRASS = 51
PAINT_GRASS_2 = 52
PAINT_CLIFF = 53
PAINT_CLIFF_2 = 54
PAINT_CREST = 55
PAINT_SKY = 56
PAINT_SUN = 57
PAINTS = 58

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
        .word 0, 0, 0, 0, 0, 0, 0, 0, rgb(255, 255, 255), 256
        .word 0, 0, 0, 0, 0, 0, 0, 0, rgb(255, 200, 144), 256
        .word 0, 0, 0, 0, 0, 0, 0, 0, rgb(144, 184, 255), 256
        .word 0, 0, 0, 0, 0, 0, 0, 0, rgb(200, 192, 240), 256
        .word 0, 0, 0, 0, 0, 0, 0, 0, rgb(255, 160, 48), 256
        .word 0, 0, 0, 0, 0, 0, 0, 0, rgb(255, 244, 192), 256
        .word 0, 0, 0, 0, 0, 0, 0, 0, rgb(255, 64, 64), 256
        .word 0, 0, 0, 0, 0, 0, 0, 0, rgb(255, 216, 76), 256
        .word 0, 0, 0, 0, 0, 0, 0, 0, rgb(224, 144, 32), 256
        .word BLEND_ADD, 0, 0, 0, 0, 0, 0, 70, rgb(128, 255, 192), 256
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
        .word MODE_DIRECT | MATERIAL_FLAT, 0
        .long LAND_AT
        .word width(land_art), height(land_art), levels(land_art), 0, rgb(244, 220, 174), 0
        .word MODE_DIRECT | MATERIAL_FLAT, 0
        .long LAND_AT
        .word width(land_art), height(land_art), levels(land_art), 0, rgb(220, 188, 136), 0
        .word MODE_DIRECT | MATERIAL_FLAT, 0
        .long LAND_AT
        .word width(land_art), height(land_art), levels(land_art), 0, rgb(132, 192, 108), 0
        .word MODE_DIRECT | MATERIAL_FLAT, 0
        .long LAND_AT
        .word width(land_art), height(land_art), levels(land_art), 0, rgb(100, 160, 92), 0
        .word MODE_DIRECT | MATERIAL_FLAT, 0
        .long LAND_AT
        .word width(land_art), height(land_art), levels(land_art), 0, rgb(176, 144, 184), 0
        .word MODE_DIRECT | MATERIAL_FLAT, 0
        .long LAND_AT
        .word width(land_art), height(land_art), levels(land_art), 0, rgb(140, 112, 160), 0
        .word MODE_DIRECT | MATERIAL_FLAT, 0
        .long LAND_AT
        .word width(land_art), height(land_art), levels(land_art), 0, rgb(240, 240, 255), 0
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
