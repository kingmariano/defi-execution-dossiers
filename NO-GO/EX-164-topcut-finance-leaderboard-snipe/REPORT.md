# EX-164 — TopCut Finance — Arbitrum One

**Verdict:** NO-GO · **Category:** no_go
**Confidence:** HIGH · **State checked at:** 2026-12-24T19:56:27Z / Arbitrum block `536381573` (`0xffb0a42114d16ca69f2765e49894f27a4fe8b6ee3f504ceca9515639ab49cfdc`)
**Dossier:** `extractables/conditional/EX-164-topcut-finance-leaderboard-snipe.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

`TopCutVault.updatePoints` is public payable and still has the live leaderboard-snipe bug: paying `leadingPoints + 1 wei` makes the caller leader and, once `block.timestamp >= nextDistributionTime`, pays **1% of the vault's ETH balance** to that leader in the same transaction. Fresh pin `536381573` confirms the vault still holds `17,078,916,318,966,944 wei` (`0.0170789 ETH`), `leadingPoints = 51,769,997,149,066`, and `nextDistributionTime = 1798344000` = **2026-12-27T04:00:00Z** (`2.3358` days away; cannot be manufactured). At the gate the single-epoch net is **`119,536,866,012,093 wei = 0.000119536866012093 ETH = $0.18328`** before gas (**$0.17959** after L2 gas, roughly **$0.10 all-in** after Relay funding/repatriation quotes). That is far below the $5 GO threshold, and the only repeatable path is 1% of the remaining vault per 7-day epoch (~$0.26 next epoch), subject to a public race at each timestamp. **NO-GO** on economic/timing grounds; the package is complete and read-only by default.

## 1. Dossier re-derivation against live state

- **Protocol / chain / addresses:** TopCut Finance on Arbitrum One (`42161`). `TopCutVault` `0x3cfc3CBA1B4aAF969057F590D23efe46848F4270` (4,542 B, runtime keccak `0x37c5332666d3413aab82e7eaa2d9bb6c20878a1ba4bf0c63ce84008654def070`), `TopCutNFT` `0xFbEc13381B63E811538F63177CfD2B5FF925e88b` (6,946 B, keccak `0x03830eb9b4033bcd32bb808c6f95cd26ee8340977f543221c21b23fa1e1bc46e`), PSM `0x17A8541B82BF67e10B0874284b4Ae66858cb1fd5` (760 B). Raw reads at fresh pin `536381573` (timestamp `1798142187`) are in `evidence/rpc_raw.json`; code hashes and sizes are unchanged from dossier pin `536081831` (timestamp `1798058415`).
- **Exact bug path in deployed source (verified Etherscan/Sourcify source; `src/TopCutVault.sol`):**
  1. `updatePoints(address _trader, uint256 _refID)` is `external payable`; checks only `_trader != 0` and `_refID < AFFILIATE_NFT.totalSupply()`.
  2. It adds `msg.value` to `loyaltyPoints[_trader]` and `affiliatePoints[_refID]`; if `newPoints > leadingPoints`, it sets `loyaltyPointsLeader = _trader` and `leadingPoints = newPoints`.
  3. It calls `_distributeLoyaltyReward(loyaltyPointsLeader)`. When `block.timestamp >= nextDistributionTime`, that function advances `nextDistributionTime += 604800`, computes `loyaltyDistribution = address(this).balance * 1 / 100`, resets the leader's points/leader/leadingPoints, and sends `loyaltyDistribution` via `call{value: ..., gas: 300000}("")` to the recipient.
  4. Because `newPoints` only has to exceed `leadingPoints` (not be a minimum or time-weighted), the caller buys leadership for `leadingPoints + 1 wei` and receives 1% of vault ETH including their own payment, whenever 1% of the balance exceeds the payment.
- **Live state read at pin `536381573` (raw calls in `evidence/rpc_raw.json`):**
  - `eth_getBalance(vault) = 17,078,916,318,966,944 wei`; `loyaltyPointsLeader() = 0xd156D589f747499d0F2b256F7B93c902F326c005` (EOA, code length 0); `leadingPoints() = 51,769,997,149,066`; `loyaltyPoints(leader) = 51,769,997,149,066`; `nextDistributionTime() = 1798344000`; `AFFILIATE_NFT() = 0xFbEc...e88b`; `EXTRACTION_FEE_ETH() = 10 ETH`; `NFT.totalSupply() = 40`; `NFT.ownerOf(0) = 0xa0BFD02a7a47CBCA7230E03fbf04A196C3E771E3`; `NFT.MINT_FEE_ETH() = 1 ETH`; `quoteAffiliateReward(1e18) = 5,025,427,782,541,398`; `quoteRedeemPSM(1e24) = 85,394,581,594,834`.
  - Chainlink ETH/USD `0x639Fe6ab55C921f74e7fac1ee960C0B6293ba612` `latestRoundData` at pin: answer `153,321,883,700` (8 dp) = **$1,533.218837/ETH**, updated `1798141899` (`2026-12-24T19:51:39Z`).
- **Is the bug still present / reachable / unpaused/upgraded?** Yes. Code hash/size unchanged; `updatePoints` has no owner/role/pause/allowlist gate; NFT supply remains 40 so `_refID=0` is valid; the current leader is an EOA. There is no proxy/upgrade path on `TopCutVault` (immutable runtime) and no admin function in the verified source that can change `leadingPoints` or `nextDistributionTime` without a public payable call.
- **Fresh fork proof:** `evidence/fork_test.sol` + `evidence/fork_test.log` fork pin `536381573`:
  - `test_fresh_state_and_timing`: `vault_balance=17078916318966944`, `leadingPoints=51769997149066`, `nextDistributionTime=1798344000`, `seconds_to_due=201813`; Balancer fee 0, Balancer WETH 107.441905015172144011.
  - `test_direct_path_at_due_and_second_epoch`: `vm.warp(1798344000)`; `updatePoints(attacker,0)` with `51,769,997,149,067 wei`; `reward=171,306,863,161,160`, `net=119,536,866,012,093`, `vault_balance_after=16,959,379,452,954,851`; next epoch at `DUE+604800` with 1 wei yields `169,593,794,529,547 wei` net.
  - `test_negative_before_due_and_same_epoch`: before due, payment earns no reward (attacker loses payment; vault keeps it; leader updates without payout); Balancer flashloan attack reverts before due because repayment cannot be covered.
  - `test_balancer_flashloan_feasible_at_due`: borrows `0.0001 WETH` from Balancer Vault at due, unwraps, calls `updatePoints`, wraps repayment, returns it; profit `119,536,866,012,093 wei` (0 fee). This proves atomic flashloan feasibility at the gate, not current profitability.
- **Difference table: dossier claim vs live observation**

| Item | Dossier said (block 536081831) | Live fresh (block 536381573) | Difference / note |
|---|---|---|---|
| Vault balance | `17,078,916,318,966,944 wei` | `17,078,916,318,966,944 wei` | unchanged |
| `leadingPoints` / leader | `51,769,997,149,066` / `0xd156...c005` | same | unchanged |
| `nextDistributionTime` | `1798344000` (`2026-12-27 04:00:00 UTC`) | `1798344000` | unchanged; gate has not opened |
| Code hashes | vault `0x37c5...f070`, NFT `0x0383...c46e` | same sizes/hashes | unchanged |
| ETH/USD | `$1,520.92666633` at pin (Chainlink) | `$1,533.218837` at fresh pin | +0.81% price; net USD changes from ~$0.18181 to ~$0.18328 |
| Gas | ~120k gas @ `20,334,000 wei` baseFee = `2.44008e12 wei` (~$0.00371) | baseFee `20,002,000`, gasPrice `20,016,000`; fork measured 88,966 EVM gas for call; conservative 120k budget = `2,401,920,000,000 wei` (~$0.00368) | consistent; L1 calldata component not separately measured (estimated <$0.001) |
| Invariant coverage | “100-call invariant passed in 15.43s” | preserved `topcut_invariant_small.log` shows `runs: 1, calls: 20, reverts: 0`, 1.16s | **Dossier overstatement:** the cited log is a 20-call invariant, not 100-call; 50k-call target not completed (dossier admits). Our fresh fork tests replace reliance on that invariant for the main path. |
| Secondary paths | PSM 100M redeem pays `0.00854 ETH`, acquisition ~$4k; markets underfunded; mint sends 1 ETH to vault | Live `quoteRedeemPSM(1e24)=85,394,581,594,834 wei` (1M PSM units; 100M = `0.008539458 ETH` scaling); live market ETH balances total `0.0622 ETH` across 14 markets, mostly zero/underfunded; `MINT_FEE_ETH=1 ETH`; `EXTRACTION_FEE_ETH=10 ETH` | PSM acquisition cost not re-verified (UNVERIFIED); not needed; no profitable unprivileged secondary path found |

## 2. Cross-chain funding and repatriation (ETH treasury)

- **ETH → Arbitrum One:** Relay intent bridge deposit contract `0x4cd00e387622c35bddb9b4c962c136462338bc31` on Ethereum L1 (live quote in `evidence/bridge_quotes.json`, fetched 2026-12-24): **0.0001 ETH** ($0.15332 at Chainlink) → **0.000086304040134252 ETH** on Arbitrum; `totalImpact` **-$0.020958 (-13.70%)**; timeEstimate 1. Fallback: canonical Arbitrum One Inbox `0x4Dbd4fc535Ac27206064B68FfCf827b0A60BAB3f` on L1 (~10 min, L1 gas roughly $0.05–$0.50 at current gas; fixed L1 cost alone exceeds the entire profit), or a CEX withdrawal of ETH to Arbitrum One (venue withdrawal fee/minimum applies). Gas token is native ETH on Arbitrum, received in the same route.
- **Arbitrum One → Ethereum L1:** Relay quote for the exact profit `0.000119536866012093 ETH`: → **0.000098006585181347 ETH**; output USD `$0.149746`; `totalImpact` **-$0.032897 (-18.01%)**; timeEstimate 5. Fallback: canonical `ArbSys` predeploy `0x0000000000000000000000000000000000000064` `withdrawEth` + L1 Outbox `0x760723CD2e70C67a8BDD8FF2BE7d5D5A2E7A9dA2` (~7-day challenge period; L1 claim gas exceeds $0.18), or leave ETH on Arbitrum and batch later.
- **Net repatriated value:** single-epoch gross before gas `$0.18328` → after L2 gas `$0.17959`; funding 0.0001 ETH costs `$0.15332` and returns only `$0.1323` of Arbitrum ETH; executing direct and repatriating the resulting ~`0.0002034 ETH` at the quoted rate yields estimated all-in net **~$0.1024** (`evidence/calculations.json`), i.e. bridge fixed/percentage costs consume ~44% of gross profit. Fixed bridge minimum (`0.0001 ETH` quote is already the smallest live quote tested) dominates the dust economics.

## 3. Private mempool / front-running

- **Arbitrum One has no public mempool.** Transactions are submitted directly to the sequencer (`https://arb1.arbitrum.io/rpc`) and ordered in the sequencer queue; there is no Flashbots Protect or MEV Blocker endpoint on Arbitrum. Use a reputable RPC/own node or an MEV-protected RPC (e.g. Alchemy MEV Protection on Arbitrum, key-gated via env only) and submit via `broadcast/run.sh broadcast` / `forge script ... --broadcast`.
- **Copycat/front-run analysis:** the transaction is atomic; a searcher cannot observe and copy it from a public mempool before inclusion (sequencer queue is private). However, the gate timestamp `1798344000` is public: any actor can submit the same `updatePoints` at/after the gate. The winner must be the first/priority transaction at the epoch boundary and must beat `leadingPoints`; a competitor paying more than the current leader's points takes leadership and the 1% reward. Because the reward is only 1% of ~0.0171 ETH (~$0.26 max), rational competition is bounded by that reward, but a race can still burn the payment or advance the epoch. Worst-case execution loss if displaced after payment: payment `0.00005177 ETH` (~$0.08) + gas ~$0.004.

