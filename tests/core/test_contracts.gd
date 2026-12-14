extends SceneTree

func _check_skill_signal() -> bool:
	var bus := preload("res://core/contracts/combat_bus.gd").new()
	var received: Array = []
	bus.skill_started.connect(func(actor: StringName, skill: StringName, phase: StringName) -> void:
		received.append([actor, skill, phase]))
	bus.action_phase_changed.emit(&"player", &"atk_a", &"windup")
	bus.skill_started.emit(&"player", &"warrior_crocodile_tail", &"active")
	bus.free()
	return received == [[&"player", &"warrior_crocodile_tail", &"active"]]

func _initialize() -> void:
	var ctx := CombatContext.new()
	ctx.defense_state = &"none"
	var r := CombatResolverStub.resolve(ctx)
	var ok := r.hit and r.damage == 1 and _check_skill_signal()
	ctx.defense_state = &"parry_window"
	r = CombatResolverStub.resolve(ctx)
	ok = ok and r.parried and r.damage == 0
	print("Contract stub tests passed" if ok else "Contract stub tests FAILED")
	quit(0 if ok else 1)
