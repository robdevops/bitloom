import json, itertools, os
ROOT = os.environ.get("LEVELS_OUT") or os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "levels")

def table(n):
    return [list(bits) for bits in itertools.product("01", repeat=n)]

def blk(id, type, param, x, y):
    return {"id": id, "type": type, "param": param, "x": x, "y": y}

def write(pack, fname, d):
    os.makedirs(os.path.join(ROOT, pack), exist_ok=True)
    if d["stars"][0] == d["stars"][1]:
        d["stars"] = [d["stars"][0], d["stars"][0] + 1]  # one extra block still earns 2 stars
    with open(os.path.join(ROOT, pack, fname), "w") as f:
        json.dump(d, f, indent=2, ensure_ascii=False)
        f.write("\n")

def check_row(r, fn, n_in, n_out):
    """One hidden check: a single row the puzzle does not show, with its right answer."""
    out = fn(*[int(c) for c in r])
    out = out if isinstance(out, tuple) else (out,)
    cells = [str(v) for v in out]
    return {"source": [r if n_in > 1 else r[0]], "goal": [cells if n_out > 1 else cells[0]]}

def gate_level(n, fname, title, concept, brief, hint, inputs, outputs, rows, fn, tools, stars, new, blocks, wires, table=None, chip=None, pack="gates", checks=None, shortcut_note=None, labels=None):
    src = [r if len(inputs) > 1 else r[0] for r in rows]
    goal = []
    for r in rows:
        bits = [int(c) for c in r]
        out = fn(*bits)
        if not isinstance(out, tuple):
            out = (out,)
        cells = [str(v) for v in out]
        goal.append(cells if len(outputs) > 1 else cells[0])
    write(pack, fname, {
        "id": n, "pack": pack, "title": title, "concept": concept, "brief": brief, **({"table": table} if table else {}), "hint": hint,
        "inputs": inputs, "outputs": outputs, "source": src, "goal": goal, "tools": tools,
        "stars": stars, "new_blocks": new, **({"chip": chip} if chip else {}),
        **({"labels": labels} if labels else {}),
        **({"checks": [check_row(r, fn, len(inputs), len(outputs)) for r in checks], "shortcut_note": shortcut_note} if checks else {}),
        "solution": {"blocks": blocks, "wires": wires}})

T2 = table(2)
T3 = table(3)

gate_level(1, "01_flip_it.json", "Flip It", "NOT: the inverter",
  "Welcome to Logic Gates. Here every bead is a bit: 1 means on and 0 means off. Everything a computer does is built from bits and tiny switches called gates. {not} flips a bit, so 0 becomes 1 and 1 becomes 0. Flip every bit on its way to the GOAL.",
  "One {not}, from A to the GOAL.",
  ["A"], ["Q"], [["0"], ["1"], ["1"], ["0"], ["1"]], lambda a: 1 - a,
  {"not": 1}, [1, 1], ["not"],
  [blk("b1", "not", "", -58, 150)],
  [["src", 0, "b1", 0], ["b1", 0, "goal", 0]])

gate_level(2, "02_both_keys.json", "Both Keys", "AND and truth tables",
  "A vault opens only when both keys are turned. That's {and}: it gives 1 only when A and B are both 1. The INPUT strip lists every combination of A and B, one row each. A list of every input and the answer for each is called a truth table.",
  "One {and}: A into its A, B into its B, and its output to the GOAL.",
  ["A", "B"], ["Q"], T2, lambda a, b: a & b,
  {"and": 1}, [1, 1], ["and"],
  [blk("b1", "and", "", -58, 150)],
  [["src", 0, "b1", 0], ["src", 1, "b1", 1], ["b1", 0, "goal", 0]])

gate_level(3, "03_either_way.json", "Either Way", "OR",
  "A doorbell with a button at the front and one at the back rings if either is pressed, or both. That's {or}: it gives 0 only when A and B are both 0. Check the truth table on the GOAL strip.",
  "One {or}, with A and B as its inputs.",
  ["A", "B"], ["Q"], T2, lambda a, b: a | b,
  {"or": 1}, [1, 1], ["or"],
  [blk("b1", "or", "", -58, 150)],
  [["src", 0, "b1", 0], ["src", 1, "b1", 1], ["b1", 0, "goal", 0]])

gate_level(4, "04_three_keys.json", "Three Keys", "Chaining gates",
  "Now the vault has three keys. A gate only takes two inputs, but you can chain them: (A AND B) AND C. Eight rows this time, because three bits can be set eight ways.",
  "One {and} for A and B, then a second {and} for its answer and C.",
  ["A", "B", "C"], ["Q"], T3, lambda a, b, c: a & b & c,
  {"and": 2}, [2, 2], [],
  [blk("b1", "and", "", -120, 110), blk("b2", "and", "", -20, 250)],
  [["src", 0, "b1", 0], ["src", 1, "b1", 1], ["b1", 0, "b2", 0], ["src", 2, "b2", 1], ["b2", 0, "goal", 0]])

gate_level(5, "05_not_both.json", "Not Both", "NAND = NOT AND",
  "Flip the answer of an AND and you get NAND: 0 only when both inputs are 1. Build it from an {and} followed by a {not}.",
  "{and} with A and B, then its output through a {not}.",
  ["A", "B"], ["Q"], T2, lambda a, b: 1 - (a & b),
  {"and": 1, "not": 1}, [2, 2], [],
  [blk("b1", "and", "", -58, 100), blk("b2", "not", "", -58, 250)],
  [["src", 0, "b1", 0], ["src", 1, "b1", 1], ["b1", 0, "b2", 0], ["b2", 0, "goal", 0]])

gate_level(6, "06_odd_one_out.json", "Odd One Out", "XOR: exclusive or",
  "{xor} gives 1 when its inputs are different, and 0 when they're the same. It's like a light on a staircase with a switch at the top and the bottom: flipping either one changes the light.",
  "One {xor}.",
  ["A", "B"], ["Q"], T2, lambda a, b: a ^ b,
  {"xor": 1}, [1, 1], ["xor"],
  [blk("b1", "xor", "", -58, 150)],
  [["src", 0, "b1", 0], ["src", 1, "b1", 1], ["b1", 0, "goal", 0]])

gate_level(7, "07_build_xor.json", "Build an XOR", "Gates from other gates",
  "No {xor} this time: build one. XOR means 'A or B, but not both': (A OR B) AND NOT (A AND B). Each input is needed twice. A socket can feed more than one wire: drag a second wire from the same socket.",
  "A and B each go into an {or}, and also into an {and}. Put a {not} after that AND. A final {and} joins the OR and the NOT.",
  ["A", "B"], ["Q"], T2, lambda a, b: a ^ b,
  {"and": 2, "or": 1, "not": 1}, [4, 5], [],
  [blk("b1", "or", "", -200, 150), blk("b2", "and", "", 80, 130),
   blk("b3", "not", "", 80, 250), blk("b4", "and", "", -60, 360)],
  [["src", 0, "b1", 0], ["src", 1, "b1", 1], ["src", 0, "b2", 0], ["src", 1, "b2", 1],
   ["b2", 0, "b3", 0], ["b1", 0, "b4", 0], ["b3", 0, "b4", 1], ["b4", 0, "goal", 0]])

gate_level(8, "08_nand_magic.json", "NAND Magic", "One gate to build them all",
  "{nand} is special: any other gate can be built from NANDs alone, and real chips are full of them. Feed the same bit into both inputs and NAND acts as a NOT. Then NAND(NOT A, NOT B) is the same as A OR B. Make an OR from NANDs.",
  "Run two wires from A, one into each input of a {nand} (that's NOT A). Do the same for B with a second {nand}. A third {nand} joins them.",
  ["A", "B"], ["Q"], T2, lambda a, b: a | b,
  {"nand": 3}, [3, 4], ["nand"],
  [blk("b1", "nand", "", -200, 130), blk("b2", "nand", "", 80, 130),
   blk("b3", "nand", "", -60, 300)],
  [["src", 0, "b1", 0], ["src", 0, "b1", 1], ["src", 1, "b2", 0], ["src", 1, "b2", 1],
   ["b1", 0, "b3", 0], ["b2", 0, "b3", 1], ["b3", 0, "goal", 0]])

