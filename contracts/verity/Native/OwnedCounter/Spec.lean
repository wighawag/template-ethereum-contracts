import Verity.Stdlib.Math
import Native.OwnedCounter.OwnedCounter

/-!
# What `OwnedCounter` must do

Each claim is a `Prop` over every contract state `s` (storage, sender, ...);
`Proofs.lean` proves them. A call is `(f).run s`: `success value s'` with the
new state, or `revert message s'`. Storage: `owner` is the address at slot 0
(`s.storageAddr 0`), `count` the word at slot 1 (`s.storage 1`).

These are claims about the Lean definitions, which are the source. That the
compiled Yul behaves like them is Verity's compiler-correctness theorem, for
the fragment this contract stays in; see `verity/README.md` for what remains
trusted (solc's Yul-to-bytecode step, and the `assumed` entries of the trust
report).
-/

open Verity
open Verity.EVM.Uint256
open Verity.Stdlib.Math (MAX_UINT256)
namespace Native.OwnedCounter.Spec

/-- The owner may increment while it does not overflow: `count` becomes
`count + 1` and nothing else changes. -/
def incrementByOwner : Prop :=
  ∀ s : ContractState, s.sender = s.storageAddr 0 → (s.storage 1 : Nat) < MAX_UINT256 →
    increment.run s = .success () (s.writeSlot 1 (s.storage 1 + 1))

/-- At `2^256 - 1`, `increment` reverts with `"Overflow"`, the state untouched. -/
def incrementOverflowReverts : Prop :=
  ∀ s : ContractState, s.sender = s.storageAddr 0 → (s.storage 1 : Nat) = MAX_UINT256 →
    increment.run s = .revert "Overflow" s

/-- The owner may decrement above zero: `count` becomes `count - 1`. -/
def decrementByOwner : Prop :=
  ∀ s : ContractState, s.sender = s.storageAddr 0 → 0 < (s.storage 1 : Nat) →
    decrement.run s = .success () (s.writeSlot 1 (s.storage 1 - 1))

/-- At zero, `decrement` reverts with `"Underflow"`, the state untouched. -/
def decrementUnderflowReverts : Prop :=
  ∀ s : ContractState, s.sender = s.storageAddr 0 → (s.storage 1 : Nat) = 0 →
    decrement.run s = .revert "Underflow" s

/-- The owner may hand ownership to any address. -/
def transferByOwner : Prop :=
  ∀ (s : ContractState) (newOwner : Address), s.sender = s.storageAddr 0 →
    (transferOwnership newOwner).run s = .success () (s.writeAddrSlot 0 newOwner)

/-- Anyone else is rejected by every state-changing function, with the state
untouched: only the owner can change the count or the owner. -/
def onlyOwner : Prop :=
  ∀ s : ContractState, s.sender ≠ s.storageAddr 0 →
    increment.run s = .revert "Caller is not the owner" s ∧
    decrement.run s = .revert "Caller is not the owner" s ∧
    ∀ newOwner, (transferOwnership newOwner).run s = .revert "Caller is not the owner" s

/-- The getters return storage and change nothing. -/
def getters : Prop :=
  ∀ s : ContractState,
    getCount.run s = .success (s.storage 1) s ∧ getOwner.run s = .success (s.storageAddr 0) s

/-- The constructor stores its argument as the owner, and nothing else. -/
def constructorSetsOwner : Prop :=
  ∀ (s : ContractState) (initialOwner : Address),
    (setStorageAddr owner initialOwner).run s = .success () (s.writeAddrSlot 0 initialOwner)

end Native.OwnedCounter.Spec
