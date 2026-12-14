# WP-A.2b (picker half) | Agent: Claude (LEAD, scene wiring by owner request)
Base 311baa3 (tip of local claude/WP-A.3-arena-art), branch claude/WP-A.2b-equip-picker. Local only, not pushed.

## Scope
Owner: change clothes and weapons freely, paper-doll style (two owner reference images). Codex builds the model side
(EquipmentVisuals at Model/EquipmentVisuals). This half: gear as inventory items, the arena picker, and the link from
Inventory to the visuals. Spec: docs/wp/WP-A.2b-equipment-visuals.md.

## Changed files
- core/inventory/inventory.gd: hands + 16 gear slots (owner list: head_1/2, face_1/2, neck, top, arms, bottom, cape, belt,
  feet, shins, knees, acc_1/2, yant); weapon only on hands; optional look
- data/defs/items: 160 warrior_<lv>_<slot> pieces, staff, sword_single, ngao (draft stats)
- data/content/localization/strings.csv: item, set, slot and picker labels (and the 3 missing ITEM_ keys for existing items)
- game/equipment/player_equipment.gd (PlayerEquipment), ui/menus/equipment_panel.gd (EquipmentPanel, key I)
- game/visual/actor_visual.gd: equipment_visuals(); scenes/arena/arena_grey.gd: _ensure_equipment()
- tests/core/test_inventory.gd (mix and match, schema), tests/scenes/test_equip_picker_wpa2b.gd (new, stand-in visuals)
- docs/13 item@1 slots and look; docs/wp/WP-A.2b-equipment-visuals.md

## Commands run + exact output
~~~
godot --headless --path . --import
godot --headless --path . --script tests/core/test_inventory.gd
Inventory failures: 0
godot --headless --fixed-fps 60 --path . --script tests/scenes/test_equip_picker_wpa2b.gd
WP-A.2b equip picker tests passed
godot --headless --path . --script tests/run_all.gd
Suites: 47, failures: 0
~~~
Sanity: a copy with the END and weapon expectations changed printed two FAILs. A GPU frame shows the open picker.

## Contract changes
None in core/contracts. item@1 gains slots and an optional look field (docs/13).

## Open questions
Gear stats are placeholders. The staff and ngao have no weapon@1 rows, and attacks stay muay. The playtest bag ignores the
20-stack capacity so it can hold every item.

## Next step
Merge Codex's codex/WP-A.2b-equip-visuals with this branch locally and run the scene test against the real
EquipmentVisuals (the test uses the real node when it is present).
