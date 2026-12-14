# WP-V.3 — Boss scene: ควายป่าคลั่งโซ่ with chain-break (M1, docs/17)
Owner: **Claude-local** (SCENE + small core) · Needs: WP-V.2 data (merged), WP-4.B BossDirector, WP-V.1 game flow for the arena entry point
Lead: Claude (cloud LEAD) · Decisions: docs/17 D-1 (this boss), D-2 (it is freed, not killed)

## Goal
A playable boss fight in a greybox field arena: 3 phases, a chain to break in each, an enrage timer, and an ending
where the buffalo is freed. Art comes later from Codex (V.7); use placeholders until then.

## Data (read-only for this WP)
- `data/defs/enemies/boss_chain_buffalo.json`. The boss block contract is in docs/13 under "WP-V.2".
- Actions `buffalo_horn_toss` (atk_a), `buffalo_stomp` (atk_b, area), `buffalo_charge` (atk_c, charge), `buffalo_chain_whip` (atk_d, wide), weapon `beast_horn`.
- All numbers are drafts. Change them in data with a sim run, never in code.

## Do
1. `game/enemies/boss_controller.gd` extends the enemy controller: create a `BossDirector`, feed `on_health`, `advance(delta, engaged)`,
   pass `actions()/telegraph()` to `EnemyBrain.set_actions`, `apply_to(ctx)` on its outgoing hits, and block attacks plus set poise immunity while `transitioning()`.
2. Max HP = derived HP × `boss.hp_scale`.
3. Chains: one `HurtboxArea` per chain, with its own HP = `hp_pct` × boss max HP, active only in its phase. Clamp boss HP at the next threshold
   (the last chain clamps at 1 HP) while the phase's chain stands. On break: a chain-break signal on CombatBus for HUD/VFX, unclamp, and a poise break on the boss.
4. `on_defeat == "freed"`: at 0 HP, no death. Emit a `boss_freed(boss_id)` signal, play a placeholder calm-down, and show `freed_key` as a banner.
   WP-V.9 hooks the field's rust→freed swap to this signal.
5. Leash: `reset()`, full HP, chains restored.
6. HUD: boss bar with the Thai name from `label_key`, phase ticks at the thresholds, and chain pips.
7. Telegraph: a ground decal sized from the action's hitbox, shown for the telegraph time. Charge shows a lane.

## Acceptance
- Scene test (`tests/scenes/test_boss_wpv3.gd`): drive damage through all phases and confirm the HP clamp holds until each chain breaks,
  `boss_freed` fires once, there is no death or loot, and a leash restores everything.
- A 10-minute seeded soak with an idle player: no stuck state, and enrage starts at 300 s of engaged time.
- Owner plays it once with placeholders: the fight is readable, and freeing the boss feels like the end of the slice.

## Don't
- Don't change `core/contracts/` signatures or the numbers in data/ without a sim.
- Don't add loot from the boss body.
- Don't name new characters or lore.
