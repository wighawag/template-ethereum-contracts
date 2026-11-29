import GreetingsRegistry.Spec
import Compiler.SolidityImport.Proofs

/-!
# Proofs of the claims in `Spec.lean`

- `emptyMessageReverts` is proved for every state by symbolic execution: the
  body is cut after its first twelve statements (calldata decoding of the
  `string` and the `bytes(message).length == 0` guard), `simp` runs that prefix
  on an arbitrary state, and `exec_append` discards the rest.
- The scenario claims are concrete executions, checked by the kernel
  (`decide +kernel`, no compiled code is trusted).
-/

open Compiler.CompilationModel Compiler.CompilationModel.Denote
open Compiler.CompilationModel.SolidityImport
open GreetingsRegistry.Spec
namespace GreetingsRegistry.Proof

set_option maxRecDepth 10000
set_option maxHeartbeats 4000000

def setBody := functionBody greetings.model "setMessage"
/-- ABI decoding of `message`, then `if (bytes(message).length == 0) revert InvalidMessage();` -/
def guardCode := setBody.take 12
def restCode := setBody.drop 12

theorem set_parts : setBody = guardCode ++ restCode := (List.take_append_drop _ _).symm

theorem guard_reverts (o : DenoteOracle) (world : Verity.ContractState) (sender timestamp : Nat) :
    execStmtList o greetings.model.fields (frame world sender timestamp (abiString "")) guardCode =
      .revertWithData (invalidMessageData o) := by
  simp (config := { decide := true }) [guardCode, setBody, functionBody, functionBody.go,
    greetings.model, frame, abiString, invalidMessageData,
    execStmtList, execStmt, evalExpr, evalExprList, lookup_bind_same, lookup_bind_other,
    boolWord, wordNormalize, calldataloadWord, customErrorBytes, withTransactionContext,
    Verity.ContractState.writePhysicalMemoryValue, Verity.ContractState.writePhysicalMemoryWord,
    Verity.ContractState.installPhysicalMemory]
  all_goals rfl

theorem emptyMessageReverts : Spec.emptyMessageReverts := by
  intro o world sender timestamp
  unfold setMessage call
  rw [← setBody, set_parts, exec_append, guard_reverts]

theorem greetingsReadBack : Spec.greetingsReadBack := by
  unfold Spec.greetingsReadBack
  decide +kernel

theorem greetingReplaced : Spec.greetingReplaced := by
  unfold Spec.greetingReplaced
  decide +kernel

theorem longGreetingReadBack : Spec.longGreetingReadBack := by
  unfold Spec.longGreetingReadBack
  decide +kernel

end GreetingsRegistry.Proof
