# Interfaces, โครงโปรเจกต์ และ Data Schemas (สัญญาร่วมระหว่าง agent)
แก้ไฟล์นี้หรือ `core/contracts/` ได้ผ่าน PR ที่ขึ้นต้น `contract:` และ LEAD อนุมัติเท่านั้น

## โครงโฟลเดอร์ (res://)
```
core/                 # CODEX: RefCounted บริสุทธิ์ ไม่อ้าง Node
  contracts/          # LEAD: interface + stub
  attributes/ weapons/ combat/ resources/ actions/ combo/ skills/ mastery/
  progression/ classes/ loadout/ quests/ dialogue/ inventory/ save/ effects/ elements/
data/
  defs/               # WeaponDef, ActionDef, SkillDef, ComboDef, EnemyDef ... (.json หรือ .tres)
  content/            # LEAD: quests/*.json, dialogue/*.json, localization/th.csv
game/                 # CURSOR: player/, enemies/, camera/, combat_nodes/, world/
ui/                   # CURSOR: hud/, menus/, dialogue/, theme/
scenes/               # CURSOR: arena/, training_ground/, field_01/
assets/               # CODEX designs, CURSOR integrates: models/ (placeholders/ = WP-A.1), textures/, audio/, fonts/
tests/core/ tests/scenes/ tests/sim/   # CODEX (scene tests ที่ CURSOR ขอได้)
tools/sim/            # CODEX/LEAD
docs/ docs/wp/ docs/adr/ docs/qa/
```

## Physics layers (Godot 3D)
1 world, 2 player_body, 3 enemy_body, 4 player_hitbox, 5 enemy_hitbox, 6 player_hurtbox, 7 enemy_hurtbox, 8 interact

## Event bus (autoload `CombatBus`, ไฟล์ใน `core/contracts/combat_bus.gd` — Node บางตัวเดียวที่ core อนุญาต)
```gdscript
signal combat_event(event: CombatEvent)        # ทุกผลการโจมตี
signal skill_started(actor_id: StringName, skill_id: StringName, phase: StringName) # C-01: เมื่อเริ่มช่วงของวิชาที่ใช้งานสำเร็จ ไม่ส่งเมื่อปฏิเสธ
signal action_phase_changed(actor_id: StringName, action_id: StringName, phase: StringName) # windup/active/recovery/idle
signal combo_triggered(actor_id: StringName, combo_id: StringName)
signal resource_changed(actor_id: StringName, res: StringName, current: int, maximum: int)
signal actor_died(actor_id: StringName)
signal poise_broken(actor_id: StringName)         # WP-2.7: poise ถึง 0 แล้วเข้า break window (scene ส่งต่อจาก PoiseTracker.broken)
signal quest_flag_set(flag: StringName, value: Variant)
signal loadout_slot_unlocked(slot_index: int)
signal chain_broken(boss_id: StringName, chain_id: StringName)  # WP-V.3: โซ่ของบอสขาด (HUD/VFX)
signal boss_freed(boss_id: StringName)            # WP-V.3: บอส on_defeat "freed" ถึง 0 HP ถูกปลดปล่อย ไม่ตาย (WP-V.9 ฟังสัญญาณนี้)
# contract: chain_broken + boss_freed added for WP-V.3, authorized by LEAD 2026-12-14 (additive; no existing signature changed)
```

