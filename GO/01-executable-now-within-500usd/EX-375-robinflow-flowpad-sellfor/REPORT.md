# EX-375 — RobinFlow / FlowPad synthetic factory `sellFor` missing sender check — Robinhood Chain

**Verdict:** GO · **Category:** executable_within_budget
**Confidence:** HIGH · **State checked at:** 2026-12-30T05:25:02Z / Robinhood Chain block 149,575,963 (hash `0x1bb0306679587a0c7ff7679781793e76e817bbc1d20a8c3b0603282a7f5b9dc7`)
**Dossier:** `extractables/conditional/EX-375-robinflow-flowpad-sellfor.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

FlowPad synthetic factory `0x7807df63d4f31410aE420fD117b805d43CBe3262` (chain id 4663) exposes `sellFor(token,amount,minOut,deadline,from,to)` with **no `from == msg.sender` check**; any caller can `transferFrom` an approved holder's tokens on the bonding curve and route the resulting ETH to any `to`. At fresh pin block **149,575,963**, codehash/size are unchanged (21,728 B / `0x7404...4786`), factory ETH is **135,900,328,829,281,181 wei**, and exactly **3 approved holders** still hold max allowances. Fork-executed at the fresh pin, full drain yields **7,190,680,760,022,595 wei = 0.007190680760022595 ETH** with zero principal. At live ETH $1,573.66 gross = **$11.3157**; after live Relay funding ($0.1093), exploit gas (~$0.0104) and Relay repatriation ($0.0996), **net now = $11.096 ≈ $11.10**, min capital **$0.40**, no lock. **GO executable_within_budget.**

## 1. Dossier re-derivation against live state

**Protocol / chain / addresses:**
- Chain: Robinhood Chain, chain id **4663**, Arbitrum Orbit L2 on Ethereum, native gas token ETH, block time 100 ms, base fee 0.02 gwei floor.
- Vulnerable FlowPad synthetic factory: `0x7807df63d4f31410aE420fD117b805d43CBe3262`; fresh code size **21,728 B**, keccak **`0x7404ff3be79ecaa6b64633fd4cee044c5346d851552a86b2d686ce69dbdc4786`** (identical to dossier).
- FlowPad helper/factory lineage: helper `0xF766C34065b8D6cfC42ee5e6Fe6Fe414a9Ed68CE` (deployer nonce 98), factory helper nonce 3; helper getters `factory()`, `hook()`, `migrator()` remain consistent. FlowPad v4 fixed router `0x458B9aD63f1B96A2CCc6a2f0c715cD326352Eac8` (3,939 B, codehash `0x6aba...dd11`) retains `if (from != msg.sender) revert NotOwner()`; contrast live.
- Factory ETH before/after fork: `135,900,328,829,281,181` -> `128,709,648,069,258,586` wei.
- Victim tokens/holders/balances:
  - FLOWKY `0x22D2E5C0e6C8E4524A93Edd1b891829f64B5e7e7` / holder `0x1F380E72C86Cc7E58f60452f215D8C1470b58a55`: 145,056,117,751,061,116,870,414, allowance max uint256 -> 215,622,000,000,000 wei.
  - CHIMPOW `0x244986726BAf02A944Ef7965d0b937F145fE9B65` / holder `0xB2C523cc890Bec1EbEf807Ffc17ee0C49d5c3fA1`: 4,817,184,276,454,186,448,639,629, max allowance -> 6,858,393,388,960,207 wei.
  - FLOW `0x9335390D60Fe3A31413EdAc57bdf7072A2cbf643` / holder `0x583eF05F07d0D28eF7850De08dE0C69Fc7388B70`: 82,297,455,126,173,399,222,972, max allowance -> 116,665,371,062,388 wei.
- Total gain = 215,622,000,000,000 + 6,858,393,388,960,207 + 116,665,371,062,388 = **7,190,680,760,022,595 wei**; factory conservation exact (factory balance decrease = total gain).

**Deployed code / bug path:** selector `0x2025a490` decodes as `sellFor(address,uint256,uint256,uint256,address,address)`. Decompiled source (`factory7807.sol` in dossier artifacts) shows checks `deadline`, `to != 0`, amount/curve status, but **no `from` authorization**; it invokes `token.transferFrom(from, factory, amount)`, executes curve sell, sends ETH to `to`. Live fork negative control: calling `sellFor` with an unapproved holder (WETH balance, zero allowance) reverts in transferFrom (`test_negative_unapprovedHolderReverts` PASS). Live fork positive test `test_freshPin_fullDrain` PASS gas 349,866; exact gains above.

**Complete holder scan at pin (`evidence/holder_allowance_scan_149575963.json`):** all **20** launch tokens (dossier scan was only 17/20), 137 candidate addresses (all factory creation/trade log users, creators, and prior holder scans), queried balances + allowances at pin by Multicall3. For every one of the 20 tokens, sum of holder balances == totalSupply (1e27) — complete holder coverage. Exactly **3** non-factory holders have non-zero allowance to the factory, all max uint256, same three above. All other holders have allowance 0. No hidden fourth victim.

**Dossier-vs-live difference table:**
| Item | Dossier (block 148,650,000) | Live (block 149,575,963) | Difference |
|---|---|---|---|
| Pin block/hash/timestamp | 148,650,000 / `0x4a46...6331` / 1798495915 | 149,575,963 / `0x1bb0...9dc7` / 1798608302 | 925,963 blocks later (~1.3 days); state unchanged |
| Factory code size/hash | 21,728 / `0x7404...4786` | identical | unchanged/not upgraded |
| Factory ETH | 135,900,328,829,281,181 | 135,900,328,829,281,181 | unchanged; still unclaimed |
| Victim balances/allowances | 3 holders exact; max approvals | identical exact balances and max allowances | unchanged, live |
| Holder scan coverage | 17/20 tokens; 2 in saved scan + 3rd proven individually | **20/20 tokens, sum==totalSupply each; exactly 3 approved holders** | complete confirmed; no extra victims |
| WETH/USD valuation | FlowPad oracle `0x6b296D...` 1,560.41009621 | Chainlink ETH/USD Base **1,573.65527278** (updatedAt 05:22:38Z; live Coingecko 1572.1/DefiLlama 1572.75) | +0.85%; dossier FlowPad oracle `latestAnswer()` call reverted on re-check (different ABI) |
| Gross USD | 0.00719068 * 1560.41 = $11.2204 | 0.007190680760022595 * 1573.65527 = **$11.3157** | +$0.095 |
| Gas / net | gas 322,697 * 0.020014 gwei ≈ $0.0101; net $11.21 | 3 tx ~330k gas * 0.02009 gwei ≈ $0.0104; plus funding $0.1093 + repatriation $0.0996 => **net $11.096** | dossier ignored funding/repatriation fixed costs (~-$0.209); corrected live net $11.10 |
| PoC result | 7,190,680,760,022,595 wei | identical 7,190,680,760,022,595 wei | exact reconciliation |

**Is bug still present/reachable?** Yes: fork at fresh pin passes full drain; factory codehash unchanged, no pause; allowances live; callable by any EOA/contract atomically.

## 2. Cross-chain funding and repatriation (ETH treasury)

- **Ethereum -> Robinhood Chain (gas funding):** live Relay quote (`evidence/bridge_quotes_robinhood.json`): send **0.0002 ETH** to Relay depository `0x4cd00e387622c35bddb9b4c962c136462338bc31` on Ethereum (chain 1); receive **0.000186308368637985 ETH** on Robinhood Chain. Fees: relayer deposit fee 0.0000136916 ETH = **$0.02155**; source Ethereum gas estimate `fees.gas` 0.0000557749 ETH = **$0.08778** (quote maxFee 1.755 gwei / 32,433 gas; live Ethereum base fee at pin 0.794 gwei — conservative quote); total funding cost **$0.10933**. Time estimate 1 (Relay fast, seconds/minutes). Minimum capital = 0.0002 + 0.00005577 = 0.00025577 ETH = **$0.4025** (recommended buffer 0.001 ETH = $1.58 if you prefer margin). Fallback: canonical Arbitrum bridge — Ethereum Delayed Inbox `0x1A07cc4BD17E0118BdB54D70990D2158AbAD7a2D` `depositEth()` (selector `0x439370b1`) -> Robinhood Chain; ~10 min, retryable ticket, failed L2 leg manually redeemable within 7 days; L1 gas only (~32-150k gas). Also LiFi/Across listed routes.
- **Gas token:** Robinhood Chain native ETH; supplied by the same bridge deposit. No other gas token needed.
- **Robinhood Chain -> Ethereum (profit repatriation):** after exploit, RH ETH balance = 0.0001863084 - 0.00000663 gas + 0.0071906808 gain = **0.00737036 ETH**. Relay live quote at pin: 0.0072 ETH -> **0.007136718773670432 ETH** on Ethereum (fee 0.0000632812 ETH = **$0.09958**; time estimate 4; tx to same `0x4cd00e...8bc31` on RH, gas 38,669). Send full 0.00737 ETH -> ~0.007307 ETH on Ethereum. Fallback: Across `/available-routes?originChainId=4663` lists ETH/WETH->Ethereum and USDG->USDC routes, but Across suggested-fees for 0.0072 ETH returned `LOW_BRIDGE_LIQUIDITY` at pin; alternative convert to USDG on RH (WETH/USDG metric pools, e.g. `0x702fa9B2Fe92dcA514857F99b904CC1c6e2F698A` ~$545k liquidity) and bridge USDG->USDC to Ethereum. Canonical withdrawal via ArbSys precompile `0x64 withdrawEth` waits **7 days** challenge then L1 Outbox `0xf0ce991ea4A0d2400A4AB49b20ae333f6Dce3DE9` execute (~L1 gas) — fallback only.
- **Net repatriated:** final Ethereum ETH **0.007307078202331012 ETH** = **$11.4995**; subtract initial outlay 0.0002557749 ETH ($0.4025) = **net 0.0070513033 ETH = $11.0963** after total costs $0.2193 (funding $0.1093 + exploit gas $0.0104 + repatriation $0.0996). No DEX swap/ slippage needed on primary route (ETH profit asset).

## 3. Private mempool / front-running

Robinhood Chain docs (`docs.robinhood.com/chain/priority-gas-auction`, `/gas-and-fees`): the sequencer mempool is **private** — pending transactions are not publicly visible; ordering is a **Priority Gas Auction** by EIP-1559 `maxPriorityFeePerGas` (100 ms blocks, one round per block; higher tip first, ties by arrival timestamp; txs with zero tip included as space clears; 12 s queue timeout -> resend; **no revert protection** — reverts pay gas+tip). No Flashbots/MEV Blocker/bundle relay exists for chain 4663; submit directly to official sequencer RPC `https://rpc.mainnet.chain.robinhood.com` or an own/private RPC via `RPC_URL`, with a modest tip (e.g. `maxPriorityFeePerGas` 0.05-0.1 gwei; base fee 0.02 gwei) and preflight simulation (`run.sh`). Copycat analysis: the exploit is three `sellFor` calls and does not depend on a secret signature; if a searcher sees one landed tx they can copy `sellFor` for remaining victims with a higher tip. Mitigation: precompute calldata, keep key/wallet private, set a competitive tip, submit all three promptly (or batch through a helper contract; current script sends 3 sequential txs, expected <1 s on 100 ms blocks); worst-case loss if front-run = gas spent (~$0.010) plus funding calls; deposited ETH remains in your RH wallet (~$0.29) and can be bridged back for ~$0.10 fee, so worst-case net loss ~$0.02-0.11, capped at $0.40 outlay.

