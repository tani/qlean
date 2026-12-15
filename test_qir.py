"""Verify the full accept distribution of the bundled QDK programs."""

from fractions import Fraction
from pathlib import Path

from exact_qir import simulate


def main():
    single = Fraction(63001, 65536)
    for stem, stride, good, address, probability in [
        ("Eq.trans", 4, 1, 1, single),
        ("Power", 4, 1, 13, single),
        ("Proofs", 4, 1, 266308, single**2),
        ("Machine", 32, 5, 1, Fraction(1)),
    ]:
        f = Path("ir") / (stem + ".ll")
        if not f.exists():
            f = f.with_suffix(".ll.gz")
        out, ops, peak = simulate(f)
        actual = {k // stride: p for k, p in out.items() if k % stride == good}
        if actual != {address: probability} or sum(out.values()) != 1:
            raise AssertionError((f, actual))
        print(
            "PASS",
            f,
            "unitaries",
            sum(ops.values()),
            "CCNOT",
            ops["ccx"],
            "peak",
            peak,
            "norm=1 clean=true",
            "address",
            address,
            "probability",
            probability,
            float(probability),
            flush=True,
        )


if __name__ == "__main__":
    main()
