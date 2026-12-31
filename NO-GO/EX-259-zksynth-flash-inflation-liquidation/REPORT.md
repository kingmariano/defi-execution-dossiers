# EX-259 — ZKSynth — Arbitrum

**Verdict:** NO-GO · **Category:** no_go
**Confidence:** HIGH · **State checked at:** 2026-12-30T02:48:29Z / Arbitrum One block 537924627 (hash `0xc50ff36a74b884487fbd74c43758aa8a162d66f70ebeed2154bccee10e88bb47`; account audit at block 537930991 confirmed unchanged)
**Dossier:** `extractables/executable_now/EX-259-zksynth-flash-inflation-liquidation.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

The legacy Arbitrum One ZKSynth v1.1.0 PoolC/PoolF bug is real and live: zero-fee ERC-20X flash loans (`cUSD`/`fUSD`, `flashLoanFee()==0`) temporarily inflate `getTotalDebtUSD()`, making every borrower with debt shares liquidatable at a tiny synth burn because `PriceConvertor` ignores collateral decimals. But the live accessible residual collateral of all fresh-priced borrowers is only **$1.9867 gross** (0.001220254909400487 WETH + 0.01 ARB + 0.101 USDC + 2 sats WBTC). After ~$0.20 Arbitrum gas, **net now is ~$1.78**, below the $5 floor and below the dossier's ~$2.02 claim. The much larger **$1,682.10** redeemable lUSDC collateral in PoolC is **decisively blocked**: Pool C's lUSDC price source (`0xD89b...`) and Lodestar's `PriceOracleProxyETH` (`0xb772...`) both revert `Price not fresh` for every lUSDC holder because `getPriceFromChainlink` requires `startedAt == updatedAt` while Chainlink USDC/USD rounds always differ (11–13s; all last 20 rounds false); no permissionless update exists. `0xc98f` (USDC 0.022208) is also blocked because its accountCollaterals list includes lUSDC with zero balance, so getAccountLiquidity reverts Price not fresh; the original dossier victims are the complete accessible set, yielding only ~$1.78 net. **NO-GO: profit < $5.**

## 1. Dossier re-derivation against live state

- Chain/addresses at pin 537924627 (all code hashes unchanged vs dossier):
  - Pool C proxy `0x8d6E834277E4f513BacF83B0A87524c913eF8691` (680 B, `0x932cddc5...782c75`); Pool F proxy `0x0546458d110Dff9D394C0F4621423Bc8f009A779` (same bytecode); shared Pool impl `0x21992fd2eaaf432f724d6c08eb1c2833fa3c9654` (21,966 B, `0x0079867f95c28599b645b20afb10aacc8725ebc4471173e04aea11a0c6d76ce6`).
  - cUSD `0x1F865DEAa119f67d480c1019DA71eD06Fab18cE4` / fUSD `0x8A9e7607635144e89Ca9424ff5B73390843217ab` proxies, impl `0x51455aa82577d20eac0b923bc431abfa64f3239c` (12,433 B, `0xf573d489...2184`).
  - SyntheX proxy `0x7f7dcda6981e0993852d3cf8641d9f68dfc81659`; PriceOracle C `0x42E67C...045D`; PriceOracle F `0x5848...5E57`.
  - Live `paused()` false on both pools; PoolC `totalSupply=1,338,421,968,902,552,383,454`; `getTotalDebtUSD=51,055,956,775,025,943,365,923` (18-dec USD); PoolF `totalSupply=83,616,116,160,494,075,828`; `getTotalDebtUSD=75,379,619,596,174,025,643`.
  - cUSD `flashLoanFee()=0`, `flashFee(cUSD,1e30)=0`, `maxFlashLoan(cUSD)=2^256-1-totalSupply`; fUSD identical `flashLoanFee()=0`, `flashFee=0`, `maxFlashLoan` max-1-supply.
- Bug path re-derived from deployed code:
  1. `ERC20X` inherits OZ `ERC20FlashMint`; `flashLoan` mints `amount` to borrower; fee 0 because `flashLoanFee=0`.
  2. `PoolLogic.totalDebtUSD` sums `IERC20X(synth).totalSupply().toUSD(oracle.getAssetPrice(synth))` over all synths; flash-minted supply inflates `totalDebtUSD` (~1e31 USD), so `userDebtUSD = debtShares * totalDebtUSD / poolTotalSupply` becomes enormous even for dust shares.
  3. `Pool.liquidate(synthIn, account, amountIn, outAsset)` is permissionless (`whenNotPaused`, membership check); when inflated LTV >100%, it seizes the borrower's full `accountCollateralBalance` and burns only `burnAmount = totalSupply * collateralUSD / totalDebt` debt shares (near zero while inflated). It then burns synth equal to collateral USD (+burn fee) from liquidator; after liquidations the attacker calls `Pool.mint(synth, shortfall+0.1%+1e12, attacker)` while `totalDebtUSD` is still inflated, receiving cUSD/fUSD for a tiny debt share priced at inflated totalDebt; the flash loan is then burned from the attacker (ERC-3156 approval).
  4. `PriceConvertor.toUSD(amount,price)` ignores token decimals (`amount * price / 1e8`); 6-decimal USDC/USDT and 8-decimal WBTC are under-valued in collateral terms, enabling tiny synth burn/large collateral seizure, as visible in the victim collateral values.
- Live accounts with `shares > 0` AND nonzero collateral (audited all 142 log-derived accounts at block 537930991): **11 holdings across 9 accounts**:
  - Pool C `0x1034...Ee5d`: WETH 220,254,909,400,487 wei (0.000220254909400487) + ARB 0.01 + USDC 0.001; shares 482,135,443; fresh-priced, accessible via PoC.
  - Pool C `0x5401...E972`: WBTC 2 sats; shares 24,046,062,119,514; fresh-priced, accessible.
  - Pool C `0xc98f...976`: USDC 22,208 units (0.022208 USDC); shares 7,741,385,251,403,726; **BLOCKED** too — accountCollaterals includes WETH, USDC, and lUSDC (zero lUSDC balance); PoolLogic.accountLiquidity calls oracle.getAssetPrice(lUSDC) even for zero balance and reverts `Price not fresh`.
  - Pool C lUSDC-only accounts (blocked): `0x1345...F19` 5,378,296,960,777 lUSDC (shares 665,681,503,454,141,269,820); `0x75a7...010` 1,240,421,122,815 lUSDC (shares 124,112,497,981,648,966,440); `0x0507...2eb` 14,041,879,758 lUSDC (shares 1,728,060,531,992,877,841); `0x6093...f13` 84,916,196 lUSDC (shares 208,224,190,750,674). Total Pool C lUSDC = **66,328.44879546 lUSDC**.
  - Pool F `0x92ff...5b3`: WETH 0.001; shares 68,816,089,954,017; fresh-priced, accessible.
  - Pool F `0x90f8...Dc3`: USDC 0.1; shares 276,788,627; fresh-priced, accessible.
  - All other Pool C/F accounts with deposits have **shares == 0** (no debt; cannot be liquidated) or no collateral. Pool `_transfer` is overridden to `revert(Errors.TRANSFER_FAILED)` (low-level call returned revert code 16), so debt shares cannot be transferred to collateral-only accounts.
- lUSDC blocker verification:
  - lUSDC `0x7b57...970e`: name Lodestar USD Coin, 8 decimals, underlying USDC `0xFF97...`, totalSupply 9,735,579.987559 tokens, `exchangeRateStored=253,601,595,503,817`; `getCash=2,104,088,353` raw USDC (2,104.088353) > redeemable value of PoolC lUSDC **1,682.100044 USDC**; `eth_call redeem(6,632,844,879,546)` from PoolC returned `0` success.
  - PoolC `PriceOracle.getAssetPrice(lUSDC)` reverts `Price not fresh`; source `0xD89b12C4...` (1,353 B, `0x3c12d3bb...`) `latestAnswer()` also reverts `Price not fresh`. Lodestar `PriceOracleProxyETH` `0xb772...` `getUnderlyingPrice(lUSDC)` reverts `Price not fresh`; its codehash `0x0dd4a879...`; source code (Etherscan) checks `require(roundId == answeredInRound && startedAt == updatedAt, "Price not fresh")`; its lUSDC aggregator is Chainlink USDC/USD `0x50834F...` (8 decimals). 20 recent rounds all have `startedAt != updatedAt` (11–13s difference; `evidence/lusdc_chainlink_rounds.json`). `_setAggregators` is admin/guardian only (`admin=0xed093...`, guardian=0), so no permissionless refresh.
  - Consequence: any `getAccountLiquidity` / `liquidate` / `withdraw` touching lUSDC-holding accounts reverts; all four lUSDC accounts and the zero-balance-lUSDC account `0xc98f` are unextractable. This is the decisive reason the $1,682.10 lUSDC cannot be counted.
- Dossier vs live reconciliation:

| Item | Dossier | Live at pin | Difference |
|---|---|---|---|
| Pool C/F unpaused, flash fee | 0 fee, unpaused | `flashLoanFee=0`, maxFlashLoan max-supply, both unpaused | none |
| Dossier victims | C 0x1034 WETH/ARB/USDC, 0x5401 WBTC; F 0x92ff WETH, 0x90f8 USDC | all still present; 0xc98f also has shares/collateral but is blocked by zero-balance lUSDC membership; lUSDC holders blocked | same accessible victim set as dossier (0xc98f and lUSDC blocked) |
| Gross accessible | ~$2.02 at WETH $1570 | **$1.9866551158** at live Chainlink pin prices | WETH price moved to $1540.73 and gas; net $1.78 |
| Net USD | ~$2.02 "gas negligible" | **~$1.78** after ~$0.20 Arbitrum gas; seed 0.004 WETH recovered | dossier understated gas; still <$5 |
| lUSDC | not mentioned | $1,682.10 redeemable but `Price not fresh` blocks every lUSDC holder/liquidation; 0xc98f also blocked via zero-balance lUSDC membership | decisive potential value blocked by stale oracle; not extractable |
| Pool token balances | residual positions limited to five borrowers | Pool C holds WETH 0.001599546559386971/ARB 2.403069329567/ USDC 1.570943/lUSDC 66,328.4488; most belongs to shares=0 accounts or lUSDC blocked; Pool F WETH 0.0025/USDC 0.110444/fUSDT 0.1 | no other extractable borrower path (shares non-transferable, liquidate requires debt>0) |
| Scroll | all zero collateral/synth custody at block 37292592 | not re-read live; dossier evidence shows zero; no value claimed | no impact on NO-GO |

## 2. Cross-chain funding and repatriation (ETH treasury)

- Target chain is Arbitrum One (42161). No bridge needed if ETH treasury is already on Arbitrum; to fund seed 0.004 ETH from Ethereum mainnet use canonical Arbitrum rollup deposit (`DelayedInbox` `0x8315177aB297bA92A06054cE80a67Ed4DbD7Ed3a`, ~10–15 min to L2) or Relay/LiFi instant quote (~$0.05–$0.30); any fixed bridge fee exceeds the $1.78 net.
- Exit/repatriation: WETH unwrap to native ETH on Arbitrum via `WETH.withdraw` free; USDC already native Arbitrum USDC; ARB/WBTC dust (~$0.0019) costs more gas to swap than value. Arbitrum -> Ethereum mainnet canonical withdrawal ~7 days + L1 gas (or Relay/Withdraw ~$0.1–$1), consuming most/all of ~$1.78 net; retain on Arbitrum if ever executed.
- Gas token acquisition: native ETH is both seed (wrapped to WETH) and gas on Arbitrum; no other gas token. No token acquisition is needed for cUSD/fUSD because the ERC-20X flashLoan mints them.
- Failure modes: flashloan fee changed/unpaused false; Pool oracle paused/stale; victim balances moved; bridge fee; all make economics worse. Net repatriated value ≤ $1.78 (below $5 floor).

## 3. Private mempool / front-running

- Arbitrum One has no canonical Flashbots Protect/MEV Blocker; transactions normally go to the Arbitrum sequencer via `https://arb1.arbitrum.io/rpc` (or bloXroute/Merkle private relay if a paid account/endpoint is configured). Since the whole exploit is atomic and only ~$2 of residuals exist, copycat front-running has minimal incentive (a copycat would also need the same seed and only captures ~$2); mitigation is direct/own RPC, avoid a public aggregator, and submit atomically.
- A searcher would see the call to Pool C/F with cUSD/fUSD flashLoan and victim addresses; because the flashloan and liquidations are in one tx, front-running can only steal by submitting the identical tx first (which leaves our tx reverting and loses only gas, no seed). Worst-case loss ~$0.20 gas.

