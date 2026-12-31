# Rubic — permissionless sweep of stranded diamond token balances via public facets + zero-fee integrator

**Target:** `rubic` (Rubic, DEX Aggregator, aggregators track; queue/audit rank 1581, wave 32/agent 17)
**Verdict:** EXTRACTABLE (no EX number assigned; parent assigns from EX-01)
**Confidence:** HIGH
**Chains:** 10 value-bearing chains swept (`Hemi`, `Metis`, `Scroll`, `Manta`, `Taiko`, `Linea`, `Berachain`, `Flare`, `PulseChain`, `Polygon zkEVM`); 47 live chain deployments discovered and mapped (all 47 reachable via RPC/alternate RPC; includes zkSync Era and zklink, with zkEvm diamond verified through polygon-zkevm.drpc.org). 7 unreachable/test chains excluded with $0 TVL evidence.
**Pinned state:** each sweep chain pinned to an exact block (table below). CI rerun `52188118118` (`--job poc2`, GitHub Actions; initial run `52184191026` covered the first 9 chains) executed 11 tests against live forked state: 10 chain sweep tests + 1 fee-gate control, **11/11 PASS**.

## Summary of the bug

Rubic's EIP-2535 diamond (`RubicMultiProxy`) is a cross-chain/aggregator router. User token deposits are supposed to be pulled by the separate `ERC20Proxy` contract (`ERC20Proxy.startViaRubic()` → `transferFrom(msg.sender, diamond, amounts)` → `diamond.call(facetCallData)`). Inside the diamond facets, the user-pull was removed: `LibAsset._depositAndAccrueTokenFee` only checks that the diamond's **existing** `balanceOf(asset) >= amount`; the old `getERC20proxy().transferFrom(...)` call is literally commented out (`src/Libraries/LibAsset.sol:185`).

Therefore any unprivileged EOA can call the public `TransferWithBytesFacet.startBridgeTokensViaTransferWithBytes` (`0xe1731ba9`) or `TransferFacet.startBridgeTokensViaTransfer` (`0x8a2ef6e2`) directly on the diamond, skip `ERC20Proxy`, and instruct the facet to transfer the diamond's **pre-existing** token balance to the caller-chosen `receiver`/`destination`. On chains where only `GenericSwapFacet` is installed, `swapTokensGeneric` (`0xb3474174`) spends the diamond's pre-existing tokens through an allowlisted DEX router and sends the output to the attacker.

Two further properties make this free/near-free and permissionless:

1. **Public zero-fee integrator.** Integrator address `0x51c276f1392e87d4de6203bdd80c83f5f62724d4` is registered on the diamond with `isIntegrator = true` and `fixedFeeAmount = 0`, `tokenFee = 0`, `RubicFixedCryptoShare = 0`, `RubicTokenShare = 0`, ramping `0` (`feeIntegratorInfo` verified by `eth_call` on every value chain). Passing this public address as `bridgeData.integrator` makes `LibFees.accrueFixedNativeFee` and `accrueTokenFees` charge **0**; `msg.value = 0` passes. No admin role is needed — the integrator record already exists on-chain.
2. **No caller-deposit check.** `_depositAndAccrueTokenFee` compiles to a balance comparison against `address(this)` (the diamond) only. The facets are `nonReentrant` and validate only non-zero receiver, non-zero amount, destinationChainId != block.chainid, and no source swaps/destination calls — none of which prevents spending diamond-held funds.

The `TransferWithBytesFacet` path appends non-empty `extraData` (`0x00`) to the token `transfer` calldata, which standard ERC-20s ignore; `TransferFacet` uses the standard `LibAsset.transferERC20` (SafeERC20). Neither actually bridges anywhere — both simply transfer tokens from the diamond to the attacker-supplied destination.

## Affected addresses (representative)