## Core contracts (signature ห้ามเปลี่ยนโดยไม่ผ่าน contract PR)
```gdscript
# core/contracts/combat_context.gd
class_name CombatContext extends RefCounted
var attacker_id: StringName
var defender_id: StringName
var attacker_attrs: Dictionary   # snapshot จาก CharacterAttributes.effective
var defender_attrs: Dictionary
var defender_armor: int = 0       # caller supplies derived plus equipment armor
var defender_barrier: int = 0
var weapon_id: StringName
var skill_id: StringName         # &"basic" ถ้าไม่ใช่วิชา
var mastery: int
var quality_hint: StringName     # &"normal" | &"perfect_dodge" | &"counter" ...
var defense_state: StringName    # &"none" | &"guard" | &"shield" | &"parry_window"
var rng: RandomNumberGenerator   # seed ได้
var assisted: bool               # true เมื่อคอมโบมาจากโหมดช่วยเล่น (มือถือ) → ตัวคูณ assist ใน data, ไม่ให้ perfect จากจังหวะ
var defender_in_break: bool = false  # WP-2.7: ผู้ถูกตีอยู่ใน break window → quality ขั้นต่ำ critical (ยกระดับ ไม่คูณซ้อน)
var attacker_damage_mult: float = 1.0  # contract Q-11 (LEAD 2026-12-14): บัฟฝั่งผู้โจมตี คูณรวมกับตัวคูณอื่นก่อนปัด ADR-003 และก่อน barrier; ต้อง finite และ >= 0 ไม่งั้น resolve() คืน null
var defender_element: StringName = &"neutral"  # contract WP-4.E (LEAD 2026-12-14): ธาตุผู้ถูกตี (รายชื่อใน combat_rules.elements.list) ไม่รู้จัก → resolve() คืน null
var defender_resist: Dictionary = {}           # {damage_type: r} ความต้านทานชนิดดาเมจ คูณ 1-r, r ถูก clamp ตาม rules (ร่าง -0.5..0.9); r ไม่ใช่ตัวเลข → null

# core/contracts/combat_result.gd
class_name CombatResult extends RefCounted
var hit: bool
var damage: int
var barrier_absorbed: int = 0
var quality: StringName          # glancing/normal/critical/weak_point/perfect
var poise_damage: int
var broke_poise: bool
var parried: bool
var components: Array[Dictionary] # [{type, element, amount}]

# core/combat/combat_resolver.gd
static func resolve(ctx: CombatContext, defs: DefRegistry) -> CombatResult

# core/actions/action_state_machine.gd
func setup(actor: StringName, resources: Object, emitter: Object, rules: Dictionary, rows: Array) -> bool  # rows = action@2 defs
func start(action_id: StringName) -> bool          # false ถ้ายังไม่ cancel ได้ → เข้าบัฟเฟอร์
func buffer(action_id: StringName) -> void
func tick(delta: float) -> void                     # เรียกจาก _physics_process ที่ 60 Hz
func phase() -> StringName
func phase_tick() -> int                            # WP-2.8: tick ที่ผ่านไปในเฟสปัจจุบัน (0 ตอนเข้าเฟส และตอน idle)
func phase_length_ticks() -> int                    # WP-2.8: ความยาวเฟสปัจจุบันเป็น tick จาก ActionDef (0 ตอน idle)
func action_id() -> StringName                      # WP-2.8: action ที่กำลังเล่น (&"" ตอน idle)
func can_cancel_into(action_id: StringName) -> bool

# core/combo/combo_resolver.gd
func push(family: StringName, t: float) -> StringName   # คืน combo_id หรือ &""

# core/save/save_game.gd
func save_data() -> Dictionary    # {"version":2, "attributes":{...v1}, "progression":{}, "classes":{}, "loadout":{}, "inventory":{}, "quests":{}, "flags":{}}
func load_data(d: Dictionary) -> bool   # อะตอมมิก: ผิดส่วนใดส่วนหนึ่ง = ไม่เปลี่ยนอะไร
```
Scene ฝั่ง Cursor เรียก core ผ่าน `game/combat_nodes/combat_actor.gd` (Node) ที่ถือ `CharacterAttributes`, `ActionStateMachine`, resources แล้วส่ง `CombatContext` ไป resolver เมื่อ hitbox ชน hurtbox

## Data schemas (JSON, ทุกไฟล์มี `"schema": "<name>@<ver>"`)

### WP-1.2

`data/defs/weapons/*.json` ใช้รหัสและน้ำหนักตาม docs/03 โดยผลรวมต้องอยู่ในช่วง 0.999–1.001 ห้ามน้ำหนักติดลบ รหัสซ้ำ หรือใช้รหัสศักยภาพนอก docs/02

```json
{"schema":"weapon@1","id":"muay","name_th":"มวยไทย","name_en":"Muay","weapon_power":10,"weights":{"PWR":0.5,"SPD":0.2,"DEX":0.2,"INS":0.1},"damage_type":"impact"}
```

