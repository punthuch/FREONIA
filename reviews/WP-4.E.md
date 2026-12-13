# WP-4.E Elements (CORE)

## Scope
- Contract commit: `CombatContext.defender_element` (default neutral) and `defender_resist` ({damage_type: r}). The branch also merges the unmerged Q-11 branch, because both change the same contract file.
- `core/elements/element_matrix.gd` (`ElementMatrix`) provides the factor, type resistance with clamp, and rules validation. All numbers are in `combat_rules.json` "elements" (draft: 1.25 / 0.8 / 0.85 / 1, r −0.5..0.9).
- `CombatResolver`: the neutral stubs are removed. Each component gets ratio × element factor × (1 − r) before ADR-003 rounding, then barrier in component order.
- `DefRegistry`: skill@1 optional `element` and `components` are validated, and a bad value gives a readable `load_error`.

## Choices to confirm (docs/06 Q-12)
- The cycle arrow means "beats the next": earth beats water, water beats fire, fire beats wind, wind beats earth. Reversing it is a data change.
- Neutral on either side = 1. Cross-group pairs (e.g. fire against divine) = 1.
- An attacker element override (weapon coating, docs/15) is not in this WP. For now a hit takes its element from the skill.

## Tests
`tests/core/test_elements.gd` covers:
- the full 7×7 matrix and the resist clamp at both ends;
- bad r values;
- 11 rejected rule blocks and 6 rejected skill blocks;
- a real load failure with its reason;
- resolver values: fire→wind 25, fire vs water 16, fire vs fire 17, resist 0.5 → 13, clamps → 2 and 30;
- an unknown element giving null;
- a two-component hit with per-part rounding, barrier order, and ×1.05 before elements.

Existing tests are unchanged and pass (neutral = 1).

```
godot --headless --path . --script tests/core/test_elements.gd → Element failures: 0
godot --headless --path . --script tests/run_all.gd           → Suites: 31, failures: 0 (exit 0)
```
