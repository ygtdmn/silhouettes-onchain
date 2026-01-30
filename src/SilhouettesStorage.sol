// SPDX-License-Identifier: MIT

pragma solidity 0.8.30;

import { ISilhouettesStorage } from "./interfaces/ISilhouettesStorage.sol";
import { SSTORE2 } from "solady/src/utils/SSTORE2.sol";
import { LibZip } from "solady/src/utils/LibZip.sol";
import { Base64 } from "solady/src/utils/Base64.sol";
import { Ownable } from "@openzeppelin/contracts/access/Ownable.sol";
import { Lifebuoy } from "solady/src/utils/Lifebuoy.sol";

/**
 * @title SilhouettesStorage
 * @author Silhouettes by Serc
 * @author Smart Contract by Yigit Duman
 * @author Efficax by diid which inspired this contract vastly
 */
contract SilhouettesStorage is ISilhouettesStorage, Ownable, Lifebuoy {
    /*//////////////////////////////////////////////////////////////
                            ERRORS
    //////////////////////////////////////////////////////////////*/

    error TokenDataNotSet(uint256 tokenId);

    /*//////////////////////////////////////////////////////////////
                                STRUCTS
    //////////////////////////////////////////////////////////////*/

    /**
     * @notice Stores metadata and image data for each token
     * @param metadata JSON metadata string for the token
     * @param chunks Array of SSTORE2 addresses containing compressed image chunks
     */
    struct Token {
        string metadata;
        address[] chunks;
    }

    /*//////////////////////////////////////////////////////////////
                            STATE VARIABLES
    //////////////////////////////////////////////////////////////*/

    /// @notice Mapping from token ID to token data
    mapping(uint256 => Token) public tokenData;

    /// @notice Default token metadata
    string public defaultTokenMetadata;

    /*//////////////////////////////////////////////////////////////
                               CONSTRUCTOR
    //////////////////////////////////////////////////////////////*/

    constructor() Ownable() Lifebuoy() { }

    /*//////////////////////////////////////////////////////////////
                      METADATA & IMAGE STORAGE
    //////////////////////////////////////////////////////////////*/

    /**
     * @notice Sets the metadata and compressed image data for a token
     * @param tokenId The ID of the token to set data for
     * @param metadata JSON metadata string for the token
     * @param image Array of compressed image chunks to store
     * @dev Only callable by contract owner
     *      WARNING: Uses uint8 for loop counter - limited to 255 chunks max
     *      Each chunk is stored using SSTORE2 for gas efficiency
     */
    function setTokenData(uint256 tokenId, string memory metadata, bytes[] calldata image) external onlyOwner {
        // Set token metadata
        tokenData[tokenId].metadata = metadata;

        // Store each image chunk using SSTORE2 for efficient on-chain storage
        for (uint8 i = 0; i < image.length; i++) {
            tokenData[tokenId].chunks.push(SSTORE2.write(image[i]));
        }
    }

    /**
     * @notice Appends additional compressed image chunks to an existing token
     * @param tokenId The ID of the token to append chunks to
     * @param chunks Array of compressed image chunks to append
     */
    function appendChunks(uint256 tokenId, bytes[] calldata chunks) external onlyOwner {
        for (uint8 i = 0; i < chunks.length; i++) {
            tokenData[tokenId].chunks.push(SSTORE2.write(chunks[i]));
        }
    }

    /**
     * @notice Sets the default token metadata, this is used if the token metadata is not set for a token
     * @param metadata JSON metadata string for the token
     * @dev Only callable by contract owner
     */
    function setDefaultTokenMetadata(string memory metadata) external onlyOwner {
        defaultTokenMetadata = metadata;
    }

    /**
     * @notice Sets the token metadata for a token
     * @param tokenId The ID of the token to set metadata for
     * @param metadata JSON metadata string for the token
     * @dev Only callable by contract owner
     */
    function setTokenMetadata(uint256 tokenId, string memory metadata) external onlyOwner {
        tokenData[tokenId].metadata = metadata;
    }

    /*//////////////////////////////////////////////////////////////
                    IMAGE LOADING & PROCESSING
    //////////////////////////////////////////////////////////////*/

    /**
     * @notice Loads and decompresses the raw image data for a token
     * @param tokenId The ID of the token to load image data for
     * @return Decompressed raw image bytes (typically SVG)
     * @dev Reconstructs image by:
     *      1. Reading all SSTORE2 chunks and concatenating them
     *      2. Decompressing using FastLZ (flzDecompress)
     */
    function loadRawImage(uint256 tokenId) public view returns (bytes memory) {
        if (tokenData[tokenId].chunks.length == 0) {
            revert TokenDataNotSet(tokenId);
        }

        bytes memory data;

        // Concatenate all stored chunks from SSTORE2 contracts
        for (uint8 i = 0; i < tokenData[tokenId].chunks.length; i++) {
            data = abi.encodePacked(data, SSTORE2.read(tokenData[tokenId].chunks[i]));
        }

        // FastLZ decompression
        data = LibZip.flzDecompress(data);

        return data;
    }

    /**
     * @notice Loads the image as a base64-encoded data URI
     * @param tokenId The ID of the token to load image for
     * @return Base64-encoded SVG data URI ready for use in metadata
     * @dev Calls loadRawImage() and encodes result as data:image/svg+xml;base64,[data]
     */
    function loadImage(uint256 tokenId) public view returns (string memory) {
        return string(abi.encodePacked("data:image/svg+xml;base64,", Base64.encode(loadRawImage(tokenId))));
    }

    /*//////////////////////////////////////////////////////////////
                      INTERFACE IMPLEMENTATIONS
    //////////////////////////////////////////////////////////////*/

    /**
     * @notice Returns the image URI for a token (base64-encoded data URI)
     * @param tokenId The ID of the token
     * @return Base64-encoded SVG data URI
     */
    function getTokenImageURI(uint256 tokenId) external view override returns (string memory) {
        return loadImage(tokenId);
    }

    /**
     * @notice Returns the raw decompressed image data for a token
     * @param tokenId The ID of the token
     * @return Raw image bytes (typically SVG)
     */
    function getTokenRawImage(uint256 tokenId) external view override returns (bytes memory) {
        return loadRawImage(tokenId);
    }

    /**
     * @notice Returns the metadata for a token, falls back to default if not set
     * @param tokenId The ID of the token
     * @return JSON metadata string
     */
    function getTokenMetadata(uint256 tokenId) external view override returns (string memory) {
        if (bytes(tokenData[tokenId].metadata).length > 0) {
            return tokenData[tokenId].metadata;
        }
        return defaultTokenMetadata;
    }

    /**
     * @notice Returns the array of SSTORE2 chunk addresses for a token
     * @param tokenId The ID of the token
     * @return Array of chunk addresses
     */
    function getTokenChunks(uint256 tokenId) external view override returns (address[] memory) {
        return tokenData[tokenId].chunks;
    }

    /**
     * @notice Checks if the token data is set for a token
     * @param tokenId The ID of the token to check
     * @return True if the token data is set, false otherwise
     */
    function isTokenDataSet(uint256 tokenId) external view override returns (bool) {
        return tokenData[tokenId].chunks.length > 0;
    }

    /*//////////////////////////////////////////////////////////////
                           UTILITY FUNCTIONS
    //////////////////////////////////////////////////////////////*/

    /**
     * @notice Utility function to decompress FastLZ compressed data
     * @param data FastLZ compressed bytes
     * @return Decompressed bytes
     * @dev Public utility function for testing/debugging compression
     */
    function unzip(bytes memory data) external pure returns (bytes memory) {
        return abi.encodePacked(LibZip.flzDecompress(data));
    }

    /**
     * @notice Utility function to compress data using FastLZ
     * @param data Raw bytes to compress
     * @return FastLZ compressed bytes
     * @dev Public utility function for testing/debugging compression
     */
    function zip(bytes memory data) external pure returns (bytes memory) {
        return abi.encodePacked(LibZip.flzCompress(data));
    }
}
