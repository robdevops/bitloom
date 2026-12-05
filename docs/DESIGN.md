# Bitloom: game design document

> **Working title.** "Bitloom" is already used by other businesses, including a kids' coding academy and an indie game studio, so pick a cleared name before any public release. The title lives in `Art.GAME_TITLE` (`scripts/ui/Art.gd`) and `config/name` (`project.godot`).

## 1. Vision

Bitloom is a calm, tactile 2D puzzle game that teaches how computers work. The player snaps chunky visual blocks onto a breadboard and wires them together. Each level is a small machine that turns one row of data into another. Like a box of building bricks, a handful of simple, well-defined pieces combine into surprisingly powerful contraptions. Each piece is easy to understand on its own; the fun is in how they combine.

The factory framing: beads are raw material, blocks are machines, circuits are conveyor belts, and each layer below is a floor of the factory (the Coding floor, the Gates floor, the Power floor).

The game covers three **layers** of computing. Each layer is its own level pack, and **the layers never mix within a level**:

| Layer | Pack | The "beads" are… | The blocks are… |
|---|---|---|---|
| Coding (built) | Logic Lab | coloured / numbered beads, table rows | If, Count If, Join, Zip, Split, Reverse, For x N, Sort, Bin |
| Digital logic (planned) | Gate House | bits: 0 / 1 beads | NOT, AND, OR, XOR, then half-adder, latch, counter |
| Electronics (planned) | Power Plant | pulses of current | battery, switch, bulb, resistor, series / parallel, relay |

## 2. Core loop

1. **Read the puzzle.** The **IN strip** (top) shows the beads as they arrive. The **GOAL strip** (bottom) shows the target row as ghosts at 50 % opacity.
2. **Build.** Drag blocks from the toolbar (left) onto the board. Drag from a socket to a socket to lay a circuit. Tap a block's label to change its question or setting.
3. **Run.** Beads leave the IN strip one by one, travel the circuits, pass through blocks, and drop into goal slots. A right slot pops with a rising chime. A wrong slot buzzes, shakes and gets a red cross. Empty slots blink.
4. **Iterate.** The feedback names the first problem ("Slot 3 got blue but the goal wants red"). The player tweaks the circuit and runs again.
5. **Optimise.** The stars reward using fewer blocks. Each level lists its 3-star block count.

### Rules
* Beads flow **one way**, from IN towards GOAL. A wire that would create a loop is refused when you try to connect it.
* Each socket holds **one wire**. Plugging into a used socket replaces the old wire, and dragging from a used input picks its wire up again.
* **Every bead needs a home.** A bead that reaches an output with no wire **spills**, and a spill fails the run. The player must throw beads away on purpose, with a **Bin**. This teaches that programs must handle every case: there is no silent "else".
* Each level limits which blocks are available and how many of each. Some levels include a red-herring block.

## 3. Execution model

The engine is `scripts/model/Graph.gd`, with no scene dependencies, and it is unit tested headless.

* A circuit is a DAG of blocks. Evaluation visits the blocks in topological order. Each block is a **pure function from input bead streams (ordered lists) to output streams**. This is deliberately the dataflow / functional model behind spreadsheets, Unix pipes and stream processing. It is deterministic, so a puzzle has exactly one answer for a given circuit.
* Evaluation also records a **timeline** for every bead: when it leaves each port, which wire it travels, and how long it waits inside a block. *Streaming* blocks (If, Split, For…) pass each bead through after a short delay. *Collecting* blocks (Sort, Reverse) wait for the whole stream, and the animation shows the beads queueing inside them. Join holds B until A is finished. The UI replays this timeline, so the animation always matches the logic.
* Wire travel time scales with the wire's length, so the motion looks natural on any layout.

## 4. Block reference (coding layer)

