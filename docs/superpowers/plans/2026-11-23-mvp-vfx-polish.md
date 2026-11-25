# MVP VFX polish implementation plan

> **For agentic workers:** implement sequentially with executing-plans; use the existing Godot checks and native gameplay capture. Keep changes reviewable on feature/vfx-mvp-polish.

**Goal:** Improve jump, ground dust, laser, pickup and quiz readability without increasing screen coverage or changing accepted gameplay events.

**Architecture:** Retain the current adapters, reward/quiz owners, bounded pools and editable world resource. Refine their native drawing and dust mask. No new runtime dependencies or imported media.

**Tech Stack:** Godot 4.7.2, GDScript, canvas drawing, existing GPU particles.

**Spec:** docs/vfx/VFX-MVP-7-HieuUng-20-11.vi.md and the user's continuation request on 23/11/2026.

## Global constraints
- Preserve PIC geometry, props, gameplay timing/collision, resource paths/UIDs, rewards and audio.
- Keep the quiet electrical/steam profiles; no environmental expansion.
- Ultimate VFX remains deferred. Keep the merged dash lifetime of 0.32 seconds.
- Use the existing polished_world.tres controls in Local Inspector.
- Work from merged main e3cb701; do not push or merge without authorization.

## Design and tradeoff
Use tapered open jump strokes, low irregular dust, fine directional laser charge/contact, staggered pickup fragments and a drawn quiz result mark. Native drawing preserves sharp silhouettes at gameplay scale; more video sprites or broad glow would add coverage and asset overhead.

## Review focus
- Accepted jump/double jump versus rejected input: never invent floor dust in midair.
- Pools recolor from the current profile without modifying a shared source material.
- Laser warning wraps with the actual timer, both orientations and tiny spans.
- Pickup fragments arrive in sequence; pause/teleport/respawn and rewards remain owned by existing code.
- Quiz marks remain readable after reveal, with mouse/keyboard focus and paused UI intact.

## Tasks
- [x] Record baseline: five targeted checks and native before capture.
- [x] Movement: extend the existing dust profile regression, verify failure, refine jump strokes and ground-dust mask, refresh both pooled tints, run movement/lifecycle checks.
- [x] Laser: refine active beam and warning/contact drawing only, run timer/contact checks.
- [x] Pickup/quiz: verify staggered-arrival regression fails, add staggered travel with bounded trails and restrained result/focus drawing, run reward/pause/input checks.
- [x] Validate all 32 checks, render native gameplay after capture and inspect before/after.
- [x] Review the diff and update VFX registry plus Vietnamese tuning instructions. Leave branch ready for the user to review/commit/push.

## Implementation notes
- The movement regression reproduced stale pooled tint before the fix. Pickup regression reproduced simultaneous arrival before the fix.
- A phase sweep reproduced polygon precision loss at world coordinates near 100000; rendering each ribbon in local coordinates passed the existing large-coordinate movement fixture.
- Native baseline capture completed 1290 frames with zero failed checks. Existing terrain UID fallback warnings were present before this work; map assets are outside this visual pass.

## Final verification and review
- Final source: 32/32 checks PASS after the review fixes and dust emitter placement adjustment; existing import PASS produced the new script UID.
- Native gameplay: 1290 frames PASS, including actual misses/hits, dash, accepted/rejected jumps, running/idle dust, live laser, real S3 reward and quiz wrong/correct/close. A separate 30 fps clip contains the five polished groups.
- Review P2 focus finding: fixed with actual focus/disabled-answer regression RED→GREEN. Result status remains independent.
- Review P2 short-warning finding: fixed with bounded geometry for 8×8, 16×8, 8×16 and normal orientations, regression RED→GREEN.
- Review pool-material finding: unified allocation/replacement through private duplicated process materials, freed-slot regression RED→GREEN.
- Review far-coordinate note: build jump samples as local offsets from the start, avoiding world-coordinate quantization and a redundant conversion allocation. The existing 100000-coordinate movement/visual fixture passes.
- Scope review: no map scenes/props, physics/timer/reward/input rules, audio assets, quiet environment settings or Ultimate VFX changed. No commits, pushes, merges or ZIP created in this pass.

## Follow-on refinement requested by the user
- [x] Compare foot dust with a native dark/light probe; confirm overly thin coverage/low opacity, not a missing accepted trigger.
- [x] Expose Dust Size, Jump Stroke Width and Pickup Arc Height; keep existing profile defaults compatible.
- [x] Add live dust size regression (running and both impact sides), RED→GREEN.
- [x] Apply two-tone ground-dust-only ink, slightly thicker jump strokes, eased low pickup arc and a fine keyline over bright art.
- [x] Review incremental delta independently. Smoke/electrical branches and profile serialization stayed compatible.
- [x] Address the pickup tip precision finding with empty-geometry contract tests and guarded drawing. The fixed-frame smoke fixture alone did not report an error; direct subpixel geometry coverage verifies the guard.
- [x] Final source: full 32/32 PASS, native gameplay 1290 frames / 0 failures, new 30 fps clip v2; previous preview retained.