## 4. Flashloan feasibility

1. **Atomic flashloan of required asset**: FEASIBLE and is the exploit mechanism itself. Provider: `cUSD` ERC20X `0x1F865...8cE4` and `fUSD` ERC20X `0x8A9e...17ab` implement ERC-3156 (`flashLoan(address,address,uint256,bytes)`), fee `flashLoanFee()=0` (verified live at pin), `maxFlashLoan(cUSD)=2^256-1-1,208,963,890,833,833,003,780` and `fUSD` similar; amount used 1e31 wei, fee 0, repayment path: attacker approves lender to burn `amount`; liquidations burn synth equal to seized collateral (~$2), then `Pool.mint` during inflated totalDebt restores shortfall for tiny debt shares; lender burns full `amount+fee=amount` at end. Fork-tested in `evidence/ex259_fork_test.log` (both cUSD and fUSD zero-fee flash loans, seed recovered). Fee USD = $0.
2. **Acquisition-only flashloan**: Not needed; no token acquisition; cUSD/fUSD are minted by the flashLoan itself and profit assets are collateral already held in pools; seed is 0.004 WETH ($6.17) recovered in same tx, under $500.
3. **LP/receipt/PT token flashloan**: Not applicable; no LP/receipt token involved; lUSDC is collateral but its oracle is stale so cannot be used/liquidated.
4. **Flashloan + collateralized loop**: No need and no loop; attack is one atomic flashloan per pool (or both in one tx). Seed WETH provides `getAccountLiquidity` branch in `commitMint`; 0.002 WETH per pool gives ~$2 liquidity each, enough for ~$2 shortfall; no looping profit, no repeatable stream.
5. **Cross-chain / non-atomic variant**: Not needed; everything is atomic on Arbitrum. Cross-chain only affects ETH treasury funding/repatriation, which makes net worse.
6. **Final determination: feasible (zero-fee ERC-20X flashLoan cUSD/fUSD; asset cUSD/fUSD; amount 1e31 wei; fee 0; repayment via mint during inflated totalDebt and burn by lender; net after fee = gross ~$1.9867 - gas ~$0.20 = ~$1.78).** `flashloan_feasible=true`, `flashloan_provider="cUSD/fUSD ERC20X ERC-3156 flashLoan (zero fee)"`, `flashloan_fee_usd=0`.

