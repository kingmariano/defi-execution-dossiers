# EX-374 — Reppo 1-wei external seeder capture — Base

**Verdict:** GO · **Category:** maturity_gated
**Confidence:** MEDIUM · **State checked at:** 2026-12-30T05:25:02Z / Base block 77,089,636 (hash `0xa4a0fd45d6358654e333f4f8ce590c545cbea273577f022e7c9e7fd7e494c637`)
**Dossier:** `extractables/conditional/EX-374-reppo-seeder-jit.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

`PodManagerV2.seedREPPOEmissionsExternal(subnetId,amount)` is permissionless for non-owners and has no minimum amount, so 1 wei REPPO makes the caller the sole external seeder for the current epoch; after rollover `SubnetManager.claimReppoEarnings` / `claimPrimaryTokenEarnings` pays that seeder 50% of epoch access-fee earnings. The bug is live and fork-proven at Base block **77,089,636**: seeding subnets 13,17,18,21,22 in epoch 201 (ends **2026-12-30T13:26:01Z**, 28,859 s after pin) yields **175.5 REPPO + 780 EXY + 1,950 LBM**, which live exits convert to **3.187529 USDC**. Single-epoch net after funding, gas and bridge costs is only **~$2.89** (<$5), correcting the dossier's one-epoch conclusion. However the mechanism is a live, permissionless, low-cost **repeatable epoch stream**: conservative historical capturable flow (last 49 epochs, zero-external-seeding filter) is $0.1748 gross/epoch vs ~$0.0119 expected cost/epoch, so cumulative expected net crosses **$5.01 at epoch 214 claim = 2027-01-25T13:26:01Z (26.33 days)**. Minimum capital is **$0.40** (0.0002 ETH bridge deposit + source L1 gas quote). Primary GO conclusion is cumulative at maturity; confidence MEDIUM because future access fees are organic/discretionary and the 1-wei share can be diluted by a copycat before epoch end.

## 1. Dossier re-derivation against live state

**Protocol / chain / addresses (Base chain 8453):**
- `SubnetManager` proxy `0x2629A8083065938B533b117704935D727270eE7A`, impl `0xeAd1A577B02829b7F634aD7eE30Fbbc2CDF7e478` (proxy 1,033 B, impl 20,788 B).
- `PodManagerV2` proxy `0x5C563f853eb4db33005A5C1aD9290e8560254A80`, impl `0x474d4f03dac62C9444610ba0a2325bFb4cA57D9A` (proxy 1,033 B, impl 23,576 B).
- `VeReppo` proxy `0x0EFBE19Cb7B07D934D01990a8989E9CaA98b9009`, impl `0x0Ace0E652aDD81C8907E4AE8Fd07aDbDec1bF988` (proxy 1,033 B, impl 24,285 B).
- `REPPO` token `0xFf8104251E7761163faC3211eF5583FB3F8583d6` (45 B EIP-1167 clone of `AgentTokenV2` `0x7BaB5D2e3EbdE7293888B3f4c022aAAAD88Ae2db`, 13,528 B); 18 decimals, totalSupply 1,000,000,000e18.
- Primary tokens: EXY `0xA35Cd1e7e0411986FDfb1E4E0f76741DaF66b075` (EXYLOS), LBM `0x15B15FA54b629C634958E8BD639b2fc8af654974` (Litebeam), RELY `0xfc28f881426a2931ec01b7392fe7bd87de220222` (subnet 27).
- Raw reads: `evidence/live_state_base_77089636.json` (344 reads) and `evidence/read_live_state.py`.

**Bug path in deployed source (Sourcify v2 sources in dossier artifacts, re-read):**
- `PodManagerV2.seedREPPOEmissionsExternal` (lines 566-587): requires valid subnet, rejects subnet owner (`SubnetOwnerCannotSeedExternally`), requires `getSeedingEnabled(subnetId)`, then `safeTransferFrom(msg.sender, address(this), amount)`, increments `subnetREPPOSeedingBalance`, and credits `epochs[currentEpoch].subnets[subnetId].totalExternalReppoSeedings` and `externalReppoSeeders[msg.sender] += amount`. **No amount floor, no lockup, no per-epoch cap.**
- `SubnetManager.claimReppoEarnings` / `claimPrimaryTokenEarnings` (lines 350-456): require `epoch < currentEpoch`; compute `seedersShare = epochEarnings * seederFeeShare / 100`, `ownerShare = epochEarnings - seedersShare`; non-owner caller with `callerSeedings > 0 && totalSeedings > 0` gets `seedersShare * callerSeedings / totalSeedings`; owner with `totalSeedings == 0` also gets `seedersShare` (100% total).
- `VeReppo.currentEpoch()` is time-based; `epochLength() = 172800` s (2 days); at pin `currentEpoch = 201`, `epochEnd(201) = 1798637161` = **2026-12-30T13:26:01Z** (epoch 202 ends 172,800 s later at 1,798,809,961 = 2027-01-01T13:26:01Z).)
- `SubnetManager` owner = `0x7aD1d65f005EB3366A6B55cF65E0E49119232fc4`; `getTaxRate() = 22`.

**Live state at fresh pin block 77,089,636 (timestamp 1798608302):**
- Valid subnets enumerated 1..80: `[1,5,7,10,13,17,18,21,22,23,24,25,27,28]`.
- Seeding enabled: `[10,13,17,18,21,22,23,24,25]`; subnets 27/28/1/5/7 disabled.
- Epoch 201 `totalExternalReppoSeedings == 0` on all 5 target subnets; pending earnings unchanged vs dossier pin block 76,529,727:
  - subnet 13: 78 REPPO, seederFeeShare 50; subnet 17: 78 REPPO, 50; subnet 18: 195 REPPO, 50; subnet 21: 1,560 EXY, 50; subnet 22: 3,900 LBM, 50.
  - subnet 27: 780 RELY, but `seedingEnabled = false` -> `seedREPPOEmissionsExternal(27,...)` reverts `ExternalSeedingDisabledForSubnet`; not capturable.
  - enabled subnets 10,23,24,25 have 0 epoch-201 earnings.
- Balances: `SubnetManager` holds 71,693.066784116186623871 REPPO, **23,160 EXY** and **11,700 LBM** (enough for both owner and seeder shares); `PodManagerV2` holds 39,211.539624705564564227 REPPO; `VeReppo` holds 149,864,017.572004372251496247 REPPO.
- Target contract code sizes/hashes unchanged vs dossier: SM impl 20,788 B / hash `0xbec7...ffcc`; PM impl 23,576 B / `0x5625...437e`; VE impl 24,285 B / `0x6771...d86f810`; REPPO clone 45 B / `0x067a...6596`. No pause/guard found; role-gated setters only (`setSeedingEnabled`, `setSeederFeeShare`, `setTaxRate` via SUBNET_ADMIN_ROLE).

**Dossier-vs-live difference table:**
| Item | Dossier (block 76,529,727) | Live (block 77,089,636) | Difference / reconciliation |
|---|---|---|---|
| Pinned timestamp | timestamp not stated; epoch 201 end 1,798,637,161 | block timestamp 1,798,608,302; epoch 201 end identical 1,798,637,161 | same epoch, 8.02 h left at live pin |
| Epoch-201 pending earnings | 78/78/195 REPPO; 1560 EXY; 3900 LBM | identical | no new access fees accrued between pins; state still live |
| SM primary-token balances | stated "780 EXY + 1,950 LBM to be paid on claims" | **23,160 EXY + 11,700 LBM** | dossier understated SM balances by counting only attacker half; enough to pay both shares; not a blocker |
| EXY/LBM valuation | "no reliable mark; left out of USD floor" | EXY has Aerodrome EXY/WETH pool 0.0826 WETH / 323,137 EXY; LBM has UniV2 LBM/USDC pool 0.02806 USDC | live exits exist: 780 EXY -> 0.311503 USDC; 1950 LBM -> 0.018815 USDC; total +$0.330 |
| REPPO valuation | DefiLlama mark 0.01691 -> $2.97 | fork exit 175.5 REPPO -> 2.857211 USDC (net of 0.3% pool fee/slippage) | live realized REPPO leg $2.857 |
| One-epoch cost | "5 wei REPPO + gas, well under $0.01" | acquisition 0.000001 ETH=$0.00157; exploit gas ~$0.0285; funding quote $0.1094; bridge-out ~$0.155 | dossier omitted bridge/funding and gas aggregation; single-epoch net $2.89 not $2.97 |
| Repeatability | "repeats every epoch" | historical epochs 1-201: 50 active capturable epochs (24.9%), long dry spells (e.g. 152-162 zero, 185-200 zero) | stream is sporadic, not guaranteed every epoch; cumulative projection needed |
| Robinhood Chain sibling | "only live subnet had getSeedingEnabled(1)==false" | RH SM `0xDAd7...`: subnets 2 (PONS, share 100%) and 3 (WOOD, share 20%) are seeding-enabled, but epoch 201 and 190-201 earnings are 0; historical epochs 129/139 old unclaimed balances cannot be seeded retroactively | dossier note outdated; no current RH extraction; monitor sibling |

**Is the bug still present / reachable?** Yes: fork test at block 77,089,636 passed `test_freshExploitAndExit` (log `evidence/fork_reppo_fresh.log`; source `evidence/fork_ReppoFresh.t.sol`) by seeding [13,17,18,21,22] with 1 wei, warping to epochEnd+1, claiming all five, and swapping to **3,187,529 USDC**. No role needed, no pause.

## 2. Cross-chain funding and repatriation (ETH treasury)

- **Ethereum -> Base (funding):** Relay quote captured at pin (`evidence/bridge_quotes_reppo.json`): 0.0002 ETH -> **0.000186944315257476 ETH** on Base; tx to Relay depository `0x4cd00e387622c35bddb9b4c962c136462338bc31` on Ethereum; relayer fee 0.0000130557 ETH = **$0.0205**; source Ethereum gas quote `fees.gas` = 0.0000569247 ETH = **$0.08938** (quote maxFee 1.755 gwei / 32,433 gas; live network base fee 0.7945 gwei, so conservative). Capex outlay = 0.0002 ETH ($0.3147) + source gas ($0.0894) = **$0.4041** min for this route. Fallback canonical Base bridge: Ethereum L1StandardBridge `0x3154Cf16ccdb4C6d922629664174b904d80F2C35` -> Base L2StandardBridge predeploy `0x4200000000000000000000000000000000000010`; deposit minutes, withdrawal 7-day challenge + L1 claim; gas-only but deposit gas higher (~$0.1+).
- **Gas token acquisition:** Base native ETH; same Relay deposit supplies ETH for gas and the 0.000001 ETH WETH deposit used to buy REPPO dust; WETH predeploy `0x4200000000000000000000000000000000000006`.
- **Base -> Ethereum (profit repatriation):** accumulate USDC on Base from token swaps. Across live quote at pin: 5 USDC -> 4.846045 USDC (fee 0.153955 USDC; minDeposit 0.614 USDC; 7 s), 5.5 USDC -> 5.345996 USDC (fee 0.154004), 12 USDC -> 11.85152 USDC (fee 0.14848), 15 USDC -> 14.851167 USDC (fee 0.148833). At $5.5 scale fee ~$0.154. Alternative: swap USDC->ETH via Uniswap V3 WETH/USDC fee 500 then Relay ETH Base->Ethereum: 0.0032 ETH -> 0.00315352 ETH (fee $0.073), 0.005 ETH -> 0.00494468 ETH (fee ~$0.087); lower fixed cost at $5-12. Canonical Base withdrawal (L2StandardBridge -> L1, 7-day challenge) is fallback only.
- **Net repatriated:** single epoch now: Base assets $3.451641 - Across fee ~$0.155 - initial outlay $0.404112 = **$2.8925 net** (<$5). Projected maturity epoch 214: cumulative Base assets ~$5.5705 - fee $0.155 - outlay $0.4041 = **$5.011 net**.

## 3. Private mempool / front-running

Base is an OP-Stack L2 with a single Coinbase sequencer and **no public pending-tx mempool**; public RPCs do not expose a pending txpool. Flashbots Protect and MEV Blocker are Ethereum-mainnet-only; no canonical private relay for Base is verified. Submit through the official Base sequencer RPC `https://mainnet.base.org` or a private/own Base RPC set as `RPC_URL` (optional `https://base.merkle.io` was rate-limited at pin; treat as optional/UNVERIFIED). Ordering by sequencer priority fee.
**Copycat/dilution:** the 1-wei seeder payoff is `seedersShare * yourSeedings / totalSeedings`. Once one seed tx lands, any observer can call `seedREPPOEmissionsExternal(sid, 1e18)` (1 REPPO = $0.016) in the next block and take ~99.9999999999999999% of that subnet's seeder share. Mitigation: seed in the **final block/second before epochEnd(201) = 13:26:01Z**, do not disclose the wallet/package before execution, use a direct/private RPC, and simulate first. Copycat cannot steal principal because only 5 wei REPPO is committed; worst-case loss is gas (~$0.008/epoch) and funding fees (~$0.11), bounded by min capital ~$0.40. Historical scan shows zero external seeders in epochs 145-201, so current competition is absent but not guaranteed.

