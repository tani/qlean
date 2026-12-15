"""Static shape specialization for a closed polymorphic arrow fragment.

No term-variable lookup, application check, binder comparison or final
type comparison is performed by the specializer. Q# does these coherently.
"""

from dataclasses import dataclass


class Outside(Exception):
    """Use the general kernel for a different syntax shape."""


def need(ok):
    if not ok:
        raise Outside


@dataclass
class Plan:
    env: list
    expected: list
    actual: list
    root: int
    tree: list
    atom_bits: int
    width: int
    address_bits: int
    leaves: list

    def trial(self, kernel, pick=-1, rounds=0):
        if not -1 <= pick < len(self.leaves):
            raise ValueError("bad leaf")
        return kernel.TermTrial(
            self.env,
            self.expected,
            self.actual,
            self.root,
            self.tree,
            self.atom_bits,
            self.width,
            self.address_bits,
            self.leaves,
            pick,
            rounds,
        )


def specialize(e, n):
    d = 16 * n
    _, kind, ty, value, params = e.de[d : d + 5]
    need(kind in (2, 3, 4))
    variables = list(e.pool[params + 1 : params + 1 + e.pool[params]])
    binders = []
    while e.ex[value * 5] == 5:
        need(e.ex[ty * 5] == 6 and len(binders) < 10)
        _, u, ty, _ = e.node(ty)
        _, v, value, _ = e.node(value)
        binders.append((u, v))
    need(binders)
    # A type parameter contributes a rank. A domain is a sequence of atom
    # ranks. Non-dependent arrows use de Bruijn indices shifted by their depth.
    w = max(1, len(binders).bit_length())
    ranks = {}

    def atom(i, depth):
        tag, a, _, _ = e.node(i)
        need(tag == 1 and depth - 1 - a in ranks)
        return ranks[depth - 1 - a]

    def arrow(i, depth):
        ids = []
        while e.ex[i * 5] == 6:
            _, a, i, _ = e.node(i)
            ids.append(atom(a, depth))
            depth += 1
            need(len(ids) < 6)
        ids.append(atom(i, depth))
        return sum(x << (j * w) for j, x in enumerate(ids))

    def level(i):
        tag, u, _, _ = e.node(i)
        need(tag == 2)
        if u == 0:
            return 1
        k, p, _ = e.lv[3 * u : 3 * u + 3]
        need(k == 15 and p in variables)
        return 2 + variables.index(p)

    env = []
    expected = []
    actual = []
    for depth, (a, b) in enumerate(binders):
        if e.ex[a * 5] == 2 or e.ex[b * 5] == 2:
            expected.append(level(a))
            actual.append(level(b))
            ranks[depth] = depth + 1
            env.append(0)
        else:
            expected.append(arrow(a, depth))
            actual.append(arrow(b, depth))
            env.append(actual[-1])
    root = arrow(ty, len(binders))
    # For a theorem the final atom must range over Prop, not Sort u.
    if kind == 4:
        need(expected[(root & ((1 << w) - 1)) - 1] == 1)
    tree = []
    leaves = []

    def body(i, depth):
        need(depth <= 8)
        t, a, b, _ = e.node(i)
        if t == 1:
            tree.extend([-1, len(leaves)])
            leaves.append(a)
        else:
            need(t == 4)
            fn = body(a, depth + 1)
            arg = body(b, depth + 1)
            tree.extend([fn, arg])
        need(len(tree) <= 30)
        return len(tree) // 2 - 1

    body(value, 0)
    width = max(w, max(expected + actual + [root]).bit_length())
    bits = max(2, (len(env) - 1).bit_length(), max(leaves).bit_length())
    need(bits <= 8)
    return Plan(env[::-1], expected, actual, root, tree, w, width, bits, leaves)


def plans(e):
    for line, _, n, c, _ in e.tasks:
        if c != -1:
            continue
        try:
            plan = specialize(e, n)
        except Outside:
            continue
        yield line, e.names[n], plan


def check_all(e, kernel):
    checked = []
    for line, name, plan in plans(e):
        if plan.trial(kernel) != 0:
            raise ValueError(
                f"task=coherent line={line} declaration={name} ill-typed telescope"
            )
        checked.append(name)
    print("COHERENT", len(checked), *checked, flush=True)
    return checked
