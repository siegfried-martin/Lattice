# Music

`scripts/music.gd` plays every track here and in `fma/`, shuffled, and shuffled again once all have played. The rule is SND-5 in `docs/spec/design/sound.md`.

- `menu_theme_a`, `_b`, `_c`: three takes of a draft menu theme, standing in as the soundtrack for now (2026-12-27).
- `old_world`: trip-hop with clean guitar and Rhodes, 96 bpm (2026-12-28).
- `hum`: the same band with a wordless two-part voice, 84 bpm (2026-12-28).
- `night_run`: a hip-hop beat with guitar and Rhodes chords, 104 bpm (2026-12-28).
- `fma/`: seven from the Free Music Archive (2026-12-28), under licences that ask for credit: `fma/CREDITS.md`.

To swap them, change the files and run `godot --headless --path . --import`. How loud: `DB` in `scripts/music.gd`.
