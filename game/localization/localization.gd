## WP-3.11: language switching (th primary, en second). Strings live in
## data/content/localization/strings.csv (keys,th,en); Godot imports it into one Translation
## per locale, listed in project setting internationalization/locale/translations.
## UI code only ever shows tr(KEY); it never hard-codes Thai or English text.
class_name Localization
extends RefCounted

const CSV_PATH := "res://data/content/localization/strings.csv"
const TRANSLATIONS: Array[String] = [
	"res://data/content/localization/strings.th.translation",
	"res://data/content/localization/strings.en.translation",
]

## Makes sure every project translation is registered (the editor and exports do this at
## startup; a headless --script run may not). Returns the locales now available.
static func ensure_loaded() -> PackedStringArray:
	var have := TranslationServer.get_loaded_locales()
	for path in TRANSLATIONS:
		if not ResourceLoader.exists(path): continue
		var t := load(path) as Translation
		if t != null and not have.has(t.locale):
			TranslationServer.add_translation(t)
			have.append(t.locale)
	return have

## Switches the UI language. Unknown or unloaded locales are refused.
static func set_locale(locale: String, allowed: Array = ["th", "en"]) -> bool:
	if not locale in allowed or not ensure_loaded().has(locale): return false
	TranslationServer.set_locale(locale)
	return true

static func locale() -> String:
	return TranslationServer.get_locale()

## Every key in strings.csv (for tests and missing-key checks).
static func csv_keys(path: String = CSV_PATH) -> PackedStringArray:
	var keys := PackedStringArray()
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null: return keys
	file.get_csv_line()
	while not file.eof_reached():
		var line := file.get_csv_line()
		if line.size() >= 1 and not line[0].is_empty(): keys.append(line[0])
	return keys
