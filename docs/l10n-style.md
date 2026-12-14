# Localization style guide: Thai / English (WP-V.12)
Status: LEAD draft 2026-12-14, for docs/17 §8. The owner and Thai readers have the final say on Thai wording.

## Principles
1. **Thai is the source language.** Write the Thai first. English carries the meaning and keeps the Thai flavour. It is never a word-for-word translation.
2. **Cultural terms are not translated.** In English, terms like wai khru, mongkhon, prajiad, pha khao ma and krathong stay in RTGS romanization. They get a glossary entry and a tooltip the first time they appear. This works the way katana or onsen stay Japanese in English games.
3. **Names stay Thai.** People, places, creatures and techniques in English use romanization plus a gloss when needed. Example: "Ban Sam Phraeng", not "Three-Way Village". An English descriptive name is allowed only where the Thai name is itself a description, such as enemy labels like "Chain-Maddened Wild Buffalo".
4. **Plain, warm voice.** Teachers speak kindly and firmly, villagers casually. Regional NPCs may use northern, northeastern or southern dialect in Thai, reviewed by a native speaker of that region. English uses no fake accents.
5. **No real royalty, temples, institutions or brands.** Nothing reads as an official or religious statement. Spirits and folklore are fine and are treated with respect.

## Romanization (RTGS, simplified)
- Lowercase in data (`rtgs` in the glossary). Title case in UI headings.
- No tone marks or vowel-length marks: muay thai, wai khru, khao niao mamuang.
- Where a spelling is widely known, the familiar form wins over strict RTGS (muay thai, not muai thai).

## Keys and files
- Every player-facing string is a key in `data/content/localization/strings.csv` (`keys,th,en`). CI (`tests/core/test_l10n_keys.gd`) fails when a `*_key` used in `data/` is missing, or when a row lacks either language.
- Key prefixes: `UI_`, `DLG_`, `QUEST_`, `ENEMY_`, `BOSS_`, `ITEM_`, `SKILL_`, `COMBO_`, `STATUS_`, `EFFECT_`, `CLASS_`, `GLOSS_`.
- Glossary: `data/content/glossary/glossary.json` (`glossary@1`). Each entry is `{id, thai, rtgs, category, meaning_key}`, with `meaning_key = GLOSS_<ID>`.

## Glossary UI (Claude-local, WP-V.12 scene half)
- First time a glossary term appears in dialogue or UI, underline it. Hover or press the interact key to show: Thai script, romanization, one-line meaning, and later an optional voice clip.
- The สมุดข่อย (Samut Khoi) book lists every term the player has met, grouped by category, with the Thai script shown large.
- In Thai mode, show the same book as "สมุดข่อยตำนาน". Thai players still get the meaning line, which explains the in-world sense.

## Review
- Each region's text needs one native-speaker review from that region (`docs/qa/culture-review.md`, to be written with M2).
- English review: one fluent reader checks every new batch for meaning, not polish.
