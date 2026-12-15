"""Differential tests. A crash or resource error never counts as rejection."""

from qlean import ROOT
from qlean.export import Export
from qlean.quantum import Oracle
from qlean.runtime import build, direct, native, qdk_kernel


def main():
    build()
    build("hybrid")
    kernel = qdk_kernel()
    successes = 0
    for path in sorted((ROOT / "tests/data").glob("*.ndjson")):
        bad = path.name.startswith("bad-")
        e = Export()
        try:
            e.read(path)
        except (ValueError, KeyError, IndexError):
            if not bad:
                raise
            print(f"PASS {path.name} parser rejected at line {e.line}")
        else:
            for backend in (
                lambda e=e: direct(e, kernel),
                lambda e=e: native(e, 1),
                lambda e=e: native(e, 1, Oracle(kernel)),
            ):
                try:
                    verdict = backend()
                except ValueError as exc:
                    if not bad or (
                        "program failed:" not in str(exc)
                        and "REJECT" not in str(exc)
                        and "task=" not in str(exc)
                    ):
                        raise
                    if "budget" in str(exc):
                        raise
                else:
                    if bad or not verdict.startswith("ACCEPT "):
                        raise AssertionError(path.name)
            print(
                "PASS",
                path.name,
                "QDK reference + native + quantum",
                "REJECT" if bad else "ACCEPT",
            )
        successes += 1
    print("PASS", successes, "exports")


if __name__ == "__main__":
    main()
