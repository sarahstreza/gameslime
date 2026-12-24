; Written by scripts/draw-galaxy.mjs. Do not edit by hand.

; ---- Palettes

        .asset scene_colors, palette
        .byte 4, 5, 12, 0
        .byte 240, 244, 232, 0
        .byte 124, 138, 148, 0
        .byte 140, 240, 96, 0
        .byte 255, 106, 80, 0
        .byte 60, 70, 96, 0
        .byte 140, 152, 184, 0
        .byte 232, 236, 255, 0
        .byte 80, 176, 255, 0
        .byte 240, 168, 56, 0
        .byte 200, 132, 255, 0
        .byte 32, 40, 60, 0
        .byte 12, 16, 32, 0
        .byte 244, 255, 224, 0
        .byte 160, 255, 80, 0
        .byte 60, 160, 48, 0
        .byte 10, 10, 24, 0
        .byte 16, 16, 31, 0
        .byte 24, 24, 40, 0
        .byte 32, 32, 52, 0
        .byte 255, 240, 224, 0
        .byte 255, 120, 64, 0
        .byte 168, 40, 32, 0
        .byte 255, 255, 232, 0
        .byte 255, 232, 112, 0
        .byte 255, 160, 48, 0
        .byte 224, 72, 32, 0
        .byte 124, 32, 48, 0
        .byte 56, 32, 56, 0
        .byte 216, 255, 160, 0
        .byte 120, 216, 72, 0
        .byte 44, 120, 56, 0
        .endasset

; 8 for each faction, then white for a ship that has just been hit.
        .asset livery_colors, palette
        .byte 0, 0, 0, 0
        .byte 76, 84, 100, 0
        .byte 140, 150, 164, 0
        .byte 196, 204, 212, 0
        .byte 140, 100, 32, 0
        .byte 224, 176, 64, 0
        .byte 88, 184, 120, 0
        .byte 176, 240, 184, 0
        .byte 0, 0, 0, 0
        .byte 124, 108, 80, 0
        .byte 208, 192, 144, 0
        .byte 255, 244, 204, 0
        .byte 140, 48, 48, 0
        .byte 216, 80, 72, 0
        .byte 232, 168, 72, 0
        .byte 255, 232, 160, 0
        .byte 0, 0, 0, 0
        .byte 24, 72, 88, 0
        .byte 44, 140, 160, 0
        .byte 112, 216, 216, 0
        .byte 160, 76, 16, 0
        .byte 255, 152, 48, 0
        .byte 80, 200, 240, 0
        .byte 200, 248, 255, 0
        .byte 0, 0, 0, 0
        .byte 80, 40, 88, 0
        .byte 144, 72, 160, 0
        .byte 216, 144, 216, 0
        .byte 56, 104, 32, 0
        .byte 144, 208, 64, 0
        .byte 240, 120, 176, 0
        .byte 255, 208, 232, 0
        .byte 0, 0, 0, 0
        .byte 60, 32, 36, 0
        .byte 136, 56, 48, 0
        .byte 200, 104, 72, 0
        .byte 40, 40, 48, 0
        .byte 96, 96, 108, 0
        .byte 176, 192, 48, 0
        .byte 240, 255, 128, 0
        .byte 0, 0, 0, 0
        .byte 60, 80, 104, 0
        .byte 144, 176, 200, 0
        .byte 240, 248, 255, 0
        .byte 32, 112, 72, 0
        .byte 64, 216, 136, 0
        .byte 128, 240, 80, 0
        .byte 224, 255, 184, 0
        .byte 0, 0, 0, 0
        .byte 255, 255, 255, 0
        .byte 255, 255, 255, 0
        .byte 255, 255, 255, 0
        .byte 255, 255, 255, 0
        .byte 255, 255, 255, 0
        .byte 255, 255, 255, 0
        .byte 255, 255, 255, 0
        .endasset

; 16 for each place. Too many for one palette, so this is plain data.
        .asset place_colors, data
        .byte 0, 0, 0, 0
        .byte 14, 34, 56, 0
        .byte 37, 81, 125, 0
        .byte 67, 123, 166, 0
        .byte 94, 163, 204, 0
        .byte 120, 200, 240, 0
        .byte 20, 40, 20, 0
        .byte 53, 94, 46, 0
        .byte 94, 137, 67, 0
        .byte 132, 178, 86, 0
        .byte 168, 216, 104, 0
        .byte 64, 72, 80, 0
        .byte 141, 155, 170, 0
        .byte 181, 191, 200, 0
        .byte 219, 224, 228, 0
        .byte 255, 255, 255, 0
        .byte 0, 0, 0, 0
        .byte 24, 28, 38, 0
        .byte 62, 70, 89, 0
        .byte 105, 115, 131, 0
        .byte 146, 157, 171, 0
        .byte 184, 196, 208, 0
        .byte 46, 36, 16, 0
        .byte 107, 85, 38, 0
        .byte 154, 126, 59, 0
        .byte 199, 164, 78, 0
        .byte 240, 200, 96, 0
        .byte 12, 36, 28, 0
        .byte 34, 89, 66, 0
        .byte 68, 143, 100, 0
        .byte 99, 193, 131, 0
        .byte 128, 240, 160, 0
        .byte 0, 0, 0, 0
        .byte 4, 28, 40, 0
        .byte 14, 70, 91, 0
        .byte 32, 116, 127, 0
        .byte 48, 160, 161, 0
        .byte 64, 200, 192, 0
        .byte 48, 44, 24, 0
        .byte 110, 102, 59, 0
        .byte 156, 145, 95, 0
        .byte 200, 186, 129, 0
        .byte 240, 224, 160, 0
        .byte 32, 48, 56, 0
        .byte 80, 112, 126, 0
        .byte 131, 163, 172, 0
        .byte 179, 210, 215, 0
        .byte 224, 255, 255, 0
        .byte 0, 0, 0, 0
        .byte 32, 32, 36, 0
        .byte 79, 79, 86, 0
        .byte 128, 128, 129, 0
        .byte 173, 173, 170, 0
        .byte 216, 216, 208, 0
        .byte 44, 30, 20, 0
        .byte 101, 69, 45, 0
        .byte 142, 99, 60, 0
        .byte 180, 126, 75, 0
        .byte 216, 152, 88, 0
        .byte 48, 32, 8, 0
        .byte 112, 80, 24, 0
        .byte 163, 131, 50, 0
        .byte 210, 179, 74, 0
        .byte 255, 224, 96, 0
        .byte 0, 0, 0, 0
        .byte 20, 28, 48, 0
        .byte 50, 68, 110, 0
        .byte 84, 106, 153, 0
        .byte 115, 142, 194, 0
        .byte 144, 176, 232, 0
        .byte 8, 16, 32, 0
        .byte 21, 40, 75, 0
        .byte 36, 66, 111, 0
        .byte 51, 90, 145, 0
        .byte 64, 112, 176, 0
        .byte 40, 48, 64, 0
        .byte 94, 110, 141, 0
        .byte 137, 153, 181, 0
        .byte 178, 194, 219, 0
        .byte 216, 232, 255, 0
        .byte 0, 0, 0, 0
        .byte 28, 30, 32, 0
        .byte 68, 72, 75, 0
        .byte 106, 112, 111, 0
        .byte 142, 149, 145, 0
        .byte 176, 184, 176, 0
        .byte 24, 36, 36, 0
        .byte 58, 85, 84, 0
        .byte 88, 126, 122, 0
        .byte 117, 164, 158, 0
        .byte 144, 200, 192, 0
        .byte 40, 36, 12, 0
        .byte 96, 88, 36, 0
        .byte 147, 139, 74, 0
        .byte 195, 187, 110, 0
        .byte 240, 232, 144, 0
        .byte 0, 0, 0, 0
        .byte 56, 36, 16, 0
        .byte 125, 85, 42, 0
        .byte 166, 126, 72, 0
        .byte 204, 164, 101, 0
        .byte 240, 200, 128, 0
        .byte 64, 28, 24, 0
        .byte 139, 65, 54, 0
        .byte 175, 93, 75, 0
        .byte 209, 119, 94, 0
        .byte 240, 144, 112, 0
        .byte 72, 52, 24, 0
        .byte 155, 118, 62, 0
        .byte 191, 161, 108, 0
        .byte 224, 202, 152, 0
        .byte 255, 240, 192, 0
        .byte 0, 0, 0, 0
        .byte 52, 44, 28, 0
        .byte 119, 103, 70, 0
        .byte 167, 152, 113, 0
        .byte 213, 197, 154, 0
        .byte 255, 240, 192, 0
        .byte 56, 24, 20, 0
        .byte 124, 55, 46, 0
        .byte 162, 78, 64, 0
        .byte 198, 100, 80, 0
        .byte 232, 120, 96, 0
        .byte 64, 48, 16, 0
        .byte 141, 110, 40, 0
        .byte 181, 153, 66, 0
        .byte 219, 194, 90, 0
        .byte 255, 232, 112, 0
        .byte 0, 0, 0, 0
        .byte 40, 52, 68, 0
        .byte 96, 118, 148, 0
        .byte 147, 164, 186, 0
        .byte 195, 208, 222, 0
        .byte 240, 248, 255, 0
        .byte 28, 40, 56, 0
        .byte 67, 93, 125, 0
        .byte 103, 134, 166, 0
        .byte 137, 172, 204, 0
        .byte 168, 208, 240, 0
        .byte 56, 68, 80, 0
        .byte 126, 148, 170, 0
        .byte 172, 186, 200, 0
        .byte 215, 222, 228, 0
        .byte 255, 255, 255, 0
        .byte 0, 0, 0, 0
        .byte 64, 52, 56, 0
        .byte 141, 118, 124, 0
        .byte 181, 161, 162, 0
        .byte 219, 202, 198, 0
        .byte 255, 240, 232, 0
        .byte 72, 44, 52, 0
        .byte 155, 99, 114, 0
        .byte 191, 135, 148, 0
        .byte 224, 169, 179, 0
        .byte 255, 200, 208, 0
        .byte 68, 56, 60, 0
        .byte 148, 126, 134, 0
        .byte 186, 172, 177, 0
        .byte 222, 215, 217, 0
        .byte 255, 255, 255, 0
        .byte 0, 0, 0, 0
        .byte 48, 40, 28, 0
        .byte 110, 94, 68, 0
        .byte 156, 140, 106, 0
        .byte 200, 184, 142, 0
        .byte 240, 224, 176, 0
        .byte 56, 28, 24, 0
        .byte 123, 63, 54, 0
        .byte 159, 86, 72, 0
        .byte 193, 108, 88, 0
        .byte 224, 128, 104, 0
        .byte 32, 40, 48, 0
        .byte 75, 94, 110, 0
        .byte 111, 137, 156, 0
        .byte 145, 178, 200, 0
        .byte 176, 216, 240, 0
        .byte 0, 0, 0, 0
        .byte 36, 38, 40, 0
        .byte 85, 89, 92, 0
        .byte 126, 131, 130, 0
        .byte 164, 171, 166, 0
        .byte 200, 208, 200, 0
        .byte 48, 36, 16, 0
        .byte 109, 82, 38, 0
        .byte 150, 116, 59, 0
        .byte 188, 147, 78, 0
        .byte 224, 176, 96, 0
        .byte 56, 16, 16, 0
        .byte 126, 40, 38, 0
        .byte 172, 66, 59, 0
        .byte 215, 90, 78, 0
        .byte 255, 112, 96, 0
        .byte 0, 0, 0, 0
        .byte 6, 28, 52, 0
        .byte 20, 69, 118, 0
        .byte 44, 110, 164, 0
        .byte 67, 148, 208, 0
        .byte 88, 184, 248, 0
        .byte 16, 44, 44, 0
        .byte 40, 102, 98, 0
        .byte 66, 145, 132, 0
        .byte 90, 186, 163, 0
        .byte 112, 224, 192, 0
        .byte 24, 44, 64, 0
        .byte 62, 103, 141, 0
        .byte 108, 152, 181, 0
        .byte 152, 197, 219, 0
        .byte 192, 240, 255, 0
        .byte 0, 0, 0, 0
        .byte 12, 32, 40, 0
        .byte 33, 78, 94, 0
        .byte 61, 124, 137, 0
        .byte 87, 168, 178, 0
        .byte 112, 208, 216, 0
        .byte 64, 30, 8, 0
        .byte 141, 70, 21, 0
        .byte 181, 102, 36, 0
        .byte 219, 132, 51, 0
        .byte 255, 160, 64, 0
        .byte 16, 44, 56, 0
        .byte 48, 105, 126, 0
        .byte 99, 158, 172, 0
        .byte 147, 208, 215, 0
        .byte 192, 255, 255, 0
        .byte 0, 0, 0, 0
        .byte 36, 28, 20, 0
        .byte 85, 66, 47, 0
        .byte 126, 100, 70, 0
        .byte 164, 131, 92, 0
        .byte 200, 160, 112, 0
        .byte 24, 18, 16, 0
        .byte 58, 44, 37, 0
        .byte 88, 68, 52, 0
        .byte 117, 91, 67, 0
        .byte 144, 112, 80, 0
        .byte 44, 32, 24, 0
        .byte 102, 78, 58, 0
        .byte 148, 121, 92, 0
        .byte 192, 162, 123, 0
        .byte 232, 200, 152, 0
        .byte 0, 0, 0, 0
        .byte 12, 36, 32, 0
        .byte 31, 86, 74, 0
        .byte 54, 129, 104, 0
        .byte 76, 170, 133, 0
        .byte 96, 208, 160, 0
        .byte 6, 24, 28, 0
        .byte 16, 58, 66, 0
        .byte 30, 92, 96, 0
        .byte 44, 123, 125, 0
        .byte 56, 152, 152, 0
        .byte 24, 52, 40, 0
        .byte 62, 119, 92, 0
        .byte 108, 167, 130, 0
        .byte 152, 213, 166, 0
        .byte 192, 255, 200, 0
        .byte 0, 0, 0, 0
        .byte 20, 30, 36, 0
        .byte 50, 72, 84, 0
        .byte 80, 112, 122, 0
        .byte 109, 149, 158, 0
        .byte 136, 184, 192, 0
        .byte 56, 28, 8, 0
        .byte 125, 65, 21, 0
        .byte 166, 93, 36, 0
        .byte 204, 119, 51, 0
        .byte 240, 144, 64, 0
        .byte 16, 40, 32, 0
        .byte 40, 96, 75, 0
        .byte 66, 147, 111, 0
        .byte 90, 195, 145, 0
        .byte 112, 240, 176, 0
        .byte 0, 0, 0, 0
        .byte 8, 14, 36, 0
        .byte 22, 36, 85, 0
        .byte 40, 60, 126, 0
        .byte 56, 83, 164, 0
        .byte 72, 104, 200, 0
        .byte 28, 14, 40, 0
        .byte 66, 35, 91, 0
        .byte 96, 57, 127, 0
        .byte 125, 77, 161, 0
        .byte 152, 96, 192, 0
        .byte 32, 36, 60, 0
        .byte 76, 84, 134, 0
        .byte 114, 122, 177, 0
        .byte 150, 158, 217, 0
        .byte 184, 192, 255, 0
        .byte 0, 0, 0, 0
        .byte 40, 16, 36, 0
        .byte 95, 42, 84, 0
        .byte 144, 72, 122, 0
        .byte 189, 101, 158, 0
        .byte 232, 128, 192, 0
        .byte 24, 36, 8, 0
        .byte 59, 87, 22, 0
        .byte 95, 136, 43, 0
        .byte 129, 181, 62, 0
        .byte 160, 224, 80, 0
        .byte 52, 20, 44, 0
        .byte 119, 54, 102, 0
        .byte 167, 100, 145, 0
        .byte 213, 144, 186, 0
        .byte 255, 184, 224, 0
        .byte 0, 0, 0, 0
        .byte 44, 36, 52, 0
        .byte 102, 86, 118, 0
        .byte 145, 129, 161, 0
        .byte 186, 170, 202, 0
        .byte 224, 208, 240, 0
        .byte 48, 28, 40, 0
        .byte 110, 69, 93, 0
        .byte 156, 110, 134, 0
        .byte 200, 148, 172, 0
        .byte 240, 184, 208, 0
        .byte 20, 36, 12, 0
        .byte 50, 86, 30, 0
        .byte 84, 132, 48, 0
        .byte 115, 176, 64, 0
        .byte 144, 216, 80, 0
        .byte 0, 0, 0, 0
        .byte 28, 36, 12, 0
        .byte 68, 85, 31, 0
        .byte 106, 126, 54, 0
        .byte 142, 164, 76, 0
        .byte 176, 200, 96, 0
        .byte 48, 20, 36, 0
        .byte 109, 47, 82, 0
        .byte 150, 70, 112, 0
        .byte 188, 92, 141, 0
        .byte 224, 112, 168, 0
        .byte 36, 44, 16, 0
        .byte 88, 103, 45, 0
        .byte 139, 152, 86, 0
        .byte 187, 197, 124, 0
        .byte 232, 240, 160, 0
        .byte 0, 0, 0, 0
        .byte 24, 28, 44, 0
        .byte 58, 67, 100, 0
        .byte 92, 103, 138, 0
        .byte 123, 137, 174, 0
        .byte 152, 168, 208, 0
        .byte 28, 20, 28, 0
        .byte 67, 48, 66, 0
        .byte 103, 74, 96, 0
        .byte 137, 98, 125, 0
        .byte 168, 120, 152, 0
        .byte 24, 36, 20, 0
        .byte 59, 86, 49, 0
        .byte 95, 129, 77, 0
        .byte 129, 170, 103, 0
        .byte 160, 208, 128, 0
        .byte 0, 0, 0, 0
        .byte 24, 18, 18, 0
        .byte 59, 44, 42, 0
        .byte 95, 71, 61, 0
        .byte 129, 96, 79, 0
        .byte 160, 120, 96, 0
        .byte 32, 16, 12, 0
        .byte 76, 38, 27, 0
        .byte 114, 56, 37, 0
        .byte 150, 72, 47, 0
        .byte 184, 88, 56, 0
        .byte 32, 32, 8, 0
        .byte 78, 79, 21, 0
        .byte 124, 128, 36, 0
        .byte 168, 173, 51, 0
        .byte 208, 216, 64, 0
        .byte 0, 0, 0, 0
        .byte 24, 26, 16, 0
        .byte 58, 63, 38, 0
        .byte 92, 97, 56, 0
        .byte 123, 130, 72, 0
        .byte 152, 160, 88, 0
        .byte 14, 16, 12, 0
        .byte 34, 38, 27, 0
        .byte 53, 59, 37, 0
        .byte 71, 78, 47, 0
        .byte 88, 96, 56, 0
        .byte 32, 36, 20, 0
        .byte 78, 86, 48, 0
        .byte 121, 129, 74, 0
        .byte 162, 170, 98, 0
        .byte 200, 208, 120, 0
        .endasset

