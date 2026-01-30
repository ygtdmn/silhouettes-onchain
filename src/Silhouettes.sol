// SPDX-License-Identifier: MIT

pragma solidity 0.8.30;

import { OwnableBasic } from "@limitbreak/creator-token-standards/src/access/OwnableBasic.sol";
import { ERC721C } from "@limitbreak/creator-token-standards/src/erc721c/ERC721C.sol";
import { ERC721OpenZeppelin } from "@limitbreak/creator-token-standards/src/token/erc721/ERC721OpenZeppelin.sol";
import {
    BasicRoyalties, ERC2981
} from "@limitbreak/creator-token-standards/src/programmable-royalties/BasicRoyalties.sol";
import { IERC20 } from "@openzeppelin/contracts/token/ERC20/ERC20.sol";
import { IERC721 } from "@openzeppelin/contracts/token/ERC721/IERC721.sol";
import { Lifebuoy } from "solady/src/utils/Lifebuoy.sol";
import { SignatureCheckerLib } from "solady/src/utils/SignatureCheckerLib.sol";
import { LibString } from "solady/src/utils/LibString.sol";
import { ISilhouettesRenderer } from "./interfaces/ISilhouettesRenderer.sol";
import { ISilhouettesStorage } from "./interfaces/ISilhouettesStorage.sol";

// ######################################################################
// ######################################################################
// ############################+   +########  ###########################
// ########################+   ##########  -#######-#####################
// ##################     ###########+   #####+   +######################
// ################################   #####.   ####     #################
// #############################   #####-  +###   -##     -##############
// ########################+.  +#####+  +##.  ++         ..  -###########
// ###################+    .#######   ##   +           +#################
// #########.         +#########.  +##  -        +#+            +########
// ###########################  ###-  #     .#-   #######################
// #######################   +###  -      .  -###########################
// ###################.   ####+  #        -####+       .-++.       +#####
// #####  +#####.    -######-  #        +##   .+#########################
// ######################+  ##        +#   ##############################
// ###################+   ##  .     .#  .################################
// ################+   ###  +      #  -######        ....        ########
// ###########+   .#####  #    . ++  ####.  ######################-  -###
// ###+     -########-  #. -    #  ###+  ################################
// ################   #+    # .- -##+  ##################################
// #############-  +##  #    #  ###  ####################################
// #########.   ####  #  +  #  ##  ########+.               -############
// ####    -######  ++ .- +. +#- .######   -#################+     ######
// #############  ##  #  #  ##  #####+  +##########################..####
// ##########  -##- ++ +#  ##  ####- -###################################
// ######+   ###-  #  #- +#  +###-  #####################################
// ############  #+  #  ##  ###+  #######################################
// #########+ .##  ##  ## -###  #########################################
// ########--##+ .#- +#. ###+ .########.   +##########+      .###########
// ###########  ##  ##  ###  #######.  -######################-+#########
// ############## -## .##+ -######  -####################################
// #############.##+ ###  ######  #######################################
// ###############- ##+  #####  #########################################
// ##################+ #####  +##########################################
// #######################- +############################################
// ###################################      .--##########################
// ######################################################################
// ######################################################################

/**
 * @title Silhouettes
 * @author Silhouettes by Serc
 * @author Smart Contract by Yigit Duman
 */
contract Silhouettes is OwnableBasic, ERC721C, BasicRoyalties, Lifebuoy {
    ISilhouettesRenderer public rendererContract;
    ISilhouettesStorage public storageContract;
    uint256 private _totalSupply;

    mapping(address => bool) public minterAddresses;

    error NotApprovedOrOwner();
    error NotMinter();
    error ExceedsMaxSupply();

    /**
     * @notice Constructor
     * @dev Mints all tokens to the contract address
     */
    constructor(
        ISilhouettesRenderer _renderer,
        ISilhouettesStorage _storage
    )
        ERC721OpenZeppelin("Silhouettes", "SILHOUETTES")
        OwnableBasic()
        BasicRoyalties(msg.sender, 1000)
        Lifebuoy()
    {
        rendererContract = _renderer;
        storageContract = _storage;
    }

    /**
     * @notice Returns the maximum number of tokens that can exist
     * @return Maximum supply of 999 tokens
     */
    function maxSupply() public pure returns (uint256) {
        return 999;
    }

    /**
     * @notice Returns the total number of tokens minted
     * @return Total supply of tokens
     */
    function totalSupply() external view returns (uint256) {
        return _totalSupply;
    }

    /**
     * @notice Returns the token URI for a given token ID
     * @param tokenId The ID of the token to get the URI for
     * @return The token URI
     */
    function tokenURI(uint256 tokenId) public view override returns (string memory) {
        return rendererContract.tokenURI(tokenId);
    }

    /**
     * @notice Checks if the contract supports a given interface
     * @param interfaceId The interface identifier to check
     * @return True if the interface is supported, false otherwise
     * @dev Supports both ERC721AC and ERC2981 (royalty) interfaces
     */
    function supportsInterface(bytes4 interfaceId) public view virtual override(ERC721C, ERC2981) returns (bool) {
        return ERC721C.supportsInterface(interfaceId) || super.supportsInterface(interfaceId);
    }

    /**
     * @notice Mints tokens to a given address
     * @param to The address to mint tokens to
     * @param tokenId The token ID to mint
     * @dev Only callable by contract owner or minter addresses
     */
    function mint(address to, uint256 tokenId) external onlyMinters {
        require(_totalSupply < maxSupply(), ExceedsMaxSupply());
        require(tokenId < maxSupply(), ExceedsMaxSupply());
        _mint(to, tokenId);
        _totalSupply++;
    }

    /**
     * @notice Burns a token permanently, can only be called by token owner or approved addresses
     * @param tokenId The ID of the token to burn
     */
    function burn(uint256 tokenId) external {
        require(_isApprovedOrOwner(msg.sender, tokenId), NotApprovedOrOwner());
        _burn(tokenId);
        _totalSupply--;
    }

    /**
     * @notice Updates the default royalty information for all tokens
     * @param receiver Address that will receive royalty payments
     * @param feeNumerator Royalty amount in basis points (e.g., 1000 = 10%)
     * @dev Only callable by contract owner
     *      feeNumerator must be <= 10000 (100%)
     */
    function setRoyaltyInfo(address receiver, uint96 feeNumerator) external onlyOwner {
        _setDefaultRoyalty(receiver, feeNumerator);
    }

    /**
     * @notice Sets the renderer contract
     * @param _renderer The new renderer contract
     */
    function setRendererContract(ISilhouettesRenderer _renderer) external onlyOwner {
        rendererContract = _renderer;
    }

    /**
     * @notice Sets the storage contract
     * @param _storage The new storage contract
     */
    function setStorageContract(ISilhouettesStorage _storage) external onlyOwner {
        storageContract = _storage;
    }

    /**
     * @notice Sets the minter addresses
     * @param addresses The addresses to set as minters
     * @param allowed Whether the addresses are allowed to mint
     */
    function setMinterAddresses(address[] calldata addresses, bool[] calldata allowed) external onlyOwner {
        for (uint256 i = 0; i < addresses.length; i++) {
            minterAddresses[addresses[i]] = allowed[i];
        }
    }

    /**
     * @notice Modifier to check if the caller is a minter
     */
    modifier onlyMinters() {
        require(msg.sender == owner() || minterAddresses[msg.sender], NotMinter());
        _;
    }
}
