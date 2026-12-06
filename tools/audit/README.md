# Whole-toolbar search

`tools/smaller_search.gd` asks "does anything smaller pass?". These ask the wider question that matters now that an output can feed any number of wires: **of every circuit that can be built from a puzzle's toolbar, does any pass the rows shown and still get another input wrong?**

They are separate programs in C, written from the rules rather than from the game's code, so they double as a second opinion on the evaluators. Anything they report is then rebuilt as a test and run through `LevelData.run`.

```
gcc -O2 -o /tmp/comb tools/audit/comb_search.c
gcc -O2 -o /tmp/mem tools/audit/memory_search.c
mkdir -p /tmp/specs
python3 tools/audit/comb_specs.py . /tmp/specs      # Logic Gates and Number Mill
python3 tools/audit/memory_specs.py . /tmp/specs    # Memory
for s in /tmp/specs/*.spec; do PRUNE=1 /tmp/comb $s; done
for s in /tmp/specs/*.mspec; do /tmp/mem $s; done
```

- `comb_search`: every order and wiring of the toolbar's gates and chips, worked out on the full truth table at once. The right answer for each row comes from the reference solution. A "TRICK" passes every shown row and is wrong on another. Extra row numbers on the command line are added to the shown rows (this is how Ripple Carry's hidden sums are checked: `PRUNE=1 /tmp/comb /tmp/specs/mill_03_ripple_carry.spec 151 77 165 107`, where a row number is A × 16 + B). `PRUNE=1` skips wirings that can no longer reach every GOAL column; leave it off for the plain count. `MAXK=n` stops at n parts.
- `memory_search`: every wiring (loops and unwired inputs included) run tick by tick with the same settling order as `SeqSolver`. A circuit that passes the shown ticks is then compared with the reference on 400 random 24-tick sequences. `ALL=1` lists every passing circuit.