; What stands for entries 0-15 in places.png.
        .asset code_colors, palette
        .byte 0, 0, 255, 0
        .byte 17, 53, 238, 0
        .byte 34, 106, 221, 0
        .byte 51, 159, 204, 0
        .byte 68, 212, 187, 0
        .byte 85, 9, 170, 0
        .byte 102, 62, 153, 0
        .byte 119, 115, 136, 0
        .byte 136, 168, 119, 0
        .byte 153, 221, 102, 0
        .byte 170, 18, 85, 0
        .byte 187, 71, 68, 0
        .byte 204, 124, 51, 0
        .byte 221, 177, 34, 0
        .byte 238, 230, 17, 0
        .byte 255, 27, 0, 0
        .endasset

        .asset white_ink, palette
        .byte 240, 244, 232, 0
        .endasset

; ---- Pictures

        .asset ship_images, sprites, size=16, file="art/ships.png", palette=livery_colors
        .asset tureen_images, sprites, size=32, file="art/tureen.png", palette=livery_colors
        .asset pointed_images, sprites, size=8, file="art/pointed.png", palette=scene_colors
        .asset blast_images, sprites, size=16, file="art/blast.png", palette=scene_colors
        .asset small_images, sprites, size=4, file="art/small.png", palette=scene_colors
        .asset jar_images, sprites, size=8, file="art/jar.png", palette=scene_colors
        .asset place_images, sprites, size=32, file="art/places.png", palette=code_colors
        .asset logo_images, sprites, size=32, file="art/logo.png", palette=scene_colors
        .asset sky_tiles, tiles, file="art/sky.png", palette=scene_colors

