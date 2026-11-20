# Medusam VFX registry — V1.5 baseline

This is the preserved, integrated baseline, not a claim that a human has approved every new visual. Seven active MVP groups; Ultimate VFX deferred. The integrated snapshot has 32 checks and a native seven-section preview. Update only the rows affected by the current task.

| Group | Actual implementation / accepted trigger | Editable resource | Relevant checks |
| --- | --- | --- | --- |
| Slash | `scenes/combat/nail/nail_combat.gd` selects startup/variant; `horizontal_slash.gd`, `clean_crescent.gdshader`, `slash_visual.gd` render. Keep `unarmed_mode` and damage separate. | `assets/vfx/sam/hollow_knight_style.tres` | clean_first_slash_test, complete_vfx_art_test, vfx_v13_test |
| Contact | `hit_feedback.gd`, `flow_impact.gd[shader]` consume accepted hit_confirmed, no miss/rejected-hit cue. Respawn cancels owned flash/time-scale/impact. | Same combat resource | mvp_combat_lifecycle_test, vfx_combat_polish_test |
| Dash | `scenes/vfx/particles/movement_particles.gd`, `dash_ghost.gdshader` observe accepted Sam dash; capped ghosts/trail expire on death, respawn, teleport/room change. | `assets/vfx/world/polished_world.tres`: Feet and Dash | long_dash_vfx_test, vfx_v13_lifecycle_test |
| Jump | Sam `jump_started(is_air_jump)` signal → `scenes/vfx/jump_feedback.gd`. V1.5 has ground/double jump; do not restore old wall-climb while merging VFX. | Same world resource: Jump and Run Dust | mvp_jump_dust_test |
| Run/jump/landing dust | Movement adapter + `particle_factory.gd`; grounded distance drives sparse run pool, takeoff uses last floor point, air jump has no floor puff. | Jump and Run Dust / Feet and Dash / Ground Response | mvp_jump_dust_test, ground_response_vfx_test, vfx_world_polish_test |
| Laser | `scenes/levels/hanoi_research/timed_laser.gd` retains real timer/collision; `laser_warning_vfx.gd` / `laser_contact_vfx.gd` draw warning/endpoints. | World resource: Map Response / Laser Contact | laser_warning_vfx_test, laser_contact_vfx_test |
| Pickup | Accepted `research_data.gd` and `memory_chip_pickup.gd` attach `environment/pickup_receipt.gd` to receiver. Keep reward/collected guards, popup pause, restore silence. New PIC DanangItems' own presentations remain intact. | World resource: Pickup Receipt | pickup_receipt_vfx_test, v15_migration_test |
| Quiz | `scenes/progression/upgrades/quiz_panel.gd` owns selection/reward; `scenes/vfx/quiz_feedback.gd` draws. Mouse/keyboard focus must agree; correct/wrong mark persists until reset/close. | World resource: Quiz Feedback | mvp_quiz_readability_test, quiz_feedback_vfx_test |

## Existing supporting presentation
- `event_vfx.gd`, `transient_cue.gd`: finite door/equipment feedback, accepted-only guards; door_vfx_test, vfx_equipment_test.
- `boss_feedback.gd`: existing M8/M7/mini observers; boss_feedback_vfx_test. Red Centaur was removed by PIC in V1.5 and is not restored. New coastal bosses retain PIC code.
- `environment/environment_overlay_adapter.gd`: runtime-owned environment only for Hanoi_R01/R02/R03, never new props/collisions. `environment_overlay_layouts.gd` plus actual existing platform geometry select placement.
- Approved quiet controls: `assets/vfx/world/balanced_electrical_field.tres` (bolt cap1/14s, spark cap1/12s), `r0[1-3]_environment_overlay.tres`, `r02_lab_atmosphere.tres`, `polished_world.tres`. Preserve the user's own lightning atlas in `assets/vfx/environment/user_lightning_preview/`.
- Movement/world reset clears owned `world_vfx_transients`, contact and short audio; persistent room art/ambience stays owned by its original controller.
- `systems/audio/game_audio.gd`, `actor_motion_audio.gd`; `assets/audio/gameplay/mix.tres` controls the integrated supplied audio. Original source audio remains unchanged; Music/.gdignore excludes unsupported originals from import while converted gameplay tracks are used. game_audio_integration_test covers pause/mute/dedup/zone continuity.

## Compatibility when editing gameplay
Preserve accepted signal semantics and NodePaths, current receiver receive_hit behavior, actor feet/scale, material/time-scale ownership, PAUSABLE world presentation and ALWAYS quiz UI. Preserve UID/import sidecars. A gameplay change can legitimately require a hook adjustment; make that explicit and test the affected path. A reference surviving Git merge does not by itself prove the effect still plays.

## Test entry point
`tools/verify-vfx.ps1 -GodotPath <Godot4.7.2>` reads `tests/vfx-checks.json`; all 32 on integration, targeted names for a scoped edit. Native visual review is separate. The first V1.5 integration proof is recorded in docs/vfx/VFX-MVP-7-HieuUng-20-11.vi.md. No new Ultimate VFX is claimed.