gate_level(9, "09_half_adder.json", "Half Adder", "Adding two bits",
  "Computers add with gates. In binary, 1 + 1 = 10 (that's binary for two, not ten): the sum (S) digit is 0 and a 1 carries (C) to the next column. S is 1 when exactly one input is 1 (an {xor}), and C is 1 when both are (an {and}). The GOAL has two sockets, C and S, in the order you'd write the answer.",
  "A and B each go two ways: into an {xor} for S, and into an {and} for C.",
  ["A", "B"], ["C", "S"], T2, lambda a, b: (a & b, a ^ b),
  {"xor": 1, "and": 1}, [2, 3], [],
  [blk("b1", "xor", "", 80, 180), blk("b2", "and", "", -200, 180)],
  [["src", 0, "b1", 0], ["src", 1, "b1", 1], ["src", 0, "b2", 0], ["src", 1, "b2", 1],
   ["b1", 0, "goal", 1], ["b2", 0, "goal", 0]],
  table={"heads": ["A", "B", "C", "S", "A+B"], "outs": [2, 3], "rows": [[0, 0, 0, 0, "0"], [0, 1, 0, 1, "1"], [1, 0, 0, 1, "1"], [1, 1, 1, 0, "2"]], "caption": "Read C then S as one binary number: the answer to A + B. 1 + 1 gives C=1, S=0, which is 10, binary for 2."}, chip="ha")

gate_level(10, "10_full_adder.json", "Full Adder", "Adding with a carry",
  "To add longer numbers, each column adds three bits: A, B and the carry from the column before (Ci, \"carry in\"). The sum S is A XOR B XOR Ci. The carry out (Co, passed on to the next column) is 1 when at least two of them are 1: (A AND B) OR (Ci AND (A XOR B)). Chain these and you can add numbers of any size: this is the heart of a computer's arithmetic.",
  "{xor} A and B, then {xor} that with Ci for S. For Co, {or} together (A {and} B) and (Ci {and} the first XOR). A, B, Ci and the first XOR are each needed twice, so run two wires from each of them.",
  ["A", "B", "Ci"], ["Co", "S"], T3, lambda a, b, c: ((a & b) | (c & (a ^ b)), a ^ b ^ c),
  {"xor": 2, "and": 2, "or": 1}, [5, 6], [],
  [blk("b1", "xor", "", 60, 100), blk("b2", "xor", "", 200, 300),
   blk("b3", "and", "", -280, 130), blk("b4", "and", "", -80, 230), blk("b5", "or", "", -200, 360)],
  [["src", 0, "b1", 0], ["src", 1, "b1", 1], ["b1", 0, "b2", 0], ["src", 2, "b2", 1], ["b2", 0, "goal", 1],
   ["src", 0, "b3", 0], ["src", 1, "b3", 1], ["b1", 0, "b4", 0], ["src", 2, "b4", 1],
   ["b3", 0, "b5", 0], ["b4", 0, "b5", 1], ["b5", 0, "goal", 0]],
  table={"heads": ["A", "B", "Ci", "Co", "S", "total"], "outs": [3, 4], "rows": [[0, 0, 0, 0, 0, "0"], [0, 0, 1, 0, 1, "1"], [0, 1, 0, 0, 1, "1"], [0, 1, 1, 1, 0, "2"], [1, 0, 0, 0, 1, "1"], [1, 0, 1, 1, 0, "2"], [1, 1, 0, 1, 0, "2"], [1, 1, 1, 1, 1, "3"]], "caption": "This is one column of a longer sum. Ci is the carry coming in from the column to its right; Co carries out to the column on its left. Co S is that column's total in binary (3 = 11)."}, chip="add")

# ------------------------------------------------------------ power
def lamp_table(heads, fn, n):
    """A truth table in lamp language: on and off, for the first gate ideas."""
    word = lambda v: "on" if v else "off"
    return {"heads": heads, "rows": [[word(x) for x in b] + [word(fn(*b))] for b in itertools.product([0, 1], repeat=n)]}

def power_level(n, fname, title, concept, brief, hint, inputs, outputs, moments, goal, tools, stars, new, blocks, wires, options=None,
                pack="power", require=None, table=None, note=None, sums=None):
    opts = {}
    if "bulb" in tools:
        opts["bulb"] = outputs
    if "led" in tools:
        opts["led"] = outputs
    if "switch" in tools:
        opts["switch"] = ["sw=" + i for i in inputs]
    if options:
        opts.update(options)
    write(pack, fname, {
        "id": n, "pack": pack, "title": title, "concept": concept, "brief": brief, **({"table": table} if table else {}),
        **({"sums": sums} if sums else {}), "hint": hint,
        "battery": 6, "inputs": inputs, "outputs": outputs, "source": moments, "goal": goal,
        "tools": tools, "options": opts, **({"require": require} if require else {}),
        **({"shortcut_note": note} if note else {}), "stars": stars, "new_blocks": new,
        "solution": {"blocks": blocks, "wires": wires}})

power_level(1, "01_first_light.json", "First Light", "A complete loop",
  "Welcome to Electronics. The INPUT socket is the battery's + side and the GOAL socket is its − side. Current only flows around a complete loop (engineers say the circuit has continuity): out of +, through the parts, and back into −. Make a loop through the {bulb} to light it. Think of water in pipes. The tags on the wires show volts: the pressure the battery pushes with. The tag on each part shows its resistance in ohms (Ω): how narrow a pipe it is.",
  "+ into the {bulb}, and the bulb out to −.",
  [], ["L1"], ["1"], ["L"], {"bulb": 1}, [1, 1], ["bulb"],
  [blk("b1", "bulb", "L1", -58, 180)],
  [["src", 0, "b1", 0], ["b1", 0, "goal", 0]])

power_level(2, "02_switch_on.json", "Switch On", "Opening and closing a loop",
  "A {switch} opens and closes the loop. When it's open there's a gap, so no current can flow anywhere in that loop. The SWITCH SEQUENCE strip shows when switch A is closed (on) and open (off). Make the bulb follow the switch.",
  "+ to the {switch}, the switch to the {bulb}, the bulb to −. All in one loop.",
  ["A"], ["L1"], ["0", "1", "0", "1"], ["X", "L", "X", "L"], {"bulb": 1, "switch": 1}, [2, 2], ["switch"],
  [blk("b1", "switch", "sw=A", -58, 110), blk("b2", "bulb", "L1", -58, 260)],
  [["src", 0, "b1", 0], ["b1", 0, "b2", 0], ["b2", 0, "goal", 0]])

power_level(3, "03_dimmer.json", "Dimmer", "Ohm's law: amps = volts ÷ ohms",
  "Current, measured in amps, is how much flows: the litres a second in the pipe. Ohm's law gives it: amps = volts ÷ ohms. The bulb alone is 6 Ω, so the battery's 6 volts push 6 ÷ 6 = 1 amp (1000 mA) through it: fully lit. Add a 6 Ω {resistor} to the same loop and the pipe is narrower: 12 Ω in all, so only 6 ÷ 12 = 0.5 A flows and the bulb just glows. Make the bulb dim.",
  "+ to the {resistor}, the resistor to the {bulb}, the bulb to −.",
  [], ["L1"], ["1"], ["D"], {"bulb": 1, "resistor": 1}, [2, 2], ["resistor"],
  [blk("b1", "resistor", "r=6", -58, 110), blk("b2", "bulb", "L1", -58, 260)],
  [["src", 0, "b1", 0], ["b1", 0, "b2", 0], ["b2", 0, "goal", 0]])

power_level(4, "04_in_a_row.json", "In a Row", "Series circuits",
  "Two bulbs one after the other are in series. The same current goes through both, and they share the battery's 6 volts: 3 volts each. Ohm's law turned round gives the volts across a part: volts = amps × ohms. Here 0.5 A × 6 Ω = 3 V for each bulb. Watch the volts drop along the wires. Both bulbs glow dimly. Tap a bulb to name it L1 or L2.",
  "+ to {bulb} L1, L1 to {bulb} L2, L2 to −.",
  [], ["L1", "L2"], ["1"], [["D", "D"]], {"bulb": 2}, [2, 2], [],
  [blk("b1", "bulb", "L1", -58, 110), blk("b2", "bulb", "L2", -58, 260)],
  [["src", 0, "b1", 0], ["b1", 0, "b2", 0], ["b2", 0, "goal", 0]])

