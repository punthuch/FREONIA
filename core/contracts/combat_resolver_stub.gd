## Stub resolver so SCENE work can start before WP-1.3 lands.
## Same signature as core/combat/combat_resolver.gd. Always returns 1 neutral damage.
class_name CombatResolverStub
extends RefCounted

static func resolve(ctx: CombatContext, _defs: Variant = null) -> CombatResult:
	var r := CombatResult.new()
	r.hit = true
	r.damage = 1
	r.parried = ctx.defense_state == &"parry_window"
	if r.parried:
		r.damage = 0
	r.components = [{"type": &"impact", "element": &"neutral", "amount": r.damage}]
	return r
