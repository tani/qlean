import Compiler

/- Basis semantics of the X, CNOT and CCNOT sequences in src/Oracle.qs.
   Reversal of the primitive list implements the adjoint. -/
namespace QLean.Compiler

inductive Op where
  | x (d : Nat)
  | cx (a d : Nat)
  | ccx (a b d : Nat)

def act : Op → State → State
  | .x d, s => put d (!s d) s
  | .cx a d, s => put d (s d ^^ s a) s
  | .ccx a b d, s => put d (s d ^^ (s a && s b)) s

def run (ops : List Op) (s : State) := ops.foldl (fun r op => act op r) s

theorem seq (p q : List Op) (s : State) : run (p ++ q) s = run q (run p s) := by
  simp [run]

def flip (a : Lit) := if a.neg then [Op.x a.idx] else []
def read (a : Lit) (i : Nat) :=
  (if a.neg then [Op.x i] else []) ++ (if a.idx = 0 then [] else [Op.cx a.idx i])

def expand (i : Nat) (g : Gate) : List Op :=
  if g.isXor then read g.a i ++ read g.b i
  else
    let u := flip g.a ++ flip g.b
    u ++ [.ccx g.a.idx g.b.idx i] ++ u.reverse

theorem read_eq (a : Lit) (i : Nat) (s : State) (z : s 0 = false) (h : a.idx < i) :
    run (read a i) s = put i (s i ^^ a.get s) s := by
  have ne := Nat.ne_of_gt h
  funext j
  by_cases w : i = j <;>
  by_cases e : a.idx = 0 <;> cases hn : a.neg <;>
    simp [run, read, hn, e, act, put, Lit.get, z, ne, w] <;>
    grind

theorem expand_eq (i : Nat) (g : Gate) (s : State) (z : s 0 = false)
    (h : Fresh i g) (ne : g.a.idx ≠ g.b.idx) :
    run (expand i g) s = gate i g s := by
  have ha := Nat.ne_of_gt h.1
  have hb := Nat.ne_of_gt h.2
  have hi : i ≠ 0 := by have := h.1; omega
  cases hx : g.isXor
  · funext j
    by_cases a : i = j
    · subst j
      cases h₁ : g.a.neg <;> cases h₂ : g.b.neg <;>
        simp [expand, hx, flip, h₁, h₂, run, act, put, gate, Gate.value,
          Lit.get, ha, hb, Ne.symm ha, Ne.symm hb, ne, Ne.symm ne]
    · cases h₁ : g.a.neg <;> cases h₂ : g.b.neg <;>
        simp [expand, hx, flip, h₁, h₂, run, act, put, gate, a,
          ha, hb, Ne.symm ha, Ne.symm hb, ne, Ne.symm ne] <;>
        grind
  · simp only [expand, hx, ite_true, seq, read_eq _ _ _ z h.1]
    rw [read_eq _ _ _ (by simp [put, hi, z]) h.2]
    funext j
    simp [put, gate, Gate.value, hx, Lit.get, hb]
    grind

def legal : Op → Prop
  | .x _ => True
  | .cx a d => d ≠ a
  | .ccx a b d => d ≠ a ∧ d ≠ b ∧ a ≠ b

theorem undo (o : Op) (s : State) (h : legal o) : act o (act o s) = s := by
  funext j
  cases o with
  | x d => simp [act, put]; grind
  | cx a d => simp [legal] at h; simp [act, put, h]; grind
  | ccx a b d => simp [legal] at h; simp [act, put, h.1, h.2.1]; grind

def Legal (p : List Op) := ∀ op ∈ p, legal op

theorem reverse (p : List Op) (s : State) (h : Legal p) :
    run p.reverse (run p s) = s := by
  induction p generalizing s with
  | nil => rfl
  | cons o p ih =>
    rw [List.reverse_cons, seq]
    change act o (run p.reverse (run p (act o s))) = s
    rw [ih _ (fun op m => h op (by simp [m])), undo o s (h o (by simp))]

