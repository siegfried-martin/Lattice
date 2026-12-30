# Dialogue (DLG)

What people say to the player, and how it's written down. *(2026-12-30)* The human's: dialogue trees, written by an agent of their own in files the game loads, said on a board that
runs while the ship is under way. It's there to pass the time on a voyage, and for nothing else. Chit-chat, market talk, war news and deaths first; more once there are cultures and
their stories (WLD-18). The format and the board's workings are the assistant's.

In code: `scripts/dialogue.gd` reads and checks the files, `scripts/board_facts.gd` says what's so, and `scripts/board.gd` is the board. `dialogue/README.md` is the short version of
DLG-2 and DLG-3, for whoever's writing lines.

### DLG-1 Talk is its own thing `v1`

The human's: "a tool for player engagement and nothing else". It reads the world and never writes to it. No character learns anything from it, nobody's opinion moves, and nothing in the
simulation is different for its having been said (INF-1 is about what characters know; this is only what the player hears). The world runs the same with the board on or off.

A line draws on the world as it is when it's said. What's said as fact is true, or true as far as the speaker knows (INF-2), or plainly a guess or an opinion. That holds for alerts and
calls for help too: each is tied to something the simulation really has, so the player who flies there finds it.

It isn't a critical system. The human's example: a death "can just be a small chance that someone mentions it between maybe 3 and 12 in game days of it happening". Nothing the player
needs is told only here.

### DLG-2 The files `v1` `proposed`

JSON, in `dialogue/`, one file a subject (`chat.json`, `market.json`, `war.json`, `news.json`, `notices.json`, …). Every `.json` file there is read when the game starts. A file is a
list of trees. The shortest tree is a line:

```json
{"id": "chat.empty.hold", "when": [["speaker.role", "is", "trader"], ["speaker.cargo", "known", false]],
 "say": ["Flying empty. Every sector I cross is money I'm not making."]}
```

A longer one has nodes, and the player can answer:

```json
{
  "id": "market.tip",
  "when": [["speaker.role", "is", "trader"], ["speaker.opinion", ">=", -10], ["market.sell_days", "<", 15], ["market.gain", ">", 1.25]],
  "weight": 2,
  "rest_days": 4,
  "start": "open",
  "nodes": {
    "open": {
      "say": ["{market.sell} was paying {market.sell_price} a ton for {market.good} when I was there, {market.sell_days} ago."],
      "replies": [{"text": "Where's it cheap?", "go": "where"}, {"text": "Noted.", "go": null}]
    },
    "where": {"say": ["{market.buy}, at {market.buy_price}. That was {market.buy_days} ago, mind."], "do": {"map": "market.buy"}}
  }
}
```

And two ships can talk to each other while the player listens:

```json
{
  "id": "chat.came.from",
  "when": [["speaker.bound", "known", true]],
  "cast": {"b": [["b.from", "is", "{speaker.bound}"], ["b.seen", "<", 12]]},
  "start": "ask",
  "nodes": {
    "ask": {"say": ["Anyone been to {speaker.bound} lately? I'm on my way there."], "then": "answer"},
    "answer": {"by": "b", "say": [
      {"text": "I left it {b.seen} ago. Nobody's smiling there.", "when": [["b.mood", "<", 0.4]]},
      {"text": "Left it {b.seen} ago. It's fine. Dull, but fine.", "when": [["b.mood", ">=", 0.4]]}]}
  }
}
```