## 4. Flashloan feasibility (all hypotheses tested)

Evidence: `evidence/flashloan_lenders.json`, `evidence/live_state_base_77089636.json`.
1. **Atomic flashloan of required asset (REPPO, 5 wei):** Aave V3 Base Pool `0xA238Dd80C259a72e81d7e4664a9801593F98d1c5`: REPPO not listed (`getReserveTokensAddresses(REPPO)` reverts), pool REPPO balance 0; Balancer V2 Vault `0xBA12222222228d8Ba445958a75a0704d566BF2C8` REPPO balance **0**; Morpho Blue `0xBBBBBbbBBb9cC5e90e3b3Af64bdAF62C37EEFFCb` REPPO balance **0**. Uniswap V3 REPPO/USDC pool `0xdf7470b0Fc66F216aD687416958C115e72AaD1fb` (fee 3000=0.30%) holds **10,784,218.557086 REPPO** and 95,556.45 USDC; could flash 5 wei with ceil fee `ceil(5*3000/1e6)=1 wei` (repay 6 wei) but a flash loan cannot span the two-block epoch rollover (claim requires `epoch < currentEpoch`), and seeding spends all 5 wei so the caller still needs own REPPO to cover repayment. **Impossible atomically for the exploit; pointless for seed tx.**
2. **Acquisition-only flashloan:** borrow WETH/USDC, swap to REPPO, seed 5 wei, sell leftover, repay in one callback. Exact capital if done directly: buy 0.094283661 REPPO for 1e12 wei ETH = **$0.001574** (fork); leftover sale recovers ~$0.001572 less 0.3-1% pool fee; callback contract/gas exceeds this dust. Feasible only with extra contract, economically pointless. **Unnecessary.**
3. **LP/receipt/PT token flashloan:** no LP/receipt/PT token is required; veREPPO vote-escrow token is not needed. **Not applicable.**
4. **Flashloan + collateralized loop:** no collateral/debt loop exists or helps; any loop adds fee without increasing seeder share. **Not applicable.**
5. **Cross-chain / non-atomic:** atomic is impossible because `VeReppo.currentEpoch()` depends on `block.timestamp`; `epochLength=172800`, epoch 201 ends 2026-12-30T13:26:01Z (28,859 s after pin), and claim requires epoch < currentEpoch. Best non-atomic funding: own ETH treasury bridged via Relay (0.0002 ETH, $0.109 total quote) or canonical Base bridge; swap 0.000001 ETH to REPPO on Uniswap V3 WETH/REPPO fee 10000 pool `0x2EF682...` (fork succeeded). Min capital $0.404.
6. **Final determination:** **unnecessary** (capital is dust: 5 wei REPPO ~$8.1e-20 + ~$0.0285 gas; funding fee $0.11) and atomic impossible via epoch gate. `verdict.json`: `flashloan_feasible=false`, `flashloan_provider` names Uniswap V3 as only REPPO lender but atomicity blocked, `flashloan_fee_usd=0`.