theorem legal_expand {i g} (h : Fresh i g) (ne : g.a.idx ≠ g.b.idx) :
    Legal (expand i g) := by
  have ha := Nat.ne_of_gt h.1
  have hb := Nat.ne_of_gt h.2
  intro op m
  cases hx : g.isXor
  · cases h₁ : g.a.neg <;> cases h₂ : g.b.neg <;>
      simp [expand, hx, flip, h₁, h₂] at m <;> grind [legal]
  · have lr (l : Lit) (hl : l.idx < i) : Legal (read l i) := by
      intro o ho
      by_cases hz : l.idx = 0 <;> cases hn : l.neg <;>
        simp [read, hz, hn] at ho <;> grind [legal]
    simp [expand, hx] at m
    exact m.elim (lr _ h.1 op) (lr _ h.2 op)

def lower : Nat → List Gate → List Op
  | _, [] => []
  | i, g :: gs => expand i g ++ lower (i+1) gs

theorem lowering {i gs} (h : Valid i gs) (s : State) (z : s 0 = false) :
    Legal (lower i gs) ∧ run (lower i gs) s = forward i gs s ∧ forward i gs s 0 = false := by
  induction gs generalizing i s with
  | nil => exact ⟨by simp [Legal, lower], rfl, z⟩
  | cons g gs ih =>
    have hi : i ≠ 0 := by have := h.1.1; omega
    obtain ⟨l,e,u⟩ := ih h.2.2 (gate i g s) (by simp [gate, put, hi, z])
    rw [lower, seq, expand_eq _ _ _ z h.1 h.2.1, e, forward]
    refine ⟨?_, rfl, u⟩
    intro o ho
    exact (List.mem_append.mp ho).elim (legal_expand h.1 h.2.1 o) (l o)

-- The two external flags live outside the register. ReadLiteral skips
-- CNOT for the constant wire. Z multiplies a basis amplitude by sign.
def flag (a : Lit) (s : State) (x : Bool) :=
  (x ^^ a.neg) ^^ (if a.idx = 0 then false else s a.idx)

theorem flag_eq (a : Lit) (s : State) (x : Bool) (z : s 0 = false) :
    flag a s x = (x ^^ a.get s) := by
  by_cases h : a.idx = 0 <;> simp [flag, Lit.get, h, z, Bool.xor_comm a.neg]

def judgeOps (n : Nat) (c : Circuit) (s : State) (x y : Bool) :=
  let ops := lower (n+1) c.code
  let r := run ops s
  (run ops.reverse r, flag c.ok r x, flag c.limit r y)

def phaseOps (n : Nat) (c : Circuit) (s : State) :=
  let ops := lower (n+1) c.code ++ flip c.ok
  let r := run ops s
  (run ops.reverse r, sign (r c.ok.idx))

theorem Correct.gates {n c f} (h : Correct n c f) (k : Nat) (hk : k < 2^n) (x y : Bool) :
    judgeOps n c (input n k) x y = (input n k, x ^^ accepts f k, y ^^ expired f k) ∧
    phaseOps n c (input n k) = (input n k, if f k = .accept then -1 else 1) := by
  obtain ⟨l,e,z⟩ := lowering h.valid (input n k) (by simp [input])
  have l' : Legal (lower (n+1) c.code ++ flip c.ok) := by
    intro op m
    rcases List.mem_append.mp m with m|m
    · exact l op m
    · cases hn : c.ok.neg <;> simp [flip, hn] at m
      subst op; trivial
  have flip_eq (r : State) : Compiler.run (flip c.ok) r c.ok.idx = c.ok.get r := by
    cases hn : c.ok.neg <;> simp [flip, hn, Compiler.run, act, put, Lit.get]
  obtain ⟨a,t⟩ := h.outputs k hk
  constructor
  · unfold judgeOps
    dsimp only
    rw [reverse _ _ l, e, flag_eq _ _ _ z, flag_eq _ _ _ z, computes (clean n k), a, t]
  · unfold phaseOps
    dsimp only
    rw [reverse _ _ l', seq, flip_eq, e, computes (clean n k), a]
    simp [sign, accepts]

#print axioms Correct.gates
end QLean.Compiler
