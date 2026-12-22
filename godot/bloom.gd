extends RefCounted
## Color coming back. Each color she has taken is "bloomed" by an amount from 0 to 1 that climbs, slowly, while she plays
## (GAME_DESIGN: "the hub gains color as worlds are restored", and the doc's Metroidvania layer: restored color shows itself in
## the worlds she has already been through). It is view state only: nothing in the rules reads it. main.gd keeps one dictionary
## {color: 0..1} for the whole game (like `taken`) and calls `step` once a frame; bloom_paint.gd draws it.
##
## A color does not start to come back in its own world (the moment of taking is that stage's own), only once she is elsewhere,
## and it takes RISE frames (about 25 seconds) to come all the way, so in Gray Hollow she watches it spread.

const RISE := 1500

## `owned` is every color she has (taken or granted), `stage` the stage she is in. Returns the dictionary, changed in place.
static func step(bloom: Dictionary, owned: Array, stage: String) -> Dictionary:
	for k: String in owned:
		if k == stage:
			continue
		bloom[k] = minf(1.0, float(bloom.get(k, 0.0)) + 1.0 / float(RISE))
	return bloom


## Everything that is back so far, 0 to 1 (the mean of the primaries, say: how much of the world has its color).
static func total(bloom: Dictionary) -> float:
	var t := 0.0
	for k: String in bloom:
		t += float(bloom[k])
	return t / 12.0
