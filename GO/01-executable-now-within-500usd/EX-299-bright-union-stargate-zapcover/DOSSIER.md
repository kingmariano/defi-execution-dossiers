# Bright Union — EXTRACTABLE: public `zapCover` + stale cross-chain `buyParams` lets anyone spend arrival-contract USDC through an attacker-controlled Uniswap V2 route

- **Campaign / wave / agent:** remaining-defi-categories, wave 40, agent 11
- **Slug:** `bright-union` (Bright Union, Insurance track, queue rank 1969, category Insurance)
- **Chain:** Ethereum mainnet (1); live fork proof at block **26727707**
- **Status:** positive, unprivileged; live contract **0xA051854e145aDB9260CEC885333d9916135C6bA6** holds **14.137981 USDC** at the pinned fork block (drained to 0 by the fork PoC).
- **No EX number assigned** (parent assigns campaign EX IDs).

## Summary

Bright Union deployed a **2025 `StargateBusArrivalNexusMutual`** on Ethereum at `0xA051854e145aDB9260CEC885333d9916135C6bA6` (created by Bright deployer `0xc6ac25a9edefb3368710c0aef5fc387691ca0e3a` in block 21871868, tx `0x2cae3295b689fe89405a4dfbd24a4c7dca72e13bb6d7dd3b967f697416281b99`). The contract holds cross-chain cover-purchase residuals in **USDC** and keeps **stale `buyParams[_guid]`** records for cross-chain messages that never completed.

`zapCover(bytes32 _guid, bytes _swapData, INexusDistributor.PoolAllocationRequest[] _poolAllocationRequests)` is **external with no access control**. It accepts arbitrary `_swapData`, decodes `(_asset, _priceWithFee)` from that caller-supplied blob, approves the hard-coded Bright `NexusDistributor` `0x425b3A68f1FD5dE26b4B9F4Be8049E36406B187A` to pull `_priceWithFee` of `_asset` from the arrival contract, and calls `distributor.buyCover(buyParams[_guid], allocations, _swapData)`. `NexusDistributor` then pulls USDC from the arrival contract and performs a caller-specified Uniswap swap before buying the stored cover. An attacker can set the swap route to their own Uniswap V2 pairs, consume the arrival contract's entire USDC balance, recover the USDC through attacker-owned LP tokens, and leave the arrival contract at **0 USDC**.

## Value-bearing deployments and lineage

Full discovery is in `research/campaigns/remaining-defi-categories/addresses/bright-union.json` and `research/campaigns/remaining-defi-categories/waves/wave_40/work/bright-union/evidence/lineage.json`. Bright-family creations:

| Chain | Deployer / evidence | Count | Notable value contracts at pin |
|---|---|---:|---|
| Ethereum | c6ac txlist 157 creations (e5c 77 Bridge Mutual family excluded) | 157 | **0xa051 arrival: 14.137981 USDC**; 0x6640 BrightTokenVesting: 55,186,966.7184376 BRIGHT; 0xac44 old InsuracePositionController: 479.349438188653707264 INSUR + 1,989.931358 LP; 0x425b NexusDistributor: 0.021850393607305937 NXM; 0x781b BrightOFTAdapter: 5,772.79282 BRIGHT; 0xbeab BRIGHT self 2,293.95 |
| Base | c6ac Blockscout v2 pages: 21 creations | 21 | 13 `StargateBusArrivalNexusMutual` variants hold **0.020–0.120 USDC dust** each; `BrightTokenOFT` 0xa26a; Stargate dispatchers/bus departure |
| Gnosis | c6ac Blockscout page: 3 creations | 3 | Bright Union OFT token 0xb7e1; StargateCoverReceiver 0x29e3; StargateBusDeparture 0x422f |
| BSC | BscScan contract-creation filter: 35 creations (blocks 12748787..20086397) | 35 | BRIGHT proxy/vesting/protocol proxies; zero balances of BRIGHT/USDC/USDT/BUSD/DAI/WBNB/INSUR/NXM |
| Polygon | c6ac txlist: 24 creations | 24 | brightProtocol/insuraceDistributor proxies; zero token balances |
| Arbitrum | c6ac txlist: 7 creations | 7 | Stargate arrival variants hold 0.019999–1.199937 USDC dust (0xf57a, 0xb7e1, 0xc8c3, 0xcd9a) |
| Avalanche | deployer 0xe164a4197e57e7224d26594fb96f3478fef02d8e, Snowtrace txlist | 9 | brightProtocol 0x4fcc, insuraceDistributor 0x375d; zero balances |
| Abstract | c6ac via L2 ContractDeployer 0x8006, block 3358759 tx 0x7b9047e6… | 1 | StargateBusDeparture 0xb0d93; zero balances |

