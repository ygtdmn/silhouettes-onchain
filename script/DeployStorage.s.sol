// SPDX-License-Identifier: MIT
pragma solidity >=0.8.27 <0.9.0;

import { BaseScript } from "./Base.s.sol";
import { SilhouettesStorage } from "../src/SilhouettesStorage.sol";

contract DeployStorage is BaseScript {
    function run() public broadcast returns (SilhouettesStorage storageContract) {
        storageContract = new SilhouettesStorage();

        storageContract.setDefaultTokenMetadata(
            unicode"\"name\": \"Silhouette #%tokenId%\",\"description\": \"Silhouettes is a generative art collection, inspired by nature and human body. Silhouettes let you think outside of the box with only few lines and only two colors.\""
        );
    }
}
