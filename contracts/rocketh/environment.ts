import {
	type Accounts,
	type Data,
	type Extensions,
	extensions,
} from './config.js';
import {setupEnvironmentFromFiles} from '@rocketh/node';

// ----------------------------------------------------------------------------
// we re-export the artifacts, so they are easily available from the alias
import * as artifacts from '../generated/artifacts/index.js';
export {artifacts};

// useful for test and scripts, uses file-system
const {loadAndExecuteDeploymentsFromFiles, loadEnvironmentFromFiles} =
	setupEnvironmentFromFiles<Extensions, Accounts, Data>(extensions);

export {loadEnvironmentFromFiles, loadAndExecuteDeploymentsFromFiles};
