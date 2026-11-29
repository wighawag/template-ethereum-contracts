import Native.OwnedCounter.Spec
import Verity.Proofs.Stdlib.Math
import Verity.Proofs.Stdlib.Automation

/-! Proofs of `Spec.lean`, by unfolding each function and simplifying. -/

open Verity
open Verity.EVM.Uint256
open Verity.Stdlib.Math
open Verity.Proofs.Stdlib.Math (safeAdd_some safeAdd_none safeSub_some safeSub_none)
namespace Native.OwnedCounter.Proofs

theorem incrementByOwner : Spec.incrementByOwner := by
  intro s hOwner hLt
  verity_unfold increment
  simp [owner, count, hOwner, requireSomeUint, Verity.pure, Pure.pure,
    safeAdd_some (s.storage 1) 1 (by simp only [Verity.Core.Uint256.val_one]; omega)]

theorem incrementOverflowReverts : Spec.incrementOverflowReverts := by
  intro s hOwner hMax
  verity_unfold increment
  simp [owner, count, hOwner, requireSomeUint, Verity.bind, Bind.bind, Verity.requireWith,
    safeAdd_none (s.storage 1) 1 (by simp only [Verity.Core.Uint256.val_one]; omega)]

theorem decrementByOwner : Spec.decrementByOwner := by
  intro s hOwner hPos
  verity_unfold decrement
  simp [owner, count, hOwner, requireSomeUint, Verity.pure, Pure.pure,
    safeSub_some (s.storage 1) 1 (by simp only [Verity.Core.Uint256.val_one]; omega)]

theorem decrementUnderflowReverts : Spec.decrementUnderflowReverts := by
  intro s hOwner hZero
  verity_unfold decrement
  simp [owner, count, hOwner, requireSomeUint, Verity.bind, Bind.bind, Verity.requireWith,
    safeSub_none (s.storage 1) 1 (by simp only [Verity.Core.Uint256.val_one]; omega)]

theorem transferByOwner : Spec.transferByOwner := by
  intro s newOwner hOwner
  verity_unfold transferOwnership
  simp [owner, hOwner]

theorem onlyOwner : Spec.onlyOwner := by
  intro s hNot
  refine ⟨?_, ?_, fun newOwner => ?_⟩
  · verity_unfold increment
    simp [owner, hNot]
  · verity_unfold decrement
    simp [owner, hNot]
  · verity_unfold transferOwnership
    simp [owner, hNot]

theorem getters : Spec.getters := by
  intro s
  constructor
  · verity_unfold getCount
    simp [count]
  · verity_unfold getOwner
    simp [owner]

theorem constructorSetsOwner : Spec.constructorSetsOwner := by
  intro s initialOwner
  simp [setStorageAddr, owner, Contract.run]

end Native.OwnedCounter.Proofs
