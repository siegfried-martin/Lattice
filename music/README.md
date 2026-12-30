# Music

`scripts/music.gd` plays every track here and in `fma/`, shuffled, and shuffled again once all have played. The rule is SND-5 in `docs/spec/design/sound.md`.

- `menu_theme_a`, `_b`, `_c`: three takes of a draft menu theme, standing in as the soundtrack for now (2026-12-27).
- `old_world`: trip-hop with clean guitar and Rhodes, 96 bpm (2026-12-28).
- `hum`: the same band with a wordless two-part voice, 84 bpm (2026-12-28).
- `night_run`: a hip-hop beat with guitar and Rhodes chords, 104 bpm (2026-12-28).
- Twelve takes from the human's own prompts (2026-12-29), named by prompt, run and seed:
  - `swing_005_s2`, `_s3`, `_s4`: electro swing, 110 bpm.
  - `swing_006_s1`, `_s4`, `_s7`: electro swing, 120 bpm.
  - `frontier_007_s3`, `_s5`, `_s6`, `_s8`: guitar-led acoustic trip-hop and electro blues, 120 bpm.
  - `test_002_s2`, `test_004_s1`: earlier experiments.
- Four more takes the human picked (2026-12-29), named the same way:
  - `levant_001_s1`, `_s2`: nylon-string acoustic guitars with a bossa nova feel, bass, drum kit and shakers, 100 bpm.
  - `levant2_005_s5`, `_s6`: indie rock with two clean electric guitars, bass and drum kit, 100 bpm. `_s5` has a synth on top.
- `arabic_pop_008_s1`, `_s3`, `_s6`: three takes of Arabic pop, also the human's picks (2026-12-30), brought to −16 LUFS like the rest, with the silence at the end taken off. `_s6` stopped dead, so it has a three-second fade.
- Seven of flamenco, also the human's picks (2026-12-30), named the same way. What's in each is from its prompt:
  - `flamenco_beat_007_s2`: nylon-string guitars over a hand-percussion rumba groove, bass and synth pads, 116 bpm.
  - `flamenco_house_004_s1`: nylon guitar over bongos and shakers, bass and synth pads, 126 bpm.
  - `flamenco_trumpet_005_s5`: Latin house with a lead trumpet, congas and piano, 126 bpm.
  - `flamenco_dusk_006_s2`, `_s7`: Spanish nylon guitar with hand percussion, 96 bpm. `_s2` has bass, `_s7` synth pads and a fade added at the end.
  - `electronic_flamenco_009_s1`, `_s2`: solo nylon guitar opening into Latin house with bongos, congas and bass, 122 bpm.
- `sitar_trip_hop_010_s2`, `_s7`, `_s8`: three takes of sitar trip-hop, also the human's picks (2026-12-30), brought to −16 LUFS, with the silence at the end taken off. `_s2` and `_s8` have a three-second fade, as above.
- `fma/`: seven from the Free Music Archive (2026-12-28), under licences that ask for credit: `fma/CREDITS.md`.

The radio shows a track by its file name (`swing_005_s2` is "Swing 5-2"), or by its title in `CREDITS` in `scripts/music.gd` if it has one there. What the player has disliked is in `user://radio.json`, by file
name, so a renamed file comes back.

To swap them, change the files and run `godot --headless --path . --import`. How loud: `DB` in `scripts/music.gd`.
