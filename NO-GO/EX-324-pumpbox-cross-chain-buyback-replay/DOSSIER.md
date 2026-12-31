# PumpBox — cross-chain `buyback()` signature replay (EXTRACTABLE)

- **Protocol:** PumpBox (DefiLlama `pumpbox`, category `Physical TCG`, queue rank 2111, primary track `nft-gaming`, wave 43 agent 7)
- **Chains:** Base (chainId 8453, pinned block **76315446**) and Robinhood Chain (chainId 4663, pinned block **148292661**)
- **Severity:** High (direct drain of buyback reserve by an unprivileged NFT holder; no admin/insider path)
- **Verdict:** `EXTRACTABLE` (confidence `MEDIUM` — the signature-replay mechanism is proven on deployed code with a real oracle signature; the remaining trigger is acquiring/holding a matching tokenId and a normal user buyback quote)

## Addresses

| Chain | Contract | Address | Role / evidence |
|---|---|---|---|
| Base | PumpBoxCheckout (ERC1967Proxy, UUPS) | `0x64FEeB41A17Dd29b9BAF6d45Ca2d359aE55d8C68` | Holds **4,856.845052 USDC** at block 76315446; `buybackFundBalance` = **2,734.675052 USDC**, pending escrow = 2,122.170000 USDC, `nextRequestId`=36288; `oracleSigner`=`0xEa81317c...`, `paymentReceiver`=`0x646308EF...`, fee=0, `paused`=false. Impl `0xdc52eef607ceee56c300047052784b6f5fcbaa52` (20,108 B, verified PumpBoxCheckout v0.8.28). |
| Base | PumpBoxNFT (ERC721Enumerable) | `0x7243922475050cb4Db84b0157d101D41eDd85E62` | Proxy -> impl `0xf922bbdd29767fc5f4c19e53e295b7eefde113ba`; 926 totalSupply at block 76315446; MINTER/BURNER_ROLE held by Base checkout. |
| Base | PumpBoxMarketplace | `0xf3E20afEBBA38397D193E306DBC36cD2Ba236322` | Proxy -> impl `0xbb1a10e7266a68322a32da5fc7e60f9982ab1419`; EIP-712 signed-order marketplace, feeBps=0. |
| Robinhood Chain | PumpBoxCheckout (ERC1967Proxy, UUPS) | `0x641c14BB5DeBE0a5e22546f48292c388e42459db` | Holds **3,584.530002 USDC** at block 148292661; `buybackFundBalance` = **3,088.140002 USDC**, pending escrow = 496.390000 USDC, `nextRequestId`=670; `oracleSigner`=`0xEa81317c...`, `paymentReceiver`=`0x646308EF...`, timeout=3600, maxQty=10, fee=0. Impl `0xe586c74bb2fc800ded48d875509e15c80582c62b` (20,108 B, verified PumpBoxCheckout v0.8.28; same ABI/logic as Base). |
| Robinhood Chain | PumpBoxNFT | `0x43fC8ac2D05a116dcAD5D57Be98F8E06b3d7f882` | Proxy -> impl `0x2bb6f70d0dfedbdf3e4356736fd59072b75d2e5c`; 969 totalSupply at block 148292661. |
| Robinhood Chain | PumpBoxMarketplace | `0x4F7aC36b226D69b3Ad37dA53D36e16FD63Fc846A` | Proxy -> impl `0xa852f056dd4d412bec1e207acc1d64c4bf4f819a`; feeBps=0; 16 OrderFulfilled events observed. |

**Shared authority/config:** both Checkout contracts have the **same `oracleSigner` and MANAGER_ROLE EOA `0xEa81317c5138E21771e40d7E9fdC3dAe1eAcca55`**; `paymentReceiver`/`feeReceiver` = `0x646308EF20fb48101662DdA0Fb2dc7C677Bc1b59` (EOA) on both chains. Base `DEFAULT_ADMIN_ROLE`: deployer EOA `0xEC964d098E593146c651227ea629f3E86A790Bd1` + Gnosis Safe v1.4.1 proxy `0xE7b4d1e111c559D65fD7398C14ffE788713C1580` (2-of-2 owners `0x58F8cbF3...`, `0x8C806417...`, no modules). Robinhood `DEFAULT_ADMIN_ROLE`: Safe `0xE7b4d1e1...` only (deployer `0x3Ea4730e...` renounced). No uninitialized proxy/implementation state exists.

