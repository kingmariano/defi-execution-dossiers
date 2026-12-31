# Mint Club V1 — permissionless sweep of stranded Zap token balances

**Slug:** `mint-club-v1` · **Chain:** BSC (56) · **Primary track:** `prediction-launchpad` (Launchpad) · **Pinned block:** 142,028,095 · **Verdict:** `EXTRACTABLE` / `HIGH` (deployed code, deterministic, unprivileged).

## Protocol and deployments

Mint Club V1 is a BSC bonding-curve launchpad. The production V1 family at the pinned block is:

| Role | Address | Runtime bytes | Runtime keccak-256 |
|---|---|---:|---|
| MintClubBond (core + EIP-1167 clone factory) | `0x8BBac0C7583Cc146244a18863E708bFFbbF19975` | 6,620 | `0x946bc06cd45f7cfeb985602544793893d6f107e156b9e085c6c4c8c3a8e79efb` |
| MintClubToken implementation (initialized) | `0xbA7Be0cb77CB89274196D29F098b2e37168154d4` | 4,490 | `0x745efbd3a919883ba33586650885410aea85c54ed700d59b56c2950639c01629` |
| MINT reserve / base token (standalone) | `0x1f3Af095CDa17d63cad238358837321e95FC5915` | 4,477 | `0x212bfffacd51bfc5bc8e67a8cdfca3262f756e41b177cf05270dd1fbed90f1a6` |
| MintClubZapV2 | `0x5d1f0031eC952761294D6326A41f123AE7785546` | 6,203 | `0xd7e4d5d562a94b6ae8ca9c1e255fe194ca3c3097fb7177a02cb942c3605f5708` |
| MintClubZapV3 | `0x9111A272e9dE242Cf9aa7932a42dB3664Ca3eC9D` | 9,093 | `0xd4f3740fa3fa6950b6f549bbfc80038bb235c336101b6e76f72b262f2cdc6221` |
| MintClubZapV4 | `0xa27f40B02dD20eBA689791aE0F7E59a18963F521` | 11,064 | `0xf679167405c0935dad0117b4255cd033f044be69623cf97661c7fc69e2190f59` |
| MintClubZapV5 | `0x35A358F72024ac7ca040CAAE314296E5377E6157` | 11,769 | `0x4ca8d991732242cc252ada7369a5ded7e5c64b76d3769ed4c2f17975908294d0` |
| MintClubZapV6 | `0x070F062C43aa593AA826FBA1A986Ab55Ca426523` | 11,826 | `0x66474771b042a552423683645de6c3b95c3837eef925f39792b61523faf21e7d` |
| Forwarder | `0x763d88D297a00F1DF229AddD60De4277d86aD786` | 3,700 | `0x7413e5a7a85c64ae512cd083947ccb6db1c40c94e072cc3340e5ec9c241869cb` |

Deployer: EOA `0x3035DEE64c8dBe813a464a0263CE0C365C454d54` (MintClubBond creation tx `0x0e89d202992a06c2aae7b991ade1a8dcbf79681ed04648f1b571b1396c866a8c`, block 8,944,612). The Bond factory has `tokenCount = 4801`; each child is a 45-byte EIP-1167 clone of the token implementation.

## Bug

`MintClubZapV2`, `MintClubZapV3`, `MintClubZapV4`, `MintClubZapV5` and `MintClubZapV6` share the same router code in `_buyMintClubTokenAndSend`:

```solidity
BOND.buy(tokenAddress, mintAmount, minAmountOut, beneficiary);
IERC20 token = IERC20(tokenAddress);
require(token.transfer(_msgSender(), token.balanceOf(address(this))), 'BALANCE_TRANSFER_FAILED');
```

After buying `tokenAddress` with the caller's MINT, the Zap transfers **its entire balance** of `tokenAddress` to the caller (`_msgSender()`) instead of transferring only the amount bought in this call. Any pre-existing Mint Club token balance in the Zap is therefore claimable by any caller. The same pattern in `_receiveAndSwapToMint` returns `mintToken.balanceOf(address(this))` (the entire MINT balance) to the Zap caller via `zapOut`.

At the pinned BSC block the Zaps hold zero MINT/BNB, but two Zaps hold stranded Mint Club tokens:

- `MintClubZapV2` holds **550.000000000000000000 BUIDLER** (`BUIDLer Community`, `0x5b46362b26B97c7acC40e5FFF67B502B4f247653`), 96.46% of BUIDLER's 570.0859 total supply, backed by 162,498.990389191734439889 MINT of curve reserve.
- `MintClubZapV5` holds **250.000000000000000000 ECW** (`ELONCAW`, `0xD5612b54A7Ce0e463fc394692c55858b1fDE6F18`), backed by 3,886,427.196220663862923503 MINT of curve reserve.

The Zaps hold no other balances of the 4,801 Mint Club tokens or WBNB/MINT. The same sweep code is present in ZapV3/V4/V6, but those contracts currently hold zero.

## Exploit path (permissionless, no admin)

