"""Compare quantum input registers, including bad terms, against an independent interpreter."""

from dataclasses import replace
from itertools import product
from random import Random

from qlean import ROOT
from qlean.export import Export
from qlean.runtime import qdk_kernel
from qlean.synthesis import examples


def reference(p):
    if p.expected != p.actual:
        return False
    mask = (1 << p.atom_bits) - 1
    types = []
    for fn, arg in zip(p.tree[::2], p.tree[1::2], strict=True):
        if fn < 0:
            ref = p.leaves[arg]
            if ref >= len(p.env):
                return False
            ty = p.env[ref]
        else:
            if types[arg] != (types[fn] & mask):
                return False
            ty = types[fn] >> p.atom_bits
        if ty == 0:
            return False
        types.append(ty)
    return types[-1] == p.root


def check_scope(q):
    for name, expected in [
        ("id", True),
        ("bad-free", False),
        ("bad-let", True),
        ("beta", True),
    ]:
        e = Export(masks=False).read(ROOT / "tests/data" / (name + ".ndjson"))
        roots = []
        for _, _, n, c, r in e.tasks:
            roots.extend(
                [r] if c >= 0 else [v for v in e.de[16 * n + 2 : 16 * n + 4] if v >= 0]
            )
        w = 1 + max(
            (e.ex[i + 1] for i in range(0, len(e.ex), 5) if e.ex[i] == 1), default=0
        )
        if q.Closed(list(e.ex), roots, w) != expected:
            raise AssertionError(name)
    # Cross an exact 32-bit packing boundary. A variable is open under
    # 32 binders and becomes closed under the 33rd.
    ex = [2, 0, 0, 0, 0, 1, 32, 0, 0, 0]
    for i in range(1, 34):
        ex.extend([5, 0, i, 0, 0])
    if q.Closed(ex, [33], 33) or not q.Closed(ex, [34], 33):
        raise AssertionError("deep variable")
    print("PASS QDK scope 6 cases")


def main():
    q = qdk_kernel()
    check_scope(q)
    rng = Random(99)
    count = 0
    for a, b in [
        (0, 0),
        (0x7FFFFFFF, 0xFFFFFFFF),
        (0x80000000, 0x7FFFFFFF),
        (0xFFFFFFFF, 1),
    ] + [(rng.getrandbits(32), rng.getrandbits(32)) for _ in range(16)]:

        def signed(v):
            return v - 2**32 if v >> 31 else v

        for op, expect in enumerate(
            [a == b, signed(a) < signed(b), a + b, a - b, a & b, a | b, a ^ b, ~a]
        ):
            if q.TestWord(op, a, b) != expect & 0xFFFFFFFF:
                raise AssertionError((op, a, b))
            count += 1
    print("PASS QDK WordCircuit", count, flush=True)
    for name, p in examples().items():
        valid = []
        for leaves in product(range(4), repeat=len(p.leaves)):
            alt = replace(p, leaves=list(leaves))
            accepted = alt.trial(q) == 0
            if reference(alt) != accepted:
                raise AssertionError((name, leaves))
            if accepted:
                valid.append(list(leaves))
        if valid != [p.leaves]:
            raise AssertionError((name, valid))
        alt = replace(p, expected=[p.expected[0] ^ 1, *p.expected[1:]])
        if alt.trial(q) != -1:
            raise AssertionError("corrupted domain accepted")
        print(
            "PASS",
            name,
            4 ** len(p.leaves),
            "assignments and invalid annotation",
            valid,
            flush=True,
        )


if __name__ == "__main__":
    main()
