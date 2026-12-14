# WP-A.2  |  Game graphics  |  Codex

Visual-only scenes for the art pass. Instance under the corresponding actor at its feet (+Y up, -Z forward). Keep gameplay nodes, navigation and collision on the parent. Floor spans 20 × 20 m and its top is y=0. The yard shader generates grain without bitmap textures. Presentation PNGs in assets/concept are reference boards only.

Warrior uses AnimationPlayer on the visual root. Loop idle, walk or run. For a punch play windup, active and recovery sequentially. Sync playback rate to the actual phase length supplied by gameplay. Dodge and hit are one-shots. No gameplay triggers or root motion. The hunter board uses the requested display title นายพราน while the game ID remains class_hunter.

Rebuild from the project root with Godot 4.7.2. Import before running any scripts. Rendering uses a GPU and Tahoma for Thai captions.

    godot --headless --path . --import
    godot --headless --path . --script assets/models/a2/build.gd
    godot --path . --resolution 160x100 --rendering-method gl_compatibility --script assets/models/a2/render.gd
    godot --headless --path . --script assets/models/a2/check.gd
    godot --headless --path . --script tests/run_all.gd

Acceptance covers eight standalone models, eight animation clips, five four-view boards, punch, close and iso previews. No changes to contracts. Scene integration and in-game playtest remain with LEAD after review.
