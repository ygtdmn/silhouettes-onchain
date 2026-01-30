// SPDX-License-Identifier: MIT

pragma solidity 0.8.30;

interface ISilhouettesRenderer {
    function tokenURI(uint256 tokenId) external view returns (string memory);
}
