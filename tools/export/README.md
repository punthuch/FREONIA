# Export (WP-V.16)
`export_presets.ci.cfg` is a secret-free Windows x64 preset. The root `export_presets.cfg` is git-ignored because it can hold signing passwords.

Local build:
```
cp tools/export/export_presets.ci.cfg export_presets.cfg
godot --headless --path . --export-release "Windows Desktop" build/windows/FREONIA.exe
```
This needs the Godot 4.7.2 export templates (Editor → Manage Export Templates).

CI (`.github/workflows/export.yml`) builds on every push to `main`, on every `rc-*` tag (release candidates in docs/17), and on manual runs. It runs the tests first, then exports. The build is under the run's Artifacts for 30 days.
