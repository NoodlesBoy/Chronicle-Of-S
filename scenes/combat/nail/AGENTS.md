# Combat and slash presentation
Consult `docs/VFX_REGISTRY.md`. `nail_combat.gd` owns accepted attacks/damage; renderers own the image. Preserve V1.5 unarmed support and real damage. Contact feedback starts only after receive_hit accepts, never on a miss/rejected hit. Keep startup synchronization and ownership-safe hit-stop/material cleanup when tuning visuals.
