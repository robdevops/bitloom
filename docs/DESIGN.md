# Bitloom: game design document

> **Working title.** "Bitloom" is already used by other businesses, including a kids' coding academy and an indie game studio, so pick a cleared name before any public release. The title lives in `Art.GAME_TITLE` (`scripts/ui/Art.gd`) and `config/name` (`project.godot`).

## 1. Vision

Bitloom is a calm, tactile 2D puzzle game that teaches how computers work. The player snaps chunky visual blocks onto a breadboard and wires them together. Each level is a small machine that turns one row of data into another. Like a box of building bricks, a handful of simple, well-defined pieces combine into surprisingly powerful contraptions. Each piece is easy to understand on its own; the fun is in how they combine.

The factory framing: beads are raw material, blocks are machines, circuits are conveyor belts, and each layer below is a floor of the factory (the Coding floor, the Gates floor, the Power floor).

The game covers three **layers** of computing. Each layer is its own level pack, and **the layers never mix within a level**:

| Layer | Pack | The "beads" are… | The blocks are… |
|---|---|---|---|
| Coding (built) | Logic Lab | coloured / numbered beads, table rows, tuples, objects | If, Count If, Join, Zip, Split, Reverse, For x N, Sort, Discard; then Measure, Slice, Enumerate, Unique, Map, Lookup, Make, Get |
| Digital logic (built) | Gate House | bits: 0 / 1 beads | NOT, AND, OR, XOR, NAND, NOR, Branch |
| Electronics (built) | Power Plant | current from a 6 V battery | bulb, resistor, switch, relay |

## 2. Core loop

1. **Read the puzzle.** The **IN strip** (top) shows the beads as they arrive. The **GOAL strip** (bottom) shows the target row as ghosts at 50 % opacity.
2. **Build.** Drag blocks from the toolbar (left) onto the board. Drag from a socket to a socket to lay a circuit. Tap a block's label to change its question or setting.
3. **Run.** Beads leave the IN strip one by one, travel the circuits, pass through blocks, and drop into goal slots. A right slot pops with a rising chime. A wrong slot buzzes, shakes and gets a red cross. Empty slots blink.
4. **Iterate.** The feedback names the first problem ("Slot 3 got blue but the goal wants red"). The player tweaks the circuit and runs again.
5. **Optimise.** The stars reward using fewer blocks. Each level lists its 3-star block count.

### Rules
* Beads flow **one way**, from IN towards GOAL. A wire that would create a loop is refused when you try to connect it.
* Each socket holds **one wire**. Plugging into a used socket replaces the old wire, and dragging from a used input picks its wire up again.
* **Unused data is discarded.** A bead that reaches an output with no wire is quietly thrown away, like a value a real program never uses. Filtering is just leaving an output unconnected.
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
| **Discard** *(picked letters, or NOT: keep only these)* | in → out | throws away picked letters; NOT flips it to keep only them | `[c for c in text if c in keep]` |

An output with **no wire** discards its beads quietly, like a value a program never uses. That's allowed and never fails a level.

A block's parameter options come from the level's beads. For example, the If block only offers colours that actually appear in the puzzle. A level can override the list with `"options"`.

## 5. Level pack 1: Logic Lab (coding)