## Root cause (verified source)

Source from Etherscan V2 for 0xa051 (`StargateBusArrivalNexusMutual`, 12,076 bytes, selector `0x4cd351ad`):

```solidity
function zapCover(
    bytes32 _guid,
    bytes memory _swapData,
    INexusDistributor.PoolAllocationRequest[] memory poolAllocationRequests
) external {                                      // <-- no onlyOwner / endpoint / relayer gate
    (address _asset, uint256 _priceWithFee) = coverAmounts(_swapData);
    IERC20(_asset).approve(address(distributor), _priceWithFee);
    distributor.buyCover(buyParams[_guid], poolAllocationRequests, _swapData);
    delete buyParams[_guid];
    emit ZapCover(_guid);
}
```

`coverAmounts(bytes memory _swapData)` decodes the 8-field tuple `(address[] path, uint24[] poolFees, string exchangeVersion, uint256 priceInNXM, address asset, uint256 amountOut, uint256 maxInForSwap, uint256 priceWithFee)` and returns attacker-controlled `_asset` / `_priceWithFee`.

`NexusDistributor.buyCover` / `_buyWNXM`:

```solidity
(path, poolFees, exchangeVersion, priceInNXM, asset, amountOut, maxInForSwap, priceWithFee) =
    abi.decode(data, (...));
exchangeAddress = keccak256(bytes(exchangeVersion)) == keccak256(bytes("V2"))
    ? uniswapV2Adapter : uniswapV3Adapter;

IERC20(asset).transferFrom(_msgSender(), address(this), priceWithFee); // pulls arrival USDC
IERC20(asset).approve(address(exchangeAddress), maxInForSwap);
_swapTokenForWNXM(exchangeAddress, asset, path, amountOut, maxInForSwap, poolFees);
wnxmToken.unwrap(wnxmToken.balanceOf(address(this)));
nxmToken.approve(nexusTokenController, coverPriceNXM);
uint256 coverId = nexusCoverContract.buyCover(params, poolAllocationRequestsNew);
```

The stale record `buyParams[0x0e33c2c4…5c91f1]` is valid for a real product-97 cover for owner `0xc6ac…` (productId 97, coverAsset 6, amount 1e9, period 2592000, maxPremiumInAsset 32176109589041095, paymentAsset 255, commissionRatio 1000). **Eight** such records are stale: event logs contain **23 `ZipCoverReceive`** events vs only **15 `ZapCover`** events and zero `CancelCover`, leaving 8 unmatched GUIDs:

```
0x0e33c2c4162587229a8041c378cbc36fc5ec649326e4bc39757f0fc9735c91f1
0x08ecd63cffe306b3b2a7a1c6e1b03fa2c6ce50dd3f888b8f6f1c5faf43d62d00
0xcba736b4b131368830c7a8783a9fca6b45b4a41847211ea220d9618d07dc2fd7
0xb0165201281b4fc6e7235b779b3b448d6e49d46bde779151dd0da9b4aa5d8c56
0x230717d9d0d4c99cc09a28129701b7156e2c7c8ed9cc20e42f4379800d5a66cc
0x218f1c02b2940ebe3da80e663748b193998e665ef812d2c2aac71c3388843dd8
0x4ddfd95c709501b4165e0f3e3b2f715eed8e9556710ffe3d21d615d3ad319328
0xf4580dfa4b6f56ffa499192103c139c6fd87249cd5e9a48dd0976fef270e4618
```

At the pinned block `buyParams[0x0e33…]` returns owner `0xc6ac25a9edefb3368710c0aef5fc387691ca0e3a`, productId 97, amount 1e9, period 2592000, maxPremium 32176109589041095, paymentAsset 255.

## Exploit path (deployed-code fork proof)

1. Attacker supplies 14 USDC LP seed and 3 wei wNXM (external capital; 14 USDC recovered from LP). Deploy attacker token `ATK`; create Uniswap V2 pairs `USDC/ATK` and `ATK/wNXM`.
2. Seed `USDC/ATK` with 14,000,000 USDC units (6-dec) + 1e18 ATK; seed `ATK/wNXM` with 3 wei wNXM + 1e18 ATK.
3. Build attacker `swapData`: intermediary path `[ATK]` (V2 adapter prepends USDC and appends wNXM → effective path `[USDC, ATK, wNXM]`), poolFees `[]`, exchangeVersion `"V2"`, priceInNXM `1e18`, asset `USDC`, amountOut `1` wei wNXM, maxInForSwap `14,137,981`, priceWithFee `14,137,981`.
4. Call `0xa051.zapCover(GUID=0x0e33…, swapData, [(poolId=22, skip=false, coverAmountInAsset=1000370939)])` from any unprivileged EOA.
5. `zapCover` approves `NexusDistributor` for 14,137,981 USDC from arrival. `_buyWNXM` transfers all 14,137,981 USDC from arrival to distributor, calls V2 adapter `exactOutput`, which spends the USDC through the calibration path into the attacker's `USDC/ATK` LP. The router output is exactly 1 wei wNXM; distributor unwraps 1 wei NXM, approves token controller for `coverPriceNXM = 1e18`, buys the product-97 cover for stale owner c6ac, and deletes `buyParams[GUID]`.
6. Attacker burns both LP tokens, recovering seed + 14,137,981 USDC minus Uniswap fee/protocol fee/rounding.

