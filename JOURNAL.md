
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
