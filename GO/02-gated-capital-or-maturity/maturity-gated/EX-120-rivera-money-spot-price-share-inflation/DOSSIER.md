# Rivera Money — spot-price LP valuation inflates ERC4626 share mint on Telos (share-price manipulation)

- **Campaign target:** `rivera-money` (queue rank 990, wave 20, agent 20, track `farm-leverage` / category `Liquidity Manager`)
- **Verdict:** **EXTRACTABLE** — confidence **HIGH** (fork-proven on deployed contracts at Telos block 506018821)
- **Dossier path:** `extractables/rivera-money-spot-price-share-inflation.md` (EX number assigned by parent; campaign-scoped)
- **Chains:** Telos exploit proof; same `RiveraAutoCompoundingVaultV2` + `RiveraConcNoStaking` family on CORE, Manta, Mantle, BSquared, Polygon, Arbitrum (plus Degen adapter leads excluded dead/TVL $0)
- **PoC / harness:** `research/campaigns/remaining-defi-categories/waves/wave_20/work/rivera-money/fuzz/` (`test/RiveraExploit.t.sol`, `test/RiveraFuzz.t.sol`; logs `evidence/exploit_run.log`, `evidence/fuzz_1000.log`)

## 1. Protocol, address set and authority

Rivera Money is a permissionless concentrated-liquidity vault protocol: `RiveraAutoCompoundingVaultV2Public` ERC4626 vaults delegate to `RiveraConcNoStaking` strategies that hold Uniswap/Algebra V3 LP positions. The DefiLlama `erc4626.js` registry lists 30 vaults on 7 readable chains (14 Mantle, 6 Manta, 4 Telos, 1 Arbitrum, 2 BSquared, 1 Polygon, 2 CORE; plus 5 Degen leads whose chain is unreachable and TVL $0). A full lineage sweep (factory `listAllVaults()` + deployer EOA `0x546734789339b93220df5e0365d7192e182a72a7` nonce scan) additionally found **6 vaults missing from the DefiLlama adapter**:

| Chain | Adapter vaults | Lineage-discovered missing vaults | Value (pinned) |
|---|---:|---|---|
| Mantle | 14 | `0x3BfF0bE3aA12db5a9275388D288bF97dE5026C7f`, `0xFdE93afE0bC9B3B40012Ca8d4b38f539E6Bc1810`, `0x8E99B66dE170b53b39D9B54f189a12D7c6AC0cd9`, `0xE3f8844fa8190Ad6C676A6A44Eb75697F36227cf` | 0x3BfF WETH 0.000613025809270819 (~$0.91, paused/tokenID 0); 0xFdE9 USDC 0.118772 (~$0.12, paused/tokenID 0); others zero |
| Polygon | 1 | `0xB2b593Ab057e99edbAA33258b5613227F64c80C6` | 0 supply/assets |
| BSquared | 2 | `0x018BeE125A17D456E6dacE22A66E8B9aF3c69449` | 0 supply/assets |
| others | unchanged | — | — |

Pinned readable state: Mantle block 104954278, Manta 10381493, Telos 506018821, Arbitrum 536011236, BSquared 42437579, Polygon 99555614, CORE 41574461. Degen endpoints all failed (`rpc.degen.tips` DNS ENOTFOUND; `degen.drpc.org` Not Found; `degen.rpc.thirdweb.com` Invalid chain; last TVL 0) -> excluded per dead-chain rule.

**Exploit target (Telos, pinned block 506018821, timestamp 1798038933):**

| Role | Address | Pinned state |
|---|---|---|
| Vault | `0x67e07BFfce318ADbA7b08618CBf4B8E271499197` | `totalSupply` 11,036,847,901,521,945,435,439; `totalAssets` 11,360,483,399,020,213,098,634 wei; `asset` = WTLOS; public vault (`_restrictAccess` empty) |
| Strategy | `0x6c6775C38974eB57d06E710020fFF78512BcBfB6` | owner `0x961e...`; manager `0x5467...`; `tokenID` 5637; ticks [1620, 2220]; paused=false |
| Algebra pool (stake) | `0xF9a8400FA03316aF5f49654D43676f8A29B164DC` | token0 STLOS; token1 WTLOS; tick 2389 (above range), price 89,282,277,937,742,903,947,908,515,712; WTLOS 35,932.406921903190797633; STLOS 4,532.578869262239253374 |
| NPM / router / factory | `0xf85bA8be4E5B82da25D68970b03F4FEBefD6Fa98` / `0xc96afc666A4195366a46E4ca8C4f10f3C39Ee363` / `0x0e9388e966fe7a59dc47cc1fb4d48ea5934faf5f` | Algebra NPM positions(tokenID 5637) = token0 STLOS, token1 WTLOS, ticks 1620/2220, liquidity 343,638,622,718,596,914,662,518 |
| Vault token / STLOS | `0xD102cE6A4dB07D247fcc28F366A623Df0938CA9E` / `0xB4B01216a5Bc8F1C8A33CD990A1239030E60C905` | STLOS is ERC4626 over WTLOS; `asset` WTLOS; totalAssets 17,739,863.176397 WTLOS; supply 13,723,971.750258 STLOS; redeem unwinds via `TelosEscrow` (`0x95F5713A1422Aa3FBD3DCB8D553945C128ee3855`, `lockDuration` 864,000 s = 10 days, `maxDeposits` 100) |

