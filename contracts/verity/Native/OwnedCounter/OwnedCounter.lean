import Contracts.Common

/-!
`OwnedCounter`, written directly in Verity (no Solidity source). A counter that
only its owner can change, with Solidity ^0.8-style checked arithmetic: an
overflowing `increment` or an underflowing `decrement` reverts.

`verity_contract` defines both the executable model the proofs in `Proofs.lean`
are about (`Native.OwnedCounter.increment`, ...) and the `CompilationModel`
`Native.OwnedCounter.spec` that `verity-compiler` turns into Yul
(`verity/compile.sh`).
-/

namespace Native

open Verity hiding pure bind
open Verity.EVM.Uint256
open Verity.Stdlib.Math

verity_contract OwnedCounter where
  storage
    owner : Address := slot 0
    count : Uint256 := slot 1

  constructor (initialOwner : Address) := do
    setStorageAddr owner initialOwner

  function increment () : Unit := do
    let sender ← msgSender
    let currentOwner ← getStorageAddr owner
    require (sender == currentOwner) "Caller is not the owner"
    let current ← getStorage count
    let next ← requireSomeUint (safeAdd current 1) "Overflow"
    setStorage count next

  function decrement () : Unit := do
    let sender ← msgSender
    let currentOwner ← getStorageAddr owner
    require (sender == currentOwner) "Caller is not the owner"
    let current ← getStorage count
    let next ← requireSomeUint (safeSub current 1) "Underflow"
    setStorage count next

  function view getCount () : Uint256 := do
    let current ← getStorage count
    return current

  function view getOwner () : Address := do
    let currentOwner ← getStorageAddr owner
    return currentOwner

  function transferOwnership (newOwner : Address) : Unit := do
    let sender ← msgSender
    let currentOwner ← getStorageAddr owner
    require (sender == currentOwner) "Caller is not the owner"
    setStorageAddr owner newOwner

end Native
