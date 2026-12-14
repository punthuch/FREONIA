## Contract (docs/13). Register as autoload "CombatBus". The only Node allowed under core/.
extends Node

signal combat_event(event: CombatEvent)
signal skill_started(actor_id: StringName, skill_id: StringName, phase: StringName)
signal action_phase_changed(actor_id: StringName, action_id: StringName, phase: StringName)
signal combo_triggered(actor_id: StringName, combo_id: StringName)
signal resource_changed(actor_id: StringName, res: StringName, current: int, maximum: int)
signal actor_died(actor_id: StringName)
signal poise_broken(actor_id: StringName)
signal quest_flag_set(flag: StringName, value: Variant)
signal loadout_slot_unlocked(slot_index: int)
