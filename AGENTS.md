# Agent guide

A pnpm monorepo. The `contracts/` package holds the Solidity (`contracts/src/`), Hardhat 3 with hardhat-deploy and rocketh (`contracts/deploy/`, `contracts/rocketh/`), Solidity and TypeScript tests (`contracts/test/`), Lean proofs about the Solidity (`contracts/verity/`), and contracts written directly in Lean with Verity (`contracts/verity/Native/`). `README.md` documents the commands.

## Checks

- `pnpm contracts:compile`, `pnpm contracts:test`, `pnpm format:check`, `pnpm contracts:lint`.
- `pnpm contracts:verity` (after `pnpm contracts:verity:setup` once) builds the Verity imports and proofs and runs the axiom audit. It needs Lean (elan); see `contracts/verity/README.md`. Run it whenever you change `contracts/src/` or `contracts/verity/`.

## Formal verification with Verity

The Solidity stays the source of truth. `solidity_import` (in `contracts/verity/<Contract>/Import.lean`) runs solc on `contracts/src/` and turns selected functions into a Lean model; theorems in `Proof.lean` are about that model. Verity's own agent docs: https://veritylang.com/llms.txt (index), https://veritylang.com/skill.md (workflow), https://veritylang.com/solidity-import-reference.md (directive, limits, diagnostics). Append `.md` to any veritylang.com docs URL for raw Markdown. Note that `skill.md` is written for the Verity repository itself: its `Contracts/<Name>/` layout, `scripts/generate_contract.py` and `Contracts/Specs.lean` registration do not apply here (see "Contracts written in Verity" below).

### Rules

- Never use `sorry`, `admit`, new `axiom`s or `native_decide`, and never weaken a claim in `Spec.lean` to make a proof pass. `contracts/verity/AxiomAudit.lean` must list every theorem, and `check.sh` fails on anything beyond `propext`, `Classical.choice`, `Quot.sound`.
- A successful import is not a proof. `covered` / `denoteCovered true` says each instruction of the model has a semantics; only a stated theorem says something about behaviour. `compilerProof unavailable` is expected for every imported function.
- Keep the import profile equal to the solc settings in `contracts/hardhat.config.ts` (release, `evmVersion`, `viaIR`, optimizer). Changing one without the other makes the proofs about different code than the deployed one.
- Before stating a guarantee to a human, check https://veritylang.com/guarantees.md: hashes and mapping slots are an oracle, solc's AST and storage layout and the importer's translation are trusted, and the model is not the deployed bytecode.
- Do not change a contract only to fit the importer without asking. When a construct is unsupported, report the importer's located diagnostic and the options.

### Workflow for a function

1. Survey: add the function to a `solidity_import` whose profile sets `collectUnsupported := true`, and run `lake env lean <file>` from `contracts/`. The report lists every unsupported construct with its location and closure path. A survey emits no model.
2. Import without `collectUnsupported`. Print `<import>.report.toText` and check the included helpers, exclusions and storage fields.
3. State the claim in `Spec.lean` as a `Prop`, over the model run through `Spec.call` (scalar parameters are read from bindings named after the Solidity parameter, `string`/`bytes` from ABI calldata).
4. Prove it in `Proof.lean`. For a claim over every state, cut the body (`List.take`/`drop` or `splitAfter`), execute the prefix with `simp` over `execStmtList`, `execStmt`, `evalExpr` (see `guard_reverts`), and join with `exec_append`. For concrete scenarios, `decide +kernel`. Verity's lemmas are in `Compiler.SolidityImport.Proofs`; https://github.com/lfglabs-dev/morpho-midnight-verity is a complete worked example.
5. Add the theorem to `AxiomAudit.lean` and run `pnpm contracts:verity`.

### Contracts written in Verity

- `contracts/verity/Native/<Name>/<Name>.lean` declares `verity_contract <Name>` inside `namespace Native`; `Spec.lean` states claims over every `ContractState` as exact equations on `(f).run s`, `Proofs.lean` proves them (`verity_unfold f` then `simp`, see `OwnedCounter`). Language reference: https://veritylang.com/edsl.md, limits: https://veritylang.com/capabilities.md.
- `pnpm contracts:verity:compile` regenerates `contracts/verity/artifacts/<Name>.ts` (Lean to Yul to bytecode). These are committed and used by `deploy/` and `test/js/`; never edit them by hand, recompile and commit them with the contract change. CI fails when they are stale.
- Keep `--deny-unsafe` and `--deny-axiomatized-primitives` in `compile.sh`; read `.lake/verity-out/trust-report.json` before claiming a property of the deployed code.

### Cost

The first build compiles Verity's importer (about ten minutes); `lake exe cache get` downloads several GB into `contracts/.lake/` (gitignored). Never grep or prettier-format `contracts/.lake/`. Elaborator `rfl` on a whole function body can run for tens of minutes: prefer `simp` symbolic execution or `decide +kernel`, and bound commands with a timeout.
