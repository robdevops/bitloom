# Bitloom todo

Ideas that are agreed in principle but not built yet. Finished work is in the git log; design notes are in `docs/DESIGN.md`.

## Waves pack (optional side pack after Electronics)

Everything in this pack depends on time: charging curves and waves. The current Electronics engine solves each step's steady state, so the pack needs:

- a time-stepping simulation engine (voltages and currents sampled over time);
- an **oscilloscope** view that plots a wire's voltage as a moving trace.

The story is **wall socket to 5 V**, one new part per level:

1. **AC on the scope:** see mains as a wave; read its peak and frequency.
2. **Transformer:** step the wave down (turns ratio sets the height).
3. **Diode:** cut off the negative half of the wave (half-wave rectifier).
4. **Diode bridge:** flip the negative half up instead (full-wave rectifier).
5. **Capacitor:** smooth the bumps; see ripple shrink as the capacitor grows.
6. **Regulator:** flatten the ripple to a clean 5 V.

Later additions:

- **DAC level**, unlocked after Memory: bits in, a staircase wave out on the same scope. It links the digital packs back to the analog ones.
- Different power supplies and regulators (linear vs switching) as extra levels.
- Capacitor charge and discharge through a resistor (the RC curve) as a warm-up level.

## Realistic NPN transistor

The transistor in the game is a simple switch: voltage on the gate closes it and the gate draws no current (how MOSFETs in real chips behave). A later, harder part could be a realistic NPN:

- three legs: base, collector, emitter;
- a small base current controls a large collector current;
- the player must add a base resistor, or the base shorts the supply;
- needs solver work: a base-emitter diode drop and a current-gain model.

## Smaller items

- **Web export:** add a Web export preset (thread support off) and a build script, so the game can be hosted on GitHub Pages or itch.io. Progress already saves in the browser (IndexedDB).
- **Stronger bulb light:** the lit-bulb wash on nearby parts is subtle. A true rim light needs normal-map art for each part.
- **Code Book pack (Encoding):** how bits stand for numbers, letters and colours, plus parity checks.
- **Machine Room pack:** registers, instructions, a program counter and jumps. The bridge from Memory to Coding.
- **Chips that hold your own circuit:** today a chip behaves like its puzzle's answer. Storing and opening the player's own circuit needs saved circuits.
- **More chips:** an SR latch or flip-flop chip built from the Memory puzzles (needs chips with memory, not a truth table), and relay NOT/AND/OR "you built this" badges on the gate blocks.
- **A constant 1 / 0 block** for the Number Mill, so Take Away can use the usual carry-in method.
