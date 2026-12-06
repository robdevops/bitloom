# Scoring audit

Every level was searched for other routes to the goal, through the game's own solvers (exhaustively wherever the toolbar is small enough), and each finding was rebuilt and re-run by a second, independent check. All 25 findings reproduced.

The question asked of each level: is the three-star answer the general one, and does anything else pass that should not earn the same stars? See the checklist in `docs/DESIGN.md`.

## Electronics (14 levels, 3 with findings)

| Level | Finding | What was found | Status |
|---|---|---|---|
| Changeover | Different answer, same size | Nothing passes with fewer than 4 parts or without the relay. Of the 14 passing circuits the editor accepts, 6 use the NC relay (the reference and re-orderings) and 8 use a normally OPEN relay with a different idea. In the example, L1, the coil and switch A all run from + to one junction; L2 and the relay's contact both run from that junction to -. | Accepted: same size, uses the relay. |
| No Moving Parts | Shortcut the game did not catch | The 2-part answer (switch + LED) is caught: 1 star. But "require" only counts that a transistor is wired in, not that it does anything. Of the 28 three-part circuits that pass and that the editor accepts, only 2 let the switch work the gate (the reference and its mirror with the LED on the plus side). | Fixed: the shortcut rule now checks what each switch does, not only that the part is present. |
| Two Transistors | Shortcut the game did not catch | Circuits with 0 or 1 transistor are caught (6 three-part and 156 four-part circuits, all 1 star). But of the 4,635 five-part circuits that pass and that the editor accepts, all scored 3 stars, only 50 need both transistors, and only 26 of those keep the switches out of the lamp's loop. In 3,729 neither transistor does any work (each can be swapped for a wire or removed) and in 856 only one does. | Fixed: as above. |

No other route found: First Light, Switch On, Dimmer, In a Row, Side by Side, Shortcut, Both Switches, Either Switch, One Way, Either Lamp, Inverter.

## Relay Room (8 levels, 7 with findings)

