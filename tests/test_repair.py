"""Deliberately break all selected occurrences and round-trip the repaired file."""

import argparse
import sys
import tempfile
from pathlib import Path
from subprocess import run

from qlean import ROOT
from qlean.families import instance, original_address, prefix
from qlean.materialize import write_export

EXPERIMENT = [
    "Eq.symm",
    "Eq.trans",
    "Eq.subst",
    "congrArg",
    "And.left",
    "And.comm",
    "Nat.zero_add",
    "Nat.add_zero",
    "Nat.add_succ",
]


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--full", action="store_true")
    full = parser.parse_args().full
    e = prefix()
    ps = [instance(e, n) for n in EXPERIMENT]
    addr = 0
    for p in reversed(ps):
        addr = (addr << p.width) + (original_address(p) ^ ((1 << p.width) - 1))
    with tempfile.TemporaryDirectory() as tmp:
        damaged = Path(tmp) / "damaged.ndjson"
        repaired = Path(tmp) / "repaired.ndjson"
        write_export(ROOT / "init.ndjson", damaged, ps, addr, None if full else 75976)
        bad = prefix(damaged, 80000)
        for p in ps:
            alt = instance(bad, p.name)
            if any(u == v for u, v in zip(alt.original, p.original, strict=True)):
                raise AssertionError("unchanged index")
        checker = [
            sys.executable,
            ROOT / "check.py",
            *([] if full else ["--fragment"]),
            "--backend",
            "native",
            "-j",
            "1",
        ]
        v = run([*checker, damaged], check=False, capture_output=True, text=True)
        print(v.stderr.strip(), flush=True)
        if v.returncode != 1 or "declaration=congrArg" not in v.stderr:
            raise AssertionError("incorrect negative control")
        run(
            [
                sys.executable,
                ROOT / "oracle.py",
                "--product",
                "--input",
                damaged,
                "--write",
                repaired,
                *EXPERIMENT,
            ],
            check=True,
        )
        run([*checker, repaired], check=True)
        checked = prefix(repaired, 80000)
        for p in ps:
            if instance(checked, p.name).original != p.original:
                raise AssertionError(p.name)
        print(
            "PASS repaired 11 occurrences in 9 proofs and rechecked",
            "full Init" if full else "the complete prefix",
        )


if __name__ == "__main__":
    main()
