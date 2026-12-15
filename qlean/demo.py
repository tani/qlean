"""Run an exact 4-region Grover example with an optional QDK gate trace."""

import argparse
from collections import Counter
from pathlib import Path

from qlean.qdk_local import qsharp
from qlean.quantum import Equation, Oracle
from qlean.runtime import qdk_kernel


def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument(
        "--circuit", type=Path, help="write the QDK circuit to a new JSON file"
    )
    args = p.parse_args()
    q = qdk_kernel()
    # u=0,v=1 is the sole marked assignment when both variables are Boolean.
    c = Equation("Mu0,u1", "u0").synthesize()
    if args.circuit:
        with args.circuit.open("x") as f:
            f.write(
                qsharp.circuit(q.SearchRaw, *c.args, 1, group_by_scope=False).json()
            )
    qsharp.set_quantum_seed(42)
    for rounds in [0, 1]:
        counts = Counter(q.SearchMask(*c.args, rounds) for _ in range(256))
        print(
            f"max(u,v) vs u: rounds={rounds} shots=256 witness_01={counts[2]} misses={counts[-1]}"
        )
        if rounds and counts[2] != 256:
            raise AssertionError(counts)
    # Boolean masks agree. One large coordinate reveals the missing offset.
    eq = Equation("Iu0,u1", "u1")
    oracle = Oracle(q)
    mask = q.Exhaust(*eq.synthesize().args, -1)
    hot = q.Exhaust(*eq.synthesize(0).args, 0)
    print(f"imax(u,v) vs v: baseline={mask} hot_u={hot} witness=(2,1)")
    if (mask, hot) != (-1, 3):
        raise AssertionError("hot probe")
    for lhs, rhs, result in [
        ("MSu0,u1", "Mu1,Su0", True),
        ("Iu0,u1", "u1", False),
        ("Iu0,0", "0", True),
        ("SS0", "S0", False),
    ]:
        if oracle.compare(lhs, rhs) != result:
            raise AssertionError((lhs, rhs))
    print("PASS quantum examples")


if __name__ == "__main__":
    main()
