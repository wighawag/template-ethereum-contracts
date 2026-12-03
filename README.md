# Ethereum Smart Contract Development Template

A template for developing EVM smart contracts with [Foundry](https://getfoundry.sh) (`forge` compiles and tests, `anvil` is the local node) and the [rocketh](https://rocketh.dev/documentation/) deployment system, through [`@rocketh/forge`](https://github.com/wighawag/rocketh/blob/main/packages/rocketh-forge/README.md).

> This is the `spike/forge` branch: the `main` branch of this template uses Hardhat 3 and hardhat-deploy. `@rocketh/forge` is not published yet, so it is installed from the tarballs in `vendor/rocketh/` (see [SPIKE-NOTES.md](SPIKE-NOTES.md)).

The documentation of what this template uses is at [rocketh.dev/documentation](https://rocketh.dev/documentation/), see [Get started without Hardhat](https://rocketh.dev/documentation/getting-started/) in particular.

## Why This Template?

### forge + rocketh

Foundry deploys with `forge script`, whose deploy logic is Solidity run in a simulated EVM before it is broadcast. This template keeps forge for what it does best (compiling, testing, fuzzing) and deploys with **rocketh**, which provides:

- **Hot Contract Replacement (HCR)**: The equivalent of HMR (Hot Module Replacement) for smart contracts. Edit your contracts and see changes live while developing your app or game. This uses proxy patterns with a set of conventions to make it work seamlessly (see [Development workflow](https://rocketh.dev/hardhat-deploy/development-workflow/)).
- **Intuitive Deployment Scripts**: Write deployment logic in plain TypeScript.
- **Flexible Proxy Patterns**: Declarative proxy deployment with `deployViaProxy` for upgradeable contracts.
- **Universal Deploy Scripts**: Thanks to rocketh, the deploy script can run in any environment, nide, browser, etc...

### Monorepo Structure

This template is organized as a monorepo, making it easy to:

- Add a web frontend in a separate `web/` folder
- Import contract artifacts, ABIs, and types from the `contracts` package
- Share deployment information across packages
- Publish contracts as an npm package for external consumption

## Project Structure

```
.
├── contracts/                    # Smart contracts package
│   ├── src/                      # Solidity source files
│   ├── deploy/                   # Deployment scripts (TypeScript, run by rocketh)
│   ├── deployments/              # Deployment records per environment
│   ├── generated/                # Typed artifacts and ABIs, and the Solidity accessors (not committed)
│   ├── rocketh/                  # Rocketh configuration
│   │   ├── config.ts             # Accounts, environments & extensions
│   │   ├── deploy.ts             # Deploy script setup
│   │   └── environment.ts        # Environment setup for tests/scripts
│   ├── script/                   # forge scripts (Solidity)
│   ├── scripts/                  # TypeScript scripts
│   ├── test/solidity/            # forge tests
│   ├── test/js/                  # TypeScript tests (on anvil)
│   ├── foundry.toml              # forge configuration
│   └── remappings.txt            # npm packages forge imports from
├── vendor/rocketh/               # @rocketh/forge and @rocketh/node, unpublished, as tarballs
├── package.json                  # Root monorepo configuration
└── pnpm-workspace.yaml           # PNPM workspace definition
```

## Initial Setup

### Prerequisites

- [Node.js](https://nodejs.org/) (v22+)
- [pnpm](https://pnpm.io/)
- [Foundry](https://getfoundry.sh) (`forge` and `anvil` on the `PATH`)

### Installation

```bash
pnpm i
```

We also recommend installing [Zellij](https://zellij.dev/) for an optimal development experience with `pnpm start`.

## The forge flow

Contracts are compiled and tested by forge; deploy scripts are TypeScript, run by rocketh. `@rocketh/forge` (its `rocketh-forge` command) is the bridge, in both directions:

1. `forge build --skip test --skip script` compiles `src/` into `out/`. Tests and scripts are skipped because they import `generated/solidity/`, which does not exist yet on a fresh clone.
2. `rocketh-forge artifacts` turns `out/` into typed artifacts, `generated/artifacts/` and `generated/abis/`: the same modules hardhat-deploy generates for a Hardhat project, so `deploy/` and `rocketh/` import `artifacts.GreetingsRegistry` as before. `pnpm compile` is these two steps. The TypeScript mode is set once, in `contracts/package.json` under `"rocketh-forge"` (`{"artifacts": {"mode": "typescript"}}`), so every `rocketh-forge` invocation, including the one a stale fixture suggests, uses it.
3. `rocketh -e <environment>` runs `deploy/` against the environment's node (`anvil` for `localhost`), and records the deployments in `deployments/<environment>/`. `pnpm contracts:deploy <environment>` from the root, `pnpm run deploy <environment>` inside `contracts/` (there, `pnpm deploy` is pnpm's own command, not the script).
4. `rocketh-forge solidity` runs `deploy/` on a fresh anvil (chain 31337, started and stopped for the run), takes its state as the **fixture**, and writes `generated/solidity/Deployments.g.sol`: a `Deployer` with one typed accessor per deployment, so a forge test or script reads `getDeployer().GreetingsRegistry()`. `pnpm fixture` runs it; it prints only warnings and the deploy scripts' own `console.log` (`pnpm fixture --verbose` shows the deployment's progress).
5. `forge test` runs the tests. A test that calls `getDeployer()` starts from the fixture, which is what your deploy scripts deploy; `ROCKETH_ENVIRONMENT=<environment> forge test --fork-url <its node>` runs the same tests against a deployment rocketh recorded.

Run steps 1, 2 and 4 again when a contract or a deploy script changes. A test reading a fixture older than the contracts fails in `setUp()` with the command to run.

## Usage

### Compile Contracts

```bash
pnpm contracts:compile
```

This runs `forge build` and `rocketh-forge artifacts`.

### Watch Mode (Auto-Rebuild)

Run in a separate terminal for automatic recompilation on changes. Together with the redeploy watcher of the contracts package (`pnpm deploy:watch localhost --ts ./exports/deployments.ts` in `contracts/`, which `pnpm start` runs for you), this is Hot Contract Replacement, see [Development workflow](https://rocketh.dev/hardhat-deploy/development-workflow/) (written for hardhat-deploy, the watcher works the same on anvil):

> async: `run this in a separate terminal`

```bash
pnpm contracts:compile:watch
```

### Run Tests

```bash
pnpm contracts:test
```

This compiles, makes the fixture (`rocketh-forge solidity`), and runs both:

- **Solidity tests** (`forge test`, using `forge-std`): unit tests that construct the contract themselves, and tests of the deployment that read it from the fixture through `getDeployer()`
- **TypeScript tests** (Node.js test runner with `earl` assertions): the deploy scripts run on an anvil the test starts and stops, and the tests use rocketh's `read` / `execute` as an app would

### Local Development

Start a local Ethereum node (anvil):

> async: `run this in a separate terminal`

```bash
pnpm contracts:node:local
```

Deploy to localhost:

```bash
pnpm contracts:deploy localhost --skip-prompts
```

### Deploy to Networks

1. Declare the network in [`contracts/rocketh/config.ts`](contracts/rocketh/config.ts): an environment naming its chain, its endpoint, and a key for each account that signs there (`sepolia` is already declared):

```typescript skip
accounts: {
  deployer: { default: 0, sepolia: `privateKey:${process.env.DEPLOYER_PRIVATE_KEY}` },
},
environments: { sepolia: { chain: 11155111 } },
chains: { 11155111: { rpcUrl: process.env.ETH_NODE_URI_sepolia } },
```

2. Configure your environment variables in `contracts/.env.<network>.local` (ldenv loads it for that network):

```bash skip
ETH_NODE_URI_sepolia=<endpoint-url>
DEPLOYER_PRIVATE_KEY=0x<private key>
ETHERSCAN_API_KEY=<api-key>  # For verification
```

3. Deploy:

```bash skip
pnpm contracts:deploy <network>
```

To rehearse on a fork first, start anvil forking the network, and deploy to it as a fork (records are read, not written):

> async: `run this in a separate terminal`

```bash skip
pnpm contracts:node:fork sepolia
```

```bash skip
pnpm contracts:fork:deploy sepolia
```

### Execute Scripts

Run TypeScript scripts against a deployed contract:

```bash skip
pnpm contracts:execute <network> scripts/setMessage.ts "hello"
```

Or execute in a forked environment (against `pnpm contracts:node:fork <network>`):

```bash skip
pnpm contracts:fork:execute <network> scripts/setMessage.ts "Hello world"
```

Or run a forge script, which finds the contract by name through `getDeployer()` (needs `pnpm contracts:fixture` once; forge signs with its own key options, not with rocketh's named accounts):

```bash skip
pnpm contracts:script <network> script/SetMessage.s.sol --sig "run(string)" "hello" --broadcast --private-key <key>
```

On every environment but `localhost`, the `script` command passes `--skip-simulation` (with ldenv 0.9's `@@?{ROCKETH_ENVIRONMENT!=localhost:+--skip-simulation}`, which drops the argument on localhost), so forge asks the node for each transaction's gas limit instead of taking it from its own simulation: on a live network (Sepolia today) the gas a call uses can be far above what forge's local EVM measures, and a transaction sent with the simulated limit is mined and fails out of gas. On anvil both agree, so it is not needed there.

### Verify Contracts

```bash skip
pnpm contracts:verify <network>
```

## Zellij Development Environment

[Zellij](https://zellij.dev/) is a terminal multiplexer (like tmux) with a preconfigured layout for this template.

Start the full development environment:

```bash skip
pnpm start
```

This launches:

- A local Ethereum node (anvil)
- Auto-compilation on file changes (forge build and typed artifacts)
- Auto-deployment on changes
- Auto-testing on changes
- An interactive shell for running scripts

## Configuration

### Named Accounts

Configure accounts in [`contracts/rocketh/config.ts`](contracts/rocketh/config.ts) (see [Named accounts and signers](https://rocketh.dev/documentation/named-accounts/)):

```typescript skip
export const config = {
  accounts: {
    deployer: { default: 0 }, // the node's first account (anvil's)
    admin: { default: 1 }, // its second
  },
  // ...
} as const satisfies UserConfig;
```

### Network Configuration

Networks are environments in [`contracts/rocketh/config.ts`](contracts/rocketh/config.ts), each naming its chain, with the chain's endpoint under `chains` (see [Environments and chains](https://rocketh.dev/documentation/environments/)). An environment is declared explicitly: there is no list of known networks to pick from.

### forge Configuration

[`contracts/foundry.toml`](contracts/foundry.toml) sets what the rocketh side relies on:

- `solc_version`: the compiler of `src/`, and the one `rocketh-forge solidity` compiles `Deployments.g.sol` for (a contract built by another version gets an interface instead of its type);
- `evm_version = "prague"`: forge's default for solc 0.8.28, pinned so that a forge upgrade does not change the bytecode. A chain that has not activated Pectra needs an older version (`"cancun"`, `"shanghai"`, ...), set before deploying there;
- `optimizer` on: the deployments are made from this build, and the fixture with it;
- `use_literal_content = true`: the solc metadata, which rocketh records with each deployment, keeps the sources, which `rocketh-verify` submits to block explorers;
- `fs_permissions` to read `./generated` and `./deployments`: the generated Solidity reads the fixture and the deployment records at test time;
- `libs = ["node_modules"]`, with [`remappings.txt`](contracts/remappings.txt): dependencies (`forge-std`, `@rocketh/proxy`) are npm packages, not git submodules.

### Rocketh Extensions

Extensions provide deployment functionality. Configure in [`contracts/rocketh/config.ts`](contracts/rocketh/config.ts):

```typescript skip
import * as deployExtension from "@rocketh/deploy";
import * as deployProxyExtension from "@rocketh/proxy";
import * as readExecuteExtension from "@rocketh/read-execute";
import * as viemExtension from "@rocketh/viem";

const extensions = {
  ...deployExtension, // Basic deploy function
  ...readExecuteExtension, // read/execute helpers
  ...deployProxyExtension, // deployViaProxy for upgradeable contracts
  ...viemExtension, // viem client integration
};
```

## Writing Deploy Scripts

Deploy scripts are located in `contracts/deploy/` and are executed in order (prefixed with numbers, see [Deploy scripts](https://rocketh.dev/documentation/deploy-scripts/)):

```typescript skip
import { deployScript, artifacts } from "../rocketh/deploy.js";

export default deployScript(
  async (env) => {
    const { deployer, admin } = env.namedAccounts;

    // Deploy an upgradeable contract
    const deployment = await env.deployViaProxy(
      "GreetingsRegistry",
      {
        account: deployer,
        artifact: artifacts.GreetingsRegistry,
        args: ["prefix:"],
      },
      {
        owner: admin,
        linkedData: {
          /* metadata stored with deployment */
        },
      },
    );

    // Interact with the deployed contract
    const contract = env.viem.getContract(deployment);
    const message = await contract.read.messages([deployer]);
  },
  { tags: ["GreetingsRegistry"] },
);
```

## Writing Tests

### TypeScript Tests

Located in `contracts/test/js/`, using Node.js test runner and `earl` assertions. `setupFixtures` (in `test/js/utils/`) starts an anvil on a free port (with `anvilFixtureChain` from `@rocketh/forge`), runs the deploy scripts on it once, and gives each test that state back with `evm_snapshot` / `evm_revert`:

```typescript skip
import { expect } from "earl";
import { after, describe, it } from "node:test";
import { setupFixtures } from "./utils/index.js";

const { loadFixture, close } = await setupFixtures();

describe("GreetingsRegistry", function () {
  after(close);

  it("should set and retrieve messages", async function () {
    const { env, GreetingsRegistry, unnamedAccounts } = await loadFixture();

    const greeter = unnamedAccounts[0];
    await env.execute(GreetingsRegistry, {
      functionName: "setMessage",
      args: ["hello"],
      account: greeter,
    });

    const message = await env.read(GreetingsRegistry, {
      functionName: "messages",
      args: [greeter],
    });
    expect(message).toEqual("hello");
  });
});
```

### Solidity Tests

Located in `contracts/test/solidity/` with the `.t.sol` extension, using forge-std. A unit test constructs the contract itself:

```solidity
import {Test} from "forge-std/Test.sol";
import {GreetingsRegistry} from "src/GreetingsRegistry/GreetingsRegistry.sol";

contract GreetingsRegistryTest is Test {
    GreetingsRegistry internal registry;

    function setUp() public {
        registry = new GreetingsRegistry("");
    }

    function test_setMessageWorks() public {
        registry.setMessage("hello");
        assertEq(registry.messages(address(this)), "hello");
    }
}
```

A test of the deployment reads it by name from what `rocketh-forge solidity` generated: the proxy's accessor returns the implementation's contract at the proxy's address, and `GreetingsRegistry_Proxy()` the proxy itself, typed with an interface generated from its ABI (see [GreetingsRegistryDeployment.t.sol](contracts/test/solidity/GreetingsRegistry/GreetingsRegistryDeployment.t.sol)):

```solidity
import {Test} from "forge-std/Test.sol";
import {GreetingsRegistry} from "src/GreetingsRegistry/GreetingsRegistry.sol";
import {Deployer, getDeployer} from "../../../generated/solidity/Deployments.g.sol";

contract GreetingsRegistryDeploymentTest is Test {
    Deployer internal deployer;

    function setUp() public {
        deployer = getDeployer(); // the fixture, under a plain `forge test`
    }

    function test_proxyIsOwnedByAdmin() public view {
        assertEq(deployer.GreetingsRegistry_Proxy().owner(), 0x70997970C51812dc3A010C7d01b50e0d17dc79C8);
    }

    function test_storesTheMessageForTheCaller() public {
        vm.prank(address(1));
        deployer.GreetingsRegistry().setMessage("hello world");
        assertEq(deployer.GreetingsRegistry().messages(address(1)), "hello world");
    }
}
```

An accessor reads the deployment records with cheatcodes only, never with a call, so `vm.prank` and `vm.expectRevert` apply to the call made on what it returns: `vm.prank(alice); deployer.GreetingsRegistry().setMessage("hi");` sends `setMessage` from `alice`.

## Linting

Solidity linting is configured with [slippy](https://github.com/astrodevs-labs/slippy):

```bash
pnpm contracts:lint
```

## Publishing & Consuming Contracts

See [Share contracts between projects](https://rocketh.dev/documentation/sharing-contracts/).

### Package Exports

The contracts package exposes multiple entry points:

```json
{
  "exports": {
    "./deploy/*": "./dist/deploy/*",
    "./rocketh/*": "./dist/rocketh/*",
    "./artifacts/*": "./dist/generated/artifacts/*",
    "./abis/*": "./dist/generated/abis/*",
    "./deployments/*": "./deployments/*",
    "./src/*": "./src/*"
  }
}
```

### Using in Another Package

```typescript skip
// Import ABIs
import { Abi_GreetingsRegistry } from "template-ethereum-contracts/abis/GreetingsRegistry.js";

// Import deployment info
import GreetingsRegistry from "template-ethereum-contracts/deployments/sepolia/GreetingsRegistry.json";

// Import Solidity sources (for inheritance or verification)
// Reference: template-ethereum-contracts/src/GreetingsRegistry/GreetingsRegistry.sol
```

### Building for Publication

```bash
pnpm contracts:build
```

To see exactly what a consumer installs, `pnpm contracts:pack` builds the package and writes it as `contracts/package.tgz`, the file `npm publish` would upload. The published artifacts and ABIs are the ones `rocketh-forge artifacts` generated.

### Dependencies of the Published Package

The compiled `rocketh` folder and deploy scripts import rocketh at runtime, so `contracts/package.json` declares what they need for the projects that install the package:

- the rocketh extensions (`@rocketh/deploy`, `@rocketh/proxy`, `@rocketh/read-execute`, `@rocketh/signer`, `@rocketh/unknown-signer`, `@rocketh/viem`) are `dependencies`: they are this package's choice, and its deploy scripts run with them;
- `rocketh` and `viem` are `peerDependencies` (and `devDependencies`, for working on the package): the deploy scripts run against the environment the consumer's rocketh creates, so they use the consumer's copy, and a consumer on an incompatible rocketh gets an `unmet peer` warning at install instead of a second rocketh.

Anything else stays a `devDependency`. When you add an extension in `contracts/rocketh/config.ts`, add it to `dependencies`.

## Environment Variables

| Variable                 | Description                                                                                             |
| ------------------------ | ------------------------------------------------------------------------------------------------------- |
| `ETH_NODE_URI_<network>` | RPC endpoint for the network, read in `rocketh/config.ts` (and by `pnpm script` for forge)              |
| `DEPLOYER_PRIVATE_KEY`   | The deployer's key on a real network, in `.env.<network>.local`, read in `rocketh/config.ts`            |
| `ETHERSCAN_API_KEY`      | API key for contract verification                                                                       |
| `ROCKETH_ENVIRONMENT`    | Which deployments `getDeployer()` reads in a forge test or script (default: the fixture on chain 31337) |

The `contracts/` scripts load these with [ldenv](https://github.com/wighawag/ldenv): `.env`, `.env.local`, then `.env.<mode>` and `.env.<mode>.local`, the mode being the first argument (`pnpm run deploy sepolia` reads `.env.sepolia.local`). A script refers to a variable built from the mode as `@@{ETH_NODE_URI_@@MODE}`. The root scripts forward the mode with `ldrun`, which loads nothing: the package's `ldenv` loads its own files.

There is no mnemonic support and no secret store: rocketh signs with the `privateKey` protocol of `@rocketh/signer`, or with any signer protocol you register (see [Named accounts and signers](https://rocketh.dev/documentation/named-accounts/)).

## Adding a Web Frontend

Since this is a monorepo, you can easily add a web frontend:

1. Create a `web/` directory with your frontend framework
2. Add it to `pnpm-workspace.yaml`:
   ```yaml
   packages:
     - "contracts"
     - "web"
   ```
3. Import contracts in your frontend:

- ABIs
  ```typescript skip
  import { Abi_GreetingsRegistry } from "template-ethereum-contracts/abis/GreetingsRegistry.js";
  ```
- Artifacts

  ```typescript skip
  import { Artifact_GreetingsRegistry } from "template-ethereum-contracts/artifacts/GreetingsRegistry.js";
  ```

- Deployments

  ```typescript skip
  import GreetingsRegistry from "template-ethereum-contracts/deployments/sepolia/GreetingsRegistry.js";
  ```

- or event Deploy Scripts
  ```typescript skip
  import DeployScript from "template-ethereum-contracts/deploy/001_deploy_greetings_registry.js";
  ```

4. Use the export script to generate deployment info:
   ```bash skip
   pnpm contracts:export <network> --ts ../web/src/lib/deployments.ts
   ```

## License

MIT
