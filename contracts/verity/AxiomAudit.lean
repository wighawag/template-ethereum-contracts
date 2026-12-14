import GreetingsRegistry.Proof
import Native.OwnedCounter.Proofs

/-! Every theorem may use only Lean's standard axioms (`propext`,
`Classical.choice`, `Quot.sound`): no `sorry`, no custom axiom, no compiled
code (`Lean.ofReduceBool`). `scripts/verity-check.sh` fails on anything else. -/

#print axioms GreetingsRegistry.greetings.covered
#print axioms GreetingsRegistry.Proof.emptyMessageReverts
#print axioms GreetingsRegistry.Proof.greetingsReadBack
#print axioms GreetingsRegistry.Proof.greetingReplaced
#print axioms GreetingsRegistry.Proof.replacingMovesPrior
#print axioms GreetingsRegistry.Proof.longGreetingReadBack
#print axioms Native.OwnedCounter.Proofs.incrementByOwner
#print axioms Native.OwnedCounter.Proofs.incrementOverflowReverts
#print axioms Native.OwnedCounter.Proofs.decrementByOwner
#print axioms Native.OwnedCounter.Proofs.decrementUnderflowReverts
#print axioms Native.OwnedCounter.Proofs.transferByOwner
#print axioms Native.OwnedCounter.Proofs.onlyOwner
#print axioms Native.OwnedCounter.Proofs.getters
#print axioms Native.OwnedCounter.Proofs.constructorSetsOwner