| Chain | Diamond | Public facet(s) used | Diamond token/native balance at pin |
|---|---|---|---|
| Hemi (43111) | `0xDEDC96a5FA4C3C4A329816E167b620C38A3BB228` | `TransferWithBytesFacet 0xf0d40864fc8d0b2255871af3c355963593372e01` | USDC.e `0xad11a8BE…` 929,425 (6dp); USDT `0xbB0D083f…` 48,001 (6dp) |
| Metis (1088) | `0xAf14797CcF963B1e3d028a9d51853acE16aedBA1` | `TransferWithBytesFacet 0xf0d40864…` | WETH `0x4200…000A` 167,894,837,870,416 wei; m.USDT `0xbB06DCA3…` 28,445 (6dp) |
| Scroll (534352) | `0xAf14797CcF963B1e3d028a9d51853acE16aedBA1` | `TransferWithBytesFacet 0xf0d40864…` | sETHFI `0x86B5780b…` 128,280,653,835,318,870 wei; WBTC `0x3C1BCa5a…` 14 sats; USDT `0xf55BEC9c…` 98 (6dp) |
| Manta Pacific (169) | `0xAf14797CcF963B1e3d028a9d51853acE16aedBA1` | `TransferWithBytesFacet 0xf0d40864…` | USDC `0xb73603c5…` 212,067 (6dp) |
| Taiko (167000) | `0xAf14797CcF963B1e3d028a9d51853acE16aedBA1` | `TransferWithBytesFacet 0xf0d40864…` | USDC.e `0x19e26b06…` 65,362 (6dp); USDT `0x9c2dc737…` 110,280 (6dp) |
| Linea (59144) | `0xAf14797CcF963B1e3d028a9d51853acE16aedBA1` | `TransferWithBytesFacet 0xf0d40864…` | WBTC `0x3aab2285…` 73 sats (8dp) |
| Berachain (80094) | `0xAf14797CcF963B1e3d028a9d51853acE16aedBA1` | `TransferWithBytesFacet 0xf0d40864…` | WETH `0x2f6f07cd…` 25,167,276,323,150 wei |
| Flare (14) | `0xAf14797CcF963B1e3d028a9d51853acE16aedBA1` | `GenericSwapFacet 0xb656e752…` → allowlisted UniswapV2Router02 `0x4a1E5A90e9943467FAd1acea1E7F0e5e88472a1e` (`swapExactTokensForETH` token→WFLR) | WETH `0x1502FA4b…` 362,993,585,756,078 wei; USDC.e `0xFbDa5F67…` 139,051; USDT `0x0B38e83B…` 113,234 |
| PulseChain (369) | `0x6AA981bFF95eDfea36Bdae98C26B274FfcafE8d3` | `GenericSwapFacet 0x9149e311…` (`WPLS.deposit()` with 1100 PLS) + `TransferFacet 0x9f50F412…` | native 1,100 PLS; DAI `0x6b175474…` 524,309,664,862,199,824 wei |
| Polygon zkEVM (1101) | `0x6AA981bFF95eDfea36Bdae98C26B274FfcafE8d3` | `TransferWithBytesFacet 0x9556ec186526c028c3260737ea26a53eb51ce47b` | ATF `0x40DF0C3BBAAE5Ea3A509d8F2aa9E086776C98E6c` 2,573,063,530,977,260,451 wei; stMATIC `0x83b874c1e09D316059d929da402dcB1A98e92082` 1,252,400,652,370,781,237 wei |

All 47 live diamonds share owner `0x00009cc27c811a3E0FdD2Fd737afCc721B67eE8e`. Principal facet families: `TransferWithBytesFacet` runtime hash `0xc675d90e…` at `0xf0d40864` (new chain family), `0x9556ec18` (mainnet/BSC/Polygon/Optimism/zkSync family), `0x8e49e1a0` (Arbitrum), `0x0afb1c40` (zkSync); `TransferFacet` hash `0xcd80d24f…` at `0x9f50f412`, `0x8c47b315` (Base), `0xd1c9ca86` (zkSync); `GenericSwapFacet` hash `0x05fd7c9f…` at `0x3388e5a7`, `0x620ee6e2`, `0xb656e752`, `0x9149e311`, `0xb84e59b0`, `0x3d0fdee1`.

## Lineage / address discovery

Full details in `research/campaigns/remaining-defi-categories/addresses/rubic.json` and `work/rubic/evidence/lineage.json`:

- **Deployer / owner:** `0x00009cc27c811a3E0FdD2Fd737afCc721B67eE8e` — 524 Ethereum txs, 25 direct CREATEs, 22 calls to CREATE3Factory. Also the EIP-7702-delegated MetaMask account on Ethereum (`0xef0100` + official `Eip7702StatelessDelegator` implementation), not an unprivileged foothold. All 47 diamond `owner()` reads return this address.
- **Factory:** `0x93FEC2C00BfE902F733B57c5a6CeeD7CD1384AE1` (verified `CREATE3Factory`, solc 0.8.17). All 22 owner calls (selector `0xcdcb760a`) map 1:1 by block to the mainnet Rubic core deployments (diamond, DiamondCut/Loupe/Ownership/DexManager/Withdrawal/AccessManager/Fees/Symbiosis/Multichain/Stargate/XY/GenericSwap/GenericCrossChain/Executor/Receiver/TransferFacet/TransferWithBytesFacet/StargateV2Receiver etc.).
- **Secondary deployer:** `0x75821aa80d67c344a1976d77c2d13c6d18bce20d` deployed `ERC20Proxy 0x3335733c454805df6a77f825f266e136FB4a3333` at block 16895800.
- **Runtime-code clusters:** diamond 47 deployments in 4 hashes (43 × `0x7afba65d…`, 2 × `0x8090c35d…` Megaeth/Robinhood, 1 × `0x0c09f991…` zkSync, 1 × `0x6cc0b1ff…` zkLINK); facets 84 unique addresses in 46 runtime code hashes. No value-holding unlisted family found.
- **Chain coverage:** 47 readable chains. Excluded after all RPCs failed/no code and $0 TVL: `bahamut` (publicnode 404), `blast` (DNS), `horizen` (DNS), `kroma` (403), `monadTestnet` (no code), `gravity` (old test/dead chain, no code), `testbera` (no code). `zkEvm` diamond was verified through `https://polygon-zkevm.drpc.org` despite a timeout in the first snapshot; its diamond hash is in the main 43-chain cluster.

## Path / state change

1. Attacker EOA calls the diamond directly with `startBridgeTokensViaTransferWithBytes(bridgeData, transferData)` or `startBridgeTokensViaTransfer(bridgeData, destination)`. `bridgeData.sendingAssetId = token`, `minAmount = amount`, `integrator = 0x51c276f1392e87d4de6203bdd80c83f5f62724d4`, `receiver = attacker`, `refundee = attacker`, `destinationChainId = 1`, `hasSourceSwaps = false`, `hasDestinationCall = false`; `transferData.destination = attacker`; for WithBytes `extraData = 0x00`.
2. `LibAsset.depositAssetAndAccrueFees` → `accrueFixedNativeFee(integrator)`: zero-fee record → `_fixedNativeFee = 0`, no native transfer, no `msg.value` required.
3. `_depositAndAccrueTokenFee`: reads `IERC20(token).balanceOf(diamond)`; passes because the diamond holds stranded tokens ≥ `amount`; the `transferFrom` that would have pulled the caller's tokens is commented out (`LibAsset.sol:185`). `accrueTokenFees` sees zero token fee → `amountWithoutFees = amount`.
4. `_startBridge`: for WithBytes, `token.call(abi.encodeWithSelector(transfer, attacker, amount) ++ 0x00)`; for TransferFacet, `SafeERC20.safeTransfer(token, attacker, amount)`. On Flare, `GenericSwapFacet.swapTokensGeneric` calls the allowlisted router with `swapExactTokensForETH` and outputs native to attacker; on Pulse native, `swapTokensGeneric` calls `WPLS.deposit()` with `value = 1100 PLS` and outputs WPLS to attacker; Pulse DAI is swept via TransferFacet.
5. Diamond token balance → 0; attacker token/native balance increases by exactly the prior diamond balance (minus nothing).

### Before/after (pinned blocks)