; ---- Bars: colors and picture for each place, in the order of `places` in atlas.asm

        .asset bar_pectin_colors, palette
        .byte 0, 0, 0, 0
        .byte 74, 42, 21, 0
        .byte 255, 255, 238, 0
        .byte 214, 146, 79, 0
        .byte 92, 131, 48, 0
        .byte 154, 70, 75, 0
        .byte 212, 181, 183, 0
        .byte 165, 144, 119, 0
        .byte 255, 230, 165, 0
        .byte 164, 101, 52, 0
        .byte 138, 167, 73, 0
        .byte 197, 199, 128, 0
        .byte 119, 71, 37, 0
        .byte 243, 91, 61, 0
        .byte 113, 99, 93, 0
        .byte 212, 156, 145, 0
        .byte 183, 103, 115, 0
        .byte 116, 33, 54, 0
        .byte 253, 210, 139, 0
        .byte 238, 218, 189, 0
        .byte 83, 91, 37, 0
        .byte 143, 109, 70, 0
        .byte 228, 190, 92, 0
        .byte 202, 124, 46, 0
        .byte 179, 171, 157, 0
        .byte 166, 68, 47, 0
        .byte 194, 136, 79, 0
        .byte 193, 83, 56, 0
        .byte 126, 110, 47, 0
        .byte 234, 210, 163, 0
        .byte 49, 28, 16, 0
        .byte 41, 68, 26, 0
        .byte 115, 145, 58, 0
        .byte 189, 148, 104, 0
        .byte 169, 184, 108, 0
        .byte 164, 91, 101, 0
        .byte 211, 171, 119, 0
        .byte 232, 188, 141, 0
        .byte 145, 41, 65, 0
        .byte 135, 82, 42, 0
        .byte 95, 53, 26, 0
        .byte 44, 40, 50, 0
        .byte 214, 117, 88, 0
        .byte 190, 152, 66, 0
        .byte 165, 128, 87, 0
        .byte 217, 140, 113, 0
        .byte 183, 162, 132, 0
        .byte 255, 245, 202, 0
        .byte 216, 197, 154, 0
        .byte 179, 130, 135, 0
        .byte 196, 186, 169, 0
        .byte 236, 143, 53, 0
        .byte 151, 92, 47, 0
        .byte 167, 183, 138, 0
        .byte 211, 98, 69, 0
        .byte 67, 114, 42, 0
        .byte 216, 206, 185, 0
        .byte 205, 179, 140, 0
        .byte 177, 113, 59, 0
        .byte 243, 191, 118, 0
        .byte 125, 51, 51, 0
        .byte 174, 105, 85, 0
        .byte 223, 159, 90, 0
        .byte 116, 92, 79, 0
        .endasset
        .asset bar_pectin, tiles, file="art/bars/pectin.png", palette=bar_pectin_colors
        .asset bar_curd_station_colors, palette
        .byte 0, 0, 0, 0
        .byte 33, 40, 51, 0
        .byte 248, 248, 238, 0
        .byte 227, 180, 54, 0
        .byte 111, 162, 189, 0
        .byte 187, 70, 55, 0
        .byte 216, 202, 145, 0
        .byte 79, 93, 110, 0
        .byte 161, 149, 108, 0
        .byte 141, 205, 236, 0
        .byte 112, 85, 37, 0
        .byte 156, 129, 50, 0
        .byte 13, 17, 37, 0
        .byte 247, 234, 176, 0
        .byte 223, 196, 105, 0
        .byte 198, 115, 88, 0
        .byte 215, 214, 206, 0
        .byte 170, 172, 169, 0
        .byte 62, 74, 89, 0
        .byte 95, 118, 140, 0
        .byte 118, 109, 76, 0
        .byte 214, 136, 57, 0
        .byte 100, 49, 32, 0
        .byte 247, 207, 72, 0
        .byte 189, 182, 134, 0
        .byte 147, 148, 139, 0
        .byte 129, 184, 213, 0
        .byte 182, 162, 94, 0
        .byte 134, 105, 46, 0
        .byte 88, 93, 96, 0
        .byte 210, 128, 107, 0
        .byte 151, 76, 71, 0
        .byte 108, 116, 122, 0
        .byte 154, 135, 80, 0
        .byte 134, 60, 33, 0
        .byte 22, 27, 41, 0
        .byte 51, 62, 77, 0
        .byte 248, 238, 205, 0
        .byte 123, 93, 44, 0
        .byte 233, 204, 109, 0
        .byte 178, 143, 51, 0
        .byte 146, 161, 173, 0
        .byte 71, 84, 99, 0
        .byte 181, 99, 69, 0
        .byte 227, 217, 176, 0
        .byte 88, 104, 123, 0
        .byte 184, 116, 49, 0
        .byte 100, 134, 159, 0
        .byte 141, 131, 100, 0
        .byte 41, 51, 64, 0
        .byte 196, 189, 150, 0
        .byte 226, 213, 158, 0
        .byte 158, 73, 39, 0
        .byte 208, 176, 81, 0
        .byte 194, 156, 57, 0
        .byte 97, 104, 108, 0
        .byte 143, 125, 69, 0
        .byte 122, 132, 138, 0
        .byte 200, 179, 108, 0
        .byte 78, 79, 76, 0
        .byte 205, 188, 126, 0
        .byte 169, 149, 86, 0
        .byte 172, 81, 45, 0
        .byte 134, 150, 165, 0
        .endasset
        .asset bar_curd_station, tiles, file="art/bars/curd_station.png", palette=bar_curd_station_colors
        .asset bar_brine_colors, palette
        .byte 0, 0, 0, 0
        .byte 93, 97, 95, 0
        .byte 245, 247, 248, 0
        .byte 248, 164, 116, 0
        .byte 93, 187, 173, 0
        .byte 18, 28, 31, 0
        .byte 216, 88, 56, 0
        .byte 183, 199, 183, 0
        .byte 133, 138, 126, 0
        .byte 56, 131, 127, 0
        .byte 38, 62, 65, 0
        .byte 195, 136, 101, 0
        .byte 158, 177, 162, 0
        .byte 158, 71, 54, 0
        .byte 223, 174, 75, 0
        .byte 146, 115, 100, 0
        .byte 59, 96, 103, 0
        .byte 96, 110, 113, 0
        .byte 217, 227, 225, 0
        .byte 127, 201, 187, 0
        .byte 111, 152, 153, 0
        .byte 209, 146, 109, 0
        .byte 68, 166, 153, 0
        .byte 62, 61, 57, 0
        .byte 184, 183, 159, 0
        .byte 88, 126, 131, 0
        .byte 45, 72, 76, 0
        .byte 25, 39, 45, 0
        .byte 93, 75, 63, 0
        .byte 162, 158, 139, 0
        .byte 121, 117, 109, 0
        .byte 156, 214, 202, 0
        .byte 212, 107, 75, 0
        .byte 160, 129, 114, 0
        .byte 176, 80, 62, 0
        .byte 225, 153, 111, 0
        .byte 107, 91, 80, 0
        .byte 142, 162, 147, 0
        .byte 72, 112, 118, 0
        .byte 112, 106, 98, 0
        .byte 74, 89, 94, 0
        .byte 170, 187, 172, 0
        .byte 85, 178, 164, 0
        .byte 187, 140, 113, 0
        .byte 254, 177, 127, 0
        .byte 234, 236, 228, 0
        .byte 103, 140, 141, 0
        .byte 109, 185, 172, 0
        .byte 76, 80, 79, 0
        .byte 65, 142, 137, 0
        .byte 195, 91, 70, 0
        .byte 127, 130, 117, 0
        .byte 173, 127, 101, 0
        .byte 175, 173, 149, 0
        .byte 32, 51, 56, 0
        .byte 46, 117, 114, 0
        .byte 189, 217, 210, 0
        .byte 140, 150, 135, 0
        .byte 218, 161, 124, 0
        .byte 54, 83, 88, 0
        .byte 216, 217, 210, 0
        .byte 152, 169, 155, 0
        .byte 81, 103, 108, 0
        .byte 195, 196, 176, 0
        .endasset
        .asset bar_brine, tiles, file="art/bars/brine.png", palette=bar_brine_colors
        .asset bar_salt_exchange_colors, palette
        .byte 0, 0, 0, 0
        .byte 89, 75, 63, 0
        .byte 255, 255, 255, 0
        .byte 228, 193, 98, 0
        .byte 14, 17, 16, 0
        .byte 103, 168, 97, 0
        .byte 202, 198, 194, 0
        .byte 203, 96, 76, 0
        .byte 143, 234, 133, 0
        .byte 155, 152, 148, 0
        .byte 247, 131, 102, 0
        .byte 165, 139, 76, 0
        .byte 117, 107, 101, 0
        .byte 250, 233, 202, 0
        .byte 65, 40, 29, 0
        .byte 138, 49, 48, 0
        .byte 128, 112, 59, 0
        .byte 76, 120, 73, 0
        .byte 197, 181, 142, 0
        .byte 117, 200, 110, 0
        .byte 52, 82, 51, 0
        .byte 154, 82, 66, 0
        .byte 217, 203, 166, 0
        .byte 155, 142, 116, 0
        .byte 216, 160, 64, 0
        .byte 212, 212, 207, 0
        .byte 186, 185, 181, 0
        .byte 28, 37, 28, 0
        .byte 115, 97, 78, 0
        .byte 82, 51, 36, 0
        .byte 51, 44, 50, 0
        .byte 230, 116, 91, 0
        .byte 175, 161, 127, 0
        .byte 87, 146, 83, 0
        .byte 208, 176, 89, 0
        .byte 65, 101, 63, 0
        .byte 100, 91, 51, 0
        .byte 179, 108, 83, 0
        .byte 248, 244, 226, 0
        .byte 130, 111, 90, 0
        .byte 146, 126, 66, 0
        .byte 245, 209, 110, 0
        .byte 119, 79, 60, 0
        .byte 44, 28, 22, 0
        .byte 142, 133, 123, 0
        .byte 67, 56, 46, 0
        .byte 41, 36, 42, 0
        .byte 172, 98, 74, 0
        .byte 88, 72, 46, 0
        .byte 38, 49, 37, 0
        .byte 77, 65, 55, 0
        .byte 206, 191, 155, 0
        .byte 129, 218, 120, 0
        .byte 135, 91, 74, 0
        .byte 216, 208, 192, 0
        .byte 171, 169, 165, 0
        .byte 159, 116, 51, 0
        .byte 228, 224, 214, 0
        .byte 189, 159, 82, 0
        .byte 139, 127, 105, 0
        .byte 99, 83, 69, 0
        .byte 151, 143, 127, 0
        .byte 190, 167, 129, 0
        .byte 21, 27, 22, 0
        .endasset
        .asset bar_salt_exchange, tiles, file="art/bars/salt_exchange.png", palette=bar_salt_exchange_colors
        .asset bar_weep_colors, palette
        .byte 0, 0, 0, 0
        .byte 31, 39, 60, 0
        .byte 200, 236, 255, 0
        .byte 204, 178, 63, 0
        .byte 65, 148, 177, 0
        .byte 154, 83, 35, 0
        .byte 114, 62, 125, 0
        .byte 177, 180, 172, 0
        .byte 54, 120, 77, 0
        .byte 138, 123, 107, 0
        .byte 129, 188, 226, 0
        .byte 58, 71, 99, 0
        .byte 130, 152, 198, 0
        .byte 127, 44, 45, 0
        .byte 77, 93, 129, 0
        .byte 194, 111, 53, 0
        .byte 73, 153, 99, 0
        .byte 217, 217, 211, 0
        .byte 115, 105, 91, 0
        .byte 129, 136, 146, 0
        .byte 184, 155, 119, 0
        .byte 235, 205, 69, 0
        .byte 43, 92, 63, 0
        .byte 95, 118, 159, 0
        .byte 81, 43, 90, 0
        .byte 172, 138, 49, 0
        .byte 96, 49, 106, 0
        .byte 151, 173, 199, 0
        .byte 151, 52, 52, 0
        .byte 190, 153, 56, 0
        .byte 86, 63, 66, 0
        .byte 109, 117, 129, 0
        .byte 175, 201, 226, 0
        .byte 149, 155, 159, 0
        .byte 180, 164, 83, 0
        .byte 41, 50, 74, 0
        .byte 113, 169, 207, 0
        .byte 128, 70, 31, 0
        .byte 98, 154, 193, 0
        .byte 65, 124, 157, 0
        .byte 23, 29, 47, 0
        .byte 77, 120, 116, 0
        .byte 125, 110, 68, 0
        .byte 60, 102, 134, 0
        .byte 67, 82, 113, 0
        .byte 132, 83, 55, 0
        .byte 174, 112, 74, 0
        .byte 178, 98, 43, 0
        .byte 222, 228, 237, 0
        .byte 85, 106, 145, 0
        .byte 132, 116, 98, 0
        .byte 95, 86, 78, 0
        .byte 176, 221, 248, 0
        .byte 120, 145, 175, 0
        .byte 144, 132, 122, 0
        .byte 151, 170, 216, 0
        .byte 61, 139, 87, 0
        .byte 49, 61, 87, 0
        .byte 111, 131, 184, 0
        .byte 143, 116, 44, 0
        .byte 88, 137, 174, 0
        .byte 223, 193, 61, 0
        .byte 140, 53, 54, 0
        .byte 147, 169, 196, 0
        .endasset
        .asset bar_weep, tiles, file="art/bars/weep.png", palette=bar_weep_colors
        .asset bar_whey_point_colors, palette
        .byte 0, 0, 0, 0
        .byte 18, 27, 40, 0
        .byte 253, 254, 237, 0
        .byte 215, 154, 67, 0
        .byte 134, 140, 154, 0
        .byte 63, 114, 78, 0
        .byte 232, 199, 144, 0
        .byte 192, 74, 63, 0
        .byte 110, 196, 132, 0
        .byte 191, 196, 212, 0
        .byte 76, 62, 48, 0
        .byte 136, 134, 111, 0
        .byte 170, 188, 159, 0
        .byte 140, 116, 59, 0
        .byte 80, 152, 99, 0
        .byte 52, 60, 56, 0
        .byte 96, 104, 96, 0
        .byte 186, 154, 100, 0
        .byte 228, 224, 209, 0
        .byte 203, 108, 78, 0
        .byte 233, 177, 81, 0
        .byte 141, 152, 134, 0
        .byte 77, 86, 82, 0
        .byte 9, 13, 23, 0
        .byte 179, 136, 60, 0
        .byte 142, 76, 57, 0
        .byte 184, 205, 174, 0
        .byte 52, 43, 34, 0
        .byte 169, 137, 89, 0
        .byte 129, 140, 128, 0
        .byte 200, 104, 48, 0
        .byte 71, 138, 91, 0
        .byte 87, 70, 54, 0
        .byte 35, 40, 37, 0
        .byte 158, 164, 157, 0
        .byte 107, 114, 101, 0
        .byte 209, 193, 165, 0
        .byte 218, 83, 71, 0
        .byte 232, 187, 112, 0
        .byte 155, 126, 81, 0
        .byte 213, 134, 61, 0
        .byte 117, 127, 114, 0
        .byte 93, 167, 114, 0
        .byte 55, 92, 68, 0
        .byte 85, 95, 87, 0
        .byte 164, 146, 107, 0
        .byte 204, 211, 200, 0
        .byte 182, 188, 181, 0
        .byte 65, 53, 41, 0
        .byte 232, 168, 64, 0
        .byte 59, 68, 65, 0
        .byte 184, 90, 65, 0
        .byte 247, 243, 232, 0
        .byte 129, 57, 55, 0
        .byte 195, 200, 193, 0
        .byte 220, 172, 84, 0
        .byte 16, 20, 29, 0
        .byte 155, 177, 148, 0
        .byte 68, 77, 73, 0
        .byte 150, 157, 148, 0
        .byte 116, 93, 50, 0
        .byte 107, 116, 115, 0
        .byte 42, 50, 49, 0
        .byte 167, 173, 167, 0
        .endasset
        .asset bar_whey_point, tiles, file="art/bars/whey_point.png", palette=bar_whey_point_colors
        .asset bar_terrine_colors, palette
        .byte 0, 0, 0, 0
        .byte 130, 106, 72, 0
        .byte 255, 255, 235, 0
        .byte 18, 14, 25, 0
        .byte 224, 183, 121, 0
        .byte 142, 38, 45, 0
        .byte 166, 154, 133, 0
        .byte 216, 80, 72, 0
        .byte 218, 210, 189, 0
        .byte 197, 154, 72, 0
        .byte 70, 67, 75, 0
        .byte 67, 42, 34, 0
        .byte 189, 180, 160, 0
        .byte 161, 60, 61, 0
        .byte 215, 144, 118, 0
        .byte 189, 109, 87, 0
        .byte 250, 237, 206, 0
        .byte 138, 125, 105, 0
        .byte 111, 70, 51, 0
        .byte 207, 179, 90, 0
        .byte 231, 209, 162, 0
        .byte 184, 167, 132, 0
        .byte 172, 141, 92, 0
        .byte 166, 42, 50, 0
        .byte 215, 174, 149, 0
        .byte 170, 89, 67, 0
        .byte 147, 103, 100, 0
        .byte 98, 60, 44, 0
        .byte 199, 127, 102, 0
        .byte 147, 81, 61, 0
        .byte 241, 228, 198, 0
        .byte 188, 154, 101, 0
        .byte 150, 123, 83, 0
        .byte 40, 37, 45, 0
        .byte 205, 168, 110, 0
        .byte 209, 196, 170, 0
        .byte 120, 61, 47, 0
        .byte 239, 185, 157, 0
        .byte 175, 167, 148, 0
        .byte 218, 195, 147, 0
        .byte 220, 98, 86, 0
        .byte 163, 117, 71, 0
        .byte 152, 137, 114, 0
        .byte 143, 136, 124, 0
        .byte 197, 160, 136, 0
        .byte 51, 33, 28, 0
        .byte 184, 142, 79, 0
        .byte 165, 147, 119, 0
        .byte 168, 115, 90, 0
        .byte 152, 98, 75, 0
        .byte 231, 218, 189, 0
        .byte 241, 233, 212, 0
        .byte 147, 49, 54, 0
        .byte 110, 90, 62, 0
        .byte 195, 176, 145, 0
        .byte 127, 108, 93, 0
        .byte 240, 204, 186, 0
        .byte 127, 76, 56, 0
        .byte 96, 79, 54, 0
        .byte 216, 176, 115, 0
        .byte 229, 193, 133, 0
        .byte 210, 157, 94, 0
        .byte 218, 189, 95, 0
        .byte 86, 51, 38, 0
        .endasset
        .asset bar_terrine, tiles, file="art/bars/terrine.png", palette=bar_terrine_colors
        .asset bar_the_mold_colors, palette
        .byte 0, 0, 0, 0
        .byte 77, 63, 42, 0
        .byte 254, 247, 226, 0
        .byte 217, 172, 68, 0
        .byte 97, 148, 109, 0
        .byte 187, 185, 175, 0
        .byte 182, 94, 82, 0
        .byte 27, 22, 25, 0
        .byte 206, 140, 130, 0
        .byte 224, 192, 128, 0
        .byte 97, 91, 90, 0
        .byte 243, 229, 183, 0
        .byte 176, 139, 55, 0
        .byte 141, 76, 64, 0
        .byte 153, 151, 143, 0
        .byte 151, 128, 87, 0
        .byte 221, 116, 100, 0
        .byte 190, 170, 126, 0
        .byte 179, 155, 107, 0
        .byte 147, 116, 64, 0
        .byte 63, 91, 69, 0
        .byte 222, 206, 161, 0
        .byte 56, 45, 33, 0
        .byte 79, 120, 89, 0
        .byte 216, 216, 207, 0
        .byte 105, 84, 55, 0
        .byte 188, 138, 103, 0
        .byte 202, 172, 114, 0
        .byte 236, 140, 120, 0
        .byte 161, 161, 157, 0
        .byte 240, 208, 96, 0
        .byte 170, 146, 101, 0
        .byte 147, 133, 110, 0
        .byte 202, 159, 60, 0
        .byte 254, 241, 194, 0
        .byte 130, 107, 71, 0
        .byte 160, 83, 71, 0
        .byte 172, 135, 80, 0
        .byte 104, 160, 118, 0
        .byte 206, 188, 144, 0
        .byte 187, 162, 114, 0
        .byte 121, 111, 101, 0
        .byte 211, 205, 193, 0
        .byte 204, 108, 93, 0
        .byte 229, 229, 224, 0
        .byte 117, 94, 62, 0
        .byte 69, 106, 79, 0
        .byte 182, 104, 89, 0
        .byte 235, 208, 148, 0
        .byte 93, 74, 48, 0
        .byte 122, 72, 56, 0
        .byte 232, 125, 108, 0
        .byte 185, 130, 122, 0
        .byte 110, 99, 79, 0
        .byte 229, 155, 135, 0
        .byte 232, 218, 174, 0
        .byte 245, 238, 215, 0
        .byte 159, 99, 78, 0
        .byte 118, 129, 90, 0
        .byte 203, 179, 130, 0
        .byte 162, 138, 94, 0
        .byte 43, 40, 49, 0
        .byte 140, 118, 80, 0
        .byte 88, 134, 99, 0
        .endasset
        .asset bar_the_mold, tiles, file="art/bars/the_mold.png", palette=bar_the_mold_colors
        .asset bar_isinglass_colors, palette
        .byte 0, 0, 0, 0
        .byte 174, 186, 192, 0
        .byte 19, 15, 27, 0
        .byte 64, 98, 127, 0
        .byte 253, 255, 255, 0
        .byte 161, 116, 108, 0
        .byte 87, 154, 189, 0
        .byte 177, 216, 242, 0
        .byte 42, 62, 82, 0
        .byte 212, 221, 207, 0
        .byte 146, 154, 145, 0
        .byte 123, 202, 203, 0
        .byte 209, 158, 151, 0
        .byte 98, 124, 144, 0
        .byte 127, 167, 201, 0
        .byte 171, 198, 216, 0
        .byte 200, 233, 252, 0
        .byte 137, 133, 111, 0
        .byte 107, 142, 173, 0
        .byte 56, 78, 99, 0
        .byte 166, 145, 131, 0
        .byte 194, 200, 186, 0
        .byte 168, 173, 159, 0
        .byte 152, 189, 219, 0
        .byte 130, 154, 168, 0
        .byte 211, 223, 231, 0
        .byte 87, 110, 129, 0
        .byte 232, 238, 243, 0
        .byte 154, 213, 216, 0
        .byte 83, 121, 153, 0
        .byte 99, 164, 199, 0
        .byte 92, 157, 160, 0
        .byte 128, 178, 197, 0
        .byte 30, 30, 44, 0
        .byte 166, 201, 229, 0
        .byte 94, 132, 163, 0
        .byte 159, 187, 206, 0
        .byte 162, 98, 93, 0
        .byte 201, 209, 197, 0
        .byte 178, 182, 167, 0
        .byte 73, 109, 141, 0
        .byte 189, 224, 248, 0
        .byte 218, 231, 222, 0
        .byte 60, 88, 114, 0
        .byte 186, 197, 203, 0
        .byte 145, 172, 192, 0
        .byte 209, 171, 162, 0
        .byte 194, 123, 116, 0
        .byte 110, 137, 156, 0
        .byte 187, 152, 141, 0
        .byte 234, 250, 255, 0
        .byte 145, 145, 126, 0
        .byte 191, 218, 235, 0
        .byte 118, 151, 181, 0
        .byte 121, 172, 178, 0
        .byte 49, 70, 92, 0
        .byte 143, 178, 207, 0
        .byte 159, 162, 146, 0
        .byte 41, 46, 62, 0
        .byte 180, 209, 229, 0
        .byte 200, 211, 217, 0
        .byte 131, 160, 184, 0
        .byte 183, 190, 181, 0
        .byte 69, 135, 170, 0
        .endasset
        .asset bar_isinglass, tiles, file="art/bars/isinglass.png", palette=bar_isinglass_colors
        .asset bar_blancmange_colors, palette
        .byte 0, 0, 0, 0
        .byte 255, 214, 222, 0
        .byte 20, 16, 28, 0
        .byte 94, 158, 98, 0
        .byte 255, 128, 160, 0
        .byte 105, 75, 84, 0
        .byte 175, 211, 157, 0
        .byte 165, 116, 127, 0
        .byte 140, 158, 175, 0
        .byte 230, 173, 184, 0
        .byte 74, 122, 81, 0
        .byte 202, 220, 244, 0
        .byte 255, 250, 242, 0
        .byte 145, 156, 127, 0
        .byte 113, 130, 148, 0
        .byte 162, 187, 213, 0
        .byte 206, 151, 163, 0
        .byte 121, 131, 98, 0
        .byte 213, 226, 204, 0
        .byte 136, 192, 116, 0
        .byte 134, 94, 103, 0
        .byte 178, 172, 167, 0
        .byte 194, 192, 185, 0
        .byte 252, 190, 203, 0
        .byte 192, 203, 219, 0
        .byte 130, 142, 116, 0
        .byte 174, 127, 137, 0
        .byte 156, 185, 152, 0
        .byte 249, 233, 234, 0
        .byte 87, 146, 92, 0
        .byte 112, 109, 83, 0
        .byte 219, 210, 207, 0
        .byte 255, 149, 175, 0
        .byte 226, 225, 238, 0
        .byte 112, 171, 111, 0
        .byte 192, 232, 160, 0
        .byte 132, 137, 149, 0
        .byte 151, 109, 119, 0
        .byte 153, 205, 129, 0
        .byte 72, 69, 77, 0
        .byte 219, 162, 173, 0
        .byte 175, 183, 189, 0
        .byte 65, 106, 73, 0
        .byte 157, 168, 179, 0
        .byte 236, 231, 224, 0
        .byte 220, 189, 202, 0
        .byte 103, 165, 105, 0
        .byte 197, 184, 181, 0
        .byte 140, 102, 112, 0
        .byte 133, 180, 132, 0
        .byte 179, 193, 171, 0
        .byte 243, 178, 191, 0
        .byte 147, 166, 141, 0
        .byte 123, 85, 94, 0
        .byte 152, 146, 147, 0
        .byte 81, 134, 87, 0
        .byte 121, 153, 117, 0
        .byte 87, 61, 72, 0
        .byte 192, 134, 147, 0
        .byte 198, 172, 165, 0
        .byte 254, 204, 215, 0
        .byte 241, 185, 196, 0
        .byte 204, 203, 198, 0
        .byte 228, 222, 218, 0
        .endasset
        .asset bar_blancmange, tiles, file="art/bars/blancmange.png", palette=bar_blancmange_colors
        .asset bar_skin_yard_colors, palette
        .byte 0, 0, 0, 0
        .byte 33, 28, 29, 0
        .byte 255, 255, 253, 0
        .byte 223, 173, 48, 0
        .byte 159, 179, 185, 0
        .byte 122, 111, 91, 0
        .byte 246, 212, 150, 0
        .byte 159, 48, 42, 0
        .byte 214, 142, 120, 0
        .byte 163, 129, 37, 0
        .byte 196, 216, 221, 0
        .byte 59, 66, 75, 0
        .byte 201, 97, 96, 0
        .byte 128, 131, 127, 0
        .byte 229, 179, 99, 0
        .byte 104, 85, 47, 0
        .byte 242, 239, 207, 0
        .byte 200, 186, 146, 0
        .byte 169, 129, 88, 0
        .byte 86, 95, 105, 0
        .byte 223, 213, 175, 0
        .byte 12, 11, 18, 0
        .byte 168, 160, 144, 0
        .byte 125, 101, 49, 0
        .byte 60, 51, 44, 0
        .byte 193, 143, 81, 0
        .byte 113, 116, 115, 0
        .byte 192, 197, 177, 0
        .byte 231, 161, 75, 0
        .byte 139, 146, 149, 0
        .byte 87, 77, 63, 0
        .byte 192, 151, 41, 0
        .byte 153, 139, 109, 0
        .byte 190, 151, 104, 0
        .byte 207, 112, 113, 0
        .byte 140, 108, 71, 0
        .byte 249, 225, 168, 0
        .byte 246, 248, 228, 0
        .byte 173, 60, 54, 0
        .byte 206, 171, 126, 0
        .byte 141, 127, 101, 0
        .byte 185, 79, 75, 0
        .byte 38, 35, 36, 0
        .byte 215, 201, 156, 0
        .byte 189, 180, 160, 0
        .byte 248, 192, 120, 0
        .byte 71, 62, 52, 0
        .byte 116, 100, 79, 0
        .byte 75, 82, 91, 0
        .byte 169, 191, 198, 0
        .byte 180, 130, 69, 0
        .byte 229, 227, 197, 0
        .byte 161, 150, 119, 0
        .byte 21, 18, 26, 0
        .byte 150, 162, 164, 0
        .byte 99, 90, 74, 0
        .byte 183, 171, 143, 0
        .byte 178, 141, 44, 0
        .byte 215, 214, 206, 0
        .byte 50, 43, 37, 0
        .byte 154, 119, 38, 0
        .byte 204, 161, 45, 0
        .byte 44, 49, 59, 0
        .byte 236, 227, 185, 0
        .endasset
        .asset bar_skin_yard, tiles, file="art/bars/skin_yard.png", palette=bar_skin_yard_colors
        .asset bar_set_point_colors, palette
        .byte 0, 0, 0, 0
        .byte 28, 31, 32, 0
        .byte 243, 243, 232, 0
        .byte 122, 195, 51, 0
        .byte 247, 77, 62, 0
        .byte 158, 164, 158, 0
        .byte 84, 93, 90, 0
        .byte 145, 41, 35, 0
        .byte 163, 126, 50, 0
        .byte 69, 133, 31, 0
        .byte 207, 169, 67, 0
        .byte 194, 202, 194, 0
        .byte 130, 139, 124, 0
        .byte 161, 205, 104, 0
        .byte 53, 59, 57, 0
        .byte 117, 95, 39, 0
        .byte 231, 250, 183, 0
        .byte 55, 95, 26, 0
        .byte 153, 225, 63, 0
        .byte 177, 167, 111, 0
        .byte 101, 41, 41, 0
        .byte 186, 190, 155, 0
        .byte 36, 56, 16, 0
        .byte 191, 54, 46, 0
        .byte 102, 167, 43, 0
        .byte 231, 216, 176, 0
        .byte 142, 150, 145, 0
        .byte 105, 117, 110, 0
        .byte 193, 153, 65, 0
        .byte 132, 120, 50, 0
        .byte 118, 120, 98, 0
        .byte 230, 234, 210, 0
        .byte 36, 41, 41, 0
        .byte 147, 59, 54, 0
        .byte 176, 176, 143, 0
        .byte 73, 81, 78, 0
        .byte 160, 151, 57, 0
        .byte 135, 209, 56, 0
        .byte 67, 33, 47, 0
        .byte 156, 160, 129, 0
        .byte 177, 184, 177, 0
        .byte 123, 50, 45, 0
        .byte 99, 98, 78, 0
        .byte 150, 139, 91, 0
        .byte 246, 255, 200, 0
        .byte 176, 140, 66, 0
        .byte 67, 55, 37, 0
        .byte 9, 12, 26, 0
        .byte 115, 128, 119, 0
        .byte 171, 197, 139, 0
        .byte 111, 181, 45, 0
        .byte 132, 160, 109, 0
        .byte 94, 104, 100, 0
        .byte 44, 50, 48, 0
        .byte 12, 16, 36, 0
        .byte 89, 155, 37, 0
        .byte 228, 73, 62, 0
        .byte 62, 70, 67, 0
        .byte 190, 179, 122, 0
        .byte 147, 134, 53, 0
        .byte 72, 94, 33, 0
        .byte 138, 107, 44, 0
        .byte 202, 209, 201, 0
        .byte 171, 53, 44, 0
        .endasset
        .asset bar_set_point, tiles, file="art/bars/set_point.png", palette=bar_set_point_colors
        .asset bar_meniscus_colors, palette
        .byte 0, 0, 0, 0
        .byte 227, 129, 62, 0
        .byte 32, 21, 16, 0
        .byte 207, 254, 252, 0
        .byte 53, 173, 180, 0
        .byte 104, 86, 105, 0
        .byte 247, 205, 164, 0
        .byte 155, 149, 149, 0
        .byte 102, 207, 207, 0
        .byte 169, 92, 43, 0
        .byte 93, 62, 41, 0
        .byte 52, 119, 129, 0
        .byte 215, 197, 181, 0
        .byte 59, 58, 91, 0
        .byte 154, 130, 99, 0
        .byte 255, 255, 178, 0
        .byte 102, 124, 140, 0
        .byte 100, 163, 183, 0
        .byte 32, 80, 117, 0
        .byte 225, 173, 150, 0
        .byte 217, 116, 48, 0
        .byte 236, 217, 197, 0
        .byte 132, 95, 63, 0
        .byte 178, 235, 232, 0
        .byte 71, 191, 197, 0
        .byte 197, 130, 114, 0
        .byte 165, 184, 187, 0
        .byte 80, 73, 99, 0
        .byte 76, 140, 172, 0
        .byte 136, 102, 108, 0
        .byte 231, 199, 162, 0
        .byte 61, 41, 29, 0
        .byte 251, 251, 240, 0
        .byte 116, 88, 74, 0
        .byte 148, 124, 126, 0
        .byte 181, 150, 131, 0
        .byte 64, 124, 158, 0
        .byte 182, 130, 78, 0
        .byte 62, 96, 121, 0
        .byte 49, 44, 51, 0
        .byte 73, 150, 156, 0
        .byte 114, 138, 152, 0
        .byte 128, 192, 209, 0
        .byte 216, 192, 144, 0
        .byte 103, 109, 122, 0
        .byte 47, 145, 156, 0
        .byte 230, 218, 158, 0
        .byte 165, 113, 77, 0
        .byte 188, 168, 157, 0
        .byte 253, 232, 212, 0
        .byte 203, 142, 83, 0
        .byte 109, 73, 48, 0
        .byte 223, 143, 117, 0
        .byte 80, 216, 208, 0
        .byte 171, 118, 113, 0
        .byte 86, 74, 74, 0
        .byte 166, 142, 105, 0
        .byte 55, 111, 146, 0
        .byte 199, 175, 131, 0
        .byte 177, 130, 121, 0
        .byte 99, 97, 90, 0
        .byte 181, 215, 215, 0
        .byte 43, 95, 132, 0
        .byte 27, 60, 81, 0
        .endasset
        .asset bar_meniscus, tiles, file="art/bars/meniscus.png", palette=bar_meniscus_colors
        .asset bar_surface_tension_colors, palette
        .byte 0, 0, 0, 0
        .byte 16, 25, 32, 0
        .byte 245, 241, 220, 0
        .byte 225, 125, 60, 0
        .byte 36, 161, 137, 0
        .byte 99, 74, 104, 0
        .byte 255, 128, 170, 0
        .byte 71, 233, 223, 0
        .byte 146, 204, 103, 0
        .byte 119, 58, 23, 0
        .byte 41, 82, 92, 0
        .byte 148, 142, 131, 0
        .byte 205, 198, 177, 0
        .byte 177, 88, 37, 0
        .byte 78, 118, 91, 0
        .byte 91, 190, 186, 0
        .byte 225, 161, 89, 0
        .byte 223, 86, 136, 0
        .byte 202, 247, 158, 0
        .byte 176, 130, 79, 0
        .byte 255, 170, 199, 0
        .byte 61, 56, 56, 0
        .byte 55, 114, 124, 0
        .byte 87, 78, 72, 0
        .byte 87, 146, 149, 0
        .byte 174, 168, 151, 0
        .byte 126, 112, 98, 0
        .byte 80, 69, 95, 0
        .byte 218, 229, 200, 0
        .byte 100, 147, 102, 0
        .byte 51, 27, 15, 0
        .byte 251, 212, 178, 0
        .byte 228, 177, 143, 0
        .byte 214, 144, 82, 0
        .byte 58, 176, 170, 0
        .byte 215, 153, 115, 0
        .byte 142, 87, 57, 0
        .byte 110, 122, 122, 0
        .byte 59, 93, 84, 0
        .byte 133, 188, 99, 0
        .byte 142, 74, 34, 0
        .byte 48, 232, 192, 0
        .byte 199, 102, 48, 0
        .byte 114, 234, 228, 0
        .byte 23, 38, 48, 0
        .byte 111, 166, 154, 0
        .byte 137, 79, 117, 0
        .byte 60, 65, 82, 0
        .byte 187, 229, 148, 0
        .byte 86, 107, 105, 0
        .byte 99, 64, 45, 0
        .byte 31, 52, 64, 0
        .byte 69, 138, 145, 0
        .byte 58, 100, 111, 0
        .byte 70, 123, 129, 0
        .byte 199, 87, 131, 0
        .byte 62, 159, 162, 0
        .byte 110, 93, 82, 0
        .byte 46, 192, 188, 0
        .byte 151, 108, 73, 0
        .byte 84, 217, 206, 0
        .byte 86, 46, 24, 0
        .byte 39, 64, 76, 0
        .byte 46, 222, 214, 0
        .endasset
        .asset bar_surface_tension, tiles, file="art/bars/surface_tension.png", palette=bar_surface_tension_colors
        .asset bar_slack_colors, palette
        .byte 0, 0, 0, 0
        .byte 76, 49, 32, 0
        .byte 255, 255, 251, 0
        .byte 218, 153, 92, 0
        .byte 113, 125, 104, 0
        .byte 255, 227, 161, 0
        .byte 173, 73, 50, 0
        .byte 184, 179, 168, 0
        .byte 169, 132, 51, 0
        .byte 222, 219, 207, 0
        .byte 34, 22, 16, 0
        .byte 116, 81, 51, 0
        .byte 168, 147, 128, 0
        .byte 246, 196, 128, 0
        .byte 255, 246, 197, 0
        .byte 163, 123, 81, 0
        .byte 210, 179, 125, 0
        .byte 67, 64, 72, 0
        .byte 139, 98, 59, 0
        .byte 140, 62, 44, 0
        .byte 198, 141, 87, 0
        .byte 208, 195, 179, 0
        .byte 143, 136, 130, 0
        .byte 191, 156, 109, 0
        .byte 159, 109, 64, 0
        .byte 72, 90, 59, 0
        .byte 50, 32, 23, 0
        .byte 238, 207, 147, 0
        .byte 99, 67, 41, 0
        .byte 164, 160, 154, 0
        .byte 218, 169, 67, 0
        .byte 142, 113, 79, 0
        .byte 48, 61, 42, 0
        .byte 182, 169, 138, 0
        .byte 214, 176, 159, 0
        .byte 169, 118, 69, 0
        .byte 255, 251, 224, 0
        .byte 236, 176, 106, 0
        .byte 158, 67, 46, 0
        .byte 155, 132, 102, 0
        .byte 200, 136, 56, 0
        .byte 123, 97, 67, 0
        .byte 227, 195, 137, 0
        .byte 255, 237, 170, 0
        .byte 87, 58, 36, 0
        .byte 172, 143, 104, 0
        .byte 174, 87, 62, 0
        .byte 192, 178, 146, 0
        .byte 127, 88, 55, 0
        .byte 207, 166, 113, 0
        .byte 203, 151, 95, 0
        .byte 250, 206, 139, 0
        .byte 179, 126, 75, 0
        .byte 108, 74, 45, 0
        .byte 68, 66, 48, 0
        .byte 238, 188, 121, 0
        .byte 106, 114, 92, 0
        .byte 202, 188, 153, 0
        .byte 64, 41, 27, 0
        .byte 145, 96, 56, 0
        .byte 122, 132, 116, 0
        .byte 95, 77, 55, 0
        .byte 250, 217, 153, 0
        .byte 193, 127, 74, 0
        .endasset
        .asset bar_slack, tiles, file="art/bars/slack.png", palette=bar_slack_colors
        .asset bar_runnel_colors, palette
        .byte 0, 0, 0, 0
        .byte 15, 29, 27, 0
        .byte 237, 246, 244, 0
        .byte 184, 161, 69, 0
        .byte 49, 105, 129, 0
        .byte 93, 206, 154, 0
        .byte 141, 74, 32, 0
        .byte 233, 202, 177, 0
        .byte 107, 156, 127, 0
        .byte 165, 247, 187, 0
        .byte 43, 79, 67, 0
        .byte 160, 240, 112, 0
        .byte 65, 167, 122, 0
        .byte 227, 122, 51, 0
        .byte 145, 109, 65, 0
        .byte 111, 169, 83, 0
        .byte 85, 46, 24, 0
        .byte 172, 242, 249, 0
        .byte 162, 182, 167, 0
        .byte 84, 105, 93, 0
        .byte 60, 119, 92, 0
        .byte 193, 213, 191, 0
        .byte 70, 133, 158, 0
        .byte 91, 130, 108, 0
        .byte 104, 176, 138, 0
        .byte 101, 80, 47, 0
        .byte 29, 56, 48, 0
        .byte 42, 88, 109, 0
        .byte 181, 96, 41, 0
        .byte 144, 226, 169, 0
        .byte 227, 226, 217, 0
        .byte 120, 90, 54, 0
        .byte 163, 141, 56, 0
        .byte 126, 157, 112, 0
        .byte 76, 142, 108, 0
        .byte 54, 49, 35, 0
        .byte 161, 143, 106, 0
        .byte 129, 202, 158, 0
        .byte 152, 166, 154, 0
        .byte 78, 183, 135, 0
        .byte 52, 106, 83, 0
        .byte 22, 83, 64, 0
        .byte 70, 87, 76, 0
        .byte 90, 156, 118, 0
        .byte 190, 108, 55, 0
        .byte 30, 60, 71, 0
        .byte 169, 203, 182, 0
        .byte 135, 184, 153, 0
        .byte 198, 230, 211, 0
        .byte 45, 91, 74, 0
        .byte 121, 64, 29, 0
        .byte 68, 131, 101, 0
        .byte 66, 63, 71, 0
        .byte 137, 120, 50, 0
        .byte 233, 250, 221, 0
        .byte 137, 147, 135, 0
        .byte 115, 133, 123, 0
        .byte 23, 44, 36, 0
        .byte 210, 217, 205, 0
        .byte 66, 67, 40, 0
        .byte 114, 191, 143, 0
        .byte 160, 86, 38, 0
        .byte 57, 121, 148, 0
        .byte 36, 67, 57, 0
        .endasset
        .asset bar_runnel, tiles, file="art/bars/runnel.png", palette=bar_runnel_colors
        .asset bar_loose_ends_colors, palette
        .byte 0, 0, 0, 0
        .byte 42, 36, 31, 0
        .byte 255, 255, 213, 0
        .byte 51, 142, 155, 0
        .byte 242, 147, 63, 0
        .byte 177, 54, 46, 0
        .byte 112, 240, 176, 0
        .byte 89, 61, 121, 0
        .byte 164, 156, 142, 0
        .byte 129, 113, 83, 0
        .byte 67, 69, 48, 0
        .byte 123, 110, 145, 0
        .byte 77, 107, 113, 0
        .byte 171, 218, 140, 0
        .byte 200, 175, 87, 0
        .byte 159, 187, 193, 0
        .byte 136, 174, 111, 0
        .byte 131, 41, 37, 0
        .byte 120, 76, 49, 0
        .byte 200, 130, 57, 0
        .byte 108, 176, 184, 0
        .byte 34, 42, 55, 0
        .byte 209, 193, 164, 0
        .byte 69, 94, 100, 0
        .byte 82, 167, 125, 0
        .byte 167, 143, 104, 0
        .byte 127, 154, 158, 0
        .byte 141, 93, 64, 0
        .byte 90, 119, 123, 0
        .byte 232, 238, 230, 0
        .byte 74, 49, 104, 0
        .byte 192, 159, 61, 0
        .byte 255, 239, 189, 0
        .byte 154, 197, 126, 0
        .byte 52, 50, 42, 0
        .byte 60, 78, 87, 0
        .byte 125, 124, 111, 0
        .byte 105, 88, 130, 0
        .byte 14, 20, 43, 0
        .byte 109, 96, 72, 0
        .byte 160, 116, 54, 0
        .byte 112, 144, 91, 0
        .byte 99, 58, 37, 0
        .byte 44, 130, 143, 0
        .byte 158, 176, 184, 0
        .byte 116, 107, 73, 0
        .byte 132, 52, 46, 0
        .byte 215, 178, 67, 0
        .byte 193, 137, 80, 0
        .byte 218, 216, 204, 0
        .byte 183, 174, 153, 0
        .byte 89, 85, 61, 0
        .byte 144, 140, 125, 0
        .byte 180, 164, 125, 0
        .byte 80, 46, 31, 0
        .byte 158, 114, 89, 0
        .byte 25, 23, 25, 0
        .byte 177, 144, 55, 0
        .byte 47, 63, 70, 0
        .byte 107, 105, 94, 0
        .byte 159, 160, 172, 0
        .byte 93, 78, 40, 0
        .byte 150, 130, 89, 0
        .byte 111, 135, 136, 0
        .endasset
        .asset bar_loose_ends, tiles, file="art/bars/loose_ends.png", palette=bar_loose_ends_colors
        .asset bar_undertow_colors, palette
        .byte 0, 0, 0, 0
        .byte 22, 20, 60, 0
        .byte 254, 254, 241, 0
        .byte 135, 105, 212, 0
        .byte 206, 202, 125, 0
        .byte 127, 209, 227, 0
        .byte 48, 160, 136, 0
        .byte 236, 161, 226, 0
        .byte 78, 65, 99, 0
        .byte 152, 142, 117, 0
        .byte 255, 255, 145, 0
        .byte 178, 177, 185, 0
        .byte 79, 71, 163, 0
        .byte 100, 158, 186, 0
        .byte 170, 143, 234, 0
        .byte 40, 35, 95, 0
        .byte 215, 201, 247, 0
        .byte 109, 116, 153, 0
        .byte 46, 117, 122, 0
        .byte 131, 242, 241, 0
        .byte 180, 127, 196, 0
        .byte 139, 129, 81, 0
        .byte 125, 92, 155, 0
        .byte 208, 128, 255, 0
        .byte 61, 80, 128, 0
        .byte 46, 42, 52, 0
        .byte 56, 57, 111, 0
        .byte 68, 60, 143, 0
        .byte 225, 225, 216, 0
        .byte 115, 103, 108, 0
        .byte 134, 130, 162, 0
        .byte 145, 105, 176, 0
        .byte 117, 115, 183, 0
        .byte 214, 153, 219, 0
        .byte 118, 187, 211, 0
        .byte 157, 149, 201, 0
        .byte 87, 156, 157, 0
        .byte 93, 80, 182, 0
        .byte 48, 43, 106, 0
        .byte 32, 27, 79, 0
        .byte 153, 122, 227, 0
        .byte 108, 99, 167, 0
        .byte 67, 175, 147, 0
        .byte 240, 234, 253, 0
        .byte 19, 16, 46, 0
        .byte 57, 120, 136, 0
        .byte 89, 134, 170, 0
        .byte 81, 71, 130, 0
        .byte 238, 237, 137, 0
        .byte 168, 164, 207, 0
        .byte 89, 82, 144, 0
        .byte 159, 158, 171, 0
        .byte 118, 80, 115, 0
        .byte 135, 221, 237, 0
        .byte 62, 55, 127, 0
        .byte 117, 109, 172, 0
        .byte 48, 93, 119, 0
        .byte 49, 146, 134, 0
        .byte 97, 88, 160, 0
        .byte 106, 96, 189, 0
        .byte 53, 47, 118, 0
        .byte 81, 102, 150, 0
        .byte 149, 122, 184, 0
        .byte 47, 43, 92, 0
        .endasset
        .asset bar_undertow, tiles, file="art/bars/undertow.png", palette=bar_undertow_colors
        .asset bar_agar_colors, palette
        .byte 0, 0, 0, 0
        .byte 121, 52, 91, 0
        .byte 239, 234, 225, 0
        .byte 144, 206, 79, 0
        .byte 218, 125, 178, 0
        .byte 17, 14, 24, 0
        .byte 250, 194, 146, 0
        .byte 73, 115, 36, 0
        .byte 146, 141, 92, 0
        .byte 200, 73, 144, 0
        .byte 252, 175, 208, 0
        .byte 176, 183, 136, 0
        .byte 201, 247, 128, 0
        .byte 44, 62, 30, 0
        .byte 118, 168, 66, 0
        .byte 204, 200, 194, 0
        .byte 89, 34, 67, 0
        .byte 212, 149, 127, 0
        .byte 180, 99, 146, 0
        .byte 120, 98, 85, 0
        .byte 190, 177, 179, 0
        .byte 253, 173, 152, 0
        .byte 166, 180, 94, 0
        .byte 68, 65, 72, 0
        .byte 154, 79, 125, 0
        .byte 177, 155, 160, 0
        .byte 189, 202, 117, 0
        .byte 162, 232, 89, 0
        .byte 215, 236, 149, 0
        .byte 196, 110, 159, 0
        .byte 212, 174, 160, 0
        .byte 225, 159, 189, 0
        .byte 233, 228, 219, 0
        .byte 136, 160, 85, 0
        .byte 223, 213, 211, 0
        .byte 186, 198, 162, 0
        .byte 146, 126, 135, 0
        .byte 101, 81, 88, 0
        .byte 119, 135, 75, 0
        .byte 128, 90, 110, 0
        .byte 64, 100, 33, 0
        .byte 231, 129, 148, 0
        .byte 239, 207, 167, 0
        .byte 106, 42, 80, 0
        .byte 213, 176, 122, 0
        .byte 177, 115, 121, 0
        .byte 152, 162, 127, 0
        .byte 168, 57, 120, 0
        .byte 143, 69, 114, 0
        .byte 95, 156, 41, 0
        .byte 217, 146, 184, 0
        .byte 168, 89, 136, 0
        .byte 62, 26, 53, 0
        .byte 234, 172, 202, 0
        .byte 95, 86, 62, 0
        .byte 192, 133, 167, 0
        .byte 125, 179, 69, 0
        .byte 140, 113, 95, 0
        .byte 179, 141, 133, 0
        .byte 158, 186, 120, 0
        .byte 134, 60, 101, 0
        .byte 254, 156, 193, 0
        .byte 226, 221, 138, 0
        .byte 175, 222, 106, 0
        .endasset
        .asset bar_agar, tiles, file="art/bars/agar.png", palette=bar_agar_colors
        .asset bar_the_dish_colors, palette
        .byte 0, 0, 0, 0
        .byte 178, 152, 189, 0
        .byte 23, 15, 36, 0
        .byte 251, 246, 255, 0
        .byte 114, 73, 104, 0
        .byte 178, 234, 115, 0
        .byte 123, 150, 93, 0
        .byte 214, 193, 247, 0
        .byte 255, 234, 159, 0
        .byte 52, 36, 64, 0
        .byte 189, 170, 130, 0
        .byte 159, 108, 141, 0
        .byte 185, 197, 172, 0
        .byte 237, 164, 209, 0
        .byte 78, 87, 70, 0
        .byte 229, 247, 207, 0
        .byte 149, 187, 106, 0
        .byte 195, 236, 147, 0
        .byte 194, 171, 232, 0
        .byte 239, 220, 246, 0
        .byte 139, 122, 104, 0
        .byte 146, 161, 130, 0
        .byte 112, 96, 121, 0
        .byte 180, 122, 161, 0
        .byte 86, 72, 100, 0
        .byte 217, 148, 193, 0
        .byte 187, 176, 172, 0
        .byte 31, 19, 45, 0
        .byte 142, 119, 154, 0
        .byte 220, 203, 230, 0
        .byte 171, 188, 151, 0
        .byte 195, 174, 206, 0
        .byte 115, 139, 89, 0
        .byte 159, 133, 172, 0
        .byte 215, 242, 182, 0
        .byte 247, 205, 228, 0
        .byte 227, 176, 212, 0
        .byte 238, 190, 188, 0
        .byte 227, 225, 212, 0
        .byte 136, 87, 123, 0
        .byte 185, 231, 131, 0
        .byte 162, 205, 112, 0
        .byte 93, 56, 84, 0
        .byte 201, 137, 178, 0
        .byte 128, 109, 137, 0
        .byte 168, 148, 121, 0
        .byte 100, 83, 110, 0
        .byte 181, 163, 140, 0
        .byte 65, 50, 79, 0
        .byte 192, 214, 162, 0
        .byte 185, 164, 198, 0
        .byte 249, 229, 183, 0
        .byte 206, 187, 216, 0
        .byte 244, 178, 213, 0
        .byte 168, 141, 180, 0
        .byte 208, 166, 203, 0
        .byte 174, 152, 210, 0
        .byte 152, 126, 164, 0
        .byte 207, 198, 192, 0
        .byte 147, 130, 115, 0
        .byte 136, 168, 100, 0
        .byte 38, 25, 55, 0
        .byte 228, 213, 235, 0
        .byte 248, 240, 255, 0
        .endasset
        .asset bar_the_dish, tiles, file="art/bars/the_dish.png", palette=bar_the_dish_colors
        .asset bar_mycel_colors, palette
        .byte 0, 0, 0, 0
        .byte 64, 48, 32, 0
        .byte 255, 255, 237, 0
        .byte 225, 159, 86, 0
        .byte 175, 76, 113, 0
        .byte 255, 234, 127, 0
        .byte 169, 165, 157, 0
        .byte 153, 130, 82, 0
        .byte 216, 206, 177, 0
        .byte 112, 77, 57, 0
        .byte 213, 92, 137, 0
        .byte 201, 186, 129, 0
        .byte 36, 27, 18, 0
        .byte 179, 157, 111, 0
        .byte 222, 174, 171, 0
        .byte 243, 244, 186, 0
        .byte 173, 109, 125, 0
        .byte 203, 141, 73, 0
        .byte 224, 135, 155, 0
        .byte 68, 65, 72, 0
        .byte 130, 50, 83, 0
        .byte 212, 161, 129, 0
        .byte 154, 168, 81, 0
        .byte 216, 240, 112, 0
        .byte 125, 125, 121, 0
        .byte 203, 193, 165, 0
        .byte 227, 225, 212, 0
        .byte 121, 105, 80, 0
        .byte 188, 140, 145, 0
        .byte 255, 222, 119, 0
        .byte 97, 55, 57, 0
        .byte 117, 100, 62, 0
        .byte 183, 174, 145, 0
        .byte 77, 58, 38, 0
        .byte 208, 198, 144, 0
        .byte 199, 171, 114, 0
        .byte 197, 81, 125, 0
        .byte 140, 138, 137, 0
        .byte 134, 87, 70, 0
        .byte 163, 112, 69, 0
        .byte 251, 243, 213, 0
        .byte 172, 140, 89, 0
        .byte 52, 38, 24, 0
        .byte 142, 124, 96, 0
        .byte 220, 215, 166, 0
        .byte 175, 164, 130, 0
        .byte 193, 155, 153, 0
        .byte 100, 87, 55, 0
        .byte 238, 203, 114, 0
        .byte 180, 84, 120, 0
        .byte 232, 222, 189, 0
        .byte 89, 69, 45, 0
        .byte 163, 151, 114, 0
        .byte 209, 200, 171, 0
        .byte 161, 139, 110, 0
        .byte 188, 118, 136, 0
        .byte 160, 71, 103, 0
        .byte 151, 59, 95, 0
        .byte 149, 138, 96, 0
        .byte 124, 63, 75, 0
        .byte 171, 129, 71, 0
        .byte 186, 151, 97, 0
        .byte 129, 116, 78, 0
        .byte 196, 185, 157, 0
        .endasset
        .asset bar_mycel, tiles, file="art/bars/mycel.png", palette=bar_mycel_colors
        .asset bar_petrichor_colors, palette
        .byte 0, 0, 0, 0
        .byte 36, 39, 34, 0
        .byte 255, 255, 235, 0
        .byte 94, 161, 84, 0
        .byte 203, 174, 177, 0
        .byte 183, 105, 64, 0
        .byte 58, 99, 58, 0
        .byte 103, 115, 132, 0
        .byte 121, 168, 171, 0
        .byte 177, 208, 216, 0
        .byte 118, 75, 52, 0
        .byte 163, 196, 133, 0
        .byte 166, 127, 140, 0
        .byte 216, 215, 178, 0
        .byte 57, 64, 75, 0
        .byte 105, 130, 86, 0
        .byte 120, 92, 102, 0
        .byte 147, 141, 120, 0
        .byte 166, 176, 184, 0
        .byte 168, 161, 134, 0
        .byte 127, 118, 104, 0
        .byte 82, 89, 77, 0
        .byte 129, 139, 153, 0
        .byte 222, 224, 210, 0
        .byte 183, 209, 154, 0
        .byte 43, 79, 48, 0
        .byte 192, 176, 216, 0
        .byte 181, 125, 88, 0
        .byte 221, 191, 182, 0
        .byte 148, 180, 119, 0
        .byte 180, 153, 159, 0
        .byte 178, 187, 191, 0
        .byte 48, 53, 44, 0
        .byte 86, 117, 89, 0
        .byte 71, 119, 66, 0
        .byte 116, 141, 131, 0
        .byte 82, 141, 73, 0
        .byte 180, 172, 144, 0
        .byte 227, 236, 236, 0
        .byte 136, 156, 142, 0
        .byte 65, 78, 65, 0
        .byte 106, 104, 90, 0
        .byte 155, 164, 175, 0
        .byte 210, 221, 222, 0
        .byte 102, 126, 109, 0
        .byte 194, 187, 156, 0
        .byte 87, 98, 112, 0
        .byte 164, 195, 209, 0
        .byte 138, 132, 114, 0
        .byte 157, 151, 127, 0
        .byte 72, 103, 75, 0
        .byte 117, 143, 95, 0
        .byte 154, 107, 126, 0
        .byte 130, 164, 107, 0
        .byte 139, 97, 114, 0
        .byte 168, 183, 170, 0
        .byte 116, 128, 143, 0
        .byte 140, 151, 162, 0
        .byte 25, 27, 24, 0
        .byte 57, 63, 53, 0
        .byte 152, 166, 159, 0
        .byte 114, 158, 154, 0
        .byte 196, 204, 208, 0
        .byte 68, 75, 85, 0
        .endasset
        .asset bar_petrichor, tiles, file="art/bars/petrichor.png", palette=bar_petrichor_colors
        .asset bar_the_dregs_colors, palette
        .byte 0, 0, 0, 0
        .byte 39, 20, 15, 0
        .byte 237, 236, 228, 0
        .byte 164, 156, 57, 0
        .byte 153, 68, 36, 0
        .byte 201, 178, 156, 0
        .byte 117, 90, 80, 0
        .byte 200, 224, 64, 0
        .byte 188, 119, 102, 0
        .byte 76, 73, 27, 0
        .byte 154, 83, 44, 0
        .byte 234, 168, 69, 0
        .byte 200, 101, 53, 0
        .byte 96, 35, 22, 0
        .byte 141, 130, 119, 0
        .byte 121, 73, 53, 0
        .byte 240, 229, 189, 0
        .byte 169, 162, 156, 0
        .byte 99, 105, 44, 0
        .byte 154, 89, 79, 0
        .byte 222, 148, 101, 0
        .byte 255, 179, 160, 0
        .byte 63, 44, 38, 0
        .byte 86, 67, 60, 0
        .byte 205, 126, 82, 0
        .byte 181, 144, 116, 0
        .byte 183, 181, 72, 0
        .byte 171, 82, 44, 0
        .byte 173, 117, 51, 0
        .byte 115, 44, 26, 0
        .byte 130, 114, 105, 0
        .byte 148, 136, 52, 0
        .byte 148, 116, 103, 0
        .byte 84, 42, 26, 0
        .byte 69, 33, 22, 0
        .byte 122, 114, 64, 0
        .byte 231, 168, 127, 0
        .byte 137, 87, 61, 0
        .byte 139, 77, 40, 0
        .byte 182, 93, 50, 0
        .byte 205, 125, 107, 0
        .byte 193, 140, 58, 0
        .byte 52, 52, 22, 0
        .byte 155, 73, 60, 0
        .byte 123, 95, 35, 0
        .byte 26, 13, 10, 0
        .byte 86, 90, 29, 0
        .byte 182, 160, 135, 0
        .byte 98, 80, 73, 0
        .byte 71, 56, 51, 0
        .byte 106, 57, 31, 0
        .byte 212, 187, 165, 0
        .byte 126, 67, 36, 0
        .byte 166, 113, 96, 0
        .byte 161, 135, 123, 0
        .byte 52, 26, 19, 0
        .byte 183, 103, 85, 0
        .byte 135, 50, 29, 0
        .byte 128, 103, 92, 0
        .byte 114, 117, 84, 0
        .byte 205, 163, 136, 0
        .byte 150, 104, 87, 0
        .byte 194, 110, 65, 0
        .byte 152, 111, 46, 0
        .endasset
        .asset bar_the_dregs, tiles, file="art/bars/the_dregs.png", palette=bar_the_dregs_colors
        .asset bar_scumline_colors, palette
        .byte 0, 0, 0, 0
        .byte 29, 31, 20, 0
        .byte 248, 245, 221, 0
        .byte 252, 84, 50, 0
        .byte 108, 153, 152, 0
        .byte 224, 224, 80, 0
        .byte 87, 92, 58, 0
        .byte 128, 217, 226, 0
        .byte 201, 194, 163, 0
        .byte 161, 161, 66, 0
        .byte 179, 63, 39, 0
        .byte 204, 126, 110, 0
        .byte 83, 46, 29, 0
        .byte 252, 144, 69, 0
        .byte 85, 96, 99, 0
        .byte 148, 178, 192, 0
        .byte 68, 70, 43, 0
        .byte 138, 138, 77, 0
        .byte 179, 168, 138, 0
        .byte 158, 115, 64, 0
        .byte 233, 233, 168, 0
        .byte 188, 188, 90, 0
        .byte 215, 214, 206, 0
        .byte 125, 125, 69, 0
        .byte 201, 142, 67, 0
        .byte 40, 42, 26, 0
        .byte 130, 83, 50, 0
        .byte 197, 156, 101, 0
        .byte 103, 63, 40, 0
        .byte 186, 84, 55, 0
        .byte 162, 164, 98, 0
        .byte 163, 162, 165, 0
        .byte 204, 204, 107, 0
        .byte 77, 82, 80, 0
        .byte 93, 130, 140, 0
        .byte 136, 59, 37, 0
        .byte 129, 163, 178, 0
        .byte 111, 114, 70, 0
        .byte 146, 146, 110, 0
        .byte 48, 28, 22, 0
        .byte 156, 135, 55, 0
        .byte 146, 149, 87, 0
        .byte 106, 89, 80, 0
        .byte 118, 114, 56, 0
        .byte 77, 80, 49, 0
        .byte 177, 139, 87, 0
        .byte 224, 111, 58, 0
        .byte 187, 182, 153, 0
        .byte 58, 60, 37, 0
        .byte 123, 124, 106, 0
        .byte 185, 186, 127, 0
        .byte 229, 159, 73, 0
        .byte 126, 200, 215, 0
        .byte 194, 68, 43, 0
        .byte 130, 169, 157, 0
        .byte 17, 19, 15, 0
        .byte 48, 50, 31, 0
        .byte 177, 177, 79, 0
        .byte 231, 83, 49, 0
        .byte 164, 80, 47, 0
        .byte 97, 100, 65, 0
        .byte 124, 138, 142, 0
        .byte 160, 154, 135, 0
        .byte 136, 191, 180, 0
        .endasset
        .asset bar_scumline, tiles, file="art/bars/scumline.png", palette=bar_scumline_colors