| Block | Ports | Behaviour | Concept taught |
|---|---|---|---|
| **If** *(colour = X / even / odd / column k = X)* | in → YES, NO | partitions the stream, keeping order | conditionals, if / else |
| **Count If** *(first N)* | in → YES, NO | the first N go out YES, the rest NO | counters, indices, slicing |
| **Join** | A, B → out | all of A, then all of B | concatenation, sequencing |
| **Zip** | A, B → out | A, B, A, B…, then any leftovers | interleaving, merging |
| **Split** | in → A, B | deals alternately to A and B | round-robin, modulo |
| **Reverse** | in → out | collects all, emits last-in first-out | stacks |
| **For x N** | in → out | emits each bead N times | loops |
| **Sort** *(by number / by column k)* | in → out | stable, ascending | sorting, sort keys, stability |
| **Bin** | in | discards on purpose | explicit error / case handling |

A block's parameter options come from the level's beads. For example, the If block only offers colours that actually appear in the puzzle. A level can override the list with `"options"`.

## 5. Level pack 1: Logic Lab (coding)

| # | Title | Input → Goal | Intended solution | Teaches | 3★ |
|---|---|---|---|---|---|
| 1 | Hello, Wire | R B Y G → same | one wire | circuits carry data | 0 |
| 2 | Only Red | R B R Y R B → R R R | If red?, NO into Bin | filtering, explicit discard | 2 |
| 3 | Reds First | B R B R R B → R R R B B B | If red? into Join(A = yes, B = no) | partition and concatenate | 2 |
| 4 | Traffic Light | G R Y G Y R G → R R Y Y G G G | If red?, If yellow?, two Joins | chained conditions (else-if) | 4 |
| 5 | Backwards | R R O Y G P → reversed | Reverse | stacks, LIFO | 1 |
| 6 | Echo, Echo, Echo | B Y R → BBB YYY RRR | For x 3 (the default is x 2) | loops, reading parameters | 1 |
| 7 | Checkerboard | R R B R B B B R → R B R B R B R B | If red? into Zip (Join is a red herring) | interleaving | 2 |
| 8 | Rotate | Y O P R B G B → R B G B Y O P | Count If first 3, Join(A = no, B = yes) | position, not value | 2 |
| 9 | Countdown | 7 4 2 9 8 1 6 → 8 6 4 2 | If even?, Bin, Sort, Reverse | composing a pipeline | 4 |
| 10 | Spreadsheet | 6 table rows → non-archived rows sorted by column 2 | If col 1 grey? into Bin, Sort by col 2 (Reverse is a red herring) | filtering and sorting tabular data | 3 |

The difficulty rises by **one new idea per level**, with composition levels (4, 9, 10) that reuse earlier ideas.