## Bug

`PumpBoxCheckout.buyback()` verifies the oracle signature over a raw EIP-191 digest of the request struct **with no domain separator, chain ID, or verifying-contract address**:

```solidity
// PumpBoxCheckout.sol (verified on both 0xdc52eef6... Base and 0xe586c74b... RH)
function buyback(BuybackRequest calldata req, bytes calldata signature) external nonReentrant whenNotPaused {
    if (req.authorizedSeller != msg.sender) revert NotAuthorized();
    if (block.timestamp > req.expirationTimestamp) revert BuybackExpired();
    if (buybackUsedNonces[req.nonce]) revert BuybackNonceUsed();
    if (buybackFundBalance < req.buybackPrice) revert BuybackFundInsufficient();
    if (IERC721(address(nft)).ownerOf(req.tokenId) != msg.sender) revert BuybackNotTokenOwner();

    bytes32 msgHash = keccak256(abi.encode(req)).toEthSignedMessageHash();
    if (msgHash.recover(signature) != oracleSigner) revert InvalidSignature();

    buybackUsedNonces[req.nonce] = true;      // nonce-replay guard is per contract, not shared across chains
    buybackFundBalance -= req.buybackPrice;
    nft.burnToken(req.tokenId);
    usdc.safeTransfer(msg.sender, req.buybackPrice);
}
```

`BuybackRequest` is `(address authorizedSeller, uint256 tokenId, uint256 buybackPrice, uint256 expirationTimestamp, uint256 nonce)`. The same `oracleSigner` key signs for both the Base and Robinhood deployments, and both contract instances use the identical `keccak256(abi.encode(req)).toEthSignedMessageHash()` digest. Therefore one signature is valid for **both** chains. `buybackUsedNonces[nonce]` is stored only in the chain where it is submitted, so the same signed request can be executed once on Base and once on Robinhood Chain. Additionally, `tokenId` on Robinhood does not need to carry the same `seriesId`/`itemId`/rarity as the Base token with that ID: `buyback` checks only `ownerOf(tokenId)` on the chain-local NFT contract, so a quote produced for a high-value Base card/item can be applied to a cheap/common Robinhood item that happens to share the same sequential tokenId.

The same missing domain binding exists in `_verifyOpenBoxSignature` (`keccak256(abi.encode(requestId, user, boxId, initialEntropy, signed, clientTxHash, tiers, itemIds, channels, fallbacks, pityAfterPerDraw)).toEthSignedMessageHash()`); it is a latent cross-chain replay of the same class, currently constrained because Base `nextRequestId=36288` and Robinhood `nextRequestId=670` are far apart and pending requests are user-bound. The `buyback` path is directly exploitable now because `tokenId`/price/nonce are caller-presentable and the same oracle key is active on both chains.

## Trigger path

