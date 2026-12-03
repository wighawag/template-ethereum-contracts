import {Abi_GreetingsRegistry} from '../generated/abis/GreetingsRegistry.js';
import {loadEnvironmentFromFiles} from '../rocketh/environment.js';

// `pnpm execute <environment> scripts/setMessage.ts <message>`: ldenv loads the environment's
//  .env files and passes its name as ROCKETH_ENVIRONMENT.
// `pnpm fork:execute <environment> scripts/setMessage.ts <message>`: the same against an anvil
//  forking that environment (`pnpm node:fork <environment>`), with its name as ROCKETH_FORK.
async function main(args: string[]) {
	const message = args[0];
	const fork = process.env.ROCKETH_FORK;
	const environment = fork ? {fork} : process.env.ROCKETH_ENVIRONMENT;
	if (!environment) {
		throw new Error(`neither ROCKETH_ENVIRONMENT nor ROCKETH_FORK is set`);
	}

	console.log({message});

	const env = await loadEnvironmentFromFiles({environment});
	const GreetingsRegistry = env.get<Abi_GreetingsRegistry>('GreetingsRegistry');

	const before_messages = await env.read(GreetingsRegistry, {
		functionName: 'messages',
		args: [env.namedAccounts.deployer],
	});

	console.log(`before: ${before_messages}`);

	const tx = await env.execute(GreetingsRegistry, {
		account: env.namedAccounts.deployer,
		functionName: 'setMessage',
		args: [message || ''],
		gas: 1000000n,
	});

	console.log(`tx: ${tx.transactionHash}`);

	const after_messages = await env.read(GreetingsRegistry, {
		functionName: 'messages',
		args: [env.namedAccounts.deployer],
	});
	console.log(`after: ${after_messages}`);
}
main(process.argv.slice(2));