| Key | Means |
|---|---|
| `id` | Unique across all files: subject, then what it's about |
| `kind` | `chatter` (if left out), `alert`, `distress` or `notice`. Chatter is someone passing the time. The others are said once when something happens (`on`), and show in their own colours |
| `on` | For anything but chatter, what it announces: `siege`, `gate_taken`, `gate_dark`, `raid`, `drought`, `bumper`, `festival`, `guard`, `shortage`, `news` (a planet changed hands), `war`, `truce`, `attack` (the speaker is being attacked) |
| `voice` | Who says it: `ship` (if left out), a real character near enough to hear; `port`, the port of the planet it's about, or the nearest; `authority`, the Trade Authority |
| `when` | Conditions, all of which must hold: `[fact, op, value]`, with op one of `is`, `not`, `in`, `<`, `<=`, `>`, `>=`, `known` (true or false). `{"any": [ … ]}` holds if one of those in it does. A value written `"{fact}"` is that fact's. A fact nobody knows fails every test but `known` false. On a tree, a reply, or a `say` line written as `{"text": …, "when": …}` |
| `cast` | Others who speak in it, each a name with the conditions that one must meet, written with the name where the speaker's facts have `speaker`: `b.role`. The tree is only said when there's somebody on the channel for each part |
| `weight` | How likely against the others that fit (1 if left out). The more particular a tree is, the higher |
| `rest_days` | Game days before the player hears it again, from anyone (10 if left out) |
| `teaches` | Names from the world that the tree uses (DLG-7). Each time it's heard, `heard.<name>` goes up by one |
| `start`, `nodes` | Where it opens, and what's in it. A tree with `say` of its own and no `nodes` is one node |
| `say` | Ways of saying the same thing; one that fits is picked. `{fact}` is filled in, and a line that names a fact nobody knows isn't said |
| `by` | On a node: which of the cast says it. The speaker, if left out |
| `replies` | What the player can say. Four at most, a line each; `go` is a node, or `null` to end |
| `then` | On a node: where it goes on to without the player. With replies, where it goes if they let it pass. Left out, it ends there |
| `do` | Something the game does as it's said. Only `{"map": fact}`: that planet is marked on the map for ten days |

A tree is a tree: no node leads back to one before it, and none is out of reach. A file or a tree with something wrong in it is left out and reported when the game starts, and the
rest go on without it. `make check` fails on any.

### DLG-3 What a line can know `v1` `proposed`

All of these are there. What kind of thing a fact is says how it's spoken: money in round credits, days as "a few hours", "a week", "two months", a good by its name.

| Fact | Is |
|---|---|
| `speaker.name`, `.role`, `.faction` | Their name; `trader`, `commander`, `scout`, `steward`, `governor`, `leader`, `pirate`, `drifter`, or for a voice `port` or `authority`; their faction, by its name |
| `speaker.from`, `.bound`, `.governs` | The planet they last put in at, the one they're going to, and the one they govern |
| `speaker.wealth`, `.reputation`, `.strength`, `.ships`, `.ship` | Credits, reputation, fighting strength, how many ships, and what they fly |
| `speaker.cargo`, `.paid` | The good in their hold, and what they paid a ton |
| `speaker.mood`, `.level`, `.seen` | What they last saw at `.from`: its happiness (0 to 1), how dear things are there (1: as usual), and how many days ago that was |
| `speaker.at_war`, `.opinion`, `.friend`, `.foe` | Whether their faction's at war; what they think of the player, −100 to 100; whether they're of the player's faction; whether they'd attack the player |
| `speaker.culture`, `.risk` | Their culture (WLD-18), a number until cultures have names; how bold they are, 0 to 1 (CHR-4) |
| `player.name`, `.role`, `.faction`, `.wealth`, `.ship`, `.strength`, `.reputation`, `.cargo`, `.working`, `.culture` | The player's. Role is `captain`, `trader`, `commander`, `governor` or `leader`; working, whether they're on a job |
| `here.name`, `.faction`, `.population`, `.happiness`, `.order`, `.makes`, `.governor` | The nearest planet of the sector the player is in, if it has one. Population in millions; happiness and order 0 to 1 |
| `area.sector`, `.risk`, `.holder`, `.lattice`, `.crowd`, `.day` | The sector's name, how dangerous it is (TRD-16), whose it is, whether the player's on the Lattice, how many are on the channel, and the day |
| `market.good`, `.buy`, `.buy_price`, `.buy_days`, `.sell`, `.sell_price`, `.sell_days`, `.gain`, `.trip` | The best trade the speaker knows of (INF-2): what, where it's cheap, where it's dear, how old each of those is, how many times over it pays, and how many days apart they are. It's what they believe, and may be stale |
| `war.enemy`, `.strength`, `.lost`, `.taken`, `.days` | The speaker's faction's biggest war: who with, how strong theirs is against the enemy's (1: even), planets lost and taken, and how long |
| `feud.a`, `.b`, `.truce`, `.days` | A war, or a truce, between two factions near here that the speaker isn't one of |
| `news.planet`, `.from`, `.to`, `.lord`, `.how`, `.days` | The last planet near here to change hands: `taken`, `free` (it went its own way) or `pirate`. `.lord` is who leads the faction that has it now, if anyone does |
| `death.name`, `.role`, `.planet`, `.days`, `.note`, `.culture` | Somebody who died in the last fifteen days: who, what they were (`trader`, `commander`, `governor`, `pirate`, `drifter`), where they were from, and how well known (their reputation) |
| `siege.planet`, `.by`, `.power`, `.days` | The nearest siege |
| `gate.name`, `.planet`, `.by`, `.dark`, `.lanes`, `.days` | The nearest gate that's held, or has raiders at it (`.dark`): what the gate is called, who runs it, and how many hop lanes it has on screen, which may be none (WLD-9) |
| `raid.sector`, `.planet`, `.days` | The nearest pirate raid in the last three days |
| `drought.planet`, `.good`, `.days`; `bumper.…`; `festival.planet`, `.days` | The nearest bad season, good season and festival (PRD-11) |
| `guard.planet`, `.order`, `.days` | The nearest planet that's called for guards |
| `shortage.planet`, `.good`, `.power` | The nearest planet going short of something, and how short, 0 to 1 |
| `heard.<name>` | How many times the player has heard a tree that `teaches` that name (DLG-7) |

