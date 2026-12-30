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
| Say it differently as things differ | A line as `{"text": …, "when": [ … ]}` |
| Compare two facts | A value in braces: `["b.from", "is", "{speaker.bound}"]` |
| Make it likelier, or rarer | `"weight"` (1 if left out), and `"rest_days"` before it's heard again (10) |
| Mark a planet on the map | `"do": {"map": "market.buy"}` on the node that names it |
| Announce something that's happened | `"kind": "alert"` (or `notice`, `distress`), `"on": "siege"`, and usually `"voice": "port"` or `"authority"` |
| Teach a name from the world | `"teaches": ["varn"]`, and lines that change with `["heard.varn", ">=", 2]` |

The facts are in the spec's DLG-3, and in `VOCAB` in `scripts/dialogue.gd`. If a line wants one that isn't there, put it in `WANTED.md`.

## How it should read

Short. One or two sentences. They're bored, on an open channel, a long way from anywhere. They talk about their own lives: a trader about prices and risk, a commander about pay,
a governor about neighbours. Nobody explains the game. What's said as fact is true, or true as far as they know. "They" for anyone.

On the Lattice (`area.lattice`) whoever speaks is on the player's road and going their way: ahead of them or behind, never passing. The port doesn't chat there; the Authority does.
