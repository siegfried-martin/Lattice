# Sounds

What plays them, and how loud, is `scripts/sounds.gd`. The rules are `docs/spec/design/sound.md`.

- `kenney/`: as they came, from [Kenney](https://kenney.nl)'s Sci-Fi Sounds, Impact Sounds and Digital Audio. CC0: free for any use, sold
  or not, and no credit needed (`kenney/LICENSE`). Taken from copies of the ports in Godot's asset library (assets 1834, 1841 and 1833).
- `made/`: made by `make.py`. The missile's loop is cut from Kenney's Sci-Fi Sounds so that it goes round without a join. The rest are generated
  from nothing: the engines' hum, the alarms, the laser, the rush of speed, the missile's launch and the gate.

To swap one, put the file here and name it in `KINDS` in `scripts/sounds.gd`, then run `godot --headless --path . --import`.
One that loops has to be imported uncompressed (`compress/mode=0` in its `.import`): Godot's compression clicks each time round.
`make tour-combat TOUR_ARGS=--record` saves what a tour sounded like beside its screenshots, as `sound_combat.wav`.
