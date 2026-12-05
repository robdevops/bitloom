import json, os
ROOT = os.path.join(os.environ.get("LEVELS_OUT") or os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "levels"), "memory")
os.makedirs(ROOT, exist_ok=True)

def blk(id, type, x, y, param=""):
    return {"id": id, "type": type, "param": param, "x": x, "y": y}

def level(n, fname, title, concept, brief, hint, inputs, outputs, rows, step, tools, stars, new, blocks, wires, table=None):
    """step(state, *bits) -> (outputs tuple, new state). Goals come from this, not the solver."""
    state = None
    goal = []
    for r in rows:
        outs, state = step(state, *[int(c) for c in r])
        if not isinstance(outs, tuple):
            outs = (outs,)
        cells = [str(v) for v in outs]
        goal.append(cells if len(outputs) > 1 else cells[0])
    src = [list(r) if len(inputs) > 1 else r[0] for r in rows]
    d = {"id": n, "pack": "memory", "title": title, "concept": concept, "brief": brief, **({"table": table} if table else {}), "hint": hint,
         "inputs": inputs, "outputs": outputs, "source": src, "goal": goal, "tools": tools,
         "stars": [stars, stars + 1], "new_blocks": new, "solution": {"blocks": blocks, "wires": wires}}
    with open(os.path.join(ROOT, fname), "w") as f:
        json.dump(d, f, indent=2, ensure_ascii=False)
        f.write("\n")
    print(fname, goal)

# 1 Stay On: Q = S OR Q
def stay(st, s):
    q = (st or 0) | s
    return q, q
level(1, "01_stay_on.json", "Stay On", "Feedback is memory",
  "Every circuit so far forgot everything the moment its inputs changed. Real computers remember: your score, your messages, this sentence. Memory starts with one trick: feed a gate's output back into its own input. The letters are the names engineers use. S means Set: it's the INPUT socket, the button that switches the memory on. Q is the OUTPUT, the bit the memory is holding, wired into the GOAL socket. Time now runs left to right: each bead in the INPUT strip is one tick, and the GOAL bead under it says what Q must be at that tick. Here S is pressed at tick 2 and tick 5, and Q must turn on at tick 2 and stay on, even when S goes back to 0. In this pack, wires may loop back upwards.",
  "{or} with S on one input. {branch} its output: one copy to the GOAL, the other back up into the {or}'s other input.",
  ["S"], ["Q"], ["0", "1", "0", "0", "1", "0"], stay,
  {"or": 1, "branch": 1}, 2, [],
  [blk("b1", "or", -140, 100), blk("b2", "branch", -140, 260)],
  [["src", 0, "b1", 0], ["b1", 0, "b2", 0], ["b2", 0, "goal", 0], ["b2", 1, "b1", 1]])

# 2 Off Switch: Q = (S OR Q) AND NOT R
def offsw(st, s, r):
    q = ((st or 0) | s) & (1 - r)
    return q, q
level(2, "02_off_switch.json", "Off Switch", "Set and reset",
  "This builds on the previous level. That loop could switch on but never off. A memory you can't clear isn't much use, so this time there are two buttons. Each INPUT bead holds two bits: S (Set) on the left, R (Reset) on the right. When S and R are both 0, memory (Q) stores its current state. In this exercise, S is pressed at tick 2, so Q turns on and stays on. R is pressed at tick 5, so Q goes off and stays off. S at tick 7 turns it on again. Start by rebuilding the previous solution, then find a way for R to break the loop. This is how a light with separate ON and OFF buttons works, and how a game remembers you've pressed START.",
  "Q = (S {or} Q) {and} ({not} R). {branch} the {and}'s output: one copy to the GOAL, one back into the {or}.",
  ["S", "R"], ["Q"], ["00", "10", "00", "00", "01", "00", "10", "00"], offsw,
  {"or": 1, "and": 1, "not": 1, "branch": 1}, 4, [],
  [blk("b1", "or", -220, 80), blk("b2", "not", 60, 80), blk("b3", "and", -80, 220), blk("b4", "branch", -80, 340)],
  [["src", 0, "b1", 0], ["src", 1, "b2", 0], ["b1", 0, "b3", 0], ["b2", 0, "b3", 1],
   ["b3", 0, "b4", 0], ["b4", 0, "goal", 0], ["b4", 1, "b1", 1]],
  table={"heads": ["S", "R", "Q"], "rows": [[0, 0, "keeps"], [1, 0, 1], [0, 1, 0]]})

