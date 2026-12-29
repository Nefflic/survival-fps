
## 2026-11-28 20:36 — Сохранение 2026-11-28 20:36
Изменено:
```
A	.gitignore
A	.godot/.gdignore
A	.godot/editor/editor_layout.cfg
A	.godot/editor/editor_script_doc_cache.res
A	.godot/editor/editor_script_doc_cache.res-folding-a7de57390d6e786984ca20c70a831128.cfg
A	.godot/editor/filesystem_cache10
A	.godot/editor/filesystem_update4
A	.godot/editor/main.tscn-folding-3ad5c15c4f3250da0cc7c1af1770d85f.cfg
A	.godot/editor/project_metadata.cfg
A	.godot/editor/script_editor_cache.cfg
A	.godot/global_script_class_cache.cfg
A	.godot/scene_groups_cache.cfg
A	.godot/shader_cache/CanvasShaderGLES3/62d3fb1ce5918d1f76f44190a703d1573ec0f9383fd593fc52da070b218ec4d6/6bb7c9a2fd1c4a8fa77cb96555b9b4a720209981.cache
A	.godot/shader_cache/CopyShaderGLES3/b55494a6452d5e240afa4d22f0077e6a1dc8d9020aa565aaf38df8b084fd6d13/6bb7c9a2fd1c4a8fa77cb96555b9b4a720209981.cache
A	.godot/shader_cache/CubemapFilterShaderGLES3/533368139088aeda6f10a58bb7cd3b000a710b3f30d40dcb701f3484ce589a46/6bb7c9a2fd1c4a8fa77cb96555b9b4a720209981.cache
A	.godot/shader_cache/FeedShaderGLES3/79b25c1e0d47ba67bbb4af56b3bd83a5df4936f349f90d92b414cd83510b6e86/6bb7c9a2fd1c4a8fa77cb96555b9b4a720209981.cache
A	.godot/shader_cache/PostShaderGLES3/fcc11cb7be827483cafb24d4cf36723249e4dc7656f5636cf8c137c15d730821/6bb7c9a2fd1c4a8fa77cb96555b9b4a720209981.cache
A	.godot/shader_cache/SceneShaderGLES3/59914dc28d6be4ee694fc9a603b9fc9c4e2fec2d5668339824a52a68a40554be/6bb7c9a2fd1c4a8fa77cb96555b9b4a720209981.cache
A	.godot/shader_cache/SceneShaderGLES3/59914dc28d6be4ee694fc9a603b9fc9c4e2fec2d5668339824a52a68a40554be/a38af2d0725c8e99d8492f4c72736f24d6a54cc5.cache
A	.godot/shader_cache/SceneShaderGLES3/59914dc28d6be4ee694fc9a603b9fc9c4e2fec2d5668339824a52a68a40554be/cafb1506f2db0c3681435e264aa18e216d1a7a40.cache
A	.godot/shader_cache/SkyShaderGLES3/3bfd363fa3fd5aeae0b89debc1904d1230a02b051f3cf59568ba700d2ee80fe3/2c82eb5fea9b549e20c9f41e308abf9a4fc5d76f.cache
A	.godot/uid_cache.bin
A	project.godot
A	scenes/main.tscn
A	scripts/combat.gd
A	scripts/combat.gd.uid
A	scripts/enemy.gd
A	scripts/enemy.gd.uid
A	scripts/leveling.gd
A	scripts/leveling.gd.uid
A	scripts/main.gd
A	scripts/main.gd.uid
A	scripts/pistol.gd
A	scripts/pistol.gd.uid
A	scripts/player.gd
A	scripts/player.gd.uid
```
 36 files changed, 1472 insertions(+)

## 2026-11-28 20:48 — Убрал кэш Godot из репозитория
Изменено:
```
M	.gitignore
D	.godot/.gdignore
D	.godot/editor/editor_layout.cfg
D	.godot/editor/editor_script_doc_cache.res
D	.godot/editor/editor_script_doc_cache.res-folding-a7de57390d6e786984ca20c70a831128.cfg
D	.godot/editor/filesystem_cache10
D	.godot/editor/filesystem_update4
D	.godot/editor/main.tscn-folding-3ad5c15c4f3250da0cc7c1af1770d85f.cfg
D	.godot/editor/project_metadata.cfg
D	.godot/editor/script_editor_cache.cfg
D	.godot/global_script_class_cache.cfg
D	.godot/scene_groups_cache.cfg
D	.godot/shader_cache/CanvasShaderGLES3/62d3fb1ce5918d1f76f44190a703d1573ec0f9383fd593fc52da070b218ec4d6/6bb7c9a2fd1c4a8fa77cb96555b9b4a720209981.cache
D	.godot/shader_cache/CopyShaderGLES3/b55494a6452d5e240afa4d22f0077e6a1dc8d9020aa565aaf38df8b084fd6d13/6bb7c9a2fd1c4a8fa77cb96555b9b4a720209981.cache
D	.godot/shader_cache/CubemapFilterShaderGLES3/533368139088aeda6f10a58bb7cd3b000a710b3f30d40dcb701f3484ce589a46/6bb7c9a2fd1c4a8fa77cb96555b9b4a720209981.cache
D	.godot/shader_cache/FeedShaderGLES3/79b25c1e0d47ba67bbb4af56b3bd83a5df4936f349f90d92b414cd83510b6e86/6bb7c9a2fd1c4a8fa77cb96555b9b4a720209981.cache
D	.godot/shader_cache/PostShaderGLES3/fcc11cb7be827483cafb24d4cf36723249e4dc7656f5636cf8c137c15d730821/6bb7c9a2fd1c4a8fa77cb96555b9b4a720209981.cache
D	.godot/shader_cache/SceneShaderGLES3/59914dc28d6be4ee694fc9a603b9fc9c4e2fec2d5668339824a52a68a40554be/6bb7c9a2fd1c4a8fa77cb96555b9b4a720209981.cache
D	.godot/shader_cache/SceneShaderGLES3/59914dc28d6be4ee694fc9a603b9fc9c4e2fec2d5668339824a52a68a40554be/a38af2d0725c8e99d8492f4c72736f24d6a54cc5.cache
D	.godot/shader_cache/SceneShaderGLES3/59914dc28d6be4ee694fc9a603b9fc9c4e2fec2d5668339824a52a68a40554be/cafb1506f2db0c3681435e264aa18e216d1a7a40.cache
D	.godot/shader_cache/SkyShaderGLES3/3bfd363fa3fd5aeae0b89debc1904d1230a02b051f3cf59568ba700d2ee80fe3/2c82eb5fea9b549e20c9f41e308abf9a4fc5d76f.cache
D	.godot/uid_cache.bin
```
 22 files changed, 1 insertion(+), 112 deletions(-)
