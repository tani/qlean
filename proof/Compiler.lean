import Oracle

/- Reference compiler for any bounded, three-valued check. Address bits start
   at wire 1, least significant first. Wire 0 supplies both constants.
   No assumptions about path coverage or correctness of lowering. -/
namespace QLean.Compiler

def input (n k : Nat) : State :=
  fun i => if 0 < i ∧ i ≤ n then k.testBit (i-1) else false

theorem clean (n k : Nat) : Clean (n+1) (input n k) := by
  intro j hj
  simp [input, show ¬ j ≤ n by omega]

theorem append (i : Nat) (p q : List Gate) (s : State) :
    eval i (p ++ q) s = eval (i+p.length) q (eval i p s) := by
  induction p generalizing i s with
  | nil => simp [eval]
  | cons g p ih =>
    simp only [List.cons_append, eval, ih, List.length_cons]
    rw [show i+1+p.length = i+(p.length+1) by omega]

theorem keep {i j : Nat} (p : List Gate) (s : State) (h : j < i) :
    eval i p s j = s j := by
  induction p generalizing i s with
  | nil => rfl
  | cons g p ih =>
    rw [eval, ih _ (by omega)]
    simp [put, Nat.ne_of_gt h]

-- Oracle.qs uses two distinct controls, including for negative controls.
def Valid : Nat → List Gate → Prop
  | _, [] => True
  | i, g :: gs => Fresh i g ∧ g.a.idx ≠ g.b.idx ∧ Valid (i+1) gs

theorem ordered {i p} (h : Valid i p) : Ordered i p := by
  induction p generalizing i with
  | nil => trivial
  | cons g p ih => exact ⟨h.1, ih h.2.2⟩

theorem join {i p q} (hp : Valid i p) (hq : Valid (i+p.length) q) :
    Valid i (p ++ q) := by
  induction p generalizing i with
  | nil => simpa using hq
  | cons g p ih =>
    refine ⟨hp.1, hp.2.1, ih hp.2.2 ?_⟩
    rwa [show i+1+p.length = i+(g::p).length by simp; omega]

def mux (b d : Nat) (lo hi : Lit) : List Gate :=
  [⟨false, ⟨b,true⟩, lo⟩, ⟨false, ⟨b,false⟩, hi⟩,
   ⟨true, ⟨d,false⟩, ⟨d+1,false⟩⟩]

theorem mux_value (b d : Nat) (lo hi : Lit) (s : State)
    (hb : b < d) (hh : hi.idx < d) :
    eval d (mux b d lo hi) s (d+2) =
      if s b then hi.get s else lo.get s := by
  simp [mux, eval, Gate.value, Lit.get, put, Nat.ne_of_gt hb, Nat.ne_of_gt hh]
  cases s b <;> simp

structure Bit where
  code : List Gate
  out : Lit

-- Shannon expansion; the two products are disjoint, so XOR implements OR.
def build : Nat → Nat → Nat → (Nat → Bool) → Bit
  | 0, _, _, f => ⟨[], ⟨0, f 0⟩⟩
  | n+1, b, i, f =>
    let l := build n (b+1) i (fun k => f (2*k))
    let h := build n (b+1) (i+l.code.length) (fun k => f (2*k+1))
    let d := i+l.code.length+h.code.length
    ⟨l.code ++ (h.code ++ mux b d l.out h.out), ⟨d+2, false⟩⟩

structure Spec (i : Nat) (p : Bit) : Prop where
  valid : Valid i p.code
  bound : p.out.idx < i + p.code.length
  root : p.out.idx = 0 ∨ i ≤ p.out.idx

theorem layout (n b i : Nat) (f : Nat → Bool) (pos : 0 < b) (gap : b+n ≤ i) :
    Spec i (build n b i f) := by
  induction n generalizing b i f with
  | zero => simp [build]; exact ⟨trivial, by simp; omega, Or.inl rfl⟩
  | succ n ih =>
    let l := build n (b+1) i (fun k => f (2*k))
    let h := build n (b+1) (i+l.code.length) (fun k => f (2*k+1))
    have sl : Spec i l := ih _ _ _ (by omega) (by omega)
    have sh : Spec (i+l.code.length) h := ih _ _ _ (by omega) (by omega)
    have lb := sl.bound
    have hb := sh.bound
    have lr := sl.root
    have hr := sh.root
    let d := i+l.code.length+h.code.length
    change Spec i ⟨l.code ++ (h.code ++ mux b d l.out h.out), ⟨d+2, false⟩⟩
    constructor
    · apply join sl.valid
      apply join sh.valid
      simp [Valid, mux, Fresh, d]
      omega
    · simp [mux, d]; omega
    · exact Or.inr (by dsimp [d]; omega)

def Reads (s : State) (b n k : Nat) : Prop :=
  s 0 = false ∧ ∀ j, j < n → s (b+j) = k.testBit j

theorem tailReads {s b n k i} (r : Reads s b (n+1) k) (gap : b+(n+1) ≤ i)
    (p : List Gate) : Reads (eval i p s) (b+1) n (k/2) := by
  constructor
  · rw [keep p s (by omega), r.1]
  · intro j hj
    rw [keep p s (by omega), show b+1+j = b+j.succ by omega, r.2 _ (by omega),
        Nat.testBit_succ]