## 5. Minimum capital and loopability

- **All-in minimum:** cap = 0.0002 ETH deposit ($0.31473) + source L1 gas quote ($0.08938) = **$0.4041**; token acquisition uses 0.000001 ETH from deposited ETH ($0.00157); exploit gas ~$0.0285; final bridge fee ~$0.155. Well under **$500** budget. No principal lock beyond 5 wei REPPO.
- **Loopability:** yes, once per 2-day epoch. Seed 5 target subnets with 1 wei any time before epochEnd; claim after rollover; sell tokens to USDC; keep USDC on Base and compound/re-seed next epoch. Binding constraints: (a) organic access fees are discretionary, (b) copycat can dilute by seeding more, (c) admin can disable seeding/change share, (d) gas/funding fixed cost.
- **Cumulative curve** (conservative base case: last-49 epochs 152-200, zero-external-seeding filter, gross $0.17484/epoch, cost $0.00807 seed + 0.2488*$0.01520 active = $0.01185/epoch, net $0.16299/epoch):
  - Current epoch 201 claim 2026-12-30T13:26:01Z: net **$2.89** (after $0.155 bridge-out).
  - +1 epoch 202 (2027-01-01T13:26:01Z): $3.06; +5 epochs 206 (2027-01-09): $3.76; +9 epochs 210 (2027-01-17): $4.36; +12 epochs 213 (2027-01-23): $4.89; **+13 epochs 214 (2027-01-25T13:26:01Z): $5.01**; +14 epochs 215 (2027-01-27): $5.18.
  - **Maturity date:** 2027-01-25T13:26:01Z, `maturity_days=26.334` from pin. Earliest conditional crossing: epoch 202 claim 2027-01-01T13:26:01Z if epoch 202 accrues >= ~$1.90 capturable (~111 REPPO or equivalent); not guaranteed. Long-run historical replay max (201 epochs) net **$149.60** (`max_profit_usd`).
  - **Stop condition:** if 30 consecutive epochs (60 days) pass with zero capturable earnings, stop (cost ~$0.24 gas) and accept $2.89 or lower; do not bridge until cumulative target reached. Decay: last-50 average $0.2351/epoch vs all-201 $0.7581/epoch; we use the lower recent rate.
  - **Losing scenario:** all future epochs zero -> only current $2.89 (<$5); worst-case out-of-pocket gas/funding ~$0.14 plus optional $0.24 seeding over 60 days; no token principal at risk.

