# Roadmap

*Rewritten 2026-12-29. What each stage holds is in `planning/GAME_BUILD.md`; the rules are in `spec/`.*

## Done

- **The simulation.** Every mechanic planned for it runs (MS-1 to MS-7). Balancing stopped on 2026-12-23 with the drivers about right (MS-8), since the game
  will change them again.
- **The game on top of it.** The map, ships and characters, living space, combat and sieges (stages 1 to 5), and after them jobs for on and off the Lattice, rest
  stops, pirates near their planets, asteroids that break, sound and music.
- **Rank, step 1: sworn commander** (CHR-22, MIL-32). Serve a governor for a wage, answer or refuse its orders, and lead a fleet of your own, with
  what's in its bays.
- **Rank, step 2: governor** (CHR-24). Be given a planet, or take one with an armada; set its taxes, order its projects and hire its commanders, with a steward to keep to it all
  while you're away.
- **Rank, step 3: a faction of your own** (CHR-24, CHR-25). Vote in your faction, leave it or join another, take vassals, send fleets, and as leader make war and peace.
- **Tournaments** (CHR-23), a first version: three rounds, two teams of about the same strength.

## Now

Rank is done, in its first version: sworn commander, governor, and a faction of your own.

**Several players** (NET-1 to NET-14, `spec/design/multiplayer.md`), begun 2027-01-02. First a tournament between players, on teams and in ships they choose, fought over a network the way the whole game will
later run: a server decides and each player's game draws. Beside it, what the full game needs that isn't the network: a character for each player in the simulation, and a world in flight worked out around several
ships. Who builds which is `planning/MULTIPLAYER_BUILD.md`.

## Later

- Tournaments grow with cultures (WLD-18): the human has many ideas for them.
- **Dialogue** (DLG): the board is in, with a first eighty trees (chat, markets, war, news, notices). More lines; cultures' own voices and the names they teach (DLG-7) once the human has
  named them; changes of allegiance, when the simulation keeps them (`dialogue/WANTED.md`).
- Contraband and spying as jobs, sieges of gates on screen, gates going dark.
- **Phase B (MS-9):** experiments that switch one mechanic off at a time, to see which earn their place. It waits until the feel is settled.