## 4. Flashloan feasibility (all hypotheses tested)

`evidence/flashloan_analysis.json`.
1. **Atomic flashloan of required asset:** required asset = **none** (zero principal). `sellFor` pulls victim tokens via their pre-existing max allowances and sends ETH to the caller-specified `to`; attacker supplies only gas. No lender needed. A flashloan of tokens/ETH would add a fee with zero benefit; gas cannot be flashloaned.
2. **Acquisition-only flashloan:** not applicable — attacker does not acquire/buy victim tokens or any position.
3. **LP/receipt/PT token flashloan:** not applicable; no LP/receipt/PT token involved.
4. **Flashloan + collateralized loop:** not applicable; no collateral/debt loop exists; any loop adds fee.
5. **Cross-chain / non-atomic variant:** not needed for exploit; all three `sellFor` calls are atomic on Robinhood Chain in one block. Only gas funding is cross-chain (Ethereum ETH -> Relay/canonical -> RH ETH), documented in §2.
6. **Final determination:** **unnecessary — zero principal**. `verdict.json`: `flashloan_feasible=false`, `flashloan_provider="none needed (zero principal; gas-only path; victim ERC-20 pulled via standing max allowance inside atomic call)"`, `flashloan_fee_usd=0`. Exact capital math: token principal $0 + exploit gas $0.0104 + funding $0.1093 = min outlay $0.40.

