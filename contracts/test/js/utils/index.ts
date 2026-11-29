import {Abi_GreetingsRegistry} from '../../../generated/abis/GreetingsRegistry.js';
import {OwnedCounter as Artifact_OwnedCounter} from '../../../verity/artifacts/index.js';
import {loadAndExecuteDeploymentsFromFiles} from '../../../rocketh/environment.js';
import {EthereumProvider} from 'hardhat/types/providers';

export function setupFixtures(provider: EthereumProvider) {
	return {
		async deployAll() {
			const env = await loadAndExecuteDeploymentsFromFiles({
				provider: provider,
			});

			// Deployment are inherently untyped since they can vary from
			//  network or even be different from current artifacts so here
			//  we type them manually assuming the artifact is still matching
			const GreetingsRegistry =
				env.get<Abi_GreetingsRegistry>('GreetingsRegistry');
			const OwnedCounter =
				env.get<(typeof Artifact_OwnedCounter)['abi']>('OwnedCounter');

			return {
				env,
				GreetingsRegistry,
				OwnedCounter,
				namedAccounts: env.namedAccounts,
				unnamedAccounts: env.unnamedAccounts,
			};
		},
	};
}
