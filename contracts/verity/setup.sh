#!/bin/sh
# Prepare the Lean side once: Verity and its dependencies (Lake), Mathlib's
# prebuilt cache, and the checksum-pinned solc the import uses. Everything
# lands in contracts/.lake/ (gitignored). Needs elan (https://github.com/leanprover/elan),
# which installs the Lean version in lean-toolchain.
set -eu
cd "$(dirname "$0")/.."

command -v lake >/dev/null 2>&1 || {
	echo "lake not found: install elan, https://github.com/leanprover/elan" >&2
	exit 1
}

# The Solidity import resolves @rocketh/proxy (imported by GreetingsRegistry)
# from node_modules, like Hardhat does.
test -d node_modules/@rocketh/proxy || {
	echo "node_modules/@rocketh/proxy missing: run pnpm install first" >&2
	exit 1
}

# Clones the packages pinned in lake-manifest.json, then downloads Mathlib's
# build instead of compiling it (several GB; its progress output is dropped).
lake exe cache get >/dev/null
echo "Mathlib cache ready"

# EVMYulLean (a Verity dependency) clones two C hash libraries the first time
# it builds; fetch them now, so later builds need no network.
lake build evmyul/cloneSha2 evmyul/cloneKeccak256 >/dev/null

# Same solc release as hardhat.config.ts; the import never downloads a compiler.
python3 .lake/packages/verity/scripts/setup_solc_import.py \
	--version 0.8.28 --output .lake/solidity-import/solc-0.8.28
