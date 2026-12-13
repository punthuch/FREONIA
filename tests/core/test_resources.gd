extends SceneTree

const Stats = preload("res://core/attributes/derived_stats.gd")
const Model = preload("res://core/attributes/character_attributes.gd")
const Bus = preload("res://core/contracts/combat_bus.gd")
var failures: int = 0
var deaths: int = 0
var changes: int = 0
var defs := DefRegistry.new()
var events := Bus.new()
var stats: Dictionary = Stats.calculate(Model.new().snapshot())

func check(value: bool) -> void:
	if not value:
		failures += 1
		print("FAIL ", get_stack())

func actor() -> ActorResources:
	var a := ActorResources.new()
	check(a.setup(&"test", stats, defs.combat_rules, events))
	return a

func _initialize() -> void:
	check(defs.load_defs())
	events.actor_died.connect(func(_id): deaths += 1)
	events.resource_changed.connect(func(_id, _res, _amount, _limit): changes += 1)
	var a := actor()
	check(a.current(&"hp") == 190 and a.current(&"sta") == 80 and a.current(&"mp") == 110)
	for bad in [-1, 1.0, null, "1", NAN, true]:
		check(not a.spend(&"sta", bad) and not a.heal(bad) and not a.take_damage(bad))
	check(not a.spend(&"hp", 1) and not a.spend(&"bad", 0))
	check(not a.spend_many({"mp":1,"sta":81}) and a.current(&"mp") == 110)
	check(a.spend(&"sta", 0) and a.heal(99) and changes == 0)
	check(a.spend_many({"mp":10,"sta":30}) and changes == 2)
	a.tick(0.5)
	check(a.spend(&"sta", 0) and not a.spend(&"sta", 100))
	a.tick(0.5)
	check(a.current(&"sta") == 50 and a.current(&"mp") == 102)
	a.tick(0.1)
	check(a.current(&"sta") == 52)
	check(a.spend(&"sta", 2))
	a.tick(1)
	check(a.current(&"sta") == 50)
	check(a.take_damage(1000) and deaths == 1 and a.dead)
	a.tick(10)
	check(not a.spend(&"mp", 1) and not a.heal(5) and not a.take_damage(2))
	check(a.current(&"sta") == 50 and deaths == 1)
	check(a.update_maxima(stats.merged({"max_hp":101}, true)) and a.current(&"hp") == 0)
	for invalid in [0, -1, 1.1, INF, NAN, null]: check(not a.revive(invalid))
	check(a.revive(0.5) and a.current(&"hp") == 51 and a.current(&"mp") == 110 and a.current(&"sta") == 80)
	check(not a.revive(1))
	check(a.heal(9223372036854775807) and a.current(&"hp") == 101)
	check(a.take_damage(101) and deaths == 2 and a.revive(0.00001) and a.current(&"hp") == 1)
	check(a.spend_many({"mp":110,"sta":80}))
	check(a.update_maxima({"max_hp":5,"max_mp":9,"max_stamina":10}))
	check(a.current(&"hp") == 1 and a.current(&"mp") == 0 and a.current(&"sta") == 0)
	check(not a.update_maxima({"max_hp":0}))
	var b := actor()
	var c := actor()
	for item in [b, c]:
		check(item.take_damage(10) and item.spend_many({"mp":12,"sta":40}))
	b.tick(2.0)
	for i in range(125): c.tick(0.016)
	for key in [&"hp", &"sta", &"mp"]:
		check(b.current(key) == c.current(key))
	check(b.current(&"hp") == 182 and b.current(&"mp") == 102 and b.current(&"sta") == 60)
	b.tick(12.9)
	check(b.take_damage(1))
	b.tick(0.1)
	check(b.current(&"hp") == 189)
	events.free()
	print("Resource failures: ", failures)
	quit(1 if failures else 0)