### Ideas for Logic Lab levels 11–20
* **Dealer**: Split plus Join to separate odd and even positions (Split's first appearance).
* **Pairs**: Zip two sorted lines into ascending order (a "merge" step).
* **Top three**: Sort, then Count If first 3, then Bin the rest (a "LIMIT" query).
* **Deduplicate**: needs a new **Unique** block.
* **Group by**: sort rows by column 1, then sort by column 3. Stable sort means the order is preserved, which teaches multi-key sorting.
* **Histogram**: needs a new **Count** block that emits a number bead.
* **Map**: a **Paint** block that recolours or changes values (a transform, not a filter).
* **Functions**: a **Subcircuit** block that packs a selection into a reusable chip, the step from blocks to functions.
* **Variables**: a **Memory** block that remembers the last bead seen.

## 6. Pack 2: Gate House (digital logic), planned

* Beads become **bits**: dark (0) and glowing (1) beads, and later 4-bead "bytes".
* Blocks: **NOT, AND, OR, XOR**, then **NAND** ("you can build everything from this"), **Half adder**, **Full adder**, **SR latch**, **Clock**.
* Goal rows are **truth tables**. The IN strip feeds every input combination in order, and the GOAL strip expects the output column. For example, building XOR from AND, OR and NOT is a classic level.
* Progression: single gates, then combining gates, then adders (adding two 2-bit numbers), then memory (latch), then a 2-bit counter.
* It reuses Stage, wires, the strips and the animation unchanged. Only the block registry and the bead renderer differ. Gates take two input streams and process bit i of A with bit i of B (lock-step), unlike the coding layer's stream operators.

## 7. Pack 3: Power Plant (electronics), planned

* Beads become **charge pulses** moving around a closed loop. The goal strip shows a row of **bulbs** that must light in the right pattern and brightness.
* Blocks: battery, wire junction, switch (tap to toggle), bulb, resistor (dims), diode (one-way), relay (a switch driven by another circuit, the bridge to logic gates).
* Teaches: closed circuits, series compared with parallel (brightness), short circuits (a fail state with a fizzle effect), switches as inputs, and relays as the physical origin of logic gates.
* Needs a different solver (current flow, not streams). It would be a separate `CircuitSolver` behind the same Stage UI, keeping the "never mix layers" rule.

## 8. Presentation

* **Look:** a dark breadboard with a dot grid snapped to a 24 px pitch, faint red and blue power rails, and flat, rounded, softly shadowed blocks colour-coded by category (flow = violet, combine = teal, transform = orange, sink = pink). Glossy beads. Wires are thick bezier curves, tinted green for YES and red for NO, and they glow while a bead travels on them. Everything is vector-drawn (`_draw()` and StyleBoxFlat), with no bitmaps, so it stays sharp at any DPI.
* **Motion:** blocks squash and spring when placed or snapped, pulse as beads pass through, and shrink away when deleted. Wires burst with sparks on connect. Beads pop into goal slots, wrong slots shake the board, and a win brings confetti and stars that pop in one at a time.
* **Sound:** every effect is synthesised at startup (`scripts/autoload/Sfx.gd`): clicks, snaps, plug and unplug sweeps, a glassy tick when beads leave, landing chimes that rise in pitch along the goal row, an error buzz, a spill fizzle, and a major-arpeggio win. No audio assets are needed. Drop in recorded files later by replacing entries in `_streams`.

## 9. Mobile readiness

* The base viewport is 1280×720, with `canvas_items` stretch and `expand` aspect, so phones and tablets get more board rather than letterboxing.
* Every touch target is at least 60 px in the base viewport. Toolbar tiles are 104 px. Sockets have a 38 px hit radius around a 12 px visual.
* There are no hover-only interactions. Everything works by tap, drag and long-press (long-press deletes; dragging onto the toolbar also deletes). Right-click is a desktop shortcut only.
* The project uses the GL Compatibility renderer for the widest device support. The Android back button and Esc both go back.
* To do: pinch-zoom and pan on the board for small phones, and portrait layout (toolbar along the bottom).

## 10. Accessibility backlog

* Colour-blind support: give each bead colour a distinct glyph (circle, triangle, square…) as an optional overlay.
* A reduced-motion setting, and a text description of each run ("bead 3 went to Bin").
* An undo/redo stack (the board is already a serialisable value, so snapshots are cheap).

## 11. Level file format

```jsonc
{
  "id": 9, "title": "Countdown", "concept": "Composing a pipeline",
  "brief": "...", "hint": "...",
  "source": ["b7", "r4", "g2"],          // colour code + optional number
  "goal":   ["r4", "g2"],                // rows are arrays: ["g", "b5", "y"]
  "tools":  {"if": 1, "sort": 1},        // available blocks and counts
  "options": {"if": ["odd", "even"]},    // optional parameter override
  "stars":  [4, 5],                      // max blocks for 3★ and for 2★
  "new_blocks": ["sort"],                // the ? button glows until the player reads about these
  "solution": {                          // reference answer, checked by tests
    "blocks": [{"id": "b1", "type": "if", "param": "even", "x": -200, "y": 10}],
    "wires":  [["src", 0, "b1", 0], ["b1", 0, "goal", 0]]
  }
}
```
Colour codes: `r` red, `o` orange, `y` yellow, `g` green, `c` cyan, `b` blue, `p` purple, `k` grey, `w` white. Block positions are in board coordinates: x is measured from the board's centre line and y from the top of the board.

In `brief` and `hint` text (and block descriptions and game messages), a block type in braces, such as `{if}` or `{bin}`, is shown as a small chip that looks like that block: its colour, icon and name. Plain words like "if" stay plain text. The tests reject any token that is not a block type.
