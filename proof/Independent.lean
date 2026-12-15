import Lean
open Lean

namespace CrossCheck

-- Use the *actual* imported value, not term quotations produced by the stager.
def replaceAt (x : Expr) (path : List Char) (v : Nat) : Except String Expr := do
  match x, path with
  | .mdata m e, p => return .mdata m (← replaceAt e p v)
  | .bvar _, [] => return .bvar v
  | .app f a, 'a' :: p => return .app (← replaceAt f p v) a
  | .app f a, 'b' :: p => return .app f (← replaceAt a p v)
  | .lam n a b i, 'b' :: p => return .lam n a (← replaceAt b p v) i
  | .proj n k a, 'c' :: p => return .proj n k (← replaceAt a p v)
  | _, _ => throw s!"Unexpected syntax at {path}"

def trial (env : Environment) (ci : ConstantInfo) (v : Expr) : Except String Bool := do
  let n := `QLeanTmp.fresh
  let decl ← match ci with
    | .thmInfo r => pure (Declaration.thmDecl {r with name := n, value := v, all := [n]})
    | .defnInfo r => pure (Declaration.defnDecl {r with name := n, value := v, all := [n]})
    | _ => throw "expected a theorem or definition"
  match env.toKernelEnv.addDeclCore 0 4096 decl none with
  | .ok _ => return true
  | .error (.appTypeMismatch ..) | .error (.declTypeMismatch ..)
  | .error (.exprTypeMismatch ..) | .error (.typeExpected ..)
  | .error (.funExpected ..) | .error (.invalidProj ..)
  | .error (.letTypeMismatch ..) => return false
  | .error (.other s) =>
    if v.hasLooseBVars && s.contains "loose bound variables" then return false
    throw s
  | .error _ => throw "unexpected kernel error"

structure Tape where
  inputs : Nat
  ops : Array (Array Nat)
  ok : Nat
  timeout : Nat
deriving FromJson

structure Example where
  name : String
  paths : List String
  tape : Tape
deriving FromJson

def lit (vs : Array Bool) (c : Nat) : Except String Bool := do
  if h : c / 2 < vs.size then
    return vs[c/2] ^^ (c%2 == 1)
  else throw "non-topological wire"

def evaluate (p : Tape) (address : Nat) : Except String Bool := do
  let mut vs := #[false]
  for i in [:p.inputs] do vs := vs.push (address.testBit i)
  for op in p.ops do
    if op.size != 3 || op[0]! > 1 then throw "bad op"
    let a ← lit vs op[1]!
    let b ← lit vs op[2]!
    vs := vs.push (if op[0]! == 1 then a ^^ b else a && b)
  if ← lit vs p.timeout then throw "unexpected timeout"
  lit vs p.ok

def checkFamily (ex : Example) : Elab.Command.CommandElabM Unit := do
  let name := ex.name.toName
  let paths := ex.paths
  let mut accept : List Nat := []
  if ex.tape.inputs != 2*paths.length then throwError "width mismatch"
  let ci ← getConstInfo name
  let some body := ci.value? (allowOpaque := true) | throwError "no body"
  let env ← getEnv
  let count := 4 ^ paths.length
  for k in [:count] do
    let mut v := body
    let mut j := k
    for path in paths do
      let .ok w := replaceAt v path.toList (j%4) | throwError "could not edit {name} at {path}"
      v := w
      j := j / 4
    let ok ← match trial env ci v with
      | .ok a => pure a
      | .error e => throwError "kernel failure on {name} address {k} {e}"
    let .ok simulated := evaluate ex.tape k | throwError "incomplete oracle"
    unless ok == simulated do throwError "mismatch on {name} address {k}"
    if ok then accept := k :: accept
  logInfo m!"PASS {name} candidates={count} accepted={accept}"

end CrossCheck

run_cmd do
  let raw ← IO.FS.readFile "evidence/tapes.json"
  let .ok js := Json.parse raw | throwError "expected tapes.json"
  let .ok rows := fromJson? (α := Array CrossCheck.Example) js | throwError "bad tapes"
  unless rows.size ≥ 14 do throwError "missing examples"
  let mut total : Nat := 0
  for row in rows[:14] do
    CrossCheck.checkFamily row
    total := total + 2^row.tape.inputs
  unless total == 152 do throwError "missing assignments"
  logInfo m!"TOTAL {total} official kernel verdicts vs staged circuits"
