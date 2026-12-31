# EX-117 — MING — Binance Smart Chain

**Verdict:** NO-GO · **Category:** no_go
**Confidence:** HIGH · **State checked at:** 2026-12-24T19:52:20Z (BSC block 141275823, hash `0x317ac485ce7782797033c89d2b3fbcbd8b9a913e601ccb2e20c4f345ab5e6ff5`, timestamp 1798141940)
**Dossier:** `extractables/executable_now/EX-117-ming-staker-gold-jit.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

The JIT staker-gold bug is live and fork-proven at fresh BSC block 141275823: `Treasury.stakerGoldHeld() = 344` XAUT units (unchanged from dossier pin 141042287), `Staking.totalStaked() = 1.177948242172761597 MING`. Any address can call `pushStakerGold()`, and an atomic contract (`MingJitDrainer`, 0.003 BNB) buys 5.561251 MING, stakes, pushes gold, claims **283 XAUT units** (0.000283 XAUT), emergency-unstakes, sells MING back, netting `-0.000472144216789542 BNB` plus 283 XAUT units.

At fresh prices (BNB `$456.3049322`, XAUT `$3,617.9618826`) gross is `$0.80844`; after `1,138,349` gas (`$0.02597`) and 0.05% XAUT exit fee (`$0.000512`) **in-chain net is $0.78196**; after live ETH->BSC funding and BSC->ETH repatriation quotes **all-in treasury net is $0.68325**. Both are far below the $5 floor (NO-GO), though the bug is real and capital/cross-chain routes work. Flashloan is **feasible** (Aave V3 BSC WBNB liquidity 124,833 WBNB at 5 bps, fee $0.000684) but **unnecessary** because own capital is only 0.003 BNB ($1.37).

## 1. Dossier re-derivation against live state

- **Chain/contracts:** BSC chain id 56. Current stack: `Treasury 0x427992090a24122Df5b77b5cC259804af7Ad8844` (17,577 bytes, codehash `0x84b9489d58d39c70e79386944b078d872a754390fa2bea4028e08baf2e544bb2`), `Staking 0x9515533189751237D92A77068a61D1D100ABd966` (13,344 bytes, `0xf80c9db646f4362e5de0ce417016e17e3f76f8b41efeb31e72e73fb5c9a6f9ed`), `MING 0x35771285a60B2aA5d4f5AcB917cc019Ee1DF7777`, `XAUT 0x21cAef8A43163Eea865baeE23b9C2E327696A3bf` (6 decimals), MING/WBNB pair `0x14BaCB4C10578c6D561b22244b3f5bF0dF1764c8`.
- **Code/state at old vs fresh pin:** Block 141042287 hash `0x91d1c7b2...7f88f` ts 1798036796 vs fresh 141275823 hash `0x317ac485...5e6ff5` ts 1798141940. Codehashes identical old/new for Treasury, Staking, MING, XAUT, pair, GridMining, Vault; sizes match dossier (17,577 / 13,344 / 45 / 2,227 / 14,981 / 23,029 / 82). State unchanged: `stakerGoldHeld=344`, Treasury XAUT=344, `totalStaked=1177948242172761597`, Staking XAUT=1608, pair reserves `20410943909671503290254 MING / 10650609189505644519 WBNB`, MING supply 1,000,000. Treasury native BNB rose from 0.013010251396647598 to 0.021920251396647598 (`+0.00891 BNB` fee inflow; does not change pending staker gold).
- **Bug path re-derived from deployed bytecode:** `Staking` accumulator has no minimum holding/time-weighting; `deposit` records debt after balance; `pushStakerGold()` is permissionless and calls `Staking.distributeYield(held)` which increases `accYieldPerShare` pro-rata by `totalStaked`; `claimYield()` pays immediately; `emergencyUnstake` returns 90% and burns 10% with no cooldown. Attacker stakes just before push to dilute existing staker.
- **Fork proof:** dossier PoC re-run at fresh block PASS (`evidence/fork_poc_fresh.log`): `stakedBefore=1177948242172761597`, `stakerGoldHeldBefore=344`, `stakedMing=5561251385863521006`, `bnbDelta=-472144216789542`, `xautGainUnits=283`. New atomic `MingJitDrainer` fork test PASS (`evidence/fork_drainer_test.log`, gas 855,301) confirming exact outputs and that `stakerGoldHeld` reaches 0; dry-run simulation PASS (`evidence/dry_run.log`, 988,349 gas).

### Difference table (dossier vs live)

| Item | Dossier at 141042287 | Live at 141275823 | Difference |
|---|---:|---:|---|
| `stakerGoldHeld` | 344 | 344 | exact |
| `totalStaked` | 1,177,948,242,172,761,597 | same | exact |
| Staking XAUT | 1,608 units | same | exact |
| Pair reserves | 20,410.9 MING / 10.6506 WBNB | exact values above | same |
| Treasury native BNB | 0.013010 BNB | 0.021920 BNB | +0.00891 BNB fee inflow |
| Codehashes | verified sizes | identical old/new | unchanged |
| BNB price | $446.6969 | $456.3049322 | +2.15% |
| XAUT price | $3,564.0858875 | $3,617.9618826 | +1.51% |
| Gross pre-gas | $0.797731 | $0.808441 (283 XAUT + BNB delta) | +$0.0107 |
| Gas | 1,210,535 gas (~$0.0270) | 988,349 dry-run / 855,301 measured +150k swap = 1,138,349 gas ($0.02597) | slightly lower |
| In-chain net | ~$0.7707 after gas | $0.781958 | +$0.0113 |
| All-in treasury net | not computed | $0.683250 after live bridge funding/repatriation | still <$5 |
| Flashloan | "no flashloan required" | feasible Aave V3 5 bps $0.000684 / Pancake pair 25 bps $0.00342; unnecessary | quantified |

## 2. Cross-chain funding and repatriation (ETH treasury)

- **ETH -> BSC live quote (LI.FI, ~2026-12-24T20:05Z):** LayerSwap native ETH -> WBNB. `0.001 ETH -> 0.003325427010108992 WBNB` (min `0.003308799875058447`), fees LiFi fixed `$0.0038` (0.25%) + LayerSwap 0.44% `$0.006638`, gas estimate 178,498 L1 gas (`$0.0321` quoted at 0.117 gwei; `$0.0423` recomputed at fresh pinned L1 gas 155,077,032 wei), execution ~24s. Smaller 0.0001 ETH quote also returned `0.0003227 BNB`; 0.001 ETH covers 0.003 BNB principal + gas with leftover ~0.000325 BNB. Total funding cost `$0.05275` (fee+gas) on $1.52787 input. Fallback: Across BSC->ETH/Stargate/Celer USDC, or CEX Binance.
- **BSC -> ETH live quote (LI.FI):** gasZipBridge native WBNB -> ETH. `0.002528 WBNB -> 0.000740759189109634 ETH` (fee LiFi fixed 0.25% `$0.0029`, BSC gas `$0.0049`, ~8s); `0.003 WBNB -> 0.000879499293099392 ETH`; `0.0018 WBNB -> 0.000526704894959711 ETH`. Quote output/input value ratio ~98.11%, so repatriation loss on recovered ~$2.177 assets is `~$0.04595` (incl gas). Fallback: Across `0.01 WBNB -> 0.002960786797128785 ETH` (~8s, fees `$0.0114+$0.0005+$0.0279`), Stargate/Celer USDC, CEX Binance BNB->ETH.
- **Gas-token acquisition:** 0.001 ETH -> 0.003325 WBNB; unwrap 0.003 WBNB to BNB to pay constructor value + ~0.000057 BNB gas; leftover ~0.000325 BNB stays in wallet/repatriated. Exact commands/steps in `evidence/bridges.json`.
- **Net repatriated value:** all-in ETH treasury net **$0.683250** (in-chain $0.781958 − funding $0.052754 − repatriation $0.045954). Bridge is not blocking at $1 scale, but the total is ~7.3x below $5.
- **Fallbacks and failure modes:** LI.FI/LayerSwap/gasZip outage, L1 gas spike, BSC congestion; quotes are live but later repeat attempts hit HTTP 429 (UNVERIFIED raw repeat, recorded values in `evidence/lifi_quotes_recorded.json`). Even ±$0.10 change cannot reach $5.

## 3. Private mempool / front-running

- **Exact BSC private route:** bloXroute Protect `https://bsc.rpc.blxrbdn.com` (or 48Club `https://rpc.48.club` / `https://privacy.bsc-rpc.com`; Pancake MEV Guard `https://bscrpc.pancakeswap.finance`). Exact command: `PRIVATE_RPC_URL=https://bsc.rpc.blxrbdn.com CONFIRM_BROADCAST=YES ./submit.sh` which runs `forge script src/MingJitDrainer.s.sol:MingJitDrainScript --rpc-url "$PRIVATE_RPC_URL" --broadcast --slow -vvvv`. Never submit via public RPC; `submit.sh` defaults `PRIVATE_RPC_URL` to bloXroute and warns if equal to public `RPC_URL`.
- **Copycat analysis:** a searcher seeing the constructor calldata in public mempool can copy the stake→pushStakerGold→claim→unstake sequence with higher gas and consume the 344 pending XAUT units first. If copycat wins, our tx reverts atomically at `pushStakerGold`/`claimYield` or receives 0; loss limited to gas (~$0.026) + funding/bridge (~$0.053), no principal stuck. Atomicity eliminates inter-step sandwich; private orderflow is the mitigation. Profit $0.78 is small but still above gas, so private submission matters if executed.

