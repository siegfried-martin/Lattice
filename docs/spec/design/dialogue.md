# Dialogue (DLG)

What people say to the player, and how it's written down. *(2026-12-30)* The human's: dialogue trees for messages, written by an agent of their own in a configuration language, for
the game to load. Chit-chat, market talk, war news and deaths first; more once there are cultures and their stories (WLD-18). The format below is the assistant's. **Nothing loads it yet.**

### DLG-1 Talk is its own thing `v1` `proposed`

It isn't part of how news travels in the simulation (INF-1): no character learns anything from it. A line draws on the world as it is when it's said, and the player can act on what they hear.
So what's said as fact is true, or plainly a guess or an opinion.

### DLG-2 The files `v1` `proposed`

JSON, in `dialogue/`, one file a subject (`chat.json`, `market.json`, `war.json`, `deaths.json`, …). A file is a list of trees:

```json
[
  {
    "id": "war.losing.trader",
    "when": [["speaker.role", "in", ["trader"]], ["speaker.at_war", "is", true], ["war.strength", "<", 0.7]],
    "weight": 2,
    "rest_days": 30,
    "start": "hello",
    "nodes": {
      "hello": {
        "say": ["{war.enemy} are twice what we are. I've moved my money out of {here.name}.", "I carry less every trip. Nobody wants to be caught full by {war.enemy}."],
        "replies": [
          {"text": "Who's winning?", "go": "score"},
          {"text": "Where are you taking it?", "when": [["market.best_planet", "known", true]], "go": "tip"},
          {"text": "Good luck.", "go": null}
        ]
      },
      "score": {"say": ["They are. {war.planets_lost} planets since it began."], "replies": []},
      "tip": {"say": ["{market.best_planet}. They're paying {market.best_price} for {market.good}."], "do": {"map": "market.best_planet"}, "replies": []}
    }
  }
]
```

| Key | Means |
|---|---|
| `id` | Unique across all files: subject, then what it's about |
| `when` | Conditions, all of which must hold: `[fact, op, value]`, with op one of `is`, `not`, `in`, `<`, `<=`, `>`, `>=`, `known` (true or false). `{"any": [ … ]}` holds if one of those in it does. On a tree, a reply, or a node's `say` line written as `{"text": …, "when": …}` |
| `weight` | How likely against the others that fit (1 if left out). The more particular a tree is, the higher |
| `rest_days` | Game days before the player hears it again, from anyone (10 if left out) |
| `start`, `nodes` | Where it opens, and what's in it. Every `go` is the name of a node, or `null` to end |
| `say` | Ways of saying the same thing; one is picked. `{fact}` is filled in |
| `replies` | What the player can say. Four at most, a line each. None: it ends there |
| `do` | Something the game does as it's said. Only `{"map": fact}`: that planet can be shown on the map |

### DLG-3 What a line can know `v1` `proposed`

| Fact | Is | |
|---|---|---|
| `speaker.name`, `.faction`, `.planet`, `.bound` | Their name, faction, the planet they're at or `.governs`, and the one they're going to | there |
| `speaker.role` | `trader`, `commander`, `scout`, `steward`, `governor`, `leader`, `pirate`, `drifter` | there |
| `speaker.wealth`, `.reputation`, `.strength`, `.ships`, `.cargo` | Credits, reputation, fighting strength, how many ships, and the good they're carrying | there |
| `speaker.at_war`, `speaker.opinion` | Whether their faction's at war; what they think of the player, −100 to 100 | to add |
| `speaker.culture`, `speaker.risk` | Their culture; how bold they are, 0 to 1 (CHR-4) | to add |
| `player.name`, `.wealth`, `.ship`, `.strength`, `.role`, `.faction` | The player's | there |
| `here.name`, `.faction`, `.population`, `.happiness`, `.order`, `.makes`, `.governor` | The planet they're at. Happiness and order run 0 to 1 | there |
| `market.good`, `.price`, `.best_planet`, `.best_price`, `.days` | A good made or wanted here, its price, and a better one within reach, with how far off it is | to add |
| `war.enemy`, `.strength`, `.planets_lost`, `.planets_taken`, `.days` | The speaker's faction's biggest war: who with, how strong theirs is against the enemy's (1: even), and how it's gone | to add |
| `news.planet`, `.from`, `.to`, `.days` | The last planet nearby to change hands | there |
| `death.name`, `.role`, `.planet`, `.by`, `.days` | Somebody of note who died lately, where, and who did it | to add |

"There" means the game has it already, and "to add" that it will when this is hooked up. **A line may use a fact that isn't in this table.** Add it to `dialogue/WANTED.md` with what it means. A tree
whose facts the game doesn't have is left out and reported, not broken.

### DLG-4 How it reads `v1` `proposed`

- **Short.** One or two sentences a line. They're over a radio, or at a counter.
- **No instructions.** Nobody tells the player which key does what or how the game works. They talk about their own lives in it.
- **From where they stand.** A trader sees a war as risk and prices, a commander as pay and a planet of their own, a governor as neighbours.
- **Plain fallbacks.** Every subject has a few trees with few or no conditions, so there's always something to say.
- **Cultures come later.** Until then nothing depends on one. When they do, they're trees with `speaker.culture` in `when`, and a higher weight.
- **They, for anyone** whose pronouns aren't given.
