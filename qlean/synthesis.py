"""Synthesize leaf variables in real closed Lean terms. No input proof indices
are supplied to the search circuit, only their count and the application tree.
"""

import argparse
import tempfile
from pathlib import Path

from qlean import ROOT
from qlean.coherent import plans
from qlean.export import Export
from qlean.qdk_local import qsharp
from qlean.runtime import qdk_kernel


def examples():
    # Extract a prefix to avoid reparsing the rest of Init.
    with tempfile.TemporaryDirectory() as tmp:
        p = Path(tmp) / "prefix.ndjson"
        with p.open("wb") as dest, (ROOT / "init.ndjson").open("rb") as f:
            for _ in range(55331):
                dest.write(next(f))
        return {name: plan for _, name, plan in plans(Export().read(p))}


def arguments(p):
    count = len(p.leaves)
    if count not in (1, 3):
        raise ValueError("expected one or three leaves")
    return (
        p.env,
        p.expected,
        p.actual,
        p.root,
        p.tree,
        p.atom_bits,
        p.width,
        count,
        (1 if count == 1 else 6),
    )


def compile_search(plan):
    with tempfile.TemporaryDirectory() as tmp:
        p = Path(tmp)
        (p / "src").mkdir()
        (p / "qsharp.json").write_text("{}")

        def read(name):
            return (ROOT / "src" / name).read_text()

        # Base profile only needs the coherent portion of the Q# project.
        q = read("Quantum.qs")
        header = "namespace QLean {\n"
        (p / "src/Prepare.qs").write_text(
            header
            + q[
                q.index("    operation LoadNumber(") : q.index(
                    "    // Normalize the two"
                )
            ]
            + q[q.index("    operation Mix(") : q.index("    // Grover finds")]
            + "}\n"
        )
        (p / "src/Coherent.qs").write_text(
            read("Coherent.qs").split("    // Query an actual body")[0] + "}\n"
        )
        (p / "src/SearchTerm.qs").write_text(read("SearchTerm.qs"))
        qsharp.init(project_root=tmp, target_profile=qsharp.TargetProfile.Base)
        from qdk.code import QLean

        return str(qsharp.compile(QLean.Synthesize, *arguments(plan)))


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument(
        "--emit", help="compile one example to QIR on stdout, e.g. Function.comp"
    )
    opts = parser.parse_args()
    data = examples()
    if opts.emit:
        print(compile_search(data[opts.emit]))
        return
    q = qdk_kernel()
    qsharp.set_quantum_seed(13)
    for name, plan in data.items():
        for trial in range(8):
            bits = q.Synthesize(*arguments(plan))
            if bits[0] == qsharp.Result.One:
                found = [
                    int(bits[1 + 2 * i] == qsharp.Result.One)
                    + 2 * int(bits[2 + 2 * i] == qsharp.Result.One)
                    for i in range(len(plan.leaves))
                ]
                if found != plan.leaves:
                    raise AssertionError((found, plan.leaves))
                print(
                    f"{name} space={4 ** len(found)} rounds={arguments(plan)[-1]} trial={trial + 1} recovered={found}"
                )
                break
        else:
            raise RuntimeError("no witness measured")


if __name__ == "__main__":
    main()
