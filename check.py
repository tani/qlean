#!/usr/bin/env python3
"""QLean command-line driver. Never pass an external binary database to native."""

import argparse
import os
import re
import subprocess
import sys
import tempfile
import time
from pathlib import Path

from export import Export

ROOT = Path(__file__).resolve().parent


def qdk_kernel():
    from qdk_local import qsharp

    qsharp.init(project_root=str(ROOT))
    from qdk.code import QLean

    return QLean


def direct(e, kernel):
    db = [list(col) for col in e.db]
    for line, cut, n, c, r in e.tasks:
        ctx = [cut, db[3][db[1][16 * n + 4]]]
        try:
            if not kernel.Check(db + [ctx], n, c, r):
                raise ValueError("false verdict")
        except Exception as exc:
            raise ValueError(f"line={line} declaration={e.names[n]} {exc}") from exc
    return f"ACCEPT checked={e.serial} rules={len(e.tasks) - e.serial}"


def build(target="native"):
    subprocess.run(["make", "-s", target], check=True, cwd=ROOT)


def native(e, jobs, oracle=None):
    import resource

    soft, hard = resource.getrlimit(resource.RLIMIT_STACK)
    target = 128 * 1024**2
    if hard != resource.RLIM_INFINITY:
        target = min(target, hard)
    if soft != resource.RLIM_INFINITY and soft < target:
        resource.setrlimit(resource.RLIMIT_STACK, (target, hard))
    with tempfile.TemporaryDirectory(prefix="qlean-") as directory:
        path = Path(directory) / "columns"
        with path.open("wb") as f:
            e.write(f)
        env = dict(os.environ, OMP_NUM_THREADS=str(jobs), OMP_STACKSIZE="128M")
        if oracle is None:
            proc = subprocess.run(
                [ROOT / "native", path],
                check=False,
                text=True,
                capture_output=True,
                env=env,
            )
        else:
            from coherent import check_all

            check_all(e, oracle.q)
            proc = oracle.run(ROOT / "hybrid", path, env)
    if proc.returncode:
        messages = proc.stderr.strip().splitlines()
        details = [line for line in messages if line.startswith("REJECT ")]
        if details:
            for line in messages:
                if line not in details:
                    print(line, file=sys.stderr)
        msg = "\n".join(details or messages)
        m = re.search(r"nameId=(\d+)", msg)
        if m:
            msg = msg.replace(m[0], "declaration=" + e.names[int(m[1])])
        raise ValueError(
            msg.removeprefix("REJECT ") or f"native exit={proc.returncode}"
        )
    if proc.stderr:
        print(proc.stderr, file=sys.stderr, end="")
    expected = f"ACCEPT checked={e.serial} rules={len(e.tasks) - e.serial} "
    if not proc.stdout.startswith(expected):
        raise ValueError("incomplete task coverage")
    return proc.stdout.strip()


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
        help="allow exports other than the bundled Init environment",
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
            from quantum import Oracle

            build("hybrid")
            oracle = Oracle(qdk_kernel(), a.trace)
        elif a.backend == "native":
            build()
        else:
            kernel = qdk_kernel()
        ready = time.perf_counter()
        e.read(a.input)
        if a.std:
            from profile_std import verify

            verify(e)
        elif not a.fragment:
            from profile_init import verify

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
