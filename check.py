#!/usr/bin/env python3
"""QLean command-line driver. Never pass an external binary database to native."""

import argparse
import os
import subprocess
import sys
import time
from pathlib import Path

from qlean import ROOT
from qlean.export import Export
from qlean.runtime import build, direct, native, qdk_kernel


def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("input", type=Path, nargs="?")
    p.add_argument("--backend", choices=["quantum", "native", "qdk"], default="quantum")
    p.add_argument("-j", type=int, default=min(os.cpu_count() or 1, 4))
    profile = p.add_mutually_exclusive_group()
    profile.add_argument(
        "--std",
        action="store_true",
        help="verify the declaration and primitive inventories for Lean 4.36 Std",
    )
    profile.add_argument(
        "--fragment",
        action="store_true",
        help="allow exports other than the pinned Init environment",
    )
    p.add_argument(
        "--trace",
        type=Path,
        help="create new JSONL log of distinct oracle queries and answers",
    )
    a = p.parse_args()
    mode = "fragment" if a.fragment else "std" if a.std else "init"
    if a.input is None:
        a.input = ROOT / ("Std.ndjson" if a.std else "init.ndjson")
    if a.trace is not None and (a.backend != "quantum" or a.trace.exists()):
        p.error("--trace needs the quantum backend and a new path")
    if not 1 <= a.j <= 64:
        p.error("use 1..64 jobs")
    start = time.perf_counter()
    e = Export(masks=a.backend != "quantum")
    try:
        oracle = None
        if a.backend == "quantum":
            from qlean.quantum import Oracle

            build("hybrid")
            oracle = Oracle(qdk_kernel(), a.trace)
        elif a.backend == "native":
            build()
        else:
            kernel = qdk_kernel()
        ready = time.perf_counter()
        e.read(a.input)
        if a.std:
            from qlean.profile_std import verify

            verify(e)
        elif not a.fragment:
            from qlean.profile_init import verify

            verify(e)
        parsed = time.perf_counter()
        print(
            f"backend={a.backend} mode={mode} "
            f"lines={e.line} expressions={len(e.ex) // 5} tasks={len(e.tasks)}",
            flush=True,
        )
        print(" ".join(f"{k}={v}" for k, v in sorted(e.counts.items())), flush=True)
        result = direct(e, kernel) if a.backend == "qdk" else native(e, a.j, oracle)
        end = time.perf_counter()
        print(result)
        print(
            f"setup={ready - start:.3f}s read={parsed - ready:.3f}s check={end - parsed:.3f}s wall={end - start:.3f}s"
        )
        return 0
    except (
        ValueError,
        KeyError,
        IndexError,
        TypeError,
        StopIteration,
        OverflowError,
        RecursionError,
        OSError,
        subprocess.SubprocessError,
    ) as exc:
        context = f"line={e.line} " if not hasattr(e, "db") else ""
        if "budget" in str(exc) or "native exit=" in str(exc):
            print(f"INCONCLUSIVE {context}{exc}", file=sys.stderr)
            return 3
        print(f"REJECT {context}{exc}", file=sys.stderr)
        return 1


if __name__ == "__main__":
    sys.exit(main())
