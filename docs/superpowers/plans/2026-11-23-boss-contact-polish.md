# Boss combat contact polish

User requests a visibly richer boss fight after the basic VFX pass. Keep Hollow Knight clarity and a cyborg electric palette; no oversized starbursts, map changes, altered AI/damage/rewards or Ultimate VFX.

Design: take a read-only boss HP snapshot around the existing accepted melee query. Only actual HP reduction can upgrade the existing boss-hit cue into a surface-anchored strike. This avoids treating Neo counters or iPhone shields as damage. The same room-owned finite cue gains a short tapered contact stroke, asymmetric electric forks, tiny steel flecks and a delayed open armor arc. Combo 1/2/3 alters direction and layers; finisher has more energy without a filled aura. Armor afterglow follows a weakly referenced hurtbox for at most 0.3 s and cancels on teleport/death/room removal. No temporary actor material replacement.

1. Add a failing check for accepted-only contact capture, exact damaged drone, combo and mute/cleanup.
2. Add the presentation payload hook to NailCombat.query_hits and upgrade existing BossVFX/event_vfx without double emission. Expose size, armor gain, duration controls in polished_world.
3. Differentiate boss attack accents with short weapon crescents while retaining original warning footprints and timing.
4. Run affected checks, review the scoped delta, verify actual Godot melee in authored rooms and export a short controlled preview. Document controls; leave uncommitted for user review.