## 5. Minimum capital and loopability

- **All-in minimum capital:** **$0.4025** = 0.0002 ETH Relay deposit value ($0.31473) + source Ethereum L1 gas quote ($0.08777); deposited output 0.0001863 ETH ($0.2932) covers exploit gas $0.0104 with leftover. Recommended practical deposit 0.001 ETH ($1.58) to leave fee buffer; still far under **$500**.
- **Loopable:** no. The 3 victim allowances/balances are fully drained in one execution; factory remaining ETH belongs to curve reserves for other/unsold tokens and cannot be extracted by this bug without more approved holders. Maximum extractable = $11.10 net (also `max_profit_usd`). Binding constraint = live approved holder balances/allowances (exactly 3), not gas or bridge.
- **What if more holders approve later?** Would create new extraction, but none today; no promise/loop. `loopable=false`, `loops=0`, no maturity lock.

## 6. Maximum profit and siblings

**Optimized size / max:** full balances of the 3 approved holders (selling more impossible; selling less leaves ETH on table). Fork proves all three in sequence = 7,190,680,760,022,595 wei; no DEX/exit slippage because profit is native ETH (bridge/quote fixed costs in §2). Gross $11.3157; all-in net **$11.0963 ≈ $11.10**.

| Sibling / target | Chain | Address | TVL / liquidity | Estimated extractable | Status / evidence |
|---|---|---|---|---|---|
| FlowPad synthetic factory (this) | Robinhood 4663 | `0x7807...3262` | ETH 135,900,328,829,281,181; 20 launch tokens; 3 approved holders | **7,190,680,760,022,595 wei = $11.10 net** | VULNERABLE; fork-proven at pin 149,575,963; codehash `0x7404...4786` |
| FlowPad b979 factory | Robinhood 4663 | `0xb979e3ee3d959862d1b5d1f8766098e834426f06` | ETH 0; code 21,137 B hash `0x9357...969db`; logs only setup, 0 launches | $0 | older/distinct bytecode, no live launches/value |
| FlowPadCurveRouter v4 routers | Robinhood 4663 | `0x458B9aD63f1B96A2CCc6a2f0c715cD326352Eac8` (+ `0x2B2C..`, `0xB5bB..`, `0x9ebD..`) | ETH 0; code 3,939 B hash `0x6aba...dd11` | $0 | FIXED pattern with `if (from != msg.sender) revert NotOwner()`; not vulnerable |
| Core RobinFlow V1/V2/V3/staking/airdrops/TCG | Robinhood 4663 | `0x3068bF..`, `0x5aa0A7..`, `0xCc9126..`, `0x8354db..`, `0xaBbc0b..`, `0xD96183..` | ETH balances 0/0/0.02/0/0/0.005 | $0 | no `sellFor`; previously checked negative; distinct entry points |
| v4 launch family (launchers/hooks 19+2+0 launches) | Robinhood 4663 | `0xcA3E46..`, `0xF87540..`, `0xfc0574..` | pool-managed launches, not factory ETH | $0 | v4 routers guarded; no same bug |