power_level(5, "05_side_by_side.json", "Side by Side", "Parallel circuits",
  "Give each bulb its own path from + to − and they are in parallel. Each gets the full 6 volts, so both shine brightly. The battery works twice as hard: the top strip shows it giving 2 A instead of 1 A. Power, measured in watts, is how fast energy is used: pressure × flow, or watts = volts × amps. Each bulb takes 6 V × 1 A = 6 W, and the battery gives 6 V × 2 A = 12 W. A phone charger marked 5 V, 2 A is a 10 W charger. In circuits a socket can take several wires: drag a second wire from the same socket to branch.",
  "Two wires from +, one to each {bulb}. Both bulbs to −.",
  [], ["L1", "L2"], ["1"], [["L", "L"]], {"bulb": 2}, [2, 2], [],
  [blk("b1", "bulb", "L1", -160, 180), blk("b2", "bulb", "L2", 60, 180)],
  [["src", 0, "b1", 0], ["src", 0, "b2", 0], ["b1", 0, "goal", 0], ["b2", 0, "goal", 0]])

power_level(6, "06_shortcut.json", "Shortcut", "Current takes the easy path",
  "Current takes the easiest path. Put two bulbs in series, then add a {switch} across L2: from where L2 starts to where it ends. Closed, the switch is a shortcut around L2, so L2 goes dark and L1 gets the whole 6 volts. But never put a switch straight across the battery: that's a short circuit, and real batteries get dangerously hot.",
  "+ to {bulb} L1, L1 to {bulb} L2, L2 to −. Then a {switch} from L1's output to −.",
  ["A"], ["L1", "L2"], ["0", "1"], [["D", "D"], ["L", "X"]], {"bulb": 2, "switch": 1}, [3, 3], [],
  [blk("b1", "bulb", "L1", -58, 90), blk("b2", "bulb", "L2", -160, 260), blk("b3", "switch", "sw=A", 60, 260)],
  [["src", 0, "b1", 0], ["b1", 0, "b2", 0], ["b2", 0, "goal", 0], ["b1", 0, "b3", 0], ["b3", 0, "goal", 0]])

power_level(7, "07_both_switches.json", "Both Switches", "Switches in series make AND",
  "Two switches in series: current has to get through A and then B, so the bulb lights only when both are on. The table lists every case. Engineers call this an AND gate, and early computers were built from switches wired exactly like this.",
  "+ to {switch} A, A to {switch} B, B to the {bulb}, the bulb to −.",
  ["A", "B"], ["L1"], T2, ["X", "X", "X", "L"], {"bulb": 1, "switch": 2}, [3, 3], [],
  [blk("b1", "switch", "sw=A", -58, 60), blk("b2", "switch", "sw=B", -58, 180), blk("b3", "bulb", "L1", -58, 300)],
  [["src", 0, "b1", 0], ["b1", 0, "b2", 0], ["b2", 0, "b3", 0], ["b3", 0, "goal", 0]],
  {"switch": ["sw=A", "sw=B"]}, table=lamp_table(["A", "B", "lamp"], lambda a, b: a & b, 2))

power_level(8, "08_either_switch.json", "Either Switch", "Switches in parallel make OR",
  "Two switches side by side, in parallel: current can get through A or through B, so the bulb lights when either is on. The table lists every case. Engineers call this an OR gate.",
  "A wire from + to each {switch}. Both switches to the {bulb}, the bulb to −.",
  ["A", "B"], ["L1"], T2, ["X", "L", "L", "L"], {"bulb": 1, "switch": 2}, [3, 3], [],
  [blk("b1", "switch", "sw=A", -160, 100), blk("b2", "switch", "sw=B", 60, 100), blk("b3", "bulb", "L1", -58, 280)],
  [["src", 0, "b1", 0], ["src", 0, "b2", 0], ["b1", 0, "b3", 0], ["b2", 0, "b3", 0], ["b3", 0, "goal", 0]],
  {"switch": ["sw=A", "sw=B"]}, table=lamp_table(["A", "B", "lamp"], lambda a, b: a | b, 2))

power_level(9, "09_one_way.json", "One Way", "Diodes",
  "Switch A must light only L1. Switch B must light both L1 and L2. If you simply join the two lines with a wire, A's current sneaks back along it and lights L2 as well. A {diode} fixes that: it is a one-way street. Current passes from its top socket to its bottom socket, and nothing gets back the other way.",
  "+ to {switch} A, A to {bulb} L1, L1 to −. + to {switch} B, B to {bulb} L2, L2 to −. Then B's line through the {diode} into L1: current can cross from B to L1, but not from A to L2.",
  ["A", "B"], ["L1", "L2"], T2, [["X", "X"], ["L", "L"], ["L", "X"], ["L", "L"]],
  {"bulb": 2, "switch": 2, "diode": 1}, [5, 5], ["diode"],
  [blk("b1", "switch", "sw=A", -260, 70), blk("b2", "switch", "sw=B", 80, 70), blk("b3", "diode", "", -90, 190),
   blk("b4", "bulb", "L1", -260, 320), blk("b5", "bulb", "L2", 80, 320)],
  [["src", 0, "b1", 0], ["src", 0, "b2", 0], ["b1", 0, "b4", 0], ["b2", 0, "b5", 0], ["b2", 0, "b3", 0], ["b3", 0, "b4", 0],
   ["b4", 0, "goal", 0], ["b5", 0, "goal", 0]],
  {"switch": ["sw=A", "sw=B"]})

power_level(10, "10_either_lamp.json", "Either Lamp", "LEDs and diode logic",
  "An {led} (light-emitting diode) is a lamp and a diode in one: it lights when current flows down through it, and blocks current the other way. LEDs are the little lights on every gadget. Here A lights L1, B lights L2, and L3 must light when either switch is on. Feed L3 from both lines through a {diode} each, so the two lines can't light each other's lamp. L3 is the same OR as Either Switch, made a different way.",
  "+ to {switch} A, A to {led} L1, L1 to −. The same for B and L2. Then A's line through one {diode} and B's line through the other {diode}, both into {led} L3, and L3 to −.",
  ["A", "B"], ["L1", "L2", "L3"], T2, [["X", "X", "X"], ["X", "L", "L"], ["L", "X", "L"], ["L", "L", "L"]],
  {"led": 3, "switch": 2, "diode": 2}, [7, 7], ["led"],
  [blk("b1", "switch", "sw=A", -300, 60), blk("b2", "switch", "sw=B", 140, 60), blk("b3", "diode", "", -190, 180), blk("b4", "diode", "", 30, 180),
   blk("b5", "led", "L1", -380, 330), blk("b6", "led", "L3", -80, 330), blk("b7", "led", "L2", 220, 330)],
  [["src", 0, "b1", 0], ["src", 0, "b2", 0], ["b1", 0, "b5", 0], ["b2", 0, "b7", 0], ["b1", 0, "b3", 0], ["b2", 0, "b4", 0],
   ["b3", 0, "b6", 0], ["b4", 0, "b6", 0], ["b5", 0, "goal", 0], ["b6", 0, "goal", 0], ["b7", 0, "goal", 0]],
  {"switch": ["sw=A", "sw=B"]})

power_level(11, "11_inverter.json", "Inverter", "Relays make NOT",
  "A {switch} follows its letter: A on, light on. Here the light must do the opposite of A, so you need a {relay}. Put its coil in A's loop, and the bulb in a second loop through its switch side. Tap the relay to set it to 'normally closed' (NC). 'Normally' means with no power on its coil: an NC relay lets current through until its coil is powered, then it opens. So when A comes on, the light goes off, as the table shows. Engineers call this a NOT gate.",
  "Loop 1, the signal: + to {switch} A, A to the {relay}'s coil, coil to −. Loop 2, the light: + to the relay's switch side (set to 'normally closed'), then to the {bulb}, bulb to −.",
  ["A"], ["L1"], ["0", "1", "1", "0"], ["L", "X", "X", "L"], {"bulb": 1, "switch": 1, "relay": 1}, [3, 3], ["relay"],
  [blk("b1", "switch", "sw=A", -200, 90), blk("b2", "relay", "relay=NC", -58, 220), blk("b3", "bulb", "L1", 100, 350)],
  [["src", 0, "b1", 0], ["b1", 0, "b2", 0], ["b2", 0, "goal", 0],
   ["src", 0, "b2", 1], ["b2", 1, "b3", 0], ["b3", 0, "goal", 0]],
  table=lamp_table(["A", "lamp"], lambda a: 1 - a, 1))