Дальше: Урон по частям тела

## 2026-11-28 21:04 — Сохранение 2026-11-28 21:04
Изменено:
```
M	scripts/enemy.gd
M	scripts/pistol.gd
```
 2 files changed, 173 insertions(+), 2 deletions(-)

## 2026-11-28 21:22 — Модели врага, пистолета и комнаты вынесены в сцены
Изменено:
```
A	scenes/models/enemy_model.tscn
A	scenes/models/pistol_model.tscn
A	scenes/models/room.tscn
M	scripts/combat.gd
M	scripts/enemy.gd
M	scripts/main.gd
M	scripts/pistol.gd
M	scripts/player.gd
A	tools/export_models.gd
A	tools/export_models.gd.uid
```
 10 files changed, 3667 insertions(+), 9 deletions(-)
Дальше: Особые враги: танк и быстрый

## 2026-11-28 21:39 — Сохранение 2026-11-28 21:39
Изменено:
```
A	scenes/models/pistol/barrel.tscn
A	scenes/models/pistol/grip.tscn
A	scenes/models/pistol/magazine.tscn
A	scenes/models/pistol/slide.tscn
M	scenes/models/pistol_model.tscn
M	scripts/pistol.gd
M	tools/export_models.gd
A	tools/export_pistol_parts.gd
A	tools/export_pistol_parts.gd.uid
```
 9 files changed, 811 insertions(+), 512 deletions(-)

## 2026-11-29 00:09 — Сохранение 2026-11-29 00:09
Изменено:
```
A	scenes/models/pistol/casing.tscn
M	scenes/models/pistol/grip.tscn
M	scenes/models/pistol/slide.tscn
A	scripts/casing.gd
A	scripts/casing.gd.uid
M	scripts/combat.gd
A	scripts/hud_util.gd
A	scripts/hud_util.gd.uid
M	scripts/leveling.gd
M	scripts/main.gd
A	scripts/menu.gd
A	scripts/menu.gd.uid
M	scripts/pistol.gd
M	scripts/player.gd
A	tools/export_pistol_grip.gd
A	tools/export_pistol_grip.gd.uid
A	tools/export_pistol_stage2.gd
A	tools/export_pistol_stage2.gd.uid
```
 18 files changed, 864 insertions(+), 45 deletions(-)

## 2026-11-29 00:33 — Сохранение 2026-11-29 00:33
Изменено:
```
M	scripts/menu.gd
M	scripts/pistol.gd
M	scripts/player.gd
```
 3 files changed, 302 insertions(+), 26 deletions(-)

## 2026-11-29 00:36 — Сохранение 2026-11-29 00:36
Изменено:
```
M	scripts/pistol.gd
M	scripts/player.gd
```
 2 files changed, 62 insertions(+), 5 deletions(-)

## 2026-11-29 01:06 — Сохранение 2026-11-29 01:06
Изменено:
```
M	scenes/models/enemy_model.tscn
M	scripts/enemy.gd
M	scripts/pistol.gd
A	tools/split_enemy_limbs.gd
A	tools/split_enemy_limbs.gd.uid
```
 5 files changed, 600 insertions(+), 81 deletions(-)

## 2026-11-29 01:37 — Сохранение 2026-11-29 01:37
Изменено:
```
M	scenes/models/enemy_model.tscn
M	scripts/enemy.gd
M	tools/split_enemy_limbs.gd
```
 3 files changed, 319 insertions(+), 136 deletions(-)

## 2026-11-29 01:42 — Шанс рывка зомби 30%
Изменено:
```
M	scripts/enemy.gd
```
 1 file changed, 126 insertions(+)
Дальше: Поведение зомби при травмах

## 2026-11-30 00:09 — Сохранение 2026-11-30 00:09
Изменено:
```
M	scripts/combat.gd
M	scripts/enemy.gd
M	scripts/main.gd
A	scripts/map_generator.gd
A	scripts/map_generator.gd.uid
M	scripts/pistol.gd
```
 6 files changed, 896 insertions(+), 39 deletions(-)

## 2026-11-30 02:36 — Документ: проект и генератор карт
Изменено:
```
A	docs/map-generator.md
A	scenes/cells/boss_room.tscn
A	scenes/cells/corridor.tscn
A	scenes/cells/dead_end_room.tscn
A	scenes/cells/plaza.tscn
A	scenes/cells/room_crates.tscn
A	scenes/cells/room_empty.tscn
A	scenes/cells/room_pillars.tscn
A	scenes/cells/shop.tscn
A	scenes/rooms/corner.tscn
A	scenes/rooms/corner_left.tscn
A	scenes/rooms/cross.tscn
A	scenes/rooms/dead_end.tscn
A	scenes/rooms/jog_in_left.tscn
A	scenes/rooms/jog_in_right.tscn
A	scenes/rooms/jog_left.tscn
A	scenes/rooms/jog_right.tscn
A	scenes/rooms/plaza.tscn
A	scenes/rooms/shop.tscn
A	scenes/rooms/side_corner.tscn
A	scenes/rooms/side_tee.tscn
A	scenes/rooms/straight.tscn
A	scenes/rooms/straight_left.tscn
A	scenes/rooms/straight_right.tscn
A	scenes/rooms/tee.tscn
M	scripts/combat.gd
M	scripts/enemy.gd
A	scripts/grid_generator.gd
A	scripts/grid_generator.gd.uid
M	scripts/main.gd
A	scripts/minimap.gd
A	scripts/minimap.gd.uid
M	scripts/pistol.gd
M	scripts/player.gd
A	scripts/room_tile.gd
A	scripts/room_tile.gd.uid
A	tools/make_cell_prefabs.gd
A	tools/make_cell_prefabs.gd.uid
A	tools/make_room_prefabs.gd
A	tools/make_room_prefabs.gd.uid
```
 40 files changed, 5911 insertions(+), 16 deletions(-)
