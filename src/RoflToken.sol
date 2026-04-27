//SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {ERC20} from "@openzeppelin-contracts/token/ERC20/ERC20.sol";
import {Ownable} from "@openzeppelin-contracts/access/Ownable.sol";

/// @title RoflToken
/// @author merkle-airdrop
/// @notice ERC20 token used in the airdrop example project.
/// @dev
/// This token is intentionally simple for educational/dev workflows.
/// `mint` is public and unrestricted in current version.
contract RoflToken is ERC20, Ownable {
    /// @notice Deploys token and mints initial supply to deployer.
    /// @dev Token metadata: name = "RoflToken", symbol = "ROFL".
    constructor() ERC20("RoflToken", "ROFL") Ownable(msg.sender) {
        _mint(msg.sender, 1000000000000000000000000);
    }

    /// @notice Mints new tokens to `to`.
    /// @dev This function has no access control in current implementation.
    /// @param to Recipient of minted tokens.
    /// @param amount Amount to mint.
    function mint(address to, uint256 amount) public {
        _mint(to, amount);
    }
}