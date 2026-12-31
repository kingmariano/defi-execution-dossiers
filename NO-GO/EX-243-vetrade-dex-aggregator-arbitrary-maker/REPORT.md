# EX-243 — VeTrade DEX Aggregator (VeAggregate2 arbitrary maker + actionType=2 native sweep) — VeChain

**Verdict:** NO-GO · **Category:** no_go
**Confidence:** HIGH · **State checked at:** 2026-12-30T02:21:20Z / VeChainThor block **26,806,432** (id `0x019908a0e3e32814a786152d7994caa22a53e84de5cb912808cff7aee42de53d`)
**Dossier:** `extractables/executable_now/EX-243-vetrade-dex-aggregator-arbitrary-maker.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

The deployed `VeAggregate2` proxy `0xD747…44Cd` (EIP-1967 impl `0x1dd94C…19a0`) is
still live and still has two unauthenticated paths: (1) selector `0x07c1f9ed` accepts
attacker-chosen `maker` and `recipient` without binding maker to `msg.sender` or a
signature; (2) instruction `actionType=2` wraps the contract's entire native VET
balance and pays an arbitrary recipient. Fresh at block **26,806,432** there is **no
live funded approval victim**: all 43,889 Approval logs to `0xD747` give 1,554 unique
token-owner pairs, 25 current allowances > 0, 895 holders with balance > 0, but
**0 pairs with both > 0** ($0 extractable via Finding 1 now). The only live extraction
is Finding 2: `0xD747` holds **0.03 VET**, wrapping to **0.02988 BVET** paid to attacker
= **$0.0001212 gross** at live VET $0.004056, but gas is 113,190 × 10,000,000,000,000
wei = **1.1319 VTHO = $0.0004140**, giving **net −$0.0002927** even before BVET exit or
bridge. **NO-GO**: no live victim, and the only live sweep is gas-negative dust.

## 1. Dossier re-derivation against live state

- **Chain / pin:** VeChainThor mainnet chainId 100009, chainTag `0x4a`; fresh pin
  **26,806,432** (timestamp 1798597280, block id `0x019908a0e3e32814…`), raw in
  `evidence/live_state_fresh.json`. Dossier pins used 26,783,798 / 26,788,386 /
  26,788,592.
- **Deployed code (fresh read):**
  - Proxy `0xd747aa9ba03dd778f1452e45d0fbe3a682b644cd`: 855 bytes, native 0.03 VET,
    EIP-1967 impl slot `0x360894a13ba1a3210667c828492db98dca3e2076cc3735a920a3ca505d382bbc`
    = `0x1dd94c27177ebc829607f737648c9708104519a0`; admin/beacon slots zero.
  - Impl `0x1dd94c…19a0`: 24,550 bytes, keccak
    `0xd5981af8816bda92b9f42415322b096ec4c9bb84d8949331d64d54e9515b855c` (matches
    dossier). Unverified source; dossier Heimdall decompile
    `…/work/vetrade-dex-aggregator/evidence/heimdall_1dd94C_decompiled.sol` shows
    `Unresolved_07c1f9ed` with `transferFrom(maker, address(this), amountFrom)` and no
    `maker == msg.sender` check on this selector (unlike `0x08cace65`/`0x1841129c`).
    Fresh historical simulation at parent block 26,783,798 with original tx calldata
    `0xd82dba…` and recipient changed to attacker reproduces **reverted=false, 12
    events** (`evidence/simulations_fresh.json`).
- **Finding 1 live scan:** Full `POST /logs/event` scan for Approval (`topic0
  0x8c5b…`) with spender `D747` from block 21,555,970 to 26,806,432 returned **43,889
  logs / 1,554 unique (token, owner) pairs** (raw hash
  `94c4f802…16c5620`; pairs saved in `evidence/approval_scan_fresh.json`). Batched
  `allowance(owner, D747)` + `balanceOf(owner)` at pin: **25 allowances > 0, 895
  balances > 0, 0 both > 0** (`evidence/allowance_scan_fresh.json`). Examples of live
  allowances have balance 0 (e.g. VVET `0xed896c…` allowance 258,367,645,391,280,377,983
  with balance 0). Therefore Finding 1 currently yields **$0**.
- **Finding 2 fresh proof:** `POST /accounts/*` simulation at pin with dossier
  `actionType=2` calldata (`[2, BVET, [0x0,BVET], 0, 0]`, caller/recipient
  `0x2222…`) returned **reverted=false**, 4 events, 1 transfer, gasUsed 113,190:
  BVET Deposit 0.03 VET, fee 0.00012 BVET to treasury `0x036F…`, **0.02988 BVET to
  attacker** (`evidence/simulations_fresh.json`, `evidence/calculations.json`).
  `0xD747` ERC20 balances across 73 approval/known tokens are only 1–2 wei of 3 spam
  tokens (realizable $0).
- **Dossier differences:**

| Dossier said | Fresh live observation at 26,806,432 | Difference |
|---|---|---|
| `0xD747` native balance 0.04 VET at block 26,788,592 | **0.03 VET** (`0x6a94d74f430000`) | −0.01 VET; no VET→BVET event found in range; cause UNVERIFIED |
| Finding 2 gross ~0.03984 BVET ≈ $0.000169 | 0.02988 BVET = **$0.0001212 gross**; gas 1.1319 VTHO = $0.0004140 | Gross stale; dossier omitted gas -> **net −$0.0002927 (negative)** |
| 26 live allowances, all holders zero balance | **25** live allowances, all zero balance; 1,554 pairs from 43,889 logs | Confirmed; count updated |
| Legacy `0x036F` holds ~2,245 VET | **611.763983694916296439 VET** (7 swap events + 2 owner-origin events from `0xe7c0…` in range) | −~1,633 VET; owner action/UNVERIFIED cause; selector `0x07c1f9ed` is no-op on `0x036F` |
| Finding 1 historical 578.58 B3TR ≈ $1.31 | Historical sim reproduces; live both>0 = **0** | Historical proof only, not executable now |

## 2. Cross-chain funding and repatriation (ETH treasury)

- **ETH → VeChain:** No LI.FI or Relay support for chain 100009 (live chain lists at
  snapshot: 64 LI.FI EVM chains and 59 Relay chains both exclude 100009). Realistic
  route: CEX (Binance/Coinbase VET or VTHO deposit/withdraw; KYC, fixed withdrawal
  fee) or a Wanchain-style VET bridge — exact bridge contract/minimum/fee **UNVERIFIED**
  (no live quote endpoint found). VTHO is generated by holding VET (VeChain base
  fee 10,000,000,000,000 wei/gas), so the gas token can also be obtained by holding
  VET or buying VTHO on VeTrade/CEX.
- **VeChain → ETH:** swap BVET→VET/B3TR→USDC on VeTrade V3 (factory `0xc2faf0…` /
  router `0x3bd339…`, pools exist per dossier/DefiLlama) then CEX/bridge; fixed
  bridge/CEX minimum and gas exceed the entire $0.000121 gross by orders of
  magnitude. Fallback: retain VET/BVET on VeChain.
- **Net repatriated value:** gross $0.0001212 − gas $0.0004140 = **−$0.0002927 on
  VeChain before exit/bridge**; any bridge/CEX/withdrawal pushes it further negative.
  Even if the entire 624.05 VET across all 25 deployer proxies were somehow drainable
  (it is not via this path), that is only **$2.53 gross < $5**.

## 3. Private mempool / front-running

- **VeChain (non-EVM ordering):** VeChainThor has no public pending-transaction
  mempool like Ethereum; transactions are submitted to block producers/validators and
  included in blocks deterministically. No Flashbots Protect/MEV Blocker endpoint.
  Mitigation: single atomic clause, pre-simulate via `/accounts/*`, submit directly to
  a trusted validator/RPC, do not publicize calldata. Copycat sees the calldata only
  after inclusion; state is already swept. Worst-case loss is gas (~$0.000414).

## 4. Flashloan feasibility

Mandate tests, with exact numbers:

1. **Atomic flashloan of required asset:** not needed and **not available/required**.
   Required principal is **$0 (0 wei)**: Finding 1 `transferFrom(maker, …)` uses the
   maker's existing allowance, and Finding 2 wraps `address(this).balance` of `D747`.
   Attacker starts with 0 tokens; gas-only ~$0.000414. There is no evidenced Aave V3,
   Balancer V2, Morpho Blue, or Uniswap V3 flash-lender deployment on VeChainThor in
   the 25-proxy/909-contract discovery (non-Foundry chain); even if one existed, a
   positive fee on $0 principal adds cost and cannot improve the $0.000121 gross.
   `flashloan_feasible:false`, provider "", fee 0.
2. **Acquisition-only flashloan:** N/A — no token/position is acquired; Finding 1
   requires only allowance (live pairs none funded), Finding 2 requires no input.
3. **LP/receipt/PT token flashloan:** N/A — no LP/receipt/PT token exists in this path;
   BVET is a wrapped output token, not collateral.
4. **Flashloan + collateralized loop:** N/A — no collateral/loop; one-shot native
   balance sweep.
5. **Cross-chain / non-atomic variant:** N/A for technical feasibility (single tx);
   cross-chain only relevant to funding/repatriation, which is uneconomic dust.
6. **Final determination:** **unnecessary** for both paths (principal $0; gas only
   1.1319 VTHO); no flashloan can create positive net because gross $0.000121 < gas
   $0.000414.

## 5. Minimum capital and loopability

- **All-in minimum:** principal $0; gas **1.1319 VTHO = $0.0004140** (113,190 gas ×
  1e13 wei/gas; base fee from block); BVET unwrap/exit adds further gas; funding from
  an ETH treasury via CEX/bridge has fixed minimum/fee >> value. No lock, no flashloan
  fee. On-chain minimum **$0.000414**; from ETH treasury fixed funding cost is
  >>$1, still << $500 budget but value is negative.
- **Loopability:** not loopable. Finding 1 has 0 live funded approval pairs; cannot
  manufacture a victim/allowance. Finding 2 is one-shot: after the call `D747` native
  balance = 0 and the tx cannot be replayed; no stream/epoch/miner/referral. `loops=0`,
  `loopable=false`; binding constraint: no live victim + gas > gross.

## 6. Maximum profit and siblings

- **Optimized size:** Full `D747` native balance 0.03 VET → attacker receives
  0.02988 BVET = $0.0001212 gross; net after gas −$0.0002927. Finding 1 live maximum
  $0. No other live token residual (only 1–2 wei spam tokens). Historical proof
  578.581 B3TR ($1.31 at 2026-12-28 prices; $1.197 at fresh B3TR $0.002069) is **not
  live** and remains a historical reference only.
- **Sibling table:**

| Target | Chain | Address | TVL / live value | Est. extractable | Status | Evidence |
|---|---|---|---:|---:|---|---|
| VeAggregate2 (`D747`) Finding 1 | VeChain | `0xd747aa9ba03dd778f1452e45d0fbe3a682b644cd` | 1554 approval pairs; 25 allowances, all 0 balance | $0 now | live code; 0 funded pairs | fresh approval/allowance scans |
| VeAggregate2 (`D747`) Finding 2 | VeChain | same | 0.03 VET | $0.000121 gross / −$0.000293 net | live, sim PASS | `simulations_fresh.json` |
| 25 proxies `actionType=2` sweep | VeChain | 25 proxies | total 624.05 VET (~$2.53) | $0 (only D747 responds; selector no-ops on others) | checked | `proxy_actiontype2_sims.json` |
| Legacy aggregator `0x036F` | VeChain | `0x036f14da4caab7de1b55548abacfa162a231dfb7` | 611.76 VET (~$2.48) | $0 via 0x07c1f9ed (fallback no-op) | not proven; UNVERIFIED | `sibling_holder_checks.json` |
| VTHO holder `0xeb7a…` | VeChain | `0xeb7a7d6f6c5ecfe01e404de005c92175e3afc2e1` | 227,320.65 VTHO (~$83) | not claimed; withdraw reverts from attacker | separate owner contract; out-of-scope/UNVERIFIED | `sibling_holder_checks.json` |
| VeAggregatePublic `0x7c755` | VeChain | `0x7c755ec0165fcd926cc6fab10e7bb16a72e9f34a` | 4.68 VET (~$0.019) | no direct path claimed | wrapper | dossier source `VeAggregatePublic.sol` |
| Other 825 deployer clusters | VeChain | various | dust / no verified path | $0 | out of scope | `address_discovery_summary.json` |
- **Cap:** only live verified value = 0.03 VET (−net); historical Finding 1 unavailable.
- **Duplicate/overlap:** `pocs/INDEX.csv` only own EX-243; no prior EX-01..EX-223
  report targets VeTrade/VeAggregate/`D747` (`evidence/duplicate_check.json`). No
  siblings duplicated.

## 7. Timing, locks and maturity

- **Gate:** Finding 1 requires a holder with both balance > 0 and allowance > 0 to
  `D747`; 0 exist at pin and cannot be manufactured permissionlessly (needs a victim
  to approve + fund). Finding 2 has no gate; permissionless at any block.
- **Locks / maturity:** none; `maturity_days=0`, `maturity_date=""`.
- **Calendar:** T0 preflight/simulation; T0+1 block single tx (if ever), no wait; exit
  BVET→VET/swap then CEX/bridge (>$ fixed cost) or retain on VeChain. No date to wait
  for; no permissionless trigger to create a funded victim.

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract: impl upgraded/fixed, proxy admin changes | L | H | Preflight EIP-1967 slot == `0x1dd94c…`; code size; simulation; abort on mismatch | no downside if abort |
| Smart contract: target actionType path reverts/gas | L | L | Fresh sim reverted=false gas 113,190; fund 1.13 VTHO; single clause | lose gas $0.000414 |
| Market: BVET/VET exit liquidity, no DEX/CEX | M | L | VET is native liquid; BVET unwrap/VeTrade; but value $0.000121 << fees | realizable ~$0.00012 gross |
| Execution: VTHO gas/fee model, RPC, nonce/blockRef | M | L | Dry-run REST simulation; gas 300k vs 113k; base fee checked; VTHO acquired | gas $0.000414 |
| MEV/front-running: copycat sweeps D747 first | M | L | No public mempool on VeChain; private validator/single tx; dust value | gas only |
| Bridge/repatriation: no LI.FI/Relay chain 100009; CEX/bridge fixed fees | H | H | Document CEX/Wanchain route; do not attempt for dust; retain on chain | fixed cost >> gross; no economic exit |
| Regulatory/legal: CEX KYC/venue availability | M | M | On-chain self-custody; no KYC contract path; user confirms jurisdiction | tiny notional |
| Counterparty/admin: deployer `0xe7c0…` owner of proxy/fee recipient | M | L | Path needs no admin; monitor impl slot; fee recipient takes 0.4% | 0.00012 BVET fee |
| Token behavior: BVET wrapper/blacklist, fee-on-transfer | L | L | Standard wrapper transfer in sim; value dust; no approval | dust |
| Worst-case loss | — | — | 1.13 VTHO gas ($0.000414) + optional funding bridge/CEX fees (~$1+ fixed); never sign/carry large VET | ≤ gas or funding fee |

## 9. Execution package

- Files: `broadcast/script/vetrade_execute.py` (read-only dry-run default; broadcast
  path guarded, env key only, dynamic `thor-devkit` import), `broadcast/run.sh`,
  `broadcast/submit.sh`, `broadcast/unsigned_tx.json`, `broadcast/README.md`.
- Exact commands (from `broadcast/`):
  - `RECIPIENT="0xYourAddress" ./run.sh --dry-run`
  - Broadcast (NOT recommended; guaranteed negative net):
    `export VECHAIN_PRIVATE_KEY=...; export CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX243;
    export ACKNOWLEDGE_NO_GO=YES_I_ACCEPT_NEGATIVE_NET; ./submit.sh`
- Env names: `RECIPIENT`, `VECHAIN_RPC_URL`, `VECHAIN_PRIVATE_KEY` (broadcast only),
  `CONFIRM_BROADCAST`, `ACKNOWLEDGE_NO_GO`, `THOR_DEVKIT_PATH`.
- Preflight/abort: missing/invalid recipient; impl slot mismatch; D747 balance 0;
  simulation revert; missing broadcast confirmations/key. CK: no signing/broadcast
  performed; dry-run only.
- Simulation evidence: `evidence/broadcast_dryrun.log` (revision 26806633 dry run at
  time of test; pin evidence 26806432), `evidence/simulations_fresh.json`.
- Private ordering: VeChain has no public mempool; submit single clause to trusted
  validator/RPC, no Flashbots endpoint; pre-simulate against `/accounts/*`.
- Rollback/exit: atomic clause; revert leaves state unchanged, loss gas only. If it
  ever lands, BVET at `RECIPIENT` can be unwrapped/swapped on VeChain and retained or
  sold via CEX; bridging to ETH is uneconomic.

## 10. Verdict and reasoning

**NO-GO (`no_go`).** Decisive blockers: (1) at fresh pin 26,806,432, **0 of 1,554**
approval-derived pairs have both allowance>0 and balance>0 (25 live allowances all
zero balance; 895 balances all allowance=0), so Finding 1 yields **$0** and no
permissionless trigger can fund/approve a victim; (2) Finding 2 is live but yields
**$0.0001212 gross** vs **$0.0004140 gas**, **net −$0.0002927** before exit/bridge;
(3) even the entire native VET across all 25 deployer proxies is 624.05 VET ≈ $2.53
<$5, and only D747 responds to the vulnerable selector. What would flip the verdict:
a real holder with both balance and standing allowance to `0xD747` (the historical
victim at block 26,783,798 was such a case), or a larger live native VET balance if
VET price rises enough to beat gas and reach ≥$5 net after exit. Residual caveat:
separate deployer contract `0xeb7a` holds 227,320 VTHO (~$83) but is out-of-scope and
only superficially checked (withdraw reverts from attacker); label UNVERIFIED.

## 11. Evidence index

- `evidence/live_state_fresh.json` — pin 26,806,432 block/header, accounts, code
  sizes/keccaks, EIP-1967 impl/admin/beacon storage, D747/proxy balances.
- `evidence/approval_scan_fresh.json` — 43,889 Approval logs summary, 1,554 pairs,
  raw sha256, sample logs.
- `evidence/allowance_scan_fresh.json` — per-pair allowance/balance at pin,
  25 allowance>0, 0 both>0, active allowance list.
- `evidence/d747_token_balances_fresh.json` — 73 token balance reads (only 1–2 wei spam).
- `evidence/simulations_fresh.json` — fresh actionType=2 sim (0.02988 BVET, gas
  113,190) and historical redirect sim at 26,783,798 (12 events).
- `evidence/proxy_actiontype2_sims.json` — selector test on all 25 proxies.
- `evidence/sibling_holder_checks.json` — 0x036F no-op, 0xeb7a view/withdraw revert.
- `evidence/prices.json`, `evidence/calculations.json` — VET/VTHO/B3TR/VVET/BVET
  prices and exact arithmetic.
- `evidence/broadcast_dryrun.log` — guarded dry-run output (no key/sign/broadcast).
- `evidence/negative_controls.json`, `evidence/duplicate_check.json`.
- `evidence/UNVERIFIED.md` — 0xeb7a out-of-scope, no LI.FI/Relay chain 100009 quote,
  balance-change causes, unverified source, gas model assumption.
