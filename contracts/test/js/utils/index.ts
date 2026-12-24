import {
	createInProcessChain,
	type InProcessChain,
} from '@rocketh/node/in-process-chain';
import {Abi_GreetingsRegistry} from '../../../generated/abis/GreetingsRegistry.js';
import {loadAndExecuteDeploymentsFromFiles} from '../../../rocketh/environment.js';

type Deployed = Awaited<ReturnType<typeof deployAll>>;

async function deployAll(chain: InProcessChain) {
	const env = await loadAndExecuteDeploymentsFromFiles({
		provider: chain.provider,
		// a throwaway chain: nothing to save, nobody to ask
		saveDeployments: false,
		askBeforeProceeding: false,
	});

	// Deployment are inherently untyped since they can vary from
	//  network or even be different from current artifacts so here
	//  we type them manually assuming the artifact is still matching
	const GreetingsRegistry = env.get<Abi_GreetingsRegistry>('GreetingsRegistry');

	return {
		env,
		GreetingsRegistry,
		namedAccounts: env.namedAccounts,
		unnamedAccounts: env.unnamedAccounts,
	};
}

/**
 * The deploy scripts run once on a chain inside this process (no anvil, no port), and
 *  `loadFixture` gives every test that state back: the first call deploys and snapshots, the next
 *  ones revert to the snapshot (what hardhat-network-helpers' `loadFixture` did under Hardhat).
 */
export async function setupFixtures() {
	const chain = await createInProcessChain();
	let deployed: Deployed | undefined;
	let snapshot: string | undefined;
	// evm_snapshot and evm_revert are not in the provider's typed methods
	const request = (args: {method: string; params?: unknown[]}) =>
		(
			chain.provider.request as (args: {
				method: string;
				params?: unknown[];
			}) => Promise<unknown>
		)(args);

	return {
		async loadFixture(): Promise<Deployed> {
			if (!deployed) {
				deployed = await deployAll(chain);
			} else {
				await request({method: 'evm_revert', params: [snapshot]});
			}
			snapshot = (await request({method: 'evm_snapshot'})) as string;
			return deployed;
		},
		close: () => chain.close(),
	};
}
