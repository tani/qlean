"""Build ordinary Eq.refl tests with two quantum-selected Nat arguments."""

import json
import math
import operator
import tempfile
from itertools import islice
from pathlib import Path

from qlean import ROOT
from qlean.export import Export
from qlean.families import from_json
from qlean.runtime import build, qdk_kernel
from tests.test_oracle import reference

CASES = {
    "add": (5, operator.add),
    "sub": (1, lambda x, y: max(x - y, 0)),
    "mul": (6, operator.mul),
    "div": (2, lambda x, y: x // y if y else 0),
    "mod": (1, lambda x, y: x % y if y else x),
    "gcd": (2, math.gcd),
    "pow": (8, pow),
    "shiftRight": (1, operator.rshift),
    "land": (2, operator.and_),
    "beq": (True, operator.eq),
    "ble": (True, operator.le),
}
EXTRA = {
    "shiftLeft": (8, operator.lshift),
    "lor": (3, operator.or_),
    "xor": (1, operator.xor),
}
X = [0, 2, 3, 7]
Y = [0, 1, 2, 3]


def generate(d, cases=CASES, lines=36260):
    fn = d / "Arithmetic.ndjson"
    with (ROOT / "init.ndjson").open("rb") as src, fn.open("wb") as out:
        out.writelines(islice(src, lines))
    e = Export().read(fn)
    expr = len(e.ex) // 5
    name = len(e.names)
    specs = []
    with fn.open("a") as f:

        def emit(row):
            print(json.dumps(row, separators=(",", ":")), file=f)

        def term(**kwargs):
            nonlocal expr
            emit(dict(ie=expr, **kwargs))
            expr += 1
            return expr - 1

        def const(label, us=()):
            return term(const={"name": e.symbols[label], "us": us})

        def app(fun, *args):
            for arg in args:
                fun = term(app={"fn": fun, "arg": arg})
            return fun

        nums = {k: term(natVal=str(k)) for k in range(9)}
        for op, (goal, _) in cases.items():
            title = "QLeanNat_" + op
            emit({"in": name, "str": {"pre": 0, "str": title}})
            typ = const("Bool" if goal is True else "Nat")
            value = const("Bool.true") if goal is True else nums[goal]
            ty = app(const("Eq", [2]), typ, value, value)
            arg = app(const("Nat." + op), nums[0], nums[0])
            proof = app(const("Eq.refl", [2]), typ, arg)
            emit(
                {
                    "thm": {
                        "name": name,
                        "all": [name],
                        "levelParams": [],
                        "type": ty,
                        "value": proof,
                    }
                }
            )
            name += 1
            specs.append(
                {
                    "declaration": title,
                    "holes": [
                        {"path": "bab", "ids": [nums[i] for i in X]},
                        {"path": "bb", "ids": [nums[i] for i in Y]},
                    ],
                }
            )
    spec = d / "arithmetic.json"
    spec.write_text(json.dumps(specs, indent=2) + "\n")
    return fn, spec


def main():
    build()
    q = qdk_kernel()
    for cases, lines in [(CASES, 36260), (EXTRA, 703522)]:
        with tempfile.TemporaryDirectory() as tmp:
            fn, spec = generate(Path(tmp), cases, lines)
            data = Export().read(fn)
            for p, (op, (target, func)) in zip(
                from_json(data, spec), cases.items(), strict=True
            ):
                tape, stats = p.specialize()
                assert stats["calls"].get("Calc", 0)
                good = []
                for i in range(16):
                    x, y = X[i % 4], Y[i // 4]
                    expected = int(func(x, y) == target)
                    v = tape.simulate(i)
                    u = reference(p, i)
                    r = q.TrialNbE(*tape.args(), i)
                    assert v == u == r == expected, (op, x, y, expected, v, u, r)
                    if v:
                        good.append(i)
                print(
                    f"PASS Nat.{op} 16 candidates {len(tape.ops)} operations accepted={good}",
                    flush=True,
                )
    print("PASS", (len(CASES) + len(EXTRA)) * 16, "two-argument Nat checks")


if __name__ == "__main__":
    main()
