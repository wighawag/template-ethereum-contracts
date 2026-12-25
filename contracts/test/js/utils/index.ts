import {createFixtureLoader} from '@rocketh/node/fixtures';
import {createInProcessChain} from '@rocketh/node/in-process-chain';
import {Abi_GreetingsRegistry} from '../../../generated/abis/GreetingsRegistry.js';
import {loadAndExecuteDeploymentsFromFiles} from '../../../rocketh/environment.js';

/**
 * A chain inside this process (no anvil, no port), and what the tests of a file share on it:
 *  `loadFixture(deployAll)` runs the deploy scripts once, and gives every later test the state
 *  they left (what hardhat-network-helpers' `loadFixture` does under Hardhat).
 */
export async function setupFixtures() {
	const chain = await createInProcessChain();

	return {
		loadFixture: createFixtureLoader(chain.provider),
		async deployAll() {
			const env = await loadAndExecuteDeploymentsFromFiles({
				provider: chain.provider,
				// a throwaway chain: nothing to save, nobody to ask
				saveDeployments: false,
				askBeforeProceeding: false,
			});

			// Deployment are inherently untyped since they can vary from
			//  network or even be different from current artifacts so here
			//  we type them manually assuming the artifact is still matching
			const GreetingsRegistry =
				env.get<Abi_GreetingsRegistry>('GreetingsRegistry');

			return {
				env,
				GreetingsRegistry,
				namedAccounts: env.namedAccounts,
				unnamedAccounts: env.unnamedAccounts,
			};
		},
		close: () => chain.close(),
	};
}
