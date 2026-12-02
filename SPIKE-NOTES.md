# Spike: this template on Foundry, with rocketh through @rocketh/forge

Branch `spike/forge`, from `main` at `de0d09b`. The goal: replace Hardhat with forge in `contracts/`, keep the TypeScript deploy scripts and the rocketh config, and see what a forge project gets from `@rocketh/forge` (rocketh PR #322) and what it is missing. Everything below was run, unless it says otherwise.

## What was consumed, and how

`@rocketh/forge` is not on npm, and it needs `@rocketh/node/typed-artifacts`, which the published `@rocketh/node@0.23.0` does not export. Both come from the rocketh worktree at `c98fe997` (PR #322 plus 3 unpushed local commits), whose `dist/` was already built after the last commit, so nothing was rebuilt:

```bash
cd <rocketh worktree>/packages/rocketh-node  && pnpm pack --pack-destination /tmp/rocketh-forge-packs
cd <rocketh worktree>/packages/rocketh-forge && pnpm pack --pack-destination /tmp/rocketh-forge-packs
```

| Package          | Version | From                                     | sha256 of the tarball                                              |
| ---------------- | ------- | ---------------------------------------- | ------------------------------------------------------------------ |
| `@rocketh/forge` | 0.0.0   | `vendor/rocketh/rocketh-forge-0.0.0.tgz` | `c373820103020f0ca61cf86a7747e173cf9998a38bd2646e5f7ba2aafb5c4213` |
| `@rocketh/node`  | 0.23.0  | `vendor/rocketh/rocketh-node-0.23.0.tgz` | `8795e546383fd46e5323e4361dbbd2240e69d60dffad816e4c812554cc7186b9` |

The tarballs are committed in `vendor/rocketh/` and referenced as `file:../vendor/rocketh/...` in `contracts/package.json`, so a clone of this branch installs without the rocketh worktree. `pnpm why @rocketh/node` shows a single copy: `@rocketh/export`, `@rocketh/verifier`, `@rocketh/doc` and `@rocketh/forge` take it as a peer, so no override was needed. Every other rocketh package is the published one (`rocketh@0.27.0`, `@rocketh/core@0.27.0`, `@rocketh/deploy@0.22.6`, `@rocketh/proxy@0.22.1`, `@rocketh/read-execute@0.23.2`, `@rocketh/signer@0.20.5`, `@rocketh/unknown-signer@0.20.4`, `@rocketh/viem@0.20.6`, `@rocketh/export@0.22.0`, `@rocketh/verifier@0.19.35`, `@rocketh/doc@0.19.35`); their versions equal the worktree's, and only `rocketh-node`, `rocketh-forge` and `hardhat-deploy` differ from rocketh's `origin/main` in the PR.

When these are published, replace the two `file:` entries with versions and delete `vendor/`.

## What changed in the template

- Hardhat is gone: `hardhat.config.ts`, `hardhat`, `hardhat-deploy`, `hardhat-external-artifacts`, the `@nomicfoundation/*` plugins, and `@rocketh/router` (unused). `src/` is unchanged.
- `contracts/foundry.toml`: `src`, `out`, `test = "test/solidity"`, `libs = ["node_modules"]` with `remappings.txt` (forge-std and `@rocketh/proxy` stay npm packages), solc 0.8.28, the optimizer on (999999 runs, the old `production` profile, since the deployments are made from this build), `use_literal_content = true` (see friction 1), and the `fs_permissions` the generated code needs.
- `pnpm compile` is `forge build --skip test --skip script && rocketh-forge artifacts --mode typescript`. The generated module is the same shape as hardhat-deploy's, so `deploy/`, `rocketh/deploy.ts` and the TS tests import `artifacts.GreetingsRegistry` and `Abi_GreetingsRegistry` unchanged.
- `rocketh/config.ts`: a `sepolia` environment (its endpoint from `ETH_NODE_URI_sepolia`, the deployer's key from `DEPLOYER_PRIVATE_KEY`, `admin` the owner the existing sepolia proxy records), and `localhost` without `autoMine` (anvil mines on its own). `rocketh/environment.ts` loses `loadEnvironmentFromHardhat`.
- Deploying is the `rocketh` CLI: `pnpm deploy <env>` is `ldenv rocketh -e @@MODE @@`; `node:local` is `anvil`; `node:fork <env>` is `anvil --fork-url` with the env's endpoint; `fork:deploy` is `rocketh -e <env> --is-fork`.
- Tests: the existing forge unit tests (`GreetingsRegistry.t.sol`) are unchanged. The TypeScript tests, which tested the deployment, are ported to `GreetingsRegistryDeployment.t.sol` on `getDeployer()`, with more: the proxy and its admin, the ERC-1967 slot, a re-initialisation refused, an upgrade by the admin that keeps the storage, an upgrade by someone else refused. The TS tests are kept too (see below).
- `script/SetMessage.s.sol`, a forge script reading the registry through `getDeployer()`, next to the TS `scripts/setMessage.ts` (now on `loadEnvironmentFromFiles`, with `ROCKETH_ENVIRONMENT` / `ROCKETH_FORK` set by ldenv instead of `HARDHAT_NETWORK` / `HARDHAT_FORK`).
- `pnpm test` is compile, `rocketh-forge solidity`, `forge test`, then the TS tests (`node --import tsx --test`).
- CI installs Foundry (`foundry-rs/foundry-toolchain@v1`). Not run: this spike does not push.

### Why the TS tests are kept

They test what the Solidity side cannot: the deploy script's `linkedData`, rocketh's `read` / `execute` as an app uses them, named and unnamed accounts. Without Hardhat they need a chain: `test/js/utils/index.ts` starts one with `anvilFixtureChain()` from `@rocketh/forge` (a free port, stopped by `close()` and on SIGINT / SIGTERM / exit), runs `loadAndExecuteDeploymentsFromFiles({provider})` once, and replaces hardhat-network-helpers' `loadFixture` with `evm_snapshot` / `evm_revert`. It works (5 tests, about 1 s), but see frictions 5 and 6.

## What worked (commands run)

All from `contracts/` unless said otherwise, Foundry 1.7.1, Node 24, pnpm 10.28.

| Command                                                                                                                                                       | Result                                                                                                                                                                                                                                |
| ------------------------------------------------------------------------------------------------------------------------------------------------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `forge build --skip test --skip script`                                                                                                                       | compiles `src/` (3 files)                                                                                                                                                                                                             |
| `rocketh-forge artifacts --mode typescript`                                                                                                                   | `generated/artifacts/GreetingsRegistry.ts`, `generated/abis/{GreetingsRegistry,IGreetingsRegistry}.ts`; `pnpm typescript` (tsc of deploy/, generated/, test/js) passes                                                                |
| `anvil` then `pnpm run deploy localhost --skip-prompts`                                                                                                       | deploys the implementation (create2) and the proxy; a second run reuses both; after restarting anvil, rocketh notices the new chain and redeploys                                                                                     |
| `pnpm deploy:dev localhost --ts <file>` and `pnpm deploy:watch localhost --ts ./exports/deployments.ts`                                                       | deploy then `rocketh-export`; the watcher deploys on start                                                                                                                                                                            |
| `rocketh-export -e localhost --ts ...`, `rocketh-doc -e localhost -o ...`                                                                                     | both work from forge-built records (the doc reads devdoc / userdoc from the solc metadata)                                                                                                                                            |
| `rocketh-verify -e localhost etherscan --endpoint <a local fake explorer>`                                                                                    | submits a standard-JSON input with the sources, once `use_literal_content = true` (friction 1)                                                                                                                                        |
| `rocketh-forge solidity`                                                                                                                                      | runs deploy/ on a fresh anvil (about 4 s) and writes `Deployments.g.sol` with `GreetingsRegistry()` (a `GreetingsRegistry`), `GreetingsRegistry_Implementation()` and `GreetingsRegistry_Proxy()` (an interface from the proxy's ABI) |
| `forge test`                                                                                                                                                  | 26 tests pass (15 unit, 11 on the fixture)                                                                                                                                                                                            |
| `ROCKETH_ENVIRONMENT=localhost forge test --fork-url http://127.0.0.1:8545 --match-contract Deployment`                                                       | the same 11 tests pass against the live localhost deployment                                                                                                                                                                          |
| changing `src/` and running `forge test` without regenerating                                                                                                 | `setUp()` fails: "the fixture is stale, ... Run `forge build --skip test --skip script && rocketh-forge artifacts && rocketh-forge solidity`"                                                                                         |
| `pnpm script localhost script/SetMessage.s.sol --sig "run(string)" "hello from forge" --broadcast --private-key <anvil key 0>`                                | the forge script finds the registry by name and broadcasts                                                                                                                                                                            |
| the same `forge script` without `ROCKETH_ENVIRONMENT`                                                                                                         | refused with a clear message, as documented                                                                                                                                                                                           |
| `pnpm execute localhost scripts/setMessage.ts "hello from ts"`                                                                                                | the TS script reads the message the forge script set, and sets its own                                                                                                                                                                |
| an anvil on chain 11155111 standing in for sepolia, `ETH_NODE_URI_sepolia=<it> DEPLOYER_PRIVATE_KEY=<key> pnpm run deploy sepolia --skip-prompts -d /tmp/...` | the sepolia config deploys, signed locally with the `privateKey` protocol (no real network touched)                                                                                                                                   |
| `pnpm test:js`                                                                                                                                                | 5 TS tests pass on an anvil the test starts and stops                                                                                                                                                                                 |
| a fresh `git clone` of this branch, `pnpm install` (which runs `pnpm compile`), `pnpm test`                                                                   | all pass                                                                                                                                                                                                                              |
| `forge coverage`                                                                                                                                              | works (generated files included, friction 11)                                                                                                                                                                                         |
| `pnpm contracts:lint`, `pnpm format:check`, `pnpm build`                                                                                                      | pass                                                                                                                                                                                                                                  |

Not run: a real sepolia deploy, a real verification, `pnpm contracts:node:fork` / `fork:deploy` / `fork:execute` (they need a real endpoint), CI, `pnpm start` (zellij).

## Friction, bugs and gaps

Severity: **high** means a forge user will hit it and the fix is not discoverable; **medium** means it costs time or a workaround; **low** is polish.

### 1. high: forge-built deployments cannot be verified unless `use_literal_content = true`, and nothing says so

forge's default solc metadata has `urls` and `keccak256` for each source, not `content`. rocketh records that metadata with the deployment, and `rocketh-verify` builds the explorer's standard-JSON input from `metadata.sources[*].content`. Repro, with the default `foundry.toml`:

```bash
forge build && rocketh-forge artifacts && anvil &
rocketh -e localhost --skip-prompts
ETHERSCAN_API_KEY=x rocketh-verify -e localhost etherscan --endpoint http://127.0.0.1:<any http server>/api
# no license speccified in the source code for GreetingsRegistry (src/...:GreetingsRegistry), Please use option --license <SPDX>
```

The error is about the license (the source is `undefined`, so no SPDX line is found); with `--license MIT` it would submit sources with no content. The Hardhat path does not hit it, since Hardhat's metadata carries the content. Worse, a deployment already made from such a build keeps its content-less metadata: after setting `use_literal_content` and rebuilding, `rocketh -e localhost` REUSES the deployment (non-strict bytecode matching, ADR 0004, ignores the metadata hash), so its record still cannot be verified; only `--reset` (or a new deployment) fixes it. On a real network that means the deployment cannot be verified from its record at all.

Recommendations: `rocketh-forge artifacts` should warn (or refuse without a flag) when the metadata it reads has no source content, naming `use_literal_content = true`; the getting-started page and the `@rocketh/forge` README should put it in the `foundry.toml` they show; `rocketh-verify` should say "the metadata of X has no source content" instead of the license message.

### 2. medium: plain `forge test` fails on a fresh clone, unit tests included

Documented (ADR 0022), but it is the first thing a forge user types. Every test file is one compilation, so the one importing `generated/solidity/Deployments.g.sol` breaks the unit tests that do not use deployments too:

```
Error (6275): Source "generated/solidity/DeploymentInterfaces.g.sol" not found
```

The template's `pnpm test` (and `pnpm install`, which runs `pnpm compile`) hides it, but `forge test`, `forge build` without `--skip`, and editor integrations (forge's LSP) fail until `rocketh-forge solidity` has run. Recommendations: let `rocketh-forge solidity --no-fixture` (or a `rocketh-forge stub`) write the files without anvil and without deploy scripts, cheap enough for a `prepare` script; or ship the non-generated part (`RockethDeployer`, `getDeployer`) as a Solidity library in the npm package, so only the accessors are generated.

### 3. medium: an accessor is an external call, so it eats `vm.prank` and `vm.expectRevert`

```solidity
vm.prank(admin);
deployer.GreetingsRegistry_Proxy().upgradeTo(newImpl); // reverts NOT_AUTHORIZED
```

`GreetingsRegistry_Proxy()` calls the `RockethDeployer` (`getAddress`), which is "the next call" `vm.prank` applies to, so `upgradeTo` is sent by the test contract. Same for `vm.expectRevert`. Any forge user writing the natural one-liner hits it, and the failure points at the contract, not at the accessor. The test caches the accessor first. Recommendations: document it next to the accessors; better, make the accessor not call out (the generated code could read the address with a cheatcode, `vm.load` of a slot or `vm.readFile`, which `vm.prank` does not count as a call, or cache addresses in the library's own storage on first `getDeployer()`).

### 4. medium: on anvil, `env.execute` of a reverting call says "did not succeed", not why

```ts
await env.execute(GreetingsRegistry, {
  functionName: "setMessage",
  args: [""],
  account: user,
});
// transaction 0x... did not succeed: its receipt reports status 0x0. ... usually means it ran out of gas, or the call itself reverted
```

with or without a `gas` value. Under Hardhat (EDR, `throwOnTransactionFailures`) the same call rejected with `custom error 'InvalidMessage("")'`, which the template's test asserted. On anvil the transaction is mined and reverts; rocketh reports the status only. The ported test asserts the status, then gets the reason with `env.viem.getContract(...).simulate.setMessage(...)`. Recommendation: when a receipt reports status 0, replay the call (`eth_call` at the block) and decode the revert with the ABI, as viem does for a simulation.

### 5. medium: no in-process chain, so the TS tests need anvil

Expected (spec `in-process-chain`), but it is what a Hardhat user loses: `network.create()` gave an EVM in the process. `anvilFixtureChain()` is the right helper (free port, cleanup on exit and signals) but its name and doc say it is for the fixture; it should be documented, or re-exported under a neutral name (`startAnvil`), as a chain for TS tests and scripts.

### 6. medium: no `loadFixture` outside Hardhat

hardhat-network-helpers' `loadFixture` (snapshot once, revert per test) is gone with Hardhat. The template now has a 20-line version on `evm_snapshot` / `evm_revert` (`test/js/utils/index.ts`), with two traps on the way: the provider's typed `request` does not accept `evm_snapshot` / `evm_revert` (a cast is needed), and detaching `provider.request` from its provider breaks `JSONRPCHTTPProvider` (`Cannot read properties of undefined (reading 'promiseThrottle')`). Recommendation: a `loadFixture` in `@rocketh/node` (or a test-utils package) that works on any provider answering `evm_snapshot`.

### 7. medium: a signer key that is not set crashes with a stack trace

The pattern the docs recommend, `sepolia: \`privateKey:${process.env.DEPLOYER_PRIVATE_KEY}\``, becomes `privateKey:undefined` when the variable is missing:

```bash
pnpm run deploy sepolia --skip-prompts   # without DEPLOYER_PRIVATE_KEY
# Error: Private key must start with 0x (got a value of 9 characters that does not; it is not shown).
#     at privateKey (.../@rocketh/signer/src/index.ts:10:9)
#     at getAccount (.../rocketh/dist/environment/index.js:610:47)
#     ... (a Node stack trace)
```

It does not name the account (`deployer`), the environment, or the variable, unlike the `UnresolvableAccountsError` message for other unresolvable accounts. Recommendation: route signer-protocol failures into `UnresolvableAccountsError`; recognise `privateKey:undefined` / `privateKey:` and say "the key for deployer on sepolia is empty (an unset environment variable?)".

### 8. medium: no mnemonic, no Foundry keystore

The Hardhat template took `MNEMONIC_<network>`; the rocketh CLI has only `privateKey` (and custom protocols). A forge user's keys are usually in Foundry's keystore (`cast wallet import`, `--account <name>`), which rocketh cannot read, so a forge project ends up with a raw key in `.env.<network>.local`. The forge script (`pnpm script`) signs with forge's own key options, independent of rocketh's named accounts: two places to configure who deploys. Recommendations: a `mnemonic:<index>` protocol and a `foundryKeystore:<name>` protocol (asks for the password, or reads `ETH_PASSWORD`) in `@rocketh/signer`.

### 9. low: the regenerate command `rocketh-forge` suggests ignores the project's options

The stale-fixture message says `rocketh-forge artifacts && rocketh-forge solidity`, without `--mode typescript`. Run as written in this project, it adds `GreetingsRegistry.js` and `.d.ts` next to the existing `GreetingsRegistry.ts` (tsc still passes, but `generated/` then holds both modes). The mode cannot be put in a config file, so every invocation has to repeat it. Recommendations: read options from `foundry.toml` (a `[rocketh]` table is ignored by forge) or `rocketh/config.ts`, or keep the mode found in the output folder; let the project name its own regenerate command (`pnpm fixture`).

### 10. low: the generated Solidity depends on git-ignored records

`rocketh-forge solidity` reads every folder of `deployments/`, including `deployments/localhost` (git-ignored). So `Deployments.g.sol` differs between machines (`__rocketh_environmentForChain(31337)` returns "localhost" only where it exists), and a stale `localhost` folder from a previous anvil is read as if current. Harmless here, surprising when diffing generated code or debugging CI. Also: the sepolia records (made by Hardhat from an older version of the contract) give a warning, "deployment "GreetingsRegistry" is a ...GreetingsRegistry in fixture but a contract with another ABI in sepolia; its accessor returns the first", which is right but a forge user cannot act on it short of upgrading sepolia.

### 11. low: `forge coverage` reports the generated files

`generated/solidity/Deployments.g.sol` and `RockethDeployer.g.sol` show up in the coverage table and lower the totals. `--no-match-coverage generated` fixes it; the README could say so.

### 12. low: what Solidity cannot see

A forge test reads a deployment's address, code and constructor arguments, but not its `linkedData` (the deploy script's `prefix` and `admin`) nor the named accounts (`admin` is account 1 here). The ported tests hard-code `ADMIN` and the empty prefix, with a comment. Recommendations: a `deployer.linkedData(name)` returning the JSON (forge's `vm.parseJson*` does the rest), and `deployer.namedAccount("admin")` for the fixture.

### 13. low: the fixture run prints the whole deployment

`rocketh-forge solidity` prints every deploy log and the deploy script's own `console.log` ("Current message for deployer"), which makes it noisy in `pnpm test`. A `--quiet` (or logging at warn by default, since the fixture is not a deployment the user looks at) would help.

### 14. info: packing @rocketh/forge before the version bump gives a wrong peer range

The packed `@rocketh/forge` declares `"@rocketh/node": "^0.23.0"` as a peer, which the published `@rocketh/node@0.23.0` satisfies but cannot work with (it has no `./typed-artifacts` export, which `rocketh-forge` imports; not tried, read from the package's `exports`). Fine once changesets bump `@rocketh/node` to 0.24.0 before publishing, but worth a check in the release: the peer should be the version that ships `typed-artifacts`. `@rocketh/core` is pinned exactly (`"0.27.0"`, from `workspace:*`), so a later core patch makes two copies.

### Template-side friction (not rocketh)

- `pnpm deploy` is pnpm's own command: inside `contracts/` it has to be `pnpm run deploy` (already true on `main`; the root's `pnpm contracts:deploy` is fine).
- The template pins `ldenv@^0.6.0`, whose syntax (`@@ETH_NODE_URI_:MODE`, extra arguments going to the FIRST of several `~~` commands) differs from the current ldenv README (`@@{ETH_NODE_URI_@@MODE}`), which is what one reads on npm.
- forge's default EVM version for solc 0.8.28 is `prague` (Hardhat 3 used `cancun`); a chain without Pectra needs `evm_version` in `foundry.toml`.

## What a forge user still needs, Hardhat-free

| Need                                                         | Today on this branch                                                                                      |
| ------------------------------------------------------------ | --------------------------------------------------------------------------------------------------------- |
| Compile, test, fuzz, coverage                                | forge, as usual                                                                                           |
| Typed artifacts for TS deploy scripts                        | `rocketh-forge artifacts`                                                                                 |
| Deploy, re-deploy, proxies, deterministic addresses, records | `rocketh` CLI, works                                                                                      |
| Read deployments in forge tests and scripts                  | `rocketh-forge solidity`, works (frictions 2, 3, 12)                                                      |
| Verification                                                 | `rocketh-verify`, works with `use_literal_content = true` (friction 1); not tried against a live explorer |
| Export for a frontend, docs                                  | `rocketh-export`, `rocketh-doc`, work                                                                     |
| Keys: mnemonic, Foundry keystore, hardware wallet            | only `privateKey` (friction 8)                                                                            |
| TS tests with fixtures                                       | anvil plus a hand-written `loadFixture` (frictions 4, 5, 6)                                               |
| Fork rehearsal                                               | anvil `--fork-url` and `rocketh --is-fork`; configured, not run                                           |
| Deploy scripts in Solidity                                   | out of scope by ADR 0018                                                                                  |
| A gas report of the deployment                               | `rocketh` prints totals; forge's `--gas-report` covers tests                                              |

## Recommendations, in order

1. Fix the verification trap (friction 1): a warning in `rocketh-forge artifacts`, `use_literal_content = true` in every `foundry.toml` the docs show, a clear `rocketh-verify` error.
2. Make `forge test` work before the first `rocketh-forge solidity` (friction 2), or at least make generating the stubs cheap.
3. Make accessors safe under `vm.prank` / `vm.expectRevert` (friction 3).
4. Revert reasons on mined reverts (friction 4) and a provider-agnostic `loadFixture` (friction 6): together they make TS tests on anvil as pleasant as under Hardhat.
5. Signer protocols for a mnemonic and Foundry's keystore (friction 8), and a proper error for an empty key (friction 7).
6. Project-level options for `rocketh-forge` (friction 9).
