# Formal verification with Verity

Two ways to use [Verity](https://veritylang.com) here: prove properties of the Solidity in `../src` (most of this page), or write a contract directly in Lean and compile it to EVM bytecode ([below](#contracts-written-in-verity)).

The Solidity in `../src` is the source of truth. [Verity](https://veritylang.com)'s `solidity_import` runs solc on it, with the settings Hardhat compiles it with, and turns selected functions into a Lean model. The theorems here are about that model, and `lake build` checks them. Nothing is rewritten by hand: edit the Solidity and the import is redone, and a proof that no longer holds fails the build.

This is opt-in: the Hardhat build, tests and deploy need no Lean. (They do deploy and test `OwnedCounter`, from the bytecode committed in `verity/artifacts/`.) To remove it all, delete `verity/`, `lakefile.lean`, `lean-toolchain`, `lake-manifest.json`, `.github/workflows/verity.yml`, `deploy/002_deploy_owned_counter.ts` and `test/js/OwnedCounter.test.ts`, and the `verityArtifacts` lines of `hardhat.config.ts` and `test/js/utils/index.ts`.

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
- **`getLastMessages`.** It is not imported: Verity cannot yet copy a storage struct with a `string` member into memory (`MessagePointer memory message = _messages[id]`), nor assign an element of a memory struct array with a `string` member from a struct literal or from another memory element (`tmpMessages[n] = Message({...})`, `messagesToReturn[i] = tmpMessages[i]`). Its `Message[]` return and its early `while` exit are supported since [lfglabs-dev/verity#3030](https://github.com/lfglabs-dev/verity/issues/3030).

## What the importer supports

It accepts a [documented subset](https://github.com/lfglabs-dev/verity/blob/main/docs/SOLIDITY_IMPORT.md#supported-solidity) of Solidity, which grows release by release; anything else fails with a located diagnostic. To list what a function needs, add `collectUnsupported := true` to the profile: you get a report and no model.

`GreetingsRegistry` is imported exactly as `main` has it: the constructs it once had to avoid (a `string` member in a mapping struct, a custom error with a `string` argument) are supported since [lfglabs-dev/verity#3028](https://github.com/lfglabs-dev/verity/issues/3028), [#3029](https://github.com/lfglabs-dev/verity/issues/3029) and [#3102](https://github.com/lfglabs-dev/verity/issues/3102).

## Importing another contract

Add `verity/<Name>/Import.lean` (copy the profile from `GreetingsRegistry/Import.lean`), then add a `.submodules` entry for `<Name>` to the `globs` of `ContractProofs` in `../lakefile.lean` and each new theorem to `AxiomAudit.lean`. [AGENTS.md](../../AGENTS.md) has the workflow.

## Contracts written in Verity

`Native/OwnedCounter/OwnedCounter.lean` has no Solidity source: it is a `verity_contract`, a counter only its owner can change, with checked arithmetic. That one definition is both the model the proofs are about and the input of Verity's compiler, whose Lean-to-Yul translation is proved correct for the fragment the contract uses (see [trust model](https://veritylang.com/trust-model)).

```bash skip
pnpm contracts:verity:compile   # Lean -> Yul (verity-compiler) -> bytecode (solc), into verity/artifacts/
```

`verity/compile.sh` runs `verity-compiler` on each `Native.<Name>.<Name>` module (with `--deny-unsafe --deny-axiomatized-primitives`, and a trust report in `.lake/verity-out/`), then `artifact.mjs` assembles the Yul with the pinned solc 0.8.28 (cancun, no optimizer) into a rocketh artifact, `verity/artifacts/<Name>.ts`. The artifacts are committed, so `deploy/002_deploy_owned_counter.ts` and `test/js/OwnedCounter.test.ts` run without Lean, and CI fails if they differ from what the Lean compiles to. Recompile and commit them after editing the contract.

| File                                    | Role                                          |
| --------------------------------------- | --------------------------------------------- |
| `Native/OwnedCounter/OwnedCounter.lean` | the contract                                  |
| `Native/OwnedCounter/Spec.lean`         | its claims, over every contract state         |
| `Native/OwnedCounter/Proofs.lean`       | their proofs                                  |
| `compile.sh`, `artifact.mjs`            | Lean to rocketh artifact                      |
| `artifacts/`                            | the compiled artifacts (generated, committed) |

Proved for every state and sender: the owner increments and decrements by exactly one and changes nothing else; `increment` at `2^256 - 1` reverts with `"Overflow"` and `decrement` at zero with `"Underflow"`, leaving the state untouched; anyone else is rejected by `increment`, `decrement` and `transferOwnership` with the state untouched; the owner can transfer ownership; the getters return storage; the constructor sets the owner.

Trusted: solc's Yul-to-bytecode step, the parts of Verity's compiler its proofs do not cover (constructors are outside the generic proof fragment), and the entries the trust report marks `assumed`. For `OwnedCounter` those are the `checked_arithmetic_*` obligations: the contract never claims `increment` cannot overflow (it reverts when it would, which is proved), so they stay `assumed`, and `--deny-local-obligations` would reject them.

Writing a contract in Lean has its own limits, listed in [capabilities](https://veritylang.com/capabilities): no `string` storage yet, no inheritance or modifiers, and events, external calls and `keccak256` sit on a trust boundary. To add one, create `Native/<Name>/<Name>.lean` with `verity_contract <Name>` inside `namespace Native` (the compiler reads `Native.<Name>.spec`), add `<Name>` to `contracts` in `compile.sh`, and its theorems to `AxiomAudit.lean`. The [first-contract tutorial](https://veritylang.com/first-contract) and [EDSL reference](https://veritylang.com/edsl) cover the language.

## NixOS

Verity checks solc with `sha256sum`, which it looks for at fixed locations; on NixOS it finds the system one in `/run/current-system/sw/bin`.
