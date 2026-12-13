extends RefCounted
## Derived stats v2 (END rebalance approved 2026-12-13). Draft formulas; equipment armor is added by the equipment system.
static func calculate(a: Dictionary) -> Dictionary:
	return {"max_hp": 100 + 7 * a.END + 2 * a.PWR, "max_mp": 40 + 5 * a.MND + 2 * a.FOC, "max_stamina": 50 + a.END + a.PWR + a.SPD, "armor": floori(a.END / 2.0), "arcane_resistance": 2 * a.MND + a.FOC, "accuracy_rating": 2 * a.FOC + a.DEX, "poise": 30 + a.END + a.PWR}