Дальше: Структура: маршруты из o, перемычки П

## 2026-12-01 15:22 — Сохранение 2026-12-01 15:22
Изменено:
```
M	scripts/grid_generator.gd
A	scripts/street_rules.gd
A	scripts/street_rules.gd.uid
A	tools/check_maps.gd
A	tools/check_maps.gd.uid
```
 5 files changed, 229 insertions(+), 5 deletions(-)

## 2026-12-02 18:24 — Сохранение 2026-12-02 18:24
Изменено:
```
M	scripts/combat.gd
A	scripts/combat.gd.bak4
M	scripts/enemy.gd
A	scripts/enemy.gd.bak4
A	scripts/enemy.gd.bak8
M	scripts/grid_generator.gd
A	scripts/grid_generator.gd.bak3
A	scripts/grid_generator.gd.bak4
A	scripts/grid_generator.gd.bak5
A	scripts/grid_generator.gd.bak7
M	scripts/main.gd
A	scripts/main.gd.bak4
M	scripts/minimap.gd
A	scripts/minimap.gd.bak3
M	scripts/pistol.gd
A	scripts/pistol.gd.bak4
A	scripts/street_build.gd
A	scripts/street_build.gd.bak4
A	scripts/street_build.gd.bak5
A	scripts/street_build.gd.bak6
A	scripts/street_build.gd.bak7
A	scripts/street_build.gd.bak8
A	scripts/street_build.gd.uid
A	scripts/street_skeleton.gd
A	scripts/street_skeleton.gd.bak2
A	scripts/street_skeleton.gd.bak3
A	scripts/street_skeleton.gd.bak5
A	scripts/street_skeleton.gd.bak6
A	scripts/street_skeleton.gd.bak7
A	scripts/street_skeleton.gd.uid
A	tools/check_skeleton.gd
A	tools/check_skeleton.gd.bak2
A	tools/check_skeleton.gd.uid
```
 33 files changed, 14638 insertions(+), 26 deletions(-)

## 2026-12-02 18:52 — Сохранение 2026-12-02 18:52
Изменено:
```
M	scripts/street_skeleton.gd
A	scripts/street_skeleton.gd.bak9
```
 2 files changed, 709 insertions(+), 3 deletions(-)

## 2026-12-03 11:16 — Сохранение 2026-12-03 11:16
Изменено:
```
A	scenes/models/shotgun_model.tscn
M	scripts/enemy.gd
A	scripts/enemy.gd.bak10
A	scripts/enemy.gd.bak13
A	scripts/enemy.gd.bak14
A	scripts/enemy.gd.bak16
M	scripts/pistol.gd
A	scripts/pistol.gd.bak10
A	scripts/pistol.gd.bak11
A	scripts/pistol.gd.bak12
A	scripts/pistol.gd.bak13
A	scripts/pistol.gd.bak14
A	scripts/pistol.gd.bak15
A	scripts/pistol.gd.bak16
A	scripts/pistol.gd.bak17
A	scripts/pistol.gd.bak18
A	scripts/pistol.gd.bak19
A	scripts/pistol.gd.bak20
A	scripts/pistol.gd.bak21
A	scripts/pistol.gd.bak22
M	scripts/street_skeleton.gd
A	scripts/street_skeleton.gd.bak10
A	scripts/weapons.gd
A	scripts/weapons.gd.bak14
A	scripts/weapons.gd.bak16
A	scripts/weapons.gd.bak17
A	scripts/weapons.gd.bak22
A	scripts/weapons.gd.uid
A	tools/export_shotgun_model.gd
A	tools/export_shotgun_model.gd.uid
```
 30 files changed, 24208 insertions(+), 27 deletions(-)

