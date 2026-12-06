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

## Stage 5: Chips

- **Two chips: HA (Half Adder) and ADD (Full Adder).** Each is one block. A chip is unlocked by solving the puzzle it comes from (Logic Gates 9 and 10); nothing new is saved, the stars are the record. Locked, its toolbar tile is greyed out and tapping it says which puzzle to solve.
- **A chip behaves like its puzzle's truth table** (the INPUT strip against the GOAL strip of the level file), not like the circuit you happened to draw. Its sockets are the puzzle's sockets, in the same order. To add a chip: give its puzzle `chip="name"` in the generator, add the block to `BlockDefs.DEFS` and `BlockDefs.CHIPS`, and add its name to the `"ha", "add"` case in `Graph.gd`.
- **I did not make chips for the relay NOT/AND/OR or the SR latch.** The gates already exist as blocks, so a second "NOT chip" would only add clutter; the latch has memory, which a truth table can't describe. Both are in `todo.md` with "chips that hold your own circuit".
- The win card on the two adder puzzles says the circuit is now a chip.

## Stage 6: Number Mill

- **A new pack, `mill` ("Number Mill"), fourth in the tab row** after Logic Gates. It runs on the Logic Gates engine (beads travel the wires) and offers gates plus the two chips.
- **Eight levels:** Place Value, Two Columns (2-bit adder), Ripple Carry (4-bit adder), Add One, Below Zero (two's complement negate), Take Away, Same Number?, Add or Subtract.
- **Bits are named with the biggest first** (A1 A0), so a row on the strip reads like the number written down.
- **Wide puzzles test a sample of sums, not all of them.** Ripple Carry has 256 possible rows and shows 5; the 2-bit puzzles show 7 or 8 of 16. A wrong circuit that happens to pass the sample is possible but unlikely; the rows were picked to include carries, wrap-round and zero.
- **Take Away subtracts by "flip A, add B, flip the answer"**, because there is no constant 1 block to feed a carry in. The usual method (flip B, carry in 1) is the last puzzle, Add or Subtract, where the Sub input supplies that 1. An alternative would be a "1" block; I left it out to keep the toolbox small.
- **Unwired chip outputs are allowed** (the last carry in Below Zero, Take Away and Add or Subtract is left unwired). The hint says so.
- Number Mill's first puzzle is open from the start, like every pack's. That is why the chip lock matters: a player can reach Two Columns without having built the adders.

## Stage 7: review

The findings and fixes are in `docs/REVIEW.md`. Choices made while fixing:

- **Relay Room 8 now requires four relays**, so the two-relay shortcut no longer passes.
- **`require` counts only wired parts**, so a saved answer that relied on a loose part would now fail.
- **Sample rows were added** to Number Mill 3, 7 and 8 and changed in Memory 9 and 10, to shut out wrong circuits.
- **A relay or transistor that never settles fails the run** with its own message, instead of showing whichever state the solver stopped on.
- **Unknown saved puzzles are kept in the save file** and written back.
- **The test tools use their own save files** (`progress_capture.cfg`, `progress_fuzz.cfg`), next to the real one.
- **Tests that need the autoloads** (the board) run in a second step, `_finish()`, in `tests/run_tests.gd`. A new helper file, `scripts/ui/PuzzleLogic.gd`, holds puzzle-screen logic that tests can reach.

## Relay wording

- **Relays use the real terms.** The setting reads "normally open" (NO) and "normally closed" (NC) on the block, in place of my earlier "power closes" and "power opens". The relay's card and the Inverter brief explain that "normally" means with no power on the coil. The stored values (`relay=NO`, `relay=NC`) did not change.

## Click sounds and switch letters

- **Clicks are a ratcheting dial.** Changing a block's setting plays a "detent": a quiet lead-in tick, a sharp tick and a short knock, rising in pitch with each setting. Coming back round to the first setting plays a heavier end stop (only when there are three or more settings). Buttons and cards use a lighter click from the same family, and a relay changing over during a run has its own duller double knock. All are still synthesised in `scripts/autoload/Sfx.gd`; the numbers for each are constants there (`DETENT`, `DETENT_END`, `CLICK`, `TAP`, `RELAY`). `tools/sfx_export.gd` writes every sound to a WAV file.
- **Switch letters stay unique, like lamp names.** A new switch takes the next free letter, and changing one to a letter already in use swaps the two. No puzzle needs two switches with the same letter.

## Transistor symbol

- **The transistor is drawn as the textbook circle-and-arrow symbol** (strictly the symbol of an NPN bipolar transistor). Its sockets keep the plain names gate, in and out, and it still behaves as a simple switch whose gate takes no current. The realistic NPN, with base current, stays in `todo.md`.

## Wording, stars and the word "block"

- **"Block" is now only used in Coding**, where the pieces really are blocks of code. Everywhere else the counter, messages and win card say "component", and a new part's card is headed NEW GATE, NEW CHIP or NEW COMPONENT to match what it is (`BlockDefs.kind()`, `LevelData.part_word()`). The code itself still calls them blocks.
- **Relay Room 8 (XOR) rewards the two-relay answer.** `require` is gone, three stars need 5 components, and the four-relay answer the card describes earns two. The hint gives both.
- **Take Away (Number Mill 6): three stars now need 4 components** (flip A0, and the half adder's carry becomes the borrow). The "flip, add, flip" method from the card takes 6 and earns two stars.
- **Two Transistors** no longer says a transistor "can be worked by any voltage": the gate needs more than half the battery's voltage.
- The title screen's tagline reads "Wire circuits. Build gates. Sort the beads."

## Diodes before relays, new terms, tick and tock

- **Electronics order:** the diode puzzles (One Way, Either Lamp) now come before the relay puzzles (Inverter, Changeover), so the pack runs switches, diodes, relay, transistor and ends on "a switch worked by electricity". The four files were renamed to match; save version 6 carries stars across (`Game.RENAMED_V6`).
- **Relay Room 6 is now titled "Transistor NOT"** (it was "Pull-Up"). It always was the transistor NOT gate; the title hid that. No new level was needed.
- **Terms introduced:** "continuity" on Electronics 1; "word" on Number Mill 1 (and "byte" on Ripple Carry), used in place of "2-bit number" from then on.
- **The 1 and 0 card** says 1 is high voltage (joined to +) and 0 is low voltage (joined to −, or not joined at all).
- **Tick and tock.** Turning something on, opening it or putting it down is the higher "tick"; turning off, closing, clearing or picking up is the lower "tock". Run and Hint make no sound. The fail sound is a quick two-note "womp-womp".
- **The hint closes itself after 10 seconds** (`Puzzle.HINT_SECS`); a tap closes it sooner.
- **Small screens:** on phones and in windows under 1000 pixels wide a relay's label reads NO or NC (`BlockDefs.is_compact`).

## First gate tables, wire sounds, Clear asks first

- **Electronics 7, 8 and 11** (the first AND, OR and NOT) show a truth table in lamp language: "on" and "off", no 1s and 0s. Each card names the gate in one line. The 1/0 reading starts in Relay Room 1.
- **Relay Room 1 defines 1 and 0 by voltage alone** ("near the battery's 6 V is a 1, near 0 V is a 0"). "Joined to +" was loose: a wire can be joined to + and, through a bulb, to − as well.
- **Wires use tick and tock too:** plugging in is a tick; picking up, unplugging and deleting are tocks. The old pickup, unplug and snap sounds are gone.
- **Clear asks first** ("Clear the board?" with Keep and Clear), because it can't be undone.
- **Writing rule for cards:** when a real-world name or everyday thing fits naturally (byte, continuity, a car's mileage counter rolling over), say it. Never force one in.

## Wire, toolbar and dial sounds

- **Removing a wire** plays a low, solid click (`wire_off`). **Dropping a component on the toolbar** plays the heavy `clunk`.
- **A dial that wraps round** plays one quick click for each position it passes on the way back (0.05 s apart), with no end stop. These runs are built whole at startup (`dial_run_2` to `dial_run_12`) rather than fired click by click: the spacing is then exact whatever the frame rate, and a run takes one audio player instead of one per click.
- **Silent:** closing the ? card, muting, and starting a run.

## What the stars mean

- **1 star: solved**, by any route. This is what a *shortcut* earns: the right output without the part the lesson is about (a level's `require`).
- **2 stars: solved the general way**, using the lesson's part.
- **3 stars: the general way with nothing wasted** (the target count or fewer).
- A shortcut passes the level. Its card congratulates the efficiency and says why it is not general: "this solution will not work in every circumstance". For relay and transistor gates the reason is that a switch can be wired in anywhere, but a real gate's inputs are voltages from other gates, which can only work a coil or a transistor's gate.
- **No spare parts.** The toolbar holds exactly what the reference answer uses, so "use everything" and "do it the taught way" are the same instruction. Two puzzles keep spares because they have two real answers: Relay Room 9 (XOR) and Number Mill 6 (Take Away). Nine decoy parts were removed from Coding, Memory and Number Mill puzzles.
- In peek mode the gold ring marks the step on the INPUT row only, not the GOAL row.
- **A dim bulb glows like a lit one at half the brightness:** the same halo and the same light on nearby parts (`BlockNode.LIGHT_ENERGY`).

## Fixes from the scoring audit (see docs/SCORING_AUDIT.md)

- **A shortcut is judged by what each switch does**, not only by whether the lesson's part is on the board. On relay and transistor puzzles each switch must only work a coil or gate of its own (on either side of the coil). A switch in the lamp's loop, two switches on one coil, or idle relays added for show all score one star.
- **The Memory solver works gates out in wiring order** (back from the GOAL, then each flip-flop's input), not placement order. The Gated Latch answer used to pass in only 138 of its 720 placement orders.
- **Every part that feeds the GOAL is counted**, and a Measure with nothing wired in makes nothing, so no Coding answer can be built from parts that never touch the INPUT.
- **Spot the Rise** now holds A on for three ticks, so circuits that merely pulse no longer pass.
- **A short circuit turns only its own path red** (`short_wires` from the solver: everything with next to no resistance between + and −, dead ends cut off). Before, every wire on the board went red, which hid where the short was.
- **Readings stay up during a short circuit.** Wires on the shorted path read "over 20 A" in red; the rest read as usual, which shows the voltage reaching − with nothing to drop across.
- The tutorial ends with a note: "Knowledge is power. Take your time to understand the concepts. There is no clock, and hints cost nothing".
- **Transistor NOT card shows the sums.** "Pulls up" alone read as a contradiction (resistors drop volts), so the card now works both cases with volts = amps × ohms, reminds the player the lamp is 6 Ω, and explains the name pull-up.
- **Battery ends are badges.** On battery levels a lone + and every − in card, hint and message text is drawn as a round badge (white + on red, white − on black), and the board's two battery sockets are drawn as those badges themselves. A plain − read as a hyphen.
- **The simulator rule** (DESIGN.md, under Vision): accuracy outranks any instruction. A request that contradicts the real physics or logic is discussed until understood or agreed, and only then acted on.
- Tutorial note reworded: "Knowledge is power. Take your time to understand the concepts. There is no clock, and hints cost nothing", placed above the Got it button.
- **A shortcut is no longer a pass.** One star on a "Clever shortcut!" card read as a win and was easy to skip past. Now a circuit that matches the goal without the general solution gets no stars and no fail sound: a card titled "It works, but…" explains why, with one button, "Keep building", and the hint opens at once.
- **Stars are counts again.** With shortcuts out of the star scale: 3 at or under the target, 2 up to `stars[1]`, 1 beyond.
- **Tailored shortcut notes.** A puzzle with a known shortcut carries a `shortcut_note` for the card (rule 3 of the checklist in DESIGN.md).
- **Hidden check lists on Coding levels.** A Coding puzzle has one shown list, so position and coincidence tricks (slice the third bead, pick the green one) cannot be stopped by changing that list. Each affected puzzle now also runs the circuit on two or three hidden lists; failing one is a shortcut, and the card shows that list, what the circuit made and what was wanted.
- **Relay XOR: four relays is the answer.** The two-relay circuit lets a switch carry the lamp's current, so it is a shortcut with its own note. Target 7.
- **Take Away: the taught method earns three stars.** Target 6 (flip A, add B, flip the answer). The reference answer and hint are now that method.
- **Water analogy and the equations.** Electronics 1, 3, 4 and 5 introduce volts as pressure, ohms as a narrow pipe, amps as flow (amps = volts ÷ ohms), volts = amps × ohms, and watts = volts × amps, each with the level's own numbers.
- **Transistor card.** The gate is insulated and only senses voltage; it takes a brief trickle while charging, which is why chips use most power when switching. "Joined to +" became "the voltage on its gate is high".
- Tutorial note: "Knowledge is power. We recommend not just satisfying the win conditions, but taking your time to understand the concepts. There is no clock, and hints cost nothing".
- **Star sounds.** Every pass rings its stars on a low, wooden marimba, one note per star: C4, then E4, then G4. The "It works, but…" card, which is not a pass, plays three notes on a badly played recorder. The old sliding sine sounded like mice.
- **Watts on resistors and relay coils too.** Every part that turns current into light or heat shows volts × amps, to three decimals when the sum is exact (1.125 W), so the player can check it by hand.
- **Pull-up wording.** "Pull up" read as "absorbs" or "bypasses". The Transistor NOT card now leads with the job: the wire needs a connection to + or it sits at 0 V; a plain wire could never be switched off without a short; a resistor gives the 6 V something to drop across. The name comes last. The NAND card says "pulled down to 0 V: the current bypasses the lamp".
- **Sums go under the truth table.** A card can carry a `sums` paragraph below its table, so the idea reads first and the arithmetic second. Transistor NOT uses it.
- **Cards reopen until solved.** A puzzle opens its ? card on every visit until it has stars, not only the first time.
- **Tapped pieces land in open space.** A piece tapped on the toolbar goes to the half of the board (left or right) holding fewer pieces, at the spot furthest from other pieces and that half's edges.
- **No fanfare before the stars.** The win arpeggio is gone; the star notes on the card are the win sound.
- **A shorted path is red in peek too**, not only during a run.
- **Number Mill intro.** Names the Integrated Circuit (IC) chip and the Arithmetic Logic Unit (ALU) in full, and shows the numbers 0 to 7 with their bits. Intro cards now scale down to fit a short screen.
- **Tables rule off each word.** A faint vertical line separates the columns of one word from the next (A1 A0 | B1 B0 | S2 S1 S0).

## Fan-out replaces the Branch component

- **An output socket feeds any number of wires** in Logic Gates, the Number Mill and Memory (`CircuitGraph.fanout`, set from `LevelData.has_fanout`). Every wire carries the same bit, as a wire junction does in a real circuit. That goes for the INPUT strip's sockets too. An input socket still takes exactly one wire.
- **The Branch component is gone from those three packs.** It stood for a plain wire junction, and counting a junction as a part made the star counts say something untrue about the circuit. 16 puzzles lost their Branch parts; each target is now the reference answer's gate and chip count, and the two-star line is one more.
- **Coding is unchanged:** one wire per socket there. The Branch type is still defined in `BlockDefs` but no pack's toolbar offers it.
- **On the board, a used output starts another wire** when dragged or tapped, as in Electronics. A wire comes off by tapping it, or by dragging it off its input end.
- **In a run, a copy of the bead sets off down every wire at the same moment.** The copies make no sound and do not pop in: it is one value on several wires, not new data.
- **Where the idea is taught:** Build an XOR (Logic Gates 7), the first puzzle that uses a signal twice, says "A socket can feed more than one wire: drag a second wire from the same socket". Stay On (Memory 1) repeats it in its hint, and later hints say "run two wires from it".
- **No shorter answers appeared.** All 16 changed puzzles were searched again for a passing circuit with fewer parts than the new target; none exists (table in `docs/SCORING_AUDIT.md`).
- **Every Memory answer is tested in every placement order**, not only the Gated Latch.
- **Binary is introduced properly at the start of the Number Mill (owner's request).** The intro card explains that the columns of a 4-bit word are worth 8, 4, 2 and 1, how to read a word (add the columns that hold a 1) and how to write a number (take each column that fits, from the left), with worked examples in a table headed 8 4 2 1. Keep this explanation and table; the pack's first level must build on it with the same 8 4 2 1 wording and its own examples.
- **A wire that turns back up swings out to one side** (`Art.wire_points`). With no Branch to stand off to the side, a loop from a gate's output to a socket straight above it folded flat and hid behind the gate.
- **`tools/smaller_search.gd`** is the search used above, kept so the check can be run again after a level changes.
- **Fan-out review: rows that pin the answer down.** Free reuse of any signal let wrong wirings fit the rows of four puzzles that never had a Branch or had too few (found by building every circuit each toolbar allows, `tools/audit/`). Two Columns gained the row 1 + 3; Add or Subtract swapped 1 + 1 for 2 + 0; Load and Hold's third tick now loads a 0. Each change is the smallest one after which no wrong circuit passes.
- **Ripple Carry checks four sums out of sight.** Six sums out of 256 cannot pin a 4-bit adder down and the INPUT strip has no room for more, so 9 + 7, 4 + 13, 10 + 5 and 6 + 11 are hidden `checks`. A circuit that fits the six but fails one is a shortcut, not a pass: the card shows the sum it got wrong. Hidden checks were a Coding-only tool until now; the generator takes `checks` and `shortcut_note` for bit puzzles too.
- **The sideways swing of a wire that turns back up is only for the fan-out packs.** Electronics, the Relay Room and Coding draw their wires exactly as before.

## Arithmetic: the Number Mill made easier to follow

- **The pack is now called Arithmetic.** Only the displayed name changed; the pack id, the folder and every file name are still `mill`, so saves keep their stars. Earlier entries in this file say "Number Mill" because that was its name when they were written.
- **Every row on the strips says what it means in ordinary numbers** ("2 + 3" under an INPUT row, "5" under its GOAL row), so the player sees the sum without decoding bits. The words come from a `labels` list that the level generator works out from the same bits the puzzle runs on; the board only prints them.
- **Labels sit under the row**, below the peek ring, with the column letters (A1 A0) above as before. The strips are 14 px taller on a labelled puzzle and the rows do not move. On a narrow screen the type shrinks (11 down to 7) so neighbouring labels never touch.
- **Peek shows the step's sum** beside the step number ("step 4:  1 + 3  →  4") when there is room, and only the step number when there is not (Ripple Carry and Add or Subtract).
- **What each label says:** adding "2 + 3" and "5"; Add One "5 + 1" and "6"; Below Zero the signed number and its negative ("−3" and "3"); Take Away "1 − 2" and "−1"; Same Number? "2 = 1?" and "no"; Place Value the number, and nothing under its Z and T outputs because they are not a number. In Add or Subtract an answer too big for the 2-bit word reads "5 → 1": the real sum, then what the word keeps.
- **A new opener, Double It, comes before Place Value.** Inputs 0 A2 A1 A0, outputs Q3 Q2 Q1 Q0, no gates: moving each bit one column to the left doubles the number, because each column is worth twice the one to its right (8, 4, 2, 1, the intro card's wording). The card compares it with writing a 0 on the end of an ordinary number to multiply by ten.
- **Q0 gets its 0 from a socket, not from being left empty.** In the game a GOAL socket with no wire gets no bit at all, and a real unconnected input floats, so "unwired = 0" would be untrue. The INPUT strip's first socket is marked 0 and gives 0 on every row, so an INPUT row reads as A in the same four columns as Q and every wire slants one column to the left; the card says that in a real circuit it is a wire to the − end of the battery. Leaving Q0 unwired fails, and the message says Q0 "got nothing" (it used to print −1 for a socket with no bit).
- **Double It tests every A from 1 to 7 except 4.** With these six rows no two INPUT columns are alike, so only the one wiring passes out of the 256 possible.
- **All eight earlier puzzles stay**, in the same order and under the same file names, with ids moved up by one. Their puzzles are unchanged; only Place Value's card lost its "Welcome to" sentence, which moved to the opener.
- **The tutorial skips its "Drag components from here" tip on a puzzle with an empty toolbar.** Double It can be the first puzzle a player ever opens, and the tip pointed at a toolbar that says "no components needed!".
- **Double It's card says the label under a row is "the sum in ordinary numbers"**, not "the same": under an INPUT row the label is "5 × 2", not just 5.
- **Arithmetic ends on Word Wires: one thick wire carries a whole 4-bit word.** It is the step from single bits to whole numbers, and the way the rest of a computer is drawn. The card says plainly that a thick wire is four ordinary wires drawn as one (a bus), so nothing is un-taught later.
- **Solving Ripple Carry makes the ADD4 chip**, as the Half Adder and Full Adder make HA and ADD. Its sockets are Ripple Carry's, gathered into words: A and B in, S and Co out. A test runs the Ripple Carry reference circuit against the chip for all 256 sums, so "inside is the circuit you built" is checked, not just said.
- **The sum leaves as a 4-bit word S and a one-bit carry Co, not as a 5-bit word.** A real 4-bit adder has exactly these pins, the words stay one width (4 bits) everywhere, and Co gives the level one thin wire beside its thick ones. That is what makes "a thick wire only fits a thick socket" something the player can run into. The GOAL label gives the whole sum (17), and the card says Co is worth 16.
- **Sockets are typed by width, and a mismatch is refused with a reason.** A wire takes its thickness from the socket it leaves. The board plays the error sound and says "A thick wire carries 4 bits at once, so it only fits a thick socket." The rule lives in `CircuitGraph.can_connect`, beside the loop rule, so taps, drags and the fuzzers all obey it.
- **A word is shown as its number; peek adds its bits.** On the strips and during a run a word is a pale blue square tile with the number. A peeked thick wire reads "9 (1001)", so the four bits stay in view. A thick wire carries the engineer's bus mark: a slash and the number 4.
- **The bit engine is untouched for every other level.** A word is a bead of colour "word" whose value is the number; widths come from the level's `widths` field and the chip's definition, and both are empty everywhere else. Tests check that no other level or component has a word socket.
- **No Split or Join components.** Word Wires does not need them, and the toolbar holds only what the reference uses: the one ADD4 chip, target 1.
- **Word Wires' six sums** have three that carry and three that do not, 0 as an input once, and A different from B in five. All 72 wirings the typed sockets allow were built in a test: only A and B into the chip passes (either way round).
- **The Arithmetic intro card no longer says "the circuit you finish with" is the ALU.** It names Add or Subtract as the small ALU, and says the last puzzle packs an adder into one chip joined by thick wires. ADD4 joins HA and ADD in the card's component list.
- **Word Wires review: the peek tip says "the number on every wire" there.** Everywhere else it still says "the 1 or 0 on every wire"; on Word Wires three of the four wires carry a word, so that wording would be untrue. The level total in `docs/SCORING_AUDIT.md` is 73. A phone-size run (844 by 390) of the card, peek, run and win card was looked at: nothing overlaps.