| # | Title | Input → Goal | Intended solution | Teaches | 3★ |
|---|---|---|---|---|---|
| 1 | Hello, Wire | R B Y G → same | one wire | circuits carry data | 0 |
| 2 | Secret Message | b!cdafrgoiwj komlnlpeqhs → hello word! | Reverse, Discard with NOT keeping h e l o w r d ! and space | text is a list of letters, reversing, keeping vs discarding | 2 |
| 3 | Only Red | R B R Y R B → R R R | If red?, leave NO unconnected | filtering, explicit discard | 1 |
| 4 | Reds First | B R B R R B → R R R B B B | If red? into Join(A = yes, B = no) | partition and concatenate | 2 |
| 5 | Traffic Light | G R Y G Y R G → R R Y Y G G G | If red?, If yellow?, two Joins | chained conditions (else-if) | 4 |
| 6 | Backwards | R R O Y G P → reversed | Reverse | stacks, LIFO | 1 |
| 7 | Echo, Echo, Echo | B Y R → BBB YYY RRR | For x 3 (the default is x 2) | loops, reading parameters | 1 |
| 8 | Checkerboard | R R B R B B B R → R B R B R B R B | If red? into Zip (Join is a red herring) | interleaving | 2 |
| 9 | Rotate | Y O P R B G B → R B G B Y O P | Count If first 3, Join(A = no, B = yes) | position, not value | 2 |
| 10 | Countdown | 7 4 2 9 8 1 6 → 8 6 4 2 | If even? (NO unconnected), Sort, Reverse | composing a pipeline | 3 |
| 11 | Spreadsheet | 6 table rows → non-archived rows sorted by column 2 | If (grey, …)? (YES unconnected), Sort by col 2 (Reverse is a red herring) | filtering and sorting tabular data | 2 |

The difficulty rises by **one new idea per level**, with composition levels (4, 9, 10) that reuse earlier ideas.

### Data levels 12–21 (Python data types)

From puzzle 12 on, **every block type is in the toolbox, with no limit** (`LevelData.OPEN_TOOLBOX_FROM`). The toolbar switches to two columns of smaller tiles when the blocks don't fit in one. Each new block shows its Python name on its setting (`len()`, `[1:4]`, `x + 1`, `prices[x]`, `Fruit()`, `.price`).

| Block | Ports | Behaviour | Python |
|---|---|---|---|
| **Measure** *(len / sum / max / min)* | in → out | reduces the whole list to one bead | `len()`, `sum()`, `max()`, `min()` |
| **Slice** *([a:b:c])* | in → out | keeps a range of positions, counting from 0; tap to set Start and Stop with two steppers | `beads[1:4]` |
| **Enumerate** | in → out | each bead becomes a tuple (position, bead) | `enumerate()`, tuples |
| **Unique** | in → out | first of each kind, repeats dropped | `set()` (order kept) |
| **Map** *(+1, x2, -1, x10, paint)* | in → out | changes every bead the same way | `map()`, comprehensions |
| **Lookup** *(a dictionary)* | in → out | each bead's colour is a key; it comes out carrying the value | `prices[colour]` |
| **Make** *(a class)* | A, B → out | pairs A and B into one object with two fields; unpaired leftovers are dropped, like `zip()` | `Fruit(fruit, price)` |
| **Get** *(a field)* | in → out | reads one field from each object | `fruit.price` |

Blocks that build new data (Measure, Enumerate, Map, Lookup, Make, Get) use up the beads that go in: they slide into the block and fade, and new beads come out.

| # | Title | Input → Goal | Intended solution | Teaches | 3★ |
|---|---|---|---|---|---|
| 12 | How Many? | R B R Y R B R → 4 | If red?, Measure len() | `len()` | 2 |
| 13 | High Score | 12 7 31 18 25 → 31 | Measure max() (Sort + Reverse + Count If also works, for fewer stars) | `max()`, `min()` | 1 |
| 14 | Add It Up | red numbers → their sum | If red?, Measure sum() | `sum()` of a filtered list | 2 |
| 15 | Slice | R O Y G C B P → O Y G | Slice [1:4] | zero-based slicing | 1 |
| 16 | Where Are They? | R B B R Y B → (1,B) (2,B) (5,B) | Enumerate, then If (_, blue)? | `enumerate()`, tuples | 2 |
| 17 | No Repeats | R B R G B Y R G → R B G Y | Unique | `set()` | 1 |
| 18 | Level Up | 1 2 3 4 → 2 3 4 5 | Map x + 1 | `map()` | 1 |
| 19 | Comprehension | 3 4 7 2 5 8 → 6 14 10 | If odd?, Map x * 2 | list comprehensions | 2 |
| 20 | Price List | a basket of fruit → the bill | Lookup prices, Measure sum() | dictionaries | 2 |
| 21 | Class Act | fruit, price, fruit, price… → fruits cheapest first | Split, Make Fruit(), Sort by .price, Get .fruit | classes, objects, fields | 4 |

