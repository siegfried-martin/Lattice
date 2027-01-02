# Building multiplayer: who builds what, and in what order

*2027-01-02. The rules are `docs/spec/design/multiplayer.md` (NET-1 to NET-14). The human agreed the split below; its details are the assistant's, and either agent can ask for a change
to them in review.*

## The idea

**The work is split by layer, not by mode.** A tournament between players (NET-13) is the first thing anyone plays, and it's also where the network gets built: the server, joining,
how a ship and a shot are sent, how a client draws what it's told. The rest of the game rests on that. Beside it, the rest of the game needs changes that have nothing to do with a
network: several players' characters in the simulation, and a world in flight that's worked out around several ships instead of one. Those can be built and tested with one machine and
no connection.

So two agents work at once, on halves that meet:

| | Builds | Why them |
|---|---|---|
| **The implementation agent** | The network, and the tournament on it | `combat.gd`, `main.gd` and how the game starts are its own, and a ring keeps the first network small |
| **The dialogue agent** (the session that built the channel and the travel round) | Everything the full game needs that isn't the network | It's the wide change, through many scripts, much of it in ones it wrote |

## The implementation agent: the network, and the tournament

| Step | What | Rules |
|---|---|---|
| **A1. Starting** | The menu the game opens on. A server that runs with no window. Holding a tournament starts one on this machine and joins it; joining takes an address | NET-12 |
| **A2. The network** | Who's joined. The server's own steady step. Ships sent out several times a second and drawn smoothly a moment behind; shots, hits and losses sent as they happen. A client's own ship, its shots and what they hit, sent in | NET-2, NET-3, NET-9, NET-10 |
| **A3. A fight, decided in one place and drawn in another** | `combat.gd` as the server runs it, with nothing drawn, and what a client draws from what it's sent: ships, shots, flashes, losses | NET-2 |
| **A4. The tournament** | The screen for setting it up, the same for everyone who's joined. `tournament.gd` with a place for each player, not one. Watching, once out of it | NET-13 |
| **A5. Written down as built** | What a ship, a shot and a loss are when they're sent, and how a script asks whether it's the server, a client or both, added to NET-9 | NET-9 |

What the human can try at the end: a fight between two machines, each player in a ship they chose, on teams they chose.

A5 matters to the other half: it builds onto what A2 and A3 settle. The sooner their shape is written down, even before it's all built, the less is done twice.

## The dialogue agent: the rest of the game, with no network

| Step | What | Rules |
|---|---|---|
| **B1. Several characters** | The simulation with a character for each player: the world's one `player` becomes several, and everything in `stage.hpp`, `port.hpp` and `talk.hpp` that means "the player" says which. The binding's calls say which too, and mean the first when they don't, so the game as it is goes on working. The save's layout changes | NET-6 |
| **B2. A client's side of the simulation** | One place that the pages in port, the instruments and the map go through for everything they read and do, in place of the simulation itself. Built with the simulation next door, so that playing alone is unchanged | NET-5 |
| **B3. One world in flight, several players** | `space_world.gd` and what's under it (`fleets.gd`, `ambient.gd`, `docks.gd`, `sieges.gd`, `planet_guns.gd`, `events.gd`, `loose_rocks.gd`, `slip.gd`, `toll.gd`, `hails.gd`, `wing.gd`) worked out around a list of players. With one in the list it's the game as it is | NET-7 |
| **B4. Decided in one place, drawn in another** | The same scripts, with what they decide apart from what they show, in the shape A3 and A5 settle | NET-2, NET-9 |
| **B5. A world that doesn't wait** | The pages in port with the clock running: what's gone by the time it's asked for, and the page showing what's so now | NET-8 |
| **B6. The channel on the server** | What's said, said once and heard by whoever's near; what's asked of one player, asked of that one | NET-11 |
| **B7. The whole game over the network** | B1 to B6 on A2: several players in the one world | NET-1 |

B6 is built but for what's found under way (NET-11, as built). B7 is begun from the server's side: `world_server.gd` runs the world for whoever joins, with no player's game to show it yet (NET-1, as built).

B1, B2 and B3 need nothing from the other half. B4 waits for A5; B7 for A2 to be merged.

## Where the two halves meet

- **What's sent, and how.** The implementation agent settles it for a fight (A2, A3) and writes it down (A5). The dialogue agent's scripts put what's theirs through the same: rocks,
  portals, what's found under way, who's in which dock.
- **Server, client or both.** One place to ask, set at startup (A1). Nothing else works it out for itself.
- **Who a player is.** In a tournament there are no characters, so a player is whoever joined. In the full game each is a character of the simulation's (B1). The network names a
  player by who joined, and B7 says which character that is.
- **`main.gd` and `combat.gd`** are the implementation agent's, and A3 and A4 change them a good deal. The dialogue agent keeps out of `combat.gd`, keeps what it does in `main.gd`
  small, and says so first.
- **`sim/` and the binding** are B1's for now. The dialogue agent says what it's changing before it does, as it always has; the implementation agent does the same for a change to an
  existing call of the binding while B1 is open.

## How the work lands

- **Small pull requests to main,** each of which leaves the game as it plays today: not one long branch for either half. `main.gd` is being changed by both, and a branch kept apart
  for long would be hard to bring back.
- **`make check` before each,** and a tour for anything seen (`CLAUDE.md`). Each pull request says which checks were run and which weren't.
- **The implementation agent reviews and merges,** as now. **The dialogue agent reviews A2 and A3** before they're merged, with comments and no more: what's settled there is what the
  whole game will run on.
- **Ordinary fixes, and what the human asks for after playing, go on as before,** from either agent. Each merges main into its branch before a pull request when main has moved on a
  file it touches.
- **How it feels is the human's to say** (`CLAUDE.md`), and a fight between players needs players: the human and their friends.

## What's checked

- **The network half:** a test that starts a server and two clients on one machine with no window, joins them, and fights a round to its end. The setup screen in a tour.
- **The other half:** every test and tour there is, unchanged, since with one player nothing should differ; and tests of its own with two players in the list.

## Not in this plan

- Making it even or fair: nothing's balanced until it all runs.
- Joining across the internet without opening a port (OPN-54).
- Two players in one ship (NET-14).
- What's still undecided about the full game: a player who's away, dying, standing by, and what each player knows (OPN-50 to OPN-53). B1 and B5 will need the first three answered.