`data/defs/rules/combat_rules.json` ใช้ `{"schema":"rules@1","mastery_divisor":200}` ตัวหารต้องเป็นจำนวนบวก ค่าพลังและตัวหารเป็นค่าร่าง

`DefRegistry.attack(id, effective, mastery)` คืนค่าทศนิยมโดยไม่ปัดเศษ หรือคืน `null` เมื่อข้อมูลไม่ถูกต้อง ความชำนาญต้องเป็น int ตั้งแต่ 0 ถึง 100 ต้องระบุศักยภาพครบทุกตัวที่ใช้คำนวณ
```json
// data/defs/actions/muay_punch_jab.json
{"schema":"action@2","id":"muay_punch_jab","family":"atk_a","weapon":"muay",
 "windup":0.10,"active":0.08,"recovery":0.22,
 "cancel_into":["atk_a","atk_b","atk_c","atk_d"],"tags":["attack"],
 "cost":{"sta":4},"poise_damage":5,"hitbox":{"shape":"box","size":[0.8,1,1.0],"offset":[0,1,0.7]}}
// cancel_into accepts action IDs or families. A null hitbox never attacks.
// iframe.from and iframe.to are relative to the active phase.

// Resource IDs are hp/mp/sta everywhere (LEAD 2026-12-13); skill@1 cost uses "sta"/"mp", old "stamina"/"mana" are rejected.

// data/defs/combos/muay_monkey_sky.json
{"schema":"combo@1","id":"muay_monkey_sky","label_key":"COMBO_MONKEY_SKY",
 "sequence":["atk_a","atk_a","atk_d"],"max_gap":0.6,"result_skill":"warrior_monkey_sky"}

// data/defs/skills/warrior_crocodile_tail.json  (ตามตัวอย่างใน 03)
{"schema":"skill@1","id":"warrior_crocodile_tail","label_key":"SKILL_CROCODILE_TAIL","mastery":"muay_thai",
 "kind":"active","max_level":10,"damage_type":"impact","element":"neutral","multiplier":1.8,
 "poise_damage":20,"cost":{"sta":15,"mp":0},"timing":{"windup":0.3,"active":0.15,"recovery":0.4},
 "cooldown":4,"requires":{"class_level":5,"mastery":15},"area_radius":2,"knockback":2}

// WP-4.E: skill@1 optional "element" (default "neutral") and optional "components":
//   [{"type":"slash","element":"fire","ratio":0.6},{"type":"pierce","element":"wind","ratio":0.4}] (ratios sum to 1,
//   types from docs/03). Without components a hit is one component: the weapon's damage_type + the skill's element.
// combat_rules.json "elements": {"list":[...7],"cycle":["earth","water","fire","wind"],"mutual":[["divine","occult"]],
//   "advantage":1.25,"reverse":0.8,"same":0.85,"other":1.0,"resist_min":-0.5,"resist_max":0.9}
//   Per component: amount = raw × ratio × ElementMatrix.factor(element, defender_element) × (1 − clamp(r[type])),
//   then ADR-003 rounding, then barrier in component order. Neutral attacker or defender = other (1).

// data/defs/reactions/*.json  (reaction@1, WP-4.R, draft numbers; Thai names from docs/03 in strings.csv)
{"schema":"reaction@1","id":"reaction_flame_gale","label_key":"REACTION_FLAME_GALE","elements":["fire","wind"],"bonus_pct":0.3,"status":{"id":"burn","sec":4}}
// optional status {id (docs/03 status id), sec > 0}, optional cleanse [status ids]. One row per unordered pair.
// data/defs/rules/reaction_rules.json {"schema":"reaction_rules@1","icd_sec":2,"aura_sec":6}
// ReactionDetector.on_combat_event(event) -> {} or {"id","label_key","target","owner","aura","trigger","bonus_damage","status","cleanse"};
//   signal reaction_triggered(reaction). tick(delta) at 60 Hz; forget(target) on death.

// data/defs/statuses/<id>.json  (status@1, WP-4.S, draft numbers) — the 12 docs/03 statuses:
{"schema":"status@1","id":"bleed","label_key":"STATUS_BLEED","duration_sec":6,"max_stacks":5,"refresh":"stack","tags":["debuff","dot","physical"],"dot":{"per_stack":3,"tick_sec":1}}
{"schema":"status@1","id":"stun","label_key":"STATUS_STUN","duration_sec":2,"max_stacks":1,"refresh":"ignore","tags":["debuff","cc"],"flags":["no_move","no_act"],"immunity_sec":2,"pvp_dr":"stun"}
// refresh: refresh (reset to full, never shorten) | stack (+1 up to max_stacks, reset duration) | extend (add, cap
//   max_stacks × duration) | ignore (no reapply while active). tags drive cleanse() and set_immune(tag).
// dot {per_stack, tick_sec}; modifiers {move_speed_pct|armor_pct|damage_dealt_pct|heal_received_pct: -1..1};
// flags [no_move|no_act|no_skill|feared]; immunity_sec = immunity after natural expiry (not after remove/cleanse);
// pvp_dr = diminishing-returns group, used only when the manager is in PvP mode.
// data/defs/rules/status_rules.json {"schema":"status_rules@1","hz":60,"pvp_dr":{"window_sec":15,"steps":[1.0,0.5,0.25,0.0]}}
// core/effects/effect_manager.gd EffectManager (one per actor): setup(rows, rules, actor_id, pvp), apply(id, source,
//   duration_sec = data), remove, cleanse([ids or tags]), set_immune(id_or_tag), tick(delta) → whole 60 Hz step()s,
//   can_move/can_act/can_use_skills/is_feared, modifier(key), signals applied/expired/removed/dot_tick(id, amount, source).

// data/defs/class_resources/<id>.json  (class_resource@1, WP-4.1, draft numbers) — Hunter/Sorcerer/Sage/Artisan.
// The Warrior's จิตนักรบ is FightingSpirit (WP-4.C, res "fspirit") and has its own rules file.
{"schema":"class_resource@1","id":"sage_essence","res":"essence","class_id":"class_sage","label_key":"RES_SAGE_ESSENCE",
 "maximum":100,"initial":0,"hz":60,"gain":{"parry":5},"regen":{"per_sec":10,"still_only":true,"still_delay_sec":1}}
// res ids: instinct | mystic | essence | mechanical (never hp/mp/sta/fspirit). All numbers are non-negative integers.
// gain keys (missing = 0, unknown = invalid): hit, critical (quality critical/weak_point/perfect replaces hit), break
//   (+ on broke_poise), element_hit (+ once if any result component is non-neutral), struck (owner hit for damage > 0),
//   parry (owner parried), combo, reaction (owner of ReactionDetector.reaction_triggered).
// decay {delay_sec, per_sec}: drains after delay_sec without combat involvement. regen {per_sec, still_only,
//   still_delay_sec}: refills; still_only needs set_moving(false) for still_delay_sec, and being struck restarts it.
//   decay and regen are never both > 0.
// core/resources/class_resource.gd ClassResource (one per actor): setup(actor, row) -> bool (once), on_combat_event(event)
//   (once per event instance), on_combo_triggered(actor, combo), on_reaction(reaction), on_actor_died(actor), revive()
//   (back to initial), set_moving(bool), spend(int) -> bool, advance(delta sec) → whole 60 Hz ticks. Reads current,
//   maximum, res_id, class_id. signal resource_changed(actor_id, res, current, maximum): relay to CombatBus.

// data/defs/skill_trees/tree_<class>.json  (skill_tree@1, WP-4.2; working IDs only until docs/06 Q-15 items 3-5)
{"schema":"skill_tree@1","id":"tree_hunter","class_id":"class_hunter","spec_tier":4,
 "branches":[{"id":"wilds","masteries":["traps","taming"]}],
 "nodes":[{"id":"hunter_track_mark","branch":"wilds","tier":2,"kind":"active","mastery":"traps",
   "requires":{"class_level":5,"mastery":10,"nodes":["hunter_snare_trap"]},"note":"dev description"}]}
// tier 1..6; tier t opens at progression rank index t-1 (rank_novice = T1). kind active|passive|trait_hook.
// mastery must be one of its branch's masteries. requires.nodes: same branch, strictly lower tier. Optional
// "skill" = a skill@1 id once numbers exist; "label_key" is added only when the owner names the skill.
// core/classes/skill_tree.gd SkillTree: tree_error(row, ranks) -> "" | reason; setup(row, ranks) once; check(node,
//   state) -> ok|unknown_node|rank|class_level|mastery|prerequisite with state {"rank","class_level","masteries":{id:lv}};
//   is_unlocked, unlocked(state) (file order), branch_tier(branch, state), specialization_branches(state) (tier >= spec_tier).
//   No skill points: like the Warrior's skill@1.requires, a node is available as soon as its requirements are met.

// data/defs/enemies/soldier_spear.json
{"schema":"enemy@1","id":"soldier_spear","label_key":"ENEMY_SOLDIER_SPEAR","level":3,
 "attributes":{"PWR":14,"END":12},"weapon":"spear","actions":["spear_thrust","spear_sweep"],
 "ai":{"aggro_range":8,"attack_range":2.5,"telegraph":0.4},"resist":{"pierce":0.1},"drops":"loot_soldier_basic"}
// ai.mobile (bool, default true): false = never chases (e.g. training dummy). ai.attacks_enabled (bool, default true):
// false = perceives and faces the target but never telegraphs or attacks. Both approved by LEAD 2026-12-13 (WP-2.9).
// WP-4.B optional "boss" block on enemy@1 (EnemyBrain ignores it):
// "boss":{"phases":[{"id":"p1","hp_at_or_below":1.0,"actions":["a1","a2"],"telegraph":0.6},
//                   {"id":"p2","hp_at_or_below":0.6,"actions":["a3"],"telegraph":0.5,"damage_pct":0.1}],
//         "transition_sec":2,"enrage":{"after_sec":240,"damage_pct":0.5,"telegraph_scale":0.75},
//         "world":{"respawn_min_sec":3600,"respawn_max_sec":5400,"announce_key":"BOSS_SPAWN_ANNOUNCE"}}
// phases: first at 1.0, thresholds strictly descending in (0,1]; damage_pct 0..5; enrage and world optional.
// core/ai/boss_director.gd BossDirector: boss_error(row), setup(row, action_hz) once, on_health(hp, max) -> phase changed
//   (forward only, deepest reached), advance(delta, engaged) (enrage counts engaged time, paused in transitions),
//   transitioning() (scene: no attacks, poise immune), actions()/telegraph() → EnemyBrain.set_actions(ids, sec),
//   damage_multiplier()/apply_to(ctx) → CombatContext.attacker_damage_mult, reset() on leash.
//   Signals phase_changed(boss_id, phase_id, index), transition_ended(boss_id, phase_id), enraged(boss_id).
// EnemyBrain.set_actions(ids: Array, telegraph_sec: float) -> bool (WP-4.B, additive): a running telegraph keeps its action.
// core/ai/world_boss_spawner.gd WorldBossSpawner (อสูรเจ้าถิ่น, offline): setup(row, hz, rng, first_spawn_sec = 0),
//   advance(delta), on_killed() → next spawn at a seeded whole second in [min, max], seconds_left(), alive,
//   signal spawned(boss_id, announce_key). The P5 server owns this schedule.
// WP-V.2 (LEAD, docs/17 D-1/D-2) optional keys in the boss block, read by the scene (WP-V.3); BossDirector ignores them:
// "hp_scale": 12            -> boss max HP = derived HP x hp_scale (1..50). Bosses need long fights; derived HP alone is ~370.
// "chains":[{"id":"chain_left_horn","phase":"p1_bound","hp_pct":0.06,"label_key":"BOSS_CHAIN_LEFT_HORN"}, ...]
//   one chain per phase, hp_pct of boss max HP (0..0.5]. A chain is its own hurtbox target, active only in its phase.
//   While the current phase's chain stands, boss HP cannot drop below the next phase's threshold (the last chain:
//   below 1 HP). Breaking it plays a chain-break beat, lets HP pass, and counts as a poise break on the boss.
// "on_defeat":"freed", "freed_key":"BOSS_..._FREED" -> at 0 HP the boss is not killed: it plays the freed sequence
//   (no death animation, no corpse, no loot drop from the body) and the scene raises the region's freed state (WP-V.9).
// Content: data/defs/enemies/boss_chain_buffalo.json (ควายป่าคลั่งโซ่), actions buffalo_*, weapon beast_horn.

// data/content/quests/warrior_first_lesson.json
{"schema":"quest@1","id":"warrior_first_lesson","giver":"npc_teacher_warrior",
 "steps":[{"id":"talk","type":"talk","target":"npc_teacher_warrior"},
          {"id":"trial","type":"trial","trial":"trial_parry_3"},
          {"id":"report","type":"talk","target":"npc_teacher_warrior"}],
 "rewards":{"exp":120,"mastery":{"muay_thai":5},"flags":{"learned_basic_muay":true}}}

// data/content/dialogue/warrior_first_lesson.json
{"schema":"dialogue@1","id":"dlg_warrior_first_lesson","nodes":[
  {"id":"n1","speaker":"npc_teacher_warrior","text_key":"DLG_WFL_001","next":"n2"},
  {"id":"n2","speaker":"player","choices":[{"text_key":"DLG_WFL_002A","next":"n3"},{"text_key":"DLG_WFL_002B","next":"n3","set_flag":"teased_teacher"}]},
  {"id":"n3","speaker":"npc_teacher_warrior","text_key":"DLG_WFL_003","action":"start_quest_step:trial"}]}
// quest@1 step types (WP-3.4, LEAD 2026-12-13): "talk" + target (npc id), "trial" + trial (trial@1 id; only a pass advances).
//   rewards: exp (int >= 0), mastery {id: int}, flags {flag: value}. Flags are applied by QuestRunner; exp/mastery are reported.
// dialogue@1 actions: "start_quest_step:<step_id>" (starts the owning quest if needed, moves forward only).
//   A node has text_key unless it has choices; choices have text_key, optional next and set_flag. Keys are UPPER_CASE.
// WP-3.8 (LEAD 2026-12-14): quest@1 and trial@1 may carry label_key (title shown in the quest log/HUD).
//   A talk step may carry "dialogue": the dialogue@1 id the scene opens for that step. The scene reads it from the
//   current step BEFORE calling notify_talk; for a quest not yet started it uses steps[0].dialogue, whose final
//   action starts the quest. The above is a short example. The shipped warrior_first_lesson has 4 lessons:
//   talk_intro → punch (trial_punch_basic_5) → talk_parry → parry (trial_parry_3) → talk_combo →
//   combo (trial_combo_monkey_sky, skill warrior_monkey_sky) → talk_spar → spar (trial_spar_dummy: break the
//   dummy's poise within 120 s) → report. Dialogue files: data/content/dialogue/dlg_warrior_lesson_*.json.

// data/defs/classes/class_warrior.json  (class@1, WP-3.2, approved by LEAD 2026-12-13)
{"schema":"class@1","id":"class_warrior","label_key":"CLASS_WARRIOR","loadout":"warrior_loadout"}
// id must start with "class_" (docs/07 IDs). loadout = loadout@1 id used while this class is active.

// data/defs/teachers/npc_teacher_warrior.json  (teacher@1, WP-3.2, approved by LEAD 2026-12-13)
{"schema":"teacher@1","id":"npc_teacher_warrior","label_key":"NPC_TEACHER_WARRIOR","class":"class_warrior","requires_trials":[],"trials":["trial_punch_basic_5","trial_parry_3","trial_combo_monkey_sky","trial_spar_dummy"]}
// Teaches `class` once every requires_trials id is passed. `trials` = trials this teacher offers.
// trial@1 filter keys: parried, hit, broke_poise (bool); quality, defender, attacker, skill (string). time_limit 0 = none.

// data/defs/trials/trial_parry_3.json
{"schema":"trial@1","id":"trial_parry_3","label_key":"TRIAL_PARRY_3","condition":{"event":"combat_event","filter":{"parried":true,"defender":"player"},"count":3},"time_limit":90}

// data/defs/loadout/warrior_loadout.json
{"schema":"loadout@1","id":"warrior_loadout","slots":[{"index":1,"unlock":"default"},{"index":2,"unlock_rank":"rank_trainee"},{"index":3,"unlock_trial":"trial_parry_3"},{"index":4,"unlock_rank":"rank_adept"}]}
// Rank IDs (stable English, Thai labels) live in data/defs/rules/progression_rules.json (progression_rules@1):
// rank_novice ศิษย์ใหม่, rank_trainee ผู้ฝึกวิชา, rank_adept ผู้ชำนาญ, rank_expert ผู้เชี่ยวชาญ, rank_teacher ครูวิชา, rank_grandmaster ปรมาจารย์

// data/defs/items/*.json  (item@1, WP-3.6, approved by LEAD 2026-12-13)
{"schema":"item@1","id":"hand_wraps_basic","label_key":"ITEM_HAND_WRAPS_BASIC","kind":"equipment","slot":"hands","weapon":"muay","stack":1,"armor":1,"modifiers":{"PWR":1}}
{"schema":"item@1","id":"potion_heal_small","label_key":"ITEM_POTION_HEAL_SMALL","kind":"consumable","stack":20,"effect":{"heal_hp":50}}
// equipment: stack 1, slot in ["hands","head_1","head_2","face_1","face_2","neck","top","arms","bottom","cape","belt","feet","shins","knees","acc_1","acc_2","yant"] (WP-A.2b); only hands items have a weapon id;
//   optional "look" = visual id for the model (e.g. "warrior_30", EquipmentVisuals.set_piece(slot, look)); armor int >= 0, modifiers {ATTR: int} applied as
//   CharacterAttributes modifier "equip:<slot>". consumable: effect {"heal_hp": int > 0}, stack >= 1.
// data/defs/rules/inventory_rules.json: {"schema":"inventory_rules@1","capacity":20}  (distinct stacks, draft)

// data/defs/effects/wai_khru.json  (waikru@1, WP-3.10, approved by LEAD 2026-12-14)
{"schema":"waikru@1","id":"wai_khru","label_key":"EFFECT_WAI_KHRU","ritual_sec":3,"duration_sec":60,"cooldown_sec":120,"damage_pct":0.05,"poise_bonus":10}
// core/effects/wai_khru.gd (WaiKhru): start() begins the hold; release() or notify_hit(landed result) during the
//   ritual cancels it (no buff, no cooldown). After ritual_sec the buff runs duration_sec and cooldown_sec starts.
//   While active: apply_to(ctx) multiplies CombatContext.attacker_damage_mult by 1 + damage_pct before resolve()
//   (so the bonus lands before rounding and barrier) and PoiseTracker.set_bonus(poise_bonus) raises the pool. Signals: ritual_started,
//   ritual_cancelled(reason), buff_started, buff_ended. damage_pct in [0, 1], poise_bonus int >= 0.
// Scene-side data schemas (LEAD 2026-12-13, documented after merge)
// data/defs/movement/player.json  (movement@1, WP-2.2/2.12)
{"schema":"movement@1","walk_speed":4.0,"sprint_speed":6.5,"accel":30.0,"turn_rate":720.0,"dodge_distance":4.0,
 "aim_ray_length":80.0,"gravity":20.0,"click_stop_distance":0.4,"auto_attack_range":1.6}
// speeds m/s, accel m/s², turn_rate °/s, dodge_distance m travelled over the dodge_roll active phase.
// data/defs/camera/iso.json  (camera_iso@1, WP-2.3): pitch_degrees 50 (clamped 40–60), fov_degrees 30, north_yaw_degrees,
//   follow/yaw/distance lerps, rotate_deg_per_sec, mouse/stick sensitivity, zoom_distances [3 levels], default_zoom_index,
//   lock_on_max_distance, lock_on_framing_padding, occlusion_fade_alpha, occlusion_fade_lerp.
// data/defs/rules/exp_rules.json  (exp_rules@1, WP-3.1)
{"schema":"exp_rules@1","character":{"max_level":100,"base":100,"exponent":1.5},"class":{"max_level":50,"base":80,"exponent":1.4}}
// exp_to_next(level) = max(1, round_away(base * level^exponent)); EXP is 0 at max level.
// combat_rules.json extra keys: mastery_cap / mastery_xp_base / mastery_xp_per_level (WP-2.6),
//   hit_stop_sec (WP-2.8, visual only; per-quality table planned for G2 tuning).
//   parry_window_sec (WP-2.14, draft 0.15): a guard press opens this window; parryable hits get defense_state
//   parry_window. guard_sta_per_block (WP-2.14, draft 10): STA each blocked hit costs while guard is held; with
//   too little STA the guard drops and the hit lands with defense_state none. CombatActor.defense_state_for_hit()
//   is the only place that picks the defender's defense_state.
// Camera actions (WP-2.3): cam_rotate_left, cam_rotate_right, cam_rotate_drag, cam_zoom_in, cam_zoom_out (tap; hold D-pad ↓ = reset north), cam_reset_north.
```
ตัวเลขทุกตัวเป็นร่าง ปรับได้โดยไม่แก้โค้ด

