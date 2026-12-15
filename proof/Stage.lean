import Gates
import Validate

/- A bounded branching interpreter. σ includes the local environment,
   continuation and heap; each symbolic branch is a predicate on addresses.
   The reference stager expands both branches, even unreachable ones. -/
namespace QLean.Compiler

inductive Step (σ : Type) where
  | halt (ok : Bool)
  | branch (test : Nat → Bool) (yes no : σ)

variable {σ : Type} (step : σ → Step σ)

def check : Nat → σ → Check
  | 0, _, _ => .timeout
  | fuel+1, s, k =>
    match step s with
    | .halt ok => if ok then .accept else .reject
    | .branch b l r => check fuel (if b k then l else r) k

def paths : Nat → σ → (Nat → Bool) → List (Region Nat)
  | 0, _, g => [⟨g, .timeout⟩]
  | fuel+1, s, g =>
    match step s with
    | .halt ok => [⟨g, if ok then .accept else .reject⟩]
    | .branch b l r =>
      paths fuel l (fun k => g k && b k) ++
      paths fuel r (fun k => g k && !b k)

-- Stronger than coverage: collecting any verdict is exactly the incoming
-- guard conjoined with that concrete result, including on exhausted paths.
theorem collect_paths (fuel : Nat) (s : σ) (g : Nat → Bool) (k : Nat) (v : Verdict) :
    collect (paths step fuel s g) k v = (g k && decide (check step fuel s k = v)) := by
  induction fuel generalizing s g with
  | zero => simp [collect, paths, check]; rfl
  | succ fuel ih =>
    rw [paths, check]
    cases h : step s with
    | halt ok => simp [collect]
    | branch b l r =>
      have add (p q : List (Region Nat)) :
          collect (p ++ q) k v = (collect p k v || collect q k v) := by
        simp [collect]
      simp only [add, ih]
      by_cases hb : b k = true <;> simp [hb] <;> rfl

def staged (fuel : Nat) (s : σ) : Check := fun k =>
  let ps := paths step fuel s (fun _ => true)
  if collect ps k .accept then .accept
  else if collect ps k .timeout then .timeout else .reject

theorem staged_eq (fuel : Nat) (s : σ) : staged step fuel s = check step fuel s := by
  funext k
  simp only [staged, collect_paths, Bool.true_and]
  cases check step fuel s k <;> decide

def compileCheck (fuel : Nat) (s : σ) (n : Nat) (candidate : Circuit) :=
  optimize n (staged step fuel s) candidate

theorem check_to_gates (fuel : Nat) (s : σ) (n : Nat) (candidate : Circuit)
    (k : Nat) (hk : k < 2^n) (x y : Bool) :
    let c := compileCheck step fuel s n candidate
    let f := check step fuel s
    judgeOps n c (input n k) x y = (input n k, x ^^ accepts f k, y ^^ expired f k) ∧
    phaseOps n c (input n k) = (input n k, if f k = .accept then -1 else 1) := by
  unfold compileCheck
  rw [staged_eq]
  exact (optimize_correct ..).gates k hk x y

#print axioms check_to_gates
end QLean.Compiler
