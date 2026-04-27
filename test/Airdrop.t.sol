//SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {Test,console} from "forge-std/Test.sol";
import {Airdrop} from "../src/Airdrop.sol";
import {RoflToken} from "../src/RoflToken.sol";
import {ZkSyncChainChecker} from "lib/foundry-devops/src/ZkSyncChainChecker.sol";
import {DeployAirdrop} from "../script/DeployAirdrop.s.sol";
import {IERC20} from "@openzeppelin-contracts/token/ERC20/IERC20.sol";


/// @title AirdropTest
/// @notice Integration-style unit tests for `Airdrop` claim flow.
/// @dev
/// This suite validates:
/// - successful claim with valid signature + Merkle proof;
/// - revert paths for invalid signature, invalid proof, and double claim;
/// - token address wiring via `getAirdropToken`.
contract AirdropTest is Test, ZkSyncChainChecker {
    Airdrop public airdrop;
    RoflToken public roflToken;
    IERC20 public tokenForAirdrop;

    // Expected root for the predefined whitelist/proofs used in this test setup.
    bytes32 public merkleRoot;
    uint256 public constant AMOUNT_TO_CLAIM = 25 * 1e18;
    uint256 public constant AMOUNT_TO_SEND = AMOUNT_TO_CLAIM * 4;

    // Precomputed Merkle proof for `(user, AMOUNT_TO_CLAIM)` entry.
    bytes32 firstProof=0x0fd7c981d39bece61f7499702bf59b3114a90e66b51ba2c53abdf7b62986c00a;
    bytes32 secondProof=0xe5ebd1e1b5a5478a944ecab36a9a954ac3b6b8216875f6524caa7a1d87096576;
    bytes32[] public merkleProof =  [
            firstProof,
            secondProof
        ];
    address user;
    uint256 userPrivateKey;
    address gasPayer;

    /// @notice Deploys/funds contracts and initializes actors.
    /// @dev
    /// On non-zkSync chains we reuse the deploy script to match production-like wiring.
    /// On zkSync-like setup we deploy manually for compatibility with test runtime.
    /// `user` signs the EIP-712 claim, while `gasPayer` submits the transaction to prove
    /// that claims can be relayed by a third party.
    function setUp() public {
        if(!isZkSyncChain()) {
            DeployAirdrop deployer = new DeployAirdrop();
            (airdrop, roflToken) = deployer.deployAirdrop();
        }else{
            roflToken = new RoflToken();
            airdrop = new Airdrop(merkleRoot, roflToken);
            roflToken.mint(roflToken.owner(), AMOUNT_TO_SEND);
            roflToken.transfer(address(airdrop), AMOUNT_TO_SEND);
        }
        (user, userPrivateKey) = makeAddrAndKey("user");
        gasPayer = makeAddr("gasPayer");
    }

    /// @notice Happy path: valid proof + valid signature transfers tokens to claimant.
    /// @dev
    /// Even though `gasPayer` calls `claim`, the signed payload binds claim to `user`.
    /// This verifies meta-tx style behavior where signer and tx sender are different.
    function testUserCanClaim() public {
        merkleRoot=airdrop.getMerkleRoot();

        uint256 startingBalance = roflToken.balanceOf(user);
        (uint8 v, bytes32 r, bytes32 s) = _signClaim(user, userPrivateKey, AMOUNT_TO_CLAIM);


        vm.prank(gasPayer);
        airdrop.claim(user, AMOUNT_TO_CLAIM, merkleProof, v, r, s);

        uint256 endingBalance = roflToken.balanceOf(user);
        console.log("startingBalance:", startingBalance);
        console.log("endingBalance:", endingBalance);
        console.log("amountToClaim:", AMOUNT_TO_CLAIM);
        assertEq(endingBalance, startingBalance + AMOUNT_TO_CLAIM);
    }
    
    /// @notice Sanity-check that airdrop points to the expected ERC20 token instance.
    function testGetIERC20TokenFromAirdrop() public {
        tokenForAirdrop=airdrop.getAirdropToken();
        assertEq(address(tokenForAirdrop), address(roflToken));
    }

    /// @notice Reverts when signature is valid cryptographically but bound to wrong amount.
    /// @dev
    /// We sign `(user, AMOUNT_TO_CLAIM + 1)` and submit `(user, AMOUNT_TO_CLAIM)`.
    /// Digest mismatch must fail with `Airdrop_InvalidSignature`.
    function testClaimRevertsWithInvalidSignature() public {
        (uint8 v, bytes32 r, bytes32 s) = _signClaim(user, userPrivateKey, AMOUNT_TO_CLAIM + 1);

        vm.expectRevert(Airdrop.Airdrop_InvalidSignature.selector);
        vm.prank(gasPayer);
        airdrop.claim(user, AMOUNT_TO_CLAIM, merkleProof, v, r, s);
    }

    /// @notice Reverts when Merkle proof does not prove membership in whitelist tree.
    /// @dev Empty proof is used as intentionally invalid payload.
    function testClaimRevertsWithInvalidProof() public {
        (uint8 v, bytes32 r, bytes32 s) = _signClaim(user, userPrivateKey, AMOUNT_TO_CLAIM);
        bytes32[] memory invalidProof = new bytes32[](0);

        vm.expectRevert(Airdrop.Airdrop_InvalidProof.selector);
        vm.prank(gasPayer);
        airdrop.claim(user, AMOUNT_TO_CLAIM, invalidProof, v, r, s);
    }

    /// @notice Reverts on second claim attempt for the same account.
    /// @dev First claim sets `s_hasClaimed[user] = true`, second call must fail.
    function testClaimRevertsIfAlreadyClaimed() public {
        (uint8 v, bytes32 r, bytes32 s) = _signClaim(user, userPrivateKey, AMOUNT_TO_CLAIM);

        vm.prank(gasPayer);
        airdrop.claim(user, AMOUNT_TO_CLAIM, merkleProof, v, r, s);

        vm.expectRevert(Airdrop.Airdrop_AlreadyClaimed.selector);
        vm.prank(gasPayer);
        airdrop.claim(user, AMOUNT_TO_CLAIM, merkleProof, v, r, s);
    }

    /// @notice Helper that signs an EIP-712 claim payload for a specific account and amount.
    /// @param account Address embedded in typed data.
    /// @param privateKey Private key used to sign digest.
    /// @param amount Claim amount embedded in typed data.
    /// @return v ECDSA recovery id.
    /// @return r ECDSA signature component.
    /// @return s ECDSA signature component.
    function _signClaim(address account, uint256 privateKey, uint256 amount)
        internal
        view
        returns (uint8 v, bytes32 r, bytes32 s)
    {
        bytes32 digest = airdrop.getMessageHash(account, amount);
        return vm.sign(privateKey, digest);
    }

    
}