# 3 SR latch with two NORs (starts with a reset so it powers up known)
level(3, "03_sr_latch.json", "SR Latch", "Two gates holding hands",
  "Same job as before: S (Set) turns Q on, R (Reset) turns it off, Q (the remembered bit) holds otherwise. Engineers build this from just two {nor} gates, each feeding the other. If Q is 1, it holds the other gate at 0, which holds Q at 1: the pair locks itself in place until S or R pushes it over. This is the SR latch, the first memory circuit in early computers. The first tick is a reset, so it starts from a known state.",
  "{nor} with R and the other {nor}'s output gives Q. {branch} Q to the GOAL and into a second {nor} with S. That second {nor}'s output goes back into the first.",
  ["S", "R"], ["Q"], ["01", "00", "10", "00", "00", "01", "00", "10"], offsw,
  {"nor": 2, "and": 1, "branch": 1}, 3, [],
  [blk("b1", "nor", 60, 80), blk("b2", "branch", 60, 220), blk("b3", "nor", -220, 220)],
  [["src", 1, "b1", 0], ["b1", 0, "b2", 0], ["b2", 0, "goal", 0], ["src", 0, "b3", 0],
   ["b2", 1, "b3", 1], ["b3", 0, "b1", 1]])

# 4 Gated latch: Q = (D AND E) OR (Q AND NOT E)
def dlatch(st, d, e):
    q = d if e else (st or 0)
    return q, q
level(4, "04_gated_latch.json", "Gated Latch", "Remember on command",
  "Memory needs a moment to listen and a moment to hold. D is the Data: the bit you want to store. E is Enable: the 'listen now' signal. While E is 1, Q (the remembered bit) copies D. When E drops to 0, Q keeps the last value it saw, however D changes. Every bit of RAM in a computer works like this, billions of times over.",
  "Q = (D {and} E) {or} (Q {and} {not} E). {branch} E for its two uses, and {branch} the {or}'s output to the GOAL and back into the second {and}.",
  ["D", "E"], ["Q"], ["01", "11", "00", "10", "11", "00", "01", "10"], dlatch,
  {"and": 2, "or": 1, "not": 1, "branch": 2}, 6, [],
  [blk("b1", "branch", 100, 40), blk("b2", "and", -200, 160), blk("b3", "not", 100, 160),
   blk("b4", "and", 100, 280), blk("b5", "or", -60, 380), blk("b6", "branch", -60, 480)],
  [["src", 1, "b1", 0], ["src", 0, "b2", 0], ["b1", 0, "b2", 1], ["b1", 1, "b3", 0],
   ["b3", 0, "b4", 0], ["b2", 0, "b5", 0], ["b4", 0, "b5", 1], ["b5", 0, "b6", 0],
   ["b6", 0, "goal", 0], ["b6", 1, "b4", 1]])

# 5 One Tick Late: Q = D last tick
def delay1(st, d):
    q = st or 0
    return q, d
level(5, "05_one_tick_late.json", "One Tick Late", "The flip-flop",
  "Latches change the moment their inputs do, which gets messy when millions of them talk to each other. So computers add a clock: a steady tick, and memory only changes on the tick. The {dff} is that kind of memory. All through a tick its Q output shows what it stored at the end of the last one, then it stores its D (Data) input as the tick ends. Make Q show D one tick late: whatever D was at tick 1, Q shows at tick 2.",
  "One {dff} between INPUT and GOAL.",
  ["D"], ["Q"], ["1", "0", "1", "1", "0", "0", "1", "0"], delay1,
  {"dff": 1, "not": 1}, 1, ["dff"],
  [blk("b1", "dff", -60, 200)],
  [["src", 0, "b1", 0], ["b1", 0, "goal", 0]])

# 6 Two Ticks Late
def delay2(st, d):
    a, b = st or (0, 0)
    return b, (d, a)
level(6, "06_two_ticks_late.json", "Two Ticks Late", "Shift register",
  "Chain memory cells and a bit walks along them, one cell per tick. That's a shift register. Phones use them to send data down a wire one bit at a time, and the bits arrive in order at the other end. D is the Data going in, Q what comes out: make Q show D two ticks late.",
  "Two {dff} in a row.",
  ["D"], ["Q"], ["1", "1", "0", "1", "0", "0", "1", "0"], delay2,
  {"dff": 2, "not": 1}, 2, [],
  [blk("b1", "dff", -60, 120), blk("b2", "dff", -60, 300)],
  [["src", 0, "b1", 0], ["b1", 0, "b2", 0], ["b2", 0, "goal", 0]])

# 7 Toggle: Q shows stored; next = Q XOR T
def toggle(st, t):
    q = st or 0
    return q, q ^ t
level(7, "07_toggle.json", "Toggle", "Flip on command",
  "A toggle flips each time it's told to, like the power button on a remote: press once for on, again for off. T means Toggle: when T is 1, Q (the remembered bit) must flip at the end of that tick. When T is 0, Q stays put. It's also how a clock is divided down: a toggle fed 1 every tick is on for one tick and off for the next, so it ticks at half the speed.",
  "{dff} output to a {branch}: one copy to the GOAL, one into an {xor} with T. The {xor} feeds the {dff}'s D.",
  ["T"], ["Q"], ["1", "0", "1", "1", "0", "1", "1", "0"], toggle,
  {"dff": 1, "xor": 1, "and": 1, "branch": 1}, 3, [],
  [blk("b1", "xor", -60, 80), blk("b2", "dff", -60, 220), blk("b3", "branch", -60, 360)],
  [["src", 0, "b1", 0], ["b1", 0, "b2", 0], ["b2", 0, "b3", 0], ["b3", 0, "goal", 0], ["b3", 1, "b1", 1]])