One of a kind of trouble is in mind at a time, the nearest. A tree `on` something has that one's facts.

**A line may want a fact that isn't in this table.** Add it to `dialogue/WANTED.md` with what it means, and leave the tree out until the game has it: a tree that asks about a fact the
game doesn't know is reported.

### DLG-4 How it reads `v1` `proposed`

- **Short.** One or two sentences a line. They're on an open channel, and everyone can hear.
- **No instructions.** Nobody tells the player which key does what or how the game works. They talk about their own lives in it.
- **From where they stand.** A trader sees a war as risk and prices, a commander as pay and a planet of their own, a governor as neighbours.
- **Bored, mostly.** It's a long way between planets. People complain, joke, ask after places and argue with whoever answers.
- **Plain fallbacks.** Every subject has a few trees with few or no conditions, so there's always something to say.
- **Cultures come later** (DLG-7). Until then nothing depends on one, and nothing invents one.
- **They, for anyone** whose pronouns aren't given.

### DLG-5 The board `v1` `rendered`

The human's: "a message board that runs while the ship is traveling. Alerts, requests for help, notifications from authorities, etc can also go here." Not in port, where the clock is
stopped (WLD-15). "What do people do if they're bored and there's a joint communication platform? They chat on it."

The rest is the assistant's *(proposed)*:

- **Who's on it.** Real characters: everyone under way within 1.2 sector widths, and everyone in port at the planets of the sector the player's in. Their names
  show in their faction's colour. The board says how many there are. With nobody near, nobody talks.
- **On the Lattice** it's those within 2.5 sector widths who are on the player's road and going the player's way, and nobody else: not who's coming the other way, on another road,
  out in open space or in port. The human's: "the time window is too short otherwise". Changing road, or sides of one, changes who's on it.
- **Chatter.** One thread at a time. When one ends, the next starts 40 to 85 real seconds later, sooner the more there are near: that much with about fifty, up to half as long again with a handful, down to two thirds with two hundred. On the Lattice that counts everyone near, whichever way
  they're going, so the road is no quieter for having fewer on it to hear. Someone on the channel is picked, and of the trees
  that fit them, one by weight. Now and then it's the nearest port, or on the Lattice the Authority instead. No new chatter starts while the player is fighting.