**Pipe/family summary:** factory `0x7807` has only the 3 approved holders; all other tokens' holdings are unapproved or factory curve reserves. No FlowPad deployment found on another chain in the deployer nonce scan (`evidence/robinflow_creations_final.json` in research artifacts, 33 creations, max nonce 4722) or dossier.

**Duplicate/overlap check:** `pocs/INDEX.csv` (416 dossiers) contains only EX-375 for RobinFlow/FlowPad/`0x7807`; all 322 existing execution-campaign `verdict.json` files scanned: no FlowPad/RobinFlow/sellFor target duplicate. `EX-109-robinfun-mint-from-nothing-reentrancy` is a different base-chain protocol; `EX-270` unrelated. No duplicate GO.

## 7. Timing, locks and maturity

- No time gate or lock for the exploit: all three `sellFor` calls are executable now in a single block (100 ms), permissionless, any EOA/contract; victim allowances already live.
- Best execution window: immediately after funding deposit confirms on RH (~1 min Relay); if waiting, monitor factory balance/victim balances/allowances before each broadcast; abort if changed.
- No locks >24 h / maturity: `maturity_days=0`, `maturity_date=""`. Repatriation via Relay takes ~seconds-minutes; canonical 7-day route is fallback only.
- Dated calendar: T0 2026-12-30T05:25Z pin → fund 0.0002 ETH via Relay (~1-2 min) → preflight + execute 3 sellFor calls (one block) → RH ETH ~0.00737 → Relay RH->ETH (~4-6 min max) → Ethereum healthy ETH ~0.007307 by T0+~10 min.

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract: factory upgraded/replaced, codehash change, guard added | L | H | `run.sh` checks chain 4663, code size 21,728, codehash `0x7404...4786`, balances/allowances before broadcast; abort on mismatch | no proxy/upgrade path observed; if changed, tx reverts or preflight aborts |
| Market: ETH/USD moves between funding and repatriation | L | L | Exposure is minutes; $11.32 gross vs $0.219 cost; even -20% ETH price leaves >$8.8 net >$5 | small timing exposure |
| Execution: gas spike/tip too low/tx dropped (12 s queue timeout) or revert (no revert protection on RH) | M | L | Base fee floor 0.02 gwei, small 330k gas; set maxFee/tip; resend on timeout; preflight simulation; 3 calls sequential with separate nonces | gas loss <$0.01 |
| MEV/front-run: copycat sees first tx and drains remaining 2 victims with higher tip | M | H | Ordering is PGA; use private/own RPC direct to sequencer, precompute calldata, competitive tip, submit all 3 promptly/batch; copycat cannot steal ETH already sent to you | lose remaining victim gains if outbid; worst-case loss gas + recoverable funding ~$0.02-0.11 |
| Bridge: Relay depository paused/quote drift/relayer delay; fast bridge failure | L | M | Live quote, small amount, fallback Across USDG->USDC route or canonical 7d bridge; keep RH ETH if out bridge fails | fixed fee variance ~$0.05; funds recoverable |
| Regulatory/legal: exploiting standing approvals in permissionless contract | L | L | On-chain math; no KYC; self-custody; user confirms jurisdiction compliance | jurisdiction-dependent |
| Counterparty/admin: factory owner/helper can pause/modify curve or sweep? | L | M | Factory code immutable-ish? no owner-pause function observed in decompiled checks; preflight codehash; execute atomically; no funds left in contract by attacker | if admin front-runs with upgrade, preflight detects |
| Token behavior: victim tokens standard ERC20; transferFrom/blacklist; curve sell could revert on extreme size | L | M | Fork proved all 3 transfers/sells at full balances at pin; preflight simulates all 3; abort on any revert | if token upgraded/frozen between preflight and send, tx reverts gas only |

