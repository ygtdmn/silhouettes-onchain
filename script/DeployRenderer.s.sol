// SPDX-License-Identifier: MIT
pragma solidity >=0.8.27 <0.9.0;

import { BaseScript } from "./Base.s.sol";
import { Silhouettes } from "../src/Silhouettes.sol";
import { SilhouettesRenderer } from "../src/SilhouettesRenderer.sol";
import { SilhouettesStorage } from "../src/SilhouettesStorage.sol";
import { SilhouettesClaimer } from "../src/SilhouettesClaimer.sol";
import { console2 } from "forge-std/console2.sol";

contract DeployRenderer is BaseScript {
    function run() public broadcast returns (SilhouettesRenderer renderer) {
        address storageAddress = vm.envAddress("STORAGE_ADDRESS");
        if (storageAddress == address(0)) {
            revert("STORAGE_ADDRESS is not set");
        }
        SilhouettesStorage storageContract = SilhouettesStorage(storageAddress);

        renderer = new SilhouettesRenderer(storageContract);
    }
}
