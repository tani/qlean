"""Read lean4export 3.1.0 into the six integer columns used by QLean."""

import json
import re
import struct
from array import array
from collections import Counter

BUILTINS = [
    "Nat",
    "Nat.zero",
    "Nat.succ",
    "String",
    "Char",
    "Char.ofNat",
    "List.nil",
    "List.cons",
    "String.ofList",
    "Bool.false",
    "Bool.true",
    "Quot.mk",
    "Int.ofNat",
    "Int.negSucc",
    "HMul.hMul",
]
OPS = [
    "Nat.add",
    "Nat.sub",
    "Nat.mul",
    "Nat.div",
    "Nat.mod",
    "Nat.gcd",
    "Nat.pow",
    "Nat.shiftLeft",
    "Nat.shiftRight",
    "Nat.land",
    "Nat.lor",
    "Nat.xor",
    "Nat.beq",
    "Nat.ble",
]
EXPRS = [
    "bvar",
    "sort",
    "const",
    "app",
    "lam",
    "forallE",
    "letE",
    "proj",
    "natVal",
    "strVal",
]
APP = re.compile(
    rb'\{"app":\{"arg":(0|[1-9][0-9]*),"fn":(0|[1-9][0-9]*)\},"ie":(0|[1-9][0-9]*)\}\r?\n?'
)


def require(ok, msg="malformed record"):
    if not ok:
        raise ValueError(msg)


def obj(pairs):
    d = dict(pairs)
    require(len(pairs) == len(d), "duplicate JSON key")
    return d


def num(i, size=2**31):
    require(type(i) is int and 0 <= i < size, f"invalid index or number {i!r}")
    return i


def flag(x):
    require(type(x) is bool)
    return int(x)


def string(s):
    require(type(s) is str)
    s.encode()
    return s


def shape(d, fields):
    require(type(d) is dict and d.keys() == set(fields.split()), f"expected {fields}")


def nums(xs):
    require(type(xs) is list)
    return [num(x) for x in xs]


