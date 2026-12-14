import Lake
open Lake DSL

/-!
Lean proofs about the Solidity in `src/`, through Verity's `solidity_import`
(https://veritylang.com/solidity-import). The Solidity stays the source of
truth: the importer runs solc on it and turns the selected functions into a
Lean model, and the theorems in `verity/` are about that model.

This package is opt-in: `pnpm verity:setup` then `pnpm verity`. Nothing in the
Hardhat build, tests or deploy depends on it.
-/

package «template-ethereum-contracts-verity» where
  version := v!"0.0.0"

require verity from git "https://github.com/lfglabs-dev/verity" @ "c34c3a7bd96b77021f80a662dfc20ea27d76e73a"

/-- The Solidity read by `solidity_import`: editing it rebuilds the imports. -/
input_dir soliditySources where
  path := "src"
  filter := .extension "sol"
  text := true

@[default_target]
lean_lib «ContractProofs» where
  srcDir := "verity"
  globs := #[.one `SymbolicExec, .submodules `GreetingsRegistry, .submodules `Native]
  needs := #[soliditySources]