## 6. Maximum profit and siblings

**Maximum extractable at current state:** epoch-201 claims are fixed at 175.5 REPPO + 780 EXY + 1,950 LBM. Fork exits realize **$3.187529** (REPPO $2.857211 + EXY $0.311503 + LBM $0.018815); acquisition cost $0.001574; total gross ~$3.186. Cannot capture subnet 27's 780 RELY (seeding disabled) or zero-earning enabled subnets. Sizing is not optimizable: share is 100% of seeder share regardless of seed amount >0, and seeding with 1 wei is optimal (extra REPPO would be a permanent donation). Long-run historical replay cap = **$149.60 net** over 201 epochs.

| Sibling / target | Chain | Address | TVL / liquidity | Estimated extractable | Status / evidence |
|---|---|---|---|---|---|
| Reppo SubnetManager/PodManager current | Base | SM `0x2629...eE7A`, PM `0x5C56...4A80` | SM holds 71,693 REPPO + 23,160 EXY + 11,700 LBM; REPPO/USDC V3 pool 10.78M REPPO/$95.6k USDC | Current epoch $3.19 gross / $2.89 net; stream $149.60 historical replay | LIVE, fork-proven; this package |
| Reppo subnets 10,23,24,25 | Base | same SM/PM | enabled but 0 epoch-201 earnings | $0 now | enabled zero-earning siblings |
| Reppo subnet 27 (RELY) | Base | same SM/PM | 780 RELY epoch-201 earnings; seedingEnabled=false | $0 | `seedREPPOEmissionsExternal` reverts `ExternalSeedingDisabledForSubnet` |
| Reppo RH `SubnetManagerRBV1` | Robinhood Chain 4663 | SM `0xDAd723...15aa`, PM `0xeAd1...e478` | subnets 2 PONS & 3 WOOD seeding-enabled (shares 100%/20%); epoch 190-201 earnings 0; old unclaimed 1,404 PONS/WOOD from epochs 129/139 | $0 current | historical unclaimed cannot be seeded retroactively; monitor sibling |
| Other Reppo deployments | — | — | lineage only Base + Robinhood | $0 | no other chain/deployment found |