power_level(12, "12_changeover.json", "Changeover", "One switch, two outcomes",
  "Railway signals and two-way lights use a changeover: when A is off, L1 shines; when A is on, L1 goes out and L2 shines. One switch drives both a bulb and a {relay}'s coil, and the relay's switch side, in a loop of its own, flips the other bulb.",
  "+ to {switch} A. From A, one wire to {bulb} L2 and one to the {relay}'s coil, both back to −. Then + through the relay's switch side (set to 'normally closed') to {bulb} L1 and on to −.",
  ["A"], ["L1", "L2"], ["0", "1", "0", "1"], [["L", "X"], ["X", "L"], ["L", "X"], ["X", "L"]],
  {"bulb": 2, "switch": 1, "relay": 1}, [4, 4], [],
  [blk("b1", "switch", "sw=A", -200, 60), blk("b2", "bulb", "L2", -260, 240), blk("b3", "relay", "relay=NC", -58, 200),
   blk("b4", "bulb", "L1", 120, 340)],
  [["src", 0, "b1", 0], ["b1", 0, "b2", 0], ["b2", 0, "goal", 0], ["b1", 0, "b3", 0], ["b3", 0, "goal", 0],
   ["src", 0, "b3", 1], ["b3", 1, "b4", 0], ["b4", 0, "goal", 0]])

power_level(13, "13_no_moving_parts.json", "No Moving Parts", "The transistor",
  "A relay is a switch worked by a magnet, and its coil needs current for as long as it is on. A {transistor} is a switch worked by voltage alone, with nothing that moves. It has three sockets: gate, in and out. The gate is insulated from the rest and only senses voltage: while the voltage on it is high, current can flow from 'in' to 'out'. No current flows into the gate, apart from a brief trickle while it charges up each time it switches. That is why a chip uses most of its power when its transistors are switching, and why a phone warms up when it is working hard. Let switch A work the gate, and let the transistor switch the lamp.",
  "The signal: + to {switch} A, and A to the {transistor}'s gate. The lamp's loop: + to the transistor's 'in', its 'out' to the {led}, and the LED to −.",
  ["A"], ["L1"], ["0", "1", "0", "1"], ["X", "L", "X", "L"], {"led": 1, "switch": 1, "transistor": 1}, [3, 3], ["transistor"],
  [blk("b1", "switch", "sw=A", -220, 80), blk("b2", "transistor", "", -58, 210), blk("b3", "led", "L1", -20, 350)],
  [["src", 0, "b1", 0], ["b1", 0, "b2", 0], ["src", 0, "b2", 1], ["b2", 0, "b3", 0], ["b3", 0, "goal", 0]],
  require={"transistor": 1})

power_level(14, "14_two_transistors.json", "Two Transistors", "Switches in a row, again",
  "Two transistors one after the other: current only gets through if both are on. Switch A works one gate and switch B works the other. Light L1 only when A and B are both on. You have seen this shape before with two switches in a row. The difference is what works them. A switch needs a finger. A transistor is worked by the voltage on its gate, and that voltage can come from another part of the circuit, even from another transistor. The gate needs more than half the battery's voltage (3 V here) to switch on. That is how gates are built, in the next subject.",
  "+ to {switch} A, A to the first {transistor}'s gate. + to {switch} B, B to the second gate. Then + into the first transistor's 'in', its 'out' into the second one's 'in', that 'out' to the {led}, and the LED to −.",
  ["A", "B"], ["L1"], T2, ["X", "X", "X", "L"], {"led": 1, "switch": 2, "transistor": 2}, [5, 5], [],
  [blk("b1", "switch", "sw=A", -300, 60), blk("b2", "switch", "sw=B", -300, 200), blk("b3", "transistor", "", -40, 130),
   blk("b4", "transistor", "", -40, 270), blk("b5", "led", "L1", 0, 400)],
  [["src", 0, "b1", 0], ["src", 0, "b2", 0], ["b1", 0, "b3", 0], ["b2", 0, "b4", 0], ["src", 0, "b3", 1], ["b3", 0, "b4", 1],
   ["b4", 0, "b5", 0], ["b5", 0, "goal", 0]],
  {"switch": ["sw=A", "sw=B"]}, require={"transistor": 2})

# ------------------------------------------------------------ relay room
def tt(heads, fn, n):
    rows = []
    for bits in itertools.product([0, 1], repeat=n):
        rows.append(list(bits) + [fn(*bits)])
    return {"heads": heads, "rows": rows}

def lamp(fn, n):
    return ["L" if fn(*[int(c) for c in r]) else "X" for r in table(n)]

SW2 = {"switch": ["sw=A", "sw=B"]}
A_COIL = [["src", 0, "s1", 0], ["s1", 0, "r1", 0], ["r1", 0, "goal", 0]]
B_COIL = [["src", 0, "s2", 0], ["s2", 0, "r2", 0], ["r2", 0, "goal", 0]]

def relay_level(n, fname, title, concept, brief, hint, inputs, fn, tools, stars, blocks, wires, require=None, options=None, new=None, note=None, sums=None):
    k = len(inputs)
    rows = table(k) if k > 1 else ["0", "1"]
    power_level(n, fname, title, concept, brief, hint, inputs, ["Q"], rows, lamp(fn, k), tools, stars, new or [], blocks, wires,
                options, pack="relay", require=require, table=tt(inputs + ["Q"], fn, k), note=note, sums=sums)

relay_level(1, "01_relay_not.json", "NOT from a Relay", "The first gate",
  "Digital circuits use high and low voltage to stand for 1 and 0. From here on, read a wire's voltage tag as a number: near the battery's 6 V is a 1, near 0 V is a 0. A gate is a circuit whose output is worked out from its inputs. You built the first one already: with a normally closed (NC) {relay}, lamp Q is on when A is off. The table shows what Q must do. That is a NOT gate, made from one relay.",
  "+ to {switch} A, A to the {relay}'s coil, coil to −. Then + to the relay's switch side (set to 'normally closed'), on to {bulb} Q, and Q to −.",
  ["A"], lambda a: 1 - a, {"bulb": 1, "switch": 1, "relay": 1}, [3, 3],
  [blk("s1", "switch", "sw=A", -220, 80), blk("r1", "relay", "relay=NC", -75, 210), blk("q", "bulb", "Q", 60, 350)],
  A_COIL + [["src", 0, "r1", 1], ["r1", 1, "q", 0], ["q", 0, "goal", 0]], require={"relay": 1})

relay_level(2, "02_relay_and.json", "AND from Relays", "Two relays in a row",
  "An AND gate gives 1 only when A and B are both 1. Give each switch its own {relay}: A works one coil and B works the other. Then run the lamp's current through both relays' switch sides, one after the other. It only gets through when both relays have pulled in.",
  "+ to {switch} A to the first {relay}'s coil to −. The same for B and the second relay. The lamp's loop: + into the first relay's switch side, on into the second relay's switch side, then {bulb} Q, then −.",
  ["A", "B"], lambda a, b: a & b, {"bulb": 1, "switch": 2, "relay": 2}, [5, 5],
  [blk("s1", "switch", "sw=A", -330, 60), blk("s2", "switch", "sw=B", -330, 220), blk("r1", "relay", "relay=NO", -90, 130),
   blk("r2", "relay", "relay=NO", -90, 290), blk("q", "bulb", "Q", 130, 400)],
  A_COIL + B_COIL + [["src", 0, "r1", 1], ["r1", 1, "r2", 1], ["r2", 1, "q", 0], ["q", 0, "goal", 0]],
  require={"relay": 2}, options=SW2)

relay_level(3, "03_relay_or.json", "OR from Relays", "Two relays side by side",
  "An OR gate gives 1 when A or B (or both) is 1. Again each switch works its own {relay}. This time give the lamp's current two ways through: one through each relay's switch side. Either relay pulling in is enough.",
  "Coils as before: A works one {relay}, B works the other. The lamp's loop: + into both relays' switch sides, both of those on to {bulb} Q, then −.",
  ["A", "B"], lambda a, b: a | b, {"bulb": 1, "switch": 2, "relay": 2}, [5, 5],
  [blk("s1", "switch", "sw=A", -380, 60), blk("s2", "switch", "sw=B", 190, 60), blk("r1", "relay", "relay=NO", -240, 210),
   blk("r2", "relay", "relay=NO", 20, 210), blk("q", "bulb", "Q", -60, 380)],
  A_COIL + B_COIL + [["src", 0, "r1", 1], ["src", 0, "r2", 1], ["r1", 1, "q", 0], ["r2", 1, "q", 0], ["q", 0, "goal", 0]],
  require={"relay": 2}, options=SW2)