1. Attacker acquires a negligible amount of MINT (1,000 wei per Zap) and approves the Zap.
2. Call `MintClubZapV2.zapIn(MINT, BUIDLER, 1000, 0, address(0))` (the five-argument `zapIn(address,address,uint256,uint256,address)` present in verified ZapV2 source). The Zap pulls 1,000 wei MINT, calls `Bond.buy(BUIDLER, 1000, ...)`, mints 1 wei BUIDLER to itself, then transfers its **entire** BUIDLER balance (`550e18 + 1 wei`) to the attacker.
3. Attacker approves the Bond and calls `Bond.sell(BUIDLER, 550e18 + 1 wei, 0, address(0))`: burns the tokens and receives net MINT refund.
4. Repeat against `MintClubZapV5` with `zapIn(MINT, ECW, 1000, 0, address(0))`, then `Bond.sell(ECW, 250e18, ...)`.

The 1,000 wei amount is the minimum tested that makes `floorSqrt(2e18 * (reserve + net)) >= totalSupply` and avoids Bond's arithmetic underflow; it costs ~0.000000000000001 MINT.

## Before / after state (pinned block 142028095, measured in Foundry fork)

| State | Before | After exploit |
|---|---:|---:|
| ZapV2 BUIDLER balance | 550,000,000,000,000,000,000 wei | ~0 (1 wei dust after buy/sell series) |
| ZapV5 ECW balance | 250,000,000,000,000,000,000 wei | 0 |
| Attacker MINT balance | 2,000 wei (funded for both buys) | 817,278,688,043,784,494,469,034 wei |
| Attacker MINT profit | 0 | **817,278,688,043,784,494,467,034 wei** = 817,278.688043784494467034 MINT |

Bond reserve balances remain consistent after the sells (the tokens' curve reserves are paid out to the attacker because the attacker now owns the tokens; the tokens are real Bond tokens, not fake).

## Economics

At pinned block 142,028,095, on-chain BSC PancakeSwap V2 reserves give:

- MINT/WBNB pair `0x3EBa179df12AFaD67A0315630176393193d65DcF`: MINT reserve 2,781,706,972.371379191762296565, WBNB reserve 0.480799040985128797.
- WBNB/USDT pair `0x16b9a82891338f9bA80E2D6970FddA79D1eb0dAE`: USDT reserve 6,155,542.370334202217660960, WBNB reserve 13,420.249732966084319993.
- Implied MINT price ~7.928e-8 USD; BNB ~458.68 USD.

Value of the 817,278.688043784494467034 MINT profit = **$0.064793**.

Gas bound measured in the fork PoC: 771,703 gas for the four calls plus 4 standalone transaction base costs (4 × 21,000) = 855,703 gas. At BSC gas price 0.05 gwei (50,000,000 wei) this costs 0.00004278515 BNB = **$0.019625**. Even at 0.1 gwei the gas cost is $0.03925, still below $0.06479. Net positive ≈ **+$0.04517** at 0.05 gwei (≈ +$0.0255 at 0.1 gwei). A helper contract/multicall can lower gas further; the extraction is real but tiny.

## PoC and reproduction

- Harness: `research/campaigns/remaining-defi-categories/waves/wave_49/work/mint-club-v1/fuzz/test/MintClubV1.t.sol`
- `forge test --fork-url https://bsc-mainnet.public.blastapi.io --fork-block-number 142028095 -vv`
- CI (GitHub Actions, isolated `mint-club-v1` workdir): run **52385449985**, conclusion success; all 4 tests passed (including 1,000-run `testFuzz_bondRoundTripNoProfit`).
- Artifact: `research/campaigns/remaining-defi-categories/waves/wave_49/work/mint-club-v1/ci-artifacts/run-52385449985/`.
- Key fork asserts: `test_pinnedState_at142028095` checks all pinned balances/reserves; `test_exploit_sweepStrandedZapBalances` prints `BUIDLER swept (wei): 550000000000000000001`, `ECW swept (wei): 250000000000000000000`, `profit MINT wei: 817278688043784494467034`, `profit USD 1e18: 64793003941455115`, `gas cost USD 1e18: 19624508402340769`; `test_knownPositive_mockSweepVsFixed` proves the harness detects the vulnerable full-balance transfer and distinguishes a fixed delta-only transfer.

## Risks / caveats

- The finding is deterministic and unprivileged, but the total realizable value is very small (~$0.065 gross; ~$0.045 net at the pinned gas price). It depends on the two exact stranded token balances remaining at block 142,028,095; a prior sweep would remove them.
- The token sale is executed on the same Bond; the attacker captures the entire reserve refund of the sold tokens. There is no admin gate, no lockup, and no dependence on external keepers.
- ZapV3/V4/V6 have the identical code path but held zero tokens at the pinned block; any accidental future transfer to them becomes immediately sweepable the same way.

## Falsifier

At BSC block 142,028,095, the finding is overturned if (a) `MintClubZapV2` does not hold `550e18` BUIDLER or `MintClubZapV5` does not hold `250e18` ECW, (b) `zapIn(MINT, token, 1000, 0, ...)` does not transfer the pre-existing balance to the caller or reverts, or (c) on-chain MINT/WBNB/BNB prices and gas costs make the net MINT sale proceeds ≤ gas. The first two are directly contradicted by the pinned state and fork PoC; the third is contradicted by the on-chain reserve and gas calculation above.
