import type {HardhatUserConfig} from 'hardhat/config';

import HardhatNodeTestRunner from '@nomicfoundation/hardhat-node-test-runner';
import HardhatViem from '@nomicfoundation/hardhat-viem';
import HardhatNetworkHelpers from '@nomicfoundation/hardhat-network-helpers';
import HardhatKeystore from '@nomicfoundation/hardhat-keystore';

import HardhatDeploy from 'hardhat-deploy';
import HardhatExternalArtifactsPlugin from 'hardhat-external-artifacts';
import {
	addForkConfiguration,
	addNetworksFromEnv,
	addNetworksFromKnownList,
} from 'hardhat-deploy/helpers';
// Contracts written in Lean with Verity (verity/compile.sh), not compiled by Hardhat
import * as verityArtifacts from './verity/artifacts/index.js';

const config: HardhatUserConfig = {
	plugins: [
		HardhatNodeTestRunner,
		HardhatViem,
		HardhatNetworkHelpers,
		HardhatKeystore,
		HardhatDeploy,
		HardhatExternalArtifactsPlugin,
	],
	solidity: {
		profiles: {
			default: {
				version: '0.8.28',
			},
			production: {
				version: '0.8.28',
				settings: {
					optimizer: {
						enabled: true,
						runs: 999999,
					},
				},
			},
		},
	},
	networks:
		// This add the fork configuration for chosen network
		addForkConfiguration(
			// this add a network config for all known chain using kebab-cases names
			// Note that MNEMONIC_<network> (or MNEMONIC if the other is not set) will
			// be used for account
			// Similarly ETH_NODE_URI_<network> will be used for rpcUrl
			// Note that if you set these env variable to have the value: "SECRET" it will be like using:
			//  configVariable('SECRET_ETH_NODE_URI_<network>')
			//  configVariable('SECRET_MNEMONIC_<network>')
			// The accounts of a network that declares `localAccounts` in rocketh/config.ts come from
			//  there instead, and "SECRET" does not apply to its mnemonic (see README.md)
			addNetworksFromKnownList(
				// this add network for each respective env var found (ETH_NODE_URI_<network>)
				// it will also read MNEMONIC_<network> to populate the accounts
				// And like above it will use configVariable if set to SECRET
				addNetworksFromEnv(
					// and you can add in your specific network here
					{
						default: {
							type: 'edr-simulated',
							chainType: 'l1',
							accounts: {
								mnemonic: process.env.MNEMONIC || undefined,
							},
						},
						local: {
							type: 'edr-simulated',
							chainType: 'l1',
							accounts: {
								mnemonic: process.env.MNEMONIC || undefined,
							},
							// this prevent EDR from not mining tx that fails
							throwOnTransactionFailures: false,
							mining: {
								interval: 3000,
							},
						},
					},
				),
			),
		),
	paths: {
		// `src` is production code only. Tests live under `test`, split by the
		// language they are written in: Solidity tests exercise a contract from
		// inside the EVM (cheatcodes, storage slots, fuzzing), TypeScript ones
		// exercise it the way the app does, across the ABI boundary.
		sources: ['src'],
		tests: {
			solidity: 'test/solidity',
			nodejs: 'test/js',
		},
	},
	generateTypedArtifacts: {
		destinations: [
			{
				folder: './generated',
				mode: 'typescript',
			},
		],
	},
	externalArtifacts: {
		modules: ['@rocketh/proxy/artifacts'],
		// lets Hardhat decode calls and reverts of the Verity contracts
		resolver: async () => Object.values(verityArtifacts),
	},
};

export default config;
