//SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {Script} from "forge-std/Script.sol";
import {Airdrop} from "../src/Airdrop.sol";
import {DevOpsTools} from "lib/foundry-devops/src/DevOpsTools.sol";

contract ClaimAirdrop is Script {
    error ClaimAirdrop_InvalidSignatureLength();
    address public constant CLAIM_ADDRESS = 0xf39Fd6e51aad88F6F4ce6aB8827279cffFb92266;
    uint256 public constant CLAIM_AMOUNT = 25 * 1e18;
    bytes32 public constant FIRST_PROOF = 0xd1445c931158119b00449ffcac3c947d028c0c359c34a6646d95962b3b55c6ad;
    bytes32 public constant SECOND_PROOF = 0xe5ebd1e1b5a5478a944ecab36a9a954ac3b6b8216875f6524caa7a1d87096576;
   
    bytes32[] public merkleProof = [FIRST_PROOF, SECOND_PROOF];

    bytes private SIGNATURE = hex"2c8855d7cbe1062b7d933545a4b5b7f9290a8f886b988f6355effa3980b6830237e9e17437c20a3ce29bde800e0777bbd7f0c08f9b952ebefd22c5f5691998721b";

    function run() external {
        address mostRecentlyDeployed = DevOpsTools.get_most_recent_deployment("Airdrop", block.chainid);
        claimAirdrop(mostRecentlyDeployed);
    }

    function claimAirdrop(address airdrop) public {
        vm.startBroadcast();
        (uint8 v,bytes32 r,bytes32 s) = splitSignature(SIGNATURE);
        Airdrop(payable(airdrop)).claim(CLAIM_ADDRESS, CLAIM_AMOUNT, merkleProof, v, r, s);
        vm.stopBroadcast();
    }

    function splitSignature(bytes memory signature) public returns (uint8 v,bytes32 r,bytes32 s) {
        if(signature.length != 65) {
            revert ClaimAirdrop_InvalidSignatureLength();
        }
        assembly {
            r := mload(add(signature, 32))
            s := mload(add(signature, 64))
            v := byte(0, mload(add(signature, 96)))
        }
    }
}