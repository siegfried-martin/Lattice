class_name Flyers
## Who's flying in the space world (NET-7), as it keeps them (`space_world.flyers`): {id: the player's character, pos: in the world, vel,
## among: in a cluster of rocks or by one}. What's decided there is decided for all of them, and these are the questions it asks.


## Whether any of them is this near a place.
static func within(who: Array, p: Vector3, far: float) -> bool:
	return who.any(func(f): return (f.pos as Vector3).distance_squared_to(p) <= far * far)


## The one nearest a place, or {} if nobody's flying.
static func nearest(who: Array, p: Vector3) -> Dictionary:
	var best := {}
	for f in who:
		if best.is_empty() or (f.pos as Vector3).distance_squared_to(p) < (best.pos as Vector3).distance_squared_to(p):
			best = f
	return best


## How far the nearest is from a place: INF if nobody's flying.
static func off(who: Array, p: Vector3) -> float:
	var f := nearest(who, p)
	return INF if f.is_empty() else (f.pos as Vector3).distance_to(p)
