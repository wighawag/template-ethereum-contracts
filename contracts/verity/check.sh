#!/bin/sh
# Build every import and proof, then check that the theorems rest only on
# Lean's standard axioms. Run verity/setup.sh once before.
set -eu
cd "$(dirname "$0")/.."

lake build

audit=$(lake env lean verity/AxiomAudit.lean)
printf '%s\n' "$audit"

expected=$(grep -c '^#print axioms' verity/AxiomAudit.lean)
standard=$(printf '%s\n' "$audit" | grep -c "depends on axioms: \[propext, Classical.choice, Quot.sound\]$" || true)
if [ "$standard" -ne "$expected" ] || [ "$(printf '%s\n' "$audit" | wc -l)" -ne "$expected" ]; then
	echo "axiom audit failed: expected $expected theorems on the standard axioms only" >&2
	exit 1
fi
echo "verity: $expected theorems checked, standard axioms only"