### Resulting state at block 26727707

| Quantity | Before | After | Delta |
|---|---:|---:|---:|
| Arrival 0xa051 USDC balance | 14,137,981 (14.137981 USDC) | **0** | **-14,137,981** |
| Attacker USDC balance (after LP burn; initial capital 14,000,001) | 14,000,001 (14.000001 USDC) | **28,123,355 (28.123355 USDC)** | **+14,123,354 (+14.123354 USDC)** |
| Stale `buyParams` for GUID 0x0e33… | owner c6ac, product 97, valid | all-zero (deleted) | consumed |
| Remaining stale buyParams | 7 others | 7 others | arrival balance is 0, so no additional drain until refilled |

### Economics

- Protocol loss: **14.137981 USDC**.
- Attacker net gain: **14.123354 USDC** (difference ~0.014627 USDC Uniswap LP/protocol fee/rounding).
- Gas: test used 7,741,753 gas; at block 26727707 base fee 0.164 gwei / gas price ~0.169 gwei, gas cost ≈0.0013 ETH ≈ $2.0 at $1,547 ETH. Seed 14 USDC is recovered; 3 wei wNXM seed is negligible. **Net positive ≈$12.1 after gas** at pinned gas price.
- Capital requirement: ~14 USDC (recoverable) + ability to acquire 3 wei wNXM (or a small wNXM dust amount); deploy ATK + two Uniswap V2 pairs (the 7.74M test gas includes pair creation; can use flash-funded USDC if desired).
- After the call, the cover purchase uses stale owner c6ac's valid params and pays for a product-97 cover for that owner; the attacker profit is not the cover itself but the USDC routed through attacker-controlled LP pools.

## PoC and reproduction

Harness: `research/campaigns/remaining-defi-categories/waves/wave_40/work/bright-union/fuzz/test/BrightUnionPoC.t.sol` (Foundry 1.10.1; no forge-std dependency; uses live deployed bytecode and live USDC/WNXM/Uniswap V2/NexusDistributor/cover contracts at fork block).

```bash
cd research/campaigns/remaining-defi-categories/waves/wave_40/work/bright-union/fuzz
BRIGHT_RPC=https://ethereum-rpc.publicnode.com forge test --match-path test/BrightUnionPoC.t.sol -vv
```

Local result (`research/campaigns/remaining-defi-categories/waves/wave_40/work/bright-union/evidence/bright_poc_local.log`):

```
[PASS] testExploitZapCoverDrainsStaleBuyParams() (gas: 7741753)
Logs:
  attacker: 0x7FA9385bE102ac3EAc297483Dd6233D62b3e1496
  arrival_before: 14137981
  attacker_initial_capital: 14000001
  arrival_after: 0
  attacker_final_usdc: 28123355
  attacker_net_usdc_profit_6dec: 14123354
[PASS] testPinnedState() (gas: 66194)
  fork_block: 26727707
  pinned_arrival_usdc: 14137981
  bright_vesting_balance: 55186966718437600000000000
  old_pc_insurance_balance: 479349438188653707264
  nexus_dist_nxm: 21850393607305937
```

CI: `ci/ci_heavy.sh --wave 40 --slug bright-union --job poc1` run **52260915295** failed before any steps (no artifacts/logs; GitHub Actions billing/spending limit; same pre-job failure for smoke run 52257444513). Per hybrid policy the short (<60s) fork PoC was executed locally; state files/logs are under `research/campaigns/remaining-defi-categories/waves/wave_40/work/bright-union/ci-artifacts/` and `research/campaigns/remaining-defi-categories/waves/wave_40/work/bright-union/evidence/`.

## Other Bright Union residual assets tested (non-extractable)