| Chain | Block (hash) | Before (diamond) | After (diamond) | Attacker gain | Gas used × gas price | Gas USD | Net USD |
|---|---|---|---:|---:|---:|---:|---:|
| Hemi | 6045405 (`0xc7d786bb…`) | 0.929425 USDC.e + 0.048001 USDT | 0 | +$0.97710 | 310,490 × 1,001,320 wei | $0.000000 | **$0.97710** |
| Metis | 23694528 (`0x54190e66…`) | 0.000167894837870416 WETH + 0.028445 m.USDT | 0 | +$0.29780 | 235,504 × 28.919 gwei | $0.011508 | **$0.28629** |
| Scroll | 37292620 (`0x3100cf82…`) | 0.128280653835318870 sETHFI + 14 sats WBTC + 0.000098 USDT | 0 | +$0.06076 | 388,865 × 120,107 wei | $0.000074 | **$0.06068** |
| Manta | 10418761 (`0x42789d55…`) | 0.212067 USDC | 0 | +$0.21200 | 120,590 × 1,001,879 wei | $0.000191 | **$0.21181** |
| Taiko | 15883369 (`0x4377cdbc…`) | 0.065362 USDC.e + 0.110280 USDT | 0 | +$0.17556 | 274,085 × 0.01 gwei | $0.004344 | **$0.17122** |
| Linea | 33011765 (`0xa6a10cd3…`) | 73 sats WBTC | 0 | +$0.03608 | 155,376 × 78.56 gwei | $0.019345 | **$0.01674** |
| Berachain | 30698524 (`0x1cfe127e…`) | 25,167,276,323,150 wei WETH | 0 | +$0.04038 | 120,900 × 2 gwei | $0.000016 | **$0.04036** |
| Flare | 77824060 (`0x7cc11f9a…`) | WETH/USDC.e/USDT → 48.600413160306505598 WFLR quoted on-chain | 0 | +$0.19149 | 1,106,275 × 0.500000000150 gwei | $0.002179 | **$0.18931** |
| Polygon zkEVM | 33391890 (`0x070c57f8…`) | ATF `0x40DF0C3B…` 2.573063530977260451; stMATIC `0x83b874c1…` 1.252400652370781237 | 0 | +$0.20997 | 235,755 × 10,000,000 wei | $0.003736 | **$0.20623** |
| PulseChain | 28417480 (`0x9e990855…`) | 1,100 PLS + 0.524309664862199824 DAI | 0 | +$0.00527 | 239,522 × 881,788.77 gwei (0.000881789 PLS/gas) | $0.000868 | **$0.00440** |

**Headline:** gross **$2.2064**, gas **$0.0423**, **net ≈ $2.1641** (prices observed 2026-12-27; exact inputs in `work/rubic/evidence/economics.json`). No capital, no flash loan, no bridging, no signature, no approval, no privileged role; one transaction per token/path. Linea and Pulse are thin but still net-positive at pinned gas prices; excluding them gives net ≈ $2.1430 across the 8 stronger chains. Dust positions not counted: Ethereum mainnet AIT 37.38769164 (~$0.0199), KNINE 121,498.1297 (~$0.0145), WEPE 521.7449 (~$0.0019), HEX 5.47946239 (~$0.0023), total ~$0.0386 (gas-prohibitive: mainnet sweep >$1); Base 48 dust positions <$0.001 total; Polygon/Arbitrum 1-wei USDM each; Optimism 0; Linea FOXY 21.829978607355384716 ≈ $0.00049; Merlin MP 19.012372631919441467 ≈ $0.0011; Flare BUGO 0.357 ≈ $0.0000175; zkEvm cake/wpol 1 wei each; zkSync tokens <$0.000001; Fraxtal native 3.217e-6 FRAX ≈ $0.000005 (WFRXETH `deposit()` reverted from diamond in eth_call; not needed). Mainnet `ERC20Proxy 0x3335733c…` holds accidental tokens (≈$4 at earlier snapshot: SHIB 650k, BNB 0.0023, MEMEX 32k, USDT 0.2537) but its only functions are `startViaRubic` and owner-only `setDiamond`; no public sweep/withdraw path, so it is **not** counted.

## PoC / reproduction