relay_level(4, "04_relay_nand.json", "NAND from Relays", "Not both",
  "NAND means NOT AND: Q is 0 only when A and B are both 1. Set both relays to 'normally closed' (NC), so each one lets current through until its switch comes on. Then give the lamp two ways through, side by side. The lamp only goes dark when both ways are opened.",
  "Coils as before. Set both {relay}s to 'normally closed'. The lamp's loop: + into both relays' switch sides, both on to {bulb} Q, then −.",
  ["A", "B"], lambda a, b: 1 - (a & b), {"bulb": 1, "switch": 2, "relay": 2}, [5, 5],
  [blk("s1", "switch", "sw=A", -380, 60), blk("s2", "switch", "sw=B", 190, 60), blk("r1", "relay", "relay=NC", -240, 210),
   blk("r2", "relay", "relay=NC", 20, 210), blk("q", "bulb", "Q", -60, 380)],
  A_COIL + B_COIL + [["src", 0, "r1", 1], ["src", 0, "r2", 1], ["r1", 1, "q", 0], ["r2", 1, "q", 0], ["q", 0, "goal", 0]],
  require={"relay": 2}, options=SW2)

relay_level(5, "05_relay_nor.json", "NOR from Relays", "Neither",
  "NOR means NOT OR: Q is 1 only when A and B are both 0. Use normally closed (NC) relays again, but this time one after the other. Either switch coming on opens its relay and breaks the lamp's only path.",
  "Coils as before, both {relay}s set to 'normally closed'. The lamp's loop: + into the first relay's switch side, on into the second's, then {bulb} Q, then −.",
  ["A", "B"], lambda a, b: 1 - (a | b), {"bulb": 1, "switch": 2, "relay": 2}, [5, 5],
  [blk("s1", "switch", "sw=A", -330, 60), blk("s2", "switch", "sw=B", -330, 220), blk("r1", "relay", "relay=NC", -90, 130),
   blk("r2", "relay", "relay=NC", -90, 290), blk("q", "bulb", "Q", 130, 400)],
  A_COIL + B_COIL + [["src", 0, "r1", 1], ["r1", 1, "r2", 1], ["r2", 1, "q", 0], ["q", 0, "goal", 0]],
  require={"relay": 2}, options=SW2)

relay_level(6, "06_pull_up.json", "Transistor NOT", "The pull-up",
  "A {transistor} can only close a path, so how can it turn a lamp off? First power lamp Q: + to the lamp via a {resistor}, and the lamp to −. A plain wire in place of the resistor would work, but then the transistor could never turn the lamp off: joining + straight to − is just a short circuit, because the transistor passes it straight through like a switch. Then add a second path, from the resistor to − via the transistor. When A switches it on, the wire under the resistor drops to 0 V and the current bypasses the lamp. Engineers call it a pull-up resistor, because it pulls the wire's voltage up towards the 6 V of +, and they say the transistor pulls it down to 0 V. This is how the first transistor chips made a NOT gate.",
  "+ to the {resistor} (2 Ω), and the resistor to {bulb} Q, Q to −. From the resistor's bottom socket, a second wire into the {transistor}'s 'in', and its 'out' to −. Gate: + to {switch} A, A to the gate.",
  ["A"], lambda a: 1 - a, {"bulb": 1, "switch": 1, "transistor": 1, "resistor": 1}, [4, 4],
  [blk("s1", "switch", "sw=A", -300, 90), blk("res", "resistor", "r=2", 40, 90), blk("t1", "transistor", "", -150, 240), blk("q", "bulb", "Q", 120, 300)],
  [["src", 0, "s1", 0], ["s1", 0, "t1", 0], ["src", 0, "res", 0], ["res", 0, "q", 0], ["q", 0, "goal", 0],
   ["res", 0, "t1", 1], ["t1", 0, "goal", 0]],
  require={"transistor": 1}, options={"resistor": ["r=2", "r=6"]},
  sums="The sums. A 2 Ω resistor gives the battery's 6 V something to drop across. With A off, the lamp is 6 Ω, so 6 V ÷ 8 Ω = 0.75 A flows, the resistor drops 0.75 × 2 = 1.5 V, and Q's wire carries the remaining 4.5 V: lit. With A on, the resistor takes the whole 6 V: 6 ÷ 2 = 3 A.")

relay_level(7, "07_transistor_nand.json", "Transistor NAND", "The gate inside every chip",
  "Put two transistors one after the other between the lamp's wire and −, under the same pull-up resistor as before. Only when A and B are both on do they make a path: the wire is pulled down to 0 V, the current bypasses the lamp and it goes dark. Otherwise the resistor holds the wire up at 4.5 V and the lamp stays lit. That is a NAND gate, and it is the most important circuit in this game: every other gate, and so every computer, can be built from NANDs alone.",
  "+ to the {resistor} (2 Ω) to {bulb} Q to −. From the resistor's bottom socket into the first {transistor}'s 'in', its 'out' into the second one's 'in', and that 'out' to −. {switch} A works the first gate and B the second.",
  ["A", "B"], lambda a, b: 1 - (a & b), {"bulb": 1, "switch": 2, "transistor": 2, "resistor": 1}, [6, 6],
  [blk("s1", "switch", "sw=A", -360, 60), blk("s2", "switch", "sw=B", -360, 220), blk("res", "resistor", "r=2", 60, 60),
   blk("t1", "transistor", "", -150, 170), blk("t2", "transistor", "", -150, 310), blk("q", "bulb", "Q", 150, 300)],
  [["src", 0, "s1", 0], ["s1", 0, "t1", 0], ["src", 0, "s2", 0], ["s2", 0, "t2", 0], ["src", 0, "res", 0], ["res", 0, "q", 0],
   ["q", 0, "goal", 0], ["res", 0, "t1", 1], ["t1", 0, "t2", 1], ["t2", 0, "goal", 0]],
  require={"transistor": 2}, options={"switch": ["sw=A", "sw=B"], "resistor": ["r=2", "r=6"]})

relay_level(8, "08_relay_xor.json", "XOR from Relays", "One or the other, not both",
  "XOR gives 1 when A and B are different. There are two ways for that to happen: A on with B off, or A off with B on. Build one path to the lamp for each. Each path has two relay switch sides in a row, one normally open (NO) and one normally closed (NC), so it takes four relays: two worked by A and two by B. Early computers were rooms full of relays wired like this.",
  "{switch} A works two {relay} coils, and so does B. Path 1: + through an NO relay of A, then an NC relay of B, to {bulb} Q. Path 2: + through an NC relay of A, then an NO relay of B, to Q. Q to −.",
  ["A", "B"], lambda a, b: a ^ b, {"bulb": 1, "switch": 2, "relay": 4}, [7, 8],
  [blk("sa", "switch", "sw=A", -420, 50), blk("sb", "switch", "sw=B", 240, 50),
   blk("a1", "relay", "relay=NO", -470, 210), blk("a2", "relay", "relay=NC", -250, 210),
   blk("b1", "relay", "relay=NC", 70, 210), blk("b2", "relay", "relay=NO", 290, 210), blk("q", "bulb", "Q", -90, 420)],
  [["src", 0, "sa", 0], ["sa", 0, "a1", 0], ["sa", 0, "a2", 0], ["a1", 0, "goal", 0], ["a2", 0, "goal", 0],
   ["src", 0, "sb", 0], ["sb", 0, "b1", 0], ["sb", 0, "b2", 0], ["b1", 0, "goal", 0], ["b2", 0, "goal", 0],
   ["src", 0, "a1", 1], ["a1", 1, "b1", 1], ["b1", 1, "q", 0],
   ["src", 0, "a2", 1], ["a2", 1, "b2", 1], ["b2", 1, "q", 0], ["q", 0, "goal", 0]],
  require={"relay": 1}, options=SW2,
  note="Here a switch does two jobs: it works a coil and it also carries the lamp's current. Inside a computer A and B are voltages arriving from other gates, and a voltage can only work a coil. Rebuild it so each switch only works relay coils: two for A and two for B.")

# ---------------------------------------------------------------- Arithmetic (pack id "mill")
def bits(v, n):
    return [str((v >> k) & 1) for k in range(n - 1, -1, -1)]

def sgn(v):
    return ("−%d" % -v) if v < 0 else str(v)

def num(*b):
    v = 0
    for x in b:
        v = v * 2 + x
    return v

def row_labels(rows, in_label, out_label):
    """What each row means as ordinary numbers, for the strips: 'in' goes under
    the INPUT rows ('2 + 3') and 'out' under the GOAL rows ('5'). Both are
    worked out here from the same bits the puzzle runs on."""
    ints = [[int(c) for c in r] for r in rows]
    return {"in": [in_label(*b) for b in ints], "out": [out_label(*b) for b in ints]}

