"""Direct reversible stack machine on the Bool observation of the test theorem."""

import argparse
import tempfile
from functools import cache
from pathlib import Path

from qlean import ROOT
from qlean.export import Export
from qlean.families import from_json
from qlean.qdk_local import qsharp
from qlean.runtime import qdk_kernel


def assemble(p, fuel):
    """Encode closures, not computed values. Each record has opcode and
    up to three code addresses. 0 traps. 1/2 halt with true/false."""
    e = p.e
    rows = [(0,), (11,), (11,)]

    def emit(op, *args):
        rows.append((op, *args))
        return len(rows) - 1

    @cache
    def var(k):
        return emit(1) if k == 0 else emit(2, var(k - 1))

    @cache
    def lower(i):
        if i == -1:
            return emit(10)
        tag, a, b, c = e.node(i)
        if tag == 1:
            return var(a)
        if tag == 3:
            name = e.names[a]
            if name == "Bool.false":
                return emit(8)
            if name == "Bool.true":
                return emit(9)
            if e.de[16 * a + 1] == 2 and name == "Bool.not":
                return emit(6, lower(e.de[16 * a + 3]))
            return 0
        if tag == 5:
            return emit(4, lower(b))
        if tag == 7:
            return emit(5, lower(b), lower(c))
        if tag == 4:
            spine = []
            h = i
            while e.ex[5 * h] == 4:
                _, h, y, _ = e.node(h)
                spine.append(y)
            if (
                e.ex[5 * h] == 3
                and e.names[e.ex[5 * h + 1]] == "Bool.rec"
                and len(spine) == 4
            ):
                scrutinee, on_true, on_false, _motive = spine
                return emit(7, lower(scrutinee), lower(on_false), lower(on_true))
            return emit(3, lower(a), lower(b))
        return 0

    # Replace the value of the let in the argument of Eq.refl.
    _, _, outer, _ = e.node(p.root)
    if e.ex[outer * 5] != 7 or p.holes[0][0] != "bb":
        raise ValueError("example changed")
    start = emit(5, lower(-1), lower(e.ex[outer * 5 + 3]))
    addresses = [lower(i) for i in p.holes[0][1]]
    w = max(len(rows) - 1, fuel).bit_length()
    if w > 19 or not 0 <= fuel <= 100:
        raise ValueError("machine budget")
    packed = [
        row[0] + sum(a << (4 + w * j) for j, a in enumerate(row[1:])) for row in rows
    ]
    return packed, addresses, start, w, fuel


def export(args, dst):
    with tempfile.TemporaryDirectory() as folder:
        root = Path(folder)
        (root / "src").mkdir()
        (root / "qsharp.json").write_text("{}")
        s = (ROOT / "src/Quantum.qs").read_text()
        helpers = s[
            s.index("    operation LoadNumber(") : s.index("    // Normalize the two")
        ]
        helpers += s[s.index("    operation Mix(") : s.index("    // Grover finds")]
        oracle = (
            (ROOT / "src/Oracle.qs").read_text().split("    operation TrialNbE(")[0]
        )
        machine = (ROOT / "src/Machine.qs").read_text()
        machine = (
            machine.split("    operation TrialK(")[0]
            + machine[machine.index("    operation SearchK(") :]
        )
        (root / "src/Direct.qs").write_text(oracle + helpers + "}\n" + machine)
        qsharp.init(project_root=folder, target_profile=qsharp.TargetProfile.Base)
        from qdk.code import QLean

        ir = str(qsharp.compile(QLean.SearchK, *args))
        with dst.open("x") as f:
            f.write(ir)


def main():
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument("--emit", type=Path)
    a = ap.parse_args()
    e = Export().read(ROOT / "examples/Boolean.ndjson")
    p = from_json(e, ROOT / "examples/bool.json")[0]
    t, _meta = p.specialize()
    program = assemble(p, 24)
    args = (*program, *t.args())
    print(
        "program words",
        len(program[0]),
        "addresses",
        program[1],
        "width",
        program[3],
        "fuel",
        program[-1],
        flush=True,
    )
    if a.emit:
        export(args, a.emit)
        return
    q = qdk_kernel()
    qsharp.set_quantum_seed(12)
    for fuel, expected in [(1, [0] * 4), (24, [2, 1, 2, 4])]:
        got = [q.TrialK(*assemble(p, fuel), t.inputs, i) for i in range(4)]
        print(
            "FUEL",
            fuel,
            [{0: "TIMEOUT", 1: "TRUE", 2: "FALSE", 4: "TRAP"}[x] for x in got],
            flush=True,
        )
        if got != expected:
            raise AssertionError(got)
    bits = [int(x == qsharp.Result.One) for x in q.SearchK(*args)]
    if bits != [1, 0, 1, 0, 0, 1, 0]:
        raise AssertionError(bits)
    print("PASS search address=1 result=Bool.false check=true observation=true")


if __name__ == "__main__":
    main()
