# WP-3.11 Settings, localization and minimum accessibility (reassigned from SCENE to Claude)

## Scope
Changes stay inside ui/settings/, game/localization/, data/defs/feel/ and the strings.csv UI keys. In project.godot I added only the `Settings` autoload and the `[internationalization]` translations. Nothing in scenes/arena or game/player is touched.

- **Localization:** strings.csv is imported into th/en Translations, which are registered in project settings. `Localization` switches the locale and refuses unknown ones. The branch includes the merge of WP-3.8, which created strings.csv. It adds 14 `UI_*` keys in Thai and English, placed at the top of the CSV to stay clear of other branches.
- **Settings autoload:** defaults and allowed values come from `data/defs/feel/accessibility.json`. The player's choices are saved in `user://settings.cfg`, and a tampered file falls back to defaults.
- **Accessibility minimum (docs/09):** 3 text sizes applied through the root theme, a reduce-screen-shake flag (`shake_scale()`), and toggle-instead-of-hold for guard, sprint and wai_khru (`HoldToggle`). Sprint defaults to toggle to match the current player controller.
- **SettingsMenu:** every label is a key, so a language switch re-renders the menu live.

## Needs SCENE (Cursor), not done here
- Camera or hit feedback should multiply shake by `Settings.shake_scale()`. No shake exists yet.
- The player controller should read guard, sprint and wai_khru through `Settings.hold_toggle.poll()`.
- Opening the menu from the `menu` action belongs to the HUD.

## Tests
`tests/scenes/test_settings_wp311.gd` covers:
- th/en translation of every CSV key, and the unknown-locale refusal.
- Every menu key exists.
- HoldToggle in hold and toggle modes, including release.
- Data validation with 8 rejects, the defaults, the theme font 16→24, shake scale, the `changed` signals, the save/load round trip, and a tampered file.
- The menu's rows, its language, size, shake and toggle controls, close-saves, and reset.

```
godot --headless --path . --import
godot --headless --path . --script tests/scenes/test_settings_wp311.gd → Settings/l10n failures: 0
godot --headless --path . --script tests/run_all.gd                   → Suites: 30, failures: 0 (exit 0)
```