def mill_level(n, fname, title, concept, brief, hint, inputs, outputs, rows, fn, tools, stars, new, blocks, wires, table=None, checks=None, shortcut_note=None, in_label=None, out_label=None, chip=None):
    labels = row_labels(rows, in_label, out_label) if in_label else None
    gate_level(n, fname, title, concept, brief, hint, inputs, outputs, rows, fn, tools, stars, new, blocks, wires, table=table, pack="mill", checks=checks, shortcut_note=shortcut_note, labels=labels, chip=chip)

# The opener: reading a number, and what a column is worth. No gates at all.
# (every A from 1 to 7 bar 4, so that no two INPUT columns are alike and only
# the one wiring fits; the first INPUT socket is a steady 0, so a row reads as
# A in four columns, 8 4 2 1, and every wire visibly moves one column left)
RD = [["0"] + bits(a, 3) for a in [1, 2, 3, 5, 6, 7]]
def dbl(zero, a2, a1, a0):
    return tuple(int(c) for c in bits(num(a2, a1, a0) * 2, 4))

mill_level(1, "00_double_it.json", "Double It", "What each column is worth",
  "Welcome to Arithmetic, where bits become numbers. Each row on the INPUT strip is a number, A, written in bits. Its columns A2, A1 and A0 are worth 4, 2 and 1, so 101 is 4 + 1 = 5. The small label under each row says the sum in ordinary numbers. The GOAL is the number Q, with columns worth 8, 4, 2 and 1. Make Q twice A. Each column is worth twice the one to its right, so a bit moved one column to the left is worth double. It is the same trick as writing a 0 on the end of an ordinary number to multiply it by ten: 52 becomes 520.",
  "No gates are needed, only four wires. Move each bit one column to the left: A2 to Q3, A1 to Q2 and A0 to Q1. That leaves Q0, the 1s column, which must be 0. Wire it to the socket marked 0. A socket with no wire gives no bit at all, not a 0.",
  ["0", "A2", "A1", "A0"], ["Q3", "Q2", "Q1", "Q0"], RD, dbl,
  {}, [0, 1], [],
  [],
  [["src", 1, "goal", 0], ["src", 2, "goal", 1], ["src", 3, "goal", 2], ["src", 0, "goal", 3]],
  table={"heads": ["A2", "A1", "A0", "Q3", "Q2", "Q1", "Q0", "A × 2"], "outs": [3, 4, 5, 6],
         "rows": [[int(c) for c in r[1:]] + list(dbl(*[int(c) for c in r])) + ["%d × 2 = %d" % (num(*map(int, r[1:])), num(*map(int, r[1:])) * 2)] for r in RD],
         "caption": "A's columns are worth 4, 2 and 1. Q's are worth 8, 4, 2 and 1. The socket marked 0 always gives a 0. In a real circuit it is a wire to the − end of the battery."},
  in_label=lambda z, a2, a1, a0: "%d × 2" % num(a2, a1, a0),
  out_label=lambda z, a2, a1, a0: str(num(a2, a1, a0) * 2))

def mill_table(heads, outs_n, rows, fn, extra_head, extra):
    """Truth table rows plus one plain-number column, e.g. '2 + 3 = 5'."""
    out = []
    for r in rows:
        b = [int(c) for c in r]
        o = fn(*b)
        o = o if isinstance(o, tuple) else (o,)
        out.append(b + list(o) + [extra(*b)])
    n_in = len(rows[0])
    return {"heads": heads + [extra_head], "outs": list(range(n_in, n_in + outs_n)), "rows": out}

mill_level(2, "01_place_value.json", "Place Value", "Reading a binary number",
  "Two bits side by side make one number. A group of bits read together like this is called a word: here, a 2-bit word. The right-hand bit (A0) is worth 1 and the left-hand bit (A1) is worth 2, so 1 0 is two and 1 1 is three. A 2-bit word can count from 0 to 3. Make Z give 1 when the number is zero, and T give 1 when it is three.",
  "The number is zero when neither bit is 1: that's a {nor}. It is three when both are 1: that's an {and}. Each bit is needed twice, so run two wires from A1 and two from A0.",
  ["A1", "A0"], ["Z", "T"], T2, lambda a1, a0: (1 - (a1 | a0), a1 & a0),
  {"nor": 1, "and": 1}, [2, 3], [],
  [blk("b1", "nor", "", -200, 180), blk("b2", "and", "", 80, 180)],
  [["src", 0, "b1", 0], ["src", 1, "b1", 1], ["src", 0, "b2", 0], ["src", 1, "b2", 1],
   ["b1", 0, "goal", 0], ["b2", 0, "goal", 1]],
  table={**mill_table(["A1", "A0", "Z", "T"], 2, T2, lambda a1, a0: (1 - (a1 | a0), a1 & a0), "number", lambda a1, a0: str(num(a1, a0))),
         "caption": "A1 is worth 2 and A0 is worth 1. Z = is it zero? T = is it three?"},
  in_label=lambda a1, a0: str(num(a1, a0)),
  out_label=lambda a1, a0: "")

# (1 + 3 is there so that S2 is not just a copy of A1 in every row)
R2 = [bits(a, 2) + bits(b, 2) for a, b in [(0, 0), (1, 1), (1, 2), (1, 3), (2, 2), (3, 1), (2, 3), (3, 3)]]
def add2(a1, a0, b1, b0):
    return tuple(int(c) for c in bits(num(a1, a0) + num(b1, b0), 3))

mill_level(3, "02_two_columns.json", "Two Columns", "Adding 2-bit words",
  "You add binary numbers the way you add on paper: one column at a time, starting from the right, carrying into the next column. The right-hand column adds two bits (A0 and B0), which is a job for the {ha} chip you built. The next column adds three: A1, B1 and the carry. That's the {add} chip. Its carry out becomes the answer's third bit, S2.",
  "{ha} takes A0 and B0: its S is S0. Its C goes to the Ci of {add}, which also takes A1 and B1. The {add} gives S1 from S, and S2 from Co.",
  ["A1", "A0", "B1", "B0"], ["S2", "S1", "S0"], R2, add2,
  {"ha": 1, "add": 1}, [2, 3], ["ha", "add"],
  [blk("b1", "ha", "", 60, 90), blk("b2", "add", "", -160, 250)],
  [["src", 1, "b1", 0], ["src", 3, "b1", 1], ["src", 0, "b2", 0], ["src", 2, "b2", 1], ["b1", 0, "b2", 2],
   ["b1", 1, "goal", 2], ["b2", 1, "goal", 1], ["b2", 0, "goal", 0]],
  table={**mill_table(["A1", "A0", "B1", "B0", "S2", "S1", "S0"], 3, R2, add2, "A + B", lambda a1, a0, b1, b0: "%d + %d = %d" % (num(a1, a0), num(b1, b0), num(a1, a0) + num(b1, b0))),
         "caption": "A is the number A1 A0, B is B1 B0, and the answer is S2 S1 S0."},
  in_label=lambda a1, a0, b1, b0: "%d + %d" % (num(a1, a0), num(b1, b0)),
  out_label=lambda a1, a0, b1, b0: str(num(a1, a0) + num(b1, b0)))

R4 = [bits(a, 4) + bits(b, 4) for a, b in [(1, 1), (3, 5), (7, 1), (9, 6), (15, 15), (1, 3)]]
# Six sums out of 256 cannot pin an adder down: wirings that reuse an input in
# the wrong column fit all six. These sums are checked too, out of sight; with
# them no circuit from this toolbar passes unless it adds every pair.
R4_HIDDEN = [bits(a, 4) + bits(b, 4) for a, b in [(9, 7), (4, 13), (10, 5), (6, 11)]]
def add4(*b):
    return tuple(int(c) for c in bits(num(*b[:4]) + num(*b[4:]), 5))