## 5. Minimum capital and loopability

- Seed: 0.002 WETH per pool = 0.004 WETH = **$6.1742** at WETH $1543.73 (PoolC) / $1543.98 (PoolF); recovered in the same transaction; plus Arbitrum gas ~**$0.20** (6.0–6.6M gas at 0.02 gwei) => all-in min capital **~$6.37** (fits $500). Seed is recovered; economic loss only gas ~$0.20. No flashloan fee.
- Loopability: **none**. All accessible debtor positions are liquidated in the single flash-inflated transaction; after claim there are no fresh-price residual borrowers with debt >0 and collateral >0 (lUSDC-only borrows are price-oracle blocked; shares=0 collateral holders cannot be liquidated; shares cannot transfer). No time-accruing stream, no loops; `loopable=false`, `loops=0`.
- Profit per execution: gross **$1.9866551158**, minus gas ~$0.2036 = **net ~$1.7830** (rounded **$1.78**; if ignore unswappable ARB/WBTC dust ~$0.0019, net ~$1.781). Below $5 by ~$3.22.

## 6. Maximum profit and siblings

- Optimized gross: sum all fresh-priced borrower collateral at live oracle prices:
  - PoolC 0x1034 WETH 0.000220254909400487 * $1542.68327694 = $0.3397835654; ARB 0.01 * $0.09453673 = $0.0009453673; USDC 0.001 * $0.99980736 = $0.000999807; PoolC 0x5401 WBTC 2 sats * $48,177.74454303 = $0.0009635549; PoolF 0x92ff WETH 0.001 * $1543.98208478 = $1.5439820848; PoolF 0x90f8 USDC 0.1 = $0.099980736. **Total = $1.9866551158 gross**. Gas $0.2036 => **$1.78 net**.