| Level | Finding | What was found | Status |
|---|---|---|---|
| AND from Relays | Shortcut the game did not catch | Passing circuits by class: 8 with no relay (3 parts), 1,236 with one relay (4 parts), and with two relays 16 strictly general (each switch only on its own coil, coil to minus), 20 where switches are pure signals but one coil is fed through the other relay's contact, and 280,538 where a switch sits in the lamp's loop. The 0- and 1-relay circuits are caught: two switches in a row with the lamp gives shortcut='relay', 1 star. But 'require' only counts relays that are wired in, so the same shortcut with two relays that. | Fixed: as above. |
| OR from Relays | Shortcut the game did not catch | Passing circuits: 2 with no relay (two switches side by side, 3 parts), 244 with one relay, and with two relays 4 strictly general (the reference and re-wirings) against 49,752 with a switch in the lamp's loop. The no-relay circuit is caught (shortcut='relay', 1 star). The same circuit with two idle relay coils across the battery meets require relay=2 with 5 parts and gets 3 stars. | Fixed: as above. |
| NAND from Relays | Shortcut the game did not catch | No circuit passes without a relay. 44 pass with one relay (4 parts): both switches in a row on one NC relay's coil. That is caught (shortcut='relay', 1 star), as expected. | Fixed: as above. |
| NOR from Relays | Shortcut the game did not catch | No circuit passes without a relay. 12 pass with one relay (4 parts): both switches side by side on one NC relay's coil. Caught (shortcut='relay', 1 star). | Fixed: as above. |
| Transistor NOT | Shortcut the game did not catch | The switch can stand in for the transistor: resistor to lamp, and the switch joins the lamp's wire straight to minus (3 parts). That is caught: shortcut='transistor', 1 star. With the transistor present, 2 circuits are strictly general (the reference and its mirror) and 45 are not: the switch still does the pulling down and the transistor is idle. | Fixed: as above. |
| Transistor NAND | Shortcut the game did not catch | Shortcuts that are caught: 6 circuits with no transistor (two switches in a row pull the lamp's wire down, 4 parts, shortcut='transistor', 1 star) and 446 with one transistor (A on the gate, switch B in the pull-down path, 5 parts, 1 star because require is transistor=2). With two transistors, 8 circuits are strictly general (the reference and re-wirings) and 19,083 are not. Those all get 3 stars. | Fixed: as above. |
| XOR from Relays | Three-star answer is not general | The reference (two NC relays, each switch's output feeding its own coil and also passing through the other relay's contact to the lamp) passes, has no shortcut flag (the level has no 'require'), count 5, 3 stars. The 'plain way' from the brief (four relays, switches only on coils) passes with count 7 and gets 2 stars. No general answer can reach 3 stars. | OPEN: owner decision. |

No other route found: NOT from a Relay.

## Logic Gates (10 levels, 1 with findings)

| Level | Finding | What was found | Status |
|---|---|---|---|
| NAND Magic | Different answer, same size | Nothing passes with 2 or fewer. At 3 components there is one other idea (and its A/B mirror): invert only A, use that NOT A twice, and compute nand(notA, nand(B, notA)). It is still an OR built purely from NANDs and still uses the NAND-as-NOT trick once, so it demonstrates the concept and is general. | Accepted: all NANDs, same size, general. |

No other route found: Flip It, Both Keys, Either Way, Three Keys, Not Both, Odd One Out, Build an XOR, Half Adder, Full Adder.

## Arithmetic (10 levels, 2 with findings)

| Level | Finding | What was found | Status |
|---|---|---|---|
| Take Away | Other | The search found exactly one 4-part circuit (the reference), no 5-part one, and seven 6-part ones; all are correct on all 16 inputs, so there is no shortcut and nothing smaller. The issue is which answer gets the top score. The method the brief teaches (flip A, add B, flip the answer) takes 6 parts and scores 2 stars. | OPEN: owner decision. |
| Add or Subtract | Different answer, same size | Nothing with fewer than 4 parts passes, and all 10 passing wirings are correct on all 32 inputs, so the 10 shown rows are enough. Informational only: because the top column's carry out is discarded, the Sub flip on the left column can sit anywhere in that column. The search found 9 variants besides the reference: XOR Sub with A1 instead of B1, XOR it with the carry between the chips, or XOR it onto the Q1 output. | Accepted: same parts, same idea. |

Double It (the opener, added later) has no parts: the answer is four wires, and its target is 0. Of the 256 ways to wire its four INPUT sockets to its four GOAL sockets, only the reference passes the six rows, and it is right for every A (a test builds all 256). A GOAL socket with no wire gets no bit, so Q0 must be wired to the INPUT socket marked 0.

Word Wires (the closing level, added later) has one part, the ADD4 chip, and a target of 1. Its sockets are typed, so few wirings exist: each chip input takes A, B or nothing, S takes A, B, the chip's S or nothing, and Co takes the chip's Co or nothing. A test builds all 72. Two pass the six rows: A and B into the chip, either way round, which are the same answer because adding does not mind the order. 9 + 6 and 12 + 7 rule out A + A and B + B, and nothing passes without the chip. A separate test checks that ADD4 gives what the Ripple Carry reference circuit gives for all 256 sums, so the card's claim that the chip is that circuit is true.

No other route found: Double It, Place Value, Two Columns, Ripple Carry, Add One, Below Zero, Same Number?, Word Wires.

## Memory (10 levels, 3 with findings)

| Level | Finding | What was found | Status |
|---|---|---|---|
| Gated Latch | Other | But the taught circuit only passes when its blocks happen to have been placed in a lucky order. SeqSolver evaluates gates in placement order, and this latch has a real hazard when E drops while Q is 1: if the OR (or the Q branch) is evaluated before the hold-AND has seen NOT E, the 1 is lost. Run through lvl.run, the exact reference wiring passes in only 138 of 720 placement orders and fails in 582. | Fixed: the Memory solver now works gates out in wiring order, so placement order no longer matters. |
| Load and Hold | Different answer, same size | Nothing smaller passes and nothing passes without the flip-flop. One other 5-part family passes: the level 4 gated latch (feedback taken from the OR output, before the flip-flop) with the flip-flop tacked on after it. It behaves like a register on random inputs when it works, and scores 3 stars, but it inherits level 4's placement-order problem: it passes in only 1,134 of 5,040 placement orders. | Accepted: a real register; the solver fix makes it behave consistently. |
| Spot the Rise | Shortcut the game did not catch | Nothing smaller passes. But three other 3-part circuits also pass with 3 stars and are not edge detectors; they pass only because the input never stays on for more than two ticks. The clearest (below) stores Q instead of A in the flip-flop, so Q = A and not (Q last tick): a key held down gives 1,0,1,0,. | Fixed: the pattern now holds A on for three ticks, so pulsing circuits fail. |

No other route found: Stay On, Off Switch, SR Latch, One Tick Late, Two Ticks Late, Toggle, Count to Three.

## Coding (21 levels, 9 with findings)

| Level | Finding | What was found | Status |
|---|---|---|---|
| How Many? | Shortcut the game did not catch | From this level on the toolbox is open (all 17 coding blocks, unlimited) and no coding level has a "require", so every passing circuit gets at least 2 stars. Worst case: the answer is built without touching INPUT. A measure len() with nothing wired in emits a grey 0, and three maps turn it into 4. | Part fixed (no answers from parts that never touch INPUT). Position tricks OPEN. |
| High Score | Shortcut the game did not catch | Two other single blocks pass and get the same 3 stars without max(): - slice [2:3] simply picks the third bead. - if green? YES picks the bead by its colour. Neither finds the highest score; they only work because of where and what colour the 31 is. | OPEN: owner decision. |
| Add It Up | Shortcut the game did not catch | Worst case: the answer is built without touching INPUT. An unwired measure len() emits 0, and four maps turn it into 12. The game counts 0 blocks and awards 3 stars. | Part fixed, as How Many. Coincidence tricks OPEN. |
| Slice | Shortcut the game did not catch | Slice [1:4] is the only 1-block answer, so 3 stars are safe. With 2 blocks the slice block can be skipped and the game gives 2 stars, which it describes as solved the general way: - counter first 1 NO -> counter first 3 YES. This is a real slice built from two counters and is general. | Accepted for now: the two-counter route is a fair general slice. |
| Where Are They? | Shortcut the game did not catch | Among circuits where every block is fed from INPUT, the reference is the only answer of up to 2 blocks and enumerate cannot be avoided in up to 4. The unwired-block hole breaks this. Eleven blocks that are not connected to INPUT can manufacture the grey numbers 1, 2, 5 for free. | Fixed by the INPUT rule. |
| No Repeats | Shortcut the game did not catch | Unique is the only 1-block answer, and no 2-block circuit avoids it, so 3 stars are safe. Seven 3-block circuits avoid unique and get 2 stars, which the game describes as solved the general way. All of them are position tricks that only work for this exact line of beads, for example taking positions 2 to 5 and re-interleaving them. | OPEN: owner decision. |
| Comprehension | Shortcut the game did not catch | Two of the four 2-block answers replace the if with a split: the odd numbers happen to sit on every other position, so dealing the beads A, B, A, B separates them without asking whether they are odd. Both get 3 stars. The lesson is the filter half of a comprehension, and this skips it; it fails on any list where odd and even do not alternate. | OPEN: owner decision. |
| Price List | Shortcut the game did not catch | With every block fed from INPUT, the reference is the only answer of up to 2 blocks. Worst case: the answer is built without touching INPUT. An unwired measure len() emits 0, and three maps turn it into 11. | Part fixed, as How Many. Count tricks OPEN. |
| Class Act | Shortcut the game did not catch | Fourteen 3-block circuits pass, and none of them uses make, get or sort. Being under the 4-block target they all get 3 stars, beating the taught answer on count. They just drop the grey price beads and move the red bead to the end, for example with two ifs and a join. | OPEN: owner decision. |

No other route found: Hello, Wire, Secret Message, Only Red, Reds First, Traffic Light, Backwards, Echo, Echo, Echo, Checkerboard, Rotate, Countdown, Spreadsheet, Level Up.

Total: 72 levels.

## Re-check after the Branch component was removed

Logic Gates, Arithmetic and Memory used to need a Branch component to use a signal twice. An output socket there now feeds any number of wires, so the 16 answers that used a Branch lost those parts and their star targets dropped to match (part counts in the tables above are the new ones). Because a free junction could have opened a shorter answer, each of the 16 was searched again for a passing circuit with fewer parts than its reference, over every wiring of every smaller set of parts from its toolbar:

| Level | Target | Smaller circuits tried | Passing |
|---|---|---|---|
| Build an XOR | 4 | 1,491 | 0 |
| NAND Magic | 3 | 22 | 0 |
| Half Adder | 2 | 7 | 0 |
| Full Adder | 5 | 583,699 | 0 |
| Place Value | 2 | 7 | 0 |
| Add One | 3 | 160 | 0 |
| Below Zero | 5 | 37,942 | 0 |
| Add or Subtract | 4 | 447,806 | 0 |
| Stay On | 1 | 1 | 0 |
| Off Switch | 3 | 1,574 | 0 |
| SR Latch | 2 | 32 | 0 |
| Gated Latch | 4 | 75,239 | 0 |
| Toggle | 2 | 19 | 0 |
| Count to Three | 5 | 2,287,675 | 0 |
| Load and Hold | 5 | 2,414,931 | 0 |
| Spot the Rise | 3 | 313 | 0 |

Gate and chip levels: every wiring was worked out with bit masks (checked against `BlockDefs.gate` and `chip_out` first), and any whose wires carried every GOAL column would then have been run through `LevelData.run`; none did. Memory levels: every wiring, loops and unwired inputs included, was run through `LevelData.run`. As a control the same search at the reference size finds the reference answer on the eleven smaller levels. In a Memory search, a wiring with a part that cannot reach the GOAL is counted but not run: it is the same circuit as one already tried with fewer parts. So no target needed lowering. The search is `tools/smaller_search.gd` (`godot --headless --path . --script res://tools/smaller_search.gd -- res://levels/gates/07_build_xor.json`).

## Whole-toolbar search after fan-out

The re-check above asked only whether anything smaller passes, and only of the 16 puzzles that had a Branch. Fan-out changes more than that: any input or output can now be reused in any puzzle, so wirings that were impossible before can be built from the same parts. A second search therefore built every circuit each toolbar allows, in all 28 puzzles of Logic Gates, Arithmetic and Memory, and asked whether any passes the rows shown while getting some other input wrong (`tools/audit/`). It found four puzzles where one did:

| Level | What passed | Fix |
|---|---|---|
| Two Columns | A1 wired straight to S2, beside the adder. S2 equalled A1 in all 7 rows shown; it is wrong for 1 + 3 and 2 + 0. | Row 1 + 3 = 4 added (8 rows). |
| Ripple Carry | 255 circuits with only 3 of the 4 chips, and over 570,000 wirings of all 4, fitted the 6 sums shown out of 256 (inputs sent straight to the GOAL, or a column fed the wrong bits). | The 6 shown sums stay, as the strip has no room for more. Four hidden sums (9 + 7, 4 + 13, 10 + 5, 6 + 11) are checked as well; a circuit that fails one gets the "It works, but…" card with that sum and a note. With them only the reference wiring passes. |
| Add or Subtract | 11 wirings that work Q1 out from the wrong bits (for example a carry made from B0 and A0 XOR B0). | Row 1 + 1 swapped for 2 + 0 (still 10 rows). |
| Load and Hold | 6 circuits that are not registers: two never look at L, four never look at D. | Tick 3 changed from D=1 L=0 to D=0 L=1 (loading a 0 over a held 1). Still 8 ticks. |

After the fixes the search finds no such circuit in any of the 28. What still passes besides each reference:

- Mirror images and re-orderings of the reference (every puzzle).
- NAND Magic and Add or Subtract: the same-size variants already accepted above.
- Take Away: the 4-part borrow circuit and 5-part mixtures, all right on all 16 inputs. Three stars at 6 was the owner's choice (`docs/DECISIONS.md`), so the OPEN row above is settled.
- Off Switch: Q taken from the OR instead of the AND. It differs only when S and R are both 1, which the card does not define.
- Spot the Rise: NOT before the Flip-Flop instead of after. It differs only if A is already 1 on the very first tick.
- Load and Hold: the gated latch with a Flip-Flop after it, already accepted above.

Limits of this search: the Memory comparison is against 400 random sequences, not a proof; and the gate search assumes every input of every part is wired (a part with an unwired input gives nothing in the game, so it cannot help).

The exact circuits behind the fixed findings are kept as tests in `_test_audit_routes` (`tests/run_tests.gd`).
