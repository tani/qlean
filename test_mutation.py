"""Run the full Init driver after replacing the last proof with Sort 0."""

import json
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path

from check import ROOT


def main():
    with tempfile.TemporaryDirectory() as folder:
        changed = Path(folder) / "changed.ndjson"
        with (ROOT / "init.ndjson").open("rb") as src, changed.open("wb") as dst:
            shutil.copyfileobj(src, dst)
            src.seek(-500, 2)
            last = src.readlines()[-1]
            row = json.loads(last)
            row["thm"]["value"] = 2
            dst.seek(-len(last), 2)
            dst.write(json.dumps(row, separators=(",", ":")).encode() + b"\n")
            dst.truncate()
        trace = Path(folder) / "mutation.jsonl"
        run = subprocess.run(
            [sys.executable, ROOT / "check.py", "-j", "4", "--trace", trace, changed],
            check=False,
            text=True,
            capture_output=True,
        )
        print(run.stdout + run.stderr, end="")
        with trace.open() as f:
            rejected = [
                q
                for q, answer in map(json.loads, f)
                if q.startswith("HEAD ") and not answer
            ]
        print("Rejected head pairs", rejected)
        if "HEAD 2 0 0 6 0 0" not in rejected:
            raise AssertionError("expected the quantum Sort/Pi comparison to fail")
        if run.returncode != 1 or not all(
            s in run.stderr
            for s in (
                "line=6495296",
                "UInt64.ofBitVec_shiftLeft",
                "declaration type mismatch",
            )
        ):
            raise AssertionError("expected a type error in the last declaration")


if __name__ == "__main__":
    main()
