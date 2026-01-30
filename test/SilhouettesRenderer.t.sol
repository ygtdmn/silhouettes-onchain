// SPDX-License-Identifier: MIT
pragma solidity 0.8.30;

import "forge-std/Test.sol";
import "../src/SilhouettesRenderer.sol";
import "../src/SilhouettesStorage.sol";
import { LibZip } from "solady/src/utils/LibZip.sol";
import { Base64 } from "solady/src/utils/Base64.sol";

contract SilhouettesRendererTest is Test {
    SilhouettesRenderer public renderer;
    SilhouettesStorage public storageContract;
    address public owner;
    address public user1;

    // Sample data for testing
    string constant SAMPLE_SVG =
        '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 100 100"><circle cx="50" cy="50" r="40" fill="blue"/></svg>';
    string constant DEFAULT_METADATA =
        '"name": "Silhouette #%tokenId%", "description": "A beautiful generative silhouette"';

    function setUp() public {
        owner = makeAddr("owner");
        user1 = makeAddr("user1");

        vm.startPrank(owner);
        storageContract = new SilhouettesStorage();
        renderer = new SilhouettesRenderer(storageContract);

        // Set up default metadata in storage (using token 10000 as default)
        storageContract.setDefaultTokenMetadata(DEFAULT_METADATA);

        // Set up sample token data in storage
        bytes[] memory chunks = new bytes[](1);
        chunks[0] = LibZip.flzCompress(bytes(SAMPLE_SVG));
        storageContract.setTokenData(76, "", chunks); // Empty metadata, will use default

        vm.stopPrank();
    }

    /*//////////////////////////////////////////////////////////////
                        DEPLOYMENT & INITIALIZATION
    //////////////////////////////////////////////////////////////*/

    function test_deployment() public view {
        assertEq(address(renderer.storageContract()), address(storageContract));
        assertEq(renderer.owner(), owner);
    }

    /*//////////////////////////////////////////////////////////////
                        TOKEN ATTRIBUTES TESTS
    //////////////////////////////////////////////////////////////*/

    function test_setTokenAttributes() public {
        uint256 tokenId = 76;

        SilhouettesRenderer.TokenAttributes memory attributes = SilhouettesRenderer.TokenAttributes({
            colorPalette: SilhouettesRenderer.ColorPalette.BlackAndWhite,
            frequency: SilhouettesRenderer.Frequency.BlisteredTurbulence,
            lineAmount: 60,
            seed: 406,
            steps: 95 // represents 9.5
         });

        vm.prank(owner);
        renderer.setTokenAttributes(tokenId, attributes);

        // Verify attributes were set
        assertTrue(renderer.areAttributesSet(tokenId));

        SilhouettesRenderer.TokenAttributes memory retrieved = renderer.getTokenAttributes(tokenId);
        assertEq(uint8(retrieved.colorPalette), uint8(SilhouettesRenderer.ColorPalette.BlackAndWhite));
        assertEq(uint8(retrieved.frequency), uint8(SilhouettesRenderer.Frequency.BlisteredTurbulence));
        assertEq(retrieved.lineAmount, 60);
        assertEq(retrieved.seed, 406);
        assertEq(retrieved.steps, 95);
    }

    function test_setTokenAttributes_onlyOwner() public {
        uint256 tokenId = 76;

        SilhouettesRenderer.TokenAttributes memory attributes = SilhouettesRenderer.TokenAttributes({
            colorPalette: SilhouettesRenderer.ColorPalette.BlackAndWhite,
            frequency: SilhouettesRenderer.Frequency.Breeze,
            lineAmount: 100,
            seed: 123,
            steps: 50
        });

        vm.prank(user1);
        vm.expectRevert();
        renderer.setTokenAttributes(tokenId, attributes);
    }

    function test_setMultipleTokenAttributes() public {
        uint256[] memory tokenIds = new uint256[](3);
        tokenIds[0] = 76;
        tokenIds[1] = 187;
        tokenIds[2] = 756;

        SilhouettesRenderer.TokenAttributes[] memory attributes = new SilhouettesRenderer.TokenAttributes[](3);

        attributes[0] = SilhouettesRenderer.TokenAttributes({
            colorPalette: SilhouettesRenderer.ColorPalette.BlackAndWhite,
            frequency: SilhouettesRenderer.Frequency.BlisteredTurbulence,
            lineAmount: 60,
            seed: 406,
            steps: 95
        });

        attributes[1] = SilhouettesRenderer.TokenAttributes({
            colorPalette: SilhouettesRenderer.ColorPalette.Dawn,
            frequency: SilhouettesRenderer.Frequency.Tango,
            lineAmount: 120,
            seed: 789,
            steps: 75
        });

        attributes[2] = SilhouettesRenderer.TokenAttributes({
            colorPalette: SilhouettesRenderer.ColorPalette.Cursed,
            frequency: SilhouettesRenderer.Frequency.Cursed,
            lineAmount: 999,
            seed: 10_000,
            steps: 100
        });

        vm.prank(owner);
        renderer.setMultipleTokenAttributes(tokenIds, attributes);

        // Verify all attributes were set
        for (uint256 i = 0; i < tokenIds.length; i++) {
            assertTrue(renderer.areAttributesSet(tokenIds[i]));
            SilhouettesRenderer.TokenAttributes memory retrieved = renderer.getTokenAttributes(tokenIds[i]);
            assertEq(uint8(retrieved.colorPalette), uint8(attributes[i].colorPalette));
            assertEq(uint8(retrieved.frequency), uint8(attributes[i].frequency));
            assertEq(retrieved.lineAmount, attributes[i].lineAmount);
            assertEq(retrieved.seed, attributes[i].seed);
            assertEq(retrieved.steps, attributes[i].steps);
        }
    }

    function test_setMultipleTokenAttributes_arrayLengthMismatch() public {
        uint256[] memory tokenIds = new uint256[](2);
        tokenIds[0] = 76;
        tokenIds[1] = 187;

        SilhouettesRenderer.TokenAttributes[] memory attributes = new SilhouettesRenderer.TokenAttributes[](1);
        attributes[0] = SilhouettesRenderer.TokenAttributes({
            colorPalette: SilhouettesRenderer.ColorPalette.BlackAndWhite,
            frequency: SilhouettesRenderer.Frequency.Breeze,
            lineAmount: 100,
            seed: 123,
            steps: 50
        });

        vm.prank(owner);
        vm.expectRevert(abi.encodeWithSelector(SilhouettesRenderer.ArrayLengthMismatch.selector));
        renderer.setMultipleTokenAttributes(tokenIds, attributes);
    }

    function test_setMultipleTokenAttributes_onlyOwner() public {
        uint256[] memory tokenIds = new uint256[](1);
        tokenIds[0] = 76;

        SilhouettesRenderer.TokenAttributes[] memory attributes = new SilhouettesRenderer.TokenAttributes[](1);
        attributes[0] = SilhouettesRenderer.TokenAttributes({
            colorPalette: SilhouettesRenderer.ColorPalette.BlackAndWhite,
            frequency: SilhouettesRenderer.Frequency.Breeze,
            lineAmount: 100,
            seed: 123,
            steps: 50
        });

        vm.prank(user1);
        vm.expectRevert();
        renderer.setMultipleTokenAttributes(tokenIds, attributes);
    }

    /*//////////////////////////////////////////////////////////////
                        ENUM TO STRING CONVERSION TESTS
    //////////////////////////////////////////////////////////////*/

    function test_colorPaletteToString() public {
        // We can't directly test internal functions, so we'll test them through buildAttributesJSON
        SilhouettesRenderer.TokenAttributes memory attributes1 = SilhouettesRenderer.TokenAttributes({
            colorPalette: SilhouettesRenderer.ColorPalette.BlackAndWhite,
            frequency: SilhouettesRenderer.Frequency.Breeze,
            lineAmount: 100,
            seed: 123,
            steps: 50
        });

        SilhouettesRenderer.TokenAttributes memory attributes2 = SilhouettesRenderer.TokenAttributes({
            colorPalette: SilhouettesRenderer.ColorPalette.Dawn,
            frequency: SilhouettesRenderer.Frequency.Breeze,
            lineAmount: 100,
            seed: 123,
            steps: 50
        });

        SilhouettesRenderer.TokenAttributes memory attributes3 = SilhouettesRenderer.TokenAttributes({
            colorPalette: SilhouettesRenderer.ColorPalette.Cursed,
            frequency: SilhouettesRenderer.Frequency.Breeze,
            lineAmount: 100,
            seed: 123,
            steps: 50
        });

        vm.startPrank(owner);
        renderer.setTokenAttributes(1, attributes1);
        renderer.setTokenAttributes(2, attributes2);
        renderer.setTokenAttributes(3, attributes3);
        vm.stopPrank();

        // Set up storage data for these tokens
        bytes[] memory chunks = new bytes[](1);
        chunks[0] = LibZip.flzCompress(bytes(SAMPLE_SVG));

        vm.startPrank(owner);
        storageContract.setTokenData(1, "", chunks);
        storageContract.setTokenData(2, "", chunks);
        storageContract.setTokenData(3, "", chunks);
        vm.stopPrank();

        string memory uri1 = renderer.tokenURI(1);
        string memory uri2 = renderer.tokenURI(2);
        string memory uri3 = renderer.tokenURI(3);

        // Check that color palettes are correctly converted
        assertTrue(_contains(uri1, "Black%20and%20White"));
        assertTrue(_contains(uri2, "Dawn"));
        assertTrue(_contains(uri3, "Cursed"));
    }

    function test_frequencyToString() public {
        // Test a few different frequency values
        SilhouettesRenderer.TokenAttributes memory attributes1 = SilhouettesRenderer.TokenAttributes({
            colorPalette: SilhouettesRenderer.ColorPalette.BlackAndWhite,
            frequency: SilhouettesRenderer.Frequency.BlisteredTurbulence,
            lineAmount: 100,
            seed: 123,
            steps: 50
        });

        SilhouettesRenderer.TokenAttributes memory attributes2 = SilhouettesRenderer.TokenAttributes({
            colorPalette: SilhouettesRenderer.ColorPalette.BlackAndWhite,
            frequency: SilhouettesRenderer.Frequency.BirdsEye,
            lineAmount: 100,
            seed: 123,
            steps: 50
        });

        vm.startPrank(owner);
        renderer.setTokenAttributes(1, attributes1);
        renderer.setTokenAttributes(2, attributes2);
        vm.stopPrank();

        // Set up storage data for these tokens
        bytes[] memory chunks = new bytes[](1);
        chunks[0] = LibZip.flzCompress(bytes(SAMPLE_SVG));

        vm.startPrank(owner);
        storageContract.setTokenData(1, "", chunks);
        storageContract.setTokenData(2, "", chunks);
        vm.stopPrank();

        string memory uri1 = renderer.tokenURI(1);
        string memory uri2 = renderer.tokenURI(2);

        // Check that frequencies are correctly converted
        assertTrue(_contains(uri1, "Blistered%20Turbulence"));
        assertTrue(_contains(uri2, "Bird's%20Eye")); // ' stays as ' in URI encoding
    }

    /*//////////////////////////////////////////////////////////////
                        STEPS DECIMAL HANDLING TESTS
    //////////////////////////////////////////////////////////////*/

    function test_stepsDecimalHandling() public {
        // Test integer steps (no decimal)
        SilhouettesRenderer.TokenAttributes memory attributes1 = SilhouettesRenderer.TokenAttributes({
            colorPalette: SilhouettesRenderer.ColorPalette.BlackAndWhite,
            frequency: SilhouettesRenderer.Frequency.Breeze,
            lineAmount: 100,
            seed: 123,
            steps: 50 // represents 5.0
         });

        // Test decimal steps
        SilhouettesRenderer.TokenAttributes memory attributes2 = SilhouettesRenderer.TokenAttributes({
            colorPalette: SilhouettesRenderer.ColorPalette.BlackAndWhite,
            frequency: SilhouettesRenderer.Frequency.Breeze,
            lineAmount: 100,
            seed: 123,
            steps: 95 // represents 9.5
         });

        vm.startPrank(owner);
        renderer.setTokenAttributes(1, attributes1);
        renderer.setTokenAttributes(2, attributes2);
        vm.stopPrank();

        // Set up storage data for these tokens
        bytes[] memory chunks = new bytes[](1);
        chunks[0] = LibZip.flzCompress(bytes(SAMPLE_SVG));

        vm.startPrank(owner);
        storageContract.setTokenData(1, "", chunks);
        storageContract.setTokenData(2, "", chunks);
        vm.stopPrank();

        string memory uri1 = renderer.tokenURI(1);
        string memory uri2 = renderer.tokenURI(2);

        // Check that steps are correctly formatted - look for the actual patterns from trace
        assertTrue(_contains(uri1, "%22value%22%3A%20%225%22")); // "value": "5"
        assertTrue(_contains(uri2, "%22value%22%3A%20%229.5%22")); // "value": "9.5"
    }

    /*//////////////////////////////////////////////////////////////
                        TOKEN URI INTEGRATION TESTS
    //////////////////////////////////////////////////////////////*/

    function test_tokenURI_completeIntegration() public {
        uint256 tokenId = 76;

        // Set up the same attributes as in the example 76.json
        SilhouettesRenderer.TokenAttributes memory attributes = SilhouettesRenderer.TokenAttributes({
            colorPalette: SilhouettesRenderer.ColorPalette.BlackAndWhite,
            frequency: SilhouettesRenderer.Frequency.BlisteredTurbulence,
            lineAmount: 60,
            seed: 406,
            steps: 95 // represents 9.5
         });

        vm.prank(owner);
        renderer.setTokenAttributes(tokenId, attributes);

        string memory uri = renderer.tokenURI(tokenId);

        // Verify URI structure
        assertTrue(_contains(uri, "data:application/json;utf8,"));

        // Verify default metadata is included and tokenId is replaced
        assertTrue(_contains(uri, "Silhouette%20%2376"));

        // Verify structured attributes are included
        assertTrue(_contains(uri, "Blistered%20Turbulence"));
        assertTrue(_contains(uri, "Black%20and%20White"));
        assertTrue(_contains(uri, "%2260%22")); // "60"
        assertTrue(_contains(uri, "%22406%22")); // "406"
        assertTrue(_contains(uri, "%229.5%22")); // "9.5"

        // Verify image is included
        assertTrue(_contains(uri, "data%3Aimage%2Fsvg%2Bxml%3Bbase64%2C"));
    }

    function test_tokenURI_tokenDoesNotExist() public {
        vm.expectRevert(abi.encodeWithSelector(SilhouettesRenderer.TokenDoesNotExist.selector, 999));
        renderer.tokenURI(999);
    }

    function test_tokenURI_tokenDataNotSet() public {
        vm.expectRevert(abi.encodeWithSelector(SilhouettesRenderer.TokenDataNotSet.selector, 77));
        renderer.tokenURI(77); // Token 77 has no storage data set
    }

    function test_tokenURI_attributesNotSet() public {
        uint256 tokenId = 78;

        // Set up storage data but no attributes
        bytes[] memory chunks = new bytes[](1);
        chunks[0] = LibZip.flzCompress(bytes(SAMPLE_SVG));

        vm.prank(owner);
        storageContract.setTokenData(tokenId, "", chunks);

        vm.expectRevert(abi.encodeWithSelector(SilhouettesRenderer.TokenDataNotSet.selector, tokenId));
        renderer.tokenURI(tokenId);
    }

    /*//////////////////////////////////////////////////////////////
                        EDGE CASES AND BOUNDARY TESTS
    //////////////////////////////////////////////////////////////*/

    function test_maxValues() public {
        uint256 tokenId = 79;

        // Test with maximum possible values
        SilhouettesRenderer.TokenAttributes memory attributes = SilhouettesRenderer.TokenAttributes({
            colorPalette: SilhouettesRenderer.ColorPalette.Cursed, // Last enum value
            frequency: SilhouettesRenderer.Frequency.Cursed, // Last enum value
            lineAmount: 1000, // Maximum line amount
            seed: 10_000, // Maximum seed
            steps: 1000 // represents 100.0
         });

        vm.prank(owner);
        renderer.setTokenAttributes(tokenId, attributes);

        // Set up storage data
        bytes[] memory chunks = new bytes[](1);
        chunks[0] = LibZip.flzCompress(bytes(SAMPLE_SVG));

        vm.prank(owner);
        storageContract.setTokenData(tokenId, "", chunks);

        string memory uri = renderer.tokenURI(tokenId);

        // Verify all max values are correctly handled
        assertTrue(_contains(uri, "Cursed"));
        assertTrue(_contains(uri, "%221000%22")); // "1000" for lineAmount
        assertTrue(_contains(uri, "%2210000%22")); // "10000" for seed
        assertTrue(_contains(uri, "%22100%22")); // "100" for steps (100.0)
    }

    function test_minValues() public {
        uint256 tokenId = 80;

        // Test with minimum possible values
        SilhouettesRenderer.TokenAttributes memory attributes = SilhouettesRenderer.TokenAttributes({
            colorPalette: SilhouettesRenderer.ColorPalette.BlackAndWhite, // First enum value
            frequency: SilhouettesRenderer.Frequency.Breeze, // First enum value
            lineAmount: 0, // Minimum line amount
            seed: 0, // Minimum seed
            steps: 0 // represents 0.0
         });

        vm.prank(owner);
        renderer.setTokenAttributes(tokenId, attributes);

        // Set up storage data
        bytes[] memory chunks = new bytes[](1);
        chunks[0] = LibZip.flzCompress(bytes(SAMPLE_SVG));

        vm.prank(owner);
        storageContract.setTokenData(tokenId, "", chunks);

        string memory uri = renderer.tokenURI(tokenId);

        // Verify all min values are correctly handled
        assertTrue(_contains(uri, "Black%20and%20White"));
        assertTrue(_contains(uri, "Breeze"));
        assertTrue(_contains(uri, "%220%22")); // "0" appears multiple times, this is acceptable
    }

    /*//////////////////////////////////////////////////////////////
                        ADMIN FUNCTION TESTS
    //////////////////////////////////////////////////////////////*/

    function test_setStorageContract() public {
        SilhouettesStorage newStorage = new SilhouettesStorage();

        vm.prank(owner);
        renderer.setStorageContract(newStorage);

        assertEq(address(renderer.storageContract()), address(newStorage));
    }

    function test_setStorageContract_onlyOwner() public {
        SilhouettesStorage newStorage = new SilhouettesStorage();

        vm.prank(user1);
        vm.expectRevert();
        renderer.setStorageContract(newStorage);
    }

    /*//////////////////////////////////////////////////////////////
                        JSON STRUCTURE VALIDATION TESTS
    //////////////////////////////////////////////////////////////*/

    function test_jsonStructureMatches76Example() public {
        uint256 tokenId = 76;

        // Set up the exact same attributes as in 76.json
        SilhouettesRenderer.TokenAttributes memory attributes = SilhouettesRenderer.TokenAttributes({
            colorPalette: SilhouettesRenderer.ColorPalette.BlackAndWhite,
            frequency: SilhouettesRenderer.Frequency.BlisteredTurbulence,
            lineAmount: 60,
            seed: 406,
            steps: 95 // represents 9.5
         });

        vm.prank(owner);
        renderer.setTokenAttributes(tokenId, attributes);

        string memory uri = renderer.tokenURI(tokenId);

        // Verify all the specific trait types and values from 76.json are present
        assertTrue(_contains(uri, "%22trait_type%22%3A%20%22Frequency%22"));
        assertTrue(_contains(uri, "%22trait_type%22%3A%20%22Line%20Amount%22"));
        assertTrue(_contains(uri, "%22trait_type%22%3A%20%22Color%20Palette%22"));
        assertTrue(_contains(uri, "%22trait_type%22%3A%20%22Steps%22"));
        assertTrue(_contains(uri, "%22trait_type%22%3A%20%22Seed%22"));

        // Verify the specific values match
        assertTrue(_contains(uri, "%22value%22%3A%20%22Blistered%20Turbulence%22"));
        assertTrue(_contains(uri, "%22value%22%3A%20%2260%22"));
        assertTrue(_contains(uri, "%22value%22%3A%20%22Black%20and%20White%22"));
        assertTrue(_contains(uri, "%22value%22%3A%20%229.5%22"));
        assertTrue(_contains(uri, "%22value%22%3A%20%22406%22"));
    }

    /*//////////////////////////////////////////////////////////////
                        HELPER FUNCTIONS
    //////////////////////////////////////////////////////////////*/

    function _contains(string memory haystack, string memory needle) internal pure returns (bool) {
        bytes memory haystackBytes = bytes(haystack);
        bytes memory needleBytes = bytes(needle);

        if (needleBytes.length > haystackBytes.length) {
            return false;
        }

        for (uint256 i = 0; i <= haystackBytes.length - needleBytes.length; i++) {
            bool found = true;
            for (uint256 j = 0; j < needleBytes.length; j++) {
                if (haystackBytes[i + j] != needleBytes[j]) {
                    found = false;
                    break;
                }
            }
            if (found) {
                return true;
            }
        }

        return false;
    }

    /*//////////////////////////////////////////////////////////////
                        FUZZING TESTS
    //////////////////////////////////////////////////////////////*/

    function testFuzz_tokenAttributes(
        uint8 colorPalette,
        uint8 frequency,
        uint16 lineAmount,
        uint16 seed,
        uint16 steps
    )
        public
    {
        // Bound inputs to valid enum ranges
        colorPalette = uint8(bound(colorPalette, 0, 2)); // 3 color palette options (0-2)
        frequency = uint8(bound(frequency, 0, 14)); // 15 frequency options (0-14)
        lineAmount = uint16(bound(lineAmount, 0, 1000)); // 0-1000 as specified
        seed = uint16(bound(seed, 0, 10_000)); // 0-10000 as specified
        steps = uint16(bound(steps, 0, 1000)); // 0-100.0 (stored as 0-1000)

        uint256 tokenId = 100;

        SilhouettesRenderer.TokenAttributes memory attributes = SilhouettesRenderer.TokenAttributes({
            colorPalette: SilhouettesRenderer.ColorPalette(colorPalette),
            frequency: SilhouettesRenderer.Frequency(frequency),
            lineAmount: lineAmount,
            seed: seed,
            steps: steps
        });

        vm.prank(owner);
        renderer.setTokenAttributes(tokenId, attributes);

        assertTrue(renderer.areAttributesSet(tokenId));

        SilhouettesRenderer.TokenAttributes memory retrieved = renderer.getTokenAttributes(tokenId);
        assertEq(uint8(retrieved.colorPalette), colorPalette);
        assertEq(uint8(retrieved.frequency), frequency);
        assertEq(retrieved.lineAmount, lineAmount);
        assertEq(retrieved.seed, seed);
        assertEq(retrieved.steps, steps);
    }
}
