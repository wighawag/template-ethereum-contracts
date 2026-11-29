// OwnedCounter is written in Lean with Verity (verity/Native/OwnedCounter) and
// proved there; these tests run the bytecode Verity compiled it to.
import {expect} from 'earl';
import {describe, it} from 'node:test';
import {network} from 'hardhat';
import {setupFixtures} from './utils/index.js';

const {provider, networkHelpers} = await network.create();
const {deployAll} = setupFixtures(provider);

const MAX_UINT256 = 2n ** 256n - 1n;
// `count` is slot 1 (`count : Uint256 := slot 1` in OwnedCounter.lean)
const COUNT_SLOT = 1n;

describe('OwnedCounter (Verity)', function () {
	it('starts at zero, owned by the constructor argument', async function () {
		const {env, OwnedCounter, namedAccounts} =
			await networkHelpers.loadFixture(deployAll);

		expect(await env.read(OwnedCounter, {functionName: 'getCount'})).toEqual(
			0n,
		);
		expect(
			(await env.read(OwnedCounter, {functionName: 'getOwner'})).toLowerCase(),
		).toEqual(namedAccounts.admin.toLowerCase());
	});

	it('lets the owner increment and decrement', async function () {
		const {env, OwnedCounter, namedAccounts} =
			await networkHelpers.loadFixture(deployAll);
		const owner = namedAccounts.admin;

		await env.execute(OwnedCounter, {
			functionName: 'increment',
			account: owner,
		});
		await env.execute(OwnedCounter, {
			functionName: 'increment',
			account: owner,
		});
		await env.execute(OwnedCounter, {
			functionName: 'decrement',
			account: owner,
		});

		expect(await env.read(OwnedCounter, {functionName: 'getCount'})).toEqual(
			1n,
		);
	});

	it('rejects anyone but the owner', async function () {
		const {env, OwnedCounter, unnamedAccounts} =
			await networkHelpers.loadFixture(deployAll);

		await expect(
			env.execute(OwnedCounter, {
				functionName: 'increment',
				account: unnamedAccounts[0],
			}),
		).toBeRejectedWith('Caller is not the owner');
	});

	it('reverts instead of underflowing below zero', async function () {
		const {env, OwnedCounter, namedAccounts} =
			await networkHelpers.loadFixture(deployAll);

		await expect(
			env.execute(OwnedCounter, {
				functionName: 'decrement',
				account: namedAccounts.admin,
			}),
		).toBeRejectedWith('Underflow');
	});

	it('reverts instead of overflowing past 2^256 - 1', async function () {
		const {env, OwnedCounter, namedAccounts} =
			await networkHelpers.loadFixture(deployAll);
		await networkHelpers.setStorageAt(
			OwnedCounter.address,
			COUNT_SLOT,
			MAX_UINT256,
		);

		await expect(
			env.execute(OwnedCounter, {
				functionName: 'increment',
				account: namedAccounts.admin,
			}),
		).toBeRejectedWith('Overflow');
	});

	it('hands ownership over', async function () {
		const {env, OwnedCounter, namedAccounts, unnamedAccounts} =
			await networkHelpers.loadFixture(deployAll);
		const next = unnamedAccounts[0];

		await env.execute(OwnedCounter, {
			functionName: 'transferOwnership',
			args: [next],
			account: namedAccounts.admin,
		});
		await env.execute(OwnedCounter, {
			functionName: 'increment',
			account: next,
		});

		expect(await env.read(OwnedCounter, {functionName: 'getCount'})).toEqual(
			1n,
		);
		await expect(
			env.execute(OwnedCounter, {
				functionName: 'increment',
				account: namedAccounts.admin,
			}),
		).toBeRejectedWith('Caller is not the owner');
	});
});