theorem value (n b i k : Nat) (f : Nat → Bool) (s : State)
    (pos : 0 < b) (gap : b+n ≤ i) (hk : k < 2^n) (r : Reads s b n k) :
    (build n b i f).out.get (eval i (build n b i f).code s) = f k := by
  induction n generalizing b i k f s with
  | zero =>
    have : k = 0 := by simpa using hk
    simp [build, eval, Lit.get, r.1, this]
  | succ n ih =>
    let l := build n (b+1) i (fun j => f (2*j))
    let m := i+l.code.length
    let h := build n (b+1) m (fun j => f (2*j+1))
    let d := m+h.code.length
    let u := eval i l.code s
    let v := eval m h.code u
    have gm : b+(n+1) ≤ m := by dsimp [m]; omega
    have small : k/2 < 2^n := by rw [Nat.div_lt_iff_lt_mul (by decide), ← Nat.pow_succ]; exact hk
    have lo : l.out.get u = f (2*(k/2)) :=
      ih _ _ _ (fun j => f (2*j)) s (by omega) (by omega) small (tailReads r gap [])
    have hi : h.out.get v = f (2*(k/2)+1) :=
      ih _ _ _ (fun j => f (2*j+1)) u (by omega) (by omega) small (tailReads r gap l.code)
    have lb : l.out.idx < m := (layout n (b+1) i (fun j => f (2*j)) (by omega) (by omega)).bound
    have hb : h.out.idx < d := (layout n (b+1) m (fun j => f (2*j+1)) (by omega) (by omega)).bound
    have lo' : l.out.get v = f (2*(k/2)) := by
      unfold Lit.get at *
      rw [show v l.out.idx = u l.out.idx from keep h.code u lb, lo]
    have bit : v b = decide (k%2 = 1) := by
      unfold v u
      rw [keep _ _ (by omega), keep _ _ (by omega)]
      simpa [Nat.testBit_zero] using r.2 0 (by omega)
    change Lit.get ⟨d+2,false⟩ (eval i (l.code ++ (h.code ++ mux b d l.out h.out)) s) = _
    rw [append, append]
    change (eval d (mux b d l.out h.out) v (d+2) ^^ false) = _
    rw [Bool.xor_false, mux_value _ _ _ _ _ (by unfold d; omega) hb, bit, hi, lo']
    split <;> simp_all only [decide_eq_true_eq] <;> congr 1 <;> omega

structure Circuit where
  code : List Gate
  ok : Lit
  limit : Lit

abbrev Check := Nat → Verdict
def accepts (f : Check) (k : Nat) := decide (f k = .accept)
def expired (f : Check) (k : Nat) := decide (f k = .timeout)

def compile (n : Nat) (f : Check) : Circuit :=
  let a := build n 1 (n+1) (accepts f)
  let t := build n 1 (n+1+a.code.length) (expired f)
  ⟨a.code ++ t.code, a.out, t.out⟩

def agrees (n : Nat) (c : Circuit) (f : Check) (k : Nat) : Prop :=
  let r := eval (n+1) c.code (input n k)
  c.ok.get r = accepts f k ∧ c.limit.get r = expired f k

structure Correct (n : Nat) (c : Circuit) (f : Check) : Prop where
  valid : Valid (n+1) c.code
  okBound : c.ok.idx < n+1+c.code.length
  limitBound : c.limit.idx < n+1+c.code.length
  outputs : ∀ k, k < 2^n → agrees n c f k

theorem compile_correct (n : Nat) (f : Check) : Correct n (compile n f) f := by
  let a := build n 1 (n+1) (accepts f)
  let m := n+1+a.code.length
  let t := build n 1 m (expired f)
  have gap : 1+n ≤ m := by dsimp [m]; omega
  have sa : Spec (n+1) a := layout _ _ _ _ (by omega) (by omega)
  have st : Spec m t := layout _ _ _ _ (by omega) gap
  have ha := sa.bound
  have ht := st.bound
  change Correct n ⟨a.code ++ t.code, a.out, t.out⟩ f
  refine ⟨join sa.valid st.valid, ?_, ?_, ?_⟩
  · simp only [List.length_append]; omega
  · simp only [List.length_append]; omega
  intro k hk
  have r : Reads (input n k) 1 n k := by
    refine ⟨by simp [input], ?_⟩
    intro j hj
    simp [input, show 0 < 1+j by omega, show 1+j ≤ n by omega, show 1+j-1 = j by omega]
  have r' : Reads (eval (n+1) a.code (input n k)) 1 n k := by
    refine ⟨by rw [keep _ _ (by omega), r.1], ?_⟩
    intro j hj
    rw [keep _ _ (by omega), r.2 j hj]
  simp only [agrees, append]
  constructor
  · unfold Lit.get
    rw [keep _ _ ha]
    exact value n 1 (n+1) k (accepts f) _ (by omega) (by omega) hk r
  · exact value n 1 m k (expired f) _ (by omega) gap hk r'

theorem Correct.run {n c f} (h : Correct n c f) (k : Nat) (hk : k < 2^n) (x y : Bool) :
    judgement (n+1) c.code c.ok c.limit (input n k) x y =
      (input n k, x ^^ accepts f k, y ^^ expired f k) ∧
    phase (n+1) c.code c.ok (input n k) =
      (input n k, if f k = .accept then -1 else 1) := by
  obtain ⟨a,t⟩ := h.outputs k hk
  rw [judgement_correct (ordered h.valid) (clean n k),
      phase_correct (ordered h.valid) (clean n k), a, t]
  simp [sign, accepts]

theorem compiler_correct (n : Nat) (f : Check) (k : Nat) (hk : k < 2^n) (x y : Bool) :
    let c := compile n f
    judgement (n+1) c.code c.ok c.limit (input n k) x y =
      (input n k, x ^^ accepts f k, y ^^ expired f k) ∧
    phase (n+1) c.code c.ok (input n k) =
      (input n k, if f k = .accept then -1 else 1) :=
  (compile_correct n f).run k hk x y

#print axioms compiler_correct
end QLean.Compiler
