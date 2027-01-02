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

*(2026-12-31, the human's.)* **A traveller's tale is the one exception.** "I was down in sector J3, 6 pirates came outta nowhere. I had to take em all down. most heroic day of my life."
Someone may brag about themselves, and the others may say they don't believe a word. The place, the raid and how long ago it was are still the world's own, and a tale is written so
that nobody could take it for news: the number of pirates is the teller's, and somebody on the channel usually says so.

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

And ships can talk to each other while the player listens:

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

*(2026-12-31, the human's: "maybe the start to the sequence could be different but the end the same, or no end".)* A tree needn't go the same way twice. It can open at one of
several nodes, go on to one of several or stop, and take in whoever happens to be there:

```json
{
  "id": "pirates.tale",
  "when": [["raid.sector", "known", true], ["raid.sector", "not", "{area.sector}"], ["speaker.role", "in", ["trader", "drifter"]]],
  "maybe": {"b": [["b.role", "not", "pirate"]], "c": [["c.role", "not", "pirate"]]},
  "start": ["boast", "boast", "after"],
  "nodes": {
    "boast": {"say": ["I was down in {raid.sector}. Six pirates came out of nowhere. Had to take them all down. Most heroic day of my life."],
              "then": [{"go": "doubt", "weight": 3}, "warn", null]},
    "after": {"say": ["I came through {raid.sector} after the raid. Wreckage for an hour."], "then": ["warn", null]},
    "doubt": {"by": "b", "say": ["I know you, {speaker.name}. If you ever saw more than two pirates you'd have turned tail and run."], "then": ["warn", null]},
    "warn":  {"by": "c", "say": ["I don't know about all those stories. All the same, be careful. {raid.sector} is a dangerous place."]}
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
| `maybe` | Others who speak in it if they're there, written as `cast` is. The tree is said without them: a node of someone who isn't there is never gone to |
| `weight` | How likely against the others that fit (1 if left out). The more particular a tree is, the higher |
| `rest_days` | Game days before the player hears it again, from anyone (10 if left out) |
| `teaches` | Names from the world that the tree uses (DLG-7). Each time it's heard, `heard.<name>` goes up by one |
| `start`, `nodes` | Where it opens, and what's in it. A tree with `say` of its own and no `nodes` is one node. `start` may be a list of nodes, as `then` may |
| `say` | Ways of saying the same thing; one that fits is picked, and none is said again until the others that fit have been. `{fact}` is filled in, and a line that names a fact nobody knows isn't said |
| `by` | On a node: which of the cast says it. The speaker, if left out |
| `replies` | What the player can say. Four at most, a line each; `text` may be a list of ways to put it, and one is shown. `go` is where it leads, as `then` is. A reply that leads somewhere is only offered when there's something to say there |
| `then` | On a node: where it goes on to without the player. With replies, where it goes if they let it pass. Left out, it ends there. It may be a list, and one that can be said is picked: each a node, `null` to end there, or `{"go": node, "weight": 3}` to make it likelier. Saying a node twice in a list does that too |
| `do` | Something the game does as it's said. `{"map": fact}`: that planet is marked on the map for ten days. In a hail, `{"act": …}`: whoever was hailed does it (DLG-8) |

A tree is a tree: no node leads back to one before it, and none is out of reach. A file or a tree with something wrong in it is left out and reported when the game starts, and the
rest go on without it. `make check` fails on any.

### DLG-3 What a line can know `v1` `proposed`

All of these are there. What kind of thing a fact is says how it's spoken: money in round credits, days as "a few hours", "a week", "two months", a good by its name.

| Fact | Is |
|---|---|
| `speaker.name`, `.role`, `.faction` | Their name; `trader`, `commander`, `scout`, `steward`, `governor`, `leader`, `pirate`, `drifter`, or for a voice `port` or `authority`; their faction, by its leader's name (FAC-2), or `CTA`, or `Pirates` |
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
| `news.planet`, `.from`, `.to`, `.lord`, `.how`, `.days` | The last planet near here to change hands: `taken`, `free` (it went its own way) or `pirate`. `.lord` is who governs it now for the faction that has it, if that isn't the faction's own leader |
| `death.name`, `.role`, `.planet`, `.days`, `.note`, `.culture` | Somebody who died in the last fifteen days: who, what they were (`trader`, `commander`, `governor`, `pirate`, `drifter`), where they were from, and how well known (their reputation) |
| `siege.planet`, `.by`, `.power`, `.days` | The nearest siege |
| `gate.name`, `.planet`, `.by`, `.dark`, `.lanes`, `.days` | The nearest gate that's held, or has raiders at it (`.dark`): what the gate is called, who runs it, and how many hop lanes it has on screen, which may be none (WLD-9) |
| `raid.sector`, `.planet`, `.days` | The nearest pirate raid in the last three days |
| `drought.planet`, `.good`, `.days`; `bumper.…`; `festival.planet`, `.days` | The nearest bad season, good season and festival (PRD-11) |
| `guard.planet`, `.order`, `.days` | The nearest planet that's called for guards |
| `shortage.planet`, `.good`, `.power` | The nearest planet going short of something, and how short, 0 to 1 |
| `heard.<name>` | How many times the player has heard a tree that `teaches` that name (DLG-7) |
| `you.attacked`, `you.dry` | In a hail (DLG-8): pirates are after the player; they've a tenth of a tank of Lattice fuel or less |
| `speaker.armed`, `speaker.duty`, `speaker.drive` | In a hail: whoever was hailed has a ship that's for fighting; would go for pirates anyway; has a Lattice Drive |
| `hail.hire`, `hail.fuel` | In a hail: what they'd want to come and fight, and for the fuel they'd part with. Unknown when it isn't for sale |
| `hail.toll`, `hail.quiet` | In a hail, of a pirate: what they'd take to leave the player alone, and for how long, in words (PIR-25). Unknown when they wouldn't be paid |
| `hail.port`, `hail.law` | In a hail: the nearest planet that isn't the pirates', and whether a patrol would answer a call here |
| `event.pay`, `event.fuel`, `you.fuel`, `event.port` | When an event's ship calls (EVT-1): what it pays; the Lattice fuel a stranded ship wants, and whether the player has it to give; where a message is for |

A fact that names somebody or somewhere has what it names behind it, so the log can make a link of it (DLG-5): a planet; a faction, by the planet at its head; `raid.sector` and `area.sector`;
`gate.name`; `here.governor` and `news.lord`; and the name of anyone in the thread. The dead, the pirates and the Authority have nothing behind theirs.

One of a kind of trouble is in mind at a time, the nearest. A tree `on` something has that one's facts.

**A line may want a fact that isn't in this table.** Add it to `dialogue/WANTED.md` with what it means, and leave the tree out until the game has it: a tree that asks about a fact the
game doesn't know is reported.

### DLG-4 How it reads `v1` `proposed`

- **Short.** One or two sentences a line. They're on an open channel, and everyone can hear.
- **No instructions.** Nobody tells the player which key does what or how the game works. They talk about their own lives in it.
- **From where they stand.** A trader sees a war as risk and prices, a commander as pay and a planet of their own, a governor as neighbours.
- **Bored, mostly.** It's a long way between planets. People complain, joke, ask after places and argue with whoever answers.
- **Plain fallbacks.** Every subject has a few trees with few or no conditions, so there's always something to say.
- *(2026-12-31, the human's)* **An answer is worth asking for.** "How far is that?" "Not far enough": "I have a map, it's a pointless question for me to ask. also that answer is equally
  useless and does nothing for immersion." A reply is something the player would say, and what comes back is something they didn't have: a price and where, how strong the besiegers are
  against the ship they're flying, how old the news is, why the speaker's telling everyone. Or it's the player's own voice in the talk, a boast or a kindness, and the other answers it as the person they are.
  Never what the map, the target's panel or a clicked name already shows.
- *(the human's)* **Many ways of saying a thing.** "There's probably a lot of ways for a trader to say 'the price of x good is low on planet y' or 'be careful of sector x there was a
  pirate attack there'." A tree that's heard often has six or more openings, and its answers vary with who's speaking and how the world stands: what they carry, where they're bound,
  how they think of the player, what the player flies.
- *(the human's)* **Playful, and more than two of them.** Someone brags, someone who knows them doesn't believe it, a third says be careful all the same. The same talk opens differently, ends
  differently, or just stops.
- **Words that fit any good.** Goods are singular and plural (food, metals, volatiles), so a line doesn't say "it" or "is" of one.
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
- *(2027-01-02, the human's: "it's hard for me to notice the chat in the bottom left of the screen … Maybe when there is chat that requests a response from the player the chat can be shown at the top of the screen similar
  to incoming missile but not in red?")* **Someone waiting on the player is said over the view:** who it is, what they said, what can be answered with its numbers, and a line for how long they'll wait, in a plate near the
  top of the glass where a warning would be. It's steady and in the channel's own colours: it isn't a warning. It's for whoever is talking to the player in particular (`Board.wants`): someone they hailed or who called
  them (DLG-8, EVT-1), a call for help, and whoever wants an answer now (a toll, PIR-25; a derelict's lockbox, EVT-2). Talk the player could only join in stays on the monitor. It goes when they answer or the wait runs
  out, and it isn't there while the monitor's open in the middle of the screen, which has it. The assistant's: which talk counts, and how it looks.
- *(2026-12-30, the human's)* **A ship the player answers becomes their target,** so they can find it. Out of sensor range it's marked with its name and how far off it is, and on the compass, then becomes the
  target once it's near enough. A caller for help stays marked until it's found or lost, anyone else while the talk lasts. An answer that ends the talk doesn't do it, and an enemy who's the
  target stays so. On the Lattice the ship is followed, as a target is.
- **Nobody speaks for the dead, or from out of earshot.** A thread ends when whoever speaks next has died, or is no longer on the channel: they flew on or turned off, or the player did. It ends when the player lands, too.
  *(2026-12-31)* Someone who'd have joined in later is only missed when their turn comes, and the talk goes another way. And what the player asked is answered: nobody's lost in the moment between a question and its answer.
- *(2027-01-01, the human's)* **It's a monitor in the cockpit** (CKP-3): "a screen with the messages like on a little monitor". On the dash it shows the last few things said, the newest lowest,
  how many are on the channel, and what the player could answer. What was said a while ago dims, and stays. *(It was a panel that came and went, 2026-12-30.)* Its face has its name and its key,
  "Chat (Y)" (CKP-4).
- *(2027-01-01, the human's)* **Opened (Y), it's Global chat:** "when they open the chat it actually opens in a larger window in the center of the screen", and "at the top of the screen it will say
  'global chat' because there will be other buttons later for news and things". It opens as any device does (CKP-2), on its own: the radio is another device, where it was beside the log *(2026-12-30)*. It's one log that
  scrolls, by the wheel, its bar, or PgUp and PgDn, not pages: the last 500 posts, with the day, and it stays where it's put while more is said. An answer can be clicked as well as keyed. Landing puts it away.
- *(2027-01-01, the human's)* **Names in it can be clicked,** and "it will bring up information about them": "locations, ship names, character names". What's known is said beside the log. The assistant's, for the rest:
  - *Somebody's name*, the speaker's over a post or anyone's in one: who they are (what they do, whose they are; and while they're in earshot their ship, what it's carrying, where it's
    bound, how far off, and whether they're friend or enemy), and their ship is looked for as one that was answered is, for as long as they're in earshot. Someone out of earshot is only told about. The dead have no link.
  - *A planet's name*, or a port's (its planet) or a faction's (its capital): what pointing at it on the map says (its governor, faction, culture and people, wealth, defences and exports), its sector, and how far off it is.
    Its governor's name and its sector can be clicked in turn.
  - *A sector's*: who holds it, whose space it is and who its people are (WLD-28), its planets, each to click, and how far off it is. *A gate's*: which planet holds it, and how far off.
  - *A button under what's said of a place*, **Show on map**, opens the map with it and the ship in view. *(2027-01-01, the human's: "clicking locations opens them in the right side panel first and then there is a
    button on that panel to jump to the map". It was a line of text to click before, and before that, 2026-12-30, a place's name opened the map at once.)* A place that isn't on the map yet has no button (WLD-29).
    A planet or sector someone named is ringed there as soon as its name is clicked.
  - What can be clicked is underlined, and nothing on screen says so (the rule against how-to text). A line's writer does nothing for it: any fact that has something behind it is a link (DLG-3).
- **A place someone names** (`do`) is ringed on the map for ten days.
- **Kept with the game** (CHR-18): what's resting, what's been announced, what the player has heard (DLG-7) and the places marked.
- **Chance.** The board draws from a stream of its own, never the simulation's (ARC-5).

*Open, for the human:* whether pirates should be on the channel at all (they are, and taunt); a sound when a post arrives (there's none); and the player starting a conversation
themselves, which is DLG-8.

### DLG-6 What's announced, and how far word carries `v1` `proposed`

*(2026-12-31.)* Notices don't crowd out the talk. A danger (a siege, a gate, a call for guards, an attack) is told as soon as the channel's quiet; anything else waits until 45 seconds after
the last notice of any kind. Where raiders are at work there's a raid every few hours, so it's the sector that's told of, not each raid: once, again only if there's been another raid there
20 days on, and no sector's raid within 10 days of another's being told. Raiders at a gate come and go the same way, and that gate is told of again after 20 days if they've come back. What ships say of the raids among themselves (`pirates.json`) is chatter, and rests as chatter does.

An alert, a notice or a call for help is said once for each thing that happens, by a voice that would say it: a port for its own planet, the Authority for gates, raids and wars, a
ship for what it's seen, or for itself when it's attacked.

| `on` | Is |
|---|---|
| `siege` | A planet under siege (MIL-10) |
| `gate_taken`, `gate_dark` | A gate held against everyone else (MIL-17), or with raiders at it, so that its lanes are dark (WLD-9) |
| `raid` | Pirates raided a sector in the last three days (TRD-16) |
| `drought`, `bumper`, `festival` | A planet's bad season, good season or festival (PRD-11) |
| `guard` | A planet near revolt has called for guards (ECO-13): told once for the planet, however many answer |
| `shortage` | A planet has less than 85% of what it needs of something |
| `news` | A planet changed hands |
| `war`, `truce` | Two factions went to war, or stopped |
| `attack` | Someone on the channel is in a battle they didn't start, near enough for the player to get to it: 4.5 km, where fights are fought on screen (ARC-13) |

*(2026-12-30, the human's: "I shouldn't get distress messages from that far out".)* A fight farther off is settled in a few seconds, so by the time anyone got there it would be over.

**A sector somebody names is marked on the map** for as long as a planet is, with what was said of it *(2026-12-30)*. Neither is marked where the map hasn't been discovered (WLD-29) *(2027-01-01)*.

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

### DLG-8 Hailing `v1` `rendered`

The human's: open space between sectors is "point your ship at the target, max the speed, and play on your phone", and one cure is calling up the ships you pass. "When hailing
another ship you should have options to greet them, ask them about their current goal, ask for assistance if you are under attack or are out of lattice fuel and stranded, or another
way to bribe pirates." And on who comes: "if a named character is in a position where they would be shooting pirates then they will still come for aid. otherwise you will need to
hail them and pay them."

- **L hails the ship you've targeted,** in open space, and so does the button on their card in the chat (DLG-5). The offer is on the HUD only when it would work, and pressed when it
  wouldn't it says why: nothing targeted, they're in dock, someone's waiting on your answer. Your own ships, the drones and the towers aren't hailed.
- **They answer on the channel,** and whatever was being said stops for it. What they say is a tree like any other, `"kind": "hail"`, `"on": "hail"`, in `dialogue/hail.json`, so it has
  its variants, its voices and its conditions. One question a hail: hail again to ask another.
- **What you can ask is what would do something** (DLG-4), on 1 to 4:
  - *Fair flying.* Answered in kind.
  - *Where are you bound?* Where, and with what in the hold; the place is marked on your map. A patrol says it goes where the trouble is. A pirate doesn't say.
  - *I'm under attack.* Only while pirates are after you: nobody passing takes your side against an army, or a fleet you fired on first. Whoever would be fighting pirates anyway comes for nothing: a patrol, and a character on patrol or serving
    whoever holds this space. Anyone else who's armed names a price, 2% of what their ships are worth and 150 credits at the least, and comes if it's paid. Someone with nothing to
    fight with calls it in, which brings the patrol that would have come about now, where there's law for one to come from, and says where the nearest port is.
  - *I'm out of Lattice fuel.* Only with a tenth of a tank or less. A ship with a drive sells enough to bring it to two fifths, at three times what the nearest port would ask, 40
    credits at the least. One without a drive says so.
  - *Name your price,* to a pirate: what PIR-25 would have asked, for the same quiet. It's the same peace whether they'd come for you yet or not. If they wouldn't be paid, because
    you've paid already or you're on a job that's for hunting them, they say so.
- **A price is an answer you can only give if you have it.** "Agreed" isn't offered to someone who can't pay. The money goes to the character who was hailed; paid to somebody who's
  nobody in particular (TRD-15) it's gone from the world, and counted as gone (`stage::pay`). A pirate's price is paid as PIR-25 has it.
- **Whoever comes, fights whoever's after you** until they're dealt with or you've left them behind, then goes on with what they were doing. One of the simulation's own is lent to
  the game for it (ARC-13) and handed back where it is, not as one that was driven off. They can't come if they're an army, in dock, on a lane or in a battle of their own, and then
  they say they can't break off and nothing is paid. Fire on one who came and they're as anyone you've fired on.
- **It changes nothing it isn't seen to change.** Money moves when it's paid, a fight is fought on screen, and the fuel is in your tank. What's said about cargo and destinations
  is what's so (DLG-3).

New facts (DLG-3): `you.attacked`, `you.dry`; `speaker.armed`, `speaker.duty`, `speaker.drive`; `hail.hire`, `hail.fuel`, `hail.toll`, `hail.quiet`, `hail.port`, `hail.law`. What
a node has done is `"do": {"act": …}`, one of help, hire, call, fuel and toll, and only a hail may. An event's ship (EVT-1) answers by a tree of the same kind, `on` its event, whose acts are aid, give, escort, carry and no.

*Not yet:* hailing on the Lattice, where it would be the ships on your road going your way (DLG-5); asking after somewhere or someone in particular; a ship that hails you first
(EVT-1 has ships that call, for what they want). *Open, for the human:* every figure here, which waits for the balance pass at the end of the round.