**Duplicate/overlap check:** `pocs/INDEX.csv` (416 dossiers) has only EX-374 for Reppo; all existing execution-campaign reports (322 verdict.json scanned) contain no Reppo target; overlap candidates EX-51/EX-400/EX-401 (fan.fun) and EX-371/EX-150 (Poolz) are unrelated. No duplicate GO.

## 7. Timing, locks and maturity

- **Gate:** epoch rollover at `epochEnd(201)=1,798,637,161` = **2026-12-30T13:26:01Z**. Seeding must land before this timestamp; claims require `epoch < currentEpoch`. Gate is time-based only; cannot be manufactured or advanced by any permissionless transaction (VeReppo uses block.timestamp, no poke function needed beyond next block). Attacker can only be first by seeding before end and claiming at/after first block past end.
- **Locks >24h:** first claim is 8.0 h after pin (same day), not >24h; however cumulative net-$5 maturity requires 13 repeat epochs and lands **2027-01-25T13:26:01Z** (26.33 days). No bypass to shorten maturity: cannot retroactively seed old epochs, cannot force future access fees profitably (paying access fee yourself returns at most 50% of net after tax = ~39% of fee, a loss), cannot claim more than 50% seeder share. Secondary markets don't exist for seeder claims.
- **Dated execution calendar (UTC):**
  - 2026-12-30 05:25 — pin/preflight; wallet funded with 0.0002 ETH via Relay (~1 min).
  - 2026-12-30 05:30-13:25:50 — acquire REPPO dust and execute `seed` on 13/17/18/21/22 (ideal: final seconds before end to minimize copycat window); deadline **13:26:01**.
  - 2026-12-30 13:26:01 — epoch 202 starts; execute `claim` (epoch 201) and swaps; realize ~3.1875 USDC + leftover Base ETH, net ~$2.89.
  - 2026-12-30 to 2027-01-25 — every 2 days at 13:26:01Z: `seed` before end, `claim` after rollover; accumulate USDC on Base (do not bridge each epoch; fixed bridge fee would consume ~$0.15 each time).
  - 2027-01-25 13:26:01 — epoch 214 rollover/claim; cumulative expected net crosses $5.01; bridge accumulated USDC via Across (~7 s, ~$0.15) or swap to ETH+Relay.
  - If no earnings occur for 30 consecutive epochs (stop 2027-03-25), stop.

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract: admin disables seeding, changes seederFeeShare/tax, or subnets migrate/upgrade | M | H | Preflight chain/code sizes/hashes and `getSeedingEnabled/getSeederFeeShare` each epoch; abort if changed; only 5 wei + gas at risk | Future claim could zero out; current epoch verified |
| Market: REPPO/EXY/LBM price or exit liquidity falls | M | L | Sell immediately on claim; tiny size ($3.19) vs $95.6k USDC/$127 WETH pools; EXY/LBM exits shallow (~$0.33 total) so treat as dust | $0.1-0.3 slippage; margin to $5 depends on projection |
| Execution: wrong epoch/timestamp, RPC failure, insufficient REPPO, tx dropped | M | L | run.sh checks epochEnd, chain id, balances, seedingEnabled, external seedings; forge/cast simulation; private RPC; retry | gas loss <$0.01/tx |
| MEV/copycat: observer seeds >1 wei before epoch closes and dilutes share | M | H | Seed in final seconds before epochEnd, private/own RPC, do not disclose wallet; if diluted abort further spend | Could lose epoch share (gas only); historical zero competitors |
| Bridge: Relay/Across outage, fee spike, quote drift, destination delivery failure | M | M | Live quotes; tiny amounts; fallback canonical Base bridge (7d) or swap to USDC then Across; re-quote at maturity | Fee variance ~$0.05-0.15; token remains on Base if bridge fails |
| Regulatory/legal: permissionless fee-share exploitation, jurisdiction/sanctions | L | L | On-chain permissionless contract, no KYC; self-custody; confirm local law | Reputational/legal jurisdiction dependent |
| Counterparty/admin: SubnetManager owner `0x7aD1...` or governance reserve upgrade | L | M | Contracts are upgradeable proxies (impl codehash monitored); owner cannot pause/withdraw user funds per source; preflight + claim immediately after rollover | Admin could upgrade if compromised; low likelihood |
| Token behavior: REPPO is EIP-1167 clone; EXY/LBM standard clones could restrict transfers or be upgraded | L | L | Fork proved transfer/approve/swap works for all three; preflight token code sizes; sell immediately | If transfer paused after claim, tokens stuck (dust) |
| Time-accruing assumption: future access fees may never recur | M | H | Historical data + stop-loss after 30 dry epochs; current epoch $2.89 is still a positive floor if funded; report distinguishes realized vs projected | GO at maturity is projection; single-epoch net is below $5 |

