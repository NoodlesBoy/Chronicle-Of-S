# Boss and three original enemy VFX

User scope: add cyber combat presentation to existing bosses and Scrap Mite / Patrol Eye / Security Crawler. Preserve authored maps, accepted damage semantics, AI timing and all prior MVP polish. No Ultimate VFX or publishing.

1. Verify actual prefab/room usage and current working branch; snapshot affected source.
2. Add finite electric contact/shutdown drawing through existing event_vfx, with tiny accepted-health-loss hooks before enemy deletion.
3. Attach a read-only attack adapter to current actor/controller bosses and attacking small enemies. Read enum states and native progress; no copied gameplay timers or new hazard geometry.
4. Verify rejected hits, lethal dispatch, state fidelity, intro/shield/counter/stun suppression, budgets, pause and room cleanup. Keep old checks passing.
5. Review code, inspect actual Godot render and record a reproducible native preview. Document Inspector controls and leave source uncommitted for user review.

Design choice: finite shared room-owned cues plus actor-owned state reader instead of adding attack logic to each AI. Source-only procedural strokes/chips avoid video backgrounds and keep all settings editable in engine. Existing authored boss beams/projectiles/shockwaves remain authoritative.