## 2026-12-03 11:30 — Сохранение 2026-12-03 11:30
Изменено:
```
M	.gitignore
M	docs/map-generator.md
A	docs/project-structure.md
R098	scripts/player.gd	entities/player/player.gd
R100	scripts/player.gd.uid	entities/player/player.gd.uid
R099	scripts/enemy.gd	entities/zombie/enemy.gd
R100	scripts/enemy.gd.uid	entities/zombie/enemy.gd.uid
R100	scenes/models/enemy_model.tscn	entities/zombie/enemy_model.tscn
R098	scripts/combat.gd	game/combat/combat.gd
R100	scripts/combat.gd.uid	game/combat/combat.gd.uid
R099	scripts/leveling.gd	game/combat/leveling.gd
R100	scripts/leveling.gd.uid	game/combat/leveling.gd.uid
R096	scripts/main.gd	game/main/main.gd
R100	scripts/main.gd.uid	game/main/main.gd.uid
R058	scenes/main.tscn	game/main/main.tscn
R100	scripts/hud_util.gd	game/ui/hud_util.gd
R100	scripts/hud_util.gd.uid	game/ui/hud_util.gd.uid
R100	scripts/menu.gd	game/ui/menu.gd
R100	scripts/menu.gd.uid	game/ui/menu.gd.uid
R099	scripts/minimap.gd	game/ui/minimap.gd
R100	scripts/minimap.gd.uid	game/ui/minimap.gd.uid
M	project.godot
D	scripts/combat.gd.bak4
D	scripts/enemy.gd.bak10
D	scripts/enemy.gd.bak13
D	scripts/enemy.gd.bak14
D	scripts/enemy.gd.bak16
D	scripts/enemy.gd.bak4
D	scripts/enemy.gd.bak8
D	scripts/grid_generator.gd.bak3
D	scripts/grid_generator.gd.bak4
D	scripts/grid_generator.gd.bak5
D	scripts/grid_generator.gd.bak7
D	scripts/main.gd.bak4
D	scripts/minimap.gd.bak3
D	scripts/pistol.gd.bak10
D	scripts/pistol.gd.bak11
D	scripts/pistol.gd.bak12
D	scripts/pistol.gd.bak13
D	scripts/pistol.gd.bak14
D	scripts/pistol.gd.bak15
D	scripts/pistol.gd.bak16
D	scripts/pistol.gd.bak17
D	scripts/pistol.gd.bak18
D	scripts/pistol.gd.bak19
D	scripts/pistol.gd.bak20
D	scripts/pistol.gd.bak21
D	scripts/pistol.gd.bak22
D	scripts/pistol.gd.bak4
D	scripts/street_build.gd.bak4
D	scripts/street_build.gd.bak5
D	scripts/street_build.gd.bak6
D	scripts/street_build.gd.bak7
D	scripts/street_build.gd.bak8
D	scripts/street_skeleton.gd.bak10
D	scripts/street_skeleton.gd.bak2
D	scripts/street_skeleton.gd.bak3
D	scripts/street_skeleton.gd.bak5
D	scripts/street_skeleton.gd.bak6
D	scripts/street_skeleton.gd.bak7
D	scripts/street_skeleton.gd.bak9
D	scripts/weapons.gd.bak14
D	scripts/weapons.gd.bak16
D	scripts/weapons.gd.bak17
D	scripts/weapons.gd.bak22
M	tools/check_maps.gd
M	tools/check_skeleton.gd
D	tools/check_skeleton.gd.bak2
M	tools/export_models.gd
M	tools/make_cell_prefabs.gd
M	tools/make_room_prefabs.gd
M	tools/split_enemy_limbs.gd
R099	scripts/pistol.gd	weapons/core/weapon_controller.gd
R100	scripts/pistol.gd.uid	weapons/core/weapon_controller.gd.uid
R100	scripts/weapons.gd	weapons/core/weapons.gd
R100	scripts/weapons.gd.uid	weapons/core/weapons.gd.uid
R094	scenes/models/shotgun_model.tscn	weapons/double_barrel/double_barrel_model.tscn
A	weapons/double_barrel/sounds/.gitkeep
A	weapons/double_barrel/textures/.gitkeep
R099	tools/export_shotgun_model.gd	weapons/double_barrel/tools/export_model.gd
R100	tools/export_shotgun_model.gd.uid	weapons/double_barrel/tools/export_model.gd.uid
R100	scripts/casing.gd	weapons/pm/casing.gd
R100	scripts/casing.gd.uid	weapons/pm/casing.gd.uid
R100	scenes/models/pistol/barrel.tscn	weapons/pm/parts/barrel.tscn
R088	scenes/models/pistol/casing.tscn	weapons/pm/parts/casing.tscn
R100	scenes/models/pistol/grip.tscn	weapons/pm/parts/grip.tscn
R100	scenes/models/pistol/magazine.tscn	weapons/pm/parts/magazine.tscn
R100	scenes/models/pistol/slide.tscn	weapons/pm/parts/slide.tscn
R063	scenes/models/pistol_model.tscn	weapons/pm/pm_model.tscn
A	weapons/pm/sounds/.gitkeep
A	weapons/pm/textures/.gitkeep
R096	tools/export_pistol_grip.gd	weapons/pm/tools/export_pistol_grip.gd
R100	tools/export_pistol_grip.gd.uid	weapons/pm/tools/export_pistol_grip.gd.uid
R098	tools/export_pistol_parts.gd	weapons/pm/tools/export_pistol_parts.gd
R100	tools/export_pistol_parts.gd.uid	weapons/pm/tools/export_pistol_parts.gd.uid
R098	tools/export_pistol_stage2.gd	weapons/pm/tools/export_pistol_stage2.gd
R100	tools/export_pistol_stage2.gd.uid	weapons/pm/tools/export_pistol_stage2.gd.uid
R099	scripts/grid_generator.gd	world/generator/grid_generator.gd
R100	scripts/grid_generator.gd.uid	world/generator/grid_generator.gd.uid
R100	scripts/map_generator.gd	world/generator/map_generator.gd
R100	scripts/map_generator.gd.uid	world/generator/map_generator.gd.uid
R100	scripts/room_tile.gd	world/generator/room_tile.gd
R100	scripts/room_tile.gd.uid	world/generator/room_tile.gd.uid
R099	scripts/street_build.gd	world/generator/street_build.gd
R100	scripts/street_build.gd.uid	world/generator/street_build.gd.uid
R100	scripts/street_rules.gd	world/generator/street_rules.gd
R100	scripts/street_rules.gd.uid	world/generator/street_rules.gd.uid
R100	scripts/street_skeleton.gd	world/generator/street_skeleton.gd
R100	scripts/street_skeleton.gd.uid	world/generator/street_skeleton.gd.uid
R095	scenes/cells/boss_room.tscn	world/prefabs/cells/boss_room.tscn
R092	scenes/cells/corridor.tscn	world/prefabs/cells/corridor.tscn
R094	scenes/cells/dead_end_room.tscn	world/prefabs/cells/dead_end_room.tscn
R097	scenes/cells/plaza.tscn	world/prefabs/cells/plaza.tscn
R097	scenes/cells/room_crates.tscn	world/prefabs/cells/room_crates.tscn
R094	scenes/cells/room_empty.tscn	world/prefabs/cells/room_empty.tscn
R098	scenes/cells/room_pillars.tscn	world/prefabs/cells/room_pillars.tscn
R091	scenes/cells/shop.tscn	world/prefabs/cells/shop.tscn
R100	scenes/models/room.tscn	world/prefabs/room.tscn
R099	scenes/rooms/corner.tscn	world/prefabs/rooms/corner.tscn
R099	scenes/rooms/corner_left.tscn	world/prefabs/rooms/corner_left.tscn
R098	scenes/rooms/cross.tscn	world/prefabs/rooms/cross.tscn
R099	scenes/rooms/dead_end.tscn	world/prefabs/rooms/dead_end.tscn
R099	scenes/rooms/jog_in_left.tscn	world/prefabs/rooms/jog_in_left.tscn
R099	scenes/rooms/jog_in_right.tscn	world/prefabs/rooms/jog_in_right.tscn
R099	scenes/rooms/jog_left.tscn	world/prefabs/rooms/jog_left.tscn
R099	scenes/rooms/jog_right.tscn	world/prefabs/rooms/jog_right.tscn
R099	scenes/rooms/plaza.tscn	world/prefabs/rooms/plaza.tscn
R098	scenes/rooms/shop.tscn	world/prefabs/rooms/shop.tscn
R099	scenes/rooms/side_corner.tscn	world/prefabs/rooms/side_corner.tscn
R098	scenes/rooms/side_tee.tscn	world/prefabs/rooms/side_tee.tscn
R099	scenes/rooms/straight.tscn	world/prefabs/rooms/straight.tscn
R099	scenes/rooms/straight_left.tscn	world/prefabs/rooms/straight_left.tscn
R099	scenes/rooms/straight_right.tscn	world/prefabs/rooms/straight_right.tscn
R098	scenes/rooms/tee.tscn	world/prefabs/rooms/tee.tscn
```
 134 files changed, 98 insertions(+), 36576 deletions(-)

