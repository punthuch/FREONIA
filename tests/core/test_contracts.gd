extends SceneTree
func _initialize() -> void:
	var ctx := CombatContext.new()
	ctx.defense_state = &"none"
	var r := CombatResolverStub.resolve(ctx)
	var ok := r.hit and r.damage == 1
	ctx.defense_state = &"parry_window"
	r = CombatResolverStub.resolve(ctx)
	ok = ok and r.parried and r.damage == 0
	print("Contract stub tests passed" if ok else "Contract stub tests FAILED")
	quit(0 if ok else 1)
