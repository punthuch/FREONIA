# WP-V.4 — Field enemies (M1, docs/17)

- **Owner:** LOCAL (data and scene). CLOUD may retune the data later.
- **Status:** done locally on 2026-12-14.

## Enemies

Both come from docs/08's list for `region_rice_plain`. No new lore.

| id | Thai | level | weapon | actions | role |
|---|---|---|---|---|---|
| `wild_cock` | ไก่ชนป่า | 1 | `beak_spur` (pierce) | `cock_peck`, `cock_spur_leap` | fast, frail, short telegraph |
| `field_ghost` | ผีหัวไร่ปลายนา | 3 | `ghost_touch` (spiritual) | `ghost_swipe`, `ghost_wail` (area) | slow, tougher, long telegraph |

## Draft numbers

Measured in the scene against the Lv1 warrior (190 HP, basic hit about 30):

| | HP | its hit on the player | player hits to defeat it |
|---|---|---|---|
| wild_cock | 154 | about 18 | about 5 |
| field_ghost | 204 | about 21 | about 7 |

These are drafts. Tune them in data with a sim run.

## Scene

`scenes/field/rice_field.tscn` is the greybox field. Its layout is in `data/defs/flow/rice_field.json`:
- spawn points;
- `goal_defeats` 6;
- `respawn_sec` 6;
- exit flag `cleared_rice_field`.

How it plays:
- Hits take HP on both sides, so a defeat leads to the flow's retry.
- A defeated enemy is removed and respawns at its spot after `respawn_sec`.
- Each enemy has its own actor id (`EnemyController.instance_tag`), e.g. `wild_cock_1`.
- Bodies are placeholders until V.7 art. The paper doll is used automatically once `assets/paperdoll/<id>/` exists and is listed in `paperdoll_characters.json`.
- The showcase flow's `field` step now loads this scene.

## Not yet

- EXP and level-up from these defeats: the progression wiring is not in the scene yet.
- Paper-doll art (V.7).
- The rust look of the field (V.8/V.9).

## Tests

`tests/scenes/test_field_wpv4.gd` checks:
- the data is valid;
- each enemy gets its own id;
- hits take HP;
- defeats are counted, removed and respawned;
- the exit flag fires once.

It also runs a 5-minute fight loop with a defeat every 20 s, in which no enemy stays idle for more than 10 s.