class Export:
    def __init__(self, *, masks=True):
        self.masks = masks
        self.names = [""]
        self.symbols = {}
        self.ex = array("i")
        self.de = array("i", [0] * 16)
        self.lv = array("i", [0] * 3)
        self.pool = array("i", [0])
        self.tasks = []
        self.counts = Counter()
        self.serial = 0
        self.line = 0

    def seq(self, xs):
        if not xs:
            return 0
        i = len(self.pool)
        self.pool.append(len(xs))
        self.pool.extend(xs)
        return i

    def name(self, i):
        require(num(i, len(self.names)) != 0, "anonymous constant")
        return i

    def expr(self, i):
        return num(i, len(self.ex) // 5)

    def level(self, i):
        return num(i, len(self.lv) // 3)

    def node(self, i):
        return self.ex[5 * i : 5 * i + 4]

    def expression(self, k, o):
        x = y = z = m = 0
        e = self.expr
        if k == "bvar":
            x = num(o)
            if self.masks:
                m = (1 << x) if x < 30 else -1
        elif k == "sort":
            x = self.level(o)
        elif k == "const":
            shape(o, "name us")
            x = self.name(o["name"])
            y = self.seq([self.level(j) for j in nums(o["us"])])
        elif k == "app":
            shape(o, "fn arg")
            x, y = e(o["fn"]), e(o["arg"])
            if self.masks:
                m = self.ex[5 * x + 4] | self.ex[5 * y + 4]
        elif k in ("lam", "forallE", "letE"):
            num(o["name"], len(self.names))
            x = e(o["type"])
            if k == "letE":
                shape(o, "name type body value nondep")
                flag(o["nondep"])
                y, z = e(o["value"]), e(o["body"])
                if self.masks:
                    m = (
                        self.ex[5 * x + 4]
                        | self.ex[5 * y + 4]
                        | (self.ex[5 * z + 4] >> 1)
                    )
            else:
                shape(o, "name type body binderInfo")
                require(
                    o["binderInfo"]
                    in ("default", "implicit", "strictImplicit", "instImplicit")
                )
                y = e(o["body"])
                if self.masks:
                    m = self.ex[5 * x + 4] | (self.ex[5 * y + 4] >> 1)
        elif k == "proj":
            shape(o, "typeName idx struct")
            x, y, z = self.name(o["typeName"]), num(o["idx"]), e(o["struct"])
            if self.masks:
                m = self.ex[5 * z + 4]
        elif k == "natVal":
            require(re.fullmatch("[0-9]+", string(o)) is not None)
            x = self.seq(
                [int(o[i : i + 9]) for i in range(len(o) % 9, len(o), 9)][::-1]
                + ([int(o[: len(o) % 9])] if len(o) % 9 else [])
            )
        elif k == "strVal":
            x = self.seq(list(map(ord, string(o))))
        else:
            raise ValueError("expression " + k)
        self.ex.extend((EXPRS.index(k) + 1, x, y, z, m))

    def signature(
        self,
        d,
        kind,
        *,
        np=0,
        ni=0,
        nf=0,
        parent=0,
        record=0,
        major=0,
        prefix=0,
        k=0,
        rules=0,
    ):
        n = self.name(d["name"])
        ty = self.expr(d["type"])
        ps = [self.name(i) for i in nums(d["levelParams"])]
        require(
            not self.de[16 * n] and len(set(ps)) == len(ps),
            "duplicate declaration or parameter",
        )
        require(not flag(d.get("isUnsafe", False)), "unsafe")
        value = -1
        height = 0
        if kind in (2, 3, 4):
            require(n in nums(d["all"]))
            value = self.expr(d["value"])
        if kind == 2:
            require(d["safety"] == "safe")
            hint = d["hints"]
            if hint == "opaque":
                height = 1
            elif hint == "abbrev":
                height = 2147483647
            else:
                shape(hint, "regular")
                height = 1 + num(hint["regular"], 2147483646)
        op = OPS.index(self.names[n]) + 1 if self.names[n] in OPS else 0
        self.tasks.append((self.line, self.serial, n, -1, -1))
        self.serial += 1
        self.de[16 * n : 16 * n + 16] = array(
            "i",
            [
                self.serial,
                kind,
                ty,
                value,
                self.seq(ps),
                height,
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
            ],
        )
        return n

    def telescope(self, i, count):
        for _ in range(count):
            t, _, i, _ = self.node(i)
            require(t == 6, "short telescope")
        require(self.ex[i * 5] != 6, "long telescope")
        return i

    def block(self, o):
        shape(o, "types ctors recs")
        ts, cs, rs = o["types"], o["ctors"], o["recs"]
        ids = [self.name(t["name"]) for t in ts]
        extra = sum(num(t["numNested"]) for t in ts)
        require(ids and len(rs) == len(ts) + extra)
        require(
            [self.name(c["name"]) for c in cs]
            == [n for t in ts for n in nums(t["ctors"])]
        )
        for t in ts:
            shape(
                t,
                "all ctors isRec isReflexive isUnsafe levelParams name numIndices numNested numParams type",
            )
            require(nums(t["all"]) == ids)
            np, ni = num(t["numParams"]), num(t["numIndices"])
            ct = t["ctors"]
            record = ct[0] if len(ct) == 1 and ni == 0 else 0
            flag(t["isReflexive"])
            self.signature(t, 5, np=np, ni=ni, record=record, k=flag(t["isRec"]))
            require(
                self.ex[self.telescope(t["type"], np + ni) * 5] == 2, "inductive result"
            )
        for c in cs:
            shape(c, "cidx induct isUnsafe levelParams name numFields numParams type")
            p = self.name(c["induct"])
            t = ts[ids.index(p)]
            np, nf = num(c["numParams"]), num(c["numFields"])
            require(
                np == t["numParams"]
                and c["levelParams"] == t["levelParams"]
                and t["ctors"][num(c["cidx"])] == c["name"],
                "constructor metadata",
            )
            self.signature(c, 6, np=np, nf=nf, parent=p)
            i = self.telescope(c["type"], np + nf)
            args = []
            while self.ex[5 * i] == 4:
                _, i, a, _ = self.node(i)
                args.append(a)
            tag, x, y, _ = self.node(i)
            require(
                tag == 3 and x == p and len(args) == np + t["numIndices"],
                "constructor result",
            )
            require(self.pool[y] == len(c["levelParams"]))
            for j, a in enumerate(c["levelParams"]):
                u = self.pool[y + j + 1]
                require(list(self.lv[3 * u : 3 * u + 2]) == [15, a])
            for j, a in enumerate(args[::-1][:np]):
                require(
                    list(self.node(a)[:2]) == [1, np + nf - 1 - j],
                    "nonuniform parameter",
                )
        jobs = []
        for r in rs:
            shape(
                r,
                "all isUnsafe k levelParams name numIndices numMinors numMotives numParams rules type",
            )
            require(nums(r["all"]) == ids)
            np, ni = num(r["numParams"]), num(r["numIndices"])
            pref = np + num(r["numMotives"]) + num(r["numMinors"])
            rules = []
            for rule in r["rules"]:
                shape(rule, "ctor nfields rhs")
                a = self.name(rule["ctor"])
                require(
                    self.de[16 * a + 1] == 6
                    and num(rule["nfields"]) == self.de[16 * a + 8]
                )
                rules.extend([a, self.expr(rule["rhs"])])
                jobs.append((r["name"], a, rule["rhs"]))
            if flag(r["k"]):
                require(len(rules) == 2 and self.de[16 * rules[0] + 8] == 0)
            if not extra:
                t = next(
                    t
                    for t in ts
                    if self.names[t["name"]] + ".rec" == self.names[r["name"]]
                )
                require(
                    t["ctors"] == rules[::2]
                    and np == t["numParams"]
                    and ni == t["numIndices"]
                    and r["numMotives"] == len(ts)
                    and r["numMinors"] == len(cs),
                    "recursor shape",
                )
            self.signature(
                r,
                7,
                np=np,
                ni=ni,
                major=pref + ni,
                prefix=pref,
                k=int(r["k"]),
                rules=self.seq(rules),
            )
            self.telescope(r["type"], pref + ni + 1)
        for job in jobs:
            self.tasks.append((self.line, self.serial, *job))
        self.counts.update(types=len(ts), ctors=len(cs), recs=len(rs), rules=len(jobs))

    def row(self, d):
        if self.line == 1:
            shape(d, "meta")
            require(d["meta"]["format"]["version"] == "3.1.0", "export version")
            return
        if len(d) == 2:
            (key,) = d.keys() & {"in", "il", "ie"}
            i = num(d.pop(key))
            k, o = next(iter(d.items()))
            if key == "ie":
                require(i * 5 == len(self.ex), "expression numbering")
                self.expression(k, o)
            elif key == "il":
                require(i * 3 == len(self.lv), "universe numbering")
                if k == "param":
                    self.lv.extend((15, self.name(o), 0))
                elif k == "succ":
                    self.lv.extend((16, self.level(o), 0))
                elif k in ("max", "imax"):
                    a, b = nums(o)
                    self.lv.extend(
                        (17 if k == "max" else 18, self.level(a), self.level(b))
                    )
                else:
                    raise ValueError("universe")
            else:
                require(i == len(self.names), "name numbering")
                p = num(o["pre"], i)
                if k == "str":
                    shape(o, "pre str")
                    s = string(o["str"])
                    if not s or "." in s or "#" in s:
                        s = "#" + json.dumps(s)
                else:
                    require(k == "num")
                    shape(o, "pre i")
                    s = "#" + str(num(o["i"], 2**64))
                name = (self.names[p] + "." if p else "") + s
                require(name not in self.symbols, "duplicate name")
                self.symbols[name] = i
                self.names.append(name)
                self.de.extend([0] * 16)
            return
        ((k, o),) = d.items()
        self.counts[k] += 1
        if k == "inductive":
            self.block(o)
        elif k == "quot":
            shape(o, "kind levelParams name type")
            pos = ["type", "ctor", "lift", "ind"].index(o["kind"])
            require(
                self.names[self.name(o["name"])]
                == ["Quot", "Quot.mk", "Quot.lift", "Quot.ind"][pos]
            )
            require(len(o["levelParams"]) == 1 + (pos == 2))
            self.signature(o, 8 + pos)
        else:
            shape(
                o,
                {
                    "def": "all hints levelParams name safety type value",
                    "thm": "all levelParams name type value",
                    "opaque": "all isUnsafe levelParams name type value",
                    "axiom": "isUnsafe levelParams name type",
                }[k],
            )
            self.signature(o, {"axiom": 1, "def": 2, "opaque": 3, "thm": 4}[k])

    def read(self, path):
        with open(path, "rb") as f:
            for self.line, line in enumerate(f, 1):
                row = APP.fullmatch(line)
                if row and self.line > 1:
                    a, b, i = map(int, row.groups())
                    require(5 * i == len(self.ex) and a < i and b < i, "app reference")
                    self.ex.extend(
                        (
                            4,
                            b,
                            a,
                            0,
                            (self.ex[5 * b + 4] | self.ex[5 * a + 4])
                            if self.masks
                            else 0,
                        )
                    )
                else:
                    self.row(json.loads(line.decode(), object_pairs_hook=obj))
        require(self.tasks, "empty export")
        require(
            max(len(self.ex), len(self.de), len(self.lv), len(self.pool)) < 2**31,
            "column too large",
        )
        self.db = [
            self.ex,
            self.de,
            self.lv,
            self.pool,
            array("i", [self.symbols.get(s, 0) for s in BUILTINS]),
        ]
        return self

    def write(self, f):
        for col in self.db + [array("i", (x for task in self.tasks for x in task))]:
            f.write(struct.pack("=I", len(col)))
            col.tofile(f)