## 4. Flashloan feasibility

- **Atomic flashloan of required asset — FEASIBLE BUT UNNECESSARY:**
  - **Aave V3 BSC Pool** `0x6807dc923806fE8Fd134338EABCA509979a7e0cB`, asset WBNB `0xbb4CdB9CBd36B01bD1cBaEBF2De08d9173bc095c`, aToken `aWBNB 0x9b00a09492a626678e5a3009982191586c444df9` holds **124,833.25650823342 WBNB** at pin (totalSupply 126,363.7902 aWBNB); `FLASHLOAN_PREMIUM_TOTAL() = 5` (0.05%). Borrow `0.003 WBNB` (3,000,000,000,000,000 wei): fee `0.0000015 WBNB` ($0.000684), repayment `0.0030015 WBNB`. Path: `flashLoanSimple` -> `WBNB.withdraw(0.003)` -> run exact exploit path (buy 5.561251 MING, stake, push, claim 283 XAUT units, emergencyUnstake, sell MING -> BNB) -> wrap BNB to WBNB + sell XAUT to USDT/WBNB -> approve Pool -> repay `0.0030015 WBNB`; surplus ~$0.807 before extra gas/fee (~$0.00068) -> feasible.
  - **PancakeSwap V2 pair** `0x14Ba...64c8` holds **10.650609189505644519 WBNB** (reserve1; enough for 0.003 WBNB), flash-swap fee 25 bps = `0.0000075 WBNB` ($0.00342), repayment `0.0030075 WBNB`; feasible fallback with callback.
  - **Balancer V2 Vault** `0xBA12222222228d8Ba445958a75a0704d566BF2C8` code 24,512 bytes, `getFlashLoanFeePercentage() = 0` (0%), but WBNB balance = `435,286,748,097,377` wei = `0.000435286748 WBNB` ($0.1986), **shortfall 0.002564713252 WBNB (85.49%)** -> insufficient for 0.003 WBNB; not usable for full size.
