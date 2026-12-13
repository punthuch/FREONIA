# WP-4.R Elemental reactions (CORE)

## Scope
- `data/defs/reactions/` holds 7 `reaction@1` rows for the docs/03 pairs. Their Thai names are in strings.csv: เพลิงวายุ, วังวนวารี, ธรณีโคลน, เพลิงปฐพี, ม่านไอน้ำ, พายุทราย, ชำระอาถรรพ์.
- `data/defs/rules/reaction_rules.json`: icd 2 s, aura 6 s (draft).
- `core/elements/reaction_detector.gd` (`ReactionDetector`): per-target aura and internal cooldown, `on_combat_event`, the `reaction_triggered` signal, `tick` and `forget`.
- This branch builds on WP-4.E (element list and components).

## Choices to confirm (docs/06 Q-13)
- **Ownership:** the attacker of the hit that triggers the reaction owns it.
- **Order:** pairs are unordered.
- **Cooldown:** while it runs, the new element replaces the aura.
- **Multi-element hits:** at most one reaction per hit.
- **Bonus damage:** a percentage of the triggering hit's final damage.
- **Effects:** the reaction effects (bonus % and statuses) are my placeholders, because docs/03 does not define them.

| Reaction | Pair | Bonus | Effect |
|---|---|---|---|
| เพลิงวายุ | fire+wind | 30% | burn 4 s |
| วังวนวารี | water+wind | 15% | slow 3 s |
| ธรณีโคลน | earth+water | 10% | root 2 s |
| เพลิงปฐพี | earth+fire | 25% | armor break 5 s |
| ม่านไอน้ำ | water+fire | 20% | weaken 3 s |
| พายุทราย | earth+wind | 15% | stagger 1 s |
| ชำระอาถรรพ์ | divine+occult | 40% | cleanse curse |

Statuses are reported in the reaction payload. The WP-4.S effect manager applies them.

## Tests
`tests/core/test_reactions.gd` covers:
- data: 7 pairs, Thai names, 12 rejected rows, a duplicate pair, bad rules;
- triggering and ownership, the payload, aura consumption;
- unordered pairs, the cooldown blocking and expiring, the cooldown being per target;
- cleanse, aura refresh, neutral ignored, an unrelated pair, aura expiry;
- misses and parries, a two-component hit reacting once, `forget`, invalid deltas.

```
godot --headless --path . --script tests/core/test_reactions.gd → Reaction failures: 0
godot --headless --path . --script tests/run_all.gd            → Suites: 32, failures: 0 (exit 0)
```
