# Writing for the channel

What's said on the board while the player flies. The rules are `docs/spec/design/dialogue.md` (DLG-1 to DLG-7): this is the short version.

- Every `.json` file here is read when the game starts. A file is a list of trees. Put a tree in the file for its subject, or start a new file.
- `make check` reads them all against a live world and fails on anything wrong: a fact that doesn't exist, a reply that goes nowhere, a line that can't be filled. Run it after writing.
- `make tour-board` shows the board on screen.

## The least there is

```json
{"id": "chat.empty.hold", "when": [["speaker.role", "is", "trader"], ["speaker.cargo", "known", false]],
 "say": ["Flying empty. Every sector I cross is money I'm not making.", "Nothing in the hold but an echo."]}
```

An `id` nobody else has, the conditions it's said under, and a few ways of saying it. A line may name any fact in `{braces}`. If the speaker doesn't know that fact, the line isn't said.

## More

| To | Write |
|---|---|
| Let the player answer | `"nodes"`, with `"replies": [{"text": …, "go": "node"}]` on one. Four replies at most. `"go": null` ends it |
| Go on without the player, or when they don't answer | `"then": "node"` |
| Have someone else answer | `"cast": {"b": [conditions on b]}`, and `"by": "b"` on their node. Their facts are `b.name`, `b.from`, … |
| Have someone join in if they're there | `"maybe": {"b": [ … ]}`. The tree is said without them, and never goes to a node of theirs |
| Go on in one of several ways, or stop | `"then": ["doubt", "warn", null]`. One that can be said is picked. `{"go": "doubt", "weight": 3}` makes one likelier |
| Open in one of several ways | `"start": ["boast", "scare"]` |
| Put the player's reply several ways | `"text": ["Where's it cheap?", "Where did you load?"]` |
| Say it differently as things differ | A line as `{"text": …, "when": [ … ]}` |
| Compare two facts | A value in braces: `["b.from", "is", "{speaker.bound}"]` |
| Make it likelier, or rarer | `"weight"` (1 if left out), and `"rest_days"` before it's heard again (10) |
| Mark a planet on the map | `"do": {"map": "market.buy"}` on the node that names it |
| Have an event's ship call the player (EVT-1) | `"kind": "hail"`, `"on": "event.stranded"` (or `distress`, `convoy`, `message`). What the player agrees to is `"do": {"act": "give"}` (or `aid`, `escort`, `carry`), and `"no"` where they don't |
| Answer a hail (DLG-8) | `"kind": "hail"`, `"on": "hail"`. The speaker is whoever the player called up, and what they do about it is `"do": {"act": "help"}` (or `hire`, `call`, `fuel`, `toll`) on the node where they say they will |
| Announce something that's happened | `"kind": "alert"` (or `notice`, `distress`), `"on": "siege"`, and usually `"voice": "port"` or `"authority"` |
| Teach a name from the world | `"teaches": ["varn"]`, and lines that change with `["heard.varn", ">=", 2]` |

The facts are in the spec's DLG-3, and in `VOCAB` in `scripts/dialogue.gd`. If a line wants one that isn't there, put it in `WANTED.md`.

A name that comes from a fact can be clicked in the log (Y): somebody's (`{b.name}`, `{here.governor}`) finds them, a place's (a planet, a faction, `{raid.sector}`, `{gate.name}`)
opens the map on it. There's nothing to write for that, but only a fact does it: a name typed into a line is just words.

## How it should read

Short. One or two sentences. They're bored, on an open channel, a long way from anywhere. They talk about their own lives: a trader about prices and risk, a commander about pay,
a governor about neighbours. Nobody explains the game. What's said as fact is true, or true as far as they know. "They" for anyone.

**Many ways of saying it.** A tree that's heard often wants six or more openings, and a line isn't said again until the others have been. Vary the answers with who's speaking
and how things stand (`speaker.cargo`, `speaker.bound`, `speaker.opinion`, `player.ship`), with a plain line for when none of that is known.

**Several voices.** Someone says a thing, someone else doubts it or tops it, a third has the last word, or nobody does. Whoever answers has to be answering what was said: where the
openings differ in kind, give each its own node to go on to. A traveller may brag about themselves (and be doubted); the place, the price and the date are still the world's.

**A reply is worth giving.** It gets the player something they didn't have, or it's their own voice in the talk and is answered in kind. Not what the map or a clicked name
already shows: not how far, where, or who. A reply that leads to a node is only offered when that node has something to say.

**Goods are singular and plural** (food, metals, volatiles): don't write "it", "is" or "are" of `{market.good}`.

On the Lattice (`area.lattice`) whoever speaks is on the player's road and going their way: ahead of them or behind, never passing. The port doesn't chat there; the Authority does.