- **Acquisition-only flashloan:** feasible via same Aave/Pancake WBNB loan; borrow 0.003 WBNB, swap to MING, repay after exit. No separate blocker.
- **LP/receipt/PT token flashloan:** N/A — Staking position is internal accounting, no transferable receipt/PT token; only MING ERC20 exists; no LP token needed.
- **Flashloan + collateralized loop:** N/A/not needed — no MING lending/borrow market used; loop adds interest/liquidation risk and no benefit at 0.003 BNB.
- **Cross-chain / non-atomic substitute:** N/A — exploit is atomic single-tx at current state; permissionless `pushStakerGold()` removes keeper/timing race; no lock/maturity.
- **Final determination:** **feasible** (Aave V3 WBNB 5 bps, fee $0.000684; fallback Pancake pair 25 bps $0.00342), but **unnecessary** because own capital is 0.003 BNB = $1.369 (+ gas $0.026). `flashloan_feasible=true`, `flashloan_provider="Aave V3 BSC Pool ... WBNB"`, `flashloan_fee_usd=0.000684`.

## 5. Minimum capital and loopability

- **All-in minimum:** in-chain upfront = 0.003 BNB principal ($1.368915) + 0.00005691745 BNB gas ($0.025972) = `$1.394887`; add ETH->BSC funding fee+L1 gas `$0.052754` = **$1.447641** from ETH treasury. With Aave flashloan only gas + fee + funding (~$0.08–$0.10) would be needed, but flashloan is unnecessary.
- **$500 budget:** fits easily (min_capital_usd = $1.44764); no capital gate. Shortfall vs $500 = $0.
- **Loopability:** **not loopable now** (`loopable=false`, `loops=0`). Current `stakerGoldHeld=344` is consumed in one call. Future repeatability requires a new Treasury gold inflow into `stakerGoldHeld` while `totalStaked>0` (Treasury vault-fee BNB conversion); none is currently pending after the 344 units, and GridMining is stalled per dossier. If future inflows occur, repeat the same atomic sequence per distribution; profit scales with `stakerGoldHeld` and attacks can dilute existing staker share. Binding constraint = pending XAUT amount (344 units); stop when gold=0.

