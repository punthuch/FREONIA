# ADR-003 — Rounding & barrier ordering
Status: accepted (WP-1.8, LEAD; owner may override)

1. All multipliers are applied in float. Rounding happens ONCE per damage component, after armor/resistance and BEFORE barrier: `pre = round_half_away_from_zero(raw*quality*element*(1-r)*defense*armor_factor*assist)`, then `pre = max(0, pre)`.
2. Barrier is an integer pool. For each component in `components` array order: `absorbed = min(barrier, pre)`; `barrier -= absorbed`; `amount = pre - absorbed`. Barrier never produces negative damage and is never restored by overflow.
3. Component order is fixed by the skill definition (data), not by type. Single-component skills are unaffected.
4. Total `damage = Σ amount`. Poise damage is rounded with the same rule, independently, and is NOT reduced by barrier (provisional).
5. Resource ratio changes (WP-1.4) use the same rounding function. One shared helper: `core/math/rounding.gd::round_away(x: float) -> int`.