- **0x664095 BrightTokenVesting** (proxy impl 0x30e5141a): holds **55,186,966.7184376 BRIGHT** (~$21k at BRIGHT/WETH DEX price); `amountInVestings=0`, `getTokensAvailable=55.19M`; `withdrawExcessiveTokens` onlyOwner (owner 0x26fb… EOA); `withdrawFromVesting/Bulk` public but transfers only to stored beneficiaries; `initialize` already initialized; no unprivileged path.
- **0xac44 old InsuracePositionController** (impl 0xec555f0e): holds **479.349438188653707264 INSUR** + **1,989.931358 LP** (positionSupply 1,434.550556 USDC) and 12,457.712864 INSUR pending rewards in `rewardsInEarnings`, `rewardsInVesting=0`; `withdrawRewards()` is public but permanently reverts because it requires `balanceOf(INSUR)==withdrawableNow` while existing balance is 479.349 INSUR and withdrawableNow=0; `unlockRewards()` public changes only vesting state; stake/unstake/callUnstake onlyIndex (0x84bd).
- **0x84bd BRI v1 + 0xbe15 uninitialized PriceFeed**: v1 `internalPool=0`, `externalPool=0`, DAI balance=0; attacker can initialize PriceFeed (owner 0) and set prices but v1 burn requires `internalPool>=investments`, deposit only records depositor (onlyOperator stakes/mints); no value path.
- **0xa4b0 BRI v2 + 0xf25f PriceFeed**: accounting `externalPool=5,130.072212300692172549 DAI`, `totalTVL=5,149.819537946988033785`, actual DAI balance **0** (insolvent phantom accounting); deposit charges 20% fee and burn pays from base balance (fails on zero), no profit loop; 3 controllers have netWorth 0/0/19.747 DAI (0x3393 holds 1 wei LP, 2670.373850 INSUR rewards payable via public `withdrawRewards` but output swaps/deposits to index, not attacker).
- **0x425b NexusDistributor**: holds 0.021850393607305937 NXM; `withdrawNXM` onlyOwner; `buyCover` pulls callers funds and sends leftovers to treasury.
- **BRIGHT token/OFT adapter** (0xbeab self 2,293.95 BRIGHT; 0x781b adapter 5,772.79 BRIGHT; Base/Gnosis OFT supplies; Base/Arbitrum arrival USDC dust ~0.36/~1.44 USDC): standard LayerZero endpoint gating; Base/Arbitrum variants either no public spend or fixed stored swapData; no attacker-controlled `swapData` entry point like Ethereum 0xa051.

## Risks and impact

- **Direct loss:** the arrival contract's full USDC balance is spendable by any unprivileged caller while a stale `buyParams` entry exists. At the pinned block this was **14.137981 USDC**; after the PoC it is 0, and 7 other stale GUIDs remain. Any later USDC/token refill can be drained the same way until `zapCover` is fixed or the stale records are cleared.
- **Token scope:** `coverAmounts` accepts attacker-chosen `asset` and `priceWithFee`, so any ERC-20 balance held by the arrival contract (not only USDC) can be routed through attacker-controlled pools if the attacker supplies a matching path/pair.
- **Cover side effect:** the stale valid product-97 cover is purchased for its existing owner `c6ac…`; the attacker does not need a legitimate policy. The stale `buyParams` is deleted after the call, so one exploit consumes one GUID.
- **Replication risk:** the same Stargate/Nexus arrival family exists across Base, Arbitrum, Gnosis, and Abstract. Base/Arbitrum variants checked currently hold only dust and either use fixed stored swap data or expose no arbitrary `swapData` entry point, but they should be re-audited after any implementation upgrade or refill.

## Fix

1. **Remove/guard the public `_swapData` entry point** in `zapCover`: require `msg.sender` to be the LayerZero endpoint/relayer or an allowlisted executor; do not let callers choose arbitrary swap paths/tokens.
2. Validate swap parameters against the stored message: bind `asset`, `priceWithFee`, `amountOut`, `maxInForSwap`, target token and recipient to the `lzCompose` payload; enforce recipient=`address(this)`/trusted distributor and `path` allowlist.
3. Expire/clean stale `buyParams` and cancel pending messages; sweep residual USDC (and any other ERC20) via owner-only recovery function or send directly to treasury; avoid leaving arbitrary residual custody in arrival contracts.
4. Add checks to `buyCover`/`_buyWNXM` that swap output goes only to intended token/amount and leftover user funds cannot be consumed via caller-supplied `exchangeVersion`/`path`.
5. Apply equivalent guards to all Stargate arrival/dispatcher implementations on Base/Gnosis/Arbitrum/Abstract even where current balances are dust.

## Falsifier

Any state at the pinned block (or later) where `0xa051.zapCover` reverts for an unprivileged caller with the stale `buyParams` GUID, or where its swap path cannot send the arrival contract's USDC to attacker-controlled LP, or where arrival USDC is 0 and all stale `buyParams` are deleted, would invalidate the finding. The fork proof at block 26727707 directly observed arrival USDC 14,137,981 → 0 and attacker net +14,123,354 (6-dec) with the **deployed** bytecode.
