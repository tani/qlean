"""Specialize QLean's own Q# judgement functions under symbolic database
addresses. Explore control paths, not a vector of prechecked candidates.
The emitted dataflow is evaluated unitarily in src/Oracle.qs.
"""

import re
import sys
from collections import Counter
from contextlib import chdir
from functools import cache
from pathlib import Path

import lower
from net import Limit, Net, Word, nat_pow, word

ROOT = Path(__file__).resolve().parent
REJECT, ACCEPT, TIMEOUT = range(3)
LABELS = ["REJECT", "ACCEPT", "TIMEOUT"]


class Reject(Exception):
    pass


class Timeout(Exception):
    pass


def expression(s):
    s = re.sub(r"\b(\d+)L\b", r"\1", s)
    for a, b in [
        ("&&&", "&"),
        ("|||", "|"),
        ("^^^", "^"),
        ("<<<", "<<"),
        (">>>", ">>"),
        ("/", "//"),
    ]:
        s = s.replace(a, b)
    return s


@cache
def source():
    # Identical Q# subset and tree boundary as lower.py. No input string
    # from the NDJSON stream is inserted in these functions.
    out = []
    with chdir(ROOT):
        for name, args, _, body in lower.functions():
            out.append(f"def {name}({','.join(a for a, _ in args)}):")
            indent = 1
            out.append(f'    tick("{name}")')
            for piece in re.split(r"([{};])", body):
                s = " ".join(piece.split())
                if not s or s == ";":
                    continue
                if s == "}":
                    indent -= 1
                    continue
                if s == "{":
                    indent += 1
                    if out[-1].strip().startswith("while "):
                        out.append("    " * indent + 'tick("loop")')
                    continue
                s = re.sub("^(let|mutable|set) ", "", s)
                if s.startswith(("if ", "elif ", "while ")) or s == "else":
                    s += ":"
                if s.startswith("fail "):
                    s = "raise Reject(" + s[5:] + ")"
                out.append("    " * indent + expression(s))
    return compile("\n".join(out), "QLean-from-QSharp", "exec")


def key(v):
    if isinstance(v, Word):
        return v.v
    return v if isinstance(v, int) else None


class Table:
    def __init__(self, g, raw, patch=None):
        self.g, self.raw, self.patch = g, raw, patch or {}

    def load(self, i):
        if i in self.patch:
            return self.patch[i]
        if not 0 <= i < len(self.raw):
            raise Limit("invalid table address")
        return self.raw[i]

    def __getitem__(self, i):
        return self.g.rom_read(i, self.load)


class Runtime:
    def __init__(self, g, fuel):
        self.g = g
        self.fuel = fuel
        self.calls = Counter()
        self.nodes = [(0, 0, 0, 0, 0, 0)]
        self.unique = {}
        self.symbolic = [False]
        self.memo = {}
        f = {
            "true": True,
            "false": False,
            "Node": self.node,
            "Nil": lambda: 0,
            "Same": self.same,
            "tick": self.tick,
            "Reject": Reject,
            "Wide": lambda x: x,
            "Narrow": self.narrow,
            "Pow": self.power,
        }
        for i, name in enumerate(("Tag", "A", "B", "L", "R", "D")):
            f[name] = lambda x, j=i: self.field(x, j)
        exec(source(), f)  # noqa: S102 - fixed project Q# source only
        for k in [*lower.UNARY, *lower.BINARY]:
            f[k] = self.wrap(k, f[k])
        self.fn = f

    def tick(self, name):
        if self.fuel <= 0:
            raise Timeout
        self.fuel -= 1
        self.calls[name] += 1

    def wrap(self, name, fn):
        def call(*args):
            k = (name, *map(key, args))
            if k not in self.memo:
                self.memo[k] = fn(*args)
            return self.memo[k]

        return call

    def narrow(self, x):
        if x < 0 or x >= 2**31:
            raise Limit("narrowing")
        return x

    def power(self, x, y):
        if isinstance(x, Word) or isinstance(y, Word):
            return nat_pow(self.g, x, y)
        if (
            not isinstance(x, int)
            or not isinstance(y, int)
            or y < 0
            or x.bit_length() * y > 8000000
        ):
            raise Limit("power budget")
        return pow(x, y)

    def node(self, *fields):
        k = tuple(map(key, fields))
        if k not in self.unique:
            if len(self.nodes) > 150000:
                raise Limit("specialization heap")
            sym = any(isinstance(x, Word) for x in fields) or any(
                self.symbolic[i] for i in fields[3:]
            )
            self.symbolic.append(sym)
            self.unique[k] = len(self.nodes)
            self.nodes.append(fields)
        return self.unique[k]

    def field(self, x, j):
        if not x and j != 0:
            raise Reject("empty cell")
        return self.g.rom_read(x, lambda a: self.nodes[a][j])

    def same(self, a, b):
        if a == b:
            return True
        if not self.symbolic[a] and not self.symbolic[b]:
            return False
        if not a or not b:
            return False
        left, right = self.nodes[a], self.nodes[b]
        for i in range(3):
            if left[i] != right[i]:
                return False
        return all(self.same(left[i], right[i]) for i in range(3, 6))