- `0xc98f` (shares 7,741,385,251,403,726; USDC 0.022208) has entered lUSDC with zero balance; `getAccountLiquidity` reverts `Price not fresh`, so its USDC is blocked too (fork test confirms).
- The pool token balances held for shares=0 accounts (e.g., PoolC 0x4c84 0.001 WETH+1 ARB, 0xa6dde 0.0002793 WETH+0.3801 ARB+1.4577 USDC, etc.) are not extractable: liquidate requires `liq.debt>0`; no shares transfer (`_transfer` reverts); no admin path. PoolF fUSDT 0.1 held by 0x4b423 shares=0 inaccessible.
- lUSDC: 66,328.44879546 lUSDC = **1,682.100044 USDC** redeemable (PoolC lUSDC `getCash` 2,104.09 USDC; `redeem` eth_call returns 0), held by 4 borrower accounts with shares>0; **blocked** by stale price oracle (`getAssetPrice(lUSDC)`/`getAccountLiquidity`/`getUnderlyingPrice` all revert `Price not fresh`; Chainlink rounds never have `startedAt == updatedAt`; only admin/guardian can change aggregator; SytheX lUSDC source has no update). If fixed externally, max would jump to ~$1,684, which would flip the verdict to GO (after gas) — that is the exact flip condition.
- Sibling table (details `evidence/siblings_overlap.md`):