### Ideas for later levels
* **Group by**: a block with one output per key, like a dictionary of lists.
* **Functions**: a **Subcircuit** block that packs a selection into a reusable chip, the step from blocks to `def`.
* **Variables**: a **Memory** block that remembers the last bead seen.

## 6. Pack 2: Gate House (digital logic)

* Beads are **bits**: dark 0 beads and glowing 1 beads.
* **Truth tables:** the IN strip lists every input combination, one row per step. It has one socket per input column (A, B, Ci…), and the GOAL has one socket per output (Q, or S and C). Several GOAL sockets combine into one result row per step.
* **Blocks:** NOT, AND, OR, XOR, NAND and NOR, plus **Branch**, which copies a signal to two places (a wire that splits). Two-input gates work in lock-step: bit k of A meets bit k of B.

| # | Title | Goal | Solution | Teaches | 3★ |
|---|---|---|---|---|---|
| 1 | Flip It | flip every bit | NOT | the inverter | 1 |
| 2 | Both Keys | A AND B | AND (OR is a red herring) | AND, truth tables | 1 |
| 3 | Either Way | A OR B | OR | OR | 1 |
| 4 | Three Keys | A AND B AND C | two chained ANDs | chaining gates | 2 |
| 5 | Not Both | NAND | AND then NOT | NOT AND | 2 |
| 6 | Odd One Out | A XOR B | XOR | exclusive or | 1 |
| 7 | Build an XOR | A XOR B with no XOR | (A OR B) AND NOT (A AND B), two Branches | building gates from gates | 6 |
| 8 | NAND Magic | OR from NANDs only | NAND(NOT A, NOT B), NOT X = NAND(X, X) | NAND is universal | 5 |
| 9 | Half Adder | S and C of A + B | XOR for S, AND for C | binary addition | 4 |
| 10 | Full Adder | S and Co of A + B + Ci | two XORs, two ANDs, an OR, four Branches | adding with a carry | 9 |

## 7. Pack 3: Power Plant (electronics)

* **Battery:** the IN socket is its + terminal and the GOAL socket its − terminal (6 V). The IN strip lists switch positions, one step per row. The GOAL strip ("BULBS") shows how bright each named bulb (L1, L2) must be at each step: lit, dim or off.
* **Wiring:** a socket can take several wires (a junction), so parallel branches are just two wires from one socket. Wires run from + towards −.
* **Blocks:**
  - Bulb (6 Ω, named L1 or L2).
  - Resistor (3, 6 or 12 Ω).
  - Switch (driven by input A or B).
  - Relay: a coil, plus a contact that either *closes* or *opens* when the coil is powered.
