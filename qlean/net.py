"""Reversible circuit IR. Literals 2*i and 2*i+1 denote wire i and its
negation. Wire zero is the constant 0. No truth table of the verdict is used.
The BDD is only a reachability engine. It is not the circuit being exported.
"""

from dataclasses import dataclass
from functools import cache


class Limit(Exception):
    """Compile-time limit, distinct from running out of kernel fuel."""


class BDD:
    def __init__(self):
        self.nodes = [(10**9, 0, 0), (10**9, 1, 1)]
        self.unique = {}
        self.apply = cache(self._apply)

    def node(self, i, a, b):
        if a == b:
            return a
        k = i, a, b
        if k not in self.unique:
            if len(self.nodes) > 300000:
                raise Limit("BDD budget")
            self.unique[k] = len(self.nodes)
            self.nodes.append(k)
        return self.unique[k]

    def _apply(self, xor, a, b):
        if a > b:
            return self.apply(xor, b, a)
        if a == 0:
            return b if xor else 0
        if a == b:
            return 0 if xor else a
        if a == 1 and not xor:
            return b
        u, al, ah = self.nodes[a]
        v, bl, bh = self.nodes[b]
        n = min(u, v)
        if u > n:
            al = ah = a
        if v > n:
            bl = bh = b
        return self.node(n, self.apply(xor, al, bl), self.apply(xor, ah, bh))

    def both(self, a, b):
        return self.apply(False, a, b)

    def neg(self, a):
        return self.apply(True, a, 1)

    def witness(self, p):
        assert p
        n = 0
        while p > 1:
            i, l, h = self.nodes[p]
            if l:
                p = l
            else:
                p = h
                n |= 1 << i
        return n


