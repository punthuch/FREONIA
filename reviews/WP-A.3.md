# WP-A.3 | Agent: Claude (LEAD, scene wiring by owner request)
Base codex/integration-a2-local 5d828e0 (main #37 + WP-A.2), branch claude/WP-A.3-arena-art. Local only, not pushed.

## Scope
Put the WP-A.2 models into the grey arena: warrior on the player, training dummy, spear soldier and the yard floor.
Apply the two LEAD review notes on WP-A.2: model roots no longer reuse arena node names, mesh parts are named.

## Changed files
- assets/models/a2/*.tscn: roots renamed WarriorModel, HunterModel, SorcererModel, SageModel, ArtisanModel,
  SoldierSpearModel, TrainingDummyModel, YardModel; every "@MeshInstance3D@N" part renamed "Mesh"
- assets/models/a2/build.gd: same names so a rebuild matches
- game/visual/actor_visual.gd (new ActorVisual): instances a model under the facing mesh at the actor's feet;
  idle/walk/run from body speed; windup/active/recovery from CombatActor.action_phase_changed, scaled to the
  real phase length; dodge for dodge actions; hit when the bus reports this actor hit; set_highlight() overlay
- game/enemies/enemy_controller.gd: telegraph flash also calls Visual.set_highlight (3 lines)
- scenes/arena/arena_grey.tscn: grey capsule/box meshes removed (nodes, collision and materials kept), a Visual
  child per actor and the floor, WorldEnvironment and two directional lights matching the A.2 previews
- tests/scenes/test_arena_art_wpa3.gd (new)

## Commands run + exact output
~~~
godot --headless --path . --import
godot --headless --path . --script assets/models/a2/check.gd
WP-A.2 failures: 0
godot --headless --fixed-fps 60 --path . --script tests/scenes/test_arena_art_wpa3.gd
WP-A.3 arena art tests passed
godot --headless --path . --script tests/run_all.gd
Suites: 46, failures: 0
~~~
Sanity: a copy with the feet height and dodge clip expectations changed printed two FAILs and "tests FAILED".
A rendered frame of the arena (GPU, 1280x720) shows the three models, the yard and the lights.

## Contract changes
None.

## Open questions
Hunter, Sorcerer, Sage and Artisan models are not placed (no actors for them yet). The teacher NPC is still a
capsule (no teacher model). The debug text line at the top is white and harder to read on the lighter floor.

## Next step
Owner playtests. Cursor may move ActorVisual wiring into the actor scenes when they are split out.