## 2026-12-03 12:07 — Сохранение 2026-12-03 12:07
Изменено:
```
M	weapons/core/weapon_controller.gd
M	weapons/core/weapons.gd
M	weapons/pm/casing.gd
```
 3 files changed, 203 insertions(+), 25 deletions(-)

## 2026-12-03 13:05 — Сохранение 2026-12-03 13:05
Изменено:
```
M	entities/player/player.gd
M	entities/zombie/enemy.gd
M	game/combat/combat.gd
M	game/ui/minimap.gd
M	weapons/core/weapon_controller.gd
M	weapons/pm/casing.gd
M	world/generator/grid_generator.gd
M	world/generator/street_build.gd
```
 8 files changed, 785 insertions(+), 574 deletions(-)

## 2026-12-03 16:42 — Сохранение 2026-12-03 16:42
Изменено:
```
M	entities/zombie/enemy.gd
```
 1 file changed, 58 insertions(+)

## 2026-12-03 17:20 — Сохранение 2026-12-03 17:20
Изменено:
```
A	tools/build_pm_model.py
M	weapons/core/weapon_controller.gd
M	weapons/core/weapons.gd
M	weapons/pm/parts/barrel.tscn
M	weapons/pm/parts/grip.tscn
M	weapons/pm/parts/magazine.tscn
M	weapons/pm/parts/slide.tscn
M	weapons/pm/pm_model.tscn
```
 8 files changed, 578 insertions(+), 160 deletions(-)

## 2026-12-03 18:46 — Сохранение 2026-12-03 18:46
Изменено:
```
M	tools/build_pm_model.py
M	weapons/pm/parts/grip.tscn
M	weapons/pm/parts/slide.tscn
M	weapons/pm/pm_model.tscn
M	weapons/pm/tools/export_pistol_grip.gd
M	weapons/pm/tools/export_pistol_parts.gd
M	weapons/pm/tools/export_pistol_stage2.gd
```
 7 files changed, 627 insertions(+), 379 deletions(-)

## 2026-12-03 19:16 — Сохранение 2026-12-03 19:16
Изменено:
```
M	tools/build_pm_model.py
M	weapons/pm/parts/grip.tscn
M	weapons/pm/parts/magazine.tscn
M	weapons/pm/parts/slide.tscn
M	weapons/pm/pm_model.tscn
```
 5 files changed, 185 insertions(+), 149 deletions(-)

## 2026-12-06 15:49 — Сохранение 2026-12-06 15:49
Изменено:
```
M	entities/player/player.gd
M	entities/zombie/enemy.gd
M	entities/zombie/enemy_model.tscn
M	game/combat/combat.gd
A	game/debug/test_mode.gd
A	game/debug/test_mode.gd.uid
M	game/main/main.gd
M	game/ui/menu.gd
A	game/ui/perf_hud.gd
A	game/ui/perf_hud.gd.uid
M	tools/build_pm_model.py
A	tools/check_buildings.gd
A	tools/check_buildings.gd.uid
M	tools/export_models.gd
R100	weapons/pm/tools/export_pistol_grip.gd	tools/legacy_pm/export_pistol_grip.gd
R100	weapons/pm/tools/export_pistol_grip.gd.uid	tools/legacy_pm/export_pistol_grip.gd.uid
R100	weapons/pm/tools/export_pistol_parts.gd	tools/legacy_pm/export_pistol_parts.gd
R100	weapons/pm/tools/export_pistol_parts.gd.uid	tools/legacy_pm/export_pistol_parts.gd.uid
R100	weapons/pm/tools/export_pistol_stage2.gd	tools/legacy_pm/export_pistol_stage2.gd
R100	weapons/pm/tools/export_pistol_stage2.gd.uid	tools/legacy_pm/export_pistol_stage2.gd.uid
M	weapons/core/weapon_controller.gd
M	weapons/pm/parts/grip.tscn
M	weapons/pm/parts/slide.tscn
M	weapons/pm/pm_model.tscn
A	world/generator/building_plan.gd
A	world/generator/building_plan.gd.uid
M	world/generator/street_build.gd
M	world/generator/street_skeleton.gd
```
 28 files changed, 983 insertions(+), 221 deletions(-)

