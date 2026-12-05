extends RefCounted
## The parts of the puzzle screen that work without the game running (no
## autoloads), so the headless tests can call them: message wording and a
## little layout arithmetic.

## Everything in the ? card that isn't its scrolling text: padding (30 + 30),
## the gap and the button row (14 + 68), and a 12 px margin above and below.
const BRIEF_CHROME := 166.0


## The first gate or chip on the way to the GOAL with an input socket that has
## no wire, as a message. "" if every input is wired.
static func unwired_reason(g: CircuitGraph) -> String:
	for id in g.scored_blocks():
		var t: String = g.blocks[id]["type"]
		for port in BlockDefs.n_in(t):
			if g.wire_to(id, port) < 0:
				return "The {%s} has nothing wired into its %s socket, so it never gives an answer. Every input needs a wire." % [t, BlockDefs.port_name(t, true, port)]
	return ""


## The first step (from 0) in which the circuit never came to rest, or -1.
static func unstable_step(moments: Array) -> int:
	for k in moments.size():
		if (moments[k] as Dictionary).get("unstable", false):
			return k
	return -1


## " through switch A", naming the switch only when there is just one: with
## two, each relay or transistor may belong to a different switch.
static func via_switch(inputs: Array) -> String:
	if inputs.is_empty():
		return ""
	return " through switch %s" % inputs[0] if inputs.size() == 1 else " through a switch"


## True over the toolbar, where a held block is deleted. The top bar above it
## is left out, so a press on Back still reaches the button.
static func in_toolbar(p: Vector2, toolbar_w: float, top: float) -> bool:
	return p.x < toolbar_w and p.y >= top


## Height of the ? card's scrolling part: the text's own height when the card
## fits on screen, otherwise what is left after the card's padding, the button
## row and a small margin above and below.
static func brief_scroll_height(text_h: float, screen_h: float) -> float:
	return minf(text_h, maxf(120.0, screen_h - BRIEF_CHROME))
