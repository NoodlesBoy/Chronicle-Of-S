# Opening V1.5 without a previous Godot cache

The initial source-only import reproduced an editor startup failure: MetroidvaniaSystem tried to load its main panel by UID before Godot's first filesystem scan had registered that UID. Seven addon files now use the same resources' explicit `res://` paths for those loads; no map logic, timing or UI content was changed.

The V1.5 source also reused two script UIDs: `world/room_base.gd` versus `levels/hollow_opening/opening_room.gd`, and the two `terrain_polygon.gd` copies. The world scripts keep their original UIDs. The opening copies receive unique Godot-generated UIDs; the old terrain prefab's script UID reference is updated to match. Its geometry and properties remain unchanged.

Track generated script/shader `.uid` files. Engineering reference CSVs in `docs/` are not localization assets; `docs/.gdignore` keeps them out of Godot's import pipeline while retaining them in Git. Text line endings are normalized to LF by `.gitattributes`; binary source assets remain byte-identical.

Validation is a source checkout with no `.godot` directory, a fresh batch editor import, and the 32 native headless checks in `tests/vfx-checks.json`. The launcher uses recovery mode only for batch asset import: the MetSys editor UI leaks Dummy renderer/text resources when instantly closed in headless import mode, while runtime checks do not need that UI. Runtime checks then run normally, with all game autoloads and scripts enabled. Open Godot normally for the editor UI and native visual review. No old class/UID/import cache is copied to make checks pass. The source-only failure log and setup audit remain outside the published project; run the provided launcher to reproduce validation locally.