## 2026-12-06 18:59 — Сохранение 2026-12-06 18:59
Изменено:
```
M	entities/zombie/enemy.gd
M	game/debug/test_mode.gd
M	game/ui/perf_hud.gd
A	tools/check_passages.gd
A	tools/check_passages.gd.uid
A	tools/dump_passages.gd
A	tools/dump_passages.gd.uid
M	weapons/core/weapon_controller.gd
M	world/generator/building_plan.gd
A	world/generator/facade_decor.gd
A	world/generator/facade_decor.gd.uid
M	world/generator/grid_generator.gd
A	world/generator/passage_geometry.gd
A	world/generator/passage_geometry.gd.uid
A	world/generator/passage_plan.gd
A	world/generator/passage_plan.gd.uid
M	world/generator/street_build.gd
```
 17 files changed, 1242 insertions(+), 33 deletions(-)

## 2026-12-07 00:40 — Сохранение 2026-12-07 00:40
Изменено:
```
A	finger_log.txt
A	finger_shots/2026-12-06_23-27-11_1.png
A	finger_shots/2026-12-06_23-27-11_1.png.import
A	finger_shots/2026-12-06_23-27-11_2.png
A	finger_shots/2026-12-06_23-27-11_2.png.import
A	finger_shots/2026-12-06_23-27-11_3.png
A	finger_shots/2026-12-06_23-27-11_3.png.import
A	finger_shots/2026-12-06_23-31-50_1.png
A	finger_shots/2026-12-06_23-31-50_1.png.import
A	finger_shots/2026-12-06_23-31-50_2.png
A	finger_shots/2026-12-06_23-31-50_2.png.import
A	finger_shots/2026-12-06_23-31-50_3.png
A	finger_shots/2026-12-06_23-31-50_3.png.import
A	finger_shots/2026-12-06_23-36-17_1.png
A	finger_shots/2026-12-06_23-36-17_1.png.import
A	finger_shots/2026-12-06_23-42-51_1.png
A	finger_shots/2026-12-06_23-42-51_1.png.import
A	finger_shots/2026-12-06_23-42-51_2.png
A	finger_shots/2026-12-06_23-42-51_2.png.import
A	finger_shots/2026-12-06_23-42-51_3.png
A	finger_shots/2026-12-06_23-42-51_3.png.import
A	finger_shots/2026-12-06_23-57-33_1.png
A	finger_shots/2026-12-06_23-57-33_1.png.import
A	finger_shots/2026-12-07_00-12-45_1.png
A	finger_shots/2026-12-07_00-12-45_2.png
A	finger_shots/2026-12-07_00-12-45_3.png
A	finger_shots/2026-12-07_00-12-45_4.png
A	finger_shots/2026-12-07_00-17-04_1.png
A	finger_shots/2026-12-07_00-17-04_2.png
A	finger_shots/2026-12-07_00-19-21_1.png
A	finger_shots/2026-12-07_00-19-21_2.png
A	finger_shots/2026-12-07_00-19-21_3.png
A	finger_shots/2026-12-07_00-23-46_1.png
A	finger_shots/2026-12-07_00-23-46_2.png
A	finger_shots/2026-12-07_00-23-46_3.png
A	finger_shots/2026-12-07_00-28-47_1.png
A	finger_shots/2026-12-07_00-28-47_2.png
A	finger_shots/2026-12-07_00-28-47_3.png
A	game/debug/finger.gd
A	game/debug/finger.gd.uid
M	game/main/main.gd
A	tools/show_ids.gd
A	tools/show_ids.gd.uid
M	world/generator/building_plan.gd
M	world/generator/facade_decor.gd
M	world/generator/grid_generator.gd
M	world/generator/street_build.gd
M	world/generator/street_skeleton.gd
A	world/materials/cobble.gdshader
A	world/materials/cobble.gdshader.uid
```
 50 files changed, 1687 insertions(+), 50 deletions(-)

## 2026-12-14 23:17 — Сохранение 2026-12-14 23:17
Изменено:
```
M	finger_log.txt
A	finger_shots/2026-12-07_00-12-45_1.png.import
A	finger_shots/2026-12-07_00-12-45_2.png.import
A	finger_shots/2026-12-07_00-12-45_3.png.import
A	finger_shots/2026-12-07_00-12-45_4.png.import
A	finger_shots/2026-12-07_00-17-04_1.png.import
A	finger_shots/2026-12-07_00-17-04_2.png.import
A	finger_shots/2026-12-07_00-19-21_1.png.import
A	finger_shots/2026-12-07_00-19-21_2.png.import
A	finger_shots/2026-12-07_00-19-21_3.png.import
A	finger_shots/2026-12-07_00-23-46_1.png.import
A	finger_shots/2026-12-07_00-23-46_2.png.import
A	finger_shots/2026-12-07_00-23-46_3.png.import
A	finger_shots/2026-12-07_00-28-47_1.png.import
A	finger_shots/2026-12-07_00-28-47_2.png.import
A	finger_shots/2026-12-07_00-28-47_3.png.import
A	finger_shots/2026-12-07_00-45-24_1.png
A	finger_shots/2026-12-07_00-45-24_1.png.import
A	finger_shots/2026-12-07_00-45-24_2.png
A	finger_shots/2026-12-07_00-45-24_2.png.import
A	finger_shots/2026-12-07_00-45-24_3.png
A	finger_shots/2026-12-07_00-45-24_3.png.import
A	finger_shots/2026-12-07_00-45-24_4.png
A	finger_shots/2026-12-07_00-45-24_4.png.import
A	finger_shots/2026-12-07_00-45-24_5.png
A	finger_shots/2026-12-07_00-45-24_5.png.import
A	finger_shots/2026-12-07_00-45-24_6.png
A	finger_shots/2026-12-07_00-45-24_6.png.import
A	finger_shots/2026-12-07_00-45-24_7.png
A	finger_shots/2026-12-07_00-45-24_7.png.import
M	game/debug/finger.gd
M	world/generator/facade_decor.gd
M	world/generator/grid_generator.gd
M	world/generator/street_build.gd
```
 34 files changed, 2480 insertions(+), 105 deletions(-)