mill_level(4, "03_ripple_carry.json", "Ripple Carry", "Adding 4-bit words",
  "Longer numbers need nothing new: just one more {add} for each column. Each chip's carry out feeds the next chip's carry in, so a carry can ripple all the way from the right-hand column to the left. A 4-bit word counts up to 15. An 8-bit word has its own name, a byte, and counts up to 255. Your phone adds 64-bit words with the same chain, only longer.",
  "Work from the right. {ha} adds A0 and B0. Then three {add} chips add columns 1, 2 and 3, each taking the carry from the column before on Ci. Every S goes to the GOAL in order, and the last Co is S4.",
  ["A3", "A2", "A1", "A0", "B3", "B2", "B1", "B0"], ["S4", "S3", "S2", "S1", "S0"], R4, add4,
  {"ha": 1, "add": 3}, [4, 5], [],
  [blk("b1", "ha", "", 330, 60), blk("b2", "add", "", 110, 150), blk("b3", "add", "", -120, 240), blk("b4", "add", "", -350, 330)],
  [["src", 3, "b1", 0], ["src", 7, "b1", 1], ["b1", 1, "goal", 4],
   ["src", 2, "b2", 0], ["src", 6, "b2", 1], ["b1", 0, "b2", 2], ["b2", 1, "goal", 3],
   ["src", 1, "b3", 0], ["src", 5, "b3", 1], ["b2", 0, "b3", 2], ["b3", 1, "goal", 2],
   ["src", 0, "b4", 0], ["src", 4, "b4", 1], ["b3", 0, "b4", 2], ["b4", 1, "goal", 1], ["b4", 0, "goal", 0]],
  table={"heads": ["A", "B", "A + B"], "outs": [2],
         "rows": [["".join(r[:4]), "".join(r[4:]), "%d + %d = %d" % (num(*map(int, r[:4])), num(*map(int, r[4:])), num(*map(int, r[:4])) + num(*map(int, r[4:])))] for r in R4],
         "caption": "A is A3 A2 A1 A0 and B is B3 B2 B1 B0. The answer has five bits, S4 to S0."},
  checks=R4_HIDDEN,
  shortcut_note="This circuit gets these six sums right, but not every sum. Each column must add its own two bits and the carry from the column on its right.",
  in_label=lambda *b: "%d + %d" % (num(*b[:4]), num(*b[4:])),
  out_label=lambda *b: str(num(*b[:4]) + num(*b[4:])),
  chip="add4")

def inc3(a2, a1, a0):
    return tuple(int(c) for c in bits(num(a2, a1, a0) + 1, 4))

mill_level(5, "04_add_one.json", "Add One", "Counting up",
  "Adding 1 is the sum a computer does most: it is how it counts, and how it steps on to its next instruction. Adding 1 to the right-hand bit always flips it, and it carries when that bit was already 1. After that, each column only adds its bit and a carry, so a {ha} is enough.",
  "Q0 is A0 flipped: a {not}. The carry into the next column is A0 itself, so run a second wire from A0. One {ha} adds A1 and that carry, and a second {ha} adds A2 and the first one's C. The last C is Q3.",
  ["A2", "A1", "A0"], ["Q3", "Q2", "Q1", "Q0"], T3, inc3,
  {"not": 1, "ha": 2}, [3, 4], [],
  [blk("b1", "not", "", 260, 200), blk("b2", "ha", "", -20, 150), blk("b3", "ha", "", -240, 290)],
  [["src", 2, "b1", 0], ["b1", 0, "goal", 3],
   ["src", 1, "b2", 0], ["src", 2, "b2", 1], ["b2", 1, "goal", 2],
   ["src", 0, "b3", 0], ["b2", 0, "b3", 1], ["b3", 1, "goal", 1], ["b3", 0, "goal", 0]],
  table={**mill_table(["A2", "A1", "A0", "Q3", "Q2", "Q1", "Q0"], 4, T3, inc3, "A + 1", lambda a2, a1, a0: "%d + 1 = %d" % (num(a2, a1, a0), num(a2, a1, a0) + 1)),
         "caption": "A is the number A2 A1 A0. Q is one more."},
  in_label=lambda a2, a1, a0: "%d + 1" % num(a2, a1, a0),
  out_label=lambda a2, a1, a0: str(num(a2, a1, a0) + 1))

def signed3(v):
    return v - 8 if v >= 4 else v
def weights3(a2, a1, a0):
    """The worked sum for one signed 3-bit word, e.g. '−4 + 1 = −3'."""
    parts = [w for w, bit in zip(["−4", "2", "1"], (a2, a1, a0)) if bit]
    total = sgn(signed3(num(a2, a1, a0)))
    return "%s = %s" % (" + ".join(parts), total) if len(parts) > 1 else total
def neg3(a2, a1, a0):
    return tuple(int(c) for c in bits((8 - num(a2, a1, a0)) % 8, 3))

mill_level(6, "05_below_zero.json", "Below Zero", "Negative numbers",
  "Bits have no minus sign, so computers use a trick called \"two's complement\" to represent what is known as a \"signed integer\". This repurposes the leftmost bit (aka the most significant bit, or MSB) to have a negative weight. Take 101 for example: in a 3-bit word the MSB represents −4, and the other bits work as usual: −4 + 1 = −3. Another way of looking at it is to count down from 000: one step below zero wraps round to 111, so 111 means −1, 110 means −2, and so on down to 100, which is −4. To turn any number into its negative, flip every bit and add 1. Build that: Q is −A.",
  "Flip all three bits with a {not} each. Then add 1 the same way as in Add One: the flipped A0 is the carry, and flipping it again gives Q0, which is just A0. So A0 goes two ways: straight to Q0, and through its {not} into a {ha} with flipped A1. A second {ha} adds flipped A2 and the first one's C. Leave the last C unwired.",
  ["A2", "A1", "A0"], ["Q2", "Q1", "Q0"], T3, neg3,
  {"not": 3, "ha": 2}, [5, 6], [],
  [blk("b1", "not", "", 60, 100), blk("b2", "not", "", -80, 60), blk("b3", "not", "", -260, 60),
   blk("b4", "ha", "", -20, 230), blk("b5", "ha", "", -240, 340)],
  [["src", 2, "goal", 2], ["src", 2, "b1", 0],
   ["src", 1, "b2", 0], ["src", 0, "b3", 0],
   ["b2", 0, "b4", 0], ["b1", 0, "b4", 1], ["b4", 1, "goal", 1],
   ["b3", 0, "b5", 0], ["b4", 0, "b5", 1], ["b5", 1, "goal", 0]],
  table={"heads": ["−4", "2", "1", "number"], "outs": [],
         "rows": [[int(c) for c in r] + [weights3(*[int(c) for c in r])] for r in T3],
         "caption": "Add up the columns that hold a 1. A 3-bit word holds −4 to 3. There is no +4, so the negative of −4 wraps round to −4 again."},
  in_label=lambda a2, a1, a0: sgn(signed3(num(a2, a1, a0))),
  out_label=lambda a2, a1, a0: sgn(signed3(num(*neg3(a2, a1, a0)))))

RS = [bits(a, 2) + bits(b, 2) for a, b in [(0, 0), (1, 0), (3, 1), (2, 1), (3, 3), (1, 2), (0, 1), (2, 3)]]
def sub2(a1, a0, b1, b0):
    return tuple(int(c) for c in bits((num(a1, a0) - num(b1, b0)) % 4, 2))

mill_level(7, "06_take_away.json", "Take Away", "Subtracting with an adder",
  "A computer has no separate circuit for subtracting. It uses its adder and some {not} gates. One way: flip the bits of A, add B, then flip the answer. Flipping a 2-bit word turns A into 3 − A, so the adder makes 3 − A + B, and flipping that gives back A − B. When B is bigger than A the answer wraps round below zero: 1 − 2 gives 11, which is two's complement for −1.",
  "The way in the card: a {not} on A1 and on A0. Add them to B with a {ha} for the right-hand column and an {add} for the left, as in Two Columns. Then a {not} on each S on its way to D1 and D0. Leave the last Co unwired.",
  ["A1", "A0", "B1", "B0"], ["D1", "D0"], RS, sub2,
  {"not": 4, "ha": 1, "add": 1}, [6, 7], [],
  [blk("b1", "not", "", -60, 40), blk("b5", "not", "", -260, 40), blk("b2", "ha", "", 120, 150), blk("b4", "add", "", -220, 190),
   blk("b3", "not", "", 240, 340), blk("b6", "not", "", -160, 360)],
  [["src", 1, "b1", 0], ["src", 0, "b5", 0], ["b1", 0, "b2", 0], ["src", 3, "b2", 1], ["b2", 1, "b3", 0], ["b3", 0, "goal", 1],
   ["b5", 0, "b4", 0], ["src", 2, "b4", 1], ["b2", 0, "b4", 2], ["b4", 1, "b6", 0], ["b6", 0, "goal", 0]],
  table={**mill_table(["A1", "A0", "B1", "B0", "D1", "D0"], 2, RS, sub2, "A − B", lambda a1, a0, b1, b0: "%d − %d = %s" % (num(a1, a0), num(b1, b0), sgn(num(a1, a0) - num(b1, b0)))),
         "caption": "D is the answer. When B is bigger than A, read 11 as −1 and 10 as −2. A 2-bit word can't tell 2 from −2, or 1 from −3: it keeps only the last two bits."},
  in_label=lambda a1, a0, b1, b0: "%d − %d" % (num(a1, a0), num(b1, b0)),
  out_label=lambda a1, a0, b1, b0: sgn(num(a1, a0) - num(b1, b0)))

