"""Specialize two level expressions into reversible threshold gates, without
evaluating either expression on any valuation. Only Q# returns witnesses.
"""

import json
import subprocess
import tempfile
from collections import Counter
from dataclasses import dataclass


def parse(s):
    def read(i):
        k = s[i]
        if k == "0":
            return (k,), i + 1
        if k == "u":
            j = i + 1
            while j < len(s) and s[j].isdigit():
                j += 1
            return (k, int(s[i + 1 : j])), j
        if k not in "SMI":
            raise ValueError("bad level tag")
        a, j = read(i + 1)
        if k == "S":
            return (k, a), j
        if s[j] != ",":
            raise ValueError("missing level separator")
        b, j = read(j + 1)
        return (k, a, b), j

    result, j = read(0)
    if j != len(s):
        raise ValueError("trailing level data")
    return result


def depth(x, variables):
    if x[0] == "u":
        variables.add(x[1])
        return 0
    if x[0] == "0":
        return 0
    if x[0] == "S":
        return 1 + depth(x[1], variables)
    return max(depth(x[1], variables), depth(x[2], variables))


@dataclass
class Circuit:
    program: list
    n: int
    left: list
    right: list
    hot: int

    @property
    def args(self):
        return self.program, self.n, self.left, self.right

    @property
    def qubits(self):
        return 2 + self.n + len(self.program) // 3 + len(self.left) + 1


class Equation:
    def __init__(self, lhs, rhs):
        self.lhs = parse(lhs)
        self.rhs = parse(rhs)
        variables = set()
        self.d = max(depth(self.lhs, variables), depth(self.rhs, variables))
        self.params = sorted(variables)
        self.n = len(self.params)
        if self.n > 16 or self.d > 16:
            raise ValueError("level circuit budget exceeded")
        self.high = self.d + 2

    def synthesize(self, hot=-1):
        # Region variables stay quantum inputs. Wire 0 = false, wire 1 = true.
        program = []

        def gate(op, x, y):
            z = 2 + self.n + len(program) // 3
            if x == y:
                op = 0
            program.extend([op, x, y])
            return z

        def compile_side(tree):
            memo = {}

            def ge(u, t):
                if t < 1:
                    return 1
                key = u, t
                if key in memo:
                    return memo[key]
                k = u[0]
                if k == "0":
                    out = 0
                elif k == "u":
                    j = self.params.index(u[1])
                    out = 2 + j if t <= (self.high if j == hot else 1) else 0
                elif k == "S":
                    out = ge(u[1], t - 1)
                else:
                    # [max(a,b)>=t] and, for imax, the additional guard [b>=1].
                    out = gate(2, ge(u[1], t), ge(u[2], t))
                    if k == "I":
                        out = gate(1, out, ge(u[2], 1))
                memo[key] = out
                return out

            width = self.d + (1 if hot < 0 else self.high)
            return [ge(tree, t) for t in range(1, width + 1)]

        left = compile_side(self.lhs)
        right = compile_side(self.rhs)
        return Circuit(program, self.n, left, right, hot)


class Oracle:
    def __init__(self, kernel, trace=None):
        self.trace = trace
        self.q = kernel
        self.stats = Counter()

    def compare(self, lhs, rhs):
        eq = Equation(lhs, rhs)
        self.stats["pairs"] += 1
        from qlean.qdk_local import qsharp

        instances = [eq.synthesize(hot) for hot in range(-1, eq.n)]
        points = (1 << eq.n) + eq.n * (1 << max(0, eq.n - 1))
        self.stats["max_wires"] = max(
            self.stats["max_wires"], points + max(c.qubits for c in instances)
        )
        self.stats["points"] += points
        self.stats["circuits"] += len(instances)
        result = self.q.LevelIdentity(
            [c.program for c in instances],
            [c.left for c in instances],
            [c.right for c in instances],
            eq.n,
        )
        same = result == qsharp.Result.One
        self.stats["equal" if same else "different"] += 1
        return same

    def match_heads(self, x, y):
        if (
            len(x) != 3
            or len(y) != 3
            or not 0 <= x[0] < 32
            or not 0 <= y[0] < 32
            or min(x + y) < 0
        ):
            raise ValueError("head encoding")
        id_bits = max(1, x[1].bit_length(), y[1].bit_length())
        arity_bits = max(1, x[2].bit_length(), y[2].bit_length())
        self.stats["head_pairs"] += 1
        self.stats["max_wires"] = max(
            self.stats["max_wires"], 2 * (5 + id_bits + arity_bits) + 3
        )
        return self.q.CompareHeads(x, y, id_bits, arity_bits)

    def run(self, binary, path, env):
        self.stats.clear()
        records = []
        cmd = [binary, path]
        answers = []
        summary = None
        with (
            tempfile.TemporaryFile(mode="w+t") as errors,
            subprocess.Popen(
                cmd,
                stdin=subprocess.PIPE,
                stdout=subprocess.PIPE,
                stderr=errors,
                text=True,
                bufsize=1,
                env=env,
            ) as proc,
        ):
            try:
                for line in proc.stdout:
                    if line.startswith("LEVEL "):
                        _, x, y = line.split()
                        result = self.compare(x, y)
                        if self.trace is not None:
                            records.append([line.strip(), result])
                        proc.stdin.write("1\n" if result else "0\n")
                        proc.stdin.flush()
                    elif line.startswith("HEAD "):
                        parts = list(map(int, line.split()[1:]))
                        result = self.match_heads(parts[:3], parts[3:])
                        if self.trace is not None:
                            records.append([line.strip(), result])
                        proc.stdin.write("1\n" if result else "0\n")
                        proc.stdin.flush()
                    elif line.startswith("RULE "):
                        page, x, y = map(int, line.split()[1:])
                        result = self.q.Decide(page, x, y)
                        if not 0 <= result < 16:
                            raise ValueError("invalid rule output")
                        self.stats["rules"] += 1
                        if self.trace is not None:
                            records.append([line.strip(), result])
                        proc.stdin.write(str(result) + "\n")
                        proc.stdin.flush()
                    elif line.startswith("ORACLE "):
                        summary = dict(item.split("=") for item in line.split()[1:])
                    elif line.startswith("ACCEPT "):
                        answers.append(line)
                    else:
                        raise ValueError("unexpected kernel reply")
                rc = proc.wait()
            finally:
                if proc.poll() is None:
                    proc.kill()
            errors.seek(0)
            diagnostics = errors.read()
        if self.trace is not None:
            with self.trace.open("x") as f:
                for row in records:
                    print(json.dumps(row), file=f)
        if rc == 0 and (
            summary is None
            or int(summary["pairs"]) != self.stats["pairs"] + self.stats["head_pairs"]
            or self.stats["rules"] != int(summary["rules"])
            or len(answers) != 1
        ):
            raise ValueError("incomplete oracle dialogue")
        if summary:
            print(
                "QUANTUM level_requests=" + summary["requests"],
                "head_requests=" + summary["heads"],
                "head_pairs=" + str(self.stats["head_pairs"]),
                "rule_pairs=" + str(self.stats["rules"]),
                " ".join(
                    f"{k}={self.stats[k]}"
                    for k in (
                        "pairs",
                        "equal",
                        "different",
                        "circuits",
                        "points",
                        "max_wires",
                    )
                ),
                flush=True,
            )
        return subprocess.CompletedProcess(cmd, rc, "".join(answers), diagnostics)