### Dialogue/quest UI (WP-3.5, ui/dialogue + ui/quest)
- `TalkDirector.setup(quests, quest_rows, dialogue_rows)` → `talk_to(npc_id) -> DialogueRunner` (null = nothing to say) and `dialogue_for(npc_id)`.
- `DialogueBox.open(runner, {speaker_id: label_key})` with `advance()`, `choose(i)`, `is_open()` and signal `closed(id)`.
- `QuestTracker.bind(quests, quest_rows, trial_rows, {npc_id: label_key}, bus)` and `bind_trial(trial_runner)`.
- `InteractPrompt.show_for(npc_id, name_key)` and `hide_prompt()`.
- UI keys: `UI_SPEAKER_PLAYER`, `UI_DIALOGUE_CONTINUE`, `UI_INTERACT_TALK` ({key},{name}), `UI_OBJ_TALK` ({npc}), `UI_OBJ_TRIAL` ({trial},{count},{total}).

## Localization
ข้อความทุกบรรทัดใช้ key (`DLG_*`, `SKILL_*`, `UI_*`) ใน `data/content/localization/strings.csv` คอลัมน์ `keys,th,en` ไทยคือภาษาหลัก

WP-3.11 (LEAD 2026-12-14): Godot imports strings.csv into `strings.th.translation` and `strings.en.translation` (generated, gitignored; run `--import` first). These are listed in project setting `internationalization/locale/translations`, with fallback `th`. UI shows only `tr(KEY)` or a Control's `text = KEY` (auto-translate). `game/localization/localization.gd` (`Localization`) provides `ensure_loaded()`, `set_locale(l)` and `csv_keys()`.

### Settings (autoload `Settings`, `ui/settings/game_settings.gd`, class `GameSettings`)
```json
// data/defs/feel/accessibility.json (accessibility@1, draft values)
{"schema":"accessibility@1","locales":["th","en"],"text_scales":[1.0,1.25,1.5],"base_font_size":16,
 "toggle_actions":["guard","sprint","wai_khru"],"reduced_shake_scale":0.0,
 "defaults":{"locale":"th","text_scale":0,"reduce_screen_shake":false,"hold_to_toggle":{"guard":false,"sprint":true,"wai_khru":false}}}
```
- Player choices are stored in `user://settings.cfg`. A bad entry in that file keeps its default.
- Read: `locale`, `text_scale()`, `font_size()`, `shake_scale()` (multiply every shake amplitude; 0 when reduced), `is_toggle(action)`, `hold_toggle` (`HoldToggle.poll(action)` replaces `Input.is_action_pressed` for toggle-able actions), and signal `changed(key)`.
- Text size sets `default_font_size` on the root window theme.
- `SettingsMenu` (`ui/settings/settings_menu.gd`): `bind(settings)`, `open()`, `close()` (which saves), signal `closed`.