; ---- People: colors, face and seated for each, in the order of the numbers below

FACE_MARMALADE = 0
        .asset marmalade_colors, palette
        .byte 0, 0, 0, 0
        .byte 178, 58, 79, 0
        .byte 253, 253, 247, 0
        .byte 49, 26, 25, 0
        .byte 245, 186, 111, 0
        .byte 159, 149, 144, 0
        .byte 227, 133, 47, 0
        .byte 117, 61, 28, 0
        .byte 154, 89, 41, 0
        .byte 254, 228, 184, 0
        .byte 203, 116, 118, 0
        .byte 203, 109, 36, 0
        .byte 193, 178, 168, 0
        .byte 142, 119, 102, 0
        .byte 236, 155, 65, 0
        .byte 242, 232, 213, 0
        .endasset
        .asset marmalade_face, sprites, size=32, file="art/people/marmalade.png", palette=marmalade_colors
        .asset marmalade_seated, sprites, size=32, file="art/people/marmalade_seated.png", palette=marmalade_colors
FACE_RENNET = 1
        .asset rennet_colors, palette
        .byte 0, 0, 0, 0
        .byte 46, 68, 93, 0
        .byte 250, 247, 232, 0
        .byte 224, 184, 73, 0
        .byte 167, 170, 172, 0
        .byte 21, 30, 48, 0
        .byte 129, 127, 122, 0
        .byte 245, 224, 141, 0
        .byte 190, 176, 139, 0
        .byte 236, 226, 188, 0
        .byte 83, 77, 59, 0
        .byte 46, 46, 53, 0
        .byte 106, 100, 89, 0
        .byte 151, 149, 142, 0
        .byte 163, 144, 79, 0
        .byte 208, 197, 162, 0
        .endasset
        .asset rennet_face, sprites, size=32, file="art/people/rennet.png", palette=rennet_colors
        .asset rennet_seated, sprites, size=32, file="art/people/rennet_seated.png", palette=rennet_colors