## 6. Maximum profit and siblings

- **Optimized size:** deterministic optimum at **0.003 BNB** (dossier scan 0.001–0.015 BNB and fresh PoC confirm peak region): 5.561251 MING staked (82.52% share of distribution vs existing 1.177948 MING) -> 283 XAUT units; BNB roundtrip delta `-0.000472144216789542`. Fresh gross `$0.808441`; in-chain net after gas+0.05% XAUT fee **$0.781958**; all-in ETH treasury **$0.683250**. Larger sizes burn more MING (10%) and capture diminishing extra share: e.g. 0.002 BNB ->261 units, 0.004 ->296 units, 0.015 ->330 units, 0.02 negative (dossier scan; fresh prices shift by <1%). Live liquidity caps: MING/WBNB pair 10.65 WBNB (~$4,860) deep vs 0.003 BNB; XAUT exit pool $1.195M deep vs $1.02.
- **Sibling table:**

| Target | Chain | Address | TVL/liquidity | Est. extractable | Status | Evidence |
|---|---|---|---|---:|---|---|
| Current Staking/Treasury JIT | BSC | Staking `0x9515...`, Treasury `0x4279...` | 344 XAUT units pending ($1.24) | $0.782 in-chain / $0.683 all-in | LIVE, fork-proven 141275823 | `live_state.json`, `fork_*.log` |
| Legacy Staking v0 (TRIAL) | BSC | `0x2fc9...` | 522.275 TRIAL staked; 8 XAUT units ($0.029) | ≤$0.029 gross, no pending gold | LIVE tiny; Treasury v0 has no `stakerGoldHeld` getter (legacy selector absent) and XAUT=0 | `live_state.json` |
| Legacy Staking v3 (GNIM) | BSC | `0x394d...` | 12.1402 GNIM; 54 XAUT units ($0.195) | ≤$0.195 gross if pushed; Treasury v3 gold=0 | LIVE residual; Treasury v3 `stakerGoldHeld=0`/XAUT=0; no active gold inflow | `live_state.json` |
| Legacy Staking v1/v2/v4/v5 | BSC | `0x1625/0x2066/0x09b2/0x6fa3` | 1.16/0/0/0 staked; 0 XAUT; Treasury v5 gold=0 | 0 | no pending gold | `live_state.json` |
| MingRewardVault reserve | BSC | `0xb007...` | 954,353.2 MING reserve | 0 (not directly drainable; release only by GridMining 1 MING/round) | LIVE, out of scope | `addresses/ming.json` |
| Cross-chain siblings | other | none | DefiLlama chains only Binance; 46 direct creates all BSC | 0 | no other chain deployment | `addresses/ming.json` |

- **Duplicates/overlaps:** 223 `pocs/INDEX.csv` and extractables grep find only EX-117 for MING/Staking JIT; no overlap with prior EX-01…EX-83 reports or other EX dossiers.
- **What caps total:** pending `stakerGoldHeld` (344 XAUT units) and existing `totalStaked` (dilution share); after one capture zero pending until new fee inflow.

## 7. Timing, locks and maturity