- **Answering.** When a line has replies they show under it, numbered, and 1 to 4 says one. They stay 16 seconds. Letting it pass is an answer too (`then`).
- *(2026-12-30, the human's)* **A ship the player answers becomes their target,** so they can find it. Out of sensor range it's marked with its name and how far off it is, and on the compass, then becomes the
  target once it's near enough. A caller for help stays marked until it's found or lost, anyone else while the talk lasts. An answer that ends the talk doesn't do it, and an enemy who's the
  target stays so. On the Lattice the ship is followed, as a target is.
- **Nobody speaks for the dead, or from out of earshot.** A thread ends when someone in it has died, or is no longer on the channel: they flew on or turned off, or the player did. It ends when the player lands, too.
- **Everything said lately** is on Y: the last 60 posts, with the day.
- **A place someone names** (`do`) is ringed on the map for ten days.
- **Kept with the game** (CHR-18): what's resting, what's been announced, what the player has heard (DLG-7) and the places marked.
- **Chance.** The board draws from a stream of its own, never the simulation's (ARC-5).

*Open, for the human:* whether pirates should be on the channel at all (they are, and taunt); a sound when a post arrives (there's none); and the player starting a conversation
themselves `later`.

### DLG-6 What's announced, and how far word carries `v1` `proposed`

An alert, a notice or a call for help is said once for each thing that happens, by a voice that would say it: a port for its own planet, the Authority for gates, raids and wars, a
ship for what it's seen, or for itself when it's attacked.

| `on` | Is |
|---|---|
| `siege` | A planet under siege (MIL-10) |
| `gate_taken`, `gate_dark` | A gate held against everyone else (MIL-17), or with raiders at it, so that its lanes are dark (WLD-9) |
| `raid` | Pirates raided a sector in the last three days (TRD-16) |
| `drought`, `bumper`, `festival` | A planet's bad season, good season or festival (PRD-11) |
| `guard` | A planet near revolt has called for guards (ECO-13) |
| `shortage` | A planet has less than 85% of what it needs of something |
| `news` | A planet changed hands |
| `war`, `truce` | Two factions went to war, or stopped |
| `attack` | Someone on the channel is in a battle they didn't start, near enough for the player to get to it: 4.5 km, where fights are fought on screen (ARC-13) |

*(2026-12-30, the human's: "I shouldn't get distress messages from that far out".)* A fight farther off is settled in a few seconds, so by the time anyone got there it would be over.

**A sector somebody names is marked on the map** for as long as a planet is, with what was said of it *(2026-12-30)*.

The channel is a radio, and a short one, so that news still moves at the speed of ships (INF-1): trouble is told of within 3 sector widths, and a war if either side's seat is within 6.
Word takes about a third of a day to cross a sector's width, so what's far is told late, and until then nobody speaks of it either. A shortage counts from when it was first seen from
where the player is, since the world doesn't keep when one began. A speaker's own talk is only what that character knows (INF-2): a price they saw is as old as
when they saw it, and they say so.

What's been going on a while when the player arrives isn't announced, unless it's still a danger: a siege, a gate, a planet calling for guards, an attack.

*Open, for the human:* those ranges. Wider, and the board becomes the fastest news there is.

### DLG-7 Names are learned by hearing them `v1` `proposed`

The human's: culture shapes how people talk, and talk is how the player learns the world, not cinematics or a codex. "Maybe the ritual has a name, so that when NPCs bring it up the
character starts learning about it through their conversation."

The assistant's: a culture's lines are trees with `speaker.culture` in `when` and a higher weight. A tree that uses a name from the world says so in `teaches`, and the board counts how
often the player has heard each (`heard.<name>`). So a name can be met in stages. First it's dropped in passing, by someone who assumes you know it; later lines, for a player who's
heard it a few times, say more:

```json
{"id": "varn.daughter", "when": [["speaker.culture", "is", 2]], "teaches": ["varn"], "weight": 3, "say": [
  {"text": "My daughter stands her Varn this year. I haven't slept.", "when": [["heard.varn", "<", 2]]},
  {"text": "You know the Varn by now. Two blades, one circle. She's ready.", "when": [["heard.varn", ">=", 2]]}]}
```

Nothing in `dialogue/` does this yet: cultures are numbers until the human names them and says what they're like.