@dataclass
class Tape:
    inputs: int
    ops: list
    ok: int
    timeout: int

    def args(self):
        return self.inputs, [x for row in self.ops for x in row], self.ok, self.timeout

    def simulate(self, index):
        # Independent basis interpreter with explicit reverse pass.
        if not 0 <= index < 1 << self.inputs:
            raise ValueError("address")
        wires = (
            [0] + [(index >> i) & 1 for i in range(self.inputs)] + [0] * len(self.ops)
        )

        def read(a):
            return wires[a // 2] ^ (a & 1)

        def step(i):
            op, a, b = self.ops[i]
            wires[1 + self.inputs + i] ^= read(a) ^ read(b) if op else read(a) & read(b)

        for i in range(len(self.ops)):
            step(i)
        out = read(self.ok) + 2 * read(self.timeout)
        for i in reversed(range(len(self.ops))):
            step(i)
        if out == 3 or any(wires[self.inputs + 1 :]):
            raise AssertionError("nonclean result")
        return out


class Net:
    def __init__(self, n):
        self.n = n
        self.bdd = BDD()
        self.domain = [0, 1]
        self.ops = []
        self.keys = {}
        self.pc = 1
        self.left = 1
        self.rom = 0
        for i in range(n):
            self.append(self.bdd.node(i, 0, 1))

    def append(self, z):
        self.domain.extend((z, self.bdd.neg(z)))

    def gate(self, xor, a, b):
        if a > b:
            a, b = b, a
        if not a:
            return b if xor else 0
        if a == 1:
            return (b ^ 1) if xor else b
        if a == b:
            return 0 if xor else a
        if a ^ 1 == b:
            return int(xor)
        if xor and (a & 1 or b & 1):
            return self.gate(True, a & ~1, b & ~1) ^ ((a ^ b) & 1)
        k = int(xor), a, b
        if k not in self.keys:
            if len(self.ops) >= 400000:
                raise Limit("circuit budget")
            self.keys[k] = len(self.domain)
            self.ops.append(k)
            self.append(self.bdd.apply(xor, self.domain[a], self.domain[b]))
        return self.keys[k]

    def both(self, a, b):
        return self.gate(False, a, b)

    def either(self, a, b):
        return self.both(a ^ 1, b ^ 1) ^ 1

    def xor(self, a, b):
        return self.gate(True, a, b)

    def branch(self, a):
        # The path predicate uses original wires. The BDD only decides
        # whether a branch still has at least one uncovered input.
        d = self.bdd
        positive = d.both(self.domain[a], self.left)
        if positive:
            self.pc = self.both(self.pc, a)
            self.left = positive
            return True
        self.pc = self.both(self.pc, a ^ 1)
        return False

    def rom_read(self, index, fetch):
        if type(index) is int:
            return fetch(index)
        vals = index.support(self.domain[self.pc])
        if not vals:
            raise AssertionError("empty domain")
        self.rom += 1
        return self.lookup(index, [(k, fetch(k)) for k in vals])

    def lookup(self, index, pairs):
        # Disjoint selectors. Leave out entries unreachable under the path
        # prefix, never on the basis of a final result.
        if type(index) is int:
            return dict(pairs)[index]
        first = pairs[0][1]
        if all(type(y) is int and y == first for k, y in pairs):
            return first
        w = max(len(bits(y)) for k, y in pairs)
        out = [0] * w
        for k, y in pairs:
            s = index.eq(k)
            for j, v in enumerate(extend(y, w)):
                out[j] = self.xor(out[j], self.both(s, v))
        return word(self, out)

    def finish(self, ok, timeout):
        # Remove dead wires, preserving operand dependencies and order.
        live = {ok // 2, timeout // 2}
        for i in range(len(self.ops) - 1, -1, -1):
            if self.n + 1 + i in live:
                _, a, b = self.ops[i]
                live.update([a // 2, b // 2])
        remap = {i: i for i in range(1 + self.n)}

        def ref(x):
            return 2 * remap[x // 2] + (x & 1)

        ops = []
        for i, (op, a, b) in enumerate(self.ops, 1 + self.n):
            if i in live:
                remap[i] = 1 + self.n + len(ops)
                ops.append((op, ref(a), ref(b)))
        return Tape(self.n, ops, ref(ok), ref(timeout))


def bits(v):
    if isinstance(v, Word):
        return v.v
    n = (v if v >= 0 else ~v).bit_length() + 1
    return tuple((v >> j) & 1 for j in range(n))


def extend(x, w):
    v = bits(x)
    return v + (v[-1],) * (w - len(v))


def word(net, v):
    v = tuple(v)
    while len(v) > 1 and v[-2] == v[-1]:
        v = v[:-1]
    if max(v) < 2:
        return sum(a << i for i, a in enumerate(v)) - (v[-1] << len(v))
    return Word(net, v)


def select(g, predicate, yes, no):
    """Bitwise 2:1 multiplexer, with signed extension on both branches."""
    w = max(len(bits(yes)), len(bits(no)))
    return word(
        g,
        [
            g.xor(b, g.both(predicate, g.xor(a, b)))
            for a, b in zip(extend(yes, w), extend(no, w), strict=True)
        ],
    )


def barrel(g, x, n, left):
    if n < 0 or n > 4096:
        raise Limit("dynamic shift budget")
    for i, bit in enumerate(n.v[:13]):
        shifted = (x << (1 << i)) if left else (x >> (1 << i))
        x = select(g, bit, shifted, x)
    return x


def nat_divmod(g, x, y):
    """Restoring binary division on the path where Calc has excluded zero."""
    if x < 0 or y <= 0:
        raise Limit("expected positive divisor and natural dividend")
    w = max(len(bits(x)), len(bits(y)))
    if w > 512:
        raise Limit("division width")
    q = []
    r = 0
    for bit in reversed(bits(x)[:-1]):
        r = word(g, [bit, *bits(r)])
        diff = r - y
        take = bits(diff)[-1] ^ 1
        q.append(take)
        r = select(g, take, diff, r)
        # After each step r < y. Extra high bits are redundant.
        r = word(g, [*bits(r)[: w - 1], 0])
    return word(g, [*reversed(q), 0]), r


def nat_pow(g, x, y):
    if x < 0 or y < 0 or y > 64 or len(bits(x)) > 128:
        raise Limit("dynamic power budget")
    z = 1
    bs = bits(y)[:7]
    for j, b in enumerate(bs):
        if b:
            z = select(g, b, z * x, z)
        if j + 1 < len(bs):
            x = x * x
    return z


class Word:
    """Residual signed two's-complement vector. All operations are exact."""

    def __init__(self, net, v):
        self.g, self.v = net, v

    def support(self, domain):
        positions = {0: domain}
        for i, a in enumerate(self.v):
            nxt = {}
            for x, p in positions.items():
                for b in (0, 1):
                    d = self.g.bdd.both(p, self.g.domain[a ^ (1 - b)])
                    if d:
                        nxt[x + (b << i)] = d
            if len(nxt) > 8192:
                raise Limit("address support")
            positions = nxt
        w = len(self.v)
        return sorted(x - (1 << w) if x >> (w - 1) else x for x in positions)

    def eq(self, x):
        n = max(len(self.v), len(bits(x)))
        z = 1
        for a, b in zip(extend(self, n), extend(x, n), strict=True):
            z = self.g.both(z, self.g.xor(a, b) ^ 1)
        return z

    def __bool__(self):
        return self.g.branch(self.eq(0) ^ 1)

    def __eq__(self, x):
        return word(self.g, [self.eq(x), 0])

    def __ne__(self, x):
        return word(self.g, [self.eq(x) ^ 1, 0])

    def __lt__(self, x):
        v = self - x
        return word(self.g, [bits(v)[-1], 0])

    def __gt__(self, x):
        return word(self.g, [bits(x - self)[-1], 0])

    def __le__(self, x):
        return word(self.g, [bits(x - self)[-1] ^ 1, 0])

    def __ge__(self, x):
        return word(self.g, [bits(self - x)[-1] ^ 1, 0])

    def add(self, x, sub):
        w = max(len(self.v), len(bits(x))) + 1
        z = []
        carry = int(sub)
        g = self.g
        for a, b in zip(extend(self, w), extend(x, w), strict=True):
            b ^= int(sub)
            p = g.xor(a, b)
            z.append(g.xor(p, carry))
            carry = g.xor(g.both(a, b), g.both(p, carry))
        return word(g, z)

    def __add__(self, x):
        return self.add(x, False)

    __radd__ = __add__

    def __sub__(self, x):
        return self.add(x, True)

    def __rsub__(self, x):
        return (-self) + x

    def __neg__(self):
        return word(self.g, [v ^ 1 for v in (*self.v, self.v[-1])]) + 1

    def __lshift__(self, n):
        if isinstance(n, Word):
            return barrel(self.g, self, n, True)
        if not isinstance(n, int) or not 0 <= n <= 4096:
            raise Limit("nonstatic or excessive shift")
        return word(self.g, [0] * n + list(self.v))

    def __rshift__(self, n):
        if isinstance(n, Word):
            return barrel(self.g, self, n, False)
        if not isinstance(n, int) or n < 0:
            raise Limit("nonstatic shift")
        return word(self.g, self.v[min(n, len(self.v) - 1) :])

    def __rlshift__(self, x):
        return barrel(self.g, x, self, True)

    def __rrshift__(self, x):
        return barrel(self.g, x, self, False)

    def __floordiv__(self, x):
        return nat_divmod(self.g, self, x)[0]

    def __rfloordiv__(self, x):
        return nat_divmod(self.g, x, self)[0]

    def __mod__(self, x):
        return nat_divmod(self.g, self, x)[1]

    def __rmod__(self, x):
        return nat_divmod(self.g, x, self)[1]

    def __mul__(self, x):
        if isinstance(x, Word):
            if len(x.v) * len(self.v) > 65536:
                raise Limit("multiplication width")
            z = 0
            for i, b in enumerate(x.v):
                if b:
                    part = select(self.g, b, self << i, 0)
                    z = z - part if i + 1 == len(x.v) else z + part
            return z
        return (
            sum(self << i for i in range(abs(x).bit_length()) if (abs(x) >> i) & 1)
            if x >= 0
            else -(self * (-x))
        )

    __rmul__ = __mul__

    def parallel(self, x, f):
        w = max(len(self.v), len(bits(x)))
        return word(
            self.g,
            [f(a, b) for a, b in zip(extend(self, w), extend(x, w), strict=True)],
        )

    def __and__(self, x):
        return self.parallel(x, self.g.both)

    def __or__(self, x):
        return self.parallel(x, self.g.either)

    def __xor__(self, x):
        return self.parallel(x, self.g.xor)

    __rand__ = __and__
    __ror__ = __or__
    __rxor__ = __xor__


def combine(parts):
    """Independent tensor factors. REJECT dominates TIMEOUT in a conjunction."""
    total = sum(x.inputs for x in parts)
    if not parts or total > 62:
        raise Limit("joint input width must be 1..62")
    g = Net(total)
    offset = 0
    ok, live = 1, 1
    for p in parts:
        wires = [0] + [2 * (offset + j + 1) for j in range(p.inputs)]

        def tr(v, wires=wires):
            return wires[v // 2] ^ (v & 1)

        for op, a, b in p.ops:
            wires.append(g.gate(bool(op), tr(a), tr(b)))
        a, t = tr(p.ok), tr(p.timeout)
        ok = g.both(ok, a)
        live = g.both(live, g.either(a, t))
        offset += p.inputs
    return g.finish(ok, g.both(live, ok ^ 1))