**Worst-case loss:** total outlay ~$0.404 (0.0002 ETH + L1 gas) plus optional seeding gas ~$0.24 over 60 days; ETH/USDC remains recoverable/sellable, so realistic worst-case loss ~$0.15-0.40 excluding time. No token principal besides 5 wei REPPO; no leverage or bridge lock (fast bridge only; canonical 7d fallback if chosen could delay but not lose).

## 9. Execution package

Files under `broadcast/`:
- `script/ReppoExecute.s.sol` — Foundry script with `preflight()` (view), `seed()` (reads `PRIVATE_KEY`, starts broadcast, buys dust REPPO if needed via WETH/V3 fee10000, approves PodManager, seeds 5 subnets 1 wei each), `claim()` (requires rollover and seed contributions, claims 5, sells REPPO/EXY/LBM to USDC). No secrets; key only from env at runtime.
- `run.sh` — bash preflight (chain 8453, proxy code sizes 1033, epoch/epochEnd, seedingEnabled/seederShare/externalSeedings) + Forge preflight; default **DRY-RUN**, no broadcast. Broadcast subcommand requires `CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX374_RISK` + `PRIVATE_KEY` + `RPC_URL`; abort conditions enforced (epoch ended before seed, epoch not ended before claim, external seeder present, chain/code changed).
- `submit.sh` — wrapper requiring explicit confirmation, key and RPC env and `seed|claim` arg.
- `tx_unsigned.json` — unsigned seed/claim calldata template (no keys, placeholder sender).
- `README.md` — exact copy-paste commands, addresses, expected outputs, explorer links, abort conditions, private-mempool route, bridge instructions, rollback/exit plan.
- `foundry.toml` — solc 0.8.28; out/cache in `/tmp/ex374-broadcast-*` so no build artifacts in output.

