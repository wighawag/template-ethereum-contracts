# Ethereum Smart Contract Development Template

A production-ready template for developing EVM smart contracts using [Hardhat v3](https://hardhat.org/) and [hardhat-deploy v2](https://rocketh.dev/hardhat-deploy/) with the [rocketh](https://rocketh.dev/documentation/) deployment system.

The documentation of what this template uses is at [rocketh.dev/hardhat-deploy](https://rocketh.dev/hardhat-deploy/), whose guides are written from this template.

## Why This Template?

### hardhat-deploy + rocketh vs Ignition

While Hardhat's official [Ignition](https://hardhat.org/ignition) plugin offers a robust deployment system, it comes with a rigid DSL that limits flexibility. This template uses **hardhat-deploy + rocketh** which provides:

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
│   ├── deploy/                   # Deployment scripts
│   ├── deployments/              # Deployment artifacts per network
│   ├── generated/                # Auto-generated artifacts and ABIs
│   ├── rocketh/                  # Rocketh configuration
│   │   ├── config.ts             # Account & extension configuration
│   │   ├── deploy.ts             # Deploy script setup
│   │   └── environment.ts        # Environment setup for tests/scripts
│   ├── scripts/                  # Utility scripts
│   └── test/                     # TypeScript tests
├── package.json                  # Root monorepo configuration
└── pnpm-workspace.yaml           # PNPM workspace definition
```

## Initial Setup

### Prerequisites

- [Node.js](https://nodejs.org/) (v22+)
- [pnpm](https://pnpm.io/)

### Installation

```bash
pnpm i
```

We also recommend installing [Zellij](https://zellij.dev/) for an optimal development experience with `pnpm start`.

## Usage

### Compile Contracts

```bash
pnpm contracts:compile
```

This runs both Solidity and TypeScript compilation.

### Watch Mode (Auto-Rebuild)

Run in a separate terminal for automatic recompilation on changes. Together with the redeploy watcher of the contracts package (`pnpm deploy:watch localhost --ts ./exports/deployments.ts` in `contracts/`, which `pnpm start` runs for you), this is Hot Contract Replacement, see [Development workflow](https://rocketh.dev/hardhat-deploy/development-workflow/):

> async: `run this in a separate terminal`

```bash
pnpm contracts:compile:watch
```

### Run Tests

```bash
pnpm contracts:test
```

This runs both:

- **Solidity tests** (forge-style, using `forge-std`)
- **TypeScript tests** (using Node.js test runner with `earl` assertions)

### Local Development

Start a local Ethereum node:

> async: `run this in a separate terminal`

```bash
pnpm contracts:node:local
```

Deploy to localhost:

```bash
pnpm contracts:deploy localhost --skip-prompts
```

### Deploy to Networks

1. Declare the network in [`contracts/rocketh/config.ts`](contracts/rocketh/config.ts), with the accounts rocketh signs with there (`sepolia` is already declared, copy it):

```typescript skip
sepolia: {
  chain: 11155111,
  overrides: {
    localAccounts: { mnemonic: configVariable("MNEMONIC_sepolia") },
  },
},
```

`deployer: { default: 0 }` is then the first account of that mnemonic. A network you do not declare uses the accounts of its Hardhat network instead (`MNEMONIC_<network>`, or `MNEMONIC`, see [Environment Variables](#environment-variables)).

2. Give the mnemonic, in Hardhat's encrypted keystore (run it in `contracts/`):

```bash skip
pnpm hardhat keystore set MNEMONIC_sepolia
```

or as an environment variable in `contracts/.env.local`, which wins over the keystore:

```bash skip
MNEMONIC_sepolia="your mnemonic phrase"
ETHERSCAN_API_KEY=<api-key>  # For verification
```

3. Deploy. The address of each account is printed before you confirm:

```bash skip
pnpm contracts:deploy <network>
```

### Execute Scripts

Run scripts against a deployed contract:

```bash skip
pnpm contracts:execute <network> scripts/setMessage.ts "hello"
```

Or execute in a forked environment:

```bash skip
pnpm contracts:fork:execute <network> scripts/setMessage.ts "Hello world"
```

A fork runs as the accounts of the network it forks, so it needs their mnemonic too, but [signs nothing with it](https://rocketh.dev/documentation/fork-runs/). To run it without the mnemonic, as the test accounts, add `whenForked: { localAccounts: null }` to the network's entry.

### Verify Contracts

```bash skip
pnpm contracts:verify <network>
```

### Rehearse a Safe-owned upgrade on a fork

The whole flow is explained step by step, with what each step does and why, in [A Safe-owned project, end to end](https://rocketh.dev/documentation/safe-owned-project/), which follows this branch.

This branch makes a Safe the owner of the `GreetingsRegistry` proxy on Sepolia (`admin` in `contracts/rocketh/config.ts`). Deploying is unchanged, since the deployer creates the proxy. Upgrading is not: the upgrade call has to come from the Safe, and rocketh holds no key for it. A fork rehearsal runs that upgrade against a copy of Sepolia, impersonating the Safe, so you see the whole upgrade succeed and get the exact transactions the Safe will have to send.

The Safe is created by the deploy scripts themselves (`contracts/deploy/000_deploy_safe.ts`), through Safe's own factory (v1.4.1), so it is a regular Safe that the Safe app shows to its owner. Its owner is account 1 of the project mnemonic, with a threshold of 1, and both are set in `contracts/rocketh/safe.ts`. Its address follows from those parameters, which is how `contracts/rocketh/config.ts` can name it as `admin` before it exists. Change the owners there (before the first deployment) to use your own keys.

You need [anvil](https://getfoundry.sh/) and `ETH_NODE_URI_sepolia` in `contracts/.env.local` (a plain URL: `fork:node` hands it to anvil, so the `SECRET` form does not work there).

1. Deploy for real. This creates the Safe, then a new `GreetingsRegistry` proxy owned by it. `--reset` starts Sepolia's records afresh on this branch (`main` keeps its own), because the proxy recorded there has another owner and rocketh refuses to change an owner itself. The deployer (account 0) pays for both, so it needs some Sepolia ETH:

   ```bash skip
   pnpm contracts:deploy sepolia --reset
   ```

2. Change the contract. Here, set `prefix` in `contracts/deploy/001_deploy_greetings_registry.ts` to something new (`'v2: '`): the implementation changes, so the proxy needs an upgrade, which only the Safe can do.

3. Start a fork of Sepolia, in its own terminal. It listens on `http://127.0.0.1:8545`:

   ```bash skip
   pnpm contracts:fork:node sepolia
   ```

4. Rehearse:

   ```bash skip
   pnpm contracts:fork:rehearse sepolia
   ```

   The run reads `deployments/sepolia`, writes nothing back, deploys the new implementation as the deployer, and executes the upgrade as the Safe. It needs the project's mnemonic (`MNEMONIC_sepolia`) to know the deployer's address, and signs nothing with it: the fork node sends for both. Every transaction it sent is written, in order, to `contracts/fork-batch.json`. The ones marked `"signability": "impersonated"` are what the Safe has to execute for real.

   The Safe holds no ETH, and on a fork it is the Safe that sends (and so pays for) its calls. `whenForked: {fundImpersonatedAccounts: true}` in `contracts/rocketh/config.ts` has rocketh lend it the ETH for each transaction and take it back once mined, so its balance ends where it would have been. You can rehearse again on the same anvil node: the upgrade is then already done on the fork, so restart anvil to rehearse it from scratch.

5. Upgrade for real. The run deploys the new implementation, then stops at the upgrade and prints the Safe transaction (`to` and `data`). Open the Safe in the Safe app with account 1 of the mnemonic (its owner), execute that transaction with the Transaction Builder, paste its hash when asked, and the run continues:

   ```bash skip
   pnpm contracts:deploy sepolia
   ```

6. Run it once more. There is nothing left to do, so it sends nothing.

## Zellij Development Environment

[Zellij](https://zellij.dev/) is a terminal multiplexer (like tmux) with a preconfigured layout for this template.

Start the full development environment:

```bash skip
pnpm start
```

This launches:

- A local Ethereum node
- Auto-compilation on file changes
- Auto-deployment on changes
- Auto-testing on changes
- An interactive shell for running scripts

## Configuration

### Named Accounts

Configure accounts in [`contracts/rocketh/config.ts`](contracts/rocketh/config.ts) (see [Named accounts and signers](https://rocketh.dev/documentation/named-accounts/)):

```typescript skip
export const config = {
  accounts: {
    deployer: { default: 0 }, // The network's first account
    admin: { default: 1 }, // Second account
  },
  // ...
} as const satisfies UserConfig;
```

### Network Configuration

Networks are configured in [`contracts/hardhat.config.ts`](contracts/hardhat.config.ts) using helper functions (see [Networks and accounts from the environment](https://rocketh.dev/hardhat-deploy/networks/)):

The accounts of the networks you deploy to are declared in `contracts/rocketh/config.ts`, see [Deploy to Networks](#deploy-to-networks).

- `addNetworksFromEnv()`: Auto-configure networks from `ETH_NODE_URI_*` environment variables
- `addNetworksFromKnownList()`: Add configurations for well-known networks
- `addForkConfiguration()`: Enable forking mode via `HARDHAT_FORK` env var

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

Located in `contracts/test/`, using Node.js test runner and `earl` assertions (see [Tests with Hardhat fixtures](https://rocketh.dev/hardhat-deploy/tests/)):

```typescript skip
import { expect } from "earl";
import { describe, it } from "node:test";
import { network } from "hardhat";
import { setupFixtures } from "./utils/index.js";

const { provider, networkHelpers } = await network.connect();
const { deployAll } = setupFixtures(provider);

describe("GreetingsRegistry", function () {
  it("should set and retrieve messages", async function () {
    const { env, GreetingsRegistry, unnamedAccounts } =
      await networkHelpers.loadFixture(deployAll);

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

Located alongside contracts with `.t.sol` extension, using forge-std:

```solidity
import {Test} from "forge-std/Test.sol";
import {GreetingsRegistry} from "./GreetingsRegistry.sol";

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

To see exactly what a consumer installs, `pnpm contracts:pack` builds the package and writes it as `contracts/package.tgz`, the file `npm publish` would upload.

### Dependencies of the Published Package

The compiled `rocketh` folder and deploy scripts import rocketh at runtime, so `contracts/package.json` declares what they need for the projects that install the package:

- the rocketh extensions (`@rocketh/deploy`, `@rocketh/proxy`, `@rocketh/read-execute`, `@rocketh/unknown-signer`, `@rocketh/viem`) are `dependencies`: they are this package's choice, and its deploy scripts run with them;
- `rocketh` and `viem` are `peerDependencies` (and `devDependencies`, for working on the package): the deploy scripts run against the environment the consumer's rocketh creates, so they use the consumer's copy, and a consumer on an incompatible rocketh gets an `unmet peer` warning at install instead of a second rocketh.

Anything else stays a `devDependency`. When you add an extension in `contracts/rocketh/config.ts`, add it to `dependencies`.

## Environment Variables

| Variable                 | Description                                   |
| ------------------------ | --------------------------------------------- |
| `ETH_NODE_URI_<network>` | RPC endpoint for the network                  |
| `MNEMONIC_<network>`     | Mnemonic for account derivation               |
| `MNEMONIC`               | Fallback mnemonic if network-specific not set, for a network with no `localAccounts` in `rocketh/config.ts` |
| `ETHERSCAN_API_KEY`      | API key for contract verification             |

Set `SECRET` as the value to use Hardhat's secret store:

```bash skip
ETH_NODE_URI_mainnet=SECRET  # Uses configVariable('SECRET_ETH_NODE_URI_mainnet')
```

`MNEMONIC_<network>=SECRET` works the same way, but not for a network that declares `localAccounts` in `rocketh/config.ts`, as `sepolia` does: there, leave the variable unset and its value is found in the keystore. If you had `MNEMONIC_sepolia=SECRET`, remove that line and rename the stored secret (in `contracts/`):

```bash skip
pnpm hardhat keystore rename SECRET_MNEMONIC_sepolia MNEMONIC_sepolia
```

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
