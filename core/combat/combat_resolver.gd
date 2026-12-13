class_name CombatResolver
extends RefCounted

const Rounding = preload("res://core/math/rounding.gd")

static func resolve(ctx: CombatContext, defs: DefRegistry) -> CombatResult:
	if ctx == null or defs == null or ctx.defender_armor < 0: return null
	var rules := defs.combat_rules
	if not defs.skills.has(ctx.skill_id) or rules.is_empty(): return null
	if not rules.quality.has(ctx.quality_hint) or not rules.defense.has(ctx.defense_state): return null
	var attack: Variant = defs.attack(ctx.weapon_id, ctx.attacker_attrs, ctx.mastery)
	if attack == null: return null
	var skill: Dictionary = defs.skills[ctx.skill_id]
	var result := CombatResult.new()
	result.quality = &"normal" if ctx.assisted and ctx.quality_hint == &"perfect" else ctx.quality_hint
	if result.quality == &"miss": return result
	result.hit = true
	var defense := ctx.defense_state
	if defense == &"parry_window":
		result.parried = skill.parryable
		if not result.parried: defense = &"none"
	var kind := defs.damage_type(ctx.weapon_id)
	if not result.parried:
		var raw: float = attack * skill.multiplier + skill.flat
		raw *= rules.quality[result.quality]
		if ctx.assisted: raw *= rules.assist_multiplier
		raw *= _element_factor() * _resistance_factor() * rules.defense[defense]
		raw *= rules.armor_constant / (float(rules.armor_constant) + ctx.defender_armor)
		if not is_finite(raw) or raw >= 9223372036854775808.0: return null
		result.damage = maxi(0, Rounding.round_away(raw) - _absorbed())
		result.poise_damage = Rounding.round_away(skill.poise_damage)
	result.components = [{"type":kind, "element":&"neutral", "amount":result.damage}]
	return result

# P1 has a single neutral component and no active barriers.
static func _element_factor() -> float:
	return 1.0

static func _resistance_factor() -> float:
	return 1.0

static func _absorbed() -> int:
	return 0
