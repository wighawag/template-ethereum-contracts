import GreetingsRegistry.Import
import Compiler.SolidityImport.Transactions

/-!
# What we claim about `GreetingsRegistry`

Each claim is a `Prop` here; `Proof.lean` proves it. Every claim is about
`greetings.model`, the model `Import.lean` builds from the Solidity source, run
with Verity's execution semantics (`Denote`).

## How a call is run

`setMessage(string)` takes its argument from ABI calldata; `messages(address)`
also reads its argument through the binding named after the Solidity parameter
(the convention of Verity's generated accessors, `runFunction`). `call` sets
both, so the calldata always matches the binding. Calldata here is the list of
32-byte words after the selector (`withTransactionContext`).

## What the claims do not say

- **Hashes.** Mapping slots and Keccak are an explicit `DenoteOracle`. The
  universal claims hold for every oracle; the scenario claims fix one oracle
  (`scenarioOracle`) whose slots do not collide on the inputs used, they are not
  claims about real Keccak.
- **Bytecode.** The claims are about the imported model, not the bytecode
  Hardhat deploys. solc's AST and storage layout and Verity's Solidity-to-model
  translation are trusted (https://veritylang.com/guarantees).
- **`getLastMessages`** is not imported, so nothing is claimed about it.
-/

open Compiler.CompilationModel Compiler.CompilationModel.Denote
open Compiler.CompilationModel.SolidityImport
namespace GreetingsRegistry.Spec

/-! ## Running the model -/

/-- The initial Denote state of a call: the transaction context installed in
`world`, `bindings` for the scalar parameters. -/
def frame (world : Verity.ContractState) (sender timestamp : Nat) (calldata : List Nat)
    (bindings : Denote.Env := []) : DenoteState :=
  { world := withTransactionContext world
      { sender, functionSelector := 0, blockTimestamp := timestamp, args := calldata },
    bindings, errors := greetings.model.errors }

/-- Run the imported function `name`. -/
def call (o : DenoteOracle) (world : Verity.ContractState) (sender timestamp : Nat)
    (name : String) (calldata : List Nat) (bindings : Denote.Env := []) : StmtOutcome :=
  execStmtList o greetings.model.fields (frame world sender timestamp calldata bindings)
    (functionBody greetings.model name)

/-- The storage a successful call leaves, in a fresh transaction frame (memory,
return data and events cleared, persistent storage kept), ready for the next call. -/
def after : StmtOutcome → Option Verity.ContractState
  | .stop s | .return _ s => some (Transactions.beginTransaction s.world)
  | _ => none

/-- The return words of a successful call. -/
def returned : StmtOutcome → Option (List Nat)
  | .stop s => s.observedReturnWords
  | _ => none

/-- The revert data of a reverting call. -/
def revertData : StmtOutcome → Option (List UInt8)
  | .revertWithData d => some d
  | _ => none

/-! ## ABI encoding of a `string` -/

/-- One 32-byte word from up to 32 bytes, left-aligned and zero-padded. -/
def packWord (bytes : List UInt8) : Nat :=
  (List.range 32).foldl (fun word i => word * 256 + ((bytes[i]?).getD 0).toNat) 0

/-- The ABI encoding of `s` as the only argument (or the only return value):
offset `0x20`, length, then the bytes in zero-padded words. -/
def abiString (s : String) : List Nat :=
  let bytes := s.toUTF8.data.toList
  [0x20, bytes.length] ++
    (List.range ((bytes.length + 31) / 32)).map fun i => packWord ((bytes.drop (32 * i)).take 32)

/-- `setMessage(message)` sent by `sender`. -/
def setMessage (o : DenoteOracle) (world : Verity.ContractState) (sender timestamp : Nat)
    (message : String) : StmtOutcome :=
  call o world sender timestamp "setMessage" (abiString message)

/-- `messages(account)`. -/
def messages (o : DenoteOracle) (world : Verity.ContractState) (account : Nat) : StmtOutcome :=
  call o world 0 0 "messages" [account] [("account", account)]

/-! ## Custom errors -/

/-- The selector of `InvalidMessage(string)`, `0xb427cbbb`: the first four bytes
of `keccak256("InvalidMessage(string)")`. solc puts it in the AST and the
imported code carries it as a literal, so no hash oracle is involved. -/
def invalidMessageSelector : List UInt8 := [0xb4, 0x27, 0xcb, 0xbb]

/-- The revert data of `InvalidMessage(message)`: the selector, then `message`
ABI-encoded. -/
def invalidMessageData (message : String) : List UInt8 :=
  invalidMessageSelector ++ (abiString message).flatMap wordBytes

/-! ## Claims for every state -/

/-- `setMessage("")` reverts with `InvalidMessage("")`, whatever the storage,
the memory, the sender, the timestamp and the hash oracle:
`if (bytes(message).length == 0) revert InvalidMessage(message);` -/
def emptyMessageReverts : Prop :=
  ∀ (o : DenoteOracle) (world : Verity.ContractState) (sender timestamp : Nat),
    setMessage o world sender timestamp "" = .revertWithData (invalidMessageData "")

/-! ## Scenario claims

A fixed run from an empty registry (`_prefix` is `""`), with a mapping/Keccak
oracle whose slots do not collide on these inputs. Kernel-checked executions of
the imported model, like unit tests: they hold for these inputs only. -/

/-- Separate storage for every entry used below; not Keccak. A mapping entry
gets 256 slots (`MessagePointer` takes three), for keys below `2^172`; a hashed
slot gets `2^20` slots of string data, far above every mapping entry. -/
def scenarioOracle : DenoteOracle where
  mappingSlot base key := 2 ^ 200 + base * 2 ^ 180 + key * 2 ^ 8
  keccakMemorySlice mem offset size :=
    2 ^ 250 + (mem offset).val * 2 ^ 20 + (if size = 64 then (mem (offset + 32)).val else 0)

def alice : Nat := 0xa11ce
def bob : Nat := 0xb0b

/-- Storage after `alice` sets `"hello"`, then `bob` sets `"hi there"`. -/
def afterAliceThenBob : Option Verity.ContractState := do
  let w1 ← after (setMessage scenarioOracle Verity.defaultState alice 100 "hello")
  after (setMessage scenarioOracle w1 bob 200 "hi there")

/-- Each account reads back its own greeting, an account without one reads `""`. -/
def greetingsReadBack : Prop :=
  (afterAliceThenBob.bind fun w => returned (messages scenarioOracle w alice)) =
      some (abiString "hello") ∧
    (afterAliceThenBob.bind fun w => returned (messages scenarioOracle w bob)) =
      some (abiString "hi there") ∧
    (afterAliceThenBob.bind fun w => returned (messages scenarioOracle w 0xca401)) =
      some (abiString "")

/-- Setting a second greeting replaces the first. -/
def greetingReplaced : Prop :=
  (do
    let w ← afterAliceThenBob
    let w ← after (setMessage scenarioOracle w alice 300 "bye")
    returned (messages scenarioOracle w alice)) = some (abiString "bye")

/-- `bob` replacing his greeting takes the compaction path: his old entry (2)
had a predecessor (alice's, 1), which `_setMessage` moves into the vacated
slot, re-pointing alice to it, before appending bob's new entry (3). Both
accounts still read their own greeting. -/
def replacingMovesPrior : Prop :=
  let w := do
    let w ← afterAliceThenBob
    after (setMessage scenarioOracle w bob 300 "bye")
  (w.bind fun w => returned (messages scenarioOracle w alice)) = some (abiString "hello") ∧
    (w.bind fun w => returned (messages scenarioOracle w bob)) = some (abiString "bye")

/-- A greeting longer than 31 bytes takes solc's long-string storage path
(length word, data at `keccak(slot)`), and still reads back. -/
def longGreetingReadBack : Prop :=
  (do
    let w ← after (setMessage scenarioOracle Verity.defaultState alice 100
      "a greeting that is longer than thirty-two bytes")
    returned (messages scenarioOracle w alice)) =
    some (abiString "a greeting that is longer than thirty-two bytes")

end GreetingsRegistry.Spec