- No gate: `Treasury.pushStakerGold()` is permissionless; callable in the same transaction immediately after `deposit`; no epoch/oracle/keeper/victim needed. Best execution is now while `stakerGoldHeld=344`; a third party could push it first, so atomically bundle stake→push→claim→exit in one tx (private submission).
- No lock/maturity: `maturity_days=0`, `maturity_date=""`; instant `emergencyUnstake` costs 10% burn but avoids 24h requestUnstake path. No way/shortcut needed.
- **Dated calendar:** T0 preflight (chain-id 56, codehashes, gold=344, totalStaked>0, XAUT balance ≥344, sender ≥0.0032 BNB) → T0 fund 0.001 ETH->BSC (~24s) → T0+~1–2 min submit atomic `MingJitDrainer` tx (~8–30s inclusion) → T0+minutes swap 0.000283 XAUT->USDT (0.05% pool) and bridge WBNB/USDT->ETH (~8s), or hold XAUT. No wait >24h.

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract: Treasury/Staking code changed, path fixed, gold already pushed | M | H | `run.sh` checks exact codehashes, `stakerGoldHeld=344`, `totalStaked>0`, Staking XAUT≥344; abort on any change | if gold pushed before tx, constructor reverts; gas loss only |
| Smart contract: accounting/rounding or emergency burn changes expected XAUT gain | L | M | Fork test at fresh pin asserts exact 283 XAUT units and BNB delta; dry-run before broadcast | verified exact |
| Market: MING/WBNB pair price moves or liquidity drops raising buy/sell tax/slippage | M | M | Re-simulate; 0.003 BNB is tiny vs 10.65 WBNB reserve; requires XAUT gain > burn/tax cost | thin margin ~$0.78; if pair moves >? could reduce profit |
| Market: XAUT depeg / Pancake V3 exit price or pool fee changes | L | L | XAUT/USDT pool $1.195M, fee 0.05%; XAUT marks $3,618; exit or hold Tether Gold | minimal at 0.000283 XAUT |
| Execution: RPC failure, wrong chain-id, nonce/gas, key handling | M | L | Preflight chain-id/codehash/balance; env keys only; `--slow`; private RPC; simulate first | gas loss ~$0.026 |
| MEV/front-running: copycat sees public tx and claims 344 XAUT first | M | M | bloXroute Protect/48Club/Pancake MEV Guard PRIVATE_RPC_URL; single atomic constructor; never public mempool | if copied, tx reverts; lose gas+funding ~$0.08 |
| Bridge: LI.FI/LayerSwap/gasZip outage or quote degradation | M | L | Re-quote; fallback Across/Stargate/Celer/CEX; 0.001 ETH small test; quotes recorded | fee ±$0.05 doesn't change <$5 verdict |
| Regulatory/legal: unauthorized reward capture characterization, KYC/sanctions on bridge/CEX | M | H | Read-only analysis + NO-GO; do not broadcast; no CEX KYC interaction needed | not executed |
| Counterparty/admin: owner can upgrade? current contracts non-proxy; Flap guardian could pause token? | L | M | Codehashes verified non-proxy; MING Flap tax token owner/portal external but fork path works; preflight re-check | admin risk if token paused/blacklisted before tx |
| Worst-case loss: failed/copied tx loses gas ~$0.026 + funding fee/gas ~$0.053 = ~$0.08; if tx lands and MING sell fails? constructor reverts atomically; XAUT exit could be delayed but asset retained | M | L | Dry-run/fork tests; atomic constructor; no lock; exit fallback hold XAUT/CEX | worst loss ~$0.08 plus slippage on $1 XAUT |

## 9. Execution package

