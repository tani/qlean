"""Offline differential check. Never used by the driver or its quantum oracles."""

import argparse
import json
from collections import Counter
from itertools import product
from pathlib import Path

from qlean.quantum import parse


def variables(u):
    if u[0] == "0":
        return set()
    if u[0] == "u":
        return {u[1]}
    if u[0] == "S":
        return variables(u[1])
    return variables(u[1]) | variables(u[2])


def form(u, pos):
    # Minimum plus a map of the largest offsets of all unbounded variables.
    if u[0] == "0":
        return 0, {}
    if u[0] == "u":
        if u[1] in pos:
            return 1, {u[1]: 0}
        return 0, {}
    x, a = form(u[1], pos)
    if u[0] == "S":
        return x + 1, {i: j + 1 for i, j in a.items()}
    y, b = form(u[2], pos)
    if u[0] == "I" and y == 0:
        return 0, {}
    return max(x, y), {i: max(a.get(i, -1), b.get(i, -1)) for i in a.keys() | b.keys()}


def reference(query):
    kind, *parts = query.split()
    if kind == "RULE":
        page, x, y = map(int, parts)
        if page == 0:
            return [0, 1, 2, 3, 4, 9, 10, 11, 5, 6, 7][x]
        if page == 1:
            return 1 if x == 19 else 2 + int(y == 5) if x == 4 else 0
        if page == 2:
            return (
                1 if x == 8 else {2: 2, 7: 3, 10: 4, 11: 5}.get(y, 0) if x == 3 else 0
            )
        if page == 3:
            if x == 21:
                x = 6
            if y == 21:
                y = 6
            return {2: 1, 9: 2, 10: 3, 5: 4, 6: 4}.get(x, 0) if x == y else 0
        if page == 4:
            return {(7, 1): 4, (2, 0): 1, (3, 0): 1, (4, 0): 3}.get((x, y), 0)
        if page == 5:
            return {
                19: 1,
                20: 2,
                2: 3,
                3: 4,
                4: 5,
                5: 6,
                6: 7,
                21: 7,
                8: 8,
                9: 9,
                10: 10,
            }.get(x, 0)
        raise ValueError("unknown rule page")
    if kind == "HEAD":
        t, a, n, u, b, m = map(int, parts)
        return (6 if t == 21 else t, a, n) == (6 if u == 21 else u, b, m)
    if kind != "LEVEL":
        raise ValueError("record type")
    x, y = map(parse, parts)
    params = sorted(variables(x) | variables(y))
    for bits in product((0, 1), repeat=len(params)):
        pos = {i for i, v in zip(params, bits, strict=True) if v}
        if form(x, pos) != form(y, pos):
            return False
    return True


def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("trace", type=Path)
    args = p.parse_args()
    seen = set()
    stats = Counter()
    with args.trace.open() as f:
        for line in f:
            query, answer = json.loads(line)
            if query in seen or reference(query) != answer:
                raise AssertionError(query)
            seen.add(query)
            stats[query.split()[0], answer] += 1
    if not seen:
        raise ValueError("no queries")
    for (k, v), n in sorted(stats.items()):
        print(f"{k} result={v} count={n}")
    print(f"PASS {len(seen)} distinct queries; mismatches=0")


if __name__ == "__main__":
    main()
