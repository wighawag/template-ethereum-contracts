# Spike: this template on Foundry, with rocketh through @rocketh/forge

Branch `spike/forge`, from `main` at `de0d09b`. The goal: replace Hardhat with forge in `contracts/`, keep the TypeScript deploy scripts and the rocketh config, and see what a forge project gets from `@rocketh/forge` (rocketh PR #322) and what it is missing. Everything below was run, unless it says otherwise.

## What was consumed, and how

`@rocketh/forge` is not on npm, and it needs `@rocketh/node/typed-artifacts`, which the published `@rocketh/node@0.23.0` does not export. Both are packed from rocketh PR #322.

Round 1 packed them from the rocketh worktree at `c98fe997` (PR #322 plus 3 then unpushed local commits). Round 2 (this update) uses packs built from PR #322's pushed HEAD, `4ce867bf2c315b314de41a4bd652c79984db2d3f` (delivered in `/tmp/rocketh-forge-packs-r2/`):

```bash
cd <rocketh worktree>/packages/rocketh-node  && pnpm pack --pack-destination /tmp/rocketh-forge-packs-r2
cd <rocketh worktree>/packages/rocketh-forge && pnpm pack --pack-destination /tmp/rocketh-forge-packs-r2
```

| Package          | Version | From                                     | sha256 of the tarball (round 2)                                    | round 1                                                            |
| ---------------- | ------- | ---------------------------------------- | ------------------------------------------------------------------ | ------------------------------------------------------------------ |
| `@rocketh/forge` | 0.0.0   | `vendor/rocketh/rocketh-forge-0.0.0.tgz` | `4d9ee9f5643c436ffb86c1b2104b4337cfb005d5ccafd7486f1c19c1180aa4ca` | `c373820103020f0ca61cf86a7747e173cf9998a38bd2646e5f7ba2aafb5c4213` |
| `@rocketh/node`  | 0.23.0  | `vendor/rocketh/rocketh-node-0.23.0.tgz` | `8795e546383fd46e5323e4361dbbd2240e69d60dffad816e4c812554cc7186b9` | the same: round 2 did not change `@rocketh/node`                   |

The tarballs are committed in `vendor/rocketh/` and referenced as `file:../vendor/rocketh/...` in `contracts/package.json`, so a clone of this branch installs without the rocketh worktree. `pnpm why @rocketh/node` shows a single copy: `@rocketh/export`, `@rocketh/verifier`, `@rocketh/doc` and `@rocketh/forge` take it as a peer, so no override was needed. Every other rocketh package is the published one (`rocketh@0.27.0`, `@rocketh/core@0.27.0`, `@rocketh/deploy@0.22.6`, `@rocketh/proxy@0.22.1`, `@rocketh/read-execute@0.23.2`, `@rocketh/signer@0.20.5`, `@rocketh/unknown-signer@0.20.4`, `@rocketh/viem@0.20.6`, `@rocketh/export@0.22.0`, `@rocketh/verifier@0.19.35`, `@rocketh/doc@0.19.35`); their versions equal the worktree's, and only `rocketh-node`, `rocketh-forge` and `hardhat-deploy` differ from rocketh's `origin/main` in the PR.

When these are published, replace the two `file:` entries with versions and delete `vendor/`.

## What changed in the template

- Hardhat is gone: `hardhat.config.ts`, `hardhat`, `hardhat-deploy`, `hardhat-external-artifacts`, the `@nomicfoundation/*` plugins, and `@rocketh/router` (unused). `src/` is unchanged.
- `contracts/foundry.toml`: `src`, `out`, `test = "test/solidity"`, `libs = ["node_modules"]` with `remappings.txt` (forge-std and `@rocketh/proxy` stay npm packages), solc 0.8.28, the optimizer on (999999 runs, the old `production` profile, since the deployments are made from this build), `use_literal_content = true` (see friction 1), and the `fs_permissions` the generated code needs.
- `pnpm compile` is `forge build --skip test --skip script && rocketh-forge artifacts`, with `"rocketh-forge": {"artifacts": {"mode": "typescript"}}` in `contracts/package.json` (round 2; round 1 passed `--mode typescript` on the command line). The generated module is the same shape as hardhat-deploy's, so `deploy/`, `rocketh/deploy.ts` and the TS tests import `artifacts.GreetingsRegistry` and `Abi_GreetingsRegistry` unchanged.
- `rocketh/config.ts`: a `sepolia` environment (its endpoint from `ETH_NODE_URI_sepolia`, the deployer's key from `DEPLOYER_PRIVATE_KEY`, `admin` the owner the existing sepolia proxy records), and `localhost` without `autoMine` (anvil mines on its own). `rocketh/environment.ts` loses `loadEnvironmentFromHardhat`. A second environment on the same chain, `sepolia-forge-spike`, holds this spike's own deployment, where the deployer is also `admin` (see "A real Sepolia deployment" below).
- Deploying is the `rocketh` CLI: `pnpm deploy <env>` is `ldenv rocketh -e @@MODE @@`; `node:local` is `anvil`; `node:fork <env>` is `anvil --fork-url` with the env's endpoint; `fork:deploy` is `rocketh -e <env> --is-fork`.
- Tests: the existing forge unit tests (`GreetingsRegistry.t.sol`) are unchanged. The TypeScript tests, which tested the deployment, are ported to `GreetingsRegistryDeployment.t.sol` on `getDeployer()`, with more: the proxy and its admin, the ERC-1967 slot, a re-initialisation refused, an upgrade by the admin that keeps the storage, an upgrade by someone else refused, and (round 2) `vm.prank(alice); deployer.GreetingsRegistry().setMessage(...)` sending from alice and `vm.expectRevert` applying through an accessor. The TS tests are kept too (see below).
- `script/SetMessage.s.sol`, a forge script reading the registry through `getDeployer()`, next to the TS `scripts/setMessage.ts` (now on `loadEnvironmentFromFiles`, with `ROCKETH_ENVIRONMENT` / `ROCKETH_FORK` set by ldenv instead of `HARDHAT_NETWORK` / `HARDHAT_FORK`).
- `pnpm test` is compile, `rocketh-forge solidity`, `forge test`, then the TS tests (`node --import tsx --test`).
- CI installs Foundry (`foundry-rs/foundry-toolchain@v1`). Not run: this spike does not push.

### Why the TS tests are kept

They test what the Solidity side cannot: the deploy script's `linkedData`, rocketh's `read` / `execute` as an app uses them, named and unnamed accounts. Without Hardhat they need a chain: `test/js/utils/index.ts` starts one with `anvilFixtureChain()` from `@rocketh/forge` (a free port, stopped by `close()` and on SIGINT / SIGTERM / exit), runs `loadAndExecuteDeploymentsFromFiles({provider})` once, and replaces hardhat-network-helpers' `loadFixture` with `evm_snapshot` / `evm_revert`. It works (5 tests, about 1 s), but see frictions 5 and 6.

## Round 2: @rocketh/forge at `4ce867bf`

What changed for this template:

- `RockethDeployer` and `RockethDeployer.g.sol` are gone: `generated/solidity/` is now `Deployments.g.sol`, `DeploymentInterfaces.g.sol` and `fixture/`. `Deployer` is a user-defined value type over a fixed address whose code `getDeployer()` sets with `vm.etch`; accessors read the records with cheatcodes only. `RockethDeployment` (what `deployer.get(name)` returns) is declared in `Deployments.g.sol`. This template's tests and script imported only `Deployer` and `getDeployer`, which did not move, so no import changed.
- The workaround for friction 3 is removed: `test_adminUpgradeKeepsTheMessages` and `test_onlyAdminCanUpgrade` call `deployer.GreetingsRegistry_Proxy().upgradeTo(...)` right after `vm.prank`, and the README's warning ("call it before `vm.prank`") is replaced by the one-liner. Two tests are added: `test_accessorUnderPrankCallsFromThePrankedAccount` (`vm.prank(alice); deployer.GreetingsRegistry().setMessage("hello from alice")`, then the message is alice's and not the test contract's) and `test_accessorUnderExpectRevert`.
- `--mode typescript` moved to `contracts/package.json` under `"rocketh-forge"`, and `pnpm compile` dropped it.
- `foundry.toml` already pins `solc_version = "0.8.28"`, which `rocketh-forge solidity` now uses for `Deployments.g.sol` (no `--solc` needed); the README says so.
- The README says the fixture run is quiet, `--verbose` showing the deployment.
- Nothing else in the template needed a change: the `linkedData` read of `admin` (friction 12) is still needed.

Commands run (from `contracts/` unless said otherwise):

| Command                                                                                                                                                                                                   | Result                                                                                                                                                                                                                                                    |
| --------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | --------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `pnpm install` (root; runs `pnpm compile`)                                                                                                                                                                | installs the round 2 tarball; `pnpm-lock.yaml` changes only in the tarball's integrity                                                                                                                                                                    |
| `rm -rf generated && pnpm compile`                                                                                                                                                                        | `generated/artifacts/GreetingsRegistry.ts`: the mode is read from `package.json`                                                                                                                                                                          |
| `pnpm fixture`                                                                                                                                                                                            | prints only the deploy script's own `console.log`, the two "another ABI in sepolia" warnings (friction 10) and the summary line                                                                                                                           |
| `pnpm test` (root)                                                                                                                                                                                        | 28 forge tests (15 unit, 13 on the fixture) and 5 TS tests pass                                                                                                                                                                                           |
| a function added to `GreetingsRegistry.sol`, `forge build --skip test --skip script`, `forge test --match-contract Deployment`                                                                            | `setUp()` fails: "the fixture is stale, ... Run `forge build --skip test --skip script && rocketh-forge artifacts && rocketh-forge solidity`", the command as this project runs it, since the mode comes from `package.json` (change reverted afterwards) |
| `pnpm contracts:lint`, `pnpm format:check`, `pnpm build` (root)                                                                                                                                           | pass                                                                                                                                                                                                                                                      |
| `forge coverage --report summary`                                                                                                                                                                         | 28 pass; the table lists `generated/solidity/Deployments.g.sol` (friction 11)                                                                                                                                                                             |
| a build with `FOUNDRY_USE_LITERAL_CONTENT=false` into `/tmp`, then `rocketh-forge artifacts --out <it> --output <tmp>`                                                                                    | warns that the metadata of `GreetingsRegistry` and `IGreetingsRegistry` has no source content, naming `use_literal_content = true` (friction 1)                                                                                                           |
| `anvil --port 8545` (free; stopped after), `pnpm run deploy localhost --skip-prompts`, twice                                                                                                              | deploys the implementation and the proxy, then reuses them                                                                                                                                                                                                |
| `ROCKETH_ENVIRONMENT=localhost forge test --fork-url http://127.0.0.1:8545 --match-contract Deployment`, without regenerating after the deploy                                                            | 13 pass: the new chain's `.chain` file is read at test time                                                                                                                                                                                               |
| `pnpm script localhost script/SetMessage.s.sol --sig "run(string)" "hello from forge r2" --broadcast --private-key <anvil key 0>`, then `pnpm execute localhost scripts/setMessage.ts "hello from ts r2"` | the forge script broadcasts; the TS script reads its message and sets its own                                                                                                                                                                             |
| `ROCKETH_ENVIRONMENT=sepolia-forge-spike forge test --fork-url <sepolia rpc> --match-contract Deployment`                                                                                                 | 13 pass against the real Sepolia deployment, including the two new accessor tests; no transaction sent                                                                                                                                                    |
| the same without `ROCKETH_ENVIRONMENT`                                                                                                                                                                    | `setUp()` refuses: "the environments sepolia, sepolia-forge-spike all have deployments on chain 11155111; set ROCKETH_ENVIRONMENT to the one to read"                                                                                                     |

Security note: the Alchemy key in `ETH_NODE_URI_sepolia` (from the git-ignored `contracts/.env.sepolia-forge-spike.local`) appeared in a previous job's tool output. It was never committed. Rotating it is the owner's call; this round took no action on it and kept the RPC URL out of its output.

## Round 3: rocketh-verify from rocketh PR #323 on Sepolia

rocketh PR #323 (branch `fix/verifier-proxy-alias-pacing`, HEAD `cfd09989`) changes `@rocketh/verifier` for frictions 15 and 16: the `<name>` alias of a proxy is never submitted, `--names` picks deployments, Etherscan requests are paced (350 ms by default) and retried on the rate limit and on "Unable to locate ContractCode", and a verified `<name>_Proxy` is marked as a proxy of the implementation its alias records. It was run as `node <rocketh worktree>/packages/rocketh-verifier/dist/cli.js` from `contracts/` (its `dist/` checked identical to a fresh `tsc` of its `src/`), under `ldenv` for `ETHERSCAN_API_KEY`; the template's own `@rocketh/verifier` (0.19.35 from npm) is unchanged. The full report, written to be posted on the PR, is summarised here.

A new environment, `sepolia-verifier-test` (chain 11155111, the deployer key as `deployer` and `admin`, its secrets in the git-ignored `.env.sepolia-verifier-test.local`, a copy of `sepolia-forge-spike`'s), holds a fresh copy. The implementation is deterministic, so rocketh found it already at `0xc7e5...` ("contract was already deterministically deployed") and only the proxy was deployed: 1 transaction (nonce 876), 4,370,704 gas, 0.000329988 ETH at about 0.0755 gwei.

| Deployment                         | Address                                                                                                                              | Tx                                                                                                                    |
| ---------------------------------- | ------------------------------------------------------------------------------------------------------------------------------------ | --------------------------------------------------------------------------------------------------------------------- |
| `GreetingsRegistry_Implementation` | [`0xc7e5727816279E6D4c3Ef78fEe15D3E9Eb4b82E6`](https://sepolia.etherscan.io/address/0xc7e5727816279E6D4c3Ef78fEe15D3E9Eb4b82E6#code) | the `sepolia-forge-spike` one, reused                                                                                 |
| `GreetingsRegistry_Proxy`          | [`0xA6cB3d9bEcBB9e5B4adb836d0D0c370E58aF4742`](https://sepolia.etherscan.io/address/0xA6cB3d9bEcBB9e5B4adb836d0D0c370E58aF4742#code) | [`0xc714c0bb...`](https://sepolia.etherscan.io/tx/0xc714c0bbc32bec4c791bf76018e143d7c99ab2e678f788ad30f8c6670803ae90) |
| `GreetingsRegistry`                | the proxy's address, with the implementation's ABI                                                                                   | the proxy's                                                                                                           |

| Command (from `contracts/`, `<cli>` being `node <rocketh worktree>/packages/rocketh-verifier/dist/cli.js`)                       | Result                                                                                                                                                                                                                                                                                                                                                                                                                                              |
| -------------------------------------------------------------------------------------------------------------------------------- | --------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `ldenv <cli> -e @@MODE etherscan @@ sepolia-forge-spike`                                                                         | the alias skipped (with a message saying why), the implementation and the proxy "already verified", the proxy "already marked as a proxy of 0xc7e5...": nothing submitted                                                                                                                                                                                                                                                                           |
| `pnpm run deploy sepolia-verifier-test --skip-prompts`, then at once `ldenv <cli> -e @@MODE etherscan @@ sepolia-verifier-test`  | the alias skipped, the implementation "already verified"; the proxy: "has not indexed ... yet, retrying in 10s (1/5)", then the submission is accepted, then `checkverifystatus` says "NOTOK, Already Verified" (Etherscan similar-matched the `EIP173Proxy` meanwhile), which the tool reports as "Failed to verify", so the proxy is **not marked** (`getsourcecode`: `Proxy: "0"`, `Implementation: ""`). A bug of the PR, reported with a repro |
| the same with `--names GreetingsRegistry_Proxy`, 20 s later                                                                      | "already verified", then "marking GreetingsRegistry_Proxy ... as a proxy of 0xc7e5...", "is now marked"; `getsourcecode`: `Proxy: "1"`, `Implementation: "0xc7e5..."`                                                                                                                                                                                                                                                                               |
| `--names GreetingsRegistry_Implementation`                                                                                       | only that one, "already verified"                                                                                                                                                                                                                                                                                                                                                                                                                   |
| `--names GreetingsRegistry`                                                                                                      | the alias' skip message, nothing submitted, exit 0                                                                                                                                                                                                                                                                                                                                                                                                  |
| `--names Nope,GreetingsRegistry_Proxy`                                                                                           | `no deployment named "Nope"; the environment has GreetingsRegistry, GreetingsRegistry_Implementation, GreetingsRegistry_Proxy`, exit 1, before any request                                                                                                                                                                                                                                                                                          |
| `--names ' GreetingsRegistry_Implementation , GreetingsRegistry_Proxy '`                                                         | both (trimmed), then "already marked as a proxy"                                                                                                                                                                                                                                                                                                                                                                                                    |
| three runs in parallel with `--min-interval 0`                                                                                   | each hits "Max calls per sec rate limit reached (3/sec)" twice, retries after 1 s, and completes; with the default pacing no run hit the limit                                                                                                                                                                                                                                                                                                      |
| `pnpm fixture`, then `ROCKETH_ENVIRONMENT=sepolia-verifier-test forge test --fork-url <sepolia rpc> --match-contract Deployment` | `Deployments.g.sol` knows the new environment; 13 pass against the new proxy                                                                                                                                                                                                                                                                                                                                                                        |

Not covered: the not-indexed retry for a factory-made (create2) implementation (the implementation already existed), Blockscout and Sourcify.

Security note: a `ps` listing of the forked anvil during this round printed the first characters of the Alchemy key's path (the command line of `anvil --fork-url`), truncated by `cut`; nothing was written to a file or committed. The other outputs went through a filter replacing every value of the `.env` file.

## Round 3: template fixes (pnpm run deploy, ldenv 0.8, evm_version, forge script gas)

- **ldenv 0.6.0 to 0.8.0** (the latest on npm; 0.7.0 is still the JS implementation with 0.6's syntax, 0.8.0 is a native binary with the syntax the README documents). What 0.8.0 does, checked in a scratch folder: `@@ETH_NODE_URI_:MODE` is an error ("@@ETH_NODE_URI_ is not set"), `@@{ETH_NODE_URI_@@MODE}` builds the name from the mode, hyphens included (`sepolia-forge-spike`); with `-n ROCKETH_ENVIRONMENT` the mode is `@@ROCKETH_ENVIRONMENT` (`@@MODE` is then unset); extra arguments go to the LAST of several `~~` commands; an empty `@@{X-}` stays an empty argument (so a flag cannot be dropped per environment). Changed: `node:fork` is `ldenv anvil --fork-url @@{ETH_NODE_URI_@@MODE} @@`, `script` is `ldenv -n ROCKETH_ENVIRONMENT forge script --skip-simulation --rpc-url @@{ETH_NODE_URI_@@ROCKETH_ENVIRONMENT} @@`. The root scripts forward with `ldrun` (loads nothing, as ldenv 0.8's README recommends for a root that only forwards); `contracts:export` was `pnpm --filter ./contracts export @@MODE @@`, without ldenv, so `@@MODE` reached the package literally; it is now `ldrun pnpm run --filter ./contracts export @@MODE @@`. rocketh itself still depends on `ldenv@0.6.0` as a library (`loadEnv`); that copy is untouched.
- **`--skip-simulation` always**: forge then asks the node for each transaction's gas limit. It is passed for every environment, local included, since ldenv cannot add an argument for some modes only (an empty variable stays an empty argument) and on anvil the node's estimate is as good as forge's. Superseded by ldenv 0.9.0 (conditional and droppable arguments, ldenv PR #1): the template now depends on `ldenv ^0.9.0` and passes it only when `ROCKETH_ENVIRONMENT` is not `localhost`.
- **`evm_version = "prague"`** in `foundry.toml`, forge's default for solc 0.8.28 (`forge config` before the change says `prague`; the Sepolia records' metadata too), pinned with a comment for chains without Pectra; README note under "forge Configuration".
- **`pnpm run deploy`** in the README, `rocketh/config.ts` and the deployment test's comment.

Commands run (Foundry 1.7.1, from the root unless said otherwise):

| Command                                                                                                                                         | Result                                                                                                 |
| ----------------------------------------------------------------------------------------------------------------------------------------------- | ------------------------------------------------------------------------------------------------------ |
| `pnpm install`                                                                                                                                  | `ldenv` 0.6.0 to 0.8.0 (and the `@ldenv/<platform>` binaries)                                          |
| `pnpm test`, `pnpm contracts:lint`, `pnpm format:check`, `pnpm build`                                                                           | pass (28 forge tests, 5 TS tests)                                                                      |
| anvil on 8545, `pnpm contracts:deploy localhost --skip-prompts`, then `pnpm run deploy localhost --skip-prompts` in `contracts/`                | deploys, then reuses                                                                                   |
| `pnpm contracts:script localhost script/SetMessage.s.sol --sig "run(string)" "..." --broadcast --private-key <anvil key 0>`                     | "SKIPPING ON CHAIN SIMULATION", then "ONCHAIN EXECUTION COMPLETE & SUCCESSFUL"                         |
| `pnpm contracts:execute localhost scripts/setMessage.ts "..."`, `pnpm contracts:export localhost --ts <file>`                                   | work (the TS script reads the forge script's message)                                                  |
| `pnpm deploy:dev localhost --ts <file>`, `pnpm deploy:watch localhost --ts <file>` (stopped after 25 s), in `contracts/`                        | deploy and export                                                                                      |
| `pnpm contracts:node:fork sepolia-forge-spike` (anvil on 8545, chain 11155111), `pnpm contracts:fork:deploy sepolia-forge-spike --skip-prompts` | the fork starts from `ETH_NODE_URI_sepolia-forge-spike`; the fork deploy reuses the Sepolia deployment |

## What worked (commands run)

Round 1, with the `c98fe997` packs; round 2 above re-ran the main ones.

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

Not run: `pnpm contracts:node:fork` / `fork:deploy` / `fork:execute`, CI, `pnpm start` (zellij). A real Sepolia deploy and verification were run afterwards, see the next section.

## A real Sepolia deployment (`sepolia-forge-spike`)

The existing `deployments/sepolia` records (made with Hardhat, proxy owned by `0xe53cd712...`) are left untouched. This spike's deployment lives in its own rocketh environment, `sepolia-forge-spike` (chain 11155111), declared in `rocketh/config.ts`: `deployer` is `privateKey:${DEPLOYER_PRIVATE_KEY}` and `admin` is a reference to `deployer`, so the proxy is owned by a key the run holds. The secrets (`ETH_NODE_URI_sepolia`, `ETH_NODE_URI_sepolia-forge-spike` for `pnpm script`, `DEPLOYER_PRIVATE_KEY`, `ETHERSCAN_API_KEY`) are in `contracts/.env.sepolia-forge-spike.local`, git-ignored by `*.local`, which ldenv loads for the mode `sepolia-forge-spike`. ldenv reads the hyphenated variable name fine (a shell cannot `source` it, though).

Deployer `0x61c461EcC993aaDEB7e4b47E96d1B8cC37314B20`, 5 transactions (nonce 871 to 876), 0.000058982 ETH spent at about 0.005 gwei.

| Deployment                         | Address                                                                                                                              | Tx                                                                                                                                                                | Etherscan                                                                                                               |
| ---------------------------------- | ------------------------------------------------------------------------------------------------------------------------------------ | ----------------------------------------------------------------------------------------------------------------------------------------------------------------- | ----------------------------------------------------------------------------------------------------------------------- |
| `GreetingsRegistry_Implementation` | [`0xc7e5727816279E6D4c3Ef78fEe15D3E9Eb4b82E6`](https://sepolia.etherscan.io/address/0xc7e5727816279E6D4c3Ef78fEe15D3E9Eb4b82E6#code) | [`0x4da4f893...`](https://sepolia.etherscan.io/tx/0x4da4f8931c44e2625cbcdbb132e09f64984941a1f91d78f4dda354b4987d5d53) (create2 through the deterministic factory) | verified by `rocketh-verify`, exact sources (solc 0.8.28, 999999 runs, prague, MIT)                                     |
| `GreetingsRegistry_Proxy`          | [`0x13B81D3912c9bDbBc0c4E34E52c8142BA92eD8Cd`](https://sepolia.etherscan.io/address/0x13B81D3912c9bDbBc0c4E34E52c8142BA92eD8Cd#code) | [`0x45968140...`](https://sepolia.etherscan.io/tx/0x4596814046f98e3f6386d6f28a305f1c59c1c0bc414cbab56343a6cd3cbde638)                                             | verified by Etherscan itself as a similar match of `EIP173Proxy` (solc 0.8.10); marked as a proxy of the implementation |
| `GreetingsRegistry`                | the proxy's address, with the implementation's ABI                                                                                   | the proxy's                                                                                                                                                       | the same contract as the proxy                                                                                          |

Commands, from `contracts/`:

| Command                                                                                                                                                   | Result                                                                                                                                                                                                                                                            |
| --------------------------------------------------------------------------------------------------------------------------------------------------------- | ----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `pnpm compile`                                                                                                                                            | the existing build (`use_literal_content = true`), unchanged                                                                                                                                                                                                      |
| `pnpm run deploy sepolia-forge-spike --skip-prompts`                                                                                                      | deploys the implementation (create2) and the proxy, owned by the deployer; records in `deployments/sepolia-forge-spike`                                                                                                                                           |
| `pnpm verify sepolia-forge-spike etherscan`, right after the deploy                                                                                       | 3 failures: "Unable to locate ContractCode" for the proxy's address (Etherscan had not indexed it yet), then "Max calls per sec rate limit reached (3/sec)" for the other two (friction 16)                                                                       |
| the same with `--min-interval 1000`, twice, about a minute apart                                                                                          | the proxy (and the `GreetingsRegistry` alias at its address) is "already verified" (Etherscan matched it on its own); the implementation is "Unable to locate ContractCode" on the first try (made by the create2 factory, indexed later), then "is now verified" |
| Etherscan's `verifyproxycontract` with `expectedimplementation`, by hand with `curl` (friction 15)                                                        | "The proxy's ... implementation contract is found at 0xc7e5... and is successfully updated"; `getsourcecode` now gives `Proxy: 1`, `Implementation: 0xc7e5...`                                                                                                    |
| submitting the proxy record's own standard-JSON input (its metadata, its `argsData`) by hand                                                              | accepted, then "Already Verified": Etherscan keeps its similar match                                                                                                                                                                                              |
| `pnpm fixture`                                                                                                                                            | `Deployments.g.sol` now knows `sepolia` and `sepolia-forge-spike` on chain 11155111; without `ROCKETH_ENVIRONMENT` it refuses to choose ("set ROCKETH_ENVIRONMENT to the one to read")                                                                            |
| `ROCKETH_ENVIRONMENT=sepolia-forge-spike forge test --fork-url <sepolia rpc> --match-contract Deployment`                                                 | 11 pass, after the template fix below; before it, 2 failed (`test_proxyIsOwnedByAdmin`, `test_adminUpgradeKeepsTheMessages`), since they hard-coded anvil's account 1 as `admin`                                                                                  |
| `pnpm execute sepolia-forge-spike scripts/setMessage.ts "hello from the forge spike (ts)"`                                                                | [`0x00bed3bf...`](https://sepolia.etherscan.io/tx/0x00bed3bf499ca685d875668d93fd34c00c6ba38e7504e65b80c9b448108bfcba), message set                                                                                                                                |
| `pnpm script sepolia-forge-spike script/SetMessage.s.sol --sig "run(string)" "hello from the forge spike (forge script)" --broadcast --private-key <key>` | the transaction [`0xccc25c98...`](https://sepolia.etherscan.io/tx/0xccc25c986cc487fae28524e3f67bae4e59b4736b1451855d7e0105c92c0fb122) is mined and fails, out of gas (friction 17)                                                                                |
| the same with `--skip-simulation`                                                                                                                         | [`0x6b36d0bf...`](https://sepolia.etherscan.io/tx/0x6b36d0bfb57f4520bb3698c7d872ee95d34c5df42f360efd3ac776862f5a7d51), message set; `before` shows the TS script's message                                                                                        |

Template fix: `GreetingsRegistryDeployment.t.sol` no longer hard-codes `admin`; `setUp()` reads it from the deploy script's `linkedData.admin` in the record of the environment it runs against (`generated/solidity/fixture/deployments/` for the fixture, `deployments/<environment>/` on a fork), which `fs_permissions` already allows. The same tests now pass on the fixture, on localhost and on `sepolia-forge-spike`.

## Friction, bugs and gaps

Severity: **high** means a forge user will hit it and the fix is not discoverable; **medium** means it costs time or a workaround; **low** is polish.

### 1. high: forge-built deployments cannot be verified unless `use_literal_content = true`, and nothing says so

**Resolved in round 2**: `rocketh-forge artifacts` warns when the metadata has no source content, naming `use_literal_content = true` and the reuse trap (rocketh `109415e2`, checked here), and the `@rocketh/forge` README puts it in its `foundry.toml`. `rocketh-verify` now says the metadata has no source content instead of the license message (rocketh `7091780a`), but that is in `@rocketh/verifier`, which this template takes from npm (0.19.35), so it is not consumed here yet. The setting itself is still needed.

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

**Remains** in round 2: the generated files are still needed before any test file compiles.

Documented (ADR 0022), but it is the first thing a forge user types. Every test file is one compilation, so the one importing `generated/solidity/Deployments.g.sol` breaks the unit tests that do not use deployments too:

```
Error (6275): Source "generated/solidity/DeploymentInterfaces.g.sol" not found
```

The template's `pnpm test` (and `pnpm install`, which runs `pnpm compile`) hides it, but `forge test`, `forge build` without `--skip`, and editor integrations (forge's LSP) fail until `rocketh-forge solidity` has run. Recommendations: let `rocketh-forge solidity --no-fixture` (or a `rocketh-forge stub`) write the files without anvil and without deploy scripts, cheap enough for a `prepare` script; or ship the non-generated part (`RockethDeployer`, `getDeployer`) as a Solidity library in the npm package, so only the accessors are generated.

### 3. medium: an accessor is an external call, so it eats `vm.prank` and `vm.expectRevert`

**Resolved in round 2** (rocketh `95c2a9ea`): accessors read with cheatcodes only. The template's workaround (caching the proxy before `vm.prank`) is removed, and `test_accessorUnderPrankCallsFromThePrankedAccount` / `test_accessorUnderExpectRevert` cover it, on the fixture and on a Sepolia fork. Round 1's description:

```solidity
vm.prank(admin);
deployer.GreetingsRegistry_Proxy().upgradeTo(newImpl); // reverts NOT_AUTHORIZED
```

`GreetingsRegistry_Proxy()` calls the `RockethDeployer` (`getAddress`), which is "the next call" `vm.prank` applies to, so `upgradeTo` is sent by the test contract. Same for `vm.expectRevert`. Any forge user writing the natural one-liner hits it, and the failure points at the contract, not at the accessor. The test caches the accessor first. Recommendations: document it next to the accessors; better, make the accessor not call out (the generated code could read the address with a cheatcode, `vm.load` of a slot or `vm.readFile`, which `vm.prank` does not count as a call, or cache addresses in the library's own storage on first `getDeployer()`).

### 4. medium: on anvil, `env.execute` of a reverting call says "did not succeed", not why

**Remains** (outside `@rocketh/forge`; round 2 did not touch it).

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

**Remains** (outside `@rocketh/forge`; round 2 did not touch it).

Expected (spec `in-process-chain`), but it is what a Hardhat user loses: `network.create()` gave an EVM in the process. `anvilFixtureChain()` is the right helper (free port, cleanup on exit and signals) but its name and doc say it is for the fixture; it should be documented, or re-exported under a neutral name (`startAnvil`), as a chain for TS tests and scripts.

### 6. medium: no `loadFixture` outside Hardhat

**Remains** (outside `@rocketh/forge`; round 2 did not touch it).

hardhat-network-helpers' `loadFixture` (snapshot once, revert per test) is gone with Hardhat. The template now has a 20-line version on `evm_snapshot` / `evm_revert` (`test/js/utils/index.ts`), with two traps on the way: the provider's typed `request` does not accept `evm_snapshot` / `evm_revert` (a cast is needed), and detaching `provider.request` from its provider breaks `JSONRPCHTTPProvider` (`Cannot read properties of undefined (reading 'promiseThrottle')`). Recommendation: a `loadFixture` in `@rocketh/node` (or a test-utils package) that works on any provider answering `evm_snapshot`.

### 7. medium: a signer key that is not set crashes with a stack trace

**Remains** (outside `@rocketh/forge`; round 2 did not touch it).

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

**Remains** (outside `@rocketh/forge`; round 2 did not touch it).

The Hardhat template took `MNEMONIC_<network>`; the rocketh CLI has only `privateKey` (and custom protocols). A forge user's keys are usually in Foundry's keystore (`cast wallet import`, `--account <name>`), which rocketh cannot read, so a forge project ends up with a raw key in `.env.<network>.local`. The forge script (`pnpm script`) signs with forge's own key options, independent of rocketh's named accounts: two places to configure who deploys. Recommendations: a `mnemonic:<index>` protocol and a `foundryKeystore:<name>` protocol (asks for the password, or reads `ETH_PASSWORD`) in `@rocketh/signer`.

### 9. low: the regenerate command `rocketh-forge` suggests ignores the project's options

**Resolved in round 2** (rocketh `4ce867bf`): options can live in `package.json` under `"rocketh-forge"` (this template sets `artifacts.mode` there), and the stale-fixture message repeats the commands as they were last run, with their command-line options. Round 1's description:

The stale-fixture message says `rocketh-forge artifacts && rocketh-forge solidity`, without `--mode typescript`. Run as written in this project, it adds `GreetingsRegistry.js` and `.d.ts` next to the existing `GreetingsRegistry.ts` (tsc still passes, but `generated/` then holds both modes). The mode cannot be put in a config file, so every invocation has to repeat it. Recommendations: read options from `foundry.toml` (a `[rocketh]` table is ignored by forge) or `rocketh/config.ts`, or keep the mode found in the output folder; let the project name its own regenerate command (`pnpm fixture`).

### 10. low: the generated Solidity depends on git-ignored records

**Partly resolved in round 2** (rocketh `495ce70b`): each environment's chain is read at test time from its `.chain` file, so `Deployments.g.sol` no longer embeds a chain-to-environment table that differs between machines, and an environment deployed after generation is found (checked on localhost). Remains: the accessors and the "another ABI in sepolia" warning still come from every records folder present, `deployments/localhost` included. Round 1's description:

`rocketh-forge solidity` reads every folder of `deployments/`, including `deployments/localhost` (git-ignored). So `Deployments.g.sol` differs between machines (`__rocketh_environmentForChain(31337)` returns "localhost" only where it exists), and a stale `localhost` folder from a previous anvil is read as if current. Harmless here, surprising when diffing generated code or debugging CI. Also: the sepolia records (made by Hardhat from an older version of the contract) give a warning, "deployment "GreetingsRegistry" is a ...GreetingsRegistry in fixture but a contract with another ABI in sepolia; its accessor returns the first", which is right but a forge user cannot act on it short of upgrading sepolia.

### 11. low: `forge coverage` reports the generated files

**Remains** in round 2, now for `Deployments.g.sol` only (`RockethDeployer.g.sol` is gone).

`generated/solidity/Deployments.g.sol` and `RockethDeployer.g.sol` show up in the coverage table and lower the totals. `--no-match-coverage generated` fixes it; the README could say so.

### 12. low: what Solidity cannot see

**Remains** in round 2: the template still reads `admin` from the record's `linkedData` with `vm.readFile`.

A forge test reads a deployment's address, code and constructor arguments, but not its `linkedData` (the deploy script's `prefix` and `admin`) nor the named accounts (`admin` is account 1 here). The ported tests read `admin` from the record's `linkedData` with `vm.readFile` and the record's path (which they have to know), and hard-code the empty prefix. Recommendations: a `deployer.linkedData(name)` returning the JSON (forge's `vm.parseJson*` does the rest), and `deployer.namedAccount("admin")` for the fixture.

### 13. low: the fixture run prints the whole deployment

**Resolved in round 2** (rocketh `4ce867bf`): the fixture run prints only warnings, errors and the deploy scripts' own `console.log`; `--verbose` shows the progress. Round 1's description:

`rocketh-forge solidity` prints every deploy log and the deploy script's own `console.log` ("Current message for deployer"), which makes it noisy in `pnpm test`. A `--quiet` (or logging at warn by default, since the fixture is not a deployment the user looks at) would help.

### 14. info: packing @rocketh/forge before the version bump gives a wrong peer range

**Remains**: the round 2 pack still declares `"@rocketh/node": "^0.23.0"` and `"@rocketh/core": "0.27.0"`; a release-time check.

The packed `@rocketh/forge` declares `"@rocketh/node": "^0.23.0"` as a peer, which the published `@rocketh/node@0.23.0` satisfies but cannot work with (it has no `./typed-artifacts` export, which `rocketh-forge` imports; not tried, read from the package's `exports`). Fine once changesets bump `@rocketh/node` to 0.24.0 before publishing, but worth a check in the release: the peer should be the version that ships `typed-artifacts`. `@rocketh/core` is pinned exactly (`"0.27.0"`, from `workspace:*`), so a later core patch makes two copies.

### 15. medium: `rocketh-verify` submits the proxy alias, and cannot mark a proxy

**Remains** (outside `@rocketh/forge`; round 2 did not touch it). **Fixed by rocketh PR #323**, tested on Sepolia in round 3 (see "Round 3: rocketh-verify from rocketh PR #323"): the alias is skipped, `--names` exists, the proxy is marked; but a proxy Etherscan similar-matches while its submission is queued ("Already Verified" from `checkverifystatus`) is reported as a failure and not marked until a second run.

`deployViaProxy` writes three records; `GreetingsRegistry` has the proxy's address and `argsData` but the implementation's metadata (its `compilationTarget` is `src/GreetingsRegistry/GreetingsRegistry.sol:GreetingsRegistry`). `rocketh-verify etherscan` submits every record, the alias first (alphabetical), so it asks Etherscan to verify the implementation's sources at the proxy's address, with the proxy's constructor arguments. Seen on the first run, before Etherscan had indexed the proxy:

```
verifying GreetingsRegistry (0x13b81d3912c9bdbbc0c4e34e52c8142ba92ed8cd) ...
contract GreetingsRegistry failed to submit : "NOTOK" : "Unable to locate ContractCode at 0x13b8..."
```

Once indexed, that submission can only fail (and spends a rate-limited call); here it did no harm, because Etherscan had already matched the `EIP173Proxy` bytecode to an earlier verification, so the alias was "already verified" by the time it was tried. A proxy whose bytecode Etherscan does not know yet would get a failed verification for the alias before its own record is tried. There is also no way to mark the proxy: Etherscan's `verifyproxycontract` had to be called by hand:

```bash
curl -X POST "https://api.etherscan.io/v2/api?chainid=11155111" -d module=contract -d action=verifyproxycontract \
  -d address=<proxy> -d expectedimplementation=<implementation> -d apikey=$ETHERSCAN_API_KEY
```

The CLI also has no option to pick deployments (`deploymentNames` exists in `run()`'s options but not on the command line). Recommendations: skip a record that has an `implementation` field (or shares its address with a `<name>_Proxy` record); after verifying `<name>_Proxy` and `<name>_Implementation`, call `verifyproxycontract` (and Blockscout's equivalent); expose `--deployments <names>`.

### 16. low: `rocketh-verify etherscan` neither paces nor retries

**Remains** (outside `@rocketh/forge`; round 2 did not touch it). **Fixed by rocketh PR #323**, tested on Sepolia in round 3: no rate limit with the default pacing, the rate-limit and not-indexed retries work.

Without `--min-interval`, the first run hit "Max calls per sec rate limit reached (3/sec)" on 2 of 3 contracts (each contract makes a `getabi` call then a submission). Right after a deploy, Etherscan answers "Unable to locate ContractCode" for about a minute, longer for a contract made by a factory (the create2 implementation), and the tool gives up on it. Both are transient; the user re-runs. Recommendations: a default interval of about 350 ms for Etherscan, and a few retries with a delay on "Unable to locate ContractCode" and on the rate-limit message.

### 17. medium (forge, not rocketh): `forge script --broadcast` underestimates gas on today's Sepolia

**Remains** (forge's behaviour; not re-run in round 2, which sent no Sepolia transaction).

Sepolia charges far more gas than forge's local EVM (`prague`): the proxy deployment used 4,370,704 gas, the implementation 7,135,799, and the TS script's `setMessage` 579,901, against 179,388 for the same call in `cast call --trace` (local execution) and 766,077 from the node's `eth_estimateGas`. Probably a later hardfork's repricing, not identified further. rocketh is not affected (it asks the node to estimate; the TS script passes `gas: 1000000`), but `forge script` sets the gas limit from its local simulation (247,778 here), so the transaction is mined and fails out of gas, which costs a transaction:

```bash
pnpm script sepolia-forge-spike script/SetMessage.s.sol --sig "run(string)" "..." --broadcast --private-key <key>
# Error: Transaction Failure: 0xccc25c98...   (gasUsed 244,289 of a 247,778 limit, status 0)
```

`--skip-simulation` (forge then estimates through the node) works. Recommendation for the template: say so next to `pnpm script` in the README, or put `--skip-simulation` in the script for non-local environments. Done in round 3: the `script` command always passes `--skip-simulation` (see "Round 3"), and the README says why. Since ldenv 0.9.0 it is passed for every environment but `localhost`: `@@?{ROCKETH_ENVIRONMENT!=localhost:+--skip-simulation}`. The fork tests are unaffected in what they assert, but their gas numbers are the local EVM's, not Sepolia's.

### 18. low: addresses in rocketh's deploy log and records are not consistently checksummed

**Remains** (outside `@rocketh/forge`; round 2 did not touch it).

The deploy log prints the implementation as `0xc7e5727816279E6D4c3Ef78fEe15D3E9Eb4b82E6` and the proxy as `0x13b81d3912c9bdbbc0c4e34e52c8142ba92ed8cd` (also lowercase in the `GreetingsRegistry` and `GreetingsRegistry_Proxy` records). Cosmetic, but it makes grepping a record for an address copied from Etherscan miss.

### Template-side friction (not rocketh)

All three fixed on this branch (see "Round 3" above).

- `pnpm deploy` is pnpm's own command: inside `contracts/` it has to be `pnpm run deploy` (already true on `main`; the root's `pnpm contracts:deploy` is fine). The README, `rocketh/config.ts` and a test comment now say `pnpm run deploy`; the script keeps its name, as on `main`.
- The template pinned `ldenv@^0.6.0`, whose syntax (`@@ETH_NODE_URI_:MODE`, extra arguments going to the FIRST of several `~~` commands) differs from the current ldenv README (`@@{ETH_NODE_URI_@@MODE}`), which is what one reads on npm. Now on `ldenv@^0.8.0`.
- forge's default EVM version for solc 0.8.28 is `prague` (Hardhat 3 used `cancun`); a chain without Pectra needs `evm_version` in `foundry.toml`. Now pinned to `prague` with a comment, and a README note.

## What a forge user still needs, Hardhat-free

| Need                                                         | Today on this branch                                                                                                                                                                         |
| ------------------------------------------------------------ | -------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| Compile, test, fuzz, coverage                                | forge, as usual                                                                                                                                                                              |
| Typed artifacts for TS deploy scripts                        | `rocketh-forge artifacts`                                                                                                                                                                    |
| Deploy, re-deploy, proxies, deterministic addresses, records | `rocketh` CLI, works                                                                                                                                                                         |
| Read deployments in forge tests and scripts                  | `rocketh-forge solidity`, works, `vm.prank` included since round 2 (frictions 2, 12)                                                                                                         |
| Verification                                                 | `rocketh-verify`, works with `use_literal_content = true`, which `rocketh-forge artifacts` now asks for (friction 1); verified on Sepolia Etherscan, proxy marked by hand (frictions 15, 16) |
| Export for a frontend, docs                                  | `rocketh-export`, `rocketh-doc`, work                                                                                                                                                        |
| Keys: mnemonic, Foundry keystore, hardware wallet            | only `privateKey` (friction 8)                                                                                                                                                               |
| TS tests with fixtures                                       | anvil plus a hand-written `loadFixture` (frictions 4, 5, 6)                                                                                                                                  |
| Fork rehearsal                                               | anvil `--fork-url` and `rocketh --is-fork`; configured, not run                                                                                                                              |
| Deploy scripts in Solidity                                   | out of scope by ADR 0018                                                                                                                                                                     |
| A gas report of the deployment                               | `rocketh` prints totals; forge's `--gas-report` covers tests                                                                                                                                 |

## Recommendations, in order

Round 2 status: 1 done for `@rocketh/forge` (the verifier half awaits a `@rocketh/verifier` release), 3 done, 6 done; 2, 4 and 5 remain.

1. Fix the verification trap (friction 1): a warning in `rocketh-forge artifacts`, `use_literal_content = true` in every `foundry.toml` the docs show, a clear `rocketh-verify` error.
2. Make `forge test` work before the first `rocketh-forge solidity` (friction 2), or at least make generating the stubs cheap.
3. Make accessors safe under `vm.prank` / `vm.expectRevert` (friction 3).
4. Revert reasons on mined reverts (friction 4) and a provider-agnostic `loadFixture` (friction 6): together they make TS tests on anvil as pleasant as under Hardhat.
5. Signer protocols for a mnemonic and Foundry's keystore (friction 8), and a proper error for an empty key (friction 7).
6. Project-level options for `rocketh-forge` (friction 9).
