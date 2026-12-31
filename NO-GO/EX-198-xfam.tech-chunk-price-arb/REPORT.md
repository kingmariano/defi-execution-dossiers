# EX-198 — xfam.tech — Starknet

**Verdict:** NO-GO · **Category:** no_go
**Confidence:** HIGH · **State checked at:** 2026-12-24T20:07:11Z / Starknet block 20021865
**Dossier:** `extractables/executable_now/EX-198-xfam.tech-chunk-price-arb.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

`xfam.tech`'s `get_price()` uses an inconsistent polynomial (`G(supply)` at the lower endpoint
vs `S(supply+amount)` at the upper), so buying 1 share at a time is cheaper than one single
sell of 5; combined with the 5% subject-fee rebate when `shares_subject == caller`, a 7-call
atomic multicall extracts **47,500,000,000,000 wei ETH ($0.0727 gross)** from the xfam
contract escrow (`0.0001641618 ETH`, $0.251 total TVL). Live simulation at block **20021865**
confirms all 7 calls succeed and the same exact profit; fee is ~0.3254 STRK ($0.0208), net
**$0.0519**. The escrow only supports one such round (a second round reverts short
138,838,217,268,064 wei), so max extractable is $0.0519 net — far below the $5 GO floor —
and StarkGate L1 claim gas alone ($0.0426-$0.0852) reduces treasury net to ≤$0.009/negative.
**NO-GO**; package complete and dry-run tested.

## 1. Dossier re-derivation against live state

- Chain: Starknet mainnet `SN_MAIN`; pinned fresh block **20021865**
  (`0x2b89d34be25070f0fa104175e83d81936cac69ccd1db81bedc7dcd9b31dafea`, timestamp 1798142831,
  starknet_version `0.14.4`, l1_da_mode `BLOB`). Re-verified unchanged at block 20022312
  (all 17 xfam deployments) and 20023040 (broadcast dry-run).
- xfam core `0x0568c49d2ac0f614b69f675250df807c7baa62ef2ab77c4dd101be194f79c314`, live
  class hash `0x1c3042c09b3759f1a1475213653da0713533db2924666ce5f42ad26524a7080` = exact
  scarb build of `src/xfam.cairo` (dossier equivalence; class hash re-read live).
- Live escrow ETH (ERC20 `0x049d...4dc7`) balance = **164,161,782,731,936 wei** ($0.2513).
  Fee params live: protocol `25000000000000000` (2.5%), subject `50000000000000000` (5%),
  holder `50000000000000000` (5%), referral `200000000000000000` (20%);
  fee destination `0x7d80a3f9fc61a1a353a28c1bf9c98c6eb8ea2f99c7fd2f3a4601aa9440bf13c`;
  sender subject supply = 0. All raw calls in `evidence/xfam_live_state_and_sim.json`.
- Bug path: `_get_price(supply, amount)` uses
  `sum1 = supply*(supply+1)*(2*(supply+1))/6` (G) and `sum2 = (supply+amount)*(supply+1+amount)*(2*(supply+amount)+1)/6` (S).
  Five sequential `buy_shares(attacker,1,value)` at supplies 0..4 cost required values
  56.25e12, 225e12, 450e12, 787.5e12, 1237.5e12 wei; one `sell_shares(attacker,5)` at supply 5
  pays price 2750e12, caller receipt 2543.75e12 plus subject rebate 137.5e12; attacker gross
  profit = 47.5e12 wei. Live `starknet_simulateTransactions` at block 20021865 (SKIP_VALIDATE,
  SKIP_FEE_CHARGE) returns `is_reverted=false`, attacker delta **+47,500,000,000,000**,
  escrow delta **−151,500,000,000,000**, fee destination delta **+104,000,000,000,000**.
- No upgrade/pause/owner guard on `buy_shares`/`sell_shares`; only owner-settable fee percents
  and fee destination (currently exact expected values).

| Dossier claim (pin 19983626) | Live observation (pin 20021865) | Difference |
|---|---|---|
| escrow 164,161,782,731,936 wei; class hash 0x1c3042...a7080; fee dest/fees | identical at fresh pin 20021865 and 20022312 | none |
| gross profit 47,500,000,000,000 wei; attacker delta +47.5e12 | simulation confirms +47,500,000,000,000; escrow −151.5e12; fee dest +104e12 | none |
| fee 13,622,034,878,800 wei (~$0.02083 at pin 19983626) | fresh fee: `overall_fee` 325,402,918,996,519,280 FRI = 0.325403 STRK ($0.02080); ETH-equivalent 13,651,850,540,640 wei = $0.02090 at fresh gas prices | small gas-price change (+0.3%); net moves $0.0518→$0.0519 |
| returned capital ~0.002756 ETH (sum required) | exact peak intra-tx working capital **0.00268875 ETH** at 5th buy transferFrom before rebate; sum required 0.00275625 ETH | dossier used sum required; actual peak balance needed is $4.1165 + fee = $4.14 |
| no mention of L1 repatriation cost | StarkGate L1 claim gas 100k–200k at live 278,247,034 wei/gas = $0.0426–$0.0852; plus L1 deposit gas if funding from L1 | makes ETH-treasury net ≤$0.009/negative |
| "one round drains 151.5e12 leaving 12.66e12; smaller subsequent attempts cannot cover fees" | confirmed by exhaustive DFS over sequences supply≤8 depth≤8: max profit 47.5e12; second 5-share round after first leaves C=12,661,782,731,936 wei, buys add 2,584,750,000,000,000, sell needs 2,736,250,000,000,000 → short 138,838,217,268,064 wei, reverts | none; now quantified |

## 2. Cross-chain funding and repatriation (ETH treasury)

- **ETH → Starknet**: StarkGate ETH bridge L1 `0xae0Ee0A63A2cE6BaeEFFE56e7714FB4EFE48D419`
  (code size 6,150) `deposit` payable sends ETH via Starknet core
  `0xc662c410C0ECf747543f5bA90660f6ABeBD9C8c4` (code 6,151) to L2 ETH
  `0x073314940630fd6dcda0d772d4c972c4e0a9946bef9dabf4ef84eda8ef542b82` (class hash
  `0x358663e6...55046` verified live). Live Ethereum gas price at block 26702576 =
  **278,247,034 wei** (0.278 gwei); L1 deposit gas ~50k-100k ≈ **$0.014-$0.028**, plus L2
  execution. Fallback: Layerswap/CEX Starknet ETH deposit (KYC) — fixed costs exceed profit.
- **Starknet → ETH**: L2 ETH bridge `0x0733...2b82` `withdraw` burns ETH and emits L1 message;
  Starknet core `0xc662...C8c4` must prove the state update (hours), then anyone calls the L1
  bridge `0xae0E...D419` to claim ETH. **L1 claim gas 100k/150k/200k = $0.0426/$0.0639/$0.0852**
  at live gas price (`evidence/xfam_crosschain_l1_evidence.json`), plus L1 reorg/proof wait.
  Fallback: CEX/Layerswap off-ramp, or keep ETH on Starknet / swap to USDC on Ekubo.
- **Net repatriated value**: Starknet-native net $0.0519; after L1 claim at 100k gas =
  **+$0.0093**, at 150k = **−$0.0120**, at 200k = **−$0.0333**; full ETH-treasury round-trip
  (L1 deposit gas + L2 fee + L1 claim) is **negative** (−$0.02 to −$0.06). The only positive
  valuation is keeping $0.052 on Starknet; realizable value at the ETH treasury is ≈ $0.

## 3. Private mempool / front-running

Starknet has **no public mempool and no Flashbots-style relay**; RPC transactions are
submitted to the sequencer/gateway and ordered by the sequencer. Mitigation: the exploit is a
**single atomic 7-call multicall**, so no intermediate state exists; submit via a direct
trusted RPC/own node and do not announce calldata. A copycat can only race the same tx; if it
drains the escrow first, our final `sell_shares` ETH transfer fails and the **entire multicall
reverts**, losing only the L2 fee (~$0.021), no principal. Slippage/FCFS ordering cannot
partial-fill because the whole path is atomic.

## 4. Flashloan feasibility

1. **Atomic flashloan of required asset (ETH)**: Starknet mainnet has **no Aave V3 deployment
   and no Balancer V2 Vault** (verified: no canonical Pool/Vault contracts on SN_MAIN; Aave
   governance never deployed to Starknet). Known Starknet lending markets (zkLend, Nostra) are
   collateralized and expose no uncollateralized flashloan interface at this pin
   (`UNVERIFIED` whether any niche protocol offers one; non-decisive). No flashloan is needed:
   exact peak working capital is **0.00268875 ETH = $4.1165**, returned in the same atomic tx
   plus $0.0727 gross profit. If a 0.05%-fee flashloan existed on 0.0028 ETH, fee = $0.00014,
   still irrelevant.
2. **Acquisition-only flashloan**: would borrow ETH only to hold 0.00268875 ETH for one tx;
   since self-funded capital is $4.14 (<$500 budget) and returned same-tx, borrowing adds cost
   and Starknet counterparty risk with no benefit. Not needed.
3. **LP/receipt/PT token flashloan**: xfam shares are an internal `LegacyMap` ledger, not an
   ERC20/LP/receipt/PT token; not transferable or flashloanable. Not applicable.
4. **Flashloan + collateralized loop**: no market accepts xfam shares as collateral; no loop
   exists; escrow only supports one round.
5. **Cross-chain / non-atomic variant**: unnecessary — the whole path is atomic on Starknet;
   cross-chain borrowing adds bridge/funding fixed costs > profit.
- **Final**: flashloan **impossible/not available** on Starknet for practical purposes and
  **unnecessary** because working capital is $4.14 (self-funded, same-tx return). Recorded
  `flashloan_feasible=false`, provider `none/unnecessary`, fee `$0`.

## 5. Minimum capital and loopability

- All-in minimum: peak ETH working capital **0.00268875 ETH = $4.1165** (sum of first 4 net
  buy costs 1,451.25e12 wei + 5th buy required 1,237.5e12 wei, because each buy pulls `value`
  before rebating subject fee) + fee 0.325403 STRK ($0.0208) = **$4.137**. If funding from
  ETH L1, add L1 deposit gas ~$0.014-$0.028; still far under **$500**.
- **Loopability: NO.** After one round escrow = 12,661,782,731,936 wei. A second 5-share
  sequence adds 2,584,750,000,000,000 wei inflow (leaves 2,597,411,782,731,936) but the
  5-share sell needs 2,736,250,000,000,000 wei outflow → short **138,838,217,268,064 wei**,
  transfer reverts. Exhaustive DFS (supply ≤ 8, depth ≤ 8) confirms 47,500,000,000,000 wei is
  the maximum single-round profit; smaller N=4 only yields 11.25e12 wei ($0.0172) < fee.

## 6. Maximum profit and siblings

- Max extractable gross = **47,500,000,000,000 wei = $0.07272**; net after fee =
  **$0.0519**; max profit net = **$0.0519** (escrow-capped, no larger path found by search).
  Gross includes attacker profit only; protocol fee destination drains a further
  104,000,000,000,000 wei ($0.1592) to `0x7d80...`, total escrow loss 151.5e12 wei.
- Siblings (`evidence/xfam_all_deployments_balances.json`, fresh block 20022312):

| Target | Chain | Address | TVL / balance | Est. extractable | Status | Evidence |
|---|---|---|---|---|---|---|
| xfam shares v1 (core) | Starknet | 0x0568c49d2ac0f614b69f675250df807c7baa62ef2ab77c4dd101be194f79c314 | 164,161,782,731,936 wei ($0.251) | 47.5e12 wei gross / $0.0519 net | LIVE, sim-proven | xfam_live_state_and_sim.json |
| xfam shares v2 legacy (adds with_draw_ETH) | Starknet | 0x578181a8c6ea76dc4ef59cb462962cc8cb8623e77a36d7df22e56132cfc1a3f | 0 wei; 0 txs/events, fee dest unset | $0 | dead | xfam_all_deployments_balances.json |
| Multicall helper | Starknet | 0x5083b88324414ff11debea4611b7dd802b0bec3339e0e26d480d17e2e78f4dc | 0 wei | $0 | dead | same |
| NFT factory / sale | Starknet | 0x3ef494...3119f / 0x392908...35bc | 0 wei each | $0 | no custody | same |
| 12 NFT collections | Starknet | list in evidence | 0 wei each | $0 | no custody | same |
| Other xfam dossiers / prior EX reports | all | `pocs/INDEX.csv` | — | none | no duplicate/overlap | index check |

- Cap: hard escrow cap ($0.251 TVL, max attacker cut $0.0727 gross). Exit is native ETH on
  Starknet (no DEX needed for profit); L1 exit costs exceed profit.

## 7. Timing, locks and maturity

- No gate/epoch/victim: permissionless atomic multicall executes immediately at current block;
  `time_lock`/maturity = 0. Funds are not locked >24 h; only capital is transiently used and
  sold within the same transaction.
- Best window: anytime until escrow drained or fee parameters changed; race risk only if a
  copycat submits same tx first (no public mempool).
- Calendar: T0 (now) preflight → single atomic tx approve + 5 buys + 1 sell (same block) →
  profit native ETH in attacker account → optional L1/CEX exit (uneconomic); if no exit, keep
  $0.052 ETH on Starknet.

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract: fee/owner changes (`set_protocol/subject/holder/referral_fee_percent`, fee dest, owner) | L | H | Preflight checks exact fees/dest/class hash/escrow; abort on mismatch | Path could become unprofitable/revert |
| Smart contract: rounding or transfer failure when escrow < payout | M | H | Preflight escrow ≥151.5e12 wei; simulation; atomic revert protects principal | Tx reverts, lose fee ~$0.02 |
| Market: ETH price/gas price moves; STRK fee token price spikes | M | M | Fee is ~$0.021 at pin; profit $0.052; size tiny; monitor gas prices | Net turns negative if fee >2.5× |
| Execution: RPC/sequencer failure, nonce mismatch, key handling | M | M | Dry-run simulation; env-only keys; explicit nonce/preflight; no hardcoded keys | Failed tx loses fee |
| MEV/copycat: race drains escrow first (sequencer ordering) | M | M | Single atomic multicall, no public mempool, private RPC/own node; abort if escrow changed | Loss limited to fee ~$0.02 |
| Bridge: StarkGate message finalization delay/failure; L1 gas spike | H | H | Use canonical StarkGate L1/L2; fallback CEX/Layerswap; keep on Starknet if no exit | Treasury net ≤$0.009 or negative |
| Regulatory/legal: CEX KYC/sanctions on off-ramp; token regulatory status | M | L | On-chain only; compliant jurisdiction; no CEX at this size | Operational friction |
| Counterparty/admin: xfam owner can change fee dest/params; Starknet/StarkGate upgrade | L | H | Live readings + preflight before broadcast; tiny exposure | Chain/bridge risk |
| Token behavior: ETH ERC20 standard; xfam shares non-transferable internal ledger | L | L | Use canonical ETH token address verified; shares only internal accounting | None material |
| Worst-case loss | — | M | Fee ~$0.0208 + L1 deposit gas ~$0.014 if funding; atomic revert protects $4.12 principal; max loss ≈ $0.05 | ≤ $0.05 |

## 9. Execution package

`broadcast/`: `README.md`, `run.sh`, `submit.sh`, `xfam_exploit.py`, `requirements.txt`
(`starknet-py==0.30.0` only for broadcast; dry-run stdlib only), `unsigned_tx.json`.
`xfam_exploit.py --dry-run` (default) reads latest block, runs preflight (class hash, fee dest,
fees, escrow, subject supply), builds exact 7-call invoke-v3 calldata, calls
`starknet_simulateTransactions` with `SKIP_VALIDATE`/`SKIP_FEE_CHARGE`, parses ETH Transfer
events, and aborts unless attacker delta = 47,500,000,000,000 wei. Dry-run log in
`evidence/xfam_broadcast_dryrun.log` (pinned run at block 20023040:
`attacker_delta_wei=47500000000000 escrow_delta_wei=-151500000000000 fee_dest_delta_wei=104000000000000`).
Broadcast requires `--broadcast`, `CONFIRM_BROADCAST=YES`, `STARKNET_PRIVATE_KEY`,
`ATTACKER_ADDRESS`, `STARKNET_RPC`/`RPC_URL`; preflight requires ETH ≥0.0027, STRK ≥0.4,
subject supply=0; signs with `starknet-py` Account.execute_v3 auto-estimate. No secrets in
files; key only from env. Rollback: atomic tx; if it reverts nothing partial; if escrow was
drained first, tx reverts and only fee is lost.

## 10. Verdict and reasoning

**NO-GO (`no_go`).** Live state and simulation confirm the bug, but gross extractable is
**47,500,000,000,000 wei = $0.0727**, net after fee **$0.0519**, hard-capped by the
0.000164 ETH escrow and single-round; second round reverts short 138,838,217,268,064 wei.
Minimum capital is only **$4.14** (self-funded, no flashloan), but repatriation to the ETH
treasury via StarkGate costs $0.0426-$0.0852 L1 gas (plus deposit gas), yielding ≤ $0.009 and
usually negative; absolute profit is ~100× below the $5 GO floor and treasury realizable
value is ≈$0. What would change verdict: escrow/TVL >~$4,000 at same formula (or fee 0 and no
bridge cost), or a free auto-bridged ETH exit; none exists at current state.

## 11. Evidence index

- `evidence/xfam_live_state_and_sim.json` — raw pinned block 20021865 header/prices, class
  hash, ETH balance, fee getters, full `starknet_simulateTransactions` response/trace/events,
  computed deltas and fee.
- `evidence/xfam_all_deployments_balances.json` — all 17 xfam deployments ETH balances at
  block 20022312 (only core has value).
- `evidence/xfam_crosschain_l1_evidence.json` — Ethereum block 26702576 gas price, StarkGate
  L1 bridge/core code sizes, L1 claim gas scenarios 100k/150k/200k.
- `evidence/xfam_broadcast_dryrun.log` — dry-run broadcast script output at block 20023040.
- `evidence/calculations.json` — full arithmetic, fee breakdown, min capital, loopability,
  cross-chain net scenarios.
- UNVERIFIED: absence of niche Starknet flashloan providers (no canonical Aave/Balancer;
  non-decisive since flashloan is unnecessary and capital $4.14); StarkGate message
  finalization exact hours (state-proof dependent, not a GO blocker); CEX fallback fee tier.
