"""Symbolic execution of the ARM64 assembly the Fenrir backend emits for scalar code.

Each instruction is given its architectural meaning over 64-bit bit-vectors. Execution
starts at an entry label with symbolic arguments and follows every feasible path to the
final `ret`, forking at conditional branches. The result is a list of paths, each with
its path condition, the returned status and value, and the output events in order.

Scope: straight-line and branching code, internal calls, the stack. Loops and recursion
are cut off by a step bound and reported as unsupported, as is any instruction or
addressing form not listed here. The x19/x20 managed frame is not modelled.
"""
import re
import z3

MASK = (1 << 64) - 1
STACK_BASE = 1 << 40
RETURN_BASE = 1 << 50          # x30 holds RETURN_BASE + index of the instruction to return to
FINISHED = (1 << 50) - 8        # the value of x30 on entry: returning there ends the run
CALLER_SAVED = [f"x{i}" for i in range(0, 18)]


class Unsupported(Exception):
    """The program uses something this checker does not model."""


def bv(value):
    return z3.BitVecVal(value & MASK, 64)


def wide(value):
    return z3.SignExt(64, value)


class Program:
    """Parsed assembly: instructions, label positions, and bytes of data labels."""

    def __init__(self, text):
        self.code = []          # (mnemonic, [operand text], source line)
        self.labels = {}        # name -> [instruction index, ...] (numeric labels repeat)
        self.data = {}          # name -> bytes
        data_label = None
        for raw in text.splitlines():
            line = raw.split("//")[0].strip()
            if not line:
                continue
            if line.endswith(":"):
                name = line[:-1]
                self.labels.setdefault(name, []).append(len(self.code))
                data_label = name
                self.data.setdefault(name, bytearray())
                continue
            if line.startswith(".byte"):
                if data_label is not None:
                    self.data[data_label].extend(int(b, 0) & 0xFF for b in line[5:].split(","))
                continue
            if line.startswith("."):
                continue
            data_label = None
            mnemonic, _, rest = line.partition(" ")
            self.code.append((mnemonic, split_operands(rest), line))

    def target(self, label, at):
        if re.fullmatch(r"\d+f", label):
            later = [i for i in self.labels.get(label[:-1], []) if i > at]
            if later:
                return later[0]
        elif re.fullmatch(r"\d+b", label):
            earlier = [i for i in self.labels.get(label[:-1], []) if i <= at]
            if earlier:
                return earlier[-1]
        elif label in self.labels:
            return self.labels[label][0]
        raise Unsupported(f"branch to unknown label {label}")


def split_operands(text):
    parts, depth, current = [], 0, ""
    for ch in text:
        if ch == "[":
            depth += 1
        elif ch == "]":
            depth -= 1
        if ch == "," and depth == 0:
            parts.append(current.strip())
            current = ""
        else:
            current += ch
    if current.strip():
        parts.append(current.strip())
    return parts


class State:
    def __init__(self):
        self.regs = {}
        self.sp = STACK_BASE
        self.memory = {}
        self.flags = None       # (N, Z, C, V) as z3 Bools
        self.symbols = {}       # register -> data label it holds the address of
        self.conditions = []
        self.events = []
        self.steps = 0
        self.fresh = 0

    def copy(self):
        other = State()
        other.regs = dict(self.regs)
        other.sp = self.sp
        other.memory = dict(self.memory)
        other.flags = self.flags
        other.symbols = dict(self.symbols)
        other.conditions = list(self.conditions)
        other.events = list(self.events)
        other.steps = self.steps
        other.fresh = self.fresh
        return other


