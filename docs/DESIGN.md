# Bitloom: game design document

> **Working title.** "Bitloom" is already used by other businesses, including a kids' coding academy and an indie game studio, so pick a cleared name before any public release. The title lives in `Art.GAME_TITLE` (`scripts/ui/Art.gd`) and `config/name` (`project.godot`).

## 1. Vision

Bitloom is a calm, tactile 2D puzzle game that teaches how computers work. The player snaps chunky visual blocks onto a breadboard and wires them together. Each level is a small machine that turns one row of data into another. Like a box of building bricks, a handful of simple, well-defined pieces combine into surprisingly powerful contraptions. Each piece is easy to understand on its own; the fun is in how they combine.

The factory framing: beads are raw material, blocks are machines, circuits are conveyor belts, and each layer below is a floor of the factory (the Coding floor, the Gates floor, the Power floor).

The game covers three **layers** of computing. Each layer is its own level pack, and **the layers never mix within a level**:

| Layer | Pack | The "beads" are… | The blocks are… |
|---|---|---|---|
| Coding (built) | Logic Lab | coloured / numbered beads, table rows, tuples, objects | If, Count If, Join, Zip, Split, Reverse, For x N, Sort, Discard; then Measure, Slice, Enumerate, Unique, Map, Lookup, Make, Get |
| Digital logic (built) | Gate House | bits: 0 / 1 beads | NOT, AND, OR, XOR, NAND, NOR |
| Electronics (built) | Power Plant | current from a 6 V battery | bulb, LED, resistor, switch, relay, diode, transistor |

The full layer stack, including the packs still to come, is in §7b.

### The simulator rule: accuracy comes first

Bitloom is a simulator that teaches. Nothing in it may miseducate: not a card, a hint, a message, a sound cue, a reading on a wire or a scoring rule.

