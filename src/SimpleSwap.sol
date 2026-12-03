// SPDX-License-Identifier: MIT
pragma solidity ^0.8.26;

import "./TestToken.sol";

/// @title SimpleSwap — fixed-rate swap pool used as the DCA buy venue.
/// @notice Stands in for a real DEX (Uniswap etc.) so the demo is fully
///         self-contained on Lasna testnet. Rate: ASSET is priced at
///         $2,500 with USD at 6 decimals and ASSET at 18 decimals, i.e.
///         amountOut = amountIn * RATE_NUM / RATE_DEN.
contract SimpleSwap {
    TestToken public immutable tokenIn; // USD (6 dp)
    TestToken public immutable tokenOut; // ASSET (18 dp)

    // 1 USD unit (1e-6 dollar) buys 4e8 ASSET sub-units (4e-10 ASSET),
    // i.e. a full $1 buys 0.0004 ASSET at the $2,500 reference price.
    uint256 public constant RATE_NUM = 4e8;
    uint256 public constant RATE_DEN = 1;

    event Swap(address indexed buyer, uint256 amountIn, uint256 amountOut);

    constructor(address _tokenIn, address _tokenOut) {
        tokenIn = TestToken(_tokenIn);
        tokenOut = TestToken(_tokenOut);
    }

    function quote(uint256 amountIn) public pure returns (uint256) {
        return (amountIn * RATE_NUM) / RATE_DEN;
    }

    function swap(uint256 amountIn) external returns (uint256 amountOut) {
        amountOut = quote(amountIn);
        require(tokenOut.balanceOf(address(this)) >= amountOut, "pool dry");
        require(tokenIn.transferFrom(msg.sender, address(this), amountIn), "in");
        require(tokenOut.transfer(msg.sender, amountOut), "out");
        emit Swap(msg.sender, amountIn, amountOut);
    }
}