Authority: vault/strategy owner EOA `0x961e...`, strategy manager `0x5467...`; no proxy; `init(IStrategy)` initializer already used; public vault `maxDeposit` open when strategy not paused (the two lineage missing value vaults are paused, so deposits revert there). Owner-only setters (`setTotalTvlCap`, `setUserTvlCap`, `upgradeStrat`, `inCaseTokensGetStuck`, vault ownership), manager-only (`changeRange`, `pause`, `panic`, `inCaseTokensGetStuck` on strategy), and `proposeStrat`/`upgradeStrat` are privileged and not used by the exploit.

## 2. Bug (root cause)

`RiveraAutoCompoundingVaultV2.totalAssets()` returns `strategy.balanceOf()`; `RiveraConcNoStaking.balanceOf()` computes the vault's LP position value at the **instantaneous spot price** of the Algebra/Pancake pool:

```solidity
function balanceOf() public view returns (uint256) {
    uint128 totalLiquidityDelta = liquidityBalance();
    (uint256 amount0, uint256 amount1) = DexV3Calculations.liquidityToAmounts(...); // uses pool.globalState()/slot0()
    uint256 vaultReserve = IERC20(depositToken).balanceOf(vault);
    if (depositToken == lpToken0) return amount0 + convertAmount1ToAmount0(amount1, stake, fullMathLib) + vaultReserve;
    else return convertAmount0ToAmount1(amount0, stake, fullMathLib) + amount1 + vaultReserve;
}
```

`liquidityToAmounts` reads `pool.globalState()` (`sqrtPriceX96`, `tick`) with no TWAP/deviation guard. `ERC4626.previewDeposit/previewRedeem` derive shares/assets from this spot `totalAssets()` and `totalSupply()`. The public vault's `_deposit` has no reentrancy guard and no slippage/min-share protection; `deposit(assets, receiver)` mints `shares = assets * supply / totalAssets()` before calling `_earn()` -> `strategy.deposit()`. There is no oracle/TWAP check and no admin role needed to swap the pool. The strategy position's range [1620,2220] is entirely out-of-range (all WTLOS) at the pinned tick 2389; pushing the pool tick far below lower makes `liquidityToAmounts` value the same position entirely in STLOS at a depressed WTLOS price, slashing `totalAssets()` by ~38.8% while `totalSupply()` is unchanged. Depositing WTLOS at the depressed price mints ~1.63x as many shares as fair value; after pushing the price back above upper tick `totalAssets()` recovers and the inflated shares redeem WTLOS from existing LPs.

## 3. Fork-executed exploit path (Telos block 506018821)

Sequence (ordinary unprivileged calls; attacker contract funded with 150,000 WTLOS ≈ $983.33 as public capital; `deal` used as capital model only, no role/state change):

1. Attacker wraps native TLOS to WTLOS and deposits 100,000 WTLOS into STLOS ERC4626 -> receives 77,361.165727699841255962 STLOS.
2. Attacker calls `AlgebraPool.swap(zeroToOne=true, ...)` selling STLOS for WTLOS until tick reaches **-3000** (limit 68192822843689015672478061280). Position becomes all token0 (STLOS); `vault.totalAssets()` falls from **11,360,483,399,020,213,098,634** wei to **6,950,963,321,636,223,411,766** wei (-38.8%). Attacker receives WTLOS from the pool.
3. Attacker calls `vault.deposit(11,000e18, attacker)`: mints **17,465,971,448,711,826,664,654** shares; `totalSupply` rises from 11,036,847,901,521,945,435,439 to **28,502,819,350,233,772,100,093** (attacker owns ~61.28% vs ~? fair-mint ~10,725e18 shares at unmanipulated totalAssets).
4. Attacker swaps WTLOS back into the pool (`zeroToOne=false`) until tick **2224** (above upper tick 2220; limit 88550787793668023840983285416). `totalAssets()` recovers to **23,211,108,139,264,170,365,046** wei.
5. `vault.redeemAll()` burns attacker's shares and returns WTLOS; attacker WTLOS after share redeem = **54,992,339,036,956,122,755,888**.
6. Attacker redeems remaining STLOS through STLOS ERC4626; STLOS unwinds WTLOS to native TLOS and calls `TelosEscrow.deposit(attacker)` -> **97,226,808,631,668,706,803,579** TLOS locked for 864,000 s (10 days). One escrow entry.
7. `vm.warp(block.timestamp + 864,001)` then `TelosEscrow.withdraw()` sends native TLOS to attacker; attacker wraps to WTLOS: final balance **152,219,147,668,624,829,559,467** WTLOS vs initial 150,000,000,000,000,000,000,000 -> **gross profit 2,219,147,668,624,829,559,467 WTLOS**.

