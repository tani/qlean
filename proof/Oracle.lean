import Std

/- Operational semantics on basis vectors. Integer coefficients suffice for
   the signs: by linearity each input amplitude is multiplied by this sign.
   A tape is a topological list of fresh-target XOR/AND assignments. -/
namespace QLean

abbrev State := Nat → Bool

structure Lit where
  idx : Nat
  neg : Bool

def Lit.get (a : Lit) (s : State) := s a.idx ^^ a.neg

structure Gate where
  isXor : Bool
  a : Lit
  b : Lit

def Gate.value (g : Gate) (s : State) :=
  if g.isXor then g.a.get s ^^ g.b.get s else g.a.get s && g.b.get s

def put (i : Nat) (b : Bool) (s : State) : State :=
  fun j => if i = j then b else s j

def gate (i : Nat) (g : Gate) (s : State) : State :=
  put i (s i ^^ g.value s) s

def Fresh (i : Nat) (g : Gate) := g.a.idx < i ∧ g.b.idx < i

def Ordered : Nat → List Gate → Prop
  | _, [] => True
  | i, g :: gs => Fresh i g ∧ Ordered (i+1) gs

def forward : Nat → List Gate → State → State
  | _, [], s => s
  | i, g :: gs, s => forward (i+1) gs (gate i g s)

def backward : Nat → List Gate → State → State
  | _, [], s => s
  | i, g :: gs, s => gate i g (backward (i+1) gs s)

-- Pure classical evaluation overwrites the destination.
def eval : Nat → List Gate → State → State
  | _, [], s => s
  | i, g :: gs, s => eval (i+1) gs (put i (g.value s) s)

def Clean (i : Nat) (s : State) := ∀ j, i ≤ j → s j = false

theorem self_inverse {i g} (h : Fresh i g) (s : State) :
    gate i g (gate i g s) = s := by
  have ha : i ≠ g.a.idx := (Nat.ne_of_lt h.1).symm
  have hb : i ≠ g.b.idx := (Nat.ne_of_lt h.2).symm
  funext j
  by_cases hij : i = j
  · subst j
    simp [gate, put, Gate.value, Lit.get, ha, hb]
  · simp [gate, put, hij]

theorem restore {i gs} (h : Ordered i gs) (s : State) :
    backward i gs (forward i gs s) = s := by
  induction gs generalizing i s with
  | nil => rfl
  | cons g gs ih =>
    simp only [Ordered] at h
    rw [forward, backward, ih h.2, self_inverse h.1]

theorem computes {i gs} {s : State} (h : Clean i s) :
    forward i gs s = eval i gs s := by
  induction gs generalizing i s with
  | nil => rfl
  | cons g gs ih =>
    rw [forward, eval]
    have e : gate i g s = put i (g.value s) s := by simp [gate, h i (Nat.le_refl i)]
    rw [e]
    apply ih
    intro j hj
    have hn : i ≠ j := by omega
    simp [put, hn, h j (by omega)]

def judgement (i : Nat) (gs : List Gate) (a t : Lit)
    (s : State) (x y : Bool) : State × Bool × Bool :=
  let r := forward i gs s
  (backward i gs r, x ^^ a.get r, y ^^ t.get r)

def sign (b : Bool) : Int := if b then -1 else 1

def phase (i : Nat) (gs : List Gate) (a : Lit) (s : State) : State × Int :=
  let r := forward i gs s
  (backward i gs r, sign (a.get r))

theorem judgement_correct {i gs s} (h : Ordered i gs) (z : Clean i s)
    (a t : Lit) (x y : Bool) :
    judgement i gs a t s x y =
      (s, x ^^ a.get (eval i gs s), y ^^ t.get (eval i gs s)) := by
  unfold judgement
  simp only [restore h]
  rw [computes z]

theorem phase_correct {i gs s} (h : Ordered i gs) (z : Clean i s) (a : Lit) :
    phase i gs a s = (s, sign (a.get (eval i gs s))) := by
  unfold phase
  simp only [restore h]
  rw [computes z]

-- Composition of guarded paths. Missing branches cannot produce a result.
inductive Verdict where
  | accept | reject | timeout
deriving DecidableEq, Repr

structure Region (α : Type) where
  guard : α → Bool
  output : Verdict

def collect {α} (ps : List (Region α)) (x : α) (v : Verdict) : Bool :=
  ps.any fun p => p.guard x && decide (p.output = v)

theorem regions_correct {α} (ps : List (Region α)) (check : α → Verdict)
    (cover : ∀ x, ∃ p ∈ ps, p.guard x = true)
    (path : ∀ p ∈ ps, ∀ x, p.guard x = true → p.output = check x)
    (x : α) (v : Verdict) : collect ps x v = true ↔ check x = v := by
  simp only [collect, List.any_eq_true, Bool.and_eq_true, decide_eq_true_eq]
  constructor
  · rintro ⟨p, hp, hg, hv⟩
    exact (path p hp x hg).symm.trans hv
  · intro hv
    obtain ⟨p,hp,hg⟩ := cover x
    exact ⟨p,hp,hg,(path p hp x hg).trans hv⟩

-- This implication states the two compiler obligations explicitly.
theorem phase_refines {α} {i gs} (h : Ordered i gs) (enc : α → State)
    (z : ∀ x, Clean i (enc x)) (a : Lit)
    (ps : List (Region α)) (check : α → Verdict)
    (cover : ∀ x, ∃ p ∈ ps, p.guard x = true)
    (path : ∀ p ∈ ps, ∀ x, p.guard x = true → p.output = check x)
    (lowering : ∀ x, a.get (eval i gs (enc x)) = collect ps x .accept) (x : α) :
    phase i gs a (enc x) = (enc x, if check x = .accept then -1 else 1) := by
  rw [phase_correct h (z x), lowering]
  simp [sign, regions_correct ps check cover path]

#print axioms judgement_correct
#print axioms phase_correct
#print axioms phase_refines
end QLean
