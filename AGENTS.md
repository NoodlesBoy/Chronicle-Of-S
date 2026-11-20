# Medusam / Chronicles of S

Godot 4.7.2, GDScript, 2D. `project.godot` is the project root. The starting snapshot is V1.5 with the integrated VFX; continue this repository rather than copying another version folder over it.

## Start and scope
- If `.codegraph/` exists, use CodeGraph before text search to locate or understand code. Otherwise skip CodeGraph; indexing is the user's decision.
- Read only files needed for the task. Before changing combat, movement, pickups, quiz, camera or map presentation, consult `docs/VFX_REGISTRY.md` for affected hooks.
- Preserve authored map geometry/props and PIC gameplay rules unless the current user request changes them. Keep user-authored art/audio and resource paths/UIDs.
- Ultimate VFX is deferred by the user. Preserve existing Ultimate data/gameplay; implement new Ultimate VFX only when requested.
- Change approved VFX appearance/timing only within the user's requested scope. Keep the current quiet electrical/steam profiles as the baseline.

## Git workflow
- The initial import establishes `main`; later tasks use a short-lived feature/fix branch from current main.
- Inspect working changes before editing; preserve concurrent human work. Keep commits scoped and explain the VFX impact.
- Use Pull Requests and review before merging. Merge/publish when the user authorizes it; do not force-push main or rewrite shared history.
- Track Godot source, asset import settings and script/shader `.uid` sidecars. Keep cache/build/test output ignored. Binary assets follow `.gitattributes` and Git LFS.

## Validation
- Use `tools/verify-vfx.ps1 -GodotPath <engine>`; select affected tests for a small edit and all 32 for an integration or release.
- A clean clone must regenerate `.godot` from source. Never rely on copying an old UID/class cache.
- Check affected visuals in native Godot gameplay and label source-only/headless checks honestly. Report remaining checks.
- Save durable decisions in concise docs; do not repeatedly scan the whole game or restructure unrelated scenes.