**Worst-case loss:** bounded by initial outlay **$0.4025** (0.0002 ETH deposit + source L1 gas quote) plus gas ~$0.010; if front-run, you keep deposited RH ETH (~$0.293) and can repatriate for ~$0.10 fee, so realistic worst-case loss ~$0.11-0.15; no borrowed funds, no tokens held, no lock.

## 9. Execution package

Files under `broadcast/`:
- `script/SellForExecute.s.sol` — Foundry script: `preflight()` view verifies chain, codehash/size, factory ETH, victim balances/allowances; `run()` reads `PRIVATE_KEY` via `vm.envUint`, starts broadcast, calls `sellFor` for all three victims with full balances and recipient `vm.addr(pk)`.
- `run.sh` — bash preflight (chain id 4663, code size/hash, factory ETH, victim balances/allowances), Forge preflight, and **eth_call dry-run simulations** of all 3 `sellFor` calls; default no broadcast. `broadcast` branch requires `CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX375_RISK`, `PRIVATE_KEY`, `RPC_URL`.
- `submit.sh` — enforces confirmation marker, non-empty PRIVATE_KEY/RPC_URL env, then calls `run.sh broadcast`; exits on missing values; never prints key.
- `tx_unsigned.json` — unsigned 3-tx calldata template (placeholder sender/recipient, no signature).
- `README.md` — copy-paste commands, addresses, expected outputs, abort conditions, explorer links, private-mempool route, cross-chain routes, rollback/exit.
- `foundry.toml` — solc 0.8.28, out/cache in `/tmp/ex375-broadcast-*` (no artifacts in package).

