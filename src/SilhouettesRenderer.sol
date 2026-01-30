// SPDX-License-Identifier: MIT

pragma solidity 0.8.30;

import { ISilhouettesRenderer } from "./interfaces/ISilhouettesRenderer.sol";
import { ISilhouettesStorage } from "./interfaces/ISilhouettesStorage.sol";
import { LibString } from "solady/src/utils/LibString.sol";
import { Ownable } from "@openzeppelin/contracts/access/Ownable.sol";
import { Lifebuoy } from "solady/src/utils/Lifebuoy.sol";

/**
 * @title SilhouettesRenderer
 * @author Silhouettes by Serc
 * @author Smart Contract by Yigit Duman
 */
contract SilhouettesRenderer is ISilhouettesRenderer, Ownable, Lifebuoy {
    using LibString for string;
    using LibString for uint256;

    /*//////////////////////////////////////////////////////////////
                                ENUMS
    //////////////////////////////////////////////////////////////*/

    enum ColorPalette {
        BlackAndWhite,
        Dawn,
        Cursed
    }

    enum Frequency {
        Breeze,
        DisplacedTurbulence,
        WavyTurbulence,
        BlisteredTurbulence,
        BirdsEye,
        Tango,
        Bump,
        Oriental,
        Storm,
        Focus,
        Dents,
        Dune,
        Wind,
        Reverse,
        Cursed
    }

    /*//////////////////////////////////////////////////////////////
                               STRUCTS
    //////////////////////////////////////////////////////////////*/

    struct TokenAttributes {
        ColorPalette colorPalette;
        Frequency frequency;
        uint16 lineAmount;
        uint16 seed;
        uint16 steps;
    }

    /*//////////////////////////////////////////////////////////////
                           STATE VARIABLES
    //////////////////////////////////////////////////////////////*/

    ISilhouettesStorage public storageContract;

    /// @notice Mapping from token ID to token attributes
    mapping(uint256 => TokenAttributes) public tokenAttributes;

    /// @notice Mapping to track if token attributes are set
    mapping(uint256 => bool) public attributesSet;

    /*//////////////////////////////////////////////////////////////
                               ERRORS
    //////////////////////////////////////////////////////////////*/

    /**
     * @notice Thrown when attempting to access a token that doesn't exist
     * @param tokenId The invalid token ID that was requested
     */
    error TokenDoesNotExist(uint256 tokenId);

    /**
     * @notice Thrown when attempting to access data for a token that has no data set
     * @param tokenId The token ID that has no data
     */
    error TokenDataNotSet(uint256 tokenId);

    /**
     * @notice Thrown when arrays have mismatched lengths
     */
    error ArrayLengthMismatch();

    /*//////////////////////////////////////////////////////////////
                               CONSTRUCTOR
    //////////////////////////////////////////////////////////////*/

    /**
     * @notice Constructor
     * @param _storage The storage contract
     */
    constructor(ISilhouettesStorage _storage) Ownable() Lifebuoy() {
        storageContract = _storage;
    }

    /*//////////////////////////////////////////////////////////////
                         ATTRIBUTE MANAGEMENT
    //////////////////////////////////////////////////////////////*/

    /**
     * @notice Sets the attributes for a single token
     * @param tokenId The ID of the token to set attributes for
     * @param attributes The token attributes struct
     */
    function setTokenAttributes(uint256 tokenId, TokenAttributes memory attributes) external onlyOwner {
        tokenAttributes[tokenId] = attributes;
        attributesSet[tokenId] = true;
    }

    /**
     * @notice Sets attributes for multiple tokens at once for gas efficiency
     * @param tokenIds Array of token IDs to set attributes for
     * @param attributes Array of token attributes structs
     */
    function setMultipleTokenAttributes(
        uint256[] calldata tokenIds,
        TokenAttributes[] calldata attributes
    )
        external
        onlyOwner
    {
        if (tokenIds.length != attributes.length) {
            revert ArrayLengthMismatch();
        }

        for (uint256 i = 0; i < tokenIds.length; i++) {
            tokenAttributes[tokenIds[i]] = attributes[i];
            attributesSet[tokenIds[i]] = true;
        }
    }

    /**
     * @notice Gets the attributes for a token
     * @param tokenId The ID of the token to get attributes for
     * @return The token attributes struct
     */
    function getTokenAttributes(uint256 tokenId) external view returns (TokenAttributes memory) {
        return tokenAttributes[tokenId];
    }

    /**
     * @notice Checks if attributes are set for a token
     * @param tokenId The ID of the token to check
     * @return True if attributes are set, false otherwise
     */
    function areAttributesSet(uint256 tokenId) external view returns (bool) {
        return attributesSet[tokenId];
    }

    /*//////////////////////////////////////////////////////////////
                           HELPER FUNCTIONS
    //////////////////////////////////////////////////////////////*/

    /**
     * @notice Converts ColorPalette enum to string
     * @param palette The color palette enum value
     * @return String representation of the color palette
     */
    function colorPaletteToString(ColorPalette palette) internal pure returns (string memory) {
        if (palette == ColorPalette.BlackAndWhite) return "Black and White";
        if (palette == ColorPalette.Dawn) return "Dawn";
        if (palette == ColorPalette.Cursed) return "Cursed";
        return "Unknown";
    }

    /**
     * @notice Converts Frequency enum to string
     * @param freq The frequency enum value
     * @return String representation of the frequency
     */
    function frequencyToString(Frequency freq) internal pure returns (string memory) {
        if (freq == Frequency.Breeze) return "Breeze";
        if (freq == Frequency.DisplacedTurbulence) return "Displaced Turbulence";
        if (freq == Frequency.WavyTurbulence) return "Wavy Turbulence";
        if (freq == Frequency.BlisteredTurbulence) return "Blistered Turbulence";
        if (freq == Frequency.BirdsEye) return "Bird's Eye";
        if (freq == Frequency.Tango) return "Tango";
        if (freq == Frequency.Bump) return "Bump";
        if (freq == Frequency.Oriental) return "Oriental";
        if (freq == Frequency.Storm) return "Storm";
        if (freq == Frequency.Focus) return "Focus";
        if (freq == Frequency.Dents) return "Dents";
        if (freq == Frequency.Dune) return "Dune";
        if (freq == Frequency.Wind) return "Wind";
        if (freq == Frequency.Reverse) return "Reverse";
        if (freq == Frequency.Cursed) return "Cursed";
        return "Unknown";
    }

    /**
     * @notice Builds the attributes JSON string from TokenAttributes struct
     * @param attributes The token attributes struct
     * @return JSON string representing the attributes array
     */
    function buildAttributesJSON(TokenAttributes memory attributes) internal pure returns (string memory) {
        string memory stepsStr;

        // Handle decimal steps (stored as steps * 10)
        if (attributes.steps % 10 == 0) {
            stepsStr = uint256(attributes.steps / 10).toString();
        } else {
            stepsStr = string(
                abi.encodePacked(
                    uint256(attributes.steps / 10).toString(), ".", uint256(attributes.steps % 10).toString()
                )
            );
        }

        return string(
            abi.encodePacked(
                '"attributes": [',
                '{"trait_type": "Frequency", "value": "',
                frequencyToString(attributes.frequency),
                '"},',
                '{"trait_type": "Line Amount", "value": "',
                uint256(attributes.lineAmount).toString(),
                '"},',
                '{"trait_type": "Color Palette", "value": "',
                colorPaletteToString(attributes.colorPalette),
                '"},',
                '{"trait_type": "Steps", "value": "',
                stepsStr,
                '"},',
                '{"trait_type": "Seed", "value": "',
                uint256(attributes.seed).toString(),
                '"}',
                "]"
            )
        );
    }

    /*//////////////////////////////////////////////////////////////
                          TOKEN URI IMPLEMENTATION
    //////////////////////////////////////////////////////////////*/

    /**
     * @notice Returns the complete token metadata as a JSON data URI
     * @param tokenId The ID of the token to get metadata for
     * @return Complete JSON metadata including name, description, and base64 image
     */
    function tokenURI(uint256 tokenId) public view override returns (string memory) {
        require(tokenId < 999, TokenDoesNotExist(tokenId));
        require(storageContract.isTokenDataSet(tokenId), TokenDataNotSet(tokenId));
        require(attributesSet[tokenId], TokenDataNotSet(tokenId));

        // Get default metadata from token 10000 (hack to get default metadata)
        string memory defaultMetadata = storageContract.getTokenMetadata(10_000);
        defaultMetadata = defaultMetadata.replace("%tokenId%", tokenId.toString());

        // Build attributes JSON from stored structured data
        TokenAttributes memory attributes = tokenAttributes[tokenId];
        string memory attributesJSON = buildAttributesJSON(attributes);

        // Build complete JSON metadata by merging default metadata with structured attributes
        string memory token = string(
            abi.encodePacked(
                "data:application/json;utf8,",
                string(
                    abi.encodePacked(
                        "{",
                        defaultMetadata,
                        ", ",
                        attributesJSON,
                        ', "image": "',
                        storageContract.getTokenImageURI(tokenId),
                        '"}'
                    )
                ).encodeURIComponent()
            )
        );

        return token;
    }

    /*//////////////////////////////////////////////////////////////
                         ADMIN FUNCTIONS
    //////////////////////////////////////////////////////////////*/

    /**
     * @notice Sets the storage contract
     * @param _storage The new storage contract
     */
    function setStorageContract(ISilhouettesStorage _storage) external onlyOwner {
        storageContract = _storage;
    }
}
