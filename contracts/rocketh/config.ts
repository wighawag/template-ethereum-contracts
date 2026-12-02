// ----------------------------------------------------------------------------
// Typed Config
// ----------------------------------------------------------------------------
import type {
	EnhancedEnvironment,
	UnknownDeployments,
	UserConfig,
} from 'rocketh/types';

// this one provide a protocol supporting private key as account
import {privateKey} from '@rocketh/signer';

// we define our config and export it as "config"
export const config = {
	accounts: {
		deployer: {
			// the node's first account: anvil holds its key
			default: 0,
			// on a real network rocketh signs with a key read from the environment
			//  (`.env.sepolia.local`, loaded by ldenv for `pnpm run deploy sepolia`)
			sepolia: `privateKey:${process.env.DEPLOYER_PRIVATE_KEY}`,
			'sepolia-forge-spike': `privateKey:${process.env.DEPLOYER_PRIVATE_KEY}`,
			'sepolia-verifier-test': `privateKey:${process.env.DEPLOYER_PRIVATE_KEY}`,
		},
		admin: {
			default: 1,
			// the owner the sepolia proxy was deployed with: an address rocketh holds no key for,
			//  so a step it has to sign goes through the unknown-signer flow
			sepolia: '0xe53cd71271acadbeb0f64d9c8c62bbddc8ca9e66',
			// the forge spike's own sepolia deployment: the deployer owns the proxy
			'sepolia-forge-spike': 'deployer',
			'sepolia-verifier-test': 'deployer',
		},
	},
	environments: {
		// `anvil` (pnpm node:local), on http://127.0.0.1:8545
		localhost: {
			chain: 31337,
		},
		sepolia: {
			chain: 11155111,
		},
		// a second sepolia deployment, made from the forge build (see SPIKE-NOTES.md)
		'sepolia-forge-spike': {
			chain: 11155111,
		},
		// a fresh copy of it, to test rocketh-verify right after a deployment (see SPIKE-NOTES.md)
		'sepolia-verifier-test': {
			chain: 11155111,
		},
	},
	chains: {
		11155111: {
			// unset, rocketh falls back to viem's public endpoint for the chain
			rpcUrl: process.env.ETH_NODE_URI_sepolia,
		},
	},
	data: {},
	signerProtocols: {
		privateKey,
	},
} as const satisfies UserConfig;

// then we import each extensions we are interested in using in our deploy script or elsewhere

// this one provide a deploy function
import * as deployExtension from '@rocketh/deploy';
// this one provide read,execute functions
import * as readExecuteExtension from '@rocketh/read-execute';
// this one provide a deployViaProxy function that let you declaratively
//  deploy proxy based contracts
import * as deployProxyExtension from '@rocketh/proxy';
// this one provide a viem handle to clients and contracts
import * as viemExtension from '@rocketh/viem';
// this one provide withUnknownSignerPolicy, to choose for one call what happens when its `from`
//  is an account rocketh cannot sign for (a Safe or multisig that owns your contracts).
//  rocketh handles such a call itself, with or without this extension: from a terminal it
//  pauses, prints the transaction, and you paste back the hash once you executed it
//  (https://rocketh.dev/documentation/unknown-signers/#the-default-rocketh-asks-you-execute-the-run-continues);
//  unattended it defers, and a `guard` makes the re-run converge
//  (https://rocketh.dev/documentation/unknown-signers/#what-makes-the-re-run-converge);
//  and a fork rehearsal with --write-transactions gives you every Safe-owned step as one batch
//  (https://rocketh.dev/documentation/safe-owned-project/#4-rehearse-on-a-fork).
//  It also provides catchUnknownSigner, kept for scripts ported from hardhat-deploy v1
//  (https://rocketh.dev/hardhat-deploy/migration/#catch-unknown-signer).
import * as unknownSignerExtension from '@rocketh/unknown-signer';

// and export them as a unified object
const extensions = {
	...deployExtension,
	...readExecuteExtension,
	...deployProxyExtension,
	...viemExtension,
	...unknownSignerExtension,
};
export {extensions};

// then we also export the types that our config ehibit so other can use it

type Extensions = typeof extensions;
type Accounts = typeof config.accounts;
type Data = typeof config.data;
type Environment = EnhancedEnvironment<
	Accounts,
	Data,
	UnknownDeployments,
	Extensions
>;

export type {Extensions, Accounts, Data, Environment};