# 8 Counter with count-enable C: outputs Q1 Q0
def counter(st, c):
    v = st or 0
    return ((v >> 1) & 1, v & 1), (v + c) % 4
level(8, "08_counter.json", "Count to Three", "A binary counter",
  "C means Count: every tick where C is 1 adds one. Q1 and Q0 are the count in binary, Q1 the twos and Q0 the ones: 00, 01, 10, 11 and round again. Q0 is a toggle that flips on every count. Q1 flips when Q0 is about to roll over from 1 to 0, just like carrying in addition. Counters run every timer, every step through a program and every frame of a game.",
  "Q0: a toggle, {dff} with D = Q0 {xor} C. Q1: D = Q1 {xor} (Q0 {and} C). C and Q1 are each needed twice, and Q0 three times, so {branch} them.",
  ["C"], ["Q1", "Q0"], ["1", "1", "0", "1", "1", "1", "0", "1"], counter,
  {"dff": 2, "xor": 2, "and": 1, "branch": 4}, 9, [],
  [blk("b1", "branch", 200, 40), blk("b2", "xor", 200, 160), blk("b3", "dff", 200, 280),
   blk("b4", "branch", 200, 400), blk("b5", "branch", 340, 500), blk("b6", "and", 20, 160),
   blk("b7", "xor", -200, 280), blk("b8", "dff", -200, 400), blk("b9", "branch", -200, 520)],
  [["src", 0, "b1", 0], ["b1", 0, "b2", 0], ["b2", 0, "b3", 0], ["b3", 0, "b4", 0],
   ["b4", 0, "goal", 1], ["b4", 1, "b5", 0], ["b5", 0, "b2", 1], ["b5", 1, "b6", 0],
   ["b1", 1, "b6", 1], ["b6", 0, "b7", 1], ["b7", 0, "b8", 0], ["b8", 0, "b9", 0],
   ["b9", 0, "goal", 0], ["b9", 1, "b7", 0]])

# 9 Load and Hold: Q shows stored; next = L ? D : Q
def reg(st, d, l):
    q = st or 0
    return q, d if l else q
level(9, "09_load_and_hold.json", "Load and Hold", "A register",
  "A register is a memory cell with a load button. D is the Data, L means Load. When L is 1, the register takes in D at the end of the tick. When L is 0, it holds on to what it has. Q is what it's holding. A processor keeps the numbers it's working on in registers, and loads a new one only when an instruction says so.",
  "Feed the {dff}'s D from (D {and} L) {or} (Q {and} {not} L). {branch} L for its two uses, and {branch} Q to the GOAL and back into the second {and}.",
  ["D", "L"], ["Q"], ["11", "00", "10", "01", "00", "10", "11", "00"], reg,
  {"dff": 1, "and": 2, "or": 1, "not": 1, "branch": 2}, 7, [],
  [blk("b1", "branch", 100, 40), blk("b2", "and", -200, 160), blk("b3", "not", 100, 160),
   blk("b4", "and", 100, 280), blk("b5", "or", -60, 360), blk("b6", "dff", -60, 460), blk("b7", "branch", -60, 560)],
  [["src", 1, "b1", 0], ["src", 0, "b2", 0], ["b1", 0, "b2", 1], ["b1", 1, "b3", 0],
   ["b3", 0, "b4", 0], ["b2", 0, "b5", 0], ["b4", 0, "b5", 1], ["b5", 0, "b6", 0],
   ["b6", 0, "b7", 0], ["b7", 0, "goal", 0], ["b7", 1, "b4", 1]])

# 10 Spot the Rise: Q = A AND NOT(A last tick)
def rise(st, a):
    prev = st or 0
    return a & (1 - prev), a
level(10, "10_spot_the_rise.json", "Spot the Rise", "Edge detection",
  "A key held down should type one letter, not a hundred. Circuits solve that by spotting the edge: the one tick where a signal goes from 0 to 1. A is the signal coming in. Make Q give 1 only on the tick when A has just turned on, by comparing A now with A one tick ago, and 0 every other tick.",
  "{branch} A: one copy into a {dff} (that's A one tick ago), then {not} it. {and} the other copy of A with that.",
  ["A"], ["Q"], ["0", "1", "1", "0", "0", "1", "0", "1"], rise,
  {"dff": 1, "not": 1, "and": 1, "or": 1, "branch": 1}, 4, [],
  [blk("b1", "branch", -60, 60), blk("b2", "dff", 120, 180), blk("b3", "not", 120, 300), blk("b4", "and", -60, 420)],
  [["src", 0, "b1", 0], ["b1", 0, "b4", 0], ["b1", 1, "b2", 0], ["b2", 0, "b3", 0],
   ["b3", 0, "b4", 1], ["b4", 0, "goal", 0]])