RE = [bits(a, 2) + bits(b, 2) for a, b in [(0, 0), (1, 1), (2, 0), (2, 2), (1, 3), (3, 3), (2, 1), (0, 1), (0, 3)]]
def eq2(a1, a0, b1, b0):
    return 1 if (a1, a0) == (b1, b0) else 0

mill_level(8, "07_same_number.json", "Same Number?", "Comparing",
  "Programs ask questions all the time: is the score equal to 10? Has the timer reached zero? To compare two numbers, compare them bit by bit. {xor} gives 1 when two bits differ. The numbers are equal when no pair of bits differs. Make E give 1 when A and B are the same number.",
  "One {xor} for A1 and B1, another for A0 and B0. E is 1 when neither XOR gives 1: a {nor}.",
  ["A1", "A0", "B1", "B0"], ["E"], RE, eq2,
  {"xor": 2, "nor": 1}, [3, 4], [],
  [blk("b1", "xor", "", -220, 110), blk("b2", "xor", "", 80, 110), blk("b3", "nor", "", -58, 290)],
  [["src", 0, "b1", 0], ["src", 2, "b1", 1], ["src", 1, "b2", 0], ["src", 3, "b2", 1],
   ["b1", 0, "b3", 0], ["b2", 0, "b3", 1], ["b3", 0, "goal", 0]],
  table={**mill_table(["A1", "A0", "B1", "B0", "E"], 1, RE, eq2, "A = B?", lambda a1, a0, b1, b0: "%d = %d? %s" % (num(a1, a0), num(b1, b0), "yes" if (a1, a0) == (b1, b0) else "no")),
         "caption": "E = equal."},
  in_label=lambda a1, a0, b1, b0: "%d = %d?" % (num(a1, a0), num(b1, b0)),
  out_label=lambda a1, a0, b1, b0: "yes" if (a1, a0) == (b1, b0) else "no")

# (2 + 0 is there because with 1 + 1 in its place a wrong wiring that reuses inputs fits every row)
RU = [[str(s)] + bits(a, 2) + bits(b, 2) for s, a, b in [(0, 2, 0), (0, 2, 1), (0, 3, 2), (1, 3, 1), (1, 2, 2), (1, 1, 2), (1, 0, 1), (0, 0, 3), (0, 3, 1), (0, 1, 0)]]
def unit_true(s, a1, a0, b1, b0):
    """The real answer, before the 2-bit word cuts it down."""
    a, b = num(a1, a0), num(b1, b0)
    return a - b if s else a + b
def unit_out_label(s, a1, a0, b1, b0):
    """The real answer; past 3 the word cannot hold it, so say what is left: '5 → 1'."""
    v = unit_true(s, a1, a0, b1, b0)
    return "%d → %d" % (v, v % 4) if v > 3 else sgn(v)
def unit(s, a1, a0, b1, b0):
    a, b = num(a1, a0), num(b1, b0)
    return tuple(int(c) for c in bits((a - b if s else a + b) % 4, 2))

mill_level(9, "08_add_or_subtract.json", "Add or Subtract", "One circuit, two jobs",
  "Here is the usual way to subtract: A − B is A plus the negative of B, and the negative is 'flip every bit and add 1'. An {xor} is a flipper you can switch on: with Sub at 1 it flips B's bit, and with Sub at 0 it leaves it alone. Sending Sub into the first carry in adds the extra 1. So one control bit, Sub, turns an adder into a subtractor. This is the start of an ALU, the part of a processor that does its arithmetic. Answers are 2-bit words, so they wrap round past 3 and below 0, like a car's mileage counter rolling over from 999999 to 000000.",
  "Sub is needed three times, so run three wires from it. {xor} B0 with Sub, and B1 with Sub. The first {add} takes A0, the first XOR and Sub (on Ci). The second {add} takes A1, the second XOR and the first one's Co. Their S outputs are Q0 and Q1. Leave the last Co unwired.",
  ["Sub", "A1", "A0", "B1", "B0"], ["Q1", "Q0"], RU, unit,
  {"xor": 2, "add": 2}, [4, 5], [],
  [blk("b1", "xor", "", 300, 110), blk("b2", "xor", "", 20, 190),
   blk("b3", "add", "", 200, 270), blk("b4", "add", "", -200, 350)],
  [["src", 4, "b1", 0], ["src", 0, "b1", 1], ["src", 3, "b2", 0], ["src", 0, "b2", 1],
   ["src", 2, "b3", 0], ["b1", 0, "b3", 1], ["src", 0, "b3", 2], ["b3", 1, "goal", 1],
   ["src", 1, "b4", 0], ["b2", 0, "b4", 1], ["b3", 0, "b4", 2], ["b4", 1, "goal", 0]],
  table={**mill_table(["Sub", "A1", "A0", "B1", "B0", "Q1", "Q0"], 2, RU, unit, "sum", lambda s, a1, a0, b1, b0: "%d %s %d = %s" % (num(a1, a0), "−" if s else "+", num(b1, b0), sgn(num(a1, a0) - num(b1, b0) if s else num(a1, a0) + num(b1, b0)))),
         "caption": "Sub = 1 means subtract. Q keeps only the last two bits of the answer."},
  in_label=lambda s, a1, a0, b1, b0: "%d %s %d" % (num(a1, a0), "−" if s else "+", num(b1, b0)),
  out_label=unit_out_label)
# The closing idea: a whole word on one thick wire (a bus), and the Ripple
# Carry circuit as one chip. "W9" is a word holding 9; "widths" says which
# sockets take a word (4 bits) and which a single bit (0).
# Every wiring the sockets allow was tried (tests/run_tests.gd): only A and B
# into the chip, S to S and Co to Co passes. 9 + 6 and 12 + 7 rule out A + A
# and B + B; three sums carry and three do not.
WW = [(5, 3), (9, 6), (9, 8), (12, 7), (15, 15), (0, 7)]
write("mill", "09_word_wires.json", {
  "id": 10, "pack": "mill", "title": "Word Wires", "concept": "A whole number on one wire",
  "brief": "Your Ripple Carry circuit is now one chip: {add4}. Wired bit by bit it would need eight wires in and five out. Engineers do not draw all of those. They draw one thick wire and call it a bus. A thick wire is just four ordinary wires drawn as one, so it carries a whole 4-bit word. The number on it is what its four bits spell: 1001 shows as 9. Nothing new is inside the chip. It is exactly the {ha} and three {add} chips you chained. A thick wire only fits a thick socket. The last carry is a single bit, so Co keeps an ordinary thin wire. It is worth 16. Diagrams of real computers are full of thick wires, because nobody wants to draw 64 wires side by side.",
  "table": {"heads": ["A", "B", "Co", "S", "A + B"], "outs": [2, 3],
            "rows": [[a, b, (a + b) >> 4, (a + b) & 15, "%d + %d = %d" % (a, b, a + b)] for a, b in WW],
            "caption": "Co is worth 16. 9 + 8 = 17 is too big for four bits, so Co is 1 and S holds the 1 that is left over."},
  "hint": "One {add4}. A thick wire from A to its A, and one from B to its B. A thick wire from its S to S on the GOAL. Then a thin wire from its Co to Co.",
  "inputs": ["A", "B"], "outputs": ["Co", "S"],
  "widths": {"in": [4, 4], "out": [0, 4]},
  "source": [["W%d" % a, "W%d" % b] for a, b in WW],
  "goal": [[str((a + b) >> 4), "W%d" % ((a + b) & 15)] for a, b in WW],
  "tools": {"add4": 1}, "stars": [1, 1], "new_blocks": ["add4"],
  "labels": {"in": ["%d + %d" % (a, b) for a, b in WW], "out": [str(a + b) for a, b in WW]},
  "solution": {"blocks": [blk("b1", "add4", "", -75, 150)],
               "wires": [["src", 0, "b1", 0], ["src", 1, "b1", 1], ["b1", 0, "goal", 0], ["b1", 1, "goal", 1]]}})
print("ok")
