//SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {Script} from "forge-std/Script.sol";
import {Airdrop} from "../src/Airdrop.sol";
import {RoflToken} from "../src/RoflToken.sol";
import {IERC20} from "@openzeppelin-contracts/token/ERC20/IERC20.sol";

contract DeployAirdrop is Script {

    bytes32 private s_merkleRoot = 0xaa5d581231e596618465a56aa0f5870ba6e20785fe436d5bfb82b08662ccc7c4;
    uint256 private s_amountToTransfer = 4*25 * 1e18;

    function run() external returns (Airdrop,RoflToken) {
        return deployAirdrop();
    }

    function deployAirdrop() public returns (Airdrop,RoflToken) {
        vm.startBroadcast();
        RoflToken roflToken = new RoflToken();
        Airdrop airdrop = new Airdrop(s_merkleRoot, IERC20(address(roflToken)));
        roflToken.mint(roflToken.owner(), s_amountToTransfer);
        roflToken.transfer(address(airdrop), s_amountToTransfer);
        vm.stopBroadcast();
        return (airdrop, roflToken);
    }

}