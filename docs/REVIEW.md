# Code review

A full review of the game after the Relay Room, Chips and Number Mill were added. Five reviewers each read one area (the solvers, the board, the puzzle screen and menus, the levels, saves and tools). A second, sceptical reviewer then tried to disprove every finding, with probe scripts where possible. Of 47 findings, 44 were confirmed, 2 were plausible and 1 was refuted. A last reviewer checked the combined fixes.

After the fixes: 2808 tests pass, all 92 capture checks are true, the stress run and the level-generator check pass.

## Fixed

### Circuit solver (Electronics, Relay Room)
- **A circuit that never settles is now caught.** A relay or transistor that cuts its own power (a buzzer) used to give a random wrong-lamp failure. The run now fails with "In step N the circuit keeps switching itself on and off...".
- **False short circuits.** The solver stopped at the first pass that looked like a short, even if the circuit would have settled safely. Buildable in Relay Room 7. It now only stops early when + is wired straight to −.
- **Relays in a row disagreed.** The pull-in current (0.25 A) sat exactly on a value four 6 Ω parts in series produce, so rounding decided which relays pulled. Now compared with a tolerance.
- **A diode or LED with a loose end read "conducting".** It now needs real current.
- Removed an unused result field (`reverse`).

### Board
- Clearing the board or deleting a block while holding a wire end could leave a wire from a block that no longer exists.
- Peeking only worked near the middle of a wide row of bits; the whole row now responds.
- The "point at a bead to see every wire" hint overlapped the beads on wide Number Mill strips; it now hides when there is no room.
- Charge dots from a finished run kept drawing over a peek or a moved block.
- Removed dead drawing code in the tick runner.

### Puzzle screen and menus
- **The Hint toggle did not work on touch screens** (each tap was handled twice).
- **The ? card could be taller than the screen**, hiding "Let's build". Tall cards now scroll, with the button always visible.
- **Android's Back button quit the app.** It now goes puzzle → list → title → quit.
- Esc with a subject intro card open left the screen instead of closing the card.
- Red marks from an earlier failed run could reappear on the board.
- Relay and transistor messages always named switch A, even on two-switch puzzles.
- With a block held, tapping the Back button deleted the block.
- The last puzzle of a pack said "Solve this puzzle to unlock Next" on a button labelled Levels.
- New message for bit puzzles: "The ADD has nothing wired into its Ci socket, so it never gives an answer."
- Removed an unused `disabled` state on buttons and corrected stale comments.

### Levels
- **`require` could be met by a part lying loose on the board.** It now counts only parts wired into the circuit.
- **Five puzzles could be passed by a wrong, shorter circuit** because their sample rows missed a case. Rows were added or changed, each checked by brute force:
  - Memory 9 Load and Hold (3 blocks passed against a target of 7);
  - Memory 10 Spot the Rise (2 against 4);
  - Number Mill 3 Ripple Carry (now 6 rows);
  - Number Mill 7 Same Number? (now 9 rows);
  - Number Mill 8 Add or Subtract (now 10 rows).
- **Relay Room 8 XOR** could be built with two relays although the card says four; it now requires four.
- Memory: an unwired NOT acted as a free constant 1 that cost no blocks. It is now counted.
- Wording corrected: the Memory 8 hint, the Memory 7 brief ("flips every other tick"), the Take Away table caption, the Relay Room intro card, and two briefs that still said "Gate House" and "Power Plant".

### Saves, tests and tools
- **A solved puzzle could show as locked** if the one before it was unsolved (possible after an old save was converted).
- **The frozen version-4 puzzle order was not frozen:** it was built from the live lists, so editing a pack would have changed how old saves convert. It is now a fixed list, pinned by a test.
- **Unknown saved puzzles are kept**, not dropped, so going back to an older build no longer wipes newer progress.
- A save file that fails to load is copied to `progress.cfg.bad` before a new one is written.
- **The test tools overwrote the developer's own save.** They now use their own files.
- **`tools/stress.sh` printed "STRESS OK" even if Godot never ran.** It now checks exit codes and that both stages finished. (It immediately caught a real crash in half-finished work.)
- Save conversion from versions 1 to 4 is now tested headless. New tests check that level files on disk match the pack lists and that each level's pack and number match its place.
- Three test lines that asserted nothing now assert, or are gone. Removed the unused `Game.speed`.

## Left for you to decide

1. **Relays have no memory between steps.** Each step of the switch sequence starts with every relay at rest, so a self-holding relay (the classic relay memory) drops out. This is now written down in `Power.gd` and `docs/DESIGN.md`. Carrying relay state from step to step would allow a "relay latch" puzzle, but would make results depend on row order.
2. **Take Away (Number Mill 6)** can be solved in 4 blocks with a borrow-style circuit; the 3-star target is 6 and the card teaches "flip, add, flip". Either lower the target or leave it as a bonus discovery. Left as is.
3. **Relay Room 8 XOR** now demands four relays. The two-relay answer is cleverer than the taught one; if you would rather reward it, remove `require` and set the stars to 5 and 7.
4. **Add or Subtract** has 10 rows on its INPUT strip. It fits, but the beads are small on a phone. Fewer rows would let a wrong circuit pass.
5. **Saves are written in place.** A crash in the middle of a write could damage the file (it would then be kept as `.bad`). Writing to a temporary file and renaming is safer; not done.
6. **A gate with an unwired input** gives nothing in Logic Gates and the Number Mill, but reads 0 in Memory. The new message explains the first case; making the two packs agree is a design choice.
7. **Old names in the docs:** README and DESIGN still say Gate House and Power Plant in places; the game says Logic Gates and Electronics.
8. The ring around the ? button only ever shows during the first-run tutorial. Kept, with its comment corrected.

## Not fixed

- **Refuted:** a double "closed" signal from the tutorial card. It could not happen as described; a guard was added anyway.
- The chip case in the Memory solver is unused today (no Memory puzzle offers a chip). Kept, so a future one works.
- The runners still share some duplicated code. Merging it was judged not worth the risk.
- Android Back was checked by sending the notification, not on a device.
- The test run ends with a Godot warning about leaked objects at exit. It does not affect the result.


## Since resolved

- Relay Room 8 (XOR): the two-relay answer now earns three stars.
- Take Away (Number Mill 6): three stars now need 4 components.
