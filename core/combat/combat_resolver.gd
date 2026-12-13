class_name CombatResolver
extends RefCounted

const Rounding = preload("res://core/math/rounding.gd")
const QUALITY_ORDER: Array[StringName] = [&"glancing", &"normal", &"critical", &"weak_point", &"perfect"]

static func resolve(ctx: CombatContext, defs: DefRegistry) -> CombatResult:
	if ctx == null or defs == null or ctx.rng == null or ctx.defender_armor < 0 or ctx.defender_barrier < 0: return null
	if not is_finite(ctx.attacker_damage_mult) or ctx.attacker_damage_mult < 0.0: return null
	var rules := defs.combat_rules
	if not defs.skills.has(ctx.skill_id) or rules.is_empty(): return null
	if not rules.quality.has(ctx.quality_hint) or not rules.defense.has(ctx.defense_state): return null
	var attack: Variant = defs.attack(ctx.weapon_id, ctx.attacker_attrs, ctx.mastery)
	if attack == null: return null
	var skill: Dictionary = defs.skills[ctx.skill_id]
	var elements: Dictionary = rules.elements
	if not ElementMatrix.is_element(ctx.defender_element, elements): return null
	var result := CombatResult.new()
	result.quality = &"normal" if ctx.assisted and ctx.quality_hint == &"perfect" else ctx.quality_hint
	if result.quality == &"miss": return result
	result.hit = true
	var defense := ctx.defense_state
	if defense == &"parry_window":
		result.parried = skill.parryable
		if not result.parried: defense = &"none"
	if not result.parried:
		result.quality = _select_quality(result.quality, ctx, rules.crit_base)
	var kind := defs.damage_type(ctx.weapon_id)
	var raw := 0.0
	if not result.parried:
		raw = attack * skill.multiplier + skill.flat
		raw *= rules.quality[result.quality]
		if ctx.assisted: raw *= rules.assist_multiplier
		raw *= ctx.attacker_damage_mult
		raw *= rules.defense[defense]
		raw *= rules.armor_constant / (float(rules.armor_constant) + ctx.defender_armor)
		result.poise_damage = Rounding.round_away(skill.poise_damage)
	# docs/03: each component gets its element factor and type resistance before rounding.
	var parts: Array[Dictionary] = []
	for part in DefRegistry.skill_components(skill, kind):
		var resist: Variant = ElementMatrix.resist_factor(ctx.defender_resist, part.type, elements)
		if resist == null: return null
		var amount: float = raw * part.ratio * ElementMatrix.factor(part.element, ctx.defender_element, elements) * resist
		parts.append({"type": part.type, "element": part.element, "amount": amount})
	if not _apply_components(result, parts, ctx.defender_barrier): return null
	return result

# docs/03: collect every eligible quality, keep the highest; never stack multipliers.
# The crit roll uses ctx.rng exactly once, only for a landed, unparried hit (WP-2.7).
static func _select_quality(base: StringName, ctx: CombatContext, crit_base: float) -> StringName:
	var best := base
	var eligible: Array[StringName] = []
	if ctx.rng.randf() < crit_base: eligible.append(&"critical")
	if ctx.defender_in_break: eligible.append(&"critical")
	for quality in eligible:
		if QUALITY_ORDER.find(quality) > QUALITY_ORDER.find(best): best = quality
	return best

# ADR-003: consume the defender's pool in skill order, after rounding.
static func _apply_components(result: CombatResult, parts: Array[Dictionary], pool: int) -> bool:
	if pool < 0: return false
	var resolved: Array[Dictionary] = []
	var remaining := pool
	var total := 0
	for part in parts:
		if not WeaponDef.numeric(part.get("amount")) or part.amount >= 9223372036854775808.0:
			return false
		var value := Rounding.round_away(maxf(0.0, part.amount))
		var absorbed := mini(remaining, value)
		remaining -= absorbed
		var amount := value - absorbed
		if amount > 9223372036854775807 - total: return false
		total += amount
		resolved.append(part.merged({"amount":amount}, true))
	result.damage = total
	result.components = resolved
	result.barrier_absorbed = pool - remaining
	return true


