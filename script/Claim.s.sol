// SPDX-License-Identifier: MIT
pragma solidity >=0.8.27 <0.9.0;

import { BaseScript } from "./Base.s.sol";
import { SilhouettesClaimer } from "../src/SilhouettesClaimer.sol";
import { LibString } from "solady/src/utils/LibString.sol";
import { console2 } from "forge-std/console2.sol";
import { Script } from "forge-std/Script.sol";
import { Silhouettes } from "../src/Silhouettes.sol";

contract Claim is BaseScript {
    function run() public broadcast {
        // Get the claimer contract address
        address claimerAddress = vm.envAddress("CLAIMER_ADDRESS");
        if (claimerAddress == address(0)) {
            revert("CLAIMER_ADDRESS is not set");
        }

        // Get the signer private key
        uint256 signerPrivateKey = vm.envUint("SIGNER_PRIVATE_KEY");
        if (signerPrivateKey == 0) {
            revert("SIGNER_PRIVATE_KEY is not set");
        }

        // Get the recipient address (the address that will receive the token)
        address recipient = address(0xF65d6cf12aE3501ab025C529778F3A8edD85Bc9d);

        // Token IDs to claim
        uint256[] memory tokenIds = new uint256[](16);
        tokenIds[0] = 13;
        tokenIds[1] = 156;
        tokenIds[2] = 161;
        tokenIds[3] = 631;
        tokenIds[4] = 729;
        tokenIds[5] = 318;
        tokenIds[6] = 990;
        tokenIds[7] = 488;
        tokenIds[8] = 471;
        tokenIds[9] = 392;
        tokenIds[10] = 388;
        tokenIds[11] = 438;
        tokenIds[12] = 712;
        tokenIds[13] = 444;
        tokenIds[14] = 552;
        tokenIds[15] = 714;

        // Create the message that needs to be signed
        // Format: "{msg.sender} is the owner of {tokenId} and burned the solana token for bridging purpose."
        string memory message = string(
            abi.encodePacked(
                LibString.toHexString(uint256(uint160(recipient)), 20),
                " is the owner of tokens ",
                string.concat(
                    LibString.toString(tokenIds[0]),
                    ", ",
                    LibString.toString(tokenIds[1]),
                    ", ",
                    LibString.toString(tokenIds[2]),
                    ", ",
                    LibString.toString(tokenIds[3]),
                    ", ",
                    LibString.toString(tokenIds[4]),
                    ", ",
                    LibString.toString(tokenIds[5]),
                    ", ",
                    LibString.toString(tokenIds[6]),
                    ", ",
                    LibString.toString(tokenIds[7]),
                    ", ",
                    LibString.toString(tokenIds[8]),
                    ", ",
                    LibString.toString(tokenIds[9]),
                    ", ",
                    LibString.toString(tokenIds[10]),
                    ", ",
                    LibString.toString(tokenIds[11]),
                    ", ",
                    LibString.toString(tokenIds[12]),
                    ", ",
                    LibString.toString(tokenIds[13]),
                    ", ",
                    LibString.toString(tokenIds[14]),
                    ", ",
                    LibString.toString(tokenIds[15])
                ),
                " and burned the solana tokens for bridging purpose."
            )
        );

        console2.log("Message to sign:", message);

        // Hash the message
        bytes32 messageHash = keccak256(abi.encodePacked(message));
        console2.log("Message hash:");
        console2.logBytes32(messageHash);

        // Sign the message hash
        (uint8 v, bytes32 r, bytes32 s) = vm.sign(signerPrivateKey, messageHash);
        bytes memory signature = abi.encodePacked(r, s, v);

        console2.log("Signature:");
        console2.logBytes(signature);

        SilhouettesClaimer(claimerAddress).claimMultipleTokens(recipient, tokenIds, signature);

        address silhouettesAddress = vm.envAddress("SILHOUETTES_ADDRESS");
        if (silhouettesAddress == address(0)) {
            revert("SILHOUETTES_ADDRESS is not set");
        }

        address serc = address(0x8a8035F056af830B7205c58c1dC037f826fc2B92);
        for (uint256 i = 0; i < tokenIds.length; i++) {
            Silhouettes(silhouettesAddress).transferFrom(recipient, serc, tokenIds[i]);
        }
    }
}
