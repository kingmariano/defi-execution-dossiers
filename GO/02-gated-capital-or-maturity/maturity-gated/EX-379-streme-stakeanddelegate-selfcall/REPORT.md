# EX-379 — Streme — Base

**Verdict:** GO · **Category:** maturity_gated
**Confidence:** HIGH · **State checked at:** 2026-12-30T04:25:58Z / Base block 77071914 (hash `0x039f3b597c65167052ffab4a6eef7fc5798d0d1176dfc9d6a0a7174e1c5506a4`)
**Dossier:** `extractables/conditional/EX-379-streme-stakeanddelegate-selfcall.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

The `StakedTokenV2.stakeAndDelegate()` self-call bug is live on 468 EIP-1167 clones at Base block 77071914. Repeating the free-mint
300 times per pool on three clones (tokens A `0x3eb289…`, TF5 `0x235A81…`, C `0x02aa38…`) acquires ~50% of each GDA reward pool
for only gas (donation WETH `0.004855` = $7.49). The reward streams are live (158.55 tokens/s each, ~5B tokens remaining) and sell into
Uniswap V3 pools holding 0.0296 / 0.0118 / 0.00878 WETH. **All-in net at full harvest (~20 days) is ~$43.55**; cumulative net
crosses **$5 at ~4.78 days (2027-01-03T23:00Z)**; net at day 5 is ~$5.76. Minimum gross capital ~$21 (under $500); no atomic
flashloan can repay because the stream accrues over days and staked tokens lock 30 days. The secondary `StremeVaultAdmin.initialize()`
takeover is still live but yields $0 (LETS allocation fully claimed, zero flow). **GO, maturity_gated.** Dossier understated
the reward economics by ~133x by using pool token-reserve ratio instead of Uniswap V3 sqrtPrice (see §1).

## 1. Dossier re-derivation against live state

Pinned Base block **77071914**, timestamp `1798604758` (2026-12-30T04:25:58Z), baseFee 5,000,000 wei, gasPrice 6,000,000 wei,
ETH/USD Chainlink `0x71041ddadd…` answer `154353136076` = **$1,543.531**.

- `StakedTokenV2` implementation `0x39eFc394Bfd63391172B59a43A1C613a05de6EfB`: 12,175 bytes, keccak
  `0xd199a6d6d1680d3eb87ee66798095ae6a7120b2ba1a46a534ababf9c2691d9df` (matches dossier). Fixed V2.5
  `0x87aDE29BF18662F4F9cEEfF70C0177aE050915E4` / `0x9140a67d…` 11,753 bytes hash `0x75852be6…`; special `0x213e0C29…` 13,475
  bytes hash `0x05f6d255…`. Clone `0x24e9FCf0…` (TF5) code is exact EIP-1167(`0x39eFc…`), 45 bytes.
- Full live scan of 472 clones (`evidence/vuln_clones_live_scan.json`): **468** point to vulnerable impl `0x39eFc`; 3 to fixed
  `0x9140…`; 1 to `0x1a81a45b…`. Of 468 vulnerable, **449 unbricked** (`unitDecimals=18`), 19 bricked (`unitDecimals=2^256-1`);
  **180 funded unbricked** (199 including bricked) — exactly matches dossier counts.
- Top clone `0x24e9FCf0…`: live `stakeableToken` TF5, `lockDuration=2,592,000`, `unitDecimals=18`, `totalSupply=3,941,869.7224
  stTF5`, underlying **1,970,935.038439996479485890 TF5** (dossier 1,970,935.037927800878032653; +0.000512 accrual), GDA pool
  `0xe709B411…` totalUnits **5,003,941,870**, factory units **5,000,000,000**, flowRate **158,548,959,911,849,375,000** (158.549 TF5/s),
  factory reward balance **5,063,854,591.4379 TF5**, pool reward balance **2,724,800.6694 TF5**.
- **Dossier error #1 (valuation):** `vuln_staked_values_corrected.json` valued underlying using reserve ratio
  `weth_reserve / pool_token_balance` = 7.435e-13 WETH/TF5, giving $0.00205 for the top clone. Live Uniswap V3 slot0 sqrtPrice is
  `793033340836338850060914` → **1.0018984974e-10 WETH/TF5** (135× higher); a real fork swap of the 1.97M TF5 balance returned
  **0.000195468992559262 WETH ≈ $0.3017** (`evidence/fork_tests_fresh.log`). Correct total for 180 funded clones is ~$1.15–$1.91
  (old `vuln_staked_values_usd.json` was closer than `corrected`).
- **Dossier error #2 (reward economics):** Dossier said reward stream ~0.00979 WETH (~$13.7 at $1400) and valve-gated/marginal.
  Using both correct sqrtPrice and actual exit curves, the three reachable top pools hold reward balances 5.06B / 5.05B / 5.00B tokens
  with live sell-side WETH reserves 0.029566 / 0.011808 / 0.008775 WETH; total extractable WETH across the three pools is
  **0.029843 WETH** (~$46.05) (plus donation WETH recycled), not ~$0.01. The free-mint gives unlimited units for gas; 300 calls/pool
  gives 50% share and cumulative net >$5 in <5 days.
- **Secondary bug confirmed live but $0:** `StremeVaultAdmin` `0x06F14CFa…` (code 4,730 bytes hash `0x9465ddfa…`) still lets any
  caller run `initialize(vault, attacker)` (eth_call from `0xBEEF` succeeds; fork test passes), granting `ADMIN_ROLE`, and
  `editAllocationAdmin(LETS, attacker)` succeeds. LETS allocation `total=claimed=27,000,000,000e18`, lockEnd/vestEnd expired,
  `amountAvailableToClaim=0`, LETS GDA pool flowRate=0, totalUnits=874,764, `getClaimableNow(attacker)=0`, `claimAll` pays 0.
  Pool holds 27,028,443,956 LETS but no admin path can withdraw from the GDA pool; admin contract holds 0 LETS and 0 WETH.
- **Negative control:** direct `stake(attacker, balance)` with zero attacker balance reverts (normal allowance path); fork test passes.
  Live TF5 balance check + swap test drains to residual `0.015845067021287622 TF5`.

### Dossier vs live table

| Item | Dossier (block 76545008) | Live (block 77071914) | Difference |
|---|---:|---:|---|
| Impl / clone / fixed codehash | matched | matched | none |
| Clones (vuln / unbricked / funded unbricked) | 468 / 449 / 180 | 468 / 449 / 180 | none |
| Top clone TF5 balance | 1,970,935.037927800878 | 1,970,935.038439996479 | +0.000512 accrual |
| Top clone exit value | $0.00205 (wrong reserve ratio) | $0.3017 (0.00019547 WETH actual swap) | dossier ~147× low |
| Total underlying spot | $0.0027 (wrong) | ~$1.15–$1.91 using sqrtPrice | dossier wrong |
| Reward stream econ | ~$13.7 stock, marginal | ~$46.05 extractable WETH from 3 pools; net $43.55 | dossier uses wrong price/valve model |
| VaultAdmin takeover | live, $0 | live, $0 (LETS fully claimed, flow 0) | none |

## 2. Cross-chain funding and repatriation (ETH treasury)

- **ETH L1 → Base ETH:** Across SpokePool (Ethereum `0x5c7B…` → Base `0x09aea4…`) live quote at 2026-12-30: 0.012 ETH fee
  `3,079,721,508,069 wei` = 0.00000308 ETH ($0.0048) + L1 tx gas (L1 gasPrice 0.553 gwei, ~0.000066 ETH = $0.10), fill ~2 s.
  Fallback: native Base L1StandardBridge `0x3154Cf16ccdb4C6d922629664174b904D80F2C35` (L1 gas only, ~2-3 min; 7-day exit
  counterpart is not used). Base uses ETH for gas, so no separate gas-token acquisition.
- **Base → ETH L1:** Across live quote for 0.01 / 0.02 / 0.035 ETH: relay fee 0.0001401 / ~0.000148 / 0.0001539 ETH
  (~$0.216–$0.238), fill ~6 s; fallback Relay/LI.FI or CEX/Binance deposit if needed. Native Base bridge withdrawal has 7-day
  challenge (rejected for this strategy).
- **All-in bridge/exit budget used:** $0.34 round trip (live quote + L2 tx gas + L1 gas); this is included in every net number.
- **Repatriation of profit:** at day 5 WETH out 0.010166 WETH; unwrap to ETH, bridge ~0.01 ETH via Across to L1 (~$0.22 fee).
  At full harvest ~0.035 WETH; bridge ~$0.24. Net values in §0/§5 are after this.

## 3. Private mempool / front-running

Base is an OP-Stack L2 with a single centralized sequencer and **no public pending-tx mempool**. The exact route for submission is
`forge script ... --rpc-url "$RPC_URL"` against a direct/private Base RPC (own node or provider endpoint in env; no key-bearing
URLs in files). Tested `REDACTED/base` returns chain id 1 (mainnet) — it is not a Base Protect endpoint; no
verified Flashbots/MEV-Blocker builder relay exists for Base. Mitigation: use direct sequencer RPC, execute the 3 donation +
9 stakeBatch transactions back-to-back without public disclosure, and keep each call atomic. What a copycat sees after the
first block is a helper contract with GDA units; they can replicate the free-mint to dilute future reward share (not steal
existing units). Worst case competition halves future flow; the helper's `stakeAndDelegate` calls are still sunk gas/donation.
No signatures/permits/allowances leave the helper; only the owner can call it.

## 4. Flashloan feasibility

- **1) Atomic flashloan of required asset:** **Not feasible and unnecessary.** Required upfront capital is only 0.004855 WETH
  donation + ~0.001352 ETH gas = ~$9.6 (0.019× the $500 budget). More importantly the reward stream accrues over days and
  staked tokens lock `lockDuration=2,592,000s` (30d); a same-block flashloan cannot be repaid from future stream proceeds.
  Fork proof (`test_flash_tf5_unrepayable`): after `stakeAndDelegate`, both `unstake` and `transfer` revert while locked
  (`unstakeOk=false`, `transferOk=false`); Uniswap V3 TF5/WETH pool flash call (`fee=10000`, pool TF5 balance 15.88B,
  WETH 0.011808) reverts when callback cannot repay. Live lenders checked at pin:
  - Aave V3 Base Pool `0xA238Dd80C259a72e81d7e4664a9801593F98d1c5`: WETH aToken `0xD4a0e0b9…` holds **20,981.62 WETH**; premium
    **5 bps** (`FLASHLOAN_PREMIUM_TOTAL=5`). TF5 has no reserve (`getReserveData(TF5)` all zero) so TF5 cannot be flash-borrowed.
  - Balancer V2 Vault `0xBA12222222228d8Fa445958a75a0704d566BF2C8`: WETH balance **20.977 WETH**, flash fee **0%**
    (`getFlashLoanFeePercentage=0`). WETH flash could fund principal but cannot be repaid same tx because reward sale takes days
    and the stToken lock blocks unwinding; exact repayment shortfall = borrowed WETH + 0 fee until stream accrual.
  - Uniswap V3 pools: TF5/WETH fee 10,000 (1%, effective fee amount/(1-fee)=1.0101%); A and C pools same 1%; A WETH 0.029566,
    C WETH 0.008775, TF5 WETH 0.011808. Same non-repayment blocker.
- **2) Acquisition-only flashloan:** borrowing WETH to buy donation tokens is also non-repayable atomically because the
  donation tokens are transferred into the staked clone and locked (depositTimestamp set; unstake/transfer revert). With own
  capital $7.49 it is unnecessary.
- **3) LP/receipt/PT token flashloan:** no receipt/PT token exists for GDA units/stTokens; stTokens have no DEX/lending market;
  not applicable. LP tokens are Uniswap V3 NFTs, not needed.
- **4) Flashloan + collateralized loop:** no lending market accepts stTokens/GDA units as collateral; loops use no leverage and
  need only dust gas.
- **5) Cross-chain / non-atomic substitute:** exploit is inherently non-atomic/time-accruing (unit acquisition now, stream accrual
  3–20 days); own-capital funding (~$10) is the optimal route. No target-chain alternative to the GDA stream.
- **Final determination:** `flashloan_feasible=false`; provider field: none usable/needed (Aave V3 Base WETH 20,981.62 at 5 bps,
  Balancer 20.977 WETH at 0%, Uni V3 1% pools; capital $10 << $500; atomic repayment impossible because stream accrues over days
  and staked tokens lock 30d). `flashloan_fee_usd=0`.

## 5. Minimum capital and loopability

Pinned live state gives each clone 5,000,000,001 GDA units baseline (factory valve 5B + tiny stakers/team) and flow
158.54896 tokens/s. `stakeAndDelegate` mints `amount` stTokens and credits `floor(amount/1e18)` units per call; repeat calls
are unbounded by underlying balance (balance unchanged by self-transfer). For 300 calls/pool (~50% share):
- Donation required from pin: A `16,666,667e18`, B `14,708,871.961524e18` (top-up above existing 1.97M), C
  `16,666,666.301605e18`; bought with **0.004855062873129256 WETH = $7.49** via exactOutputSingle on the 3 pools.
- Gas: deploy 653,052 + buys/transfers 1,649,330 + 900 stake calls 220,081,184 + harvest claim/swap max 3,010,655 + tx base
  ~399,000 = **225.3M gas** at 6,000,000 wei = 0.001352 ETH = **$2.09**; L1 data fee estimated ~$0.01 (Base receipt sample
  l1Fee for 39-byte tx = 4.86e9 wei; deploy 4KB <$0.001); Bridge round trip ~$0.34.
- **Min capital for package:** wrap buffer 0.012 ETH + gas 0.0015 ETH ≈ 0.0135 ETH = **$20.8** (leftover WETH ~0.007 ETH refunded;
  net cash at risk ~$10). Fits $500 easily.
- **Loopability:** unit acquisition loop is 900 calls (3 pools × 3 chunks × 100 calls; chunk size capped for Base 40M gas limit).
  Daily/cumulative reward curve from exact fork tests (`evidence/sim_farm_n300_times.log`, values are net after donation, before
  gas $2.09/bridge $0.34/L1):
  | Elapsed | Gross WETH out | Net after donation | All-in net USD |
  |---:|---:|---:|---:|
  | 4.5 d (108h) | 0.009151 | 0.004296 | $4.19 |
  | 4.875 d (117h) | 0.009912 | 0.005057 | $5.37 |
  | 5 d (120h) | 0.010166 | 0.005311 | **$5.76** |
  | 8 d | 0.016244 | 0.011389 | $16.14 |
  | 12 d | 0.024325 | 0.019470 | $28.61 |
  | 16 d | 0.032033 | 0.027178 | $40.51 |
  | 20 d (480h) | 0.034650 | 0.029795 | **$43.55** |
  Full harvest plateau is 20 d (pool sell-side WETH exhausted). Earliest net≥$5 ≈ **114.7 h (4.78 d) → 2027-01-03T23:10Z**
  from pin 2026-12-30T04:25:58Z. Optimized lower-call variant (100 calls/pool, donation 0.014996 WETH, gas 78.56M = $0.73)
  reaches max net **$44.73** at ~25 days (highest net under budget); we recommend the 300-call plan for earlier maturity.
  Loops = 900 unit-acquisition calls; harvest repeatable daily/at maturity; stop when pool WETH out plateaus or competitor units
  dilute share below target.

## 6. Maximum profit and siblings

- **Max under $500:** `optimized_N100` 100 calls/pool (3×100 calls, share 50%, donation 0.014996 WETH=$23.15, gas $0.73,
  bridge $0.36, L1 $0.01) → **$44.73** all-in over ~25 days. 300-call plan max **$43.55** at 20d. Upper theoretical bound is
  the three pools' live WETH sell-side liquidity 0.0092706 + 0.0118051 + 0.0087673 = **0.029843 WETH (~$46.06)** minus fees/gas.
- **Sibling table (all 449 unbricked vulnerable clones scanned live via factory getPool for 5 DEXes; only 3 pools have
  WETH reserve >0.0005 & price >1e-14):**
  | Target | Chain/address | WETH liquidity | Est. extractable max | Status |
  |---|---|---:|---:|---|
  | Pool A token `0x3eb289…` / clone `0x41f47…` | Base `0x5b8D1d…` | 0.029566 WETH | 0.009271 WETH (~$14.31) | live; needs donation (~$2.6); included |
  | Pool B TF5 / clone `0x24e9FC…` | Base `0x1cF43a…` | 0.011808 WETH | 0.011805 WETH (~$18.23) | live; has 1.97M TF5; included |
  | Pool C token `0x02aa…` / clone `0x169e13…` | Base `0x8334b9…` | 0.008775 WETH | 0.008767 WETH (~$13.53) | live; needs donation; included |
  | Other 446 tokens/449 clones | Base | ≤0.0031 WETH each, mostly price ~2.9e-39 / no exit | <$0.0005 each; aggregate direct spot ~$1.15–$1.91 | not economic; direct drain alone loses after gas/lock |
  | Fixed impl clones (`0x9140…` 3; `0x1a81…` 1) | Base | n/a | 0 | fixed/verified non-vulnerable |
- **What caps total:** WETH sell-side liquidity in the three Uniswap V3 1% pools (0.05015 WETH gross reserves; actual max sell
  0.029843 WETH due tick ranges), 20-day WETH drain time at 50% share, and gas/donation breakeven. All 446 other pools have
  unreachable near-zero token price or no WETH exit; unsampled tokens with value 0 confirmed by live factory scan (445 pools
  found for 449 tokens; 0 multiple pool routes).
- **Overlaps/dupes:** `pocs/INDEX.csv` has only EX-379 Streme; no prior EX-01..EX-223 report mentions Streme/StakedTokenV2/
  stakeAndDelegate (grep all reports). No duplicate GO on same target. Adjacent overlap candidates (EX-400/401 Keys vs EX-51,
  EX-371 vs EX-150) are different protocols/chains and not this target.

## 7. Timing, locks and maturity

- **No external gate** to acquire units (permissionless `stakeAndDelegate` callable immediately; no oracle/keeper/victim).
- **Reward stream** accrues continuously at 158.549 tokens/s per pool; factory has ~5.0–5.06B reward tokens each (~1 year of
  flow remaining). Profit is bounded by pool sell-side WETH (drained at ~20d for the 300-call plan).
- **Donation token lock:** `depositTimestamps` reset to `block.timestamp` on each stake call; `lockDuration=2,592,000s` (30 days)
  for all three clones. Donation tokens (bought for $7.49) are locked until **2027-01-29T04:26Z** if recovery is desired; profit
  itself does not require waiting for unlock (GDA rewards are claimable while stTokens remain locked). No shortening path:
  `reduceLockDuration` only DEFAULT_ADMIN_ROLE, transfer requires sender timestamp expired; no receipt/PT market.
- **Dated calendar (from pin 2026-12-30T04:25:58Z):**
  - T0 Dec 30 04:26Z: execute setup (9 stakeBatch txs + 3 donation txs); gas 2.09 USD, donation WETH 7.49 USD.
  - T+114.7h ~ Jan 3 2027 23:10Z: claim + swap; cumulative all-in net crosses $5.
  - T+5d Jan 4 2027 04:26Z: all-in net ~$5.76.
  - T+20d Jan 19 2027 04:26Z: all-in net ~$43.55 (max plateau for 300-call plan; optimized 100-call plan max $44.73 at ~day 25, Jan 24 2027).
  - T+30d Jan 29 2027 04:26Z: donation stTokens unlocked; optional unstake/sell (by then pools exhausted; no extra WETH).
- **Competition:** anyone can replicate; execute setup first and monitor GDA units/flow. No admin pause on clones.

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract: live impl/clone could be upgraded/paused or another hidden guard | L | M | Verified impl `0x39eFc`/clones immutable EIP-1167 code hashes at pin; no admin pause in code; fresh fork tests pass 7/7 | low |
| Smart contract: GDA/StakedToken accounting/vault admin fix by protocol | L | M | Factory has no manager control over existing clone code; re-run preflight; harvest quickly | low |
| Market: Uniswap V3 1% pools shallow (WETH 0.0296/0.0118/0.0088); selling rewards moves price; exact curves used | M | M | Fork-measured curves; cap harvest at plateau; sell claims incrementally with minOut; don't assume spot value | medium (max WETH capped $46) |
| Competition/dilution: copycats or existing stakers add GDA units during 20d stream | M | M | First-mover setup in one burst; monitor totalUnits; share stays >0; worst case slower/lower but locked gas small | medium |
| Execution/gas/RPC: Base gas spike, tx failure, nonce/order | M | L | 40M-block chunking (100 calls ~25M gas); gas 0.006 gwei; retry/preflight; total gas only $2.09; owner-only helper | low |
| MEV/front-running: no public mempool on Base; copycats observe blocks | M | L | Direct RPC, rapid sequential setup, owner-only helper; copycats cannot steal existing units | low |
| Bridge/funding: Across quote/fill failure or L1 gas spike | L | L | Across live quote 2-6s; fallback native portal/CEX; only $10-20 at risk; $0.34 budget | low |
| Regulatory/legal: token is permissionless launchpad reward token; no KYC/allowlist | L | L | Self-custody, small size, no securities offering; consult counsel if fiat off-ramp | low |
| Counterparty/admin: Streme vault admin can change allocations only; no control over staked clones/GDA stream | L | L | Confirmed owner roles not in exploit path; LETS admin takeover zero value | low |
| Token behavior: SuperToken exact transfers; reward tokens standard ERC20; no fee-on-transfer; decimals 18 per clone | L | L | Verified 3 tokens decimals 18 code hash `0x530c3c7c…`; no rebasing/hook in tested path | low |
| Lock/maturity: donation tokens locked 30d; stream accrues over 20d; no early unlock | H | L | Donation only $7.49; profit claimable while locked; early $5 at 4.8d; capital < $500 | medium (time) |

**Worst-case loss:** total outlay = gas (~$2.09) + donation WETH ($7.49) + bridge/funding (~$0.34) + helper setup; if exploit
fails before any rewards, donation tokens are locked 30d but recoverable via `unstake` after lock, so max immediate loss ~$2.4
gas/bridge; if both JS/contract fail or pool drained by copycat, mark donation as lost → **~$9.9 worst-case**; plus opportunity
cost of 30d lock. No leverage/flashloan; no approval to third parties; owner-only helper.

## 9. Execution package

Files: `broadcast/README.md`, `broadcast/run.sh`, `broadcast/submit.sh`, `broadcast/foundry.toml`,
`broadcast/src/StremeFarmer.sol`, `broadcast/script/StremeExecute.s.sol`, `broadcast/unsigned_tx.json`,
`broadcast/lib/forge-std/` (vendored, unlisted). Evidence: see §11.

Exact commands:
```bash
cd execution-campaign/reports/EX-379-streme-stakeanddelegate-selfcall/broadcast
export RPC_URL="https://mainnet.base.org"
bash run.sh                                   # DRY-RUN setup: chain check, live donations, full fork simulation
# after review (env key only):
CONFIRM_BROADCAST=YES PHASE=setup bash submit.sh
# after >=4.8 days (save helper address from setup output):
export FARMER_ADDRESS="0x<deployed StremeFarmer>"
export MIN_OUT_WETH_WEI="0"                  # set guard for real trades
CONFIRM_BROADCAST=YES PHASE=harvest bash submit.sh
```
Env names only: `RPC_URL`, `PRIVATE_KEY`, `PHASE`, `FARMER_ADDRESS`, `MIN_OUT_WETH_WEI`, `WRAP_ETH_WEI`,
`CONFIRM_BROADCAST`, `SIM_SENDER`. Preflight checks chain id 8453, verifies clone constants (`stakeableToken`,
`unitDecimals=18`, `lockDuration=2592000`), sender balance; abort if wrong chain/missing env or `FARMER_ADDRESS` lacks code.
Expected output: see README; setup dry-run ran on Base fork at pin/tip (`evidence/broadcast_setup_dryrun.log`) and found
donations A 16,666,667e18 / B 14,708,871.9615e18 / C 16,666,666.3016e18. Harvest sends all proceeds as WETH to owner.
Private-mempool route: direct Base sequencer RPC in `RPC_URL`; no verified private relay (see §3). Rollback/exit: helper owner
can `refundWeth()`/`unwrapAll()`; if stake calls partially fail, don't resend blindly; if harvest fails, rewards remain accrued
in GDA for later claim; worst-case loss above.

## 10. Verdict and reasoning

**GO — `maturity_gated`.** Live at Base block 77071914: 468 vulnerable clones, 449 unbricked; permissionless free-mint gives
unlimited GDA units for gas. The three top pools have live reward streams and reachable WETH exit curves; 300 calls/pool
(900 calls total) requires only $7.49 donation + $2.09 gas and yields **all-in net $5.76 at day 5**, crossing $5 at ~4.78 days
(2027-01-03T23:10Z), and **$43.55 max at ~20 days**. Optimized 100-call/pool plan reaches **$44.73** max under the $500 budget
at ~25 days. Min capital ~$21 gross (<$500). Confidence HIGH: live state, code hashes, fork tests (7/7 including 100-call
batch, real swap exits, flash unrepayable proof, vault takeover) all match; only market/competition/time remain as risks.
Dossier's headline was directionally right but its corrected spot valuation and reward-economics numbers were wrong by ~133x
because it used reserve ratio rather than Uniswap V3 price and ignored unit-farming; this report uses live sqrtPrice + fork exits.
If the protocol somehow paused/replaced clones, or GDA flow/factory reward balances were zeroed, verdict flips to NO-GO.

## 11. Evidence index

- `evidence/pin.json` — Base block 77071914 header/timestamp/hash/gas price.
- `evidence/code_hashes.json` — live bytecodes/sizes/keccak for impls, factory, clones, vault admin, pools, oracles.
- `evidence/vuln_clones_live_scan.json` — 472-clone live scan (code, token, units, lock, underlying balance).
- `evidence/factory_live.json` — factory implementations, valveUnits for all tokens.
- `evidence/reward_streams_live.json` — 449 live GDA units/flow/reward balances.
- `evidence/live_reads.json` — top clone/GDA/pool/oracle raw reads.
- `evidence/vault_admin_live.json` — takeover simulation and LETS allocation/claimable/balance reads.
- `evidence/live_pools_all.json` — all 445 discovered pools across Uni V3/V2/Aerodrome/Pancake V3 with live balances/slot0.
- `evidence/flashloan_providers_live.json` — Aave/Balancer/Uni V3 flash liquidity/fee live reads.
- `evidence/bridge_quotes_across.json` — live Across ETH↔Base quotes.
- `evidence/fork_tests_fresh.log` — 7/7 Foundry fork tests at block 77071914 (exploit, drain+real swap, batch gas, 100-call reward, flash unrepayable, vault takeover, negative control).
- `evidence/sim_farm_n300_times.log` — full end-to-end 300-call plan cumulative WETH curve at 108…480h.
- `evidence/broadcast_setup_dryrun.log` — broadcast package dry-run (no signing).
- `evidence/calculations.json` — all arithmetic, curves, costs, reconciliation.
- `evidence/dossier_reconciliation.json` — structured dossier differences (also in §1).