## 4. Flashloan feasibility

All hypotheses tested with live numbers and a fresh fork where practical:

1. **Atomic flashloan of the required asset (WETH/ETH payment): FEASIBLE at the gate, but does not open the gate.**
   - **Balancer V2 Vault** `0xBA12222222228d8Ba445958a75a0704d566BF2C8`: live WETH balance `107.441905015172144011 WETH` at pin; protocol fee collector `0xce88686553686da562ce7cea497ce749da109f9f` `getFlashLoanFeePercentage() = 0` (0 bps). Interface `flashLoan(address recipient, IERC20[] tokens, uint256[] amounts, bytes userData)`; recipient implements `receiveFlashLoan(...)` and must transfer `amount + fee` back to the Vault inside the callback (BAL#515 enforces vault balance). Fork-proven in `test_balancer_flashloan_feasible_at_due`: borrow `0.0001 WETH` at due, unwrap to ETH, pay `51,769,997,149,067 wei` into `updatePoints`, receive `171,306,863,161,160 wei`, wrap `0.0001 WETH` repayment, return to Vault → **net `119,536,866,012,093 wei` = $0.18328**; repayment exact `0.0001 WETH + 0`, no fee.
   - **Aave V3 Pool** `0x794a61358D6845594F94dc1DB02A252b5b4814aD`: code present; `FLASHLOAN_PREMIUM_TOTAL() = 5` bps; WETH aToken `0xe50fA9b3c56FfB159cB0FCA61F5c9D750e8128c8` holds **14,849.225470791647 aWETH** live. Interface `flashLoanSimple(address receiver, address asset, uint256 amount, bytes params, uint16 referralCode)`; borrowing `0.0001 WETH` costs `5e13 wei = 0.00000005 ETH ≈ $0.000077`; repayment `0.00010005 WETH`; net at due ~$0.18320. (Aave direct pool contract WETH balance is 0.1 WETH, but flashloans are funded from the aToken reserve balance above.)
   - **Before the gate the flashloan path reverts** (`test_negative_before_due_and_same_epoch`): `updatePoints` pays no reward before due, so the contract cannot wrap the full `amount + fee` and the whole tx reverts. Thus flashloan does not bypass the time gate.
2. **Acquisition-only flashloan:** Not applicable / unnecessary. The profit is native ETH already; the only acquired input is the `0.00005177 ETH` payment, which the atomic flashloan above can cover. Direct capital is dust (`$0.083` payment+gas), and the gate still requires waiting.
3. **LP / receipt / PT token flashloan:** Not applicable. The vault issues no LP/receipt/PT token for loyalty points; `loyaltyPoints` is an internal mapping, the affiliate NFT is not a claim on the loyalty reward, and PSM redemption is a separate ETH-out path requiring PSM acquisition (dossier says ~$4k; `UNVERIFIED` live market depth) paying at most `0.008539 ETH` per 100M PSM, not economic at the $0.18 scale.
4. **Flashloan + collateralized loop:** No lending market accepts `TopCutVault` points/NFT as collateral, and there is no receipt token to loop; not applicable. Even if possible, the 1%/week reward caps the loop.
5. **Cross-chain / non-atomic substitute:** The only trigger is `block.timestamp >= 1798344000`; no flashloan or transaction can manufacture 201,813 seconds of elapsed chain time. The best route is to wait 2.3358 days, then either use direct dust capital or the Balancer flashloan at the gate; cross-chain funding is Relay (above).
6. **Final determination:** **feasible** with Balancer V2 Vault (asset WETH, amount e.g. `0.0001 WETH`, fee `0`, repayment path unwrap→updatePoints→wrap→transfer back) or Aave V3 (5 bps), **fork-proven at due**; **unnecessary** for capital (payment is $0.08 dust); **impossible to make atomic now** because the gate is a future timestamp. Recorded: `flashloan_feasible=true`, `flashloan_provider="Balancer V2 Vault ...; Aave V3 Pool ..."`, `flashloan_fee_usd=0`.

## 5. Minimum capital and loopability

- **Direct all-in minimum capital:** payment `51,769,997,149,067 wei` + conservative L2 gas `2,401,920,000,000 wei` = `54,171,917,149,067 wei = 0.000054171917 ETH ≈ $0.08306`; with the `0.0001 ETH` Relay funding quote (minimum economical L1→L2 transfer tested, cost `$0.15332`) the practical all-in upfront is **$0.1533**. If the user already holds Arbitrum ETH, `$0.0831`. Flashloan route needs only gas (~`$0.0037`) on Arbitrum plus any funding minimum; still dust.
- **Fits $500?** Yes trivially; capital is not the constraint.
- **Loopability:** The vault resets leader/leadingPoints to zero each distribution, so after the first epoch a 1-wei payment can win the next 1% (next gate `1798948800` = `2027-01-03T04:00:00Z`), and the process repeats weekly while the vault balance decays by 1% each capture. Binding constraints: (a) the gate cannot be accelerated; each profit is 1% of the *then-current* balance; (b) a public race at every due timestamp; (c) after the first capture, next-epoch net is `169,593,794,529,547 wei = $0.26005` at fresh price, still tiny; (d) bridge/exit fixed costs consume a large share of any small extraction; (e) after ~20 weekly captures (~140 days) cumulative gross would be ~`1 - 0.99^20 = 18.2%` of ~$26 = ~$4.8, still below $5 before costs and with perfect capture. The loop is not economic enough to meet the GO threshold; recommended loops: 0 (`loopable=false`).

## 6. Maximum profit and siblings

- **Optimized size / max at fresh state:** Profit is fixed by formula, not trade size: `reward - payment = (B + P)/100 - P = B/100 - 0.99P`, maximized at minimum profitable payment `P = leadingPoints + 1` if `B/100 > 0.99P`. At fresh pin `B=17,078,916,318,966,944`, `P=51,769,997,149,067`: `B/100 = 170,789,163,189,669.44`; `0.99P = 51,252,297,177,576.33`; net = `119,536,866,012,093 wei` ($0.18328). After L2 gas `117,134,946,012,093 wei` (~$0.17959). After estimated funding/repatriation ~$0.102 all-in. **Max single-epoch realizable = ~$0.10 all-in (or $0.1796 if already on Arbitrum), far below $5.** Asymptotic paper maximum if one captured every weekly 1% forever with no other withdrawals/deposits is the vault balance `0.0170789 ETH` ≈ $26.18, but it requires years of uncontested weekly calls and is not a current-state extraction.
- **Live liquidity / exit:** Reward is native ETH; no token exit required. Arbitrum ETH is natively held; repatriation quoted above (Relay or 7-day canonical bridge). No AMM needed.
- **Siblings table**

| Target | Chain | Address | TVL / liquidity | Estimated extractable | Status | Evidence |
|---|---|---|---|---|---|---|
| TopCutVault (this EX) | Arbitrum | `0x3cfc3CBA1B4aAF969057F590D23efe46848F4270` | `0.0170789 ETH` vault (~$26.19) + markets `0.0622 ETH` | `$0.183` at gate (1% vault), `$0.10` all-in | live, gate 2026-12-27 | `evidence/rpc_raw.json`, `evidence/calculations.json` |
| TopCutMarket x14 | Arbitrum | 14 listed addresses (all code present) | live ETH balances: `0xE6f4...E089` 0.0038, `0x6B68...FAa7` 0.0132, `0xdFda...2089` 0.0208, `0x3399...6307` 0.0132, `0x20Bf...644F` 0.0112; 9 others 0 | 0 unprivileged (claims/keeper reward fail/underfunded per dossier harness; balances live) | no extra path | `rpc_raw.json` `market_balances`; dossier `test_other_extraction_paths_fail` |
| TopCutNFT | Arbitrum | `0xFbEc13381B63E811538F63177CfD2B5FF925e88b` | 0 ETH; mint costs 1 ETH to vault; 40 NFTs | 0 immediate (mint sends 1 ETH to vault, caller receives NFT) | no path | `rpc_raw.json`, dossier |
| PSM redeem path | Arbitrum | PSM `0x17A8...1fd5` / `quoteRedeemPSM` | at most 0.008539 ETH per 100M PSM | acquisition cost far > payout (dossier ~$4k; not re-verified `UNVERIFIED`) | not economic | `rpc_raw.json`, dossier |
| Other chains | — | — | DefiLlama `protocol/topcut-finance` shows `chains: ["Arbitrum"]` only | — | no cross-chain sibling found | DefiLlama API 2026-12-24 |

- **Duplicate/overlap check:** `pocs/INDEX.csv` contains only EX-164 for TopCut; grep of `pocs/`, `extractables/`, and prior `execution-campaign/reports/EX-01..EX-83/REPORT.md` finds no other TopCut Finance dossier or shared address. No sibling protocol on another chain verified; DefiLlama lists Arbitrum only. Max total is capped by 1% of `0.0170789 ETH` per epoch and the public race; no larger private extraction.

## 7. Timing, locks and maturity

- **Exact gate:** `nextDistributionTime() = 1798344000` = **2026-12-27T04:00:00Z**. Fresh pin timestamp `1798142187` (2026-12-24T19:56:27Z); `seconds_to_due = 201,813` = `2.3358 days` (`2d 8h 3m 33s`). It cannot be manufactured or triggered earlier by any unprivileged call; `updatePoints` only calls `_distributeLoyaltyReward` when timestamp is at/after due.
- **Locks >24 h:** The gate is >24h away (2.34d) but funds are not locked: payment only needs to be sent at execution. Next weekly epoch: `1798948800` = `2027-01-03T04:00:00Z`; later epochs every `604800 s`.
- **Dated execution calendar (if someone overrides the NO-GO):**
  - **T0 2026-12-24T19:56:27Z** — fresh pin verified; fund Arbitrum (Relay 0.0001 ETH, ~1 min; or direct capital if already on Arbitrum); do not call yet.
  - **T0→T1** — wait; monitor vault balance/code/leader; gate cannot be shortened.
  - **T1 2026-12-27T04:00:00Z** — at/after timestamp, submit atomic `updatePoints(attacker,0)` with live `leadingPoints+1` (direct or Balancer flashloan). Race: must land first at/after gate.
  - **T1 + minutes** — reward received in same tx; optionally repatriate via Relay (~5 min quote, ~18% fee on dust) or hold ETH on Arbitrum.
  - **T2 2027-01-03T04:00:00Z** — next epoch; 1 wei wins ~1% of remaining vault (~$0.26); requires another week + race.

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Timing gate: `nextDistributionTime` not reached until 2026-12-27T04:00Z; cannot manufacture | H | H | Wait; script aborts before gate; no broadcast now | Decisive NO-GO; gate delay 2.34d |
| Economic: gross $0.183/epoch < $5 threshold; bridge/exit fixed costs ~44% | H | H | Recompute live; do not execute; wait only if vault grows >$500 and gas negligible | Decisive NO-GO |
| Smart contract: code/upgrade/pause/guard changes | L | M | Preflight compares runtime code hashes to `0x37c5...`/`0x0383...`; no proxy/admin found; abort on mismatch | Low: immutable hash pinned; secondary market code not re-audited |
| Market/price: ETH/USD move between pin and gate | L | L | USD profit is $0.18 at $1,533; even ±20% remains <$0.22 | Negligible vs $5 |
| Execution: gas spike / RPC / nonce / key error | L | M | Conservative 120k gas budget; fork dry-run; env-only `PRIVATE_KEY`; abort checks | Worst-case gas loss ~$0.004; key handling operational |
| MEV/front-run/copycat at due timestamp | M | M | Atomic tx; Arbitrum no public mempool; use private/reputable RPC; pay live minimal `leadingPoints+1`; abort if not profitable | Race can displace or advance epoch; lose payment ~$0.08 + gas |
| Bridge/funding/repatriation failure or fee | M | H | Relay fallback canonical ArbSys/Outbox (7d) or CEX; quote live; hold on Arbitrum if bridge uneconomic | Fixed/variable fees ~$0.02–$0.03 each way; 7d fallback |
| Regulatory/legal: permissionless value extraction from public contract | L | M | Read-only package; no broadcast by agent; legal review; use own wallet/key | Could be contested; no KYC/allowlist in contract |
| Counterparty/admin: none in vault; secondary market owners/keeper | L | M | Only primary vault path relied on; market secondaries excluded; abort on unexpected state | Secondary market balances not fully audited live (pending claims not re-derived) |
| Token behavior/exit: profit is native ETH; no token exit needed | L | L | No PSM/QU/ERC20 acquisition in path | None for primary path |
| Secondary paths: PSM/affiliate/markets could hide another extraction | M | L | Checked live balances/quotes; dossier harness negative; PSM cost not re-verified `UNVERIFIED` | No material secondary value found |

- **Worst-case loss:** direct path if displaced/reverted at gate: payment `0.00005177 ETH` (~$0.08) + gas (~$0.004) + funding bridge fee (~$0.021) ≈ **$0.105**; if waiting with funded wallet, wallet remains intact (only gas lost); no locked principal beyond the one-shot payment. If someone overpays to win, their own overpay is their loss; rational cap `payment < vault/100`.

## 9. Execution package

- **Files** (under `broadcast/`): `script/EX164.s.sol` (Foundry script, read-only fork dry-run + guarded broadcast), `run.sh` (default `--dry-run`; broadcast gated), `submit.sh` (guarded `forge script --broadcast`), `unsigned_tx.json` (unsigned template at fresh pin), `foundry.toml`, vendored `lib/forge-std/`, `README.md`.
- **Commands:** from `broadcast/`:
  - Read-only preflight/simulation: `./run.sh --dry-run` (verified; output in `evidence/broadcast_dryrun.log`; exact values: `SIMULATION payment wei 51769997149067`, `SIMULATION reward wei 171306863161160`, `SIMULATION net wei 119536866012093`).
  - Broadcast (only after gate and with explicit override): `export RPC_URL="<private/reputable Arbitrum RPC>"; export PRIVATE_KEY="<env key>"; CONFIRM_BROADCAST=YES CONFIRM_NO_GO_OVERRIDE=YES ./run.sh broadcast` (or `./submit.sh`).
- **Env vars (names only; no values in files):** `RPC_URL`, `PRIVATE_KEY`, `CONFIRM_BROADCAST=YES`, `CONFIRM_NO_GO_OVERRIDE=YES`; optional `FORK_BLOCK`, `SIM_ATTACKER`.
- **Preflight/expected output/abort conditions:** code hashes, chain id 42161, `block.timestamp >= nextDistributionTime`, vault balance > 0, reward > payment, `leadingPoints` live; abort on any failure or missing gate. Dry-run currently aborts broadcast without `CONFIRM_BROADCAST`/`CONFIRM_NO_GO_OVERRIDE` (`evidence/broadcast_gate_abort.log`).
- **Simulation/fork evidence:** `evidence/fork_test.sol`, `evidence/fork_test.log` (4 tests pass: fresh state, negative pre-due, direct+second epoch, Balancer flashloan at due); `evidence/broadcast_dryrun.log`.
- **Private-mempool submission:** Arbitrum has no public mempool; use direct sequencer RPC or key-gated MEV-protected RPC; script uses `RPC_URL`. `cast` equivalent after signing outside: `cast send --rpc-url "$RPC_URL" --private-key "$PRIVATE_KEY" --value <live payment> 0x3cfc... $CALLDATA`; never use public mempool for mainnet if a private option is available.
- **Rollback/exit plan:** single atomic `updatePoints` call; if it reverts, no state change except gas. On success reward+payment settle atomically; exit is native ETH on Arbitrum, then Relay quote `0.000119536866012093 ETH -> 0.000098006585181347 ETH` (~5 min) or canonical bridge (7d). No second transaction required.

## 10. Verdict and reasoning

**NO-GO (`no_go`).** The bug is real and live, and atomic flashloan feasibility is proven (Balancer V2, 0 fee, 107.44 WETH; fork-proven at the gate), but the required trigger is a future timestamp **2026-12-27T04:00:00Z** (2.3358 days away at fresh pin) that cannot be manufactured, and the maximum single-epoch extraction is only **`119,536,866,012,093 wei = $0.18328`** before gas (**$0.17959** after L2 gas; **~$0.102** all-in after live Relay funding/repatriation), which is **< $5**. The only repeatable path is 1% per 7 days (~$0.26 next epoch) with a public race and 1% geometric decay; reaching $5 would take ~20 uncontested weekly epochs (~140 days) and would still not be an executable-now opportunity. Minimum capital is dust (~$0.08 direct/$0.15 all-in), so the blocker is **timing + economics**, not capital. What would flip the verdict: (1) an immediate permissionless trigger making `block.timestamp >= nextDistributionTime` true (e.g. a chain timestamp/time-warp not available on mainnet), or (2) vault balance growing to > **$500** (1% reward ≥ $5) while `leadingPoints` remains tiny and bridge fixed costs are negligible, and the epoch is due now. Until then, this is a NO-GO.

Caveats for the parent: the dossier's claimed 100-call invariant is not supported by the preserved log (20 calls recorded); the exact L1 data fee was not separately measured (estimate <$0.001, irrelevant to NO-GO); PSM acquisition cost and market pending-claim accounting were not re-derived live (secondary paths not relied on, marked `UNVERIFIED`). No broadcast/sign/transfer occurred; all work was read-only/fork-simulated.

## 11. Evidence index

- `evidence/rpc_raw.json` — raw JSON-RPC requests/responses at fresh pin `536381573` (Arbitrum): block header, balances, view calls, code bytes/hashes, Chainlink round data, gas price, market balances.
- `evidence/calculations.json` — exact arithmetic: payment/reward/net, gas, Chainlink price, Relay quotes, all-in estimate, second epoch, maturity field.
- `evidence/flashloan_liquidity.json` — Aave V3 Arbitrum pool/aWETH/liquidity/premium, Balancer Vault WETH/fee collector/fee, raw calls at pin.
- `evidence/bridge_quotes.json` — live Relay quotes for ETH L1→Arbitrum and Arbitrum→ETH L1 (public API responses).
- `evidence/fork_test.sol` / `evidence/fork_test.log` — fresh-pin forge fork tests (state, negative pre-due, direct epoch + second epoch, Balancer flashloan at due).
- `evidence/broadcast_dryrun.log` / `evidence/broadcast_gate_abort.log` — verified dry-run output and broadcast-gate abort output.
- `evidence/source` — verified source referenced in dossier path (`research/.../topcut-finance/verified/` + `repo/src_TopCutVault.sol`); not re-copied into evidence.
- `UNVERIFIED`: PSM acquisition cost/depth; exact market pending claims; exact L1 calldata fee; 50k-call invariant.
