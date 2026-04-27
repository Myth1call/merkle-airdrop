//SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {IERC20, SafeERC20} from "@openzeppelin-contracts/token/ERC20/utils/SafeERC20.sol";
import {MerkleProof} from "@openzeppelin-contracts/utils/cryptography/MerkleProof.sol";
import {EIP712} from "@openzeppelin-contracts/utils/cryptography/EIP712.sol";
import {ECDSA} from "@openzeppelin-contracts/utils/cryptography/ECDSA.sol";

/// @title Airdrop
/// @author merkle-airdrop
/// @notice ERC20 airdrop contract protected by Merkle proofs and EIP-712 signatures.
/// @dev
/// Claim flow:
/// 1) Check the account has not claimed before.
/// 2) Check the EIP-712 signature was produced by the claimant account.
/// 3) Check the `(account, amount)` pair is included in the Merkle tree.
/// 4) Mark as claimed and transfer tokens.
contract Airdrop is EIP712 {

    using SafeERC20 for IERC20;

    // =============================================================
    //                           ERRORS
    // =============================================================
    /// @notice Raised when provided Merkle proof does not match stored Merkle root.
    error Airdrop_InvalidProof();
    /// @notice Raised when account tries to claim more than once.
    error Airdrop_AlreadyClaimed();
    /// @notice Raised when provided signature does not recover to `account`.
    error Airdrop_InvalidSignature();

    // =============================================================
    //                           EVENTS
    // =============================================================
    /// @notice Emitted after successful claim and transfer.
    /// @param account Receiver of the airdropped tokens.
    /// @param amount Amount of tokens transferred.
    event Claim(address indexed account, uint256 amount);

    // =============================================================
    //                     STORAGE / IMMUTABLES
    // =============================================================
    /// @notice Optional owner variable (currently unused by claim flow).
    address public owner;
    /// @dev Unused placeholder array.
    address[] claimers;
    /// @notice Merkle root containing all valid `(account, amount)` leaves.
    bytes32 private immutable i_merkleRoot;
    /// @dev EIP-712 typehash for signed claim payload.
    bytes32 private constant MESSAGE_TYPEHASH = keccak256("AirdropClaim(address account,uint256 amount)");
    /// @notice ERC20 token distributed by this contract.
    IERC20 private immutable i_airdropToken;

    /// @notice Tracks whether account has already claimed.
    mapping(address claimer=> bool claimed) public s_hasClaimed;

    /// @notice Typed payload signed by claimant for EIP-712 verification.
    struct AirdropClaim{
        address account;
        uint256 amount;
    }

    // =============================================================
    //                         CONSTRUCTOR
    // =============================================================
    /// @param merkleRoot Root of Merkle tree for valid recipients.
    /// @param airdropToken ERC20 token that will be transferred on successful claims.
    constructor(bytes32 merkleRoot, IERC20 airdropToken)EIP712("Airdrop", "1") {
        i_merkleRoot = merkleRoot;
        i_airdropToken = airdropToken;
    }

    // =============================================================
    //                        CLAIM FUNCTION
    // =============================================================
    /// @notice Claims tokens for `account` if signature and Merkle proof are valid.
    /// @dev Callable by anyone (supports relayers). Signature binds the claim to `account`.
    /// @param account Address receiving the tokens.
    /// @param amount Amount approved for the account in Merkle tree.
    /// @param merkleProof Merkle proof for leaf `keccak256(abi.encode(account, amount))` style leaf.
    /// @param v ECDSA signature param.
    /// @param r ECDSA signature param.
    /// @param s ECDSA signature param.
    function claim(
        address account, 
        uint256 amount, 
        bytes32[] calldata merkleProof,
        uint8 v, 
        bytes32 r, 
        bytes32 s
        ) external {
        if(s_hasClaimed[account]) {
            revert Airdrop_AlreadyClaimed();
        }
        if(!_isValidSignature(account, getMessageHash(account,amount), v, r, s)){
            revert Airdrop_InvalidSignature();
        }
        bytes32 leaf = keccak256(bytes.concat(keccak256(abi.encode(account, amount))));
        if(!MerkleProof.verify(merkleProof, i_merkleRoot, leaf)) {
            revert Airdrop_InvalidProof();
        }
        s_hasClaimed[account] = true;
        emit Claim(account, amount);
        i_airdropToken.safeTransfer(account, amount);

    }

    // =============================================================
    //                          GETTERS
    // =============================================================
    /// @notice Builds EIP-712 digest expected to be signed by `account`.
    /// @param account Claimant address.
    /// @param amount Claim amount bound to signature.
    /// @return EIP-712 digest used in signature recovery.
    function getMessageHash(address account, uint256 amount) public view returns (bytes32) {
        return _hashTypedDataV4(
            keccak256(abi.encode(MESSAGE_TYPEHASH,AirdropClaim(account, amount)))
            );
    }

    /// @notice Returns configured Merkle root.
    function getMerkleRoot() public view returns (bytes32) {
        return i_merkleRoot;
    }

    /// @notice Returns ERC20 token used by airdrop.
    function getAirdropToken() public view returns (IERC20) {
        return i_airdropToken;
    }

    // =============================================================
    //                      INTERNAL HELPERS
    // =============================================================
    /// @dev Recovers signer from ECDSA signature and compares it to `account`.
    /// @param account Expected signer.
    /// @param digest EIP-712 digest.
    /// @param v ECDSA signature param.
    /// @param r ECDSA signature param.
    /// @param s ECDSA signature param.
    /// @return True when recovered signer equals `account`.
    function _isValidSignature(address account, bytes32 digest, uint8 v, bytes32 r, bytes32 s) internal view returns (bool) {
        (address actualSigner,,)= ECDSA.tryRecover(digest, v, r, s);
        return actualSigner == account;
    }

    
}