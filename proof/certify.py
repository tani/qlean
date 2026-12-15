"""Produce Lean proof obligations from tests.test_oracle, without evaluating gates."""
import json
from pathlib import Path


def nat(x):
    if type(x) is not int or x < 0:
        raise ValueError("invalid wire or address")
    return x


def emit(i, item):
    if item.get("direct") is not True:
        raise ValueError("rerun make proof with direct Q# checks")
    tape = item["tape"]
    width = nat(tape["inputs"])
    if width > 12 or item["candidates"] != 1 << width:
        raise ValueError("unexpected certificate domain")
    passing = [nat(k) for k in item["passing"]]
    if any(k >= 1 << width for k in passing):
        raise ValueError("invalid accepting address")
    rows = []
    for op, a, b in tape["ops"]:
        if nat(op) > 1:
            raise ValueError("unknown opcode")
        rows.append(f"row {['false','true'][op]} {nat(a)} {nat(b)}")
    ok, limit = nat(tape["ok"]), nat(tape["timeout"])
    print(f"namespace Family{i}")
    print("def circuit : Circuit := ⟨[" + ",\n".join(rows) + f"], literal {ok}, literal {limit}⟩")
    print(f"def reference : Check := fun k => if k ∈ ({passing} : List Nat) then .accept else .reject")
    print(f"theorem certified : Correct {width} circuit reference := by")
    print("  apply (verify_spec ..).mp")
    print("  decide +kernel")
    print(f"theorem gates (k : Nat) (hk : k < 2^{width}) (x y : Bool) :")
    print(f"    judgeOps {width} circuit (input {width} k) x y =")
    print(f"      (input {width} k, x ^^ accepts reference k, y ^^ expired reference k) ∧")
    print(f"    phaseOps {width} circuit (input {width} k) =")
    print(f"      (input {width} k, if reference k = .accept then -1 else 1) :=")
    print("  certified.gates k hk x y")
    print("#print axioms gates")
    print(f"end Family{i}")


if __name__ == "__main__":
    items = json.loads(Path("build/tapes.json").read_text())
    if len(items) != 17 or sum(x["candidates"] for x in items) != 164:
        raise ValueError("expected all 17 families and 164 addresses")
    print("import Validate\nimport Gates\nopen QLean QLean.Compiler\nset_option maxRecDepth 8192\nset_option maxHeartbeats 20000000")
    for i, item in enumerate(items):
        emit(i, item)
