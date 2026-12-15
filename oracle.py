"""Compile a bounded, input-parametric oracle for a Lean judgement.
The default environment is the first 75,976 lines of the bundled Init."""

import argparse
import json
import math
import sys
import tempfile
from copy import copy
from pathlib import Path

from qlean import ROOT
from qlean.export import BUILTINS, OPS, Export
from qlean.families import (
    EXAMPLES,
    from_json,
    instance,
    label,
    original_address,
    prefix,
)
from qlean.net import Limit, combine
from qlean.qdk_local import qsharp
from qlean.runtime import build, native, qdk_kernel
from qlean.stage import LABELS


def product_args(parts):
    return (
        [t.inputs for t in parts],
        [t.args()[1] for t in parts],
        [t.ok for t in parts],
        [ideal(t.inputs) for t in parts],
    )


def ideal(n):
    return max(0, round(math.pi / (4 * math.asin(2 ** (-n / 2))) - 0.5))


def qir(tape, rounds, parts=None):
    with tempfile.TemporaryDirectory() as td:
        d = Path(td)
        (d / "src").mkdir()
        s = (ROOT / "src/Quantum.qs").read_text()
        mix = s[s.index("    operation Mix(") : s.index("    // Grover finds")]
        ops = (ROOT / "src/Oracle.qs").read_text().split("    operation TrialNbE(")[0]
        (d / "src/Oracle.qs").write_text(ops + mix + "}\n")
        (d / "qsharp.json").write_text("{}")
        qsharp.init(project_root=td, target_profile=qsharp.TargetProfile.Base)
        from qdk.code import QLean

        if parts:
            text = str(
                qsharp.compile(QLean.ProductSearch, *tape.args(), *product_args(parts))
            )
        else:
            text = str(qsharp.compile(QLean.SearchNbE, *tape.args(), rounds))
        # M calls are confined to a final suffix. Reject mid-circuit operations.
        seen = 0
        for line in text.splitlines():
            if "call void @__quantum__qis__" in line:
                if "__m__" in line:
                    seen += 1
                elif seen:
                    raise AssertionError("gate after readout: " + line)
        if seen != tape.inputs + 2:
            raise AssertionError(f"{seen} measurements")
        return text


def search(q, t, rounds, attempts=8, parts=None):
    if not 1 <= attempts <= 1000 or rounds < 0:
        raise ValueError("invalid search parameters")
    if t.inputs > 14 and not parts:
        raise Limit("sparse simulator input cap. Use --basis for larger circuits")
    for attempt in range(attempts):
        if parts:
            r = q.ProductSearch(*t.args(), *product_args(parts))
        else:
            r = q.SearchNbE(*t.args(), rounds)
        index = sum((int(b == qsharp.Result.One) << i) for i, b in enumerate(r[2:]))
        status = int(r[0] == qsharp.Result.One) + 2 * int(r[1] == qsharp.Result.One)
        if t.simulate(index) != status:
            raise AssertionError("QDK readout vs reversible net")
        if status == 1:
            return index, attempt + 1
    raise RuntimeError(
        f"no ACCEPT measured in {attempts} attempts. Existence undecided"
    )