## 2026-12-14 23:49 — Сохранение 2026-12-14 23:49
Изменено:
```
M	finger_log.txt
A	run_seed.sh
M	world/generator/facade_decor.gd
```
 3 files changed, 56 insertions(+), 27 deletions(-)

## 2026-12-16 14:19 — Сохранение 2026-12-16 14:19
Изменено:
```
M	finger_log.txt
M	game/debug/finger.gd
M	weapons/core/weapon_controller.gd
M	world/generator/facade_decor.gd
A	world/generator/facade_door.gd
A	world/generator/facade_door.gd.uid
A	world/generator/facade_trim.gd
A	world/generator/facade_trim.gd.uid
A	world/generator/facade_windows.gd
A	world/generator/facade_windows.gd.uid
M	world/generator/street_build.gd
```
 11 files changed, 474 insertions(+), 146 deletions(-)

## 2026-12-22 16:41 — Сохранение 2026-12-22 16:41
Изменено:
```
M	finger_log.txt
M	weapons/core/weapon_controller.gd
M	world/generator/facade_decor.gd
M	world/generator/grid_generator.gd
```
 4 files changed, 79 insertions(+), 83 deletions(-)

## 2026-12-22 18:28 — Сохранение 2026-12-22 18:28
Изменено:
```
M	finger_log.txt
M	game/debug/finger.gd
M	world/generator/street_build.gd
```
 3 files changed, 793 insertions(+), 28 deletions(-)

## 2026-12-28 15:39 — Сохранение 2026-12-28 15:39
Изменено:
```
M	finger_log.txt
M	game/debug/test_mode.gd
M	game/main/main.gd
M	game/ui/perf_hud.gd
M	world/generator/facade_decor.gd
M	world/generator/facade_door.gd
M	world/generator/facade_trim.gd
M	world/generator/facade_windows.gd
M	world/generator/street_build.gd
A	world/generator/wall_paint.gdshader
A	world/generator/wall_paint.gdshader.uid
```
 11 files changed, 923 insertions(+), 71 deletions(-)

