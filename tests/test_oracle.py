"""Finite cross-checks. No test answers are used by oracle.py."""

import json
import os
from array import array
from copy import copy
from dataclasses import asdict

from oracle import search
from qlean import ROOT
from qlean.export import Export
from qlean.families import defaults, from_json, instance, prefix
from qlean.net import combine
from qlean.qdk_local import qsharp
from qlean.runtime import build, native, qdk_kernel
from qlean.stage import Limit


def direct_verdict(q, e):
    # Treat only explicit type errors as rejection. SDK and budget errors
    # must not turn into negative examples for the proof.
    _, cut, n, c, rhs = e.tasks[0]
    db = [list(col) for col in e.db]
    ctx = [cut, db[3][db[1][16 * n + 4]]]
    try:
        return int(q.Check(db + [ctx], n, c, rhs))
    except qsharp.QSharpError as exc:
        reason = str(exc).splitlines()[0]
        if reason not in {
            "Error: program failed: " + msg
            for msg in (
                "unbound variable", "argument type mismatch", "invalid projection",
                "expected dependent function", "declaration type mismatch",
                "computation rule type mismatch", "expected a sort", "let type mismatch",
            )
        }:
            raise
        return 0


def reference(p, a, q=None):
    # Materialize a conventional, hole-free DAG and invoke the independent
    # native route, with no gate evaluation, symbolic replay or path logic.
    e = copy(p.e)
    _, _, n, c, r = p.task
    e.ex = array("i", e.ex)
    e.de = array("i", e.de)
    e.db = [e.ex, e.de, *e.db[2:]]
    ids = p.decode(a)

    # Rebuild the tree independently from edge paths, preserving sharing
    # everywhere else. Use -1 to disable trimming on every changed ancestor.
    def clone(i, patches):
        if not patches:
            return i
        if "" in patches:
            return patches[""]
        row = list(e.node(i)) + [-1]
        for j, x in enumerate("abc", 1):
            sub = {k[1:]: v for k, v in patches.items() if k[0] == x}
            if sub:
                row[j] = clone(row[j], sub)
        index = len(e.ex) // 5
        e.ex.extend(row)
        return index

    out = clone(p.root, dict(zip([k for k, _ in p.holes], ids, strict=True)))
    if c < 0:
        e.de[16 * n + 3] = out
    else:
        r = out
    e.tasks = [(*p.task[:4], r)]
    e.serial = int(c < 0)
    if q is not None:
        return direct_verdict(q, e)
    try:
        native(e, 1)
    except ValueError as err:
        if "task=0" not in str(err) or "budget" in str(err):
            raise
        return 0
    return 1


def verify(q, p, report):
    t, m = p.specialize()
    result = []
    direct = os.getenv("QLEAN_DIRECT") == "1"
    for i in range(1 << p.width):
        k = reference(p, i)
        if direct:
            observed = reference(p, i, q)
            if observed != k:
                raise ValueError(f"{p.name} address {i}: Q# and native disagree")
            k = observed
        assert k == t.simulate(i) == q.TrialNbE(*t.args(), i), (p.name, i, k)
        result.append(k)
    # Every edge of the hypercube is a physical relative phase test.
    count = 0
    for i, v in enumerate(result):
        for j in range(t.inputs):
            if (i >> j) & 1:
                continue
            diff = q.RelativePhase(t.inputs, t.args()[1], t.ok, i, j)
            assert diff == (v != result[i ^ (1 << j)]), (p.name, i, j)
            count += 1
    good = [i for i, k in enumerate(result) if k]
    report.append(
        {
            "name": p.name,
            "paths": [h for h, _ in p.holes],
            "tape": asdict(t),
            "passing": good,
            "direct": direct,
            "stats": m,
            "phase_tests": count,
            "candidates": len(result),
        }
    )
    print(
        f"PASS {p.name} inputs={len(result)} accepted={good} regions={m['paths']} interference={count}",
        flush=True,
    )
    return t


def main():
    q = qdk_kernel()
    qsharp.set_quantum_seed(13)
    build()
    output = []
    e = prefix()
    ps = defaults(e)
    for p in ps:
        verify(q, p, output)
    sub = Export().read(ROOT / "tests/data/subtype.ndjson")
    verify(
        q, instance(sub, "Subtype.rec", [("", [45, 17, 0, 1])], "Subtype.mk"), output
    )
    b = Export().read(ROOT / "examples/Boolean.ndjson")
    p = from_json(b, ROOT / "examples/bool.json")[0]
    t = verify(q, p, output)
    assert output[-1]["stats"]["calls"]["Iota"] > 0
    assert search(q, t, 1)[0] == 1
    verify(
        q,
        instance(
            Export().read(ROOT / "tests/data/beta.ndjson"), "beta", [("", [3, 4, 5, 6])]
        ),
        output,
    )
    p = instance(e, "Eq.trans")
    for fuel in (0, 3500):
        t, _ = p.specialize(fuel)
        got = [q.TrialNbE(*t.args(), i) for i in range(16)]
        assert got == [t.simulate(i) for i in range(16)]
        assert 1 not in got and got[1] == 2
        if not fuel:
            assert got == [2] * 16
        else:
            assert 0 in got
        print(
            f"PASS fuel={fuel} timeout={got.count(2)} reject={got.count(0)} accept={got.count(1)}"
        )
    t0 = p.specialize(0)[0]
    t1 = instance(e, "Eq.symm").specialize()[0]
    joined = combine([t0, t1])
    assert q.TrialNbE(*joined.args(), 0) == 2 and q.TrialNbE(*joined.args(), 16) == 0
    try:
        p.specialize(paths=1)
    except Limit:
        pass
    else:
        raise AssertionError("partial program incorrectly accepted")
    print("PASS mixed timeout/rejection and incomplete compilation")
    (ROOT / "build/tapes.json").write_text(json.dumps(output, indent=1) + "\n")
    print(
        "TOTAL",
        len(output),
        "families",
        sum(r["candidates"] for r in output),
        "inputs",
        sum(r["phase_tests"] for r in output),
        "relative phases",
    )


if __name__ == "__main__":
    main()