| Target | Chain | Address | TVL/liquidity | Estimated extractable | Status | Evidence |
|---|---|---|---|---|---|---|
| Pool C legacy | Arbitrum | `0x8d6E...8691` | WETH 0.0015995, ARB 2.4031, WBTC 2 sats, USDC 1.570943, lUSDC 66,328.45 | accessible $0.34269; lUSDC $1,682.10 + 0xc98f USDC blocked | LIVE | `arb_final_pin_raw.json`, `ZKSynthForkTest.t.sol` |
| Pool F legacy | Arbitrum | `0x0546...A779` | WETH 0.0025, USDC 0.110444, fUSDT 0.1 | accessible $1.64396 | LIVE | `arb_final_pin_raw.json` |
| lUSDC accounts | Arbitrum | lUSDC `0x7b57...970e` / 4 borrowers | 1,682.100044 USDC redeemable | $1,682.10 only if oracle fixed | BLOCKED Price not fresh | `oracle_lusdc_evidence.json`, `lusdc_chainlink_rounds.json` |
| Scroll v0.6.0 pools | Scroll | deployments 534352 | 0 collateral/0 custody at dossier pin 37292592 | 0 | no value | dossier scroll_code_at_37292592.json (not re-read live; UNVERIFIED) |
| SynthEx EscrowedSYX (EX-176) | Arbitrum | EscrowedSYX `0xd4b3...` | 10,000 SYX claim; no SYX DEX ($0) | 0 | different contract/path; not duplicate | EX-176 REPORT.md |

- Overlap/duplicate: only EX-259 for ZKSynth in `pocs/INDEX.csv`; EX-176 SyntheX is a different contract/asset/path (see above); no other report overlaps. No duplicate GO.
- What caps total: fresh-priced collateral balances (~$2.01) and oracle staleness on lUSDC; no scale.

## 7. Timing, locks and maturity