- **Files:** `broadcast/src/MingJitDrainer.s.sol` (`MingJitDrainer` atomic constructor + `MingJitDrainScript`), `broadcast/test/MingJitDrainerFork.t.sol`, `broadcast/unsigned_tx.json` (unsigned CREATE, value `0xaa87bee538000` = 0.003 BNB, gasLimit `988,349`), `broadcast/run.sh`, `broadcast/submit.sh`, `broadcast/foundry.toml`, `broadcast/README.md`.
- **Commands:** `export RPC_URL=...; export PRIVATE_RPC_URL=https://bsc.rpc.blxrbdn.com; export PRIVATE_KEY=...; export FORK_BLOCK=141275823; ./run.sh --dry-run`; then `CONFIRM_BROADCAST=YES ./submit.sh`. `run.sh` preflights chain-id 56, exact Treasury/Staking codehashes, gold=344, totalStaked>0, Staking XAUT≥344, sender≥0.0032 BNB, then simulates. `submit.sh` requires `CONFIRM_BROADCAST=YES` and broadcasts one tx via `PRIVATE_RPC_URL`.
- **Preflight/abort:** any codehash mismatch, gold==0 or !=344, no stakers, insufficient Staking XAUT, low BNB, wrong chain-id, simulation revert.
- **Expected output:** tx deploys `MingJitDrainer` with 0.003 BNB; sender receives 283 XAUT units (0.000283 XAUT) and BNB leftover such that net delta `-0.000472144216789542 BNB`; gas ~988k. No MING left; `stakerGoldHeld` becomes 0.
- **Fork/dry evidence:** `evidence/fork_poc_fresh.log`, `evidence/fork_drainer_test.log`, `evidence/dry_run.log`.
- **Private-mempool submission:** bloXroute Protect/48Club/Pancake MEV Guard via `PRIVATE_RPC_URL`; exact command in README/submit.sh; never public mempool.
- **Rollback/exit plan:** constructor atomic; any failure reverts whole deployment (no stuck MING/WBNB). After success, swap XAUT via Pancake V3 XAUT/USDT `0x83A0...` (0.05%) or XAUT/WBNB `0xA855...` (0.25%) and bridge WBNB/USDT BSC->ETH (`gasZipBridge`/Across); if exit fails, hold/retry XAUT/BNB in wallet; no lock or admin action.

## 10. Verdict and reasoning

**NO-GO (`no_go`)** — decisive verified blockers:
1. **Profit < $5 floor decisively:** in-chain net **$0.781958** and all-in ETH-treasury net **$0.683250** at live prices/quotes; ~7.3x below $5. The bug is real and fork-proven, not a false positive.
2. **One-shot current state:** `stakerGoldHeld=344` consumed once; no pending second distribution/loop. Repeat requires future fee/gold inflow and is not currently executable/loopable.
3. **Capital fits and bridges work, but cannot rescue economics:** min capital $1.39 in-chain / $1.45 all-in fits $500; flashloan feasible (Aave V3 WBNB 5 bps $0.000684) but unnecessary; bridge roundtrip costs ~$0.10, leaving <$0.70.
4. **Dossier minor reconciliation:** dossier net ~$0.77 vs fresh $0.782 (price move); capital $1.34 vs $1.369; Treasury native BNB +0.00891; all qualitative claims verified.
- **What would change the verdict:** future `Treasury.stakerGoldHeld` large enough that attacker share × XAUT value minus 10% MING burn/taxes and gas yields >= $5 net at live prices (roughly >~2,300 XAUT units pending at 0.003 BNB scale, or proportionally larger gold inflow), or a repeatable series of distributions clearly exceeding $5 cumulative; then re-run optimizer/fork and broadcast. Current 344 units fails.

## 11. Evidence index

- `evidence/block_pin_141275823.json` — fresh/old block headers, hashes, timestamps and codehash comparison.
- `evidence/live_state.json` — state at old and fresh pins, code hashes, legacy sibling balances, BSC provider liquidity/fees, prices, L1 gas.
- `evidence/raw_rpc.json` — raw RPC calls/responses for all state and provider reads.
- `evidence/exit_liquidity.json` — MING/WBNB and XAUT/USDT/WBNB pools, fees, liquidity, exit sizing.
- `evidence/calculations.json` — exact exploit, gas, net, bridge funding/repatriation arithmetic, flashloan math.
- `evidence/flashloan_proof.json` — all flashloan hypotheses with Aave/Balancer/Pancake liquidity/fee/repayment math.
- `evidence/bridges.json` — ETH->BSC and BSC->ETH live routes/fees/time/fallbacks and all-in net.
- `evidence/lifi_quotes_recorded.json` — recorded LI.FI quote values used (live API later 429).
- `evidence/siblings.json` — sibling/legacy stack table and duplicate check.
- `evidence/dossier_reconciliation.md` — claim-by-claim comparison table.
- `evidence/fork_poc_fresh.log` — dossier PoC re-run at block 141275823.
- `evidence/fork_drainer_test.log` — atomic `MingJitDrainer` fork test PASS at 141275823.
- `evidence/dry_run.log` — `forge script` preflight dry-run simulation on local fork at pin (988,349 gas, 0.003 BNB).
- `evidence/unverified.json` — later LI.FI 429 and exact XAUT Quoter caveats.
