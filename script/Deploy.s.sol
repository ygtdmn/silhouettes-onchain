// SPDX-License-Identifier: MIT
pragma solidity >=0.8.27 <0.9.0;

import { BaseScript } from "./Base.s.sol";
import { Silhouettes } from "../src/Silhouettes.sol";
import { SilhouettesRenderer } from "../src/SilhouettesRenderer.sol";
import { SilhouettesStorage } from "../src/SilhouettesStorage.sol";
import { SilhouettesClaimer } from "../src/SilhouettesClaimer.sol";
import { console2 } from "forge-std/console2.sol";
import { Script } from "forge-std/Script.sol";

contract Deploy is Script {
    function run() public returns (Silhouettes silhouettes, SilhouettesClaimer claimer) {
        address serc = address(0x8a8035F056af830B7205c58c1dC037f826fc2B92);
        vm.startBroadcast(serc);
        address storageAddress = vm.envAddress("STORAGE_ADDRESS");
        if (storageAddress == address(0)) {
            revert("STORAGE_ADDRESS is not set");
        }
        SilhouettesStorage storageContract = SilhouettesStorage(storageAddress);

        address rendererAddress = vm.envAddress("RENDERER_ADDRESS");
        if (rendererAddress == address(0)) {
            revert("RENDERER_ADDRESS is not set");
        }
        SilhouettesRenderer renderer = SilhouettesRenderer(rendererAddress);

        address signer = vm.envAddress("SIGNER_PUBLIC_KEY");
        if (signer == address(0)) {
            revert("SIGNER_PUBLIC_KEY is not set");
        }
        silhouettes = new Silhouettes(renderer, storageContract);
        claimer = new SilhouettesClaimer(silhouettes, signer);

        address[] memory minterAddresses = new address[](1);
        minterAddresses[0] = address(claimer);
        bool[] memory minterStatuses = new bool[](1);
        minterStatuses[0] = true;
        silhouettes.setMinterAddresses(minterAddresses, minterStatuses);
        vm.stopBroadcast();
    }
}