Test `test_exploit_spot_price_share_inflation` **PASS** (`work/rivera-money/fuzz/evidence/exploit_run.log`). `testFuzz_normalRoundTripNeverProfits` **PASS** (1000 runs) confirms unmanipulated deposit→redeem never returns more WTLOS.

## 4. Economics

- **Gross profit:** 2,219.147668624829559467 WTLOS = **$14.55** at WTLOS $0.0065555394 (coins.llama.fi 1798039372).
- **Gas:** Foundry execution gas 3,552,012 at Telos `eth_gasPrice` 5,271,854,303,799 wei -> 18.727 TLOS ≈ **$0.123** (even 2x conservatively leaves > $14.2 net). Net ≈ **2,200.42 WTLOS / $14.43**.
- **Capital:** 150,000 WTLOS ≈ $983.33 funded once; ~97,226.8 TLOS is locked in `TelosEscrow` for 10 days (deterministic lock; withdraw after `lockDuration`). No flash fee required in PoC; a flash-loan version would only reduce capital lock, and share-inflation profit is gross of trade fees.
- **Trigger/gate:** no role/signature/keeper/victim; needs public capital ≥ ~150k WTLOS and a 10-day `TelosEscrow` lock after STLOS redemption. Trigger is choosing a non-paused Rivera vault whose strategy position is out of range (Telos 0x67e0; other active vaults smaller; paused/missing lineage vaults blocked by `maxDeposit=0`).
- **Alternative disclosed secondary risks (not used as the EX):** `harvest()` is callable by anyone and strategy swaps use `amountOutMinimum=0`, so public harvest swaps can be sandwiched; on active vaults with material LP fee accrual this is a second MEV path; paused vaults cannot harvest. `_deposit` uses spot totalAssets for share pricing on every public vault (FARM-05/FARM-14). `first-depositor/donation` inflation exists in OZ ERC4626 math for zero-supply vaults, but current active vaults have non-zero supply and zero-supply lineage vaults hold 0 assets (no capture value); after exploit/withdraw, state is observed.

## 5. Reproduction

```bash
cd research/campaigns/remaining-defi-categories/waves/wave_20/work/rivera-money/fuzz
forge test --fork-url https://rpc.telos.net --fork-block-number 506018821 \
  --match-test test_exploit_spot_price_share_inflation -vv
forge test --fork-url https://rpc.telos.net --fork-block-number 506018821 \
  --match-test testFuzz_normalRoundTripNeverProfits --fuzz-runs 1000
```

Harness: `test/RiveraSpot.t.sol` (interfaces + `RiveraAttack`), `test/RiveraExploit.t.sol`, `test/RiveraFuzz.t.sol`; logs in `work/rivera-money/fuzz/evidence/`. Read-only fork; no mainnet broadcasts.

## 6. Risks / caveats

- Profit is small in USD (~$14.5) because the remaining Telos TVL is ~$74; missing lineage vaults that could hold more value are paused/tokenID=0, so deposits revert and they cannot be manipulated without a manager/owner action. Other chains active vaults are dust (<$8); paused vaults include CORE USDC ~$110 / Manta USDC ~$54 but `maxDeposit` returns 0 while `strategy.paused()==true`.
- STLOS redemption has `lockDuration=864000s` (10 days) and `maxDeposits=100` per address via `TelosEscrow`; capital lockup is required before final native TLOS withdrawal. STLOS admin `0x8525...` can change escrow/admin (privileged, not needed).
- Fork-pinned state at Telos block 506018821; pool tick/position/strategy owner could change via owner/manager or market moves; re-run PoC against current state. Pool liquidity/fee changes affect tick push cost; attacker trade slippage/fee is already included in measured final WTLOS.
- Secondary `harvest` minOut=0 sandwich is an additional risk, recorded but not proven as the EX; `harvest` reverts on paused strategies.
- All contracts read at pinned block; deployed source verified on Etherscan V2/Blockscout-compatible explorer for vault (`RiveraAutoCompoundingVaultV2Public` solc 0.8.19/0.8.20); Telos strategy uses Algebra `globalState()` pool interface (no `slot0()`); state/hashes captured in `work/rivera-money/evidence/rivera_state_hashes.json`.
