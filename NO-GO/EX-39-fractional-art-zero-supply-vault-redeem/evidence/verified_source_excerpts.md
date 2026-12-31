# EX-39 verified source / bytecode evidence

## Live bytecode hashes (identical at dossier pin 26679203 and live pin 26682390)
See `code_hash_pin_comparison.json` and `live_state_eth.json` (`code` section).

- Vault `0xC20DeE172C6f08EA552558f7D6DEbc1732b858Be`: 10,652 bytes; keccak256 `0x140eb8f80c7c2c2c233d5a54cc990d7e0a2bee1e530aaaea2a48799bb48b2664`.
- VaultFactory `0x04BB19E64d2C2D92dC84efF75bD0AB757625A5f2`: 14,875 bytes; keccak256 `0xf620bc29059438f9dc2070067c9c38bc5b96ad8f8054ad3e9a40a84a7acdacea`.
- FERC1155 `0xb2469a7dD9E154c97B99b33E88196F7024F2979e`: 11,662 bytes; keccak256 `0x5195d4c2f14a61fc4ac7dac8a3c06abba6006f6d2d541614ef88e6918ac2ea86`.
- Basket `0x3A6BDFded31a3988cD89Dd46C48333Aae2B188b0`: 12,915 bytes; keccak256 `0x611886cc2a887cf93f794f3012edfbc885fbd0ef88621aec1fc3f46bbfbb4a38`.
- OpenSea Storefront `0x495f947276749Ce646f68AC8c248420045cb7b5e`: 17,141 bytes; keccak256 `0xc12268b564690e00720ff1749ccdc2f4f285541dde54445fc5d5ca1f36f24918`.

## Verified source provenance (Etherscan V2 getSourceCode, chainId 1)
- `VaultFactory` `0x04BB...`: ContractName `VaultFactory`, compiler `v0.8.10+commit.fc410830`, standard-JSON source SHA-256 `b46d133672406db509ecc3d657e2119dd81e8fdeb227dd7d00f04d89fa0b50ee` (contains `contract Vault` in the same verified source file).
- `FERC1155` `0xb246...`: ContractName `FERC1155`, compiler `v0.8.7+commit.e28d00a7`, source length 39,935 chars; SHA-256 `467b08792d70ef8afa4b495b24583e1b5b30e195dea2aaa7b516a4ae4062a61d`.
- `Basket` `0x3A6B...`: ContractName `Basket`, compiler `v0.8.7+commit.e28d00a7`, source length 47,280 chars; SHA-256 `50c057945f49830f90f67359c1ef6d1138a2679067baea5e9bb2c868d9269b64`.
- `Vault` deployed at `0xC20DeE...` has no direct Etherscan source entry (sourceLen 0), but its runtime behaves exactly as `contract Vault` in the verified VaultFactory standard-JSON source; fork tests at pin exercise the deployed code directly.

## Exact vulnerable code (from verified VaultFactory standard-JSON `contract Vault`)

```solidity
function redeem() external {
  require(auctionState == State.inactive, "redeem:no redeeming");

  IFERC1155(fractions).burn(
    msg.sender,
    fractionsID,
    IFERC1155(fractions).totalSupply(fractionsID)
  );
  IERC721(underlying).transferFrom(address(this), msg.sender, underlyingID);

  auctionState = State.redeemed;
  winning = msg.sender;
  emit Redeem(msg.sender);
}
```

No `totalSupply != 0` check and no attacker fraction-balance check; `burn` amount is `totalSupply(28)=0`.

```solidity
// FERC1155
function burn(address account, uint256 id, uint256 value) public virtual {
  require(
    account == _msgSender() || isApprovedForAll(account, _msgSender()),
    "ERC1155: caller is not owner nor approved"
  );
  _burn(account, id, value);
  _totalSupply[id] -= value;
}
```

- During `Vault.redeem()`, `_msgSender()` in FERC1155 is the Vault; attacker calls `FERC1155.setApprovalForAll(Vault,true)` once, so `isApprovedForAll(attacker, Vault)` is true.
- OpenZeppelin ERC1155 `_burn(attacker, 28, 0)` succeeds (0 balance >= 0), emits a zero-value transfer, calls Vault `onTransfer(attacker,0,0)` which subtracts 0, and `_totalSupply[28] -= 0` stays 0.

```solidity
// Basket
function withdrawERC1155(address _token, uint256 _tokenId, uint256 _amount) external {
  require(_isApprovedOrOwner(msg.sender, 0), "withdraw:not allowed");
  IERC1155(_token).safeTransferFrom(address(this), msg.sender, _tokenId, _amount, "0");
}
```

After `redeem()` makes attacker owner of Basket token 0, all five ERC1155 balances held by Basket are withdrawable by the attacker. Constructor/helper `/broadcast/src/FractionalRedeemer.sol` reproduces this exact path.
