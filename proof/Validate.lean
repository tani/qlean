import Compiler

namespace QLean.Compiler

def validB : Nat → List Gate → Bool
  | _, [] => true
  | i, g :: gs =>
    decide (g.a.idx < i) && decide (g.b.idx < i) &&
    decide (g.a.idx ≠ g.b.idx) && validB (i+1) gs

theorem validB_spec (i : Nat) (gs : List Gate) : validB i gs = true ↔ Valid i gs := by
  induction gs generalizing i with
  | nil => simp [validB, Valid]
  | cons g gs ih => simp [Valid, Fresh, validB, ih, and_assoc]

def compareAt (n : Nat) (c : Circuit) (f : Check) (k : Nat) : Bool :=
  let s := eval (n+1) c.code (input n k)
  decide (c.ok.get s = accepts f k) && decide (c.limit.get s = expired f k)

def verify (n : Nat) (c : Circuit) (f : Check) : Bool :=
  validB (n+1) c.code &&
  decide (c.ok.idx < n+1+c.code.length) &&
  decide (c.limit.idx < n+1+c.code.length) &&
  (List.range (2^n)).all (compareAt n c f)

theorem verify_spec (n : Nat) (c : Circuit) (f : Check) :
    verify n c f = true ↔ Correct n c f := by
  simp only [verify, Bool.and_eq_true, validB_spec, decide_eq_true_eq,
    List.all_eq_true, List.mem_range, compareAt]
  constructor
  · rintro ⟨⟨⟨v,a⟩,t⟩,h⟩
    exact ⟨v,a,t,h⟩
  · intro h
    exact ⟨⟨⟨h.valid,h.okBound⟩,h.limitBound⟩,h.outputs⟩

-- An untrusted optimizer can change sharing, order and even gate count.
def optimize (n : Nat) (f : Check) (candidate : Circuit) : Circuit :=
  if verify n candidate f then candidate else compile n f

theorem optimize_correct (n : Nat) (f : Check) (candidate : Circuit) :
    Correct n (optimize n f candidate) f := by
  unfold optimize
  split
  · exact (verify_spec ..).mp ‹_›
  · exact compile_correct n f

def literal (v : Nat) : Lit := ⟨v/2, v%2 == 1⟩
def row (op : Bool) (a b : Nat) : Gate := ⟨op, literal a, literal b⟩

#print axioms verify_spec
#print axioms optimize_correct
end QLean.Compiler
