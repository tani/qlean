import Validate
import Gates

namespace QLean.Compiler

-- Constants (including a complemented zero), a mixed timeout case, and
-- counterexamples for incorrect results and malformed wire references.
private def mixed : Check
  | 0 => .reject
  | 1 => .timeout
  | _ => .accept

example : verify 0 (compile 0 (fun _ => .accept)) (fun _ => .accept) = true := by
  decide +kernel
example : verify 2 (compile 2 mixed) mixed = true := by decide +kernel
example : verify 2 (compile 2 mixed) (fun _ => .reject) = false := by decide +kernel
example : verify 1 ⟨[], literal 0, literal 0⟩ mixed = false := by decide +kernel
example : verify 1 ⟨[row false 2 2], literal 0, literal 0⟩ (fun _ => .reject) = false := by
  decide +kernel
example : verify 1 ⟨[row true 2 4], literal 0, literal 0⟩ (fun _ => .reject) = false := by
  decide +kernel
example : verify 1 ⟨[], literal 4, literal 0⟩ (fun _ => .reject) = false := by decide +kernel
example : phaseOps 2 (compile 2 mixed) (input 2 2) = (input 2 2, -1) :=
  ((compile_correct 2 mixed).gates 2 (by decide) false false).2
end QLean.Compiler