def stage(source_db, task, configure, n, fuel=100000, paths=4096):
    # One replay specializes an entire symbolic control region. QROM
    # loads retain their input controls and all guards remain on the tape.
    if not 1 <= n <= 48 or not 0 <= fuel <= 10000000:
        raise Limit("address or fuel bound")
    sys.setrecursionlimit(max(sys.getrecursionlimit(), 20000))
    g = Net(n)
    _, cut, name, ctor, rhs = task
    db = [*source_db, [cut, source_db[3][source_db[1][16 * name + 4]]]]
    pending = 1
    ok = expired = 0
    info = []
    while pending:
        if len(info) >= paths:
            raise Limit("too many control regions")
        g.pc, g.left = 1, pending
        run = Runtime(g, fuel)
        patch, crhs = configure(g, rhs)
        cols = [Table(g, v, patch.get(i)) for i, v in enumerate(db)]
        why = ""
        try:
            status = ACCEPT if run.fn["Check"](cols, name, ctor, crhs) else REJECT
        except Timeout:
            status = TIMEOUT
        except Reject as e:
            why = str(e)
            status = TIMEOUT if "budget" in why else REJECT
        except RecursionError as exc:
            raise Limit("compiler recursion budget") from exc
        d = g.bdd
        guard = g.domain[g.pc]
        if guard != g.left or not guard:
            raise AssertionError("overlapping or empty path")
        info.append(
            {
                "guard": g.pc,
                "verdict": LABELS[status],
                "fuel": fuel - run.fuel,
                "reason": why,
                "calls": dict(run.calls),
                "heap": len(run.nodes) - 1,
            }
        )
        if status == ACCEPT:
            ok = g.either(ok, g.pc)
        if status == TIMEOUT:
            expired = g.either(expired, g.pc)
        pending = d.both(pending, d.neg(guard))
    if g.bdd.both(g.domain[ok], g.domain[expired]):
        raise AssertionError("ambiguous status")
    tape = g.finish(ok, expired)
    metrics = {
        "paths": len(info),
        "rom_reads": g.rom,
        "full_dag": len(g.ops),
        "gates": len(tape.ops),
        "wires": 3 + n + len(tape.ops),
        "peak_fuel": max(x["fuel"] for x in info),
        "calls": {
            k: max(s["calls"].get(k, 0) for s in info)
            for k in sorted({k for s in info for k in s["calls"]})
        },
    }
    g.bdd.apply.cache_clear()
    return tape, metrics


def selector(g, offset, values):
    n = (len(values) - 1).bit_length()
    if n < 1 or len(values) != 1 << n:
        raise ValueError("a hole must have a power of two alternatives")
    addr = word(g, [2 * (1 + offset + j) for j in range(n)] + [0])
    return g.lookup(addr, list(enumerate(values)))


class Instance:
    """Expression IDs or subterms at independent positions are quantum data.
    Each edge path uses a,b,c for the three payloads in an exported node.
    A blank path replaces the whole value. No mutation of shared subterms.
    """

    def __init__(self, e, task, holes):
        self.e, self.task, self.holes = e, task, holes
        self.name = e.names[task[2]]
        self.db = e.db
        self.width = sum((len(v) - 1).bit_length() for _, v in holes)
        decl = 16 * task[2]
        self.ptr = decl + 3
        self.root = e.de[self.ptr] if task[3] < 0 else task[4]
        if self.root < 0:
            raise ValueError("no body or rule rhs")
        if not holes:
            raise ValueError("no holes")
        self.added = []
        self.bindings = []
        self.original = []
        offsets = []
        offset = 0
        for path, vs in holes:
            if len(vs) < 2 or len(vs) & (len(vs) - 1):
                raise ValueError("expected 2^m alternatives")
            for i in vs:
                e.expr(i)
            offsets.append(offset)
            offset += (len(vs) - 1).bit_length()

        def clone(i, hs):
            for h, s in hs:
                if not s:
                    if len(hs) > 1:
                        raise ValueError("overlapping holes")
                    self.original.append((h, i))
                    return ("hole", h)
            v = list(e.node(i)) + [-1]
            fields = {4: "ab", 5: "ab", 6: "ab", 7: "abc", 8: "c"}.get(v[0], "")
            if any(s[0] not in fields for _, s in hs):
                raise ValueError(f"bad subterm path on {i}")
            for c in fields:
                sub = [(h, s[1:]) for h, s in hs if s[0] == c]
                j = " abc".index(c)
                if sub:
                    v[j] = clone(v[j], sub)
            nxt = (len(e.ex) + len(self.added)) // 5
            self.added.extend(v)
            return nxt

        self.tree = clone(self.root, [(i, p) for i, (p, _) in enumerate(holes)])
        self.offsets = offsets
        self.original = [i for _, i in sorted(self.original)]

    def layout(self, indices, rhs):
        def get(v):
            return indices[v[1]] if isinstance(v, tuple) else v

        p = {len(self.e.ex) + i: get(v) for i, v in enumerate(self.added)}
        root = get(self.tree)
        if self.task[3] >= 0:
            return {0: p}, root
        return {0: p, 1: {self.ptr: root}}, rhs

    def configuration(self, g, rhs):
        indices = [
            selector(g, o, v)
            for o, (_, v) in zip(self.offsets, self.holes, strict=True)
        ]
        return self.layout(indices, rhs)

    def specialize(self, fuel=100000, paths=4096):
        return stage(self.db, self.task, self.configuration, self.width, fuel, paths)

    def decode(self, a):
        return [
            v[(a >> o) & (len(v) - 1)]
            for o, (_, v) in zip(self.offsets, self.holes, strict=True)
        ]