* **Physics:** a real DC solver (`scripts/model/Power.gd`).
  - Each group of joined terminals is a node.
  - Node voltages come from nodal analysis (Kirchhoff's current law, solved by Gaussian elimination), and every current from Ohm's law.
  - A bulb is lit from 3 W (about 0.7 A) and dim from 0.25 W.
  - Relays settle by iterating: a coil current of 0.25 A or more pulls the contact.
  - A bare path from + to −, or more than 20 A, is a **short circuit**. It fails the run with a warning.
* **Live readings:** every wire carries a volts tag and every part an ohms tag, solved live as you build. During a run, charge dots flow faster where more current flows, and bulbs glow.

| # | Title | Goal | Solution | Teaches | 3★ |
|---|---|---|---|---|---|
| 1 | First Light | L1 lit | + → bulb → − | a complete loop | 1 |
| 2 | Switch On | L1 follows A | switch and bulb in series | open and closed loops | 2 |
| 3 | Dimmer | L1 dim | resistor and bulb in series | Ohm's law | 2 |
| 4 | In a Row | L1 and L2 dim | two bulbs in series (3 V each) | series circuits | 2 |
| 5 | Side by Side | L1 and L2 lit | two bulbs in parallel | parallel circuits, junctions | 2 |
| 6 | Shortcut | A off: both dim; A on: L1 lit, L2 off | switch across L2 | bypassing; short-circuit warning | 3 |
| 7 | Both Switches | L1 = A AND B | switches in series | AND from switches | 3 |
| 8 | Either Switch | L1 = A OR B | switches in parallel | OR from switches | 3 |
| 9 | Inverter | L1 = NOT A | switch drives a relay coil; the contact (power opens) feeds the bulb | NOT from a relay | 3 |
| 10 | Changeover | A off: L1; A on: L2 | switch drives L2 and the coil; the contact feeds L1 | relays switching other circuits | 4 |

### Ideas for later
* Gate House: an SR latch and a clock (memory needs feedback, so a loop-friendly evaluator).
* Power Plant: diodes and LEDs, a potentiometer, and building the Gate House gates out of relays.

## 8. Presentation

* **Engine:** Godot 4.7. Press squashes, block bounces, card and toast pop-ins use 4.7's Control offset transforms (`offset_transform_scale` with a centred pivot ratio), so they never disturb container layout or hit boxes. Typed dictionaries (4.4) are used in the model.

* **Look:** a dark breadboard with a dot grid snapped to a 24 px pitch, faint red and blue power rails, and flat, rounded, softly shadowed blocks colour-coded by category (flow = violet, combine = teal, transform = orange, sink = pink, list = mustard, dict = green, class = magenta). Glossy beads. Wires are thick bezier curves, tinted green for YES and red for NO, and they glow while a bead travels on them. Everything is vector-drawn (`_draw()` and StyleBoxFlat), with no bitmaps, so it stays sharp at any DPI.
* **Motion:** blocks squash and spring when placed or snapped, pulse as beads pass through, and shrink away when deleted. Wires burst with sparks on connect. Beads pop into goal slots, wrong slots shake the board, and a win brings confetti and stars that pop in one at a time.
* **Sound:** every effect is synthesised at startup (`scripts/autoload/Sfx.gd`): clicks, snaps, plug and unplug sweeps, a glassy tick when beads leave, correct beads ring up the C-major scale (do re mi fa so la ti do), and past eight beads soft chords (I V I IV I IV V I) back each note, an error buzz, a soft discard puff, and a major-arpeggio win. No audio assets are needed. Drop in recorded files later by replacing entries in `_streams`.

## 9. Mobile readiness

* The base viewport is 1280×720, with `canvas_items` stretch and `expand` aspect, so phones and tablets get more board rather than letterboxing.
* Top-bar buttons are 40 px tall and toolbar tiles 70 px (56 px in the two-column toolbox). Sockets have a 30 px hit radius around a 9 px visual. Tapping anywhere on a block with a setting changes it.
* There are no hover-only interactions. Everything works by tap, drag and long-press (long-press deletes; dragging onto the toolbar also deletes). Right-click is a desktop shortcut only.
* The project uses the GL Compatibility renderer for the widest device support. The Android back button and Esc both go back.
* To do: pinch-zoom and pan on the board for small phones, and portrait layout (toolbar along the bottom).

## 10. Accessibility

* Godot 4.5+ screen-reader support (AccessKit): buttons, toolbar tiles, blocks and level cards carry `accessibility_name`s, and the toast is a polite live region, so hints and feedback are read out.

Backlog:


* Colour-blind support: give each bead colour a distinct glyph (circle, triangle, square…) as an optional overlay.
* A reduced-motion setting, and a text description of each run ("bead 3 was discarded at If NO").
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

In `brief` and `hint` text (and block descriptions and game messages), a block type in braces, such as `{if}` or `{join}`, is shown as a small chip that looks like that block: its colour, icon and name. Plain words like "if" stay plain text. The tests reject any token that is not a block type.