- Gate: **none** — no role, signature, whitelist, oracle print, epoch, keeper or victim action; PoolC/F unpaused, `liquidate` permissionless, flash fee zero. The two pools can be attacked atomically (one tx) with seed 0.004 WETH; execution now.
- Locks: seed is recovered same tx; no time lock, no vesting/epoch; `maturity_days=0`, `maturity_date=""`. No time-accruing stream; all residual debtors have small collateral and no further accrual (no rewards/fees for attacker). Not a maturity/capital-gated opportunity.
- Why no wait: waiting cannot create value; lUSDC oracle is structurally stale and admin-only to change; if an admin fixes it, that's a privileged future action not ours (would be `triggerable` only by admin, not permissionless). Monitor lUSDC source `0x42E6...`/Lodestar `0xb772...` for aggregator change in case date changes.

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract: `liquidate`/`mint` reverts on one victim or flash fee changed | M | L | Preflight checks cUSD/fUSD fee=0, pool unpaused, victim collateral; fork test 5/4 accessible victims + negative lUSDC; tx atomic reverts all if any job fails | lose ~$0.20 gas only |
| Market: WETH/ARB/WBTC/USDC price moves lowering collateral value | M | L | Exit immediately; at live prices gross $1.99; small size; no inventory risk in same tx | net remains <$5; price would need >2.5x to reach $5 |
| Execution: Arbitrum gas spike / RPC/nonce failure | L | L | Use reliable Arbitrum RPC, gas limit ~6.6M, seed recovered; retry with fresh nonce | gas could exceed $2 at extreme L1 data spikes; still NO-GO |
| MEV/front-running: copycat sees flashloan and steals ~$2 residual | L | L | Atomic tx; direct sequencer RPC; low profit makes copycat uneconomic; worst-case lose gas only | negligible |
| Bridge/liquidity: no exit for ARB/WBTC dust; repatriation fee > profit | H | L | Count only WETH/USDC; unwrap WETH on Arbitrum free; any bridge to mainnet costs more than profit | realizable value cannot improve |
| Regulatory/legal: legacy protocol/tokens/flashloan abuse | L | L | Read-only/fork only; no broadcast; no funds moved; small size | low |
| Counterparty/admin: SyntheX L1Admin can pause/upgrade/fix oracle | M | L | No dependence on admin; execute atomically if at all; lUSDC already admin-gated | if admin fixes lUSDC, seek new verdict |
| Oracle failure (lUSDC): stale price blocks $1,682 residual | H (current) | H (to upside) | No permissionless update; check `getAssetPrice(lUSDC)` before any action; do not count blocked value | decisive blocker for GO; would flip if fixed |
| Token behavior: WBTC 2 sats / ARB dust not worth swap; lUSDC redeemability depends on Lodestar market cash | H | L | Ignore dust ~$0.002; lUSDC `getCash` 2,104.09 > 1,682.10 but oracle blocks transfer | none |

- **Worst-case loss**: broadcasting `execute()` and reverting loses Arbitrum gas ~**$0.20**; the 0.004 WETH seed is recovered in the successful tx, but if the flashloan tx reverts the seed remains in the EOA (only gas lost). If somehow a partial token remains in the attacker contract, it can be swept by owner; no principal >$6.37 at risk. Because profit is <$5 even in the best case, the correct decision is not to risk even $0.20 for this dossier.

## 9. Execution package

- Files:
  - `broadcast/BroadcastZKSynth.s.sol` — `ZKSynthAttacker` (atomic `execute()` wraps 0.004 WETH seed, deposits 0.002 WETH each pool, invokes zero-fee `cUSD`/`fUSD` flashLoan 1e31, liquidates the 4 accessible victims (5 holdings), mints shortfall+0.1% buffer, withdraws leaving 1e7 wei WETH dust per pool, sweeps WETH/ARB/WBTC/USDC to owner) and `ZKSynthScript` (`vm.startBroadcast(pk)` from env).
  - `broadcast/run.sh`/`submit.sh` — default **dry-run**; broadcast requires `--broadcast`, `CONFIRM_BROADCAST=YES_ZKSYNTH_NOGO`, Arbitrum chain id 42161, `PRIVATE_KEY` env only, optional `PRIVATE_RPC_URL` (else explicit `ALLOW_PUBLIC_RPC`).
  - `broadcast/foundry.toml`, `broadcast/unsigned_txs.json`; evidence in `evidence/`.
