// SPDX-License-Identifier: MIT
pragma solidity >=0.8.27 <0.9.0;

import { BaseScript } from "./Base.s.sol";
import { SilhouettesRenderer } from "../src/SilhouettesRenderer.sol";
import { console2 } from "forge-std/console2.sol";
import { SilhouettesStorage } from "../src/SilhouettesStorage.sol";

contract UploadAttributesBatch is BaseScript {
    struct ParsedAttributes {
        SilhouettesRenderer.ColorPalette colorPalette;
        SilhouettesRenderer.Frequency frequency;
        uint16 lineAmount;
        uint16 seed;
        uint16 steps; // stored as steps * 10 to handle decimals
    }

    /*//////////////////////////////////////////////////////////////
                           MAPPING FUNCTIONS
    //////////////////////////////////////////////////////////////*/

    function parseColorPalette(string memory palette) internal pure returns (SilhouettesRenderer.ColorPalette) {
        bytes32 hash = keccak256(abi.encodePacked(palette));

        if (hash == keccak256("Black and White")) {
            return SilhouettesRenderer.ColorPalette.BlackAndWhite;
        } else if (hash == keccak256("Dawn")) {
            return SilhouettesRenderer.ColorPalette.Dawn;
        } else if (hash == keccak256("Cursed")) {
            return SilhouettesRenderer.ColorPalette.Cursed;
        }

        revert(string.concat("Unknown color palette: ", palette));
    }

    function parseFrequency(string memory freq) internal pure returns (SilhouettesRenderer.Frequency) {
        bytes32 hash = keccak256(abi.encodePacked(freq));

        if (hash == keccak256("Breeze")) {
            return SilhouettesRenderer.Frequency.Breeze;
        } else if (hash == keccak256("Displaced Turbulence")) {
            return SilhouettesRenderer.Frequency.DisplacedTurbulence;
        } else if (hash == keccak256("Wavy Turbulence")) {
            return SilhouettesRenderer.Frequency.WavyTurbulence;
        } else if (hash == keccak256("Blistered Turbulence")) {
            return SilhouettesRenderer.Frequency.BlisteredTurbulence;
        } else if (hash == keccak256("Bird's Eye")) {
            return SilhouettesRenderer.Frequency.BirdsEye;
        } else if (hash == keccak256("Tango")) {
            return SilhouettesRenderer.Frequency.Tango;
        } else if (hash == keccak256("Bump")) {
            return SilhouettesRenderer.Frequency.Bump;
        } else if (hash == keccak256("Oriental")) {
            return SilhouettesRenderer.Frequency.Oriental;
        } else if (hash == keccak256("Storm")) {
            return SilhouettesRenderer.Frequency.Storm;
        } else if (hash == keccak256("Focus")) {
            return SilhouettesRenderer.Frequency.Focus;
        } else if (hash == keccak256("Dents")) {
            return SilhouettesRenderer.Frequency.Dents;
        } else if (hash == keccak256("Dune")) {
            return SilhouettesRenderer.Frequency.Dune;
        } else if (hash == keccak256("Wind")) {
            return SilhouettesRenderer.Frequency.Wind;
        } else if (hash == keccak256("Reverse")) {
            return SilhouettesRenderer.Frequency.Reverse;
        } else if (hash == keccak256("Cursed")) {
            return SilhouettesRenderer.Frequency.Cursed;
        }

        revert(string.concat("Unknown frequency: ", freq));
    }

    function parseSteps(string memory stepsStr) internal pure returns (uint16) {
        // Convert string to uint and multiply by 10 to handle decimals
        // e.g., "9.5" -> 95, "6" -> 60

        bytes memory stepsBytes = bytes(stepsStr);
        uint256 result = 0;
        bool hasDecimal = false;
        uint256 decimalPlace = 0;

        for (uint256 i = 0; i < stepsBytes.length; i++) {
            if (stepsBytes[i] == ".") {
                hasDecimal = true;
                continue;
            }

            uint8 digit = uint8(stepsBytes[i]) - 48; // ASCII '0' is 48
            if (digit > 9) revert("Invalid character in steps");

            if (hasDecimal) {
                if (decimalPlace == 0) {
                    result = result * 10 + digit;
                    decimalPlace = 1;
                } else {
                    // Ignore additional decimal places
                    break;
                }
            } else {
                result = result * 10 + digit;
            }
        }

        if (!hasDecimal) {
            result = result * 10; // No decimal, so multiply by 10
        }

        return uint16(result);
    }

    /*//////////////////////////////////////////////////////////////
                          JSON PARSING FUNCTIONS
    //////////////////////////////////////////////////////////////*/

    function extractAttributeValue(string memory json, string memory traitType) internal pure returns (string memory) {
        // This is a simplified JSON parser for the specific structure we have
        // Looking for: "trait_type": "TraitType", "value": "Value"

        bytes memory jsonBytes = bytes(json);
        bytes memory searchBytes = bytes(string.concat('"trait_type": "', traitType, '"'));

        // Find the trait_type
        for (uint256 i = 0; i <= jsonBytes.length - searchBytes.length; i++) {
            bool found = true;
            for (uint256 j = 0; j < searchBytes.length; j++) {
                if (jsonBytes[i + j] != searchBytes[j]) {
                    found = false;
                    break;
                }
            }

            if (found) {
                // Found trait_type, now find the value
                for (uint256 k = i + searchBytes.length; k < jsonBytes.length - 10; k++) {
                    // Look for "value": "
                    if (
                        jsonBytes[k] == '"' && jsonBytes[k + 1] == "v" && jsonBytes[k + 2] == "a"
                            && jsonBytes[k + 3] == "l" && jsonBytes[k + 4] == "u" && jsonBytes[k + 5] == "e"
                            && jsonBytes[k + 6] == '"' && jsonBytes[k + 7] == ":" && jsonBytes[k + 8] == " "
                            && jsonBytes[k + 9] == '"'
                    ) {
                        // Start extracting value
                        uint256 valueStart = k + 10;
                        uint256 valueEnd = valueStart;

                        // Find closing quote
                        while (valueEnd < jsonBytes.length && jsonBytes[valueEnd] != '"') {
                            valueEnd++;
                        }

                        // Extract value
                        bytes memory valueBytes = new bytes(valueEnd - valueStart);
                        for (uint256 l = 0; l < valueEnd - valueStart; l++) {
                            valueBytes[l] = jsonBytes[valueStart + l];
                        }

                        return string(valueBytes);
                    }
                }
            }
        }

        revert(string.concat("Trait type not found: ", traitType));
    }

    function parseStringToUint(string memory str) internal pure returns (uint256) {
        bytes memory b = bytes(str);
        uint256 result = 0;
        for (uint256 i = 0; i < b.length; i++) {
            uint8 digit = uint8(b[i]) - 48;
            if (digit > 9) revert("Invalid character in number");
            result = result * 10 + digit;
        }
        return result;
    }

    function parseMetadataFile(uint256 tokenId) internal view returns (ParsedAttributes memory) {
        string memory filepath = string.concat("metadata/", vm.toString(tokenId), ".json");
        string memory json = vm.readFile(filepath);

        // Extract each attribute
        string memory frequencyStr = extractAttributeValue(json, "Frequency");
        string memory lineAmountStr = extractAttributeValue(json, "Line Amount");
        string memory colorPaletteStr = extractAttributeValue(json, "Color Palette");
        string memory stepsStr = extractAttributeValue(json, "Steps");
        string memory seedStr = extractAttributeValue(json, "Seed");

        return ParsedAttributes({
            colorPalette: parseColorPalette(colorPaletteStr),
            frequency: parseFrequency(frequencyStr),
            lineAmount: uint16(parseStringToUint(lineAmountStr)),
            seed: uint16(parseStringToUint(seedStr)),
            steps: parseSteps(stepsStr)
        });
    }

    /*//////////////////////////////////////////////////////////////
                           BATCH UPLOAD LOGIC
    //////////////////////////////////////////////////////////////*/

    function run() public broadcast returns (SilhouettesRenderer rendererContract) {
        address storageAddress = vm.envAddress("STORAGE_ADDRESS");
        if (storageAddress == address(0)) {
            revert("STORAGE_ADDRESS is not set");
        }
        SilhouettesStorage storageContract = SilhouettesStorage(storageAddress);
        storageContract.setDefaultTokenMetadata(
            unicode"\"name\": \"Silhouette #%tokenId%\",\"description\": \"Silhouettes is a generative art collection, inspired by nature and human body. Silhouettes let you think outside of the box with only few lines and only two colors.\""
        );

        rendererContract = new SilhouettesRenderer(storageContract);

        uint256 batchSize = vm.envOr("BATCH_SIZE", uint256(50)); // Default batch size of 50
        uint256 startToken = vm.envOr("START_TOKEN", uint256(0));
        uint256 endToken = vm.envOr("END_TOKEN", uint256(998));

        console2.log("Starting attribute upload from token", startToken, "to", endToken);
        console2.log("Batch size:", batchSize);

        for (uint256 batchStart = startToken; batchStart <= endToken; batchStart += batchSize) {
            uint256 batchEnd = batchStart + batchSize - 1;
            if (batchEnd > endToken) {
                batchEnd = endToken;
            }

            uint256 currentBatchSize = batchEnd - batchStart + 1;

            // Skip if attributes already set for the first token in batch
            if (rendererContract.areAttributesSet(batchStart)) {
                console2.log("Skipping batch starting at token", batchStart, "(already set)");
                continue;
            }

            uint256[] memory tokenIds = new uint256[](currentBatchSize);
            SilhouettesRenderer.TokenAttributes[] memory attributes =
                new SilhouettesRenderer.TokenAttributes[](currentBatchSize);

            // Parse metadata for each token in the batch
            for (uint256 i = 0; i < currentBatchSize; i++) {
                uint256 tokenId = batchStart + i;
                tokenIds[i] = tokenId;

                ParsedAttributes memory parsed = parseMetadataFile(tokenId);

                attributes[i] = SilhouettesRenderer.TokenAttributes({
                    colorPalette: parsed.colorPalette,
                    frequency: parsed.frequency,
                    lineAmount: parsed.lineAmount,
                    seed: parsed.seed,
                    steps: parsed.steps
                });
            }

            // Upload the batch
            console2.log("Uploading batch: tokens", batchStart, "to", batchEnd);
            rendererContract.setMultipleTokenAttributes(tokenIds, attributes);
            console2.log("Successfully uploaded", currentBatchSize, "token attributes");
        }

        console2.log("Attribute upload completed!");

        string memory tokenDataTest = rendererContract.tokenURI(555);
        console2.log("Token data test:", tokenDataTest);
    }
}
