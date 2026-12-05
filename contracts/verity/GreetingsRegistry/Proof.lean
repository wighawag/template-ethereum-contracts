import GreetingsRegistry.Spec
import SymbolicExec

/-!
# Proofs of the claims in `Spec.lean`

- `emptyMessageReverts` is proved for every state by symbolic execution: the
  body is cut after its first twelve statements (calldata decoding of the
  `string`, then `if (bytes(message).length == 0) revert InvalidMessage(message);`),
  `simp` runs that prefix on an arbitrary state with the lemmas of
  `SymbolicExec.lean`, including the ABI encoding of the error in memory, and
  `exec_append` discards the rest. Checking it takes the kernel about twenty
  seconds.
- The scenario claims are concrete executions, checked by the kernel
  (`decide +kernel`, no compiled code is trusted).
-/

open Compiler.CompilationModel Compiler.CompilationModel.Denote
open Compiler.CompilationModel.SolidityImport
open GreetingsRegistry.Spec ContractProofs.SymbolicExec
namespace GreetingsRegistry.Proof

set_option maxRecDepth 10000
set_option maxHeartbeats 4000000

/-- The body of the function `name`, for a name without parameter list. This is
what `functionBody` returns for such a name, in a form the kernel evaluates
(`functionBody` first checks `name.contains '('`, which it does not reduce). -/
def bodyNamed (name : String) : List Stmt :=
  match greetings.model.functions.filter (·.name == name) with
  | [fn] => fn.body
  | _ => []

theorem body_named {name : String} (h : name.contains '(' = false) :
    functionBody greetings.model name = bodyNamed name := by
  simp only [functionBody, h, bodyNamed]; rfl

theorem setMessage_body : functionBody greetings.model "setMessage" = bodyNamed "setMessage" :=
  body_named (by simp)

theorem messages_body : functionBody greetings.model "messages" = bodyNamed "messages" :=
  body_named (by simp)

def setBody := functionBody greetings.model "setMessage"
/-- ABI decoding of `message`, then `if (bytes(message).length == 0) revert InvalidMessage(message);` -/
def guardCode := setBody.take 12
def restCode := setBody.drop 12

theorem set_parts : setBody = guardCode ++ restCode := (List.take_append_drop _ _).symm

theorem guard_reverts (o : DenoteOracle) (world : Verity.ContractState) (sender timestamp : Nat) :
    execStmtList o greetings.model.fields (frame world sender timestamp (abiString "")) guardCode =
      .revertWithData (invalidMessageData "") := by
  simp only [guardCode, setBody, setMessage_body]
  -- The world as a record of free fields, so its updates reduce.
  cases world
  simp (config := { maxSteps := 2000000 }) [bodyNamed,
    greetings.model, frame, abiString, invalidMessageData, invalidMessageSelector, wordBytes,
    execStmtList, execStmt, evalExpr, evalExprList, lookup_bind_same, lookup_bind_other,
    boolWord, wordNormalize, calldataloadWord, withTransactionContext, loop_zero, loop_succ,
    pure, Except.pure, bind, Except.bind,
    -- memory
    Verity.ContractState.writePhysicalMemoryValue, Verity.ContractState.writePhysicalMemoryWord,
    Verity.ContractState.installPhysicalMemory, DenoteMemory.Memory.slice, List.range_succ,
    DenoteMemory.Memory.readWord_writeWord_at, DenoteMemory.Memory.readWord_writeWord_outside,
    DenoteMemory.wordValue_valueWord, readByte_writeWord_in,
    DenoteMemory.Memory.readByte_writeWord_outside, valueWord_apply, writeWord_writeWord,
    -- the revert of `InvalidMessage(message)`, from memory
    revertMemory_beq, revertMemory_transport, executeByteRevertMemory,
    -- words
    u_add, u_mul, u_sub, u_div, Verity.Core.Uint256.sub, Verity.Core.Uint256.div,
    Verity.Core.Uint256.and, Verity.Core.Uint256.shl, Verity.Core.Uint256.shr,
    Verity.Core.Uint256.modulus, Verity.Core.UINT256_MODULUS, Compiler.Constants.evmModulus,
    Verity.Core.Int256.ofUint256, Verity.Core.Int256.toInt, Verity.Core.Int256.signBit,
    Verity.Core.Int256.modulus,
    -Verity.Core.Uint256.add_comm, -Verity.Core.Uint256.add_assoc,
    -Verity.Core.Uint256.add_left_comm, -Verity.Core.Uint256.ofNat_add,
    -Verity.Core.Uint256.mul_comm, -Verity.Core.Uint256.add_mul,
    -Verity.Core.Uint256.sub_add_cancel_left, -Verity.Contract.eq_of_run_success]
  -- What is left compares the revert bytes, all literals.
  decide

theorem emptyMessageReverts : Spec.emptyMessageReverts := by
  intro o world sender timestamp
  unfold setMessage call
  rw [← setBody, set_parts, exec_append, guard_reverts]

theorem greetingsReadBack : Spec.greetingsReadBack := by
  simp only [Spec.greetingsReadBack, afterAliceThenBob, Spec.setMessage, Spec.messages, call,
    setMessage_body, messages_body]
  decide +kernel

theorem greetingReplaced : Spec.greetingReplaced := by
  simp only [Spec.greetingReplaced, afterAliceThenBob, Spec.setMessage, Spec.messages, call,
    setMessage_body, messages_body]
  decide +kernel


theorem replacingMovesPrior : Spec.replacingMovesPrior := by
  simp only [Spec.replacingMovesPrior, afterAliceThenBob, Spec.setMessage, Spec.messages, call,
    setMessage_body, messages_body]
  decide +kernel

theorem longGreetingReadBack : Spec.longGreetingReadBack := by
  simp only [Spec.longGreetingReadBack, Spec.setMessage, Spec.messages, call,
    setMessage_body, messages_body]
  decide +kernel

end GreetingsRegistry.Proof