FACE_DRIP = 2
        .asset drip_colors, palette
        .byte 0, 0, 0, 0
        .byte 116, 201, 241, 0
        .byte 43, 18, 30, 0
        .byte 225, 111, 66, 0
        .byte 57, 95, 122, 0
        .byte 249, 249, 238, 0
        .byte 100, 85, 62, 0
        .byte 167, 169, 169, 0
        .byte 82, 156, 202, 0
        .byte 192, 206, 208, 0
        .byte 35, 46, 61, 0
        .byte 138, 148, 151, 0
        .byte 196, 92, 53, 0
        .byte 121, 171, 201, 0
        .byte 84, 134, 166, 0
        .byte 143, 114, 75, 0
        .endasset
        .asset drip_face, sprites, size=32, file="art/people/drip.png", palette=drip_colors
        .asset drip_seated, sprites, size=32, file="art/people/drip_seated.png", palette=drip_colors
FACE_ASHLAR = 3
        .asset ashlar_colors, palette
        .byte 0, 0, 0, 0
        .byte 49, 34, 31, 0
        .byte 246, 241, 221, 0
        .byte 188, 147, 79, 0
        .byte 84, 132, 90, 0
        .byte 173, 201, 159, 0
        .byte 160, 49, 49, 0
        .byte 135, 178, 117, 0
        .byte 228, 191, 108, 0
        .byte 203, 167, 101, 0
        .byte 191, 119, 113, 0
        .byte 238, 210, 138, 0
        .byte 55, 67, 51, 0
        .byte 122, 100, 68, 0
        .byte 122, 164, 104, 0
        .byte 162, 143, 108, 0
        .endasset
        .asset ashlar_face, sprites, size=32, file="art/people/ashlar.png", palette=ashlar_colors
        .asset ashlar_seated, sprites, size=32, file="art/people/ashlar_seated.png", palette=ashlar_colors