**Simulation/fork evidence:** `evidence/fork_ReppoFresh.t.sol` + `evidence/fork_reppo_fresh.log` (Base fork block 77,089,636, `test_freshExploitAndExit` PASS gas 2,830,781; outputs: reppo_gain 175.5e18, exy_gain 780e18, lbm_gain 1950e18, usdc_final 3,187,529). Dry run preflight `evidence/dryrun_preflight.log`.
**Private-mempool submission command:** set `RPC_URL` to direct/private Base RPC then `CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX374_RISK PRIVATE_KEY="$PRIVATE_KEY" ./run.sh broadcast seed` (or `bash submit.sh seed`); no public-mempool submission recommended during final-minute seeding.
**Rollback/exit:** if some seed txs fail, seeded subnets remain claimable individually; if claim on a subnet reverts because zero earnings/already claimed, other subnets remain claimable; tokens/ETH stay in your wallet; USDC can be held or bridged later. No approvals left to third parties beyond standard router approvals (can revoke via `approve(router,0)` if desired).

## 10. Verdict and reasoning

**GO — `maturity_gated` (confidence MEDIUM).** The bug is live, unprivileged, and fork-proven at Base block 77,089,636; current epoch 201 is still open (ends 2026-12-30T13:26:01Z) with zero external seeders and $3.19 of realizable claims. Single-epoch net is **$2.89** after live bridge/gas costs — below $5 — but this is exactly a permissionless repeatable epoch stream: with 1 wei per subnet per epoch ($0.0081/epoch seed cost) and conservative recent capturable flow ($0.1748 gross/epoch, 50/201 active epochs, last-50 $11.75 gross), cumulative expected net crosses **$5.01 at epoch 214 claim = 2027-01-25T13:26:01Z** (26.33 days). Capital is **$0.40**, far below $500. Why not NO-GO: the stream is live, permissionless, repeatable, and historically profitable; a one-epoch-only test would repeat the wave-3 false-negative error. Why MEDIUM not HIGH: future access fees are discretionary and the 1-wei seeder position is copycat-dilutable unless seeded in the final block before epochEnd. What would change the verdict: if at execution time any target subnet has a non-zero external seeding or seeding is disabled, abort (current epoch still possible only if you are sole seeder); if 30 consecutive dry epochs pass, stop and downgrade to single-epoch value (<$5); if REPPO/admin contract code changes, abort. Confidence in current state/code/economics: HIGH; confidence in forward maturity date: MEDIUM.

