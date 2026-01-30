// SPDX-License-Identifier: MIT

pragma solidity 0.8.30;

interface ISilhouettesStorage {
    function getTokenImageURI(uint256 tokenId) external view returns (string memory);
    function getTokenRawImage(uint256 tokenId) external view returns (bytes memory);
    function getTokenMetadata(uint256 tokenId) external view returns (string memory);
    function getTokenChunks(uint256 tokenId) external view returns (address[] memory);
    function isTokenDataSet(uint256 tokenId) external view returns (bool);
}
