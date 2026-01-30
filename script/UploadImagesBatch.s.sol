// SPDX-License-Identifier: MIT
pragma solidity >=0.8.27 <0.9.0;

import { BaseScript } from "./Base.s.sol";
import { SilhouettesStorage } from "../src/SilhouettesStorage.sol";
import { console2 } from "forge-std/console2.sol";

contract UploadImagesBatch is BaseScript {
    function processTokenData(
        SilhouettesStorage storageContract,
        uint256 tokenId,
        bytes memory compressed,
        uint256 maxChunkSize
    )
        internal
    {
        // If compressed data is small enough, use single chunk
        if (compressed.length <= maxChunkSize) {
            bytes[] memory chunks = new bytes[](1);
            chunks[0] = compressed;

            storageContract.setTokenData(tokenId, "", chunks);
        } else {
            // Split into multiple chunks
            uint256 numChunks = (compressed.length + maxChunkSize - 1) / maxChunkSize; // Ceiling division
            console2.log("Token %d: %d bytes", tokenId, compressed.length);
            console2.log("Token %d: %d chunks", tokenId, numChunks);
            bytes[] memory chunks = new bytes[](numChunks);

            for (uint256 j = 0; j < numChunks; j++) {
                uint256 start = j * maxChunkSize;
                uint256 end = start + maxChunkSize;
                if (end > compressed.length) {
                    end = compressed.length;
                }

                // Extract chunk
                chunks[j] = new bytes(end - start);
                for (uint256 k = 0; k < end - start; k++) {
                    chunks[j][k] = compressed[start + k];
                }
            }

            storageContract.setTokenData(tokenId, "", chunks);
            console2.log("Token %d split into %d chunks", tokenId, numChunks);
        }
    }

    function run() public broadcast returns (SilhouettesStorage storageContract) {
        address storageAddress = vm.envAddress("STORAGE_ADDRESS");
        if (storageAddress == address(0)) {
            revert("STORAGE_ADDRESS is not set");
        }
        storageContract = SilhouettesStorage(storageAddress);

        uint256 maxChunkSize = 23 * 1024;

        uint256 startToken = vm.envUint("START_TOKEN");
        uint256 endToken = vm.envUint("END_TOKEN");

        for (uint256 i = startToken; i <= endToken; i++) {
            if (storageContract.isTokenDataSet(i)) {
                continue;
            }

            bytes memory image = vm.readFileBinary(string.concat("svg/compressed/", vm.toString(i), ".svg"));
            bytes memory compressed = storageContract.zip(image);
            processTokenData(storageContract, i, compressed, maxChunkSize);
        }
    }
}
