"""Independent exact simulation for the project's real Clifford+Toffoli QIR.
Each basis state carries an integer numerator at a common scale sqrt(2)^-H.
Cancelling amplitudes are removed exactly. No access to the Lean database.
"""

import argparse
import gzip
import re
from collections import Counter, defaultdict
from fractions import Fraction
from pathlib import Path


def simulate(file, cap=1 << 18):
    state = {0: 1}
    ops = Counter()
    read = []
    peak = 1
    if file.suffix == ".gz":
        with gzip.open(file, "rt", encoding="utf-8") as stream:
            text = stream.read()
    else:
        text = file.read_text()
    for line in text.splitlines():
        if "call void @__quantum__qis__" not in line:
            continue
        op = line.split("__qis__")[1].split("__")[0]
        ids = [int(s) for s in re.findall(r"inttoptr \(i64 (\d+) to", line)]
        if op == "m":
            if ids[1] != len(read) or ids[0] in read:
                raise ValueError("readout order")
            read.append(ids[0])
            continue
        if read or len(ids) != {"x": 1, "cx": 2, "ccx": 3, "z": 1, "cz": 2, "h": 1}[op]:
            raise ValueError("unexpected instruction " + line)
        ops[op] += 1
        t = 1 << ids[-1]
        mask = sum(1 << q for q in ids[:-1])
        if op == "h":
            new = defaultdict(int)
            for k, a in state.items():
                new[k & ~t] += a
                new[k | t] += -a if k & t else a
            state = {k: a for k, a in new.items() if a}
        elif op in ("cz", "z"):
            mask |= t
            state = {k: (-a if k & mask == mask else a) for k, a in state.items()}
        else:
            state = {(k ^ t if k & mask == mask else k): a for k, a in state.items()}
        peak = max(peak, len(state))
        if peak > cap:
            raise ValueError("support budget")
    if len(read) < 3:
        raise ValueError("missing readout")
    denom = 1 << ops["h"]
    m = sum(1 << i for i in read)
    if any(k & ~m for k in state):
        raise ValueError("dirty work qubit")
    if sum(a * a for a in state.values()) != denom:
        raise ValueError("norm")
    out = Counter()
    for k, a in state.items():
        key = sum(((k >> q) & 1) << i for i, q in enumerate(read))
        if key % 4 == 3:
            raise ValueError("invalid verdict")
        out[key] += Fraction(a * a, denom)
    return out, ops, peak


def main():
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument("file", type=Path)
    ap.add_argument(
        "--machine",
        action="store_true",
        help="SearchK readout with three extra status bits",
    )
    args = ap.parse_args()
    out, ops, peak = simulate(args.file)
    # SearchK measures passed, timed, true, false, trap and then address.
    stride, good = (32, 5) if args.machine else (4, 1)
    p = sum(v for k, v in out.items() if k % stride == good)
    print(
        args.file,
        dict(ops),
        "unitaries",
        sum(ops.values()),
        "support_peak",
        peak,
        "clean=true norm=1",
    )
    print(
        "ACCEPT probability",
        p,
        float(p),
        "addresses",
        [k // stride for k in out if k % stride == good][:16],
    )


if __name__ == "__main__":
    main()
