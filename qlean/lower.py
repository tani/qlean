"""Specialize the small classical Q# subset in src/ to a native DAG evaluator.

Tree.qs defines the representation boundary. All other functions are lowered
mechanically. This is not a compiler for arbitrary Q#.
"""

import re
from hashlib import sha256
from pathlib import Path

from qlean import word_lower

TYPES = {
    "Int": "int",
    "Int[]": "int",
    "Int[][]": "const DB&",
    "BigInt": "Big",
    "Bool": "bool",
}
UNARY = {"Force": 0, "Whnf": 1, "Reduce": 2, "TypeOf": 3, "Height": 4}
BINARY = {"InferLive": 0, "Equal": 1, "Quick": 2}


def functions():
    for path in sorted(Path("src").glob("*.qs")):
        if path.name in (
            "Tree.qs",
            "Quantum.qs",
            "ALU.qs",
            "Dispatch.qs",
            "Coherent.qs",
            "SearchTerm.qs",
            "Scope.qs",
            "LevelAll.qs",
            "Oracle.qs",
            "Machine.qs",
        ):
            continue
        s = re.sub(r"//[^\n]*", "", path.read_text())
        s = s.split("namespace QLean {", 1)[1].rsplit("}", 1)[0]
        while s.strip():
            m = re.match(r"\s*function (\w+)\(([^)]*)\)\s*:\s*([\w\[\]]+)\s*\{", s)
            if not m:
                raise SyntaxError(s[:100])
            name, args, ret = m.groups()
            end = m.end()
            depth = 1
            while depth:
                depth += (s[end] == "{") - (s[end] == "}")
                end += 1
            body = s[m.end() : end - 1]
            s = s[end:]
            params = [
                tuple(map(str.strip, a.split(":")))
                for a in args.split(",")
                if a.strip()
            ]
            yield name, params, TYPES[ret], body


def emit():
    # Tree.qs is the one manually specialized representation boundary.
    if (
        sha256(Path("src/Tree.qs").read_bytes().replace(b"\r\n", b"\n")).hexdigest()
        != "a34a474bf7896ae495ed818c9b2aaf1ffec97bb588a6e6176dce246f107ffe70"
    ):
        raise ValueError(
            "Tree.qs changed: review the native tree primitives before updating this guard"
        )
    decls = []
    defs = []
    for name, params, ret, body in functions():
        args = ", ".join(TYPES[t] + " " + a for a, t in params)
        sig = f"{ret} {name}({args})"
        decls.append(sig + ";")
        gates = word_lower.lower(body)
        for old, new in [
            ("<<<", "<<"),
            (">>>", ">>"),
            ("&&&", "&"),
            ("|||", "|"),
            ("^^^", "^"),
        ]:
            body = body.replace(old, new)
        body = re.sub(r"\b(\d+)L\b", r"Big(\1)", body)
        body = re.sub(r"\blet r = a%b;", r"Big r = a%b;", body)
        body = re.sub(r"\b(let|mutable) ", r"auto ", body)
        body = (
            re.sub(r"\bset ", r"", body)
            .replace("elif (", "else if (")
            .replace('fail "', 'throw "')
        )
        body = "\n#ifdef QLEAN_WORDS\n" + gates + "#else\n" + body + "\n#endif\n"
        if name == "Rule":
            body = (
                "\n#ifdef QLEAN_QUANTUM\n    return QuantumRule(page,a,b);\n#else\n"
                + body
                + "\n#endif\n"
            )
        if name == "HeadMatch":
            body = (
                "\n#ifdef QLEAN_QUANTUM\n    return QuantumHeads(t,a,n,u,b,m);\n#else\n"
                + body
                + "\n#endif\n"
            )
        if name == "UEq":
            # The quantum build has no classical UEq branch.
            body = (
                "\n#ifdef QLEAN_QUANTUM\n    return QuantumEqual(x,y);\n#else\n"
                + body
                + "\n#endif\n"
            )
        if name in UNARY or name in BINARY:
            call = "impl" + name + "(" + ",".join(a for a, _ in params) + ")"
            defs.append(sig.replace(name, "impl" + name, 1) + " {" + body + "}")
            x = params[-1][0]
            if name in UNARY:
                j = UNARY[name]
                body = f"""
    if ({x}==0) return {call};
    int old=arena.nodes[{x}].memo[{j}];
    if (old>=0) return old;
    int ans={call};
    arena.nodes[{x}].memo[{j}]=ans;
    return ans;
"""
            else:
                y = params[-2][0]
                j = BINARY[name]
                body = f"""
    auto key=(uint64_t({y})<<32)|unsigned({x});
    auto &table=arena.tables[{j}];
    auto it=table.find(key);
    if (it!=table.end()) return it->second;
    if (table.size()>4000000) throw "memo budget";
    auto ans={call};
    table.emplace(key,ans);
    return ans;
"""
        defs.append(sig + " {" + body + "}")
    print("\n".join(decls + defs))


if __name__ == "__main__":
    emit()
