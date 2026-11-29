import {deployScript} from '../rocketh/deploy.js';
// OwnedCounter is written in Lean with Verity, not in Solidity: its artifact is
// produced by `pnpm verity:compile` (verity/compile.sh) and committed.
import {OwnedCounter} from '../verity/artifacts/index.js';

export default deployScript(
	async (env) => {
		const {deployer, admin} = env.namedAccounts;

		await env.deploy('OwnedCounter', {
			account: deployer,
			artifact: OwnedCounter,
			args: [admin],
		});
	},
	{tags: ['OwnedCounter', 'OwnedCounter_deploy']},
);
