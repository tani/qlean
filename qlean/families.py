"""Load proof families. Every hole specifies *syntax*, not a validity table."""

import json
import tempfile
from itertools import islice
from pathlib import Path

from qlean import ROOT
from qlean.export import Export
from qlean.stage import Instance

# The four terms with variable indices 0,1,2,3 in Lean 4.36's Init.
V = [1, 7, 12, 10]
EXAMPLES = {
    "rfl": ["bbab", "bbb"],
    "Eq.symm": ["bbbbb"],
    "Eq.trans": ["bbbbbbaab", "bbbbbbb"],
    "Eq.subst": ["bbbbbbb"],
    "congrArg": ["bbbbbbb"],
    "Eq.ndrec": ["bbbbbbb"],
    "cast": ["bbbbb"],
    "Eq.mp": ["bbbbb"],
    "Function.comp": ["bbbbbba", "bbbbbbba", "bbbbbbbb"],
    "And.left": ["bbbc"],
    "And.comm": ["bbbb"],
    "Nat.zero_add": ["bab"],
    "Nat.add_zero": ["bbab"],
    "Nat.add_succ": ["bbbab", "bbbbb"],
}


def prefix(file=None, lines=75976):
    with tempfile.TemporaryDirectory() as directory:
        p = Path(directory) / "init-prefix.ndjson"
        with (file or ROOT / "init.ndjson").open("rb") as source, p.open("wb") as dest:
            dest.writelines(islice(source, lines))
        return Export().read(p)


def instance(e, name, holes=None, ctor=None):
    tasks = [
        t
        for t in e.tasks
        if e.names[t[2]] == name and (e.names[t[3]] if t[3] >= 0 else None) == ctor
    ]
    if len(tasks) != 1:
        raise ValueError(f"task missing or ambiguous: {name} {ctor}")
    if holes is None:
        holes = [(path, V) for path in EXAMPLES[name]]
    return Instance(e, tasks[0], holes)


def from_json(e, p):
    data = json.loads(Path(p).read_text())
    return [
        instance(
            e,
            r["declaration"],
            [(s["path"], s["ids"]) for s in r["holes"]],
            r.get("constructor"),
        )
        for r in data
    ]


def defaults(e):
    return [instance(e, name) for name in EXAMPLES]


def original_address(p):
    return sum(
        v.index(i) << o
        for i, (_, v), o in zip(p.original, p.holes, p.offsets, strict=True)
    )


def label(p, i):
    tag, num, _, _ = p.e.node(i)
    if tag == 1:
        return "#" + str(num)
    if tag == 3:
        return p.e.names[num]
    if tag == 9:
        pool = p.e.pool
        return str(sum(pool[num + 1 + j] * (10**9) ** j for j in range(pool[num])))
    return "expr" + str(i)
