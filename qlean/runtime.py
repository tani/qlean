"""Shared build, execution and task-coverage checks."""

import os
import re
import subprocess
import sys
import tempfile
from pathlib import Path

from qlean import ROOT


def qdk_kernel():
    from qlean.qdk_local import qsharp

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
                [ROOT / "build/native", path],
                check=False,
                text=True,
                capture_output=True,
                env=env,
            )
        else:
            from qlean.coherent import check_all

            check_all(e, oracle.q)
            proc = oracle.run(ROOT / "build/hybrid", path, env)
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
