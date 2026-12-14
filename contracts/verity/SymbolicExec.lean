import Compiler.SolidityImport.Proofs

/-!
# Lemmas for running imported code symbolically with `simp`

Contract-independent equations that let `simp` execute an imported function on
an arbitrary state, memory included, with a proof the kernel checks quickly.
`GreetingsRegistry/Proof.lean` shows how they are used.

- **Memory.** Reads of words and bytes through a stack of word writes, and two
  writes at the same offset collapsed into one, so the memory term stays small
  and no read reaches the arbitrary initial memory unless the code reads it.
- **Words.** `Uint256` arithmetic as `Nat` arithmetic modulo `2^256`, so literal
  operands evaluate. Verity marks `Uint256.add_comm` and friends `@[simp]`;
  leave them out (`-Verity.Core.Uint256.add_comm`, ...), they make `simp` loop
  over AC orderings.
- **Loops.** `execForEachLoop`'s own equations are definitional: `simp` applies
  them without a proof term, and the kernel then re-runs the loop by structural
  recursion, which is very slow. `loop_zero` and `loop_succ` are the same
  equations as theorems; give those to `simp` instead of `execForEachLoop`.
- **Reverts with data.** The closed memory-revert transport a custom error with
  a `string` argument compiles to.
-/

open Compiler.CompilationModel Compiler.CompilationModel.Denote
namespace ContractProofs.SymbolicExec

/-! ## Memory -/

theorem readByte_writeWord_in (m : DenoteMemory.Memory) (offset : Nat) (word : DenoteMemory.Word)
    (address : Nat) (h₁ : offset ≤ address) (h₂ : address < offset + 32) :
    (m.writeWord offset word).readByte address = word ⟨address - offset, by omega⟩ := by
  have := DenoteMemory.Memory.readByte_writeWord_at m offset word ⟨address - offset, by omega⟩
  simp only [show offset + (address - offset) = address by omega] at this
  exact this

theorem writeWord_writeWord (m : DenoteMemory.Memory) (offset : Nat) (w₁ w₂ : DenoteMemory.Word) :
    (m.writeWord offset w₁).writeWord offset w₂ = m.writeWord offset w₂ := by
  have hle : m.size ≤ m.size.max (DenoteMemory.expandedLength (offset + 32)) := Nat.le_max_left _ _
  simp only [DenoteMemory.Memory.writeWord, DenoteMemory.Memory.expand, DenoteMemory.Memory.mk.injEq]
  constructor
  · funext a
    split
    · rfl
    · rename_i h
      simp only [DenoteMemory.Memory.readByte, dite_eq_right h]
      split <;> split <;> first | rfl | omega
  · simp only [Nat.max_def]; split <;> (try split) <;> omega

/-- Byte `i` of a stored word, without unfolding `valueWord` itself (which would
hide `wordValue (valueWord v)` from `DenoteMemory.wordValue_valueWord`). -/
theorem valueWord_apply (v : Verity.Core.Uint256) (i : Fin 32) :
    DenoteMemory.valueWord v i = ⟨v.val / 256 ^ (31 - i.val) % 256, Nat.mod_lt _ (by decide)⟩ := rfl

/-! ## Words -/

open Verity.Core in
theorem u_add (a b : Uint256) : a + b = Uint256.ofNat (a.val + b.val) := rfl
open Verity.Core in
theorem u_mul (a b : Uint256) : a * b = Uint256.ofNat (a.val * b.val) := rfl
open Verity.Core in
theorem u_sub (a b : Uint256) : a - b = Uint256.sub a b := rfl
open Verity.Core in
theorem u_div (a b : Uint256) : a / b = Uint256.div a b := rfl

/-! ## Loops -/

theorem loop_zero (v : String) (rb : DenoteState → StmtOutcome) (s : DenoteState) (i : Nat) :
    execForEachLoop v rb s i 0 = .continue s := by
  rw [execForEachLoop]

theorem loop_succ (v : String) (rb : DenoteState → StmtOutcome) (s : DenoteState) (i n : Nat) :
    execForEachLoop v rb s i (n + 1) =
      match rb { s with bindings := bindValue s.bindings v (wordNormalize i) } with
      | .continue next => execForEachLoop v rb next (i + 1) n
      | .stop next => .stop next
      | .return value next => .return value next
      | .revert => .revert
      | .revertWithData data => .revertWithData data := by
  rw [execForEachLoop]; rfl

/-! ## Reverts with data -/

theorem revertMemory_beq :
    (Compiler.ECM.SolidityRevertMemory.module == Compiler.ECM.SolidityRevertMemory.module) = true := by
  rfl

theorem revertMemory_transport :
    Compiler.ECM.SolidityRevertMemory.module.byteTransport = some .revertMemory := rfl

end ContractProofs.SymbolicExec
