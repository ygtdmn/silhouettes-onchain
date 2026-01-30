// SPDX-License-Identifier: MIT
pragma solidity 0.8.30;

import "forge-std/Test.sol";
import "../src/Silhouettes.sol";
import "../src/SilhouettesStorage.sol";
import "../src/SilhouettesRenderer.sol";
import "../src/SilhouettesClaimer.sol";
import { IERC721A } from "@limitbreak/creator-token-standards/src/erc721c/ERC721AC.sol";
import { IERC20 } from "@openzeppelin/contracts/token/ERC20/ERC20.sol";
import { ERC721 } from "@openzeppelin/contracts/token/ERC721/ERC721.sol";
import { LibZip } from "solady/src/utils/LibZip.sol";
import { Base64 } from "solady/src/utils/Base64.sol";
import { LibString } from "solady/src/utils/LibString.sol";

contract ERC721Mock is ERC721 {
    constructor(string memory name, string memory symbol) ERC721(name, symbol) {}
    function mint(address to, uint256 tokenId) public {
        _mint(to, tokenId);
    }
}

contract SilhouettesTest is Test {
    Silhouettes public silhouettes;
    SilhouettesStorage public storageContract;
    SilhouettesRenderer public rendererContract;
    SilhouettesClaimer public claimerContract;
    ERC721Mock public mockNFT;
    address public owner;
    address public user1;
    address public user2;
    address public signer;
    uint256 public signerPrivateKey;

    // Sample data for testing
    string constant SAMPLE_METADATA =
        '"name": "Test Token #%tokenId%", "description": "A test token with special characters: &<>\\"\'"';
    string constant SAMPLE_SVG =
        '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 100 100"><circle cx="50" cy="50" r="40" fill="blue"/></svg>';
    string constant DEFAULT_METADATA = '"name": "Default Silhouette #%tokenId%", "description": "Default metadata"';

    event Transfer(address indexed from, address indexed to, uint256 indexed tokenId);

    function setUp() public {
        owner = makeAddr("owner");
        user1 = makeAddr("user1");
        user2 = makeAddr("user2");

        // Create signer with known private key for testing
        signerPrivateKey = 0x12345;
        signer = vm.addr(signerPrivateKey);

        // Deploy contracts with the proper owner
        vm.startPrank(owner);
        storageContract = new SilhouettesStorage();
        rendererContract = new SilhouettesRenderer(storageContract);
        silhouettes = new Silhouettes(rendererContract, storageContract);
        claimerContract = new SilhouettesClaimer(silhouettes, signer);
        mockNFT = new ERC721Mock("Mock NFT", "MOCK");

        // Set the claimer as a minter so it can mint tokens
        address[] memory minters = new address[](1);
        bool[] memory allowed = new bool[](1);
        minters[0] = address(claimerContract);
        allowed[0] = true;
        silhouettes.setMinterAddresses(minters, allowed);

        vm.stopPrank();
    }

    // Allow the test contract to receive ETH
    receive() external payable { }

    /*//////////////////////////////////////////////////////////////
                        DEPLOYMENT & INITIALIZATION
    //////////////////////////////////////////////////////////////*/

    function test_deployment() public view {
        assertEq(silhouettes.name(), "Silhouettes");
        assertEq(silhouettes.symbol(), "SILHOUETTES");
        assertEq(silhouettes.owner(), owner);
        assertEq(silhouettes.totalSupply(), 0); // No tokens minted at deployment
        assertEq(silhouettes.maxSupply(), 999);
        assertEq(silhouettes.balanceOf(address(silhouettes)), 0); // No tokens in contract

        // Test claimer deployment
        assertEq(address(claimerContract.silhouettes()), address(silhouettes));
        assertEq(claimerContract.signer(), signer);
    }

    function test_startTokenId() public {
        // No tokens exist initially
        vm.expectRevert();
        silhouettes.ownerOf(0);

        vm.expectRevert();
        silhouettes.ownerOf(998);

        // Token 999 should not exist (out of max supply range)
        vm.expectRevert();
        silhouettes.ownerOf(999);
    }

    /*//////////////////////////////////////////////////////////////
                            ROYALTY TESTS
    //////////////////////////////////////////////////////////////*/

    function test_royaltyInfo() public view {
        (address receiver, uint256 royaltyAmount) = silhouettes.royaltyInfo(1, 10_000);
        assertEq(receiver, owner);
        assertEq(royaltyAmount, 1000); // 10% of 10000
    }

    function test_setRoyaltyInfo() public {
        vm.prank(owner);
        silhouettes.setRoyaltyInfo(user1, 500); // 5%

        (address receiver, uint256 royaltyAmount) = silhouettes.royaltyInfo(1, 10_000);
        assertEq(receiver, user1);
        assertEq(royaltyAmount, 500);
    }

    function test_setRoyaltyInfo_onlyOwner() public {
        vm.prank(user1);
        vm.expectRevert();
        silhouettes.setRoyaltyInfo(user1, 500);
    }

    /*//////////////////////////////////////////////////////////////
                        TOKEN DATA MANAGEMENT
    //////////////////////////////////////////////////////////////*/

    function test_setTokenData() public {
        bytes[] memory chunks = new bytes[](2);
        chunks[0] = LibZip.flzCompress(bytes(SAMPLE_SVG));
        chunks[1] = LibZip.flzCompress(bytes(" continued"));

        vm.prank(owner);
        storageContract.setTokenData(0, SAMPLE_METADATA, chunks);

        string memory metadata = storageContract.getTokenMetadata(0);
        assertEq(metadata, SAMPLE_METADATA);
        assertTrue(storageContract.isTokenDataSet(0));
    }

    function test_setTokenData_onlyOwner() public {
        bytes[] memory chunks = new bytes[](1);
        chunks[0] = LibZip.flzCompress(bytes(SAMPLE_SVG));

        vm.prank(user1);
        vm.expectRevert();
        storageContract.setTokenData(0, SAMPLE_METADATA, chunks);
    }

    function test_appendChunks() public {
        // First set initial data
        bytes[] memory initialChunks = new bytes[](1);
        initialChunks[0] = LibZip.flzCompress(bytes(SAMPLE_SVG));
        vm.prank(owner);
        storageContract.setTokenData(0, SAMPLE_METADATA, initialChunks);

        // Then append more chunks
        bytes[] memory additionalChunks = new bytes[](2);
        additionalChunks[0] = LibZip.flzCompress(bytes(" part2"));
        additionalChunks[1] = LibZip.flzCompress(bytes(" part3"));
        vm.prank(owner);
        storageContract.appendChunks(0, additionalChunks);

        // Verify chunks were appended by checking we can still load the image
        assertTrue(storageContract.isTokenDataSet(0));
    }

    function test_appendChunks_onlyOwner() public {
        bytes[] memory chunks = new bytes[](1);
        chunks[0] = LibZip.flzCompress(bytes("test"));

        vm.prank(user1);
        vm.expectRevert();
        storageContract.appendChunks(0, chunks);
    }

    function test_setTokenMetadata() public {
        string memory newMetadata = '"name": "Updated Token"';
        vm.prank(owner);
        storageContract.setTokenMetadata(0, newMetadata);

        string memory metadata = storageContract.getTokenMetadata(0);
        assertEq(metadata, newMetadata);
    }

    function test_setDefaultTokenMetadata() public {
        vm.prank(owner);
        storageContract.setDefaultTokenMetadata(DEFAULT_METADATA);
        assertEq(storageContract.defaultTokenMetadata(), DEFAULT_METADATA);
    }

    /*//////////////////////////////////////////////////////////////
                        IMAGE LOADING TESTS
    //////////////////////////////////////////////////////////////*/

    function test_loadRawImage() public {
        bytes[] memory chunks = new bytes[](2);
        string memory part1 = "<svg>";
        string memory part2 = "</svg>";
        chunks[0] = LibZip.flzCompress(bytes(part1));
        chunks[1] = LibZip.flzCompress(bytes(part2));

        vm.prank(owner);
        storageContract.setTokenData(0, SAMPLE_METADATA, chunks);

        bytes memory rawImage = storageContract.loadRawImage(0);
        assertEq(string(rawImage), string.concat(part1, part2));
    }

    function test_loadImage() public {
        bytes[] memory chunks = new bytes[](1);
        chunks[0] = LibZip.flzCompress(bytes(SAMPLE_SVG));

        vm.prank(owner);
        storageContract.setTokenData(0, SAMPLE_METADATA, chunks);

        string memory image = storageContract.loadImage(0);
        string memory expectedPrefix = "data:image/svg+xml;base64,";

        // Check that it starts with the correct prefix
        bytes memory imageBytes = bytes(image);
        bytes memory prefixBytes = bytes(expectedPrefix);

        assertTrue(imageBytes.length > prefixBytes.length);

        for (uint256 i = 0; i < prefixBytes.length; i++) {
            assertEq(imageBytes[i], prefixBytes[i]);
        }
    }

    /*//////////////////////////////////////////////////////////////
                        TOKEN URI TESTS
    //////////////////////////////////////////////////////////////*/

    function test_tokenURI_basicFunctionality() public {
        bytes[] memory chunks = new bytes[](1);
        chunks[0] = LibZip.flzCompress(bytes(SAMPLE_SVG));

        // Set up default metadata for the new structured system
        vm.prank(owner);
        storageContract.setDefaultTokenMetadata(DEFAULT_METADATA);

        vm.prank(owner);
        storageContract.setTokenData(0, SAMPLE_METADATA, chunks);

        // Set structured attributes (required for new renderer)
        SilhouettesRenderer.TokenAttributes memory attributes = SilhouettesRenderer.TokenAttributes({
            colorPalette: SilhouettesRenderer.ColorPalette.BlackAndWhite,
            frequency: SilhouettesRenderer.Frequency.Breeze,
            lineAmount: 100,
            seed: 123,
            steps: 50
        });
        vm.prank(owner);
        rendererContract.setTokenAttributes(0, attributes);

        string memory uri = silhouettes.tokenURI(0);

        // Should start with data:application/json;utf8,
        bytes memory uriBytes = bytes(uri);
        string memory expectedPrefix = "data:application/json;utf8,";
        bytes memory prefixBytes = bytes(expectedPrefix);

        for (uint256 i = 0; i < prefixBytes.length; i++) {
            assertEq(uriBytes[i], prefixBytes[i]);
        }

        // Should contain structured attributes (new format)
        assertTrue(_contains(uri, "%22trait_type%22")); // "trait_type" 
        assertTrue(_contains(uri, "%22attributes%22")); // "attributes"
        assertTrue(_contains(uri, "%22image%22")); // "image" becomes %22image%22
        assertTrue(_contains(uri, "data%3Aimage%2Fsvg%2Bxml%3Bbase64%2C")); // "data:image/svg+xml;base64," becomes URI-encoded

        // Should contain the default metadata with token ID replacement
        assertTrue(_contains(uri, "Default%20Silhouette%20%230")); // "Default Silhouette #0" becomes URI-encoded
        
        // Should contain structured attribute values
        assertTrue(_contains(uri, "Breeze")); // frequency
        assertTrue(_contains(uri, "Black%20and%20White")); // color palette
        assertTrue(_contains(uri, "%22100%22")); // line amount
        assertTrue(_contains(uri, "%22123%22")); // seed
        assertTrue(_contains(uri, "%225%22")); // steps (5.0)
    }

    function test_tokenURI_tokenIdReplacement() public {
        bytes[] memory chunks = new bytes[](1);
        chunks[0] = LibZip.flzCompress(bytes(SAMPLE_SVG));

        // Set up default metadata with token ID placeholder
        string memory defaultWithPlaceholder = '"name": "Token #%tokenId%", "description": "A test token"';
        vm.prank(owner);
        storageContract.setDefaultTokenMetadata(defaultWithPlaceholder);

        string memory metadataWithPlaceholder = '"name": "Token #%tokenId%"';
        vm.prank(owner);
        storageContract.setTokenData(5, metadataWithPlaceholder, chunks);

        // Set structured attributes (required for new renderer)
        SilhouettesRenderer.TokenAttributes memory attributes = SilhouettesRenderer.TokenAttributes({
            colorPalette: SilhouettesRenderer.ColorPalette.Dawn,
            frequency: SilhouettesRenderer.Frequency.Tango,
            lineAmount: 200,
            seed: 456,
            steps: 75
        });
        vm.prank(owner);
        rendererContract.setTokenAttributes(5, attributes);

        string memory uri = silhouettes.tokenURI(5);

        // Should replace %tokenId% with actual token ID in default metadata
        assertTrue(_contains(uri, "Token%20%235"));
        assertFalse(_contains(uri, "%tokenId%"));
        
        // Should contain structured attributes
        assertTrue(_contains(uri, "Dawn"));
        assertTrue(_contains(uri, "Tango"));
    }

    function test_tokenURI_uriEscaping() public {
        bytes[] memory chunks = new bytes[](1);
        chunks[0] = LibZip.flzCompress(bytes(SAMPLE_SVG));

        // Set default metadata with characters that need URI encoding
        string memory defaultWithSpecialChars = '"name": "Test Token", "description": "Has spaces & symbols <>"';
        vm.prank(owner);
        storageContract.setDefaultTokenMetadata(defaultWithSpecialChars);

        // Metadata with characters that need URI encoding
        string memory metadataWithSpecialChars = '"name": "Test Token", "description": "Has spaces & symbols <>"';
        vm.prank(owner);
        storageContract.setTokenData(0, metadataWithSpecialChars, chunks);

        // Set structured attributes (required for new renderer)
        SilhouettesRenderer.TokenAttributes memory attributes = SilhouettesRenderer.TokenAttributes({
            colorPalette: SilhouettesRenderer.ColorPalette.Cursed,
            frequency: SilhouettesRenderer.Frequency.Storm,
            lineAmount: 300,
            seed: 789,
            steps: 85
        });
        vm.prank(owner);
        rendererContract.setTokenAttributes(0, attributes);

        string memory uri = silhouettes.tokenURI(0);

        // Should contain URI-encoded characters from default metadata
        assertTrue(_contains(uri, "Has%20spaces")); // space -> %20
        assertTrue(_contains(uri, "%26")); // & -> %26
        assertTrue(_contains(uri, "%3C")); // < -> %3C
        assertTrue(_contains(uri, "%3E")); // > -> %3E
        
        // Should contain structured attributes
        assertTrue(_contains(uri, "Cursed"));
        assertTrue(_contains(uri, "Storm"));
    }

    function test_tokenURI_defaultMetadata() public {
        bytes[] memory chunks = new bytes[](1);
        chunks[0] = LibZip.flzCompress(bytes(SAMPLE_SVG));

        // Set default metadata
        vm.prank(owner);
        storageContract.setDefaultTokenMetadata(DEFAULT_METADATA);

        // Set token data with empty metadata
        vm.prank(owner);
        storageContract.setTokenData(0, "", chunks);

        // Set structured attributes (required for new renderer)
        SilhouettesRenderer.TokenAttributes memory attributes = SilhouettesRenderer.TokenAttributes({
            colorPalette: SilhouettesRenderer.ColorPalette.BlackAndWhite,
            frequency: SilhouettesRenderer.Frequency.Focus,
            lineAmount: 50,
            seed: 111,
            steps: 30
        });
        vm.prank(owner);
        rendererContract.setTokenAttributes(0, attributes);

        string memory uri = silhouettes.tokenURI(0);

        // Should use default metadata and replace tokenId
        assertTrue(_contains(uri, "Default%20Silhouette%20%230"));
    }

    function test_tokenURI_tokenDoesNotExist() public {
        vm.expectRevert(abi.encodeWithSelector(SilhouettesRenderer.TokenDoesNotExist.selector, 999));
        silhouettes.tokenURI(999);
    }

    function test_tokenURI_metadataNotSet() public {
        vm.expectRevert(abi.encodeWithSelector(SilhouettesRenderer.TokenDataNotSet.selector, 0));
        silhouettes.tokenURI(0);
    }

    /*//////////////////////////////////////////////////////////////
                        COMPRESSION UTILITIES
    //////////////////////////////////////////////////////////////*/

    function test_zipUnzip() public view {
        bytes memory originalData = bytes("Hello, World!");
        bytes memory compressed = storageContract.zip(originalData);
        bytes memory decompressed = storageContract.unzip(compressed);

        assertEq(decompressed, originalData);
    }

    function test_zipUnzip_largeSvg() public view {
        bytes memory svgData = bytes(SAMPLE_SVG);
        bytes memory compressed = storageContract.zip(svgData);
        bytes memory decompressed = storageContract.unzip(compressed);

        assertEq(decompressed, svgData);
        assertTrue(compressed.length < svgData.length); // Should be smaller when compressed
    }

    /*//////////////////////////////////////////////////////////////
                        ASSET RESCUE TESTS
    //////////////////////////////////////////////////////////////*/

    function test_rescueETH() public {
        // Send some ETH to the contract
        vm.deal(address(silhouettes), 1 ether);

        uint256 ownerBalanceBefore = owner.balance;
        vm.prank(owner);
        silhouettes.rescueETH(owner, 1 ether);
        uint256 ownerBalanceAfter = owner.balance;

        assertEq(ownerBalanceAfter - ownerBalanceBefore, 1 ether);
        assertEq(address(silhouettes).balance, 0);
    }

    function test_rescueETH_onlyOwner() public {
        vm.prank(user1);
        vm.expectRevert();
        silhouettes.rescueETH(user1, 1 ether);
    }

    function test_rescueERC721() public {
        // Mint a token to the Silhouettes contract to test rescue functionality
        mockNFT.mint(address(silhouettes), 110);
        assertEq(mockNFT.ownerOf(110), address(silhouettes));

        vm.prank(owner);
        silhouettes.rescueERC721(address(mockNFT), owner, 110);
        assertEq(mockNFT.ownerOf(110), owner);
    }

    function test_rescueERC721_onlyOwner() public {
        // Mint a token to the Silhouettes contract
        mockNFT.mint(address(silhouettes), 0);

        vm.prank(user1);
        vm.expectRevert();
        silhouettes.rescueERC721(address(mockNFT), user1, 0);
    }

    /*//////////////////////////////////////////////////////////////
                    CONTRACT MANAGEMENT TESTS
    //////////////////////////////////////////////////////////////*/

    function test_setRendererContract() public {
        SilhouettesRenderer newRenderer = new SilhouettesRenderer(storageContract);

        vm.prank(owner);
        silhouettes.setRendererContract(newRenderer);
        assertEq(address(silhouettes.rendererContract()), address(newRenderer));
    }

    function test_setRendererContract_onlyOwner() public {
        SilhouettesRenderer newRenderer = new SilhouettesRenderer(storageContract);

        vm.prank(user1);
        vm.expectRevert();
        silhouettes.setRendererContract(newRenderer);
    }

    function test_setStorageContract() public {
        SilhouettesStorage newStorage = new SilhouettesStorage();

        vm.prank(owner);
        silhouettes.setStorageContract(newStorage);
        assertEq(address(silhouettes.storageContract()), address(newStorage));
    }

    function test_setStorageContract_onlyOwner() public {
        SilhouettesStorage newStorage = new SilhouettesStorage();

        vm.prank(user1);
        vm.expectRevert();
        silhouettes.setStorageContract(newStorage);
    }

    /*//////////////////////////////////////////////////////////////
                        STORAGE CONTRACT TESTS
    //////////////////////////////////////////////////////////////*/

    function test_storageContract_getTokenChunks() public {
        bytes[] memory chunks = new bytes[](2);
        chunks[0] = LibZip.flzCompress(bytes("chunk1"));
        chunks[1] = LibZip.flzCompress(bytes("chunk2"));

        vm.prank(owner);
        storageContract.setTokenData(0, SAMPLE_METADATA, chunks);

        address[] memory storedChunks = storageContract.getTokenChunks(0);
        assertEq(storedChunks.length, 2);
    }

    function test_storageContract_tokenDataNotSet() public {
        vm.expectRevert(abi.encodeWithSelector(SilhouettesStorage.TokenDataNotSet.selector, 999));
        storageContract.loadRawImage(999);
    }

    /*//////////////////////////////////////////////////////////////
                        RENDERER CONTRACT TESTS
    //////////////////////////////////////////////////////////////*/

    function test_rendererContract_setStorageContract() public {
        SilhouettesStorage newStorage = new SilhouettesStorage();

        vm.prank(owner);
        rendererContract.setStorageContract(newStorage);
        assertEq(address(rendererContract.storageContract()), address(newStorage));
    }

    function test_rendererContract_setStorageContract_onlyOwner() public {
        SilhouettesStorage newStorage = new SilhouettesStorage();

        vm.prank(user1);
        vm.expectRevert();
        rendererContract.setStorageContract(newStorage);
    }

    /*//////////////////////////////////////////////////////////////
                        INTERFACE SUPPORT
    //////////////////////////////////////////////////////////////*/

    function test_supportsInterface() public view {
        // ERC721 interface
        assertTrue(silhouettes.supportsInterface(0x80ac58cd));

        // ERC2981 (royalty) interface
        assertTrue(silhouettes.supportsInterface(0x2a55205a));

        // ERC165 interface
        assertTrue(silhouettes.supportsInterface(0x01ffc9a7));
    }

    /*//////////////////////////////////////////////////////////////
                        TOKEN MINTING & CLAIMING TESTS
    //////////////////////////////////////////////////////////////*/

    function test_setSigner() public {
        address newSigner = makeAddr("newSigner");

        vm.prank(owner);
        claimerContract.setSigner(newSigner);

        assertEq(claimerContract.signer(), newSigner);
    }

    function test_setSigner_onlyOwner() public {
        address newSigner = makeAddr("newSigner");

        vm.prank(user1);
        vm.expectRevert();
        claimerContract.setSigner(newSigner);
    }

    function test_mint() public {
        uint256 tokenId = 1;

        // Check initial state
        assertEq(silhouettes.totalSupply(), 0);
        assertEq(silhouettes.balanceOf(user1), 0);

        vm.expectEmit(true, true, true, true);
        emit Transfer(address(0), user1, tokenId);

        vm.prank(owner);
        silhouettes.mint(user1, tokenId);

        // Check post-mint state
        assertEq(silhouettes.totalSupply(), 1);
        assertEq(silhouettes.balanceOf(user1), 1);
        assertEq(silhouettes.ownerOf(tokenId), user1);
    }

    function test_mint_multipleMints() public {
        vm.startPrank(owner);

        // Mint multiple tokens
        silhouettes.mint(user1, 1);
        silhouettes.mint(user2, 2);
        silhouettes.mint(user1, 3);

        vm.stopPrank();

        assertEq(silhouettes.totalSupply(), 3);
        assertEq(silhouettes.balanceOf(user1), 2);
        assertEq(silhouettes.balanceOf(user2), 1);
        assertEq(silhouettes.ownerOf(1), user1);
        assertEq(silhouettes.ownerOf(2), user2);
        assertEq(silhouettes.ownerOf(3), user1);
    }

    function test_mint_onlyMinters() public {
        vm.prank(user1);
        vm.expectRevert(abi.encodeWithSelector(Silhouettes.NotMinter.selector));
        silhouettes.mint(user1, 1);
    }

    function test_setMinterAddresses() public {
        address[] memory minters = new address[](2);
        bool[] memory allowed = new bool[](2);
        minters[0] = user1;
        minters[1] = user2;
        allowed[0] = true;
        allowed[1] = false;

        vm.prank(owner);
        silhouettes.setMinterAddresses(minters, allowed);

        // user1 should be able to mint
        vm.prank(user1);
        silhouettes.mint(user1, 1);
        assertEq(silhouettes.ownerOf(1), user1);

        // user2 should not be able to mint
        vm.prank(user2);
        vm.expectRevert(abi.encodeWithSelector(Silhouettes.NotMinter.selector));
        silhouettes.mint(user2, 2);
    }

    function test_setMinterAddresses_onlyOwner() public {
        address[] memory minters = new address[](1);
        bool[] memory allowed = new bool[](1);
        minters[0] = user1;
        allowed[0] = true;

        vm.prank(user1);
        vm.expectRevert();
        silhouettes.setMinterAddresses(minters, allowed);
    }

    function test_claimToken_validSignature() public {
        uint256 tokenId = 1;
        address claimer = user1;

        // Create the message that should be signed
        string memory message = string(
            abi.encodePacked(
                LibString.toHexString(uint256(uint160(claimer)), 20),
                " is the owner of ",
                LibString.toString(tokenId),
                " and burned the solana token for bridging purpose."
            )
        );

        // Hash the message
        bytes32 messageHash = keccak256(abi.encodePacked(message));

        // Sign the message with the signer's private key
        (uint8 v, bytes32 r, bytes32 s) = vm.sign(signerPrivateKey, messageHash);
        bytes memory signature = abi.encodePacked(r, s, v);

        // Check initial state
        assertEq(silhouettes.totalSupply(), 0);
        assertEq(silhouettes.balanceOf(user2), 0);

        vm.expectEmit(true, true, true, true);
        emit Transfer(address(0), user2, tokenId);

        // Claim the token (user1 claims for user2)
        vm.prank(claimer);
        claimerContract.claimToken(user2, tokenId, signature);

        // Check post-claim state
        assertEq(silhouettes.totalSupply(), 1);
        assertEq(silhouettes.balanceOf(user2), 1);
        assertEq(silhouettes.ownerOf(tokenId), user2);
    }

    function test_claimToken_invalidSignature() public {
        uint256 tokenId = 1;
        address claimer = user1;

        // Create a wrong message
        string memory wrongMessage = "wrong message";
        bytes32 wrongMessageHash = keccak256(abi.encodePacked(wrongMessage));

        // Sign the wrong message
        (uint8 v, bytes32 r, bytes32 s) = vm.sign(signerPrivateKey, wrongMessageHash);
        bytes memory invalidSignature = abi.encodePacked(r, s, v);

        vm.prank(claimer);
        vm.expectRevert(abi.encodeWithSelector(SilhouettesClaimer.InvalidSignature.selector));
        claimerContract.claimToken(user2, tokenId, invalidSignature);
    }

    function test_claimToken_wrongSigner() public {
        uint256 tokenId = 1;
        address claimer = user1;
        uint256 wrongPrivateKey = 0x54321;

        // Create the correct message
        string memory message = string(
            abi.encodePacked(
                LibString.toHexString(uint256(uint160(claimer)), 20),
                " is the owner of ",
                LibString.toString(tokenId),
                " and burned the solana token for bridging purpose."
            )
        );

        bytes32 messageHash = keccak256(abi.encodePacked(message));

        // Sign with wrong private key
        (uint8 v, bytes32 r, bytes32 s) = vm.sign(wrongPrivateKey, messageHash);
        bytes memory wrongSignature = abi.encodePacked(r, s, v);

        vm.prank(claimer);
        vm.expectRevert(abi.encodeWithSelector(SilhouettesClaimer.InvalidSignature.selector));
        claimerContract.claimToken(user2, tokenId, wrongSignature);
    }

    function test_claimToken_messageFormat() public {
        uint256 tokenId = 123;
        address claimer = user1;

        // Test that the exact message format is used
        string memory expectedMessage = string(
            abi.encodePacked(
                LibString.toHexString(uint256(uint160(claimer)), 20),
                " is the owner of ",
                LibString.toString(tokenId),
                " and burned the solana token for bridging purpose."
            )
        );

        bytes32 messageHash = keccak256(abi.encodePacked(expectedMessage));
        (uint8 v, bytes32 r, bytes32 s) = vm.sign(signerPrivateKey, messageHash);
        bytes memory signature = abi.encodePacked(r, s, v);

        vm.prank(claimer);
        claimerContract.claimToken(user2, tokenId, signature);

        assertEq(silhouettes.ownerOf(tokenId), user2);
    }

    function test_claimToken_multipleTokens() public {
        // Test claiming multiple tokens
        uint256[] memory tokenIds = new uint256[](3);
        tokenIds[0] = 1;
        tokenIds[1] = 5;
        tokenIds[2] = 10;

        for (uint256 i = 0; i < tokenIds.length; i++) {
            uint256 tokenId = tokenIds[i];

            string memory message = string(
                abi.encodePacked(
                    LibString.toHexString(uint256(uint160(user1)), 20),
                    " is the owner of ",
                    LibString.toString(tokenId),
                    " and burned the solana token for bridging purpose."
                )
            );

            bytes32 messageHash = keccak256(abi.encodePacked(message));
            (uint8 v, bytes32 r, bytes32 s) = vm.sign(signerPrivateKey, messageHash);
            bytes memory signature = abi.encodePacked(r, s, v);

            vm.prank(user1);
            claimerContract.claimToken(user2, tokenId, signature);
        }

        assertEq(silhouettes.totalSupply(), 3);
        assertEq(silhouettes.balanceOf(user2), 3);

        for (uint256 i = 0; i < tokenIds.length; i++) {
            assertEq(silhouettes.ownerOf(tokenIds[i]), user2);
        }
    }

    function test_burn() public {
        uint256 tokenId = 1;

        // First mint a token
        vm.prank(owner);
        silhouettes.mint(user1, tokenId);

        assertEq(silhouettes.totalSupply(), 1);
        assertEq(silhouettes.balanceOf(user1), 1);
        assertEq(silhouettes.ownerOf(tokenId), user1);

        vm.expectEmit(true, true, true, true);
        emit Transfer(user1, address(0), tokenId);

        // Burn the token as owner
        vm.prank(user1);
        silhouettes.burn(tokenId);

        // Check post-burn state
        assertEq(silhouettes.totalSupply(), 0);
        assertEq(silhouettes.balanceOf(user1), 0);

        vm.expectRevert();
        silhouettes.ownerOf(tokenId);
    }

    function test_burn_onlyApprovedOrOwner() public {
        uint256 tokenId = 1;

        // First mint a token
        vm.prank(owner);
        silhouettes.mint(user1, tokenId);

        // Try to burn as non-owner/non-approved
        vm.prank(user2);
        vm.expectRevert(abi.encodeWithSelector(Silhouettes.NotApprovedOrOwner.selector));
        silhouettes.burn(tokenId);
    }

    function test_burn_approved() public {
        uint256 tokenId = 1;

        // First mint a token
        vm.prank(owner);
        silhouettes.mint(user1, tokenId);

        // Approve user2 to burn the token
        vm.prank(user1);
        silhouettes.approve(user2, tokenId);

        // Now user2 can burn
        vm.prank(user2);
        silhouettes.burn(tokenId);

        assertEq(silhouettes.totalSupply(), 0);
    }

    /*//////////////////////////////////////////////////////////////
                        MULTIPLE CLAIMS TESTS
    //////////////////////////////////////////////////////////////*/

    function test_claimMultipleTokens_validSignature() public {
        uint256[] memory tokenIds = new uint256[](3);
        tokenIds[0] = 1;
        tokenIds[1] = 5;
        tokenIds[2] = 10;
        address claimer = user1;

        // Build the comma-separated string of token IDs (same logic as contract)
        string memory tokenIdsString;
        for (uint256 i = 0; i < tokenIds.length; i++) {
            if (i > 0) {
                tokenIdsString = string(abi.encodePacked(tokenIdsString, ", "));
            }
            tokenIdsString = string(abi.encodePacked(tokenIdsString, LibString.toString(tokenIds[i])));
        }

        // Create the message that should be signed
        string memory message = string(
            abi.encodePacked(
                LibString.toHexString(uint256(uint160(claimer)), 20),
                " is the owner of tokens ",
                tokenIdsString,
                " and burned the solana tokens for bridging purpose."
            )
        );

        // Hash the message
        bytes32 messageHash = keccak256(abi.encodePacked(message));

        // Sign the message with the signer's private key
        (uint8 v, bytes32 r, bytes32 s) = vm.sign(signerPrivateKey, messageHash);
        bytes memory signature = abi.encodePacked(r, s, v);

        // Check initial state
        assertEq(silhouettes.totalSupply(), 0);
        assertEq(silhouettes.balanceOf(user2), 0);

        // Expect Transfer events for each token
        for (uint256 i = 0; i < tokenIds.length; i++) {
            vm.expectEmit(true, true, true, true);
            emit Transfer(address(0), user2, tokenIds[i]);
        }

        // Claim multiple tokens (user1 claims for user2)
        vm.prank(claimer);
        claimerContract.claimMultipleTokens(user2, tokenIds, signature);

        // Check post-claim state
        assertEq(silhouettes.totalSupply(), tokenIds.length);
        assertEq(silhouettes.balanceOf(user2), tokenIds.length);

        // Verify each token is owned by user2
        for (uint256 i = 0; i < tokenIds.length; i++) {
            assertEq(silhouettes.ownerOf(tokenIds[i]), user2);
        }
    }

    function test_claimMultipleTokens_invalidSignature() public {
        uint256[] memory tokenIds = new uint256[](2);
        tokenIds[0] = 1;
        tokenIds[1] = 2;
        address claimer = user1;

        // Create a wrong message
        string memory wrongMessage = "wrong message for multiple tokens";
        bytes32 wrongMessageHash = keccak256(abi.encodePacked(wrongMessage));

        // Sign the wrong message
        (uint8 v, bytes32 r, bytes32 s) = vm.sign(signerPrivateKey, wrongMessageHash);
        bytes memory invalidSignature = abi.encodePacked(r, s, v);

        vm.prank(claimer);
        vm.expectRevert(abi.encodeWithSelector(SilhouettesClaimer.InvalidSignature.selector));
        claimerContract.claimMultipleTokens(user2, tokenIds, invalidSignature);
    }

    function test_claimMultipleTokens_wrongSigner() public {
        uint256[] memory tokenIds = new uint256[](2);
        tokenIds[0] = 1;
        tokenIds[1] = 2;
        address claimer = user1;
        uint256 wrongPrivateKey = 0x54321;

        // Build the token IDs string
        string memory tokenIdsString = "1, 2";

        // Create the correct message
        string memory message = string(
            abi.encodePacked(
                LibString.toHexString(uint256(uint160(claimer)), 20),
                " is the owner of tokens ",
                tokenIdsString,
                " and burned the solana tokens for bridging purpose."
            )
        );

        bytes32 messageHash = keccak256(abi.encodePacked(message));

        // Sign with wrong private key
        (uint8 v, bytes32 r, bytes32 s) = vm.sign(wrongPrivateKey, messageHash);
        bytes memory wrongSignature = abi.encodePacked(r, s, v);

        vm.prank(claimer);
        vm.expectRevert(abi.encodeWithSelector(SilhouettesClaimer.InvalidSignature.selector));
        claimerContract.claimMultipleTokens(user2, tokenIds, wrongSignature);
    }

    function test_claimMultipleTokens_messageFormat() public {
        uint256[] memory tokenIds = new uint256[](4);
        tokenIds[0] = 123;
        tokenIds[1] = 456;
        tokenIds[2] = 789;
        tokenIds[3] = 998; // Changed from 999 to 998 (max supply is 999, so valid IDs are 0-998)
        address claimer = user1;

        // Test that the exact message format is used - build expected string manually
        string memory expectedTokenIdsString = "123, 456, 789, 998";
        string memory expectedMessage = string(
            abi.encodePacked(
                LibString.toHexString(uint256(uint160(claimer)), 20),
                " is the owner of tokens ",
                expectedTokenIdsString,
                " and burned the solana tokens for bridging purpose."
            )
        );

        bytes32 messageHash = keccak256(abi.encodePacked(expectedMessage));
        (uint8 v, bytes32 r, bytes32 s) = vm.sign(signerPrivateKey, messageHash);
        bytes memory signature = abi.encodePacked(r, s, v);

        vm.prank(claimer);
        claimerContract.claimMultipleTokens(user2, tokenIds, signature);

        // Verify all tokens were minted
        for (uint256 i = 0; i < tokenIds.length; i++) {
            assertEq(silhouettes.ownerOf(tokenIds[i]), user2);
        }
    }

    function test_claimMultipleTokens_singleToken() public {
        uint256[] memory tokenIds = new uint256[](1);
        tokenIds[0] = 42;
        address claimer = user1;

        // For a single token, the string should just be the token ID without commas
        string memory tokenIdsString = "42";
        string memory message = string(
            abi.encodePacked(
                LibString.toHexString(uint256(uint160(claimer)), 20),
                " is the owner of tokens ",
                tokenIdsString,
                " and burned the solana tokens for bridging purpose."
            )
        );

        bytes32 messageHash = keccak256(abi.encodePacked(message));
        (uint8 v, bytes32 r, bytes32 s) = vm.sign(signerPrivateKey, messageHash);
        bytes memory signature = abi.encodePacked(r, s, v);

        vm.prank(claimer);
        claimerContract.claimMultipleTokens(user2, tokenIds, signature);

        assertEq(silhouettes.totalSupply(), 1);
        assertEq(silhouettes.ownerOf(42), user2);
    }

    function test_claimMultipleTokens_emptyArray() public {
        uint256[] memory tokenIds = new uint256[](0);
        address claimer = user1;

        // Empty array should create empty string
        string memory message = string(
            abi.encodePacked(
                LibString.toHexString(uint256(uint160(claimer)), 20),
                " is the owner of tokens ",
                "",
                " and burned the solana tokens for bridging purpose."
            )
        );

        bytes32 messageHash = keccak256(abi.encodePacked(message));
        (uint8 v, bytes32 r, bytes32 s) = vm.sign(signerPrivateKey, messageHash);
        bytes memory signature = abi.encodePacked(r, s, v);

        vm.prank(claimer);
        claimerContract.claimMultipleTokens(user2, tokenIds, signature);

        // Should complete without minting any tokens
        assertEq(silhouettes.totalSupply(), 0);
        assertEq(silhouettes.balanceOf(user2), 0);
    }

    function test_claimMultipleTokens_largeArray() public {
        // Test with 10 tokens
        uint256[] memory tokenIds = new uint256[](10);
        for (uint256 i = 0; i < 10; i++) {
            tokenIds[i] = i + 1; // Token IDs 1-10
        }
        address claimer = user1;

        // Build the expected token IDs string
        string memory tokenIdsString = "1, 2, 3, 4, 5, 6, 7, 8, 9, 10";
        string memory message = string(
            abi.encodePacked(
                LibString.toHexString(uint256(uint160(claimer)), 20),
                " is the owner of tokens ",
                tokenIdsString,
                " and burned the solana tokens for bridging purpose."
            )
        );

        bytes32 messageHash = keccak256(abi.encodePacked(message));
        (uint8 v, bytes32 r, bytes32 s) = vm.sign(signerPrivateKey, messageHash);
        bytes memory signature = abi.encodePacked(r, s, v);

        vm.prank(claimer);
        claimerContract.claimMultipleTokens(user2, tokenIds, signature);

        assertEq(silhouettes.totalSupply(), 10);
        assertEq(silhouettes.balanceOf(user2), 10);

        // Verify all tokens were minted correctly
        for (uint256 i = 0; i < 10; i++) {
            assertEq(silhouettes.ownerOf(tokenIds[i]), user2);
        }
    }

    function test_claimMultipleTokens_nonSequentialTokenIds() public {
        uint256[] memory tokenIds = new uint256[](5);
        tokenIds[0] = 100;
        tokenIds[1] = 50;
        tokenIds[2] = 998; // Changed from 999 to 998 (max supply is 999, so valid IDs are 0-998)
        tokenIds[3] = 1;
        tokenIds[4] = 500;
        address claimer = user1;

        // Build the expected token IDs string (should preserve order)
        string memory tokenIdsString = "100, 50, 998, 1, 500";
        string memory message = string(
            abi.encodePacked(
                LibString.toHexString(uint256(uint160(claimer)), 20),
                " is the owner of tokens ",
                tokenIdsString,
                " and burned the solana tokens for bridging purpose."
            )
        );

        bytes32 messageHash = keccak256(abi.encodePacked(message));
        (uint8 v, bytes32 r, bytes32 s) = vm.sign(signerPrivateKey, messageHash);
        bytes memory signature = abi.encodePacked(r, s, v);

        vm.prank(claimer);
        claimerContract.claimMultipleTokens(user2, tokenIds, signature);

        assertEq(silhouettes.totalSupply(), 5);
        assertEq(silhouettes.balanceOf(user2), 5);

        // Verify all specific tokens were minted
        for (uint256 i = 0; i < tokenIds.length; i++) {
            assertEq(silhouettes.ownerOf(tokenIds[i]), user2);
        }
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

    function testFuzz_tokenIdReplacement(uint256 tokenId) public {
        tokenId = bound(tokenId, 0, 998); // Valid token ID range

        bytes[] memory chunks = new bytes[](1);
        chunks[0] = LibZip.flzCompress(bytes(SAMPLE_SVG));

        // Set default metadata with placeholder
        string memory defaultWithPlaceholder = '"name": "Fuzz Token #%tokenId%", "description": "Fuzz test"';
        vm.prank(owner);
        storageContract.setDefaultTokenMetadata(defaultWithPlaceholder);

        string memory metadataWithPlaceholder = '"name": "Fuzz Token #%tokenId%"';
        vm.prank(owner);
        storageContract.setTokenData(tokenId, metadataWithPlaceholder, chunks);

        // Set structured attributes (required for new renderer)
        SilhouettesRenderer.TokenAttributes memory attributes = SilhouettesRenderer.TokenAttributes({
            colorPalette: SilhouettesRenderer.ColorPalette.BlackAndWhite,
            frequency: SilhouettesRenderer.Frequency.Breeze,
            lineAmount: 150,
            seed: 999,
            steps: 60
        });
        vm.prank(owner);
        rendererContract.setTokenAttributes(tokenId, attributes);

        string memory uri = silhouettes.tokenURI(tokenId);

        // Should not contain the placeholder
        assertFalse(_contains(uri, "%tokenId%"));

        // Should contain some form of the token ID (URI encoded) in default metadata
        if (tokenId < 10) {
            assertTrue(_contains(uri, string.concat("Fuzz%20Token%20%23", vm.toString(tokenId))));
        }
        
        // Should contain structured attributes
        assertTrue(_contains(uri, "%22attributes%22"));
    }

    function testFuzz_setTokenData(string memory metadata, bytes memory imageData) public {
        vm.assume(bytes(metadata).length > 0);
        vm.assume(imageData.length > 0);
        vm.assume(imageData.length < 10_000); // Reasonable size limit

        bytes[] memory chunks = new bytes[](1);
        chunks[0] = LibZip.flzCompress(imageData);

        vm.prank(owner);
        storageContract.setTokenData(0, metadata, chunks);

        string memory storedMetadata = storageContract.getTokenMetadata(0);
        assertEq(storedMetadata, metadata);
        assertTrue(storageContract.isTokenDataSet(0));
    }
}