1. **Normal user quote (unprivileged):** the PumpBox frontend (`pumpbox.io/assets/index-t22cbMcr.js`) calls `POST /box/buyback/estimate` then `POST /box/buyback/sign` with `{chainKey, nftContract, tokenId}` (authenticated as any ordinary user; the returned `BuybackRequest.authorizedSeller` is the caller's wallet). The backend's `oracleSigner` EOA `0xEa81317c...` signs `(authorizedSeller, tokenId, buybackPrice, expirationTimestamp, nonce)` with the undomained EIP-191 digest.
2. **Acquire paired-chain tokenId:** attacker picks a tokenId `T` for which they can obtain a signed quote on one chain, and acquires the same tokenId `T` on the other chain (e.g. via the PumpBox NFT marketplace or boxes). At the pinned block **158 tokenIds exist simultaneously on Base and Robinhood Chain** (e.g. `77, 93, 103, 116, 118, 119, 121, 125, 130, 136, 137, 160, 161, 190, 191, 195, 203, 204, 205, 206, ...`). The token metadata/item does not need to match.
3. **Replay the signature on the other chain:** call
   `PumpBoxCheckout(0x641c14BB5DeBE0a5e22546f48292c388e42459db).buyback(req, signature)`
   from the `authorizedSeller` address before `expirationTimestamp`. Checks pass because:
   - `req.authorizedSeller == msg.sender`;
   - `buybackUsedNonces[req.nonce] == false` on the target chain;
   - `buybackFundBalance (3,088.140002 USDC) >= req.buybackPrice`;
   - `PumpBoxNFT(0x43fC8ac2...).ownerOf(req.tokenId) == msg.sender`;
   - `keccak256(abi.encode(req)).toEthSignedMessageHash().recover(signature) == oracleSigner (0xEa81317c...)` — the exact same digest computed on Base.
4. Contract consumes the nonce on the target chain, burns the target-chain NFT, and pays `req.buybackPrice` USDC from the target-chain `buybackFundBalance` to the attacker. The Base signature remains valid on Base too (if the attacker still owns the Base token) — both directions can be replayed by requesting quotes on both chains first.

### Historical signature proof (real on-chain artifact)

Base tx `0x80f7e18ba747fe11f08084bf28f1ffea380b13fce6622c6e3d608d78b795ec0` (event block 75,592,544) executed `buyback` with:

- `authorizedSeller = 0x3dAFc6c6214B6eC116842a9146C334D85464cD9E`
- `tokenId = 36286`, `buybackPrice = 1,580,000` micro-USDC, `expirationTimestamp = 1,798,913,683`, `nonce = 1,798,308,883,891,184,838`
- signature `0x47ff4bb13cd0abc555a4d0b322f186463c41bacce23e58edc3d36e88948941ca5b50f64f4397c9ba0662b96827f61693c5413ca294c0e63db818108a221b921e1b`

Recovering the signer over `keccak256(abi.encode(req)).toEthSignedMessageHash()` yields exactly `0xEa81317c5138E21771e40d7E9fdC3dAe1eAcca55`, which is the live `oracleSigner()` on **both** `0x64FEeB...` (Base) and `0x641c14BB...` (Robinhood). At RH block 148,292,661 (`timestamp` 1,798,45x,xxx < `1,798,913,683`), the signature is still unexpired.

## PoC

- Harness: `research/campaigns/remaining-defi-categories/waves/wave_43/work/pumpbox/poc/test/PumpBoxCrossChainReplay.t.sol`
- Config: `.../work/pumpbox/poc/foundry.toml`
- Log: `.../work/pumpbox/evidence/poc_replay.log`
- Command:
  ```
  cd research/campaigns/remaining-defi-categories/waves/wave_43/work/pumpbox/poc
  forge test --fork-url https://rpc.mainnet.chain.robinhood.com --fork-block-number 148292661 -vv
  ```
- Result: **2/2 tests PASS**:
  - `test_oracleSignatureIsValidAndSameSignerOnBothChains` — ecrecover of the real Base historical signature equals live RH `oracleSigner()` `0xEa81317c...` and expiry is still valid.
  - `test_replayHistoricalBaseBuybackSignatureOnRobinhoodDrainsRhBuybackFund` — with the real deployed RH PumpBoxCheckout `0x641c...`, real RH USDC `0x5fc5360D...`, and real `buybackFundBalance`, calling `buyback(req, signature)` pays **+1,580,000 micro-USDC** to the seller, decreases RH checkout USDC and `buybackFundBalance` by 1,580,000 micro-USDC, and sets `buybackUsedNonces(1798308883891184838)=true`.

**Model precondition (explicit):** tokenId `36286` from the historical signature does not currently exist on Robinhood (RH max tokenId ~1071). The PoC mocks only `PumpBoxNFT(RH).ownerOf(36286)` and `burnToken(36286)` to model the attacker holding the paired-chain tokenId; the PumpBoxCheckout bytecode, signature, `oracleSigner`, USDC balance and buybackFundBalance are the real deployed Robinhood state. In a live attack, the attacker obtains a fresh quote via `/box/buyback/sign` for a tokenId they own on Base **and** acquire the same existing tokenId on RH (158 overlapping tokenIds exist at the pinned blocks); no mock is needed.

## Before / after state (RH block 148292661)

| State | Before | After PoC replay |
|---|---|---|
| RH buyer/seller USDC balance (`0x3dAF...`) | 0 (for the historical seller) | **+1,580,000 micro-USDC** |
| RH Checkout USDC balance (`0x641c...`) | 3,584,530,002 micro-USDC | **3,582,950,002** |
| RH `buybackFundBalance` | 3,088,140,002 micro-USDC | **3,086,560,002** |
| RH `buybackUsedNonces(1798308883891184838)` | false | true |
| RH PBox NFT token 36286 | mocked owner=seller | burned |
| Base state | unchanged (signature is independent) | unchanged |

## Economics

- **Per replay profit:** `buybackPrice` received on the second chain minus the acquisition cost of the target-chain NFT with the matching tokenId (and any difference in item value). Buyback prices observed on RH history span **1.54–16.23 USDC** for common-to-rare items (e.g. tokenId 87 = 16.23 USDC, 100 = 15.48 USDC, 92 = 14.73 USDC; Base history shows similar 1.54–18.2 USDC values). Because the contract does not verify itemId/series, a Base quote for a rare card can be replayed against a cheap/common RH tokenId with the same number, making the second payment pure reserve leakage beyond the RH token's value.
- **Live funds at risk:** `buybackFundBalance` totals **2,734.675052 USDC on Base + 3,088.140002 USDC on Robinhood = 5,822.815054 USDC**. Each replayed signature consumes its nonce on the target chain; the same signed request can be replayed once on each chain. An attacker who owns (or acquires) multiple paired tokenIds can obtain multiple quotes and drain the reserve down to zero. Pending user escrow (2,122.17 Base + 496.39 RH = 2,618.56 USDC) is not payable through `buyback` (bounded by `buybackFundBalance`), so maximum direct loss is the 5,822.82 USDC buyback reserve.
- **Costs:** normal user gas on RH/Base (Base ~tens of cents at current fees; RH minimal), NFT acquisition cost for matching tokenIds, and normal account auth for the quote API. No flash loan, capital lockup, or privileged role is required.

## Remediation

1. Bind the buyback (and reveal) signature to chain and contract: use EIP-712 with `domainSeparator` (`name`, `version`, `chainId`, `verifyingContract`) or include `address(this)` and `block.chainid` in the signed payload, e.g.
   `bytes32 digest = keccak256(abi.encode(address(this), block.chainid, req)).toEthSignedMessageHash();`
2. Make the nonce unique across chains (e.g., include chain id in the nonce/request id, or sign a domain-separated request) so a signature issued for one deployment can never authorize value movement on another.
3. Include the token's `seriesId`/`itemId` (or oracle-signed price basis) in the request and verify it against the NFT at execution, so a quote for one chain's rare item cannot be applied to a different item with the same tokenId on another chain.
4. Apply the same domain separation to `_verifyOpenBoxSignature` before Robinhood/Base requestId spaces can overlap.

## Risks / non-findings

- **Requires an oracle-signed quote and matching tokenId ownership:** the attacker cannot forge the oracle key; they use the normal authenticated `/box/buyback/sign` flow for their own NFT. The PoC uses a historical real signature plus a modeled RH token ownership; a fresh quote for an existing overlapping tokenId avoids the model precondition but requires the live backend auth/quote call (not reproduced in the fork).
- **Robinhood/Base admin roles are not permissionless:** admins are a 2-of-2 Gnosis Safe (no modules) plus Base deployer EOA; oracle manager is an EOA. Legacy Base v1 family (`0x5561.../0xCF62.../0xdB2F...`, impls `0xB2cBD.../0x49f87.../0x17584...`) is unused: zero balances, totalSupply 0, nextRequestId 1, no roles/permissionless takeover found.
- **Other functions checked:** `requestOpenBox` supply/escrow and `refund` accounting are consistent; `openBoxesAndReveal` is protected by oracle ECDSA + nonReentrant (shares the missing domain separator noted above); `PumpBoxMarketplace.fulfillOrder` uses EIP-712 with chain/verifyingContract, checks filled/cancelled/counter/expiry/seller signature, CEI pre-transfer, and USDC/NFT conservation; `PumpBoxNFT` roles mint/burn gated to checkout and `_update` pause guard; UUPS implementations `_disableInitializers()` and proxies initialized once; `emergencyWithdraw*`/`withdrawBuybackFund` admin-only; fee receivers/feeBps (0) admin-only. No equal-or-higher direct unprivileged path found.