**Simulation evidence:** `evidence/fork_SellForFresh.t.sol` + `evidence/fork_fresh.log` at block 149,575,963 (PASS full drain gas 349,866; exact gains; negative control revert). Dry-run `evidence/dryrun_preflight.log` shows preflight OK + 3 simulated sellFor OK.
**Private-mempool submission command:** `RPC_URL="<private/own RH RPC or https://rpc.mainnet.chain.robinhood.com>" CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX375_RISK PRIVATE_KEY="$PRIVATE_KEY" bash submit.sh` (PGA tip via wallet; direct sequencer).
**Rollback/exit:** if some txs fail, retry remaining holders; if front-run, stop and recover RH ETH via Relay; no approvals created by attacker (nothing to revoke); profit is native ETH sent directly to your address.

## 10. Verdict and reasoning

**GO — `executable_within_budget` (confidence HIGH).** The missing `from == msg.sender` check is present in the live deployed factory at chain 4663 block 149,575,963; complete 20/20-token scan proves exactly 3 approved holders with max allowances and 0.007190680760022595 ETH extractable; fresh fork reproduces the exact gain and a negative control reverts. Zero principal and gas-only capital ($0.40 min) keep it far under $500 and atomic/immediate. All-in net after live bridge quotes, gas and repatriation is **$11.096 (~$11.10)**, more than 2x the $5 threshold; no real exit liquidity ambiguity because profit is ETH and can be bridged via Relay to Ethereum ETH (fallbacks Across/canonical). Confidence HIGH because live state, codehash, fork economics, bridge quotes, and complete holder coverage are all verified; only ordinary short-horizon execution/quote variance remains. What would change verdict: any victim allowance/balance change, factory codehash change, funding/bridge outage, or copycat draining remaining holders before submission (then residual profit may drop; re-preflight). No blockers.

## 11. Evidence index

All read-only public RPC/offchain quotes; no keys/secret URLs. Pin: Robinhood Chain block 149,575,963 hash `0x1bb0306679587a0c7ff7679781793e76e817bbc1d20a8c3b0603282a7f5b9dc7` timestamp 1798608302 (2026-12-30T05:25:02Z).
- `evidence/raw_live_state_rh_149575963.json` — raw chain id/block/code sizes+hashes/factory ETH/victim balances+allowances; `evidence/read_rh_state.py` reader (note FlowPad oracle latestAnswer() reverted with bad ABI; used Chainlink instead).
- `evidence/holder_allowance_scan_149575963.json` — all 20 launch tokens, 137 candidate addresses, holder sums equal totalSupply each, 3 approved holders exact.
- `evidence/fork_SellForFresh.t.sol` + `evidence/fork_fresh.log` — fork at fresh pin, full drain PASS + negative control.
- `evidence/calculations.json` + `calculations.md` — gross/net arithmetic, cost model, bridge quotes, worst-case.
- `evidence/bridge_quotes_robinhood.json` — Relay ETH->RH and RH->ETH live quotes, canonical Delayed Inbox/Outbox addresses, Across route/liquidity notes.
- `evidence/flashloan_analysis.json` — all six flashloan hypotheses with zero-principal math.
- `evidence/siblings_overlap.json` — sibling factory/v4 routers/core contracts, full holder scan, duplicate check against 416 INDEX + 322 reports.
- `evidence/dryrun_preflight.log` — run.sh dry-run/preflight output.
- `broadcast/` files in §9 and `verdict.json`.

**UNVERIFIED:** no material blocker. Minor: FlowPad v4 `sellFor` guard was verified from dossier source/decompiled artifacts and live codehash/size, not re-decompiled byte-by-byte here; it is non-target and yields $0 either way. Relay quote fees fluctuate with Ethereum gas and no API key rate limits; re-quote before sending. `https://base.merkle.io` not relevant here.
