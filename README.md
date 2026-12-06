# Bitloom

A 2D puzzle game, made in Godot 4.7 with GDScript, that teaches coding with visual blocks. You snap blocks onto a breadboard and wire them together to turn a row of coloured beads (top) into the goal row (bottom). It works like a set of building blocks for the digital age.

![Puzzle 7 running](docs/screenshots/05_running.png)

| | |
|---|---|
| ![Title](docs/screenshots/01_title.png) | ![Levels](docs/screenshots/02_levels.png) |
| ![Spreadsheet level](docs/screenshots/07_spreadsheet_running.png) | ![Feedback](docs/screenshots/08_feedback.png) |

> **Name not yet trademark-cleared.** Check the trademark registries before a public release. The title lives in `Art.GAME_TITLE` and `config/name`.

## Play

1. Install [Godot 4.7 or newer](https://godotengine.org/download) (the standard build; .NET is not needed).
2. Open `project.godot` in the editor and press **F5**. You can also run it from the command line:

```bash
godot --path .
```

The game controls:
- **Drag from a block in the toolbar** to place it. **Tap** a block in the toolbar to drop it in a free spot.
- **Drag from socket to socket** to wire. **Tap a wire** to remove it. In Logic Gates, Arithmetic and Memory an output can feed several inputs: drag (or tap) from a socket that already has a wire to lay another.
- **Tap a block** that has a setting to change its question or setting.
- An output with **no wire** throws its beads away, like a value a program never uses.
- Drag a block (or tap it, then tap the toolbar) back onto the toolbar to delete it.
- **Peek:** point at a bead in the INPUT or GOAL strip (or hold a finger on it) to see every wire's 1 or 0 for that step. In Electronics it shows that step's meter readings.
- **Run** plays the circuit.
- **?** opens the puzzle's instructions. The first puzzle you open shows a one-screen tour of the controls, which you can see again from the instructions card.
- **Hint** unlocks after 3 runs that don't solve the puzzle. The dots under it count those runs.

Stars and unlocks are saved to `user://progress.cfg`; circuits are not, so every puzzle opens on an empty board (circuits from older saves are dropped; stars are kept). **Reset** on the puzzle list (tap twice) clears all stars. **Clear** empties the board in one tap. Each subject opens with an intro card explaining what you are doing and what it is used for (tap a section heading on the puzzle list to read it again). Hints stay on screen until you tap. **Run** and **Next** are always on the top bar. Next is greyed out until the puzzle is solved, and lights up after a win. The score card has its own Next. Tap outside a dialog, or anywhere while a tip is showing, to dismiss it. After a run, its results stay on the board until you change the circuit, and **Run** runs again straight away.

## What's in this build

- **Logic Lab pack (coding layer):** 21 levels. Levels 1–11 cover text as a list of letters, filtering, partitioning, chained conditions, stacks, loops, interleaving, indexing, pipelines and sorting tabular data. Levels 12–21 teach Python data types: `len()`, slicing, `enumerate()` and tuples, `set()`, `max()`/`min()`, `sum()`, `map()`, list comprehensions, dictionaries and classes. From level 12 every block is in the toolbox. See [docs/DESIGN.md](docs/DESIGN.md) for the level table and block reference.
- **Logic Gates pack (Gate House):** 10 levels on 0/1 bits with NOT, AND, OR, XOR, NAND and NOR. An output socket can feed several wires, so a signal is used twice by running two wires from it. It runs from Flip It (NOT) to building XOR from other gates, NAND universality, a half adder and a full adder.
- **Memory pack:** 10 levels where wires may loop back and each INPUT row is one tick. It runs from a sticky OR through the SR latch and the Flip-Flop to a binary counter, a register and an edge detector.
- **Electronics pack (Power Plant):** 14 levels with a 6 V battery, bulbs, LEDs, resistors, switches, relays, diodes and transistors, worked out by a real DC circuit solver. Readings work like a multimeter: each wire shows its voltage and current, and each part its resistance, the voltage across it and the current through it. Charge flows faster where there is more current, and a short circuit is caught and explained. The pack runs from First Light to a relay changeover.
- **Relay Room pack:** 8 levels on the same circuit solver that build the logic gates from switching parts: NOT, AND, OR, NAND, NOR and XOR from relays, then NOT and NAND from transistors (Transistor NOT, Transistor NAND) with a pull-up resistor. The switch sequence plays every row of the gate's truth table, and each card shows that table.
- **Chips:** solving the Half Adder and the Full Adder turns each into a chip, one block (HA, ADD) that behaves like the puzzle's answer. Solving Ripple Carry makes ADD4, the whole 4-bit adder as one chip.
- **Arithmetic pack** (id `mill`, once called the Number Mill): 10 levels of binary arithmetic built from gates and chips. Each row on the INPUT and GOAL strips carries a small label saying what its bits mean in ordinary numbers ("2 + 3" and "5"). It runs through doubling a number by moving its bits one column left (no gates), place value, 2-bit and 4-bit ripple-carry adders, add one, negative numbers (two's complement), subtraction, comparing, and an add-or-subtract unit with a control bit. The last level, Word Wires, introduces the bus: one thick wire that carries a whole 4-bit word, shown as its number. Sockets are word-typed or bit-typed, and a thick wire only fits a thick socket.
- Every puzzle opens its ? card on the first visit, and gate cards show the gate's truth table.
- Each layer is a separate pack, chosen with the tabs on the level list, and layers never mix within a level. The tabs run bottom layer first: Electronics, Logic Gates, Memory, Coding. Finishing one opens the list on the next.
- A sound on/off button sits on the title screen, the level list and the puzzle top bar.
- **Look:** crisp vector graphics throughout, with no bitmaps. Spring and squash tweens, particles and confetti.
- **Sound:** all sound effects are synthesised at runtime, so the game ships no audio assets.
- **Mobile-ready controls:** large touch targets, and no interaction needs hover.

## Tests

The tests cover block semantics, and check that every level's reference solution solves it, uses only allowed blocks, and earns 3 stars. They also check that an empty board or a plain wire does not solve any level.

```bash
godot --headless --path . --import
```

```bash
godot --headless --path . --script res://tests/run_tests.gd
```

Screenshots and a smoke test, which drives the real UI through several levels:

```bash
godot --path . --resolution 1280x720 res://tools/Capture.tscn -- out=/tmp/shots
```

Sandbox stress test. It builds thousands of random circuits on every level, using every block and odd settings. It evaluates them all, then plays a few hundred through the real screens: running, stopping, failing until the hint unlocks, and opening the editors. It fails if Godot reports any script error. Run it before every change, because nothing a player builds may crash the game.

```bash
GODOT=/path/to/godot tools/stress.sh 10
```

## Layout

```
scripts/model/    Bead, BlockDefs (block registry), Graph (evaluator), Level  ← pure logic
scripts/ui/       Stage (breadboard + input), BlockNode, Runner (playback), Puzzle,
                  LevelSelect, Title, Art (palette + vector drawing), buttons
scripts/autoload/ Game (levels, progress), Sfx (procedural audio)
levels/logic/     01_hello_wire.json … 10_spreadsheet.json
tests/            headless test suite
tools/            screenshot / smoke-test driver
tools/audit/      whole-toolbar search: does any wrong circuit fit a puzzle's rows?
```

To add a level, write a JSON file (the format is in DESIGN.md §11), add its path to `LevelData.LOGIC_PACK`, `GATE_PACK` or `POWER_PACK`, and run the tests.