## 11. Evidence index

All reads are public RPC/read-only; no keys or key-bearing URLs. Pin: Base block 77,089,636 hash `0xa4a0fd45...c637` timestamp 1798608302.
- `evidence/live_state_base_77089636.json` — raw calls/results for chain id, block, code sizes/hashes, epoch/epochEnd, 80 validSubnet checks, 14 subnets metadata/earnings/external seedings, token metadata/balances, pool states, lender balances, gas oracle/L1 fee.
- `evidence/read_live_state.py` — reproducible raw reader.
- `evidence/historical_epochs_1_201.json` — nonzero earnings + nonzero external seedings per subnet/epoch (84 + 21 entries), scan notes; full earnings scan at block 77,066,906, external seedings at 77,089,636; epoch 201 values revalidated at 77,089,636.
- `evidence/fork_ReppoFresh.t.sol` and `evidence/fork_reppo_fresh.log` — fork at 77,089,636 with real Uniswap V3/Aerodrome/UniV2 exits; PASS exact USDC 3.187529.
- `evidence/calculations.json`, `evidence/calculations.md` — full arithmetic, historical cumulative curve, cost model, maturity projection.
- `evidence/flashloan_lenders.json` — Aave/Balancer/Morpho/Uniswap V3 REPPO balances, interface revert, exact fee/repayment math and hypotheses 1-6.
- `evidence/bridge_quotes_reppo.json` — live Relay ETH->Base and Across/Relay Base->ETH quotes, canonical bridge addresses, fees/time/min.
- `evidence/siblings_overlap.json` — subnet table, RH sibling state, overlap check.
- `evidence/dryrun_preflight.log` — run.sh dry-run/preflight output.
- `broadcast/` files listed in §9 and `verdict.json`.

**UNVERIFIED:** no material blocker; future epoch access-fee accrual and copycat behavior are inherently unverified projections (quantified from 201-epoch history, confidence MEDIUM). Optional Base private RPC `https://base.merkle.io` was rate-limited at query time and is therefore optional/unverified; official sequencer RPC verified chain id 8453. Relay quote varies with Ethereum gas/market; re-quote before sending.
