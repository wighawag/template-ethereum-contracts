// SPDX-License-Identifier: MIT
pragma solidity ^0.8.0;

import {Test} from "forge-std/Test.sol";
import {GreetingsRegistry} from "src/GreetingsRegistry/GreetingsRegistry.sol";
import {
    Deployer,
    getDeployer
} from "../../../generated/solidity/Deployments.g.sol";
import {IGreetingsRegistry_Proxy} from "../../../generated/solidity/DeploymentInterfaces.g.sol";

/// The GreetingsRegistry as the deploy script deploys it: behind a proxy, owned by `admin`.
///
/// `getDeployer()` reads the fixture `rocketh-forge solidity` made by running deploy/ on a fresh
/// chain, so these tests run against what `rocketh -e <environment>` deploys, not against a
/// contract the test constructs itself (see GreetingsRegistry.t.sol for those).
contract GreetingsRegistryDeploymentTest is Test {
    // ERC-1967's implementation slot
    bytes32 internal constant IMPLEMENTATION_SLOT =
        0x360894a13ba1a3210667c828492db98dca3e2076cc3735a920a3ca505d382bbc;

    Deployer internal deployer;
    GreetingsRegistry internal registry;
    // `admin` in rocketh/config.ts: the node's account 1 on the fixture chain, the deployer on
    //  sepolia-forge-spike. Named accounts are not exposed to Solidity, so it is read from the
    //  deploy script's linkedData in the deployment record.
    address internal admin;

    address internal alice = address(0x1);
    address internal bob = address(0x2);

    function setUp() public {
        deployer = getDeployer();
        // a proxy's accessor returns the implementation's contract at the proxy's address
        registry = deployer.GreetingsRegistry();
        admin = _linkedAdmin(deployer.environment());
    }

    function _linkedAdmin(
        string memory environment
    ) internal view returns (address) {
        string memory folder =
            keccak256(bytes(environment)) == keccak256("fixture")
                ? "generated/solidity/fixture/deployments"
                : string.concat("deployments/", environment);
        string memory record = vm.readFile(
            string.concat(
                vm.projectRoot(),
                "/",
                folder,
                "/GreetingsRegistry.json"
            )
        );
        return vm.parseJsonAddress(record, ".linkedData.admin");
    }

    // `forge test` reads the fixture; `ROCKETH_ENVIRONMENT=localhost forge test --fork-url
    //  http://127.0.0.1:8545` runs the same tests against what `pnpm run deploy localhost` deployed
    function test_readsTheSelectedEnvironment() public view {
        assertEq(
            deployer.environment(),
            vm.envOr("ROCKETH_ENVIRONMENT", string("fixture"))
        );
    }

    function test_isBehindItsProxy() public view {
        IGreetingsRegistry_Proxy proxy = deployer.GreetingsRegistry_Proxy();
        assertEq(address(registry), address(proxy));
        assertEq(
            address(
                uint160(uint256(vm.load(address(proxy), IMPLEMENTATION_SLOT)))
            ),
            address(deployer.GreetingsRegistry_Implementation())
        );
    }

    function test_proxyIsOwnedByAdmin() public view {
        assertEq(deployer.GreetingsRegistry_Proxy().owner(), admin);
    }

    function test_onlyAdminCanReinitialise() public {
        vm.prank(alice);
        vm.expectRevert("PROXY_INIT_ONLY_ADMIN");
        registry.init("hacked: ");
    }

    // ported from the TypeScript tests that ran the deploy script under Hardhat

    function test_noMessageForANewAccount() public view {
        assertEq(registry.messages(alice), "");
    }

    function test_storesTheMessageForTheCaller() public {
        vm.prank(alice);
        registry.setMessage("hello world");
        // the deploy script deploys with an empty prefix (its linkedData.prefix, which Solidity
        //  cannot read)
        assertEq(registry.messages(alice), "hello world");
    }

    function test_differentUsersHaveDifferentMessages() public {
        vm.prank(alice);
        registry.setMessage("hello from user 1");
        vm.prank(bob);
        registry.setMessage("greetings from user 2");
        assertEq(registry.messages(alice), "hello from user 1");
        assertEq(registry.messages(bob), "greetings from user 2");
    }

    function test_updatesAnExistingMessage() public {
        vm.startPrank(alice);
        registry.setMessage("initial greeting");
        registry.setMessage("updated greeting");
        vm.stopPrank();
        assertEq(registry.messages(alice), "updated greeting");
    }

    // an accessor reads with cheatcodes only, so `vm.prank` applies to the call made on what it
    //  returns, not to the accessor
    function test_accessorUnderPrankCallsFromThePrankedAccount() public {
        vm.prank(alice);
        deployer.GreetingsRegistry().setMessage("hello from alice");
        assertEq(registry.messages(alice), "hello from alice");
        assertEq(registry.messages(address(this)), "");
    }

    function test_accessorUnderExpectRevert() public {
        vm.prank(alice);
        vm.expectRevert(
            abi.encodeWithSelector(
                GreetingsRegistry.InvalidMessage.selector,
                ""
            )
        );
        deployer.GreetingsRegistry().setMessage("");
    }

    function test_revertsOnAnEmptyMessage() public {
        vm.prank(alice);
        vm.expectRevert(
            abi.encodeWithSelector(
                GreetingsRegistry.InvalidMessage.selector,
                ""
            )
        );
        registry.setMessage("");
    }

    // what the admin can do with the proxy the deploy script set up

    function test_adminUpgradeKeepsTheMessages() public {
        vm.prank(alice);
        registry.setMessage("before the upgrade");

        GreetingsRegistry newImplementation = new GreetingsRegistry("");
        vm.prank(admin);
        deployer.GreetingsRegistry_Proxy().upgradeTo(
            address(newImplementation)
        );

        assertEq(
            address(
                uint160(
                    uint256(vm.load(address(registry), IMPLEMENTATION_SLOT))
                )
            ),
            address(newImplementation)
        );
        assertEq(registry.messages(alice), "before the upgrade");
    }

    function test_onlyAdminCanUpgrade() public {
        GreetingsRegistry newImplementation = new GreetingsRegistry("");
        vm.prank(alice);
        vm.expectRevert();
        deployer.GreetingsRegistry_Proxy().upgradeTo(
            address(newImplementation)
        );
    }
}
