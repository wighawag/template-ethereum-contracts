import Compiler.SolidityImport.Import

/-!
`GreetingsRegistry.setMessage` and `GreetingsRegistry.messages`, imported from
`src/GreetingsRegistry/GreetingsRegistry.sol` with the settings Hardhat's
`default` profile compiles it with (`hardhat.config.ts`, solc 0.8.28, cancun,
optimizer off). This defines `greetings.model`, the Lean model that `Spec.lean`
and `Proof.lean` run and reason about.

`getLastMessages` is not imported: Verity cannot yet model its named
`Message[]` return, memory arrays of a struct with a `string` member, or its
early `while` exit (lfglabs-dev/verity#3030, see `verity/README.md`).
-/

namespace GreetingsRegistry

solidity_profile hardhatDefault where
  solc := "0.8.28+commit.7893614a"
  evmVersion := "cancun"
  viaIR := false
  optimizerRuns := none
  bytecodeHash := "ipfs"

solidity_import greetings from "." entry "src/GreetingsRegistry/GreetingsRegistry.sol" using hardhatDefault
  contract GreetingsRegistry
  function setMessage(string)
  function messages(address)

end GreetingsRegistry
