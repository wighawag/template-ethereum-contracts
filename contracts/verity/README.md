# Formal verification with Verity

The Solidity in `../src` is the source of truth. [Verity](https://veritylang.com)'s `solidity_import` runs solc on it, with the settings Hardhat compiles it with, and turns selected functions into a Lean model. The theorems here are about that model, and `lake build` checks them. Nothing is rewritten by hand: edit the Solidity and the import is redone, and a proof that no longer holds fails the build.

This is opt-in. The Hardhat build, tests and deploy do not depend on it, and you can delete `verity/`, `lakefile.lean`, `lean-toolchain`, `lake-manifest.json` and `.github/workflows/verity.yml` to remove it.

## Run it

Install [elan](https://github.com/leanprover/elan) (it installs the Lean version pinned in `lean-toolchain`), then, after `pnpm i`:

```bash skip
pnpm contracts:verity:setup   # once: Verity, Mathlib's prebuilt cache (several GB in contracts/.lake/), pinned solc
pnpm contracts:verity         # build the imports and proofs, then the axiom audit
```

The first `pnpm contracts:verity` compiles Verity's importer, which takes about ten minutes; later runs only redo what changed.

## Layout

| File                            | Role                                                                                        |
| ------------------------------- | ------------------------------------------------------------------------------------------- |
| `GreetingsRegistry/Import.lean` | the `solidity_import` of `setMessage` and `messages`, with Hardhat's `default` solc profile |
| `GreetingsRegistry/Spec.lean`   | the claims, as `Prop`s, and how a call is run                                               |
| `GreetingsRegistry/Proof.lean`  | their proofs                                                                                |
| `SymbolicExec.lean`             | contract-independent lemmas for running imported code with `simp` (memory, words, loops)    |
| `AxiomAudit.lean`               | every theorem may rest only on `propext`, `Classical.choice`, `Quot.sound`                  |
| `setup.sh`, `check.sh`          | what the two `pnpm` scripts run                                                             |

`../lakefile.lean` pins Verity to a commit and declares `../src` as a Lake input, so editing a `.sol` file rebuilds the imports.

## What is proved

- `emptyMessageReverts`: for every storage, memory, sender, timestamp and hash oracle, `setMessage("")` reverts with `InvalidMessage("")`, byte for byte: the selector `0xb427cbbb` then the ABI-encoded empty string. Proved by symbolic execution of the imported code, including the encoding of the error in memory; the kernel takes about twenty seconds to check it.
- `greetingsReadBack`, `greetingReplaced`, `replacingMovesPrior`, `longGreetingReadBack`: concrete runs from an empty registry (two accounts set greetings and read them back; a greeting is replaced; a replacement that compacts the list by moving another account's greeting, which keeps reading back; a greeting longer than 31 bytes takes solc's long-string storage path). These are kernel-checked executions, like unit tests: they hold for those inputs and one fixed hash oracle, not for all inputs.

## What is not

- **Real Keccak.** Mapping slots and hashes go through an explicit oracle. The universal claim holds for every oracle; the scenarios fix one that does not collide on their inputs.
- **The deployed bytecode.** The claims are about the imported model. solc's AST and storage layout, and Verity's Solidity-to-model translation, are trusted: see [guarantees](https://veritylang.com/guarantees) and [trust model](https://veritylang.com/trust-model).
- **`getLastMessages`.** It is not imported: Verity cannot yet model its named `Message[]` return, memory arrays of a struct with a `string` member, or its early exit from the `while` loop ([lfglabs-dev/verity#3030](https://github.com/lfglabs-dev/verity/issues/3030)).

## What the importer supports

It accepts a [documented subset](https://github.com/lfglabs-dev/verity/blob/main/docs/SOLIDITY_IMPORT.md#supported-solidity) of Solidity, which grows release by release; anything else fails with a located diagnostic. To list what a function needs, add `collectUnsupported := true` to the profile: you get a report and no model.

One constraint still shapes `GreetingsRegistry`: a `string` member of a mapping struct can be copied and deleted with the whole struct, but not written from a struct literal or read on its own ([lfglabs-dev/verity#3102](https://github.com/lfglabs-dev/verity/issues/3102)). So each message's text lives in its own `mapping(uint256 => string) _messageText` beside the `MessagePointer` struct, where `main` keeps it inside the struct.

## Adding a contract

Add `verity/<Name>/Import.lean` (copy the profile from `GreetingsRegistry/Import.lean`), then add a `.submodules` entry for `<Name>` to the `globs` of `ContractProofs` in `../lakefile.lean` and each new theorem to `AxiomAudit.lean`. [AGENTS.md](../../AGENTS.md) has the workflow.

## NixOS

Verity checks solc with `sha256sum`, which it looks for at fixed locations; on NixOS it finds the system one in `/run/current-system/sw/bin`.