- Exact commands:
```bash
cd execution-campaign/reports/EX-259-zksynth-flash-inflation-liquidation/broadcast
set -a; . ../../../../.env; set +a
export RPC_URL="<Arbitrum One RPC chain id 42161>"
# PRIVATE_KEY env only (never print/store); EOA needs >=0.0042 ETH on Arbitrum
./run.sh --dry-run
# Broadcast only if you explicitly want to reproduce a NO-GO package:
export CONFIRM_BROADCAST=YES_ZKSYNTH_NOGO
export ALLOW_PUBLIC_RPC=YES_I_UNDERSTAND_NO_PRIVATE_RELAY  # or PRIVATE_RPC_URL
./run.sh --broadcast
```
- Preflight: chain id 42161; cUSD/fUSD flashLoanFee==0; pool `paused()==false`; owner EOA >= seed + gas; victim balances/code hashes match; fork proof `evidence/ZKSynthForkTest.t.sol` at pin 537924627 (`evidence/ex259_fork_test.log`). Expected `Result`/owner deltas: WETH profit 0.0012202548894 (plus returned 0.004 seed), ARB 0.01, WBTC 2 sats, USDC 0.101. Explorer: `https://arbiscan.io/address/<ZKSynthAttacker>`.
- Private mempool: no canonical Flashbots Protect on Arbitrum; direct sequencer RPC or paid bloXroute/Merkle relay; atomic tx. Rollback/exit: if tx reverts only gas lost; if succeeds sweep already transfers tokens to owner; unwrap WETH to native ETH via token `withdraw`; no locked funds. Do not broadcast for expected profit (NO-GO).
- **Broadcast contract fork test**: `test_BroadcastContract` PASS at pin 537924627, gas 5,648,981; owner deltas: WETH 5,220,254,889,400,487 wei (incl. 4,000,000,000,000,000 seed; net profit 1,220,254,889,400,487 wei after 2e7 wei dust), ARB 1e16, WBTC 2, USDC 101,000. Full log `evidence/ex259_fork_test.log` (5/5 PASS).

## 10. Verdict and reasoning

**NO-GO — category `no_go`.** The flash-inflation bug is live and fork-proven (zero-fee cUSD/fUSD ERC20X flashLoan; permissionless liquidation; `PriceConvertor` decimal blindness), and all live state was re-derived at pin 537924627. But maximum accessible fresh-priced collateral is **$1.9867 gross**, and after ~$0.20 Arbitrum gas **expected net now ~$1.78**, below the $5 floor (shortfall ~$3.19) and below the dossier's ~$2.02 claim. The $1,682.10 lUSDC collateral that would make this a GO is **decisively blocked** by the stale `Price not fresh` oracle (`PriceOracleProxyETH` requires `startedAt == updatedAt`; Chainlink rounds all differ; admin-only `_setAggregators`; SytheX source has no update). No time-accrual/loop/trigger or permissionless oracle fix exists. **What would flip the verdict to GO:** (a) SyntheX admin/guardian updates PoolC lUSDC aggregator or Lodestar oracle starts returning fresh lUSDC price (then 4 lUSDC borrowers ~$1,682.10 redeemable would be liquidatable via same flashloan), or (b) new fresh-priced borrowers with >$5 collateral deposit; monitor those externally.

## 11. Evidence index

- `evidence/arb_final_pin_raw.json` — raw JSON-RPC reads at pin 537924627: block header, code hashes, PoolC/F state, victims balances, collateral config, oracle lUSDC errors, flash fee/maxFlashLoan, chainlink round.
- `evidence/arb_account_audit.json` — full 142-account multicall audit (block 537930991): shares, collateral assets, holder balances; 11 accounts with shares>0 & collateral, 4 lUSDC blocked, 4 accessible victims + others shares=0.
- `evidence/arb_prices.json` — live oracle prices for WETH/ARB/WBTC/USDC from PoolC/F oracle at pin; lUSDC exchangeRate/getCash/totalBorrows.
- `evidence/lusdc_chainlink_rounds.json` — 20 USDC/USD Chainlink rounds showing startedAt != updatedAt every round.
- `evidence/oracle_lusdc_evidence.json` — lUSDC source codehash/selectors, PoolC/Lodestar revert evidence, blocked balances, redeem sim.
- `evidence/economics_calculations.json` — exact valuation arithmetic, gas, net $1.78, min capital $6.37, dossier reconciliation, flip condition.
- `evidence/ZKSynthForkTest.t.sol` + `evidence/BroadcastContractForkTest.t.sol` + `evidence/ex259_fork_test.log` — PoC and broadcast-contract forks at block 537924627: AttackPoolC (0x1034/0x5401), AttackPoolF, zero-fee state, lUSDC + 0xc98f blocked negative controls, broadcast contract 5/5 PASS.
- `evidence/siblings_overlap.md` — siblings, lUSDC blocked, Scroll zero, EX-176 non-overlap.
- No broadcast/sign/transfer/move was performed; all work read-only/fork/API-quote; no secrets or key-bearing URLs in files; temp scratch and out/cache removed.