FACE_GALANTINE = 4
        .asset galantine_colors, palette
        .byte 0, 0, 0, 0
        .byte 216, 200, 148, 0
        .byte 37, 19, 29, 0
        .byte 185, 88, 80, 0
        .byte 247, 245, 235, 0
        .byte 98, 51, 53, 0
        .byte 132, 106, 103, 0
        .byte 217, 128, 110, 0
        .byte 126, 34, 41, 0
        .byte 200, 109, 95, 0
        .byte 232, 194, 101, 0
        .byte 202, 189, 183, 0
        .byte 159, 69, 65, 0
        .byte 235, 201, 192, 0
        .byte 189, 173, 127, 0
        .byte 64, 27, 31, 0
        .endasset
        .asset galantine_face, sprites, size=32, file="art/people/galantine.png", palette=galantine_colors
        .asset galantine_seated, sprites, size=32, file="art/people/galantine_seated.png", palette=galantine_colors
FACE_TENPENNY = 5
        .asset tenpenny_colors, palette
        .byte 0, 0, 0, 0
        .byte 19, 27, 38, 0
        .byte 251, 251, 242, 0
        .byte 225, 127, 51, 0
        .byte 68, 171, 163, 0
        .byte 127, 72, 33, 0
        .byte 174, 204, 195, 0
        .byte 45, 96, 99, 0
        .byte 120, 150, 144, 0
        .byte 245, 187, 109, 0
        .byte 157, 129, 79, 0
        .byte 87, 199, 185, 0
        .byte 47, 139, 137, 0
        .byte 215, 243, 234, 0
        .byte 205, 111, 40, 0
        .byte 36, 58, 64, 0
        .endasset
        .asset tenpenny_face, sprites, size=32, file="art/people/tenpenny.png", palette=tenpenny_colors
        .asset tenpenny_seated, sprites, size=32, file="art/people/tenpenny_seated.png", palette=tenpenny_colors
