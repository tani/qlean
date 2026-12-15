"""Pin the trusted signatures of the pinned Lean 4.36.0 environment.

Only primitive declarations and the inventory are matched. There is no table
of expected answers, proof hashes, or ordinary definition hashes.
"""

import json
from functools import lru_cache
from hashlib import sha256

from qlean.export import BUILTINS, OPS

INVENTORY = "1c7d347a4656d5351bfabfaba910b3b4f25169c04d44a3533037894ca49cc66c"
PRIMITIVES = "aa1dd8410fb0eb4dc996313dc8ef5dbc355259f6823a78192fb4dc28e244e861"


def digest(value):
    return sha256(
        json.dumps(value, ensure_ascii=False, separators=(",", ":")).encode()
    ).hexdigest()


def fingerprints(e):
    names = e.names

    def seq(p):
        return list(e.pool[p + 1 : p + 1 + e.pool[p]])

    @lru_cache(None)
    def lev(i):
        if not i:
            return 0
        t, a, b = e.lv[3 * i : 3 * i + 3]
        if t == 15:
            return digest([t, names[a]])
        return digest([t, lev(a), lev(b)])

    @lru_cache(None)
    def term(i):
        t, a, b, c = e.node(i)
        if t == 1:
            return digest([t, a])
        if t == 2:
            return digest([t, lev(a)])
        if t == 3:
            return digest([t, names[a], list(map(lev, seq(b)))])
        if t in (4, 5, 6):
            return digest([t, term(a), term(b)])
        if t == 7:
            return digest([t, term(a), term(b), term(c)])
        if t == 8:
            return digest([t, names[a], b, term(c)])
        return digest([t, seq(a)])

    inventory = []
    base = []
    for _, _, n, c, _ in e.tasks:
        if c >= 0:
            continue
        (
            _,
            kind,
            ty,
            v,
            ps,
            _,
            np,
            ni,
            nf,
            parent,
            record,
            major,
            prefix,
            k,
            rules,
            op,
        ) = e.de[n * 16 : n * 16 + 16]
        inventory.append([names[n], kind])
        if kind in (2, 3, 4) and names[n] not in OPS + BUILTINS:
            continue
        rs = seq(rules)
        reductions = [[names[a], term(b)] for a, b in zip(rs[::2], rs[1::2])]
        base.append(
            [
                names[n],
                kind,
                list(map(names.__getitem__, seq(ps))),
                term(ty),
                term(v) if v >= 0 else None,
                np,
                ni,
                nf,
                names[parent],
                names[record],
                major,
                prefix,
                k,
                reductions,
                op,
            ]
        )
    return digest(inventory), digest(base)


def verify(e):
    if e.serial != 59979 or len(e.tasks) != 60807:
        raise ValueError(
            "incomplete or different Init export (use --fragment for other environments)"
        )
    inv, base = fingerprints(e)
    if inv != INVENTORY:
        raise ValueError("unexpected declaration inventory")
    if base != PRIMITIVES:
        raise ValueError("trusted primitive signature or rule changed")
