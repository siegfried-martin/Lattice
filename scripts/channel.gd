class_name Channel
extends Node
## The channel as a server runs it (NET-11): a board for each player, run where they are, with what's said on one said on every other
## whose player is in earshot of whoever said it. "A line is said once, by a ship, and every player in earshot of that ship gets it."
## What's asked of a player is asked on theirs alone; the others near hear it as talk.
##
## It sends nothing itself: whoever has it is told who's to hear what (`said`, `asks`, `pinned`) and passes it on.

signal said(who: int, p: Dictionary)      # this player hears this (a Board's post)
signal asks(who: int, so: Dictionary)     # who's waiting on this player has changed (Board.so)
signal pinned(who: int, planet: int, sector: int, words: String)

var boards := {}               # character -> their Board: kept while they're away, so nothing's told them twice
var _at := {}                  # character -> where they are (sector widths), of those flying now
var _was := {}                 # character -> what was last said of who's waiting on them (its hash)


func _exit_tree() -> void:
	for who in boards:
		Board.seats.erase(who)


## A player's board, made the first time it's wanted.
func board(who: int) -> Board:
	if not boards.has(who):
		var b := Board.new()
		b.who = who
		add_child(b)
		b.posted.connect(_posted.bind(who))
		b.pinned.connect(func(planet: int, sector: int, words: String): pinned.emit(who, planet, sector, words))
		boards[who] = b
		Board.seats[who] = b
	return boards[who]


## A moment of a player's flying: Board.run for them. dt: real seconds.
func run(dt: float, who: int, ctx: Dictionary) -> void:
	var b := board(who)
	var at: Vector3 = ctx.at
	_at[who] = Vector2(at.x, at.z) / Galaxy.WIDTH
	b.run(dt, ctx)
	_tell(who)


## They've put in somewhere, or gone: nobody's on the channel in port (DLG-5).
func leave(who: int) -> void:
	_at.erase(who)
	if boards.has(who):
		boards[who].leave()
		_tell(who)


## A player answers with the nth thing they could say. False if nobody's waiting on them.
func answer(who: int, n: int) -> bool:
	if not boards.has(who) or not _at.has(who):
		return false
	var ok: bool = boards[who].reply(n)
	_tell(who)
	return ok


## Who's waiting on a player, said when it's changed. How long is left isn't news: their game counts it down.
func _tell(who: int) -> void:
	var so: Dictionary = boards[who].so()
	var key := [so.asks, so.wants, so.talking, so.hailing].hash()
	if key != _was.get(who, 0):
		_was[who] = key
		asks.emit(who, so)


## Something's been said on a player's board: they hear it, and so does every other player in earshot of whoever said it. Somebody
## who's on the other's channel is in their earshot; for one who's nobody in particular, or the player, it's how far apart the two are.
func _posted(p: Dictionary, who: int) -> void:
	said.emit(who, p)
	if not _at.has(who):
		return
	var mine: bool = p.who == "You" and p.by < 0
	for other in _at:
		if other == who:
			continue
		var b: Board = boards[other]
		var near: bool = not b.member(p.by).is_empty() if p.by >= 0 else (_at[other] as Vector2).distance_to(_at[who]) <= Board.T.range
		if not near:
			continue
		var heard := p
		if mine:   # what one player says, the others hear as theirs
			heard = p.merged({"who": boards[who].speaker(), "color": Board.TEXT}, true)
		b.overhear(heard)
		said.emit(other, heard)