- This rule outranks any instruction, including one from the project owner. A request that would make the game say or show something untrue about electricity, logic or code is not carried out as asked.
- When a request contradicts how the real thing works, stop and discuss it. Explain the physics or logic, with numbers where they help, and keep going until the owner understands the point or both sides agree on what is true. Only then change the game.
- Simplifications are allowed when they are true as far as they go (for example, a transistor's gate takes no current). A simplification that a later level would have to un-teach is not.
- If the simulator and a card disagree, one of them is wrong: find which and fix it, never paper over it in the wording.

## 2. Core loop

1. **Read the puzzle.** The **INPUT strip** (top) shows the beads as they arrive. The **GOAL strip** (bottom) shows the target row as ghosts at 50 % opacity.
2. **Build.** Drag blocks from the toolbar (left) onto the board. Drag from a socket to a socket to lay a circuit. Tap a block's label to change its question or setting.
3. **Run.** Beads leave the INPUT strip one by one, travel the circuits, pass through blocks, and drop into goal slots. A right slot pops with a rising chime. A wrong slot buzzes, shakes and gets a red cross. Empty slots blink.
4. **Iterate.** The feedback names the first problem ("Slot 3 got blue but the goal wants red"). The player tweaks the circuit and runs again.
5. **Optimise.** The stars reward using fewer blocks. Each level lists its 3-star block count, which is the smallest known solution. Only blocks on a wired path from INPUT to GOAL count. Blocks left loose on the board, or wired up but leading nowhere, are free, so players can experiment. Every block in the working circuit counts, including any it doesn't strictly need.

### Rules
* Beads flow **one way**, from INPUT towards GOAL. A wire that would create a loop is refused when you try to connect it.
* In Coding each socket holds **one wire**. Plugging into a used socket replaces the old wire, and dragging from a used input picks its wire up again. In Logic Gates, Arithmetic and Memory an **output socket fans out**: it can feed any number of wires, each carrying the same bit, as a wire junction does in a real circuit (`CircuitGraph.fanout`). Dragging or tapping from a used output there starts another wire; an input still takes exactly one, and a wire comes off by tapping it or by dragging it off its input end. There is no Branch component in those packs. (Electronics and the Relay Room join any number of wires at any socket.) A wire can also be laid without dragging: tap one socket (it pulses while it holds the wire end), then tap the socket it should go to. The loose end follows the pointer meanwhile. Tapping the board only cancels: it never also moves a block or cuts a wire. Blocks move the same way: tap a block (anywhere but its setting chip) to pick it up, then tap where it should go. Tapping the setting chip still changes the setting.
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

## 7b. Layer roadmap: from electricity up to code

The game teaches from the lowest layer upwards. Later puzzles combine layers into hard capstones. ✓ marks the packs that exist.

| # | Layer | Pack | Teaches | Status |
|---|---|---|---|---|
| 1 | Electricity | Power Plant ✓ | current, voltage, resistance, series and parallel | built |
| 2 | Switching | Relay Room | gates made from relays, then transistors and diodes | built: 8 levels |
| 3 | Logic | Gate House ✓ | NOT, AND, OR, XOR, NAND, truth tables | built |
| 4 | Arithmetic | Arithmetic ✓ (id `mill`) | binary numbers and what each column is worth, a 4-bit adder made by chaining full adders, subtraction, comparison, a tiny ALU, then word wires: a thick wire (a bus) that carries a whole 4-bit word into a 4-bit adder chip. Each row on the strips is labelled with the sum in ordinary numbers | built: 10 levels |
| 5 | Memory and time | Memory ✓ | feedback, SR latch, flip-flop, register, counter, edge detection | built (§7c) |
| 6 | Encoding | Code Book | bits ↔ numbers, letters (ASCII), colours (RGB), parity | missing (explains Logic Lab's beads) |
| 7 | Machine | Machine Room | registers, instructions, program counter, jumps; loops and ifs as jumps | missing (the bridge from hardware to code) |
| 8 | Coding | Logic Lab ✓ | data, filters, loops, types | built |
| (9) | Networking (optional) | Post Office | packets, addresses, routing, checksums | later |

In the Power Plant and the Relay Room, each step of the switch sequence starts with every relay at rest, so a relay cannot hold itself on from one step to the next (the Memory pack is where values carry over).

### How the layers combine
* **Chips (built: HA, ADD and ADD4):** a solved puzzle can be packed into one block and used in the layer above. For example, the full adder you built becomes an ADD block in Arithmetic, and your relay NOT becomes the NOT in the Gate House. ADD4 is the Ripple Carry circuit as one chip, with its bit sockets gathered into words.
* **Word wires (built: Arithmetic's last level):** a socket is one bit wide or a word wide (4 bits). A wire leaving a word socket is drawn thick, with the engineer's slash and the number of wires it stands for, and carries the word as one number. A thick wire only fits a thick socket; the board refuses a mismatch and says why. Peek shows the number and its bits, "9 (1001)". This is a drawing convention for several real wires, so nothing has to be un-taught. Every other level has bit sockets only and runs exactly as before.
* **Translator blocks** at the boundaries, such as Encode (letter → bits) and Decode (bits → letter), let one puzzle span several layers.
* **Hard capstone puzzles** mix layers. Examples:
  - a 2-bit adder made only from relays;
  - a counter that drives a bulb;
  - a filter whose comparison is a circuit you wired yourself.

Next to build: **Encoding** (Code Book), then the **Machine** layer, which can now use memory.

## 7c. Memory pack

Wires may loop back here, so a gate's output can feed an earlier gate, or its own other input. An output that is needed in two places (the GOAL and the loop back) simply has two wires. Each row of the INPUT strip is one **tick**. In a tick the inputs are set, then every gate is worked out again and again until nothing changes (it "settles"). Values carry over from the tick before, which is what lets a latch hold a bit. The **Flip-Flop** is the clocked memory cell: during a tick it shows what it stored at the end of the last one, then it stores its D input. Everything starts at 0, and an unwired input reads 0. A loop that never settles (a NOT feeding itself) is an oscillator: the run fails and explains why. Each wire shows a live 1 or 0, and each Flip-Flop shows the bit it holds.

| # | Title | Solution idea | Teaches | 3★ |
|---|---|---|---|---|
| 1 | Stay On | Q = S OR Q | feedback is memory | 1 |
| 2 | Off Switch | Q = (S OR Q) AND NOT R | set and reset | 3 |
| 3 | SR Latch | two NORs, cross-coupled | the latch | 2 |
| 4 | Gated Latch | Q = (D AND E) OR (Q AND NOT E) | enable | 4 |
| 5 | One Tick Late | one Flip-Flop | the flip-flop, ticks | 1 |
| 6 | Two Ticks Late | two Flip-Flops in a row | shift registers | 2 |
| 7 | Toggle | Flip-Flop with D = Q XOR T | toggling | 2 |
| 8 | Count to Three | D0 = Q0 XOR C, D1 = Q1 XOR (Q0 AND C) | binary counter | 5 |
| 9 | Load and Hold | (L AND D) OR (NOT L AND Q) into a Flip-Flop | a register | 5 |
| 10 | Spot the Rise | A AND NOT (A last tick) | edge detection | 3 |

## 8. Presentation

* **Intro cards:** each subject (Coding basics, Data, Logic Gates, Electronics) opens with an intro card the first time its first puzzle is played. The card gives context before mechanics, in three parts: what you're doing, what it's used for in the real world, and how the puzzles work. It ends with the key blocks and the subject's place in the layer stack. The text lives in `levels/subjects.json`. Tapping a section heading (with its (i)) on the level list shows the card again, and Reset makes the cards show again.

* **Engine:** Godot 4.7. Press squashes, block bounces, card and toast pop-ins use 4.7's Control offset transforms (`offset_transform_scale` with a centred pivot ratio), so they never disturb container layout or hit boxes. Typed dictionaries (4.4) are used in the model.

* **Look:** a dark breadboard with a dot grid snapped to a 24 px pitch, faint red and blue power rails, and flat, rounded, softly shadowed blocks colour-coded by category (flow = violet, combine = teal, transform = orange, sink = pink, list = mustard, dict = green, class = magenta). Glossy beads. Wires are thick bezier curves, tinted green for YES and red for NO, and they glow while a bead travels on them. Everything is vector-drawn (`_draw()` and StyleBoxFlat), with no bitmaps, so it stays sharp at any DPI.
* **Motion:** blocks squash and spring when placed or snapped, pulse as beads pass through, and shrink away when deleted. Wires burst with sparks on connect. Beads pop into goal slots, wrong slots shake the board, and a win brings confetti and stars that pop in one at a time.
* **Sound:** every effect is synthesised at startup (`scripts/autoload/Sfx.gd`): clicks, snaps, plug and unplug sweeps, a glassy tick when beads leave, correct beads ring up the C-major scale (do re mi fa so la ti do), and past eight beads soft chords (I V I IV I IV V I) back each note, an error buzz, a soft discard puff, and a major-arpeggio win. No audio assets are needed. Drop in recorded files later by replacing entries in `_streams`.

## 9. Mobile readiness

* The base viewport is 1280×720, with `canvas_items` stretch and `expand` aspect, so phones and tablets get more board rather than letterboxing.
* Top-bar buttons are 40 px tall and toolbar tiles 70 px (56 px in the two-column toolbox). Sockets have a 30 px hit radius around a 9 px visual. Tapping anywhere on a block with a setting changes it.
* There are no hover-only interactions. Everything works by tap and drag (dragging onto the toolbar deletes). Peeking at a step's wire values works by hover with a mouse, or by holding a finger on the bead. Right-click is a desktop shortcut only.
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
  "checks": [{"source": [...], "goal": [...]}], // optional, Coding and bit puzzles: hidden lists (or rows) the circuit must also get right
  "shortcut_note": "...",                // optional: tailored words for the shortcut card
  "labels": {"in": ["2 + 3"], "out": ["5"]}, // optional, Arithmetic: what each INPUT row and GOAL row means in ordinary numbers, written by the generator
  "widths": {"in": [4, 4], "out": [0, 4]}, // optional, Word Wires: bits per INPUT and GOAL socket. 0 is a one-bit socket, 4 takes a thick wire; a word cell is written "W9"
  "sums": "...",                         // optional: a worked-sums paragraph shown under the truth table
  "new_blocks": ["sort"],                // the ? button glows until the player reads about these
  "solution": {                          // reference answer, checked by tests
    "blocks": [{"id": "b1", "type": "if", "param": "even", "x": -200, "y": 10}],
    "wires":  [["src", 0, "b1", 0], ["b1", 0, "goal", 0]]
  }
}
```
Colour codes: `r` red, `o` orange, `y` yellow, `g` green, `c` cyan, `b` blue, `p` purple, `k` grey, `w` white. Block positions are in board coordinates: x is measured from the board's centre line and y from the top of the board.

In `brief` and `hint` text (and block descriptions and game messages), a block type in braces, such as `{if}` or `{join}`, is shown as a small chip that looks like that block: its colour, icon and name. Plain words like "if" stay plain text. The tests reject any token that is not a block type.

## Checklist for any change to a level, the rules or the scoring

A circuit that matches the goal without being the general solution is a **shortcut**. A shortcut is not a pass and not a failure: no stars, no fail sound, the hint opens, and a card titled "It works, but…" tells the player "this solution will not work in every circumstance" and why. That has to stay true, so after any change to a level, a solver or the scoring:

1. **The three-star answer is the general one.** In the reference solution each input is used only as a signal: a switch feeds a relay's coil or a transistor's gate, never the lamp's own loop, and no two inputs are joined together. Ask: would this circuit still work if A and B came from other gates instead of switches? For a Coding level, ask: would it still work on a different list?
2. **Every shortcut is a real shortcut.** Anything a level's `require`, the switch rule or a hidden `checks` list turns away must fail that same question. If a smaller answer passes it, it is not a shortcut: lower the star target or change the level instead. A check must never turn away a circuit that is right for every list.
3. **A known shortcut gets a tailored explanation.** When we find a way to match a puzzle's goal that misses its concept, the puzzle gets a `shortcut_note`: one or two plain sentences, shown on the shortcut card, that say what the trick leans on and what the general solution needs. The stock wording is only a fallback. Where a hidden check caught it (Coding levels, and Ripple Carry in Arithmetic) the card also shows the hidden list or row the circuit got wrong, what it made and what was wanted.
4. **No spare parts.** The toolbar holds exactly what the reference answer uses. An exception needs its reason listed in `SPARE` in `tests/run_tests.gd`.
5. **Stars.** Three: the general solution at or under the target count. Two: a few over (`stars[1]`). One: well over. A shortcut earns none.
6. **Search the whole toolbar.** In Logic Gates, Arithmetic and Memory any signal can be used any number of times, so rows that looked enough can be fitted by a wrong wiring. After changing a puzzle's rows, parts or the wiring rules there, run `tools/audit/` (see its README): no circuit may pass the shown rows and be wrong elsewhere. Add a shown row if the strip has room, a hidden `checks` row if not.
7. **Run the tests.** `_test_general_solutions` checks points 1 and 4 for every puzzle, and that each reference answer earns three stars, passes every hidden check and is not marked as a shortcut.