FACE_RIPTIDE = 6
        .asset riptide_colors, palette
        .byte 0, 0, 0, 0
        .byte 20, 18, 33, 0
        .byte 210, 227, 250, 0
        .byte 225, 126, 51, 0
        .byte 81, 121, 198, 0
        .byte 165, 185, 215, 0
        .byte 107, 99, 117, 0
        .byte 106, 146, 213, 0
        .byte 51, 77, 143, 0
        .byte 194, 105, 39, 0
        .byte 40, 48, 82, 0
        .byte 96, 122, 172, 0
        .byte 160, 114, 94, 0
        .byte 247, 242, 229, 0
        .byte 245, 174, 125, 0
        .byte 60, 96, 173, 0
        .endasset
        .asset riptide_face, sprites, size=32, file="art/people/riptide.png", palette=riptide_colors
        .asset riptide_seated, sprites, size=32, file="art/people/riptide_seated.png", palette=riptide_colors
FACE_SPORE = 7
        .asset spore_colors, palette
        .byte 0, 0, 0, 0
        .byte 165, 217, 89, 0
        .byte 48, 25, 49, 0
        .byte 253, 235, 245, 0
        .byte 179, 97, 152, 0
        .byte 76, 123, 31, 0
        .byte 232, 132, 193, 0
        .byte 236, 248, 194, 0
        .byte 115, 66, 103, 0
        .byte 179, 174, 121, 0
        .byte 239, 157, 207, 0
        .byte 203, 107, 168, 0
        .byte 147, 196, 77, 0
        .byte 197, 228, 143, 0
        .byte 243, 223, 209, 0
        .byte 192, 137, 170, 0
        .endasset
        .asset spore_face, sprites, size=32, file="art/people/spore.png", palette=spore_colors
        .asset spore_seated, sprites, size=32, file="art/people/spore_seated.png", palette=spore_colors
FACE_CHORUS = 8
        .asset chorus_colors, palette
        .byte 0, 0, 0, 0
        .byte 46, 26, 38, 0
        .byte 250, 246, 235, 0
        .byte 161, 204, 80, 0
        .byte 213, 126, 182, 0
        .byte 128, 85, 116, 0
        .byte 189, 227, 111, 0
        .byte 196, 123, 93, 0
        .byte 104, 121, 64, 0
        .byte 156, 141, 144, 0
        .byte 236, 146, 202, 0
        .byte 225, 153, 121, 0
        .byte 94, 61, 70, 0
        .byte 184, 99, 157, 0
        .byte 147, 93, 76, 0
        .byte 226, 214, 211, 0
        .endasset
        .asset chorus_face, sprites, size=32, file="art/people/chorus.png", palette=chorus_colors
        .asset chorus_seated, sprites, size=32, file="art/people/chorus_seated.png", palette=chorus_colors
FACE_SCUTTLE = 9
        .asset scuttle_colors, palette
        .byte 0, 0, 0, 0
        .byte 71, 43, 36, 0
        .byte 249, 246, 226, 0
        .byte 255, 192, 32, 0
        .byte 161, 155, 147, 0
        .byte 140, 135, 58, 0
        .byte 203, 196, 102, 0
        .byte 191, 180, 78, 0
        .byte 121, 114, 89, 0
        .byte 42, 25, 28, 0
        .byte 103, 91, 40, 0
        .byte 189, 179, 168, 0
        .byte 235, 232, 190, 0
        .byte 161, 159, 90, 0
        .byte 85, 57, 47, 0
        .byte 171, 161, 65, 0
        .endasset
        .asset scuttle_face, sprites, size=32, file="art/people/scuttle.png", palette=scuttle_colors
        .asset scuttle_seated, sprites, size=32, file="art/people/scuttle_seated.png", palette=scuttle_colors
FACE_MADAM = 10
        .asset madam_colors, palette
        .byte 0, 0, 0, 0
        .byte 119, 207, 193, 0
        .byte 38, 27, 53, 0
        .byte 200, 141, 42, 0
        .byte 109, 64, 148, 0
        .byte 244, 107, 149, 0
        .byte 244, 234, 232, 0
        .byte 168, 116, 209, 0
        .byte 62, 46, 79, 0
        .byte 113, 179, 168, 0
        .byte 250, 178, 88, 0
        .byte 197, 50, 97, 0
        .byte 199, 177, 202, 0
        .byte 111, 78, 30, 0
        .byte 142, 93, 182, 0
        .byte 184, 116, 81, 0
        .endasset
        .asset madam_face, sprites, size=32, file="art/people/madam.png", palette=madam_colors
        .asset madam_seated, sprites, size=32, file="art/people/madam_seated.png", palette=madam_colors
FACE_TARE = 11
        .asset tare_colors, palette
        .byte 0, 0, 0, 0
        .byte 38, 38, 47, 0
        .byte 241, 243, 243, 0
        .byte 160, 169, 176, 0
        .byte 56, 112, 108, 0
        .byte 197, 204, 208, 0
        .byte 120, 123, 131, 0
        .byte 53, 55, 62, 0
        .byte 20, 16, 28, 0
        .byte 177, 184, 190, 0
        .byte 218, 224, 227, 0
        .byte 95, 97, 105, 0
        .byte 104, 139, 140, 0
        .byte 49, 85, 84, 0
        .byte 81, 125, 123, 0
        .byte 142, 150, 155, 0
        .endasset
        .asset tare_face, sprites, size=32, file="art/people/tare.png", palette=tare_colors
        .asset tare_seated, sprites, size=32, file="art/people/tare_seated.png", palette=tare_colors
FACE_WOBBLE = 12
        .asset wobble_colors, palette
        .byte 0, 0, 0, 0
        .byte 236, 243, 228, 0
        .byte 38, 27, 32, 0
        .byte 221, 96, 111, 0
        .byte 93, 193, 99, 0
        .byte 255, 232, 112, 0
        .byte 75, 108, 71, 0
        .byte 174, 188, 171, 0
        .byte 167, 41, 72, 0
        .byte 190, 229, 183, 0
        .byte 120, 168, 112, 0
        .byte 51, 67, 50, 0
        .byte 74, 147, 81, 0
        .byte 125, 210, 121, 0
        .byte 116, 25, 50, 0
        .byte 145, 81, 80, 0
        .endasset
        .asset wobble_face, sprites, size=32, file="art/people/wobble.png", palette=wobble_colors
        .asset wobble_seated, sprites, size=32, file="art/people/wobble_seated.png", palette=wobble_colors
FACE_EMULSA = 13
        .asset emulsa_colors, palette
        .byte 0, 0, 0, 0
        .byte 255, 96, 80, 0
        .byte 234, 237, 242, 0
        .byte 20, 16, 28, 0
        .byte 149, 144, 204, 0
        .byte 80, 77, 114, 0
        .byte 255, 158, 142, 0
        .byte 199, 200, 212, 0
        .byte 50, 44, 77, 0
        .byte 129, 124, 184, 0
        .byte 180, 173, 235, 0
        .byte 246, 130, 117, 0
        .byte 167, 167, 199, 0
        .byte 255, 208, 192, 0
        .byte 219, 219, 229, 0
        .byte 107, 105, 151, 0
        .endasset
        .asset emulsa_face, sprites, size=32, file="art/people/emulsa.png", palette=emulsa_colors
        .asset emulsa_seated, sprites, size=32, file="art/people/emulsa_seated.png", palette=emulsa_colors
FACE_ROUX = 14
        .asset roux_colors, palette
        .byte 0, 0, 0, 0
        .byte 244, 240, 232, 0
        .byte 34, 19, 26, 0
        .byte 186, 118, 81, 0
        .byte 197, 192, 187, 0
        .byte 142, 75, 48, 0
        .byte 133, 113, 106, 0
        .byte 217, 73, 65, 0
        .byte 211, 135, 93, 0
        .byte 169, 150, 141, 0
        .byte 98, 53, 39, 0
        .byte 222, 216, 209, 0
        .byte 66, 22, 10, 0
        .byte 176, 98, 61, 0
        .byte 228, 174, 141, 0
        .byte 190, 58, 52, 0
        .endasset
        .asset roux_face, sprites, size=32, file="art/people/roux.png", palette=roux_colors
        .asset roux_seated, sprites, size=32, file="art/people/roux_seated.png", palette=roux_colors
FACE_VESPER = 15
        .asset vesper_colors, palette
        .byte 0, 0, 0, 0
        .byte 45, 38, 61, 0
        .byte 254, 230, 255, 0
        .byte 115, 165, 183, 0
        .byte 144, 239, 238, 0
        .byte 83, 72, 124, 0
        .byte 191, 173, 209, 0
        .byte 129, 109, 173, 0
        .byte 62, 53, 97, 0
        .byte 85, 128, 136, 0
        .byte 222, 207, 234, 0
        .byte 167, 149, 202, 0
        .byte 29, 22, 43, 0
        .byte 159, 255, 255, 0
        .byte 103, 92, 148, 0
        .byte 72, 100, 114, 0
        .endasset
        .asset vesper_face, sprites, size=32, file="art/people/vesper.png", palette=vesper_colors
        .asset vesper_seated, sprites, size=32, file="art/people/vesper_seated.png", palette=vesper_colors
FACE_NIB = 16
        .asset nib_colors, palette
        .byte 0, 0, 0, 0
        .byte 250, 228, 114, 0
        .byte 47, 33, 26, 0
        .byte 97, 127, 169, 0
        .byte 198, 166, 54, 0
        .byte 251, 251, 240, 0
        .byte 177, 199, 211, 0
        .byte 114, 97, 48, 0
        .byte 195, 174, 97, 0
        .byte 244, 213, 74, 0
        .byte 72, 109, 152, 0
        .byte 150, 132, 70, 0
        .byte 229, 231, 219, 0
        .byte 42, 64, 91, 0
        .byte 151, 163, 162, 0
        .byte 205, 201, 179, 0
        .endasset
        .asset nib_face, sprites, size=32, file="art/people/nib.png", palette=nib_colors
        .asset nib_seated, sprites, size=32, file="art/people/nib_seated.png", palette=nib_colors
FACE_GASKET = 17
        .asset gasket_colors, palette
        .byte 0, 0, 0, 0
        .byte 103, 125, 113, 0
        .byte 241, 247, 238, 0
        .byte 23, 27, 38, 0
        .byte 221, 175, 65, 0
        .byte 162, 190, 166, 0
        .byte 206, 120, 124, 0
        .byte 172, 108, 46, 0
        .byte 53, 64, 68, 0
        .byte 86, 157, 188, 0
        .byte 206, 216, 204, 0
        .byte 134, 162, 140, 0
        .byte 162, 147, 93, 0
        .byte 114, 104, 66, 0
        .byte 84, 93, 103, 0
        .byte 194, 125, 56, 0
        .endasset
        .asset gasket_face, sprites, size=32, file="art/people/gasket.png", palette=gasket_colors
        .asset gasket_seated, sprites, size=32, file="art/people/gasket_seated.png", palette=gasket_colors
FACE_PUDDLE = 18
        .asset puddle_colors, palette
        .byte 0, 0, 0, 0
        .byte 141, 111, 46, 0
        .byte 231, 237, 240, 0
        .byte 116, 157, 206, 0
        .byte 214, 184, 70, 0
        .byte 22, 21, 38, 0
        .byte 71, 99, 141, 0
        .byte 179, 182, 182, 0
        .byte 181, 153, 56, 0
        .byte 39, 57, 94, 0
        .byte 103, 138, 183, 0
        .byte 175, 217, 244, 0
        .byte 138, 179, 222, 0
        .byte 64, 80, 110, 0
        .byte 82, 118, 167, 0
        .byte 91, 70, 54, 0
        .endasset
        .asset puddle_face, sprites, size=32, file="art/people/puddle.png", palette=puddle_colors
        .asset puddle_seated, sprites, size=32, file="art/people/puddle_seated.png", palette=puddle_colors
FACE_SUDS = 19
        .asset suds_colors, palette
        .byte 0, 0, 0, 0
        .byte 251, 240, 236, 0
        .byte 40, 23, 37, 0
        .byte 67, 171, 114, 0
        .byte 197, 57, 71, 0
        .byte 217, 143, 159, 0
        .byte 133, 92, 106, 0
        .byte 175, 232, 196, 0
        .byte 89, 57, 72, 0
        .byte 239, 168, 182, 0
        .byte 186, 116, 134, 0
        .byte 96, 174, 128, 0
        .byte 24, 64, 48, 0
        .byte 184, 142, 153, 0
        .byte 59, 151, 102, 0
        .byte 241, 192, 200, 0
        .endasset
        .asset suds_face, sprites, size=32, file="art/people/suds.png", palette=suds_colors
        .asset suds_seated, sprites, size=32, file="art/people/suds_seated.png", palette=suds_colors

; The same letters in palette entries 1 to 4, in this order.
        .asset font_white, tiles, file="art/font.png", palette=white_ink, base=1
        .asset font_gray, tiles, file="art/font.png", palette=white_ink, base=2
        .asset font_lime, tiles, file="art/font.png", palette=white_ink, base=3
        .asset font_red, tiles, file="art/font.png", palette=white_ink, base=4