def exact_search(t, rounds, attempts, parts, seed):
    # Sample the measured register with exact Born weights; do not
    # condition the draw on acceptance. All ancillas are checked first.
    from random import Random

    from qlean.exact_qir import simulate

    if not 1 <= attempts <= 1000 or rounds > 256:
        raise Limit("simulation budget")
    rng = Random(seed)
    with tempfile.TemporaryDirectory() as tmp:
        f = Path(tmp) / "trial.ll"
        f.write_text(qir(t, rounds, parts))
        dist, ops, peak = simulate(f)
    denom = 1 << ops["h"]
    print(f"QIR exact norm=1 clean=1 unitaries={sum(ops.values())} support_peak={peak}")
    for a in range(attempts):
        n = rng.randrange(denom)
        for k, p in sorted(dist.items()):
            n -= int(p * denom)
            if n < 0:
                if k % 4 != t.simulate(k // 4):
                    raise AssertionError("QIR / tape mismatch")
                if k % 4 == 1:
                    return k // 4, a + 1
                break
    raise RuntimeError("no ACCEPT in exact QIR simulation. Existence undecided")


def fixed_init(e, problems, threads):
    # Theorems never delta-reduce in QLean. Other tasks can see the
    # signatures but cannot observe these proof bodies. Preserve all cuts.
    from qlean.profile_init import verify
    from qlean.quantum import Oracle

    verify(e)
    edited = {p.task[2] for p in problems}
    if not edited or len(edited) != len(problems):
        raise ValueError("one family per theorem required")
    if any(e.de[16 * i + 1] != 4 or e.names[i] in OPS + BUILTINS for i in edited):
        raise ValueError("whole Init composition requires ordinary opaque theorems")
    fixed = copy(e)
    fixed.tasks = [task for task in e.tasks if task[2] not in edited]
    fixed.serial = e.serial - len(edited)
    if len(fixed.tasks) != fixed.serial + 828:
        raise ValueError("unexpected task split")
    build("hybrid")
    # Do not inspect template proofs in the fixed sub-check, even for the
    # small additional check on simple telescopes.
    kernel = Oracle(qdk_kernel())
    result = native(fixed, threads, kernel)
    print("FIXED", result, flush=True)


def decode(ps, a):
    out = {}
    for p in ps:
        out[p.name] = [label(p, i) for i in p.decode(a)]
        a >>= p.width
    return out


def main():
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument("example", nargs="*", choices=None, help=", ".join(EXAMPLES))
    ap.add_argument("--input", type=Path)
    ap.add_argument(
        "--write", type=Path, help="write the recovered NDJSON to a new path"
    )
    ap.add_argument(
        "--spec", type=Path, help="list of declaration and hole specifications in JSON"
    )
    ap.add_argument("--fuel", type=int, default=100000)
    ap.add_argument("--paths", type=int, default=4096)
    ap.add_argument("--rounds", type=int)
    ap.add_argument("--attempts", type=int, default=8)
    ap.add_argument("--simulator", choices=["auto", "qdk", "exact"], default="auto")
    ap.add_argument("--seed", type=int, default=13)
    ap.add_argument("--emit", type=Path, help="write QIR Base Profile and exit")
    ap.add_argument("--net", type=Path, help="write XOR/AND DAG in JSON")
    ap.add_argument(
        "--product",
        action="store_true",
        help="factor amplitude amplification across independent proofs",
    )
    ap.add_argument(
        "--init",
        action="store_true",
        help="also verify the entire fixed complement of the editable theorems",
    )
    ap.add_argument("-j", type=int, default=4)
    m = ap.add_mutually_exclusive_group()
    m.add_argument("--basis", type=int, help="measure a specified address")
    m.add_argument(
        "--original",
        action="store_true",
        help="check template values, which must be in the candidate sets",
    )
    a = ap.parse_args()
    if not 1 <= a.j <= 64:
        ap.error("bad job count")
    if a.spec and a.example:
        ap.error("use --spec or example names")
    if a.product and (a.rounds is not None or a.original or a.basis is not None):
        ap.error("product uses per-factor round counts")
    if a.emit and a.write:
        ap.error("cannot combine --write with --emit")
    if a.emit and (a.basis is not None or a.original):
        ap.error("QIR uses the superposition entry")
    if a.input:
        e = Export().read(a.input)
    elif a.init:
        e = Export().read(ROOT / "init.ndjson")
    else:
        e = prefix()
    ps = (
        from_json(e, a.spec)
        if a.spec
        else [instance(e, n) for n in a.example or ["Eq.trans"]]
    )
    if not ps:
        raise ValueError("empty proof family specification")
    if len({p.name for p in ps}) != len(ps):
        raise ValueError("duplicate task")
    if (a.product or len(ps) > 1) and any(e.de[16 * p.task[2] + 1] != 4 for p in ps):
        raise ValueError("joint search requires distinct opaque theorem bodies")
    if a.init:
        fixed_init(e, ps, a.j)
    parts = []
    for p in ps:
        t, stats = p.specialize(a.fuel, a.paths)
        parts.append(t)
        print(
            "STAGED",
            p.name,
            " ".join(f"{k}={v}" for k, v in stats.items() if k != "calls"),
            flush=True,
        )
    t = combine(parts)
    print(
        f"ORACLE free_bits={t.inputs} candidates={1 << t.inputs} and_xor={len(t.ops)} logical_wires_at_most={len(t.ops) + 3 + t.inputs}"
    )
    if a.net:
        with a.net.open("x") as f:
            print(json.dumps(vars(t)), file=f)
    # Default round count for the single-solution examples. A failed
    # measurement never establishes that no solution exists.
    rounds = a.rounds if a.rounds is not None else ideal(t.inputs)
    if a.product:
        rounds = sum(ideal(ti.inputs) for ti in parts)
        if any(ti.inputs > 14 for ti in parts):
            raise Limit("large individual factor")
    if rounds < 0:
        ap.error("negative rounds")
    if a.emit:
        if rounds > 128:
            raise Limit("choose --rounds explicitly for large examples")
        ir = qir(t, rounds, parts if a.product else None)
        with a.emit.open("x") as f:
            f.write(ir)
        print(f"QIR final_measurements={t.inputs + 2} path={a.emit}")
        return 0
    if a.basis is not None or a.original:
        q = qdk_kernel()
        addr = a.basis
        if a.original:
            addr = 0
            for p in reversed(ps):
                addr = (addr << p.width) + original_address(p)
        if not 0 <= addr < (1 << t.inputs):
            ap.error("address out of range")
        result = q.TrialNbE(*t.args(), addr)
        if result != t.simulate(addr):
            raise AssertionError("basis mismatch")
    else:
        use_exact = a.simulator == "exact" or (
            a.simulator == "auto" and a.product and t.inputs > 10
        )
        if use_exact:
            addr, shots = exact_search(
                t, rounds, a.attempts, parts if a.product else None, a.seed
            )
        else:
            q = qdk_kernel()
            qsharp.set_quantum_seed(a.seed)
            addr, shots = search(q, t, rounds, a.attempts, parts if a.product else None)
        result = 1
        print(f"SEARCH rounds={rounds} attempts={shots}")
    print(
        LABELS[result],
        f"address={addr}",
        json.dumps(decode(ps, addr), ensure_ascii=False),
    )
    if a.write and result == 1:
        from qlean.materialize import write_export

        write_export(
            a.input or ROOT / "init.ndjson",
            a.write,
            ps,
            addr,
            None if a.input or a.init else 75976,
        )
        print("WROTE", a.write)
    if a.init and result == 1:
        print(f"INIT ACCEPT declarations={e.serial} rules=828 variable={len(ps)}")
    return [1, 0, 2][result]


if __name__ == "__main__":
    try:
        sys.exit(main())
    except (
        ValueError,
        KeyError,
        RuntimeError,
        Limit,
        TypeError,
        IndexError,
        OSError,
        RecursionError,
    ) as err:
        print("INCONCLUSIVE", err, file=sys.stderr)
        sys.exit(3)