## 2026-12-29 21:53 — Сохранение 2026-12-29 21:53
Изменено:
```
A	docs/weapons_table.csv
A	docs/weapons_table.csv.import
M	finger_log.txt
M	game/combat/leveling.gd
M	game/debug/test_mode.gd
A	game/debug/tuning_plate.gd
A	game/debug/tuning_plate.gd.uid
A	patch_stats_models.py
A	patch_workshop.py
A	weapons/core/weapon_blanks.gd
A	weapons/core/weapon_blanks.gd.uid
M	weapons/core/weapon_controller.gd
A	weapons/core/weapon_models.gd
A	weapons/core/weapon_tuning.json
M	weapons/core/weapons.gd
A	weapons/models/k-weapon-machinegun.glb
A	weapons/models/k-weapon-machinegun.glb.import
A	weapons/models/k-weapon-pistol.glb
A	weapons/models/k-weapon-pistol.glb.import
A	weapons/models/k-weapon-pistolsilencer.glb
A	weapons/models/k-weapon-pistolsilencer.glb.import
A	weapons/models/k-weapon-shotgun.glb
A	weapons/models/k-weapon-shotgun.glb.import
A	weapons/models/k-weapon-shotgunshort.glb
A	weapons/models/k-weapon-shotgunshort.glb.import
A	weapons/models/k-weapon-sniper.glb
A	weapons/models/k-weapon-sniper.glb.import
A	weapons/models/k-weapon-snipersand.glb
A	weapons/models/k-weapon-snipersand.glb.import
A	weapons/models/k-weapon-uzi.glb
A	weapons/models/k-weapon-uzi.glb.import
A	weapons/models/k-weapon-uzigold.glb
A	weapons/models/k-weapon-uzigold.glb.import
A	weapons/models/k-weapon-uzilong.glb
A	weapons/models/k-weapon-uzilong.glb.import
A	weapons/models/k-weapon-uzilonggold.glb
A	weapons/models/k-weapon-uzilonggold.glb.import
A	weapons/models/k-weapon-uzilongsilencer.glb
A	weapons/models/k-weapon-uzilongsilencer.glb.import
A	weapons/models/k-weapon-uzilongsilencergold.glb
A	weapons/models/k-weapon-uzilongsilencergold.glb.import
A	weapons/models/k-weapon-uzisilencer.glb
A	weapons/models/k-weapon-uzisilencer.glb.import
A	weapons/models/k-weapon-uzisilencergold.glb
A	weapons/models/k-weapon-uzisilencergold.glb.import
A	weapons/models/q-guns50-assaultrifle-1.glb
A	weapons/models/q-guns50-assaultrifle-1.glb.import
A	weapons/models/q-guns50-assaultrifle-2.glb
A	weapons/models/q-guns50-assaultrifle-2.glb.import
A	weapons/models/q-guns50-assaultrifle-3.glb
A	weapons/models/q-guns50-assaultrifle-3.glb.import
A	weapons/models/q-guns50-assaultrifle-4.glb
A	weapons/models/q-guns50-assaultrifle-4.glb.import
A	weapons/models/q-guns50-assaultrifle-5.glb
A	weapons/models/q-guns50-assaultrifle-5.glb.import
A	weapons/models/q-guns50-assaultrifle2-1.glb
A	weapons/models/q-guns50-assaultrifle2-1.glb.import
A	weapons/models/q-guns50-assaultrifle2-2.glb
A	weapons/models/q-guns50-assaultrifle2-2.glb.import
A	weapons/models/q-guns50-assaultrifle2-3.glb
A	weapons/models/q-guns50-assaultrifle2-3.glb.import
A	weapons/models/q-guns50-assaultrifle2-4.glb
A	weapons/models/q-guns50-assaultrifle2-4.glb.import
A	weapons/models/q-guns50-bayonet-2.glb
A	weapons/models/q-guns50-bayonet-2.glb.import
A	weapons/models/q-guns50-bayonet.glb
A	weapons/models/q-guns50-bayonet.glb.import
A	weapons/models/q-guns50-bipod.glb
A	weapons/models/q-guns50-bipod.glb.import
A	weapons/models/q-guns50-bullpup-1.glb
A	weapons/models/q-guns50-bullpup-1.glb.import
A	weapons/models/q-guns50-bullpup-2.glb
A	weapons/models/q-guns50-bullpup-2.glb.import
A	weapons/models/q-guns50-bullpup-3.glb
A	weapons/models/q-guns50-bullpup-3.glb.import
A	weapons/models/q-guns50-flashlight.glb
A	weapons/models/q-guns50-flashlight.glb.import
A	weapons/models/q-guns50-grip.glb
A	weapons/models/q-guns50-grip.glb.import
A	weapons/models/q-guns50-pistol-1.glb
A	weapons/models/q-guns50-pistol-1.glb.import
A	weapons/models/q-guns50-pistol-2.glb
A	weapons/models/q-guns50-pistol-2.glb.import
A	weapons/models/q-guns50-pistol-3.glb
A	weapons/models/q-guns50-pistol-3.glb.import
A	weapons/models/q-guns50-pistol-4.glb
A	weapons/models/q-guns50-pistol-4.glb.import
A	weapons/models/q-guns50-pistol-5.glb
A	weapons/models/q-guns50-pistol-5.glb.import
A	weapons/models/q-guns50-pistol-6.glb
A	weapons/models/q-guns50-pistol-6.glb.import
A	weapons/models/q-guns50-revolver-1.glb
A	weapons/models/q-guns50-revolver-1.glb.import
A	weapons/models/q-guns50-revolver-2.glb
A	weapons/models/q-guns50-revolver-2.glb.import
A	weapons/models/q-guns50-revolver-3.glb
A	weapons/models/q-guns50-revolver-3.glb.import
A	weapons/models/q-guns50-revolver-4.glb
A	weapons/models/q-guns50-revolver-4.glb.import
A	weapons/models/q-guns50-revolver-5.glb
A	weapons/models/q-guns50-revolver-5.glb.import
A	weapons/models/q-guns50-scope-1.glb
A	weapons/models/q-guns50-scope-1.glb.import
A	weapons/models/q-guns50-scope-2.glb
A	weapons/models/q-guns50-scope-2.glb.import
A	weapons/models/q-guns50-scope-3.glb
A	weapons/models/q-guns50-scope-3.glb.import
A	weapons/models/q-guns50-shotgun-1.glb
A	weapons/models/q-guns50-shotgun-1.glb.import
A	weapons/models/q-guns50-shotgun-2.glb
A	weapons/models/q-guns50-shotgun-2.glb.import
A	weapons/models/q-guns50-shotgun-3.glb
A	weapons/models/q-guns50-shotgun-3.glb.import
A	weapons/models/q-guns50-shotgun-4.glb
A	weapons/models/q-guns50-shotgun-4.glb.import
A	weapons/models/q-guns50-shotgun-sawedoff.glb
A	weapons/models/q-guns50-shotgun-sawedoff.glb.import
A	weapons/models/q-guns50-shotgun-shortstock.glb
A	weapons/models/q-guns50-shotgun-shortstock.glb.import
A	weapons/models/q-guns50-silencer-1.glb
A	weapons/models/q-guns50-silencer-1.glb.import
A	weapons/models/q-guns50-silencer-2.glb
A	weapons/models/q-guns50-silencer-2.glb.import
A	weapons/models/q-guns50-silencer-3.glb
A	weapons/models/q-guns50-silencer-3.glb.import
A	weapons/models/q-guns50-silencer-long.glb
A	weapons/models/q-guns50-silencer-long.glb.import
A	weapons/models/q-guns50-silencer-short.glb
A	weapons/models/q-guns50-silencer-short.glb.import
A	weapons/models/q-guns50-sniperrifle-1.glb
A	weapons/models/q-guns50-sniperrifle-1.glb.import
A	weapons/models/q-guns50-sniperrifle-2.glb
A	weapons/models/q-guns50-sniperrifle-2.glb.import
A	weapons/models/q-guns50-sniperrifle-3.glb
A	weapons/models/q-guns50-sniperrifle-3.glb.import
A	weapons/models/q-guns50-sniperrifle-4.glb
A	weapons/models/q-guns50-sniperrifle-4.glb.import
A	weapons/models/q-guns50-sniperrifle-5.glb
A	weapons/models/q-guns50-sniperrifle-5.glb.import
A	weapons/models/q-guns50-sniperrifle-6.glb
A	weapons/models/q-guns50-sniperrifle-6.glb.import
A	weapons/models/q-guns50-stock.glb
A	weapons/models/q-guns50-stock.glb.import
A	weapons/models/q-guns50-submachinegun-1.glb
A	weapons/models/q-guns50-submachinegun-1.glb.import
A	weapons/models/q-guns50-submachinegun-2.glb
A	weapons/models/q-guns50-submachinegun-2.glb.import
A	weapons/models/q-guns50-submachinegun-3.glb
A	weapons/models/q-guns50-submachinegun-3.glb.import
A	weapons/models/q-guns50-submachinegun-4.glb
A	weapons/models/q-guns50-submachinegun-4.glb.import
A	weapons/models/q-guns50-submachinegun-5.glb
A	weapons/models/q-guns50-submachinegun-5.glb.import
A	weapons/models/q-guns50-tripod.glb
A	weapons/models/q-guns50-tripod.glb.import
A	world/generator/roof_skeleton.gd
M	world/generator/street_build.gd
```
 157 files changed, 5449 insertions(+), 53 deletions(-)
