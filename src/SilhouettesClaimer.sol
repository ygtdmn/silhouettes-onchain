// SPDX-License-Identifier: MIT

pragma solidity 0.8.30;

import { LibString } from "solady/src/utils/LibString.sol";
import { SignatureCheckerLib } from "solady/src/utils/SignatureCheckerLib.sol";
import { Silhouettes } from "./Silhouettes.sol";
import { Ownable } from "@openzeppelin/contracts/access/Ownable.sol";

/**
 * @title SilhouettesClaimer
 * @author Silhouettes by Serc
 * @author Smart Contract by Yigit Duman
 */
contract SilhouettesClaimer is Ownable {
    address public signer;
    Silhouettes public silhouettes;

    error InvalidSignature();

    /**
     * @notice Constructor
     * @param _silhouettes The Silhouettes contract
     * @param _signer The signer address
     */
    constructor(Silhouettes _silhouettes, address _signer) {
        silhouettes = _silhouettes;
        signer = _signer;
    }

    /**
     * @notice Claims a token for a given address, needs a signature from the dapp
     * @param to The address to claim the token to
     * @param tokenId The token ID to claim
     * @param signature The signature of the claim
     */
    function claimToken(address to, uint256 tokenId, bytes calldata signature) external {
        // Create the message that should have been signed
        string memory message = string(
            abi.encodePacked(
                LibString.toHexString(uint256(uint160(msg.sender)), 20),
                " is the owner of ",
                LibString.toString(tokenId),
                " and burned the solana token for bridging purpose."
            )
        );

        // Hash the message
        bytes32 messageHash = keccak256(abi.encodePacked(message));

        // Verify the signature
        require(SignatureCheckerLib.isValidSignatureNow(signer, messageHash, signature), InvalidSignature());

        // Mint the token
        silhouettes.mint(to, tokenId);
    }

    /**
     * @notice Claims multiple tokens for a given address, needs a signature from the dapp
     * @param to The address to claim the tokens to
     * @param tokenIds The array of token IDs to claim
     * @param signature The signature of the claim (should cover all tokenIds)
     */
    function claimMultipleTokens(address to, uint256[] calldata tokenIds, bytes calldata signature) external {
        // Build a comma-separated string of token IDs
        string memory tokenIdsString;
        for (uint256 i = 0; i < tokenIds.length; i++) {
            // Append a comma and space before each tokenId except the first
            if (i > 0) {
                tokenIdsString = string(abi.encodePacked(tokenIdsString, ", "));
            }
            tokenIdsString = string(abi.encodePacked(tokenIdsString, LibString.toString(tokenIds[i])));
        }

        // Construct the message that should have been signed by the backend
        string memory message = string(
            abi.encodePacked(
                LibString.toHexString(uint256(uint160(msg.sender)), 20),
                " is the owner of tokens ",
                tokenIdsString,
                " and burned the solana tokens for bridging purpose."
            )
        );

        // Hash the message to get the message digest
        bytes32 messageHash = keccak256(abi.encodePacked(message));

        // Verify the signature against the expected signer and message hash
        require(SignatureCheckerLib.isValidSignatureNow(signer, messageHash, signature), InvalidSignature());

        // Mint each token to the recipient address
        for (uint256 i = 0; i < tokenIds.length; i++) {
            silhouettes.mint(to, tokenIds[i]);
        }
    }

    /**
     * @notice Sets the signer address
     * @param _signer The new signer address
     */
    function setSigner(address _signer) external onlyOwner {
        signer = _signer;
    }
}
