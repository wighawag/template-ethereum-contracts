// SPDX-License-Identifier: MIT
pragma solidity ^0.8.0;

import {Script} from "forge-std/Script.sol";
import {console} from "forge-std/console.sol";
import {getDeployer} from "../generated/solidity/Deployments.g.sol";
import {GreetingsRegistry} from "src/GreetingsRegistry/GreetingsRegistry.sol";

/// The Solidity counterpart of scripts/setMessage.ts: it finds the GreetingsRegistry rocketh
/// deployed by name, in the environment ROCKETH_ENVIRONMENT names, and sets a message on it.
///
///   pnpm script localhost script/SetMessage.s.sol --sig "run(string)" "hello" --broadcast --private-key <key>
contract SetMessage is Script {
    function run(string calldata message) external {
        GreetingsRegistry registry = getDeployer().GreetingsRegistry();
        console.log("before:", registry.messages(msg.sender));

        vm.startBroadcast();
        registry.setMessage(message);
        vm.stopBroadcast();

        console.log("after:", registry.messages(msg.sender));
    }
}
