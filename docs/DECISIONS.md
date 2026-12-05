# Decisions log

Design choices made without asking, so each can be reviewed and reversed. Newest stage last.

## Stage 2: level generators

- **The generators are the source for gates, power and memory levels.** They now live in `tools/levelgen/` and `tools/levelgen/check.sh` (run by `tools/stress.sh`) fails if a level file differs from what its generator writes. To change a level, edit the generator and re-run it. Reverse: delete `tools/levelgen/` and the check line in `tools/stress.sh`; the JSON files stand on their own.
- **The level files were re-written in one format** (stars on several lines). Their content is unchanged.
- Coding levels (`levels/data`, `levels/logic`) are still hand-written JSON.
## Stage 3: diode, LED and transistor

- **Saves name puzzles by file** (`power/09_inverter`), not by position (save version 5). Old saves are converted with the frozen version-4 order. This is what lets new puzzles and packs be added anywhere without moving anyone's stars. Reverse: not worth reversing.
- **The diode is ideal:** no 0.6 V drop, a sliver of resistance when conducting, a perfect block the other way.
- **The LED is a one-way bulb:** 6 Ω, same brightness rules as the bulb, no series resistor needed. A real LED needs a resistor; that could be a later level. LEDs share the lamp names (L1, L2) with bulbs.
- **The transistor is a simple switch** (your choice): it conducts while its gate is above half the battery's voltage (3 V of 6 V), measured against −, and the gate takes no current. A gate left unwired counts as 0 V.
- **Wires only run from a bottom socket to a top socket**, so a diode or LED can't be "put in backwards" by itself; it blocks only when the circuit pushes the wrong way (as in One Way).
- **New level field `require`:** No Moving Parts and Two Transistors can be lit with bare switches, so they demand their transistors: a run that lights the right lamps without them fails with "this puzzle is about the transistor". Reverse: delete `require` from the level in `tools/levelgen/mklevels.py`.
- **Four new Electronics levels (11 to 14):** One Way (diode), Either Lamp (LEDs, two diodes make OR), No Moving Parts (transistor), Two Transistors (in a row, AND). I changed the plan here: the transistor *inverter* needs a pull-up resistor, which is a new idea, so it moved to Relay Room and level 13 became the simplest transistor circuit.
- The GOAL strip reads LAMPS instead of BULBS on levels that only offer LEDs.

## Stage 4: Relay Room

- **A new pack, `relay` ("Relay Room"), sits second in the tab row**, after Electronics. It uses the Electronics engine and parts; nothing new was added to the solver.
- **Eight levels:** NOT, AND, OR, NAND, NOR from relays; Pull-Up (NOT from a transistor and a resistor); Transistor NAND; XOR from Relays (four relays, the capstone). The lamp is always called Q and each card shows the gate's truth table.
- **Each level demands its parts with `require`** (so many relays or transistors), because AND and OR can be made from bare switches. An alternative I did not build: "signal" inputs that can't be put directly in the lamp's path. Reverse: delete `require` from a level in the generator.
- **Pull-Up offers 2 Ω and 6 Ω resistors.** With 2 Ω the transistor pulls Q fully dark and the battery gives 3 A; with 6 Ω and the transistor off, Q shares the 6 V with the resistor and is dim, which fails with the usual "sharing the 6 V" message. So the reference answer puts the resistor *above* the branch, and Q across the transistor. This is not how a real pull-up is sized (a real one is large and the load is light); it is the simplest version that works with 6 Ω bulbs.
- **Stars:** block count of my reference answer for 3 stars, one more for 2.
- The plan listed "any gate from NAND" as an alternative capstone. I chose XOR because it needs both relay kinds and is the gate the adders rest on.
