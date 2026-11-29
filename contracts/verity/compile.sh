#!/bin/sh
# Compile the contracts written in Verity (verity/Native/<Name>/<Name>.lean)
# to EVM bytecode, and write each as a rocketh artifact in verity/artifacts/.
#
#   Lean (verity_contract) --verity-compiler--> Yul --solc--> bytecode
#
# The artifacts are committed, so deploying and testing need no Lean; CI
# recompiles and fails if they differ from what the Lean source compiles to.
set -eu
cd "$(dirname "$0")/.."

contracts="OwnedCounter"
out=.lake/verity-out

rm -rf "$out"
modules=""
for name in $contracts; do
	modules="$modules --module Native.$name.$name"
done
# The compiler loads the contracts' compiled Lean modules.
# shellcheck disable=SC2086
lake build $(echo "$modules" | sed 's/--module //g')
# shellcheck disable=SC2086
lake exe verity-compiler $modules -o "$out/yul" --abi-output "$out/abi" \
	--trust-report "$out/trust-report.json" --deny-unsafe --deny-axiomatized-primitives

for name in $contracts; do
	node verity/artifact.mjs "$name" "$out" .lake/solidity-import/solc-0.8.28 verity/artifacts
done