- Harness: `research/campaigns/remaining-defi-categories/waves/wave_32/work/rubic/fuzz/test/RubicSweep.t.sol`
- Config: `work/rubic/fuzz/foundry.toml` (solc 0.8.27; no lib dependency — inline `Vm` interface).
- CI run: `run_id=52188118118` (`bash ci/ci_heavy.sh --wave 32 --slug rubic --job poc2 --timeout 30 --command 'mkdir -p ci-output && cd fuzz && ZKEVM_RPC=https://zkevm-rpc.com forge test -vv 2>&1 | tee ../ci-output/rubic_poc.log'`), **11 passed / 0 failed** in 127.52 s.
  - Log: `work/rubic/ci-artifacts/run-52184191026/audit-ci-w32-rubic-poc/ci-output/rubic_poc.log`
  - Tests: `testSweep_Hemi_USDCe_USDT`, `testSweep_Metis_WETH_mUSDT`, `testSweep_Scroll_sETHFI_WBTC_USDT`, `testSweep_Manta_USDC`, `testSweep_Taiko_USDCe_USDT`, `testSweep_Linea_WBTC`, `testSweep_Bera_WETH`, `testSweep_Flare_WETH_USDCe_USDT_viaSwap`, `testSweep_zkEvm_ATF_stMATIC`, `testSweep_Pulse_PLS_and_DAI`, `testControl_Metis_zeroFeeIntegratorRequired`.
- Every sweep test asserts: `IERC20(token).balanceOf(diamond)` equals the pinned amount before, becomes `0` after, and `attacker` balance delta equals the full amount. Flare asserts attacker native balance delta equals the router quote and token balance 0. Pulse asserts native 1100 PLS → WPLS 1100 in attacker and DAI 524309664862199824 → attacker.
- Control: same Metis calldata with `integrator=address(1)` reverts at the fixed fee check (`fixedNativeFee` at pin = 1.149425287 METIS) and leaves the diamond balance unchanged; with the public zero-fee integrator it drains.
- Local reproduction (requires RPC access; pins are constants in the test):
  `cd research/campaigns/remaining-defi-categories/waves/wave_32/work/rubic/fuzz && forge test -vv`
- Supporting evidence: `work/rubic/evidence/{rubic_pins.json,rubic_facets_snapshot.json,rubic_per_chain.json,rubic_codehash_clusters.json,rubic_mainnet_creations.json,lineage.json,economics.json}`, `addresses/rubic.json`.

## Risks / scope notes

- This is a sweep of **pre-existing stranded diamond balances**, not a drain of user wallet approvals or of Rubic's fee treasury. It requires the diamonds to hold residual tokens (they do at the pinned blocks; users/bridges occasionally leave dust or direct transfers arrive). No admin/governance/timelock path is used: the zero-fee integrator and public facets are existing on-chain state.
- A direct call to `ERC20Proxy.startViaRubic` is *not* needed; it would pull the caller's own tokens first. The bug is **bypassing ERC20Proxy** and calling facets directly, because the facet-side `transferFrom` is commented out. Any integrator/front end that calls the diamond directly for a real bridge also works only because they pre-fund the diamond — those funds become sweepable by anyone.
- Legacy facets (old GenericCrossChain with arbitrary approve/sweep patterns, generic swap) remain installed on mainnet/Pulse/zkSync; the same direct-call balance-check omission applies to any public facet that moves `sendingAssetId` without validating the caller's deposit. A full remediation should either re-enable the facet-side `transferFrom`/credit accounting (track per-caller deposits), restrict facets to `ERC20Proxy`-only calls, or sweep/zero residual balances and add a delta-based check (`balanceBefore`/`balanceAfter`) rather than absolute `balanceOf(diamond) >= amount`.
- The zero-fee integrator `0x51c2…` is intentionally public Rubic infrastructure (also used by integrators); it is not a user vulnerability by itself, but it removes the only friction from this sweep. No need to touch it to fix the drain.
- Read-only audit: no mainnet broadcasts, no private keys, no fund movement. Fork tests used public RPCs and CI; no local heavy/background jobs remain.