; ---- Maps

        .asset cloud_map, tilemap, width=32, height=32
        .word 0, 0, 0, 0, 0, 0, 0, 0, 0, 7, 8, 9, 10, 11, 12, 13, 1037, 1036, 1035, 1034, 1033, 1032, 1031, 0, 0, 0, 0, 0, 0, 0, 0, 0
        .word 0, 0, 0, 0, 0, 0, 0, 0, 0, 14, 15, 16, 17, 18, 19, 20, 1044, 1043, 1042, 1041, 1040, 1039, 1038, 0, 0, 0, 0, 0, 0, 0, 0, 0
        .word 0, 21, 22, 0, 0, 0, 0, 0, 0, 23, 24, 25, 26, 27, 28, 29, 1053, 1052, 1051, 1050, 1049, 1048, 1047, 0, 0, 0, 0, 0, 0, 1046, 1045, 0
        .word 30, 31, 32, 33, 34, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 1058, 1057, 1056, 1055, 1054
        .word 35, 36, 37, 38, 39, 40, 41, 0, 42, 43, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 1067, 1066, 0, 1065, 1064, 1063, 1062, 1061, 1060, 1059
        .word 44, 45, 46, 47, 48, 49, 50, 0, 51, 52, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 1076, 1075, 0, 1074, 1073, 1072, 1071, 1070, 1069, 1068
        .word 53, 54, 55, 0, 0, 56, 57, 58, 0, 59, 60, 61, 0, 0, 0, 0, 0, 0, 0, 0, 1085, 1084, 1083, 0, 1082, 1081, 1080, 0, 0, 1079, 1078, 1077
        .word 62, 63, 64, 0, 0, 0, 65, 66, 67, 68, 69, 70, 71, 0, 0, 0, 0, 0, 0, 1095, 1094, 1093, 1092, 1091, 1090, 1089, 0, 0, 0, 1088, 1087, 1086
        .word 72, 73, 74, 0, 0, 0, 0, 0, 75, 76, 77, 78, 79, 80, 0, 0, 0, 0, 1104, 1103, 1102, 1101, 1100, 1099, 0, 0, 0, 0, 0, 1098, 1097, 1096
        .word 81, 82, 83, 84, 0, 0, 0, 0, 85, 86, 87, 88, 89, 90, 0, 0, 0, 0, 1114, 1113, 1112, 1111, 1110, 1109, 0, 0, 0, 0, 1108, 1107, 1106, 1105
        .word 91, 92, 93, 94, 0, 0, 0, 95, 96, 97, 98, 99, 100, 101, 0, 0, 0, 0, 1125, 1124, 1123, 1122, 1121, 1120, 1119, 0, 0, 0, 1118, 1117, 1116, 1115
        .word 102, 103, 104, 105, 0, 0, 0, 0, 106, 107, 108, 109, 110, 111, 112, 113, 1137, 1136, 1135, 1134, 1133, 1132, 1131, 1130, 0, 0, 0, 0, 1129, 1128, 1127, 1126
        .word 114, 115, 116, 117, 0, 0, 0, 0, 118, 119, 120, 121, 122, 123, 124, 125, 1149, 1148, 1147, 1146, 1145, 1144, 1143, 1142, 0, 0, 0, 0, 1141, 1140, 1139, 1138
        .word 126, 127, 128, 129, 0, 0, 0, 0, 130, 131, 132, 133, 134, 135, 136, 137, 1161, 1160, 1159, 1158, 1157, 1156, 1155, 1154, 0, 0, 0, 0, 1153, 1152, 1151, 1150
        .word 0, 0, 0, 0, 0, 0, 0, 0, 138, 139, 140, 141, 142, 143, 144, 145, 1169, 1168, 1167, 1166, 1165, 1164, 1163, 1162, 0, 0, 0, 0, 0, 0, 0, 0
        .word 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 146, 147, 148, 149, 150, 1174, 1173, 1172, 1171, 1170, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0
        .word 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 2194, 2195, 2196, 2197, 2198, 3222, 3221, 3220, 3219, 3218, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0
        .word 0, 0, 0, 0, 0, 0, 0, 0, 2186, 2187, 2188, 2189, 2190, 2191, 2192, 2193, 3217, 3216, 3215, 3214, 3213, 3212, 3211, 3210, 0, 0, 0, 0, 0, 0, 0, 0
        .word 2174, 2175, 2176, 2177, 0, 0, 0, 0, 2178, 2179, 2180, 2181, 2182, 2183, 2184, 2185, 3209, 3208, 3207, 3206, 3205, 3204, 3203, 3202, 0, 0, 0, 0, 3201, 3200, 3199, 3198
        .word 2162, 2163, 2164, 2165, 0, 0, 0, 0, 2166, 2167, 2168, 2169, 2170, 2171, 2172, 2173, 3197, 3196, 3195, 3194, 3193, 3192, 3191, 3190, 0, 0, 0, 0, 3189, 3188, 3187, 3186
        .word 2150, 2151, 2152, 2153, 0, 0, 0, 0, 2154, 2155, 2156, 2157, 2158, 2159, 2160, 2161, 3185, 3184, 3183, 3182, 3181, 3180, 3179, 3178, 0, 0, 0, 0, 3177, 3176, 3175, 3174
        .word 2139, 2140, 2141, 2142, 0, 0, 0, 2143, 2144, 2145, 2146, 2147, 2148, 2149, 0, 0, 0, 0, 3173, 3172, 3171, 3170, 3169, 3168, 3167, 0, 0, 0, 3166, 3165, 3164, 3163
        .word 2129, 2130, 2131, 2132, 0, 0, 0, 0, 2133, 2134, 2135, 2136, 2137, 2138, 0, 0, 0, 0, 3162, 3161, 3160, 3159, 3158, 3157, 0, 0, 0, 0, 3156, 3155, 3154, 3153
        .word 2120, 2121, 2122, 0, 0, 0, 0, 0, 2123, 2124, 2125, 2126, 2127, 2128, 0, 0, 0, 0, 3152, 3151, 3150, 3149, 3148, 3147, 0, 0, 0, 0, 0, 3146, 3145, 3144
        .word 2110, 2111, 2112, 0, 0, 0, 2113, 2114, 2115, 2116, 2117, 2118, 2119, 0, 0, 0, 0, 0, 0, 3143, 3142, 3141, 3140, 3139, 3138, 3137, 0, 0, 0, 3136, 3135, 3134
        .word 2101, 2102, 2103, 0, 0, 2104, 2105, 2106, 0, 2107, 2108, 2109, 0, 0, 0, 0, 0, 0, 0, 0, 3133, 3132, 3131, 0, 3130, 3129, 3128, 0, 0, 3127, 3126, 3125
        .word 2092, 2093, 2094, 2095, 2096, 2097, 2098, 0, 2099, 2100, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 3124, 3123, 0, 3122, 3121, 3120, 3119, 3118, 3117, 3116
        .word 2083, 2084, 2085, 2086, 2087, 2088, 2089, 0, 2090, 2091, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 3115, 3114, 0, 3113, 3112, 3111, 3110, 3109, 3108, 3107
        .word 2078, 2079, 2080, 2081, 2082, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 3106, 3105, 3104, 3103, 3102
        .word 0, 2069, 2070, 0, 0, 0, 0, 0, 0, 2071, 2072, 2073, 2074, 2075, 2076, 2077, 3101, 3100, 3099, 3098, 3097, 3096, 3095, 0, 0, 0, 0, 0, 0, 3094, 3093, 0
        .word 0, 0, 0, 0, 0, 0, 0, 0, 0, 2062, 2063, 2064, 2065, 2066, 2067, 2068, 3092, 3091, 3090, 3089, 3088, 3087, 3086, 0, 0, 0, 0, 0, 0, 0, 0, 0
        .word 0, 0, 0, 0, 0, 0, 0, 0, 0, 2055, 2056, 2057, 2058, 2059, 2060, 2061, 3085, 3084, 3083, 3082, 3081, 3080, 3079, 0, 0, 0, 0, 0, 0, 0, 0, 0
        .endasset

        .asset far_map, tilemap, width=32, height=32
        .word 0, 2, 0, 0, 0, 0, 0, 0, 0, 1027, 0, 0, 0, 0, 0, 0, 0, 0, 0, 1028, 0, 0, 0, 0, 0, 0, 0, 1025, 0, 0, 0, 0
        .word 0, 0, 2050, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 2049, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0
        .word 0, 0, 0, 0, 2, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 4, 0, 0, 3, 0, 0, 0
        .word 0, 2049, 0, 0, 0, 0, 1, 0, 0, 0, 0, 0, 0, 4, 0, 0, 0, 0, 0, 0, 3074, 0, 0, 0, 0, 1, 3076, 0, 0, 1026, 0, 2
        .word 1027, 0, 0, 0, 0, 0, 0, 0, 0, 0, 1025, 0, 0, 0, 0, 0, 0, 1028, 1025, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0
        .word 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 2049
        .word 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 4, 0, 0, 0, 0, 0, 2049, 0, 0, 0, 2052, 0, 0, 0, 0, 0, 0, 2050, 2051, 0, 0
        .word 0, 0, 0, 0, 2050, 0, 0, 0, 0, 0, 2, 0, 1026, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0
        .word 0, 0, 0, 0, 1026, 0, 0, 0, 0, 4, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 3074, 0, 0, 0, 0, 1, 0, 0, 2050, 0, 0, 0
        .word 0, 1025, 0, 0, 1, 0, 0, 0, 0, 0, 1, 0, 0, 3, 0, 0, 1028, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0
        .word 0, 0, 0, 0, 0, 1025, 0, 0, 0, 0, 0, 0, 0, 4, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 3, 0, 1027, 0, 0, 0, 0, 0
        .word 0, 2049, 0, 0, 0, 0, 0, 0, 2052, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 1027, 0, 3075, 0, 0, 2052, 0, 0, 0
        .word 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 4, 0, 0, 1025, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0
        .word 0, 0, 0, 0, 0, 0, 0, 2051, 0, 1026, 0, 0, 0, 0, 0, 0, 0, 1028, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0
        .word 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 2051, 0, 1025, 0, 0, 3073, 0, 0, 0, 0, 0, 0, 0
        .word 0, 0, 0, 0, 0, 0, 0, 0, 0, 4, 0, 3074, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 3, 0, 0, 0, 0
        .word 1028, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 1028, 0, 0, 0, 0, 0, 0, 0
        .word 3076, 0, 0, 2052, 0, 0, 0, 0, 0, 0, 0, 0, 3074, 0, 0, 2051, 0, 0, 0, 3074, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0
        .word 0, 0, 0, 0, 0, 0, 0, 0, 1027, 0, 0, 1027, 0, 0, 0, 3075, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 3074, 0
        .word 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 3074, 0, 3073, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0
        .word 0, 0, 0, 0, 0, 1026, 2052, 1, 0, 0, 0, 0, 0, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 0, 0, 1, 0, 0
        .word 0, 0, 0, 0, 2050, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 3, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 3074, 0, 0, 0, 0, 0
        .word 0, 3073, 0, 0, 1026, 0, 1027, 0, 3075, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 2, 0, 0, 0, 0, 0, 0, 0, 4, 0, 0, 0
        .word 0, 0, 2, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0
        .word 0, 0, 0, 0, 0, 0, 0, 1027, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0
        .word 0, 0, 0, 0, 0, 3073, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 3073, 2052, 0, 2, 0, 1027, 0, 0, 0, 0, 0, 0, 2, 0, 0
        .word 0, 0, 0, 0, 0, 0, 1027, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0
        .word 0, 0, 0, 0, 1025, 2049, 0, 0, 0, 0, 0, 0, 0, 0, 0, 2049, 0, 0, 0, 0, 0, 0, 1, 0, 2049, 0, 0, 0, 0, 0, 0, 0
        .word 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0
        .word 0, 3075, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 2, 0, 0, 0, 0
        .word 0, 0, 0, 0, 2051, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 1025, 0, 0, 0, 0, 0, 2050, 0, 0, 0, 3076, 0, 0, 0, 0
        .word 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 3076, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 3076, 0, 0
        .endasset

        .asset near_map, tilemap, width=32, height=32
        .word 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 2052, 0, 0
        .word 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 3076, 0, 0, 0, 0, 0, 0, 0, 0, 2051, 0, 0, 0
        .word 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 2051, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0
        .word 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 1030, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0
        .word 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0
        .word 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 2051, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0
        .word 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 2054
        .word 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0
        .word 0, 0, 0, 0, 0, 0, 0, 0, 0, 6, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0
        .word 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 6, 0, 0, 0, 0, 3076, 3077, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 2052, 0
        .word 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 2052, 0, 0, 0, 0, 0, 0, 0, 0
        .word 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0
        .word 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0
        .word 0, 2052, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 6, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0
        .word 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 6, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0
        .word 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0
        .word 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0
        .word 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0
        .word 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0
        .word 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 2051, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 5
        .word 0, 0, 0, 3077, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 3077, 0, 0, 0, 0, 0, 0, 0, 0
        .word 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 3078, 0, 0, 0, 0
        .word 0, 0, 3077, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 3076, 0, 0, 0, 0, 0, 0, 0, 6, 0, 0, 0, 0, 2053, 0
        .word 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 3077, 0, 0, 0, 0, 0, 0, 0, 0, 0, 2054, 0, 0, 0, 0, 0, 0, 0, 0
        .word 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0
        .word 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 2053, 0, 0, 0, 0, 0, 0, 0, 0
        .word 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0
        .word 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 5, 0, 0, 0, 0, 0, 0, 0, 4, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0
        .word 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0
        .word 0, 0, 0, 3075, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 3077, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0
        .word 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0
        .word 6, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 6
        .endasset

; The picture of a bar in the top left corner, from tile 512 on.
        .asset bar_map, tilemap, width=32, height=32
        .word 512, 513, 514, 515, 516, 517, 518, 519, 520, 521, 522, 523, 524, 525, 526, 527, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0
        .word 528, 529, 530, 531, 532, 533, 534, 535, 536, 537, 538, 539, 540, 541, 542, 543, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0
        .word 544, 545, 546, 547, 548, 549, 550, 551, 552, 553, 554, 555, 556, 557, 558, 559, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0
        .word 560, 561, 562, 563, 564, 565, 566, 567, 568, 569, 570, 571, 572, 573, 574, 575, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0
        .word 576, 577, 578, 579, 580, 581, 582, 583, 584, 585, 586, 587, 588, 589, 590, 591, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0
        .word 592, 593, 594, 595, 596, 597, 598, 599, 600, 601, 602, 603, 604, 605, 606, 607, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0
        .word 608, 609, 610, 611, 612, 613, 614, 615, 616, 617, 618, 619, 620, 621, 622, 623, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0
        .word 624, 625, 626, 627, 628, 629, 630, 631, 632, 633, 634, 635, 636, 637, 638, 639, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0
        .word 640, 641, 642, 643, 644, 645, 646, 647, 648, 649, 650, 651, 652, 653, 654, 655, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0
        .word 656, 657, 658, 659, 660, 661, 662, 663, 664, 665, 666, 667, 668, 669, 670, 671, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0
        .word 672, 673, 674, 675, 676, 677, 678, 679, 680, 681, 682, 683, 684, 685, 686, 687, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0
        .word 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0
        .word 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0
        .word 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0
        .word 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0
        .word 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0
        .word 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0
        .word 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0
        .word 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0
        .word 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0
        .word 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0
        .word 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0
        .word 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0
        .word 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0
        .word 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0
        .word 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0
        .word 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0
        .word 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0
        .word 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0
        .word 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0
        .word 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0
        .word 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0
        .endasset

; ---- Where the keeper of each bar stands: the middle, then the top

bar_keepers:
        .byte 42, 41 ; Pectin
        .byte 86, 42 ; Curd Station
        .byte 42, 42 ; Brine
        .byte 86, 42 ; Salt Exchange
        .byte 42, 42 ; Weep
        .byte 88, 40 ; Whey Point
        .byte 86, 41 ; Terrine
        .byte 86, 42 ; The Mold
        .byte 42, 41 ; Isinglass
        .byte 42, 42 ; Blancmange
        .byte 86, 42 ; Skin Yard
        .byte 86, 42 ; Set Point
        .byte 42, 43 ; Meniscus
        .byte 86, 42 ; Surface Tension
        .byte 42, 42 ; Slack
        .byte 42, 42 ; Runnel
        .byte 86, 42 ; Loose Ends
        .byte 86, 42 ; Undertow
        .byte 42, 42 ; Agar
        .byte 86, 42 ; The Dish
        .byte 42, 42 ; Mycel
        .byte 42, 42 ; Petrichor
        .byte 86, 42 ; The Dregs
        .byte 86, 42 ; Scumline

; ---- Pixels from the start of each letter to the next

FIRST_GLYPH  = 32
glyph_widths:
        .byte 3, 2, 4, 6, 5, 5, 6, 2, 3, 3, 4, 4, 3, 4, 2, 4
        .byte 5, 4, 5, 5, 5, 5, 5, 5, 5, 5, 2, 3, 4, 4, 4, 5
        .byte 6, 5, 5, 5, 5, 5, 5, 5, 5, 4, 5, 5, 5, 6, 5, 5
        .byte 5, 5, 5, 5, 6, 5, 6, 6, 5, 6, 5, 4, 4, 4, 4, 4
        .byte 4, 5, 5, 4, 5, 5, 4, 5, 5, 2, 3, 4, 3, 6, 5, 5
        .byte 5, 5, 4, 4, 4, 5, 4, 6, 4, 5, 5, 4, 4, 4, 4, 4
        .byte 4, 4, 6, 6
