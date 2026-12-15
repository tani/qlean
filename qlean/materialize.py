"""Persist edited proof DAGs without changing the shared originals."""

import json
import os
import tempfile
from array import array
from copy import deepcopy
from itertools import islice

from qlean.export import EXPRS

FIELDS = {
    "app": ("fn", "arg"),
    "lam": ("type", "body"),
    "forallE": ("type", "body"),
    "letE": ("type", "value", "body"),
    "proj": (None, None, "struct"),
}


def write_export(source, dest, problems, address, stop=None):
    """Insert copies only along the edited edges; shift later expression IDs.
    Only allow choices whose syntax is already present at declaration time.
    """
    if dest.exists():
        raise FileExistsError(dest)
    records = {}
    wanted = set()
    for p in problems:
        line = p.task[0]
        if line in records:
            raise ValueError("multiple edits of one top-level block")
        records[line] = (p, p.decode(address))
        address >>= p.width
        for path, _ in p.holes:
            i = p.root
            for edge in path:
                wanted.add(i)
                i = p.e.node(i)[" abc".index(edge)]
    saved = {}
    mapping = array("I")
    fresh = 0
    with source.open("rb") as src, tempfile.TemporaryDirectory(dir=dest.parent) as tmp:
        fn = os.path.join(tmp, "recovered.ndjson")
        with open(fn, "wb") as stream:

            def emit(row):
                stream.write(
                    json.dumps(row, separators=(",", ":"), ensure_ascii=False).encode()
                    + b"\n"
                )

            def insert(p, chosen, i, patch):
                nonlocal fresh
                if not patch:
                    return mapping[i]
                if "" in patch:
                    if patch[""] >= len(mapping):
                        raise ValueError("forward reference in recovered syntax")
                    return mapping[patch[""]]
                row = deepcopy(saved[i])
                tag = EXPRS[p.e.ex[5 * i] - 1]
                for j, k in enumerate(FIELDS[tag], 1):
                    if k:
                        child = {
                            s[1:]: v
                            for s, v in patch.items()
                            if s.startswith(" abc"[j])
                        }
                        row[tag][k] = insert(p, chosen, row[tag][k], child)
                row["ie"] = fresh
                emit(row)
                fresh += 1
                return fresh - 1

            for line, b in enumerate(islice(src, stop), 1):
                row = json.loads(b)
                if "ie" in row:
                    i = row["ie"]
                    if i != len(mapping):
                        raise ValueError("unexpected expression numbering")
                    if i in wanted:
                        saved[i] = deepcopy(row)
                    mapping.append(fresh)
                    row["ie"] = fresh
                    fresh += 1
                    tag = next(k for k in row if k != "ie")
                    for k in FIELDS.get(tag, ()):
                        if k:
                            row[tag][k] = mapping[row[tag][k]]
                elif "inductive" in row:
                    block = row["inductive"]
                    for d in block["types"] + block["ctors"] + block["recs"]:
                        d["type"] = mapping[d["type"]]
                        for r in d.get("rules", []):
                            r["rhs"] = mapping[r["rhs"]]
                elif not ("in" in row or "il" in row or "meta" in row):
                    d = next(iter(row.values()))
                    d["type"] = mapping[d["type"]]
                    if "value" in d:
                        d["value"] = mapping[d["value"]]
                if line in records:
                    p, selected = records.pop(line)
                    patch = {h[0]: v for h, v in zip(p.holes, selected, strict=True)}
                    value = insert(p, selected, p.root, patch)
                    if p.task[3] < 0:
                        next(iter(row.values()))["value"] = value
                    else:
                        d = next(
                            v
                            for v in row["inductive"]["recs"]
                            if v["name"] == p.task[2]
                        )
                        r = next(v for v in d["rules"] if v["ctor"] == p.task[3])
                        r["rhs"] = value
                emit(row)
            if records:
                raise ValueError("missing declaration")
        os.link(fn, dest)