class Executor:
    def __init__(self, program, feasible, max_steps=20000):
        self.program = program
        self.feasible = feasible
        self.max_steps = max_steps
        self.unknown = 0

    # -- operands ---------------------------------------------------------

    def read(self, state, name):
        if name in ("xzr", "wzr"):
            return bv(0)
        if name == "sp":
            return bv(state.sp)
        if not re.fullmatch(r"x([0-9]|[12][0-9]|30)", name):
            raise Unsupported(f"register {name}")
        if name not in state.regs:
            self.unknown += 1
            state.regs[name] = z3.BitVec(f"uninitialised_{name}_{self.unknown}", 64)
        return state.regs[name]

    def write(self, state, name, value):
        if name in ("xzr", "wzr"):
            return
        if name == "sp":
            concrete = z3.simplify(value)
            if not z3.is_bv_value(concrete):
                raise Unsupported("stack pointer is not a constant offset from entry")
            state.sp = concrete.as_long()
            return
        if not re.fullmatch(r"x([0-9]|[12][0-9]|30)", name):
            raise Unsupported(f"register {name}")
        state.regs[name] = value
        state.symbols.pop(name, None)

    def immediate(self, text):
        if not text.startswith("#"):
            raise Unsupported(f"operand {text}")
        return bv(int(text[1:], 0))

    def value(self, state, text):
        return self.immediate(text) if text.startswith("#") else self.read(state, text)

    def shifted(self, state, operands):
        """Second source operand, with an optional `lsl|lsr|asr #k` (or `lsl #k` on an immediate)."""
        base = self.value(state, operands[0])
        if len(operands) == 1:
            return base
        kind, _, amount = operands[1].partition(" ")
        k = int(amount.lstrip("#"), 0)
        if kind == "lsl":
            return base << k
        if kind == "lsr":
            return z3.LShR(base, k)
        if kind == "asr":
            return base >> k
        raise Unsupported(f"shift {operands[1]}")

    def address(self, state, text, after):
        """Concrete stack address of `[sp, #k]`, `[sp, #k]!` or `[sp], #k`; applies writeback."""
        m = re.fullmatch(r"\[(\w+)(?:,\s*#(-?\d+))?\](!?)", text)
        if not m or m.group(1) != "sp":
            raise Unsupported(f"memory operand {text}")
        offset = int(m.group(2) or 0)
        if m.group(3):                       # pre-index
            state.sp += offset
            return state.sp
        if after is not None:                # post-index
            where = state.sp
            state.sp += int(after.lstrip("#"), 0)
            return where
        return state.sp + offset

    def load(self, state, addr):
        if addr not in state.memory:
            self.unknown += 1
            state.memory[addr] = z3.BitVec(f"uninitialised_stack_{self.unknown}", 64)
        return state.memory[addr]

    # -- flags ------------------------------------------------------------

    def set_add_flags(self, state, a, b, result):
        full = z3.ZeroExt(1, a) + z3.ZeroExt(1, b)
        carry = z3.Extract(64, 64, full) == 1
        overflow = z3.And((a < 0) == (b < 0), (result < 0) != (a < 0))
        state.flags = (result < 0, result == 0, carry, overflow)

    def set_sub_flags(self, state, a, b, result):
        carry = z3.UGE(a, b)
        overflow = z3.And((a < 0) != (b < 0), (result < 0) != (a < 0))
        state.flags = (result < 0, result == 0, carry, overflow)

    def condition(self, state, name):
        if state.flags is None:
            raise Unsupported("conditional on flags that no instruction set")
        n, z, c, v = state.flags
        table = {
            "eq": z, "ne": z3.Not(z), "vs": v, "vc": z3.Not(v),
            "mi": n, "pl": z3.Not(n), "cs": c, "hs": c, "cc": z3.Not(c), "lo": z3.Not(c),
            "hi": z3.And(c, z3.Not(z)), "ls": z3.Or(z3.Not(c), z),
            "ge": n == v, "lt": n != v,
            "gt": z3.And(z3.Not(z), n == v), "le": z3.Or(z, n != v),
        }
        if name not in table:
            raise Unsupported(f"condition {name}")
        return table[name]

    # -- execution --------------------------------------------------------

    def run(self, entry, arguments):
        start = State()
        for name, value in arguments.items():
            start.regs[name] = value
        start.regs["x30"] = bv(FINISHED)
        work = [(self.program.target(entry, -1), start)]
        finished = []
        while work:
            pc, state = work.pop()
            while True:
                state.steps += 1
                if state.steps > self.max_steps:
                    raise Unsupported("no return within the step bound (loop or recursion)")
                if pc >= len(self.program.code):
                    raise Unsupported("execution ran past the end of the code")
                step = self.step(pc, state)
                if step[0] == "next":
                    pc = step[1]
                elif step[0] == "done":
                    finished.append(state)
                    break
                else:                                           # fork
                    _, cond, taken, fallthrough = step
                    branches = []
                    for c, where in ((cond, taken), (z3.Not(cond), fallthrough)):
                        if self.feasible(state.conditions + [c]):
                            branches.append((c, where))
                    if not branches:
                        break
                    for c, where in branches[1:]:
                        other = state.copy()
                        other.conditions.append(c)
                        work.append((where, other))
                    state.conditions.append(branches[0][0])
                    pc = branches[0][1]
        return finished

    def step(self, pc, state):
        op, args, line = self.program.code[pc]
        nxt = ("next", pc + 1)
        rd = args[0] if args else None

        if op == "mov":
            if args[1] in state.symbols and not args[1].startswith("#"):
                symbol = state.symbols[args[1]]
                self.write(state, rd, self.read(state, args[1]))
                state.symbols[rd] = symbol
            else:
                self.write(state, rd, self.value(state, args[1]))
            return nxt
        if op == "movz":
            value = self.immediate(args[1])
            if len(args) == 3:
                value = value << int(args[2].split("#")[1], 0)
            self.write(state, rd, value)
            return nxt
        if op == "movk":
            shift = int(args[2].split("#")[1], 0) if len(args) == 3 else 0
            keep = self.read(state, rd) & bv(~(0xFFFF << shift))
            self.write(state, rd, keep | (self.immediate(args[1]) << shift))
            return nxt
        if op in ("add", "adds", "sub", "subs"):
            if len(args) == 3 and args[2].startswith(":lo12:"):
                symbol = state.symbols.get(args[1])
                if symbol != args[2][6:]:
                    raise Unsupported(f"address arithmetic: {line}")
                self.write(state, rd, self.read(state, args[1]))
                state.symbols[rd] = symbol
                return nxt
            a = self.read(state, args[1])
            b = self.shifted(state, args[2:])
            result = a + b if op.startswith("add") else a - b
            if op == "adds":
                self.set_add_flags(state, a, b, result)
            if op == "subs":
                self.set_sub_flags(state, a, b, result)
            self.write(state, rd, result)
            return nxt
        if op == "cmp":
            a = self.read(state, args[0])
            b = self.shifted(state, args[1:])
            self.set_sub_flags(state, a, b, a - b)
            return nxt
        if op == "cmn":
            a = self.read(state, args[0])
            b = self.shifted(state, args[1:])
            self.set_add_flags(state, a, b, a + b)
            return nxt
        if op in ("neg", "negs"):
            b = self.shifted(state, args[1:])
            result = bv(0) - b
            if op == "negs":
                self.set_sub_flags(state, bv(0), b, result)
            self.write(state, rd, result)
            return nxt
        if op == "mul":
            product = wide(self.read(state, args[1])) * wide(self.read(state, args[2]))
            self.write(state, rd, z3.Extract(63, 0, product))
            return nxt
        if op == "smulh":
            product = wide(self.read(state, args[1])) * wide(self.read(state, args[2]))
            self.write(state, rd, z3.Extract(127, 64, product))
            return nxt
        if op == "sdiv":
            a, b = self.read(state, args[1]), self.read(state, args[2])
            # Architectural SDIV: division by zero gives 0; INT64_MIN / -1 wraps to INT64_MIN.
            self.write(state, rd, z3.If(b == 0, bv(0), a / b))        # `/` is signed on bit-vectors
            return nxt
        if op in ("asr", "lsr", "lsl"):
            a = self.read(state, args[1])
            k = int(args[2].lstrip("#"), 0)
            self.write(state, rd, a >> k if op == "asr" else z3.LShR(a, k) if op == "lsr" else a << k)
            return nxt
        if op in ("and", "orr", "eor"):
            a, b = self.read(state, args[1]), self.shifted(state, args[2:])
            self.write(state, rd, a & b if op == "and" else a | b if op == "orr" else a ^ b)
            return nxt
        if op == "cset":
            self.write(state, rd, z3.If(self.condition(state, args[1]), bv(1), bv(0)))
            return nxt
        if op == "csel":
            self.write(state, rd, z3.If(self.condition(state, args[3]),
                                        self.read(state, args[1]), self.read(state, args[2])))
            return nxt
        if op == "adrp":
            self.unknown += 1
            self.write(state, rd, z3.BitVec(f"address_{args[1]}_{self.unknown}", 64))
            state.symbols[rd] = args[1]
            return nxt

        if op in ("stp", "str"):
            sources = args[:-1] if not re.match(r"#", args[-1]) else args[:-2]
            after = args[-1] if re.match(r"#", args[-1]) else None
            memory = args[len(sources)]
            values = [self.read(state, s) for s in sources]
            addr = self.address(state, memory, after)
            for i, value in enumerate(values):
                state.memory[addr + 8 * i] = value
            return nxt
        if op in ("ldp", "ldr"):
            count = 2 if op == "ldp" else 1
            after = args[count + 1] if len(args) > count + 1 else None
            addr = self.address(state, args[count], after)
            for i in range(count):
                self.write(state, args[i], self.load(state, addr + 8 * i))
            return nxt

        if op == "b":
            return ("next", self.program.target(args[0], pc))
        if op.startswith("b."):
            return ("fork", self.condition(state, op[2:]), self.program.target(args[0], pc), pc + 1)
        if op in ("cbz", "cbnz"):
            zero = self.read(state, args[0]) == 0
            return ("fork", zero if op == "cbz" else z3.Not(zero), self.program.target(args[1], pc), pc + 1)
        if op in ("tbz", "tbnz"):
            bit = int(args[1].lstrip("#"), 0)
            clear = z3.Extract(bit, bit, self.read(state, args[0])) == 0
            return ("fork", clear if op == "tbz" else z3.Not(clear), self.program.target(args[2], pc), pc + 1)
        if op == "bl":
            return self.call(pc, state, args[0])
        if op == "ret":
            where = z3.simplify(self.read(state, "x30"))
            if not z3.is_bv_value(where):
                raise Unsupported("return to an address that is not a known return site")
            if where.as_long() == FINISHED:
                return ("done",)
            return ("next", where.as_long() - RETURN_BASE)
        raise Unsupported(f"instruction: {line}")

    def havoc(self, state):
        for name in CALLER_SAVED:
            self.unknown += 1
            state.regs[name] = z3.BitVec(f"clobbered_{name}_{self.unknown}", 64)
            state.symbols.pop(name, None)
        state.flags = None

    def call(self, pc, state, target):
        state.regs["x30"] = bv(RETURN_BASE + pc + 1)
        if target == "fen_write":
            symbol = state.symbols.get("x0")
            length = z3.simplify(self.read(state, "x1"))
            if symbol is None or not z3.is_bv_value(length):
                raise Unsupported("fen_write with a non-constant buffer")
            text = bytes(self.program.data.get(symbol, b""))
            if len(text) < length.as_long():
                raise Unsupported(f"fen_write reads past the end of {symbol}")
            state.events.append(("text", text[:length.as_long()]))
            self.havoc(state)
            return ("next", pc + 1)
        if target == "fen_set_location":
            # Records where a trap happened; no effect on the outcome compared here.
            self.havoc(state)
            return ("next", pc + 1)
        if target.startswith("Lprint"):
            state.events.append(("i64", self.read(state, "x0")))
            self.havoc(state)
            return ("next", pc + 1)
        if target in self.program.labels:                 # code in this program, trap reporters included
            return ("next", self.program.target(target, pc))
        raise Unsupported(f"call to {target}")
