# EX-76 — Vimen `BasketDistributor` paginated-snapshot double count — Robinhood Chain

**Verdict:** NO-GO · **Category:** `no_go`
**Confidence:** HIGH · **State checked at:** 2026-12-22T01:32:21Z / Robinhood Chain block **143752595**
(`0xd6c5e42a903a5ff816b0279e8af9640ca178e94c8e69818ec6fa4f2d377c34b2`, ts 1797902998 = 2026-12-22T01:29:58Z)
**Dossier:** `extractables/conditional/EX-76-vimen-basketdistributor-live-snapshot-double-count.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

- **The deployed V2 distributor bug is real and fork-proven.** `BasketDistributor` snapshots live
  `basket.balanceOf(holder)` in paginated batches and dedupes only the address (`_seen[cycleId][holder]`).
  With `BasketToken2`'s swap-remove holder registry, minting 3 net VMAG (A≈2, L=1), snapshotting H and A,
  moving A's full balance to fresh B, then snapshotting B counts A's old balance twice and misses L:
  eligible **8.985000000000000002** vs true **7.985000000000000001** VMAG; at a $2.00 pot the attacker
  receives **890,372 raw USDG ($0.890372)** vs fair **751,408**, extra **138,964** (fork PASS at block
  143752595 and at dossier pin 143614000).
- **But it is NOT executable profitably now.** VMAG distributor USDG balance at block 143752595 is
  **145,571 raw = $0.145571**, far below the fee-only break-even **$1.447792** (fee $0.644537 / attacker
  share 0.4452) and fee+gas break-even **$1.780342** (all-in with constituent swap costs ~$3+). At the
  current pot the sequence succeeds and pays **64,806 raw ($0.064806)**, losing **-$0.579731 before gas**
  and **≈ -$0.727770 after ~5.0M gas ($0.148047)**.
- **The gate is a future agent-only rebalance sweep, not permissionless.** `BasketToken2.rebalance` is
  `onlyAgent` (agent `0x3a25fDAf...`, last rebalance **2026-10-08T16:39:45Z**, dormant ~74 days; non-agent
  call reverts `NotAgent` in fork test). Historical cycle 1 shows the trigger mechanism: `Rebalanced`
  block 58,690,985 (2026-09-09T16:30:58Z earlier same day) swept **616.325078 USDG**; cycle started
  16s later and paid **616.333605 USDG** to 2 holders with 23.883 eligible. No new rebalance/sweep has
  occurred since block 83,460,708; current `canStart()` is true (nextDistribution 1789576274 =
  2026-09-16T16:31:14Z is ~96 days past), phase Idle.
- **State vs dossier:** free pot balance 145,571 raw and VMAG supply/holder registry unchanged; NAV rose
  from `360.622737354200032881` (pin 143614000) to `361.071950406102326123` (pin 143752595, +$0.449213);
  fee value $0.643736→$0.644537. Dossier mislabeled `pot()` storage: `pot()` is stale **616,333,606 raw**
  (paidOut 616,333,605) from historical cycle 1; live USDG balance is 145,571 raw (which `startCycle()`
  captures as the new pot). Dossier did not name VMAG's guardian/feeRecipient; live values are guardian `0xc93B...`, feeRecipient
  `0x659d...` (the Safe `0xc7aB...` is distributor admin, not VMAG guardian; no privileged path relied on).
- **What flips a NO-GO:** an agent `rebalance` sweep (or cumulative sweeps) raising distributor USDG
  balance ≥ **$1.4478** fee-only / **≥ $3.00** conservative all-in (gas + constituent swap fees), while
  `holderCount()==1` and `holderAt(0)==H`; at that moment the atomic `VimenAttack` package becomes
  executable within the $500 budget (capital ~$215.15, no lock), expected net at $2-$3+ pot positive
  but thin after swap/repatriation costs. No permissionless way to manufacture the sweep exists.

## 1. Dossier re-derivation against live state

### 1.1 Contracts, chain, pinned block

| Item | Value |
|---|---|
| Chain | Robinhood Chain, chain id **4663** (Arbitrum Nitro, ~100ms blocks) |
| Pinned block | **143752595**, hash `0xd6c5e42a903a5ff816b0279e8af9640ca178e94c8e69818ec6fa4f2d377c34b2`, ts 1797902998 = **2026-12-22T01:29:58Z**, baseFee 20,014,000 wei |
| Dossier pin | 143614000, hash `0xc3226807...`, ts 1797887290; live state re-read at both 143614000 and 143752595 |
| VMAG distributor | `0x6B67aa113f9668F926FFE1AcD63E25F32B80Ee93`, **5,376 B**, hash `0xbc1b86c0e7666cbf86f519a1eef2f1f9e8c5ce5ed6dde4b4652e74ffa91d314d` (identical at 143000000/143614000/143752595) |
| VMAG BasketToken2 | `0x39b3B771D6fAbF4eFD775Ae090AfDdf14f82520F`, 15,712 B, hash `0x7b151f891da8a83f2f79d28a46da7adf4919067981acefe6725dd6ec2f05c74d` |
| Canonical USDG (6 dec) | `0x5fc5360D0400a0Fd4f2af552ADD042D716F1d168`, 170-byte ERC-1967 proxy, hash `0x864cc9ad...` |
| BasketFactory2 / deployer | `0x1A3e4B71c58f77a995c1a4C7D76A4296CFDDd489` (12,120 B; `basketCount()=6`) / `0x42E65A72AF9FeB459C2ab5CDfd506EAD18014bd8` (21,081 B) |
| VMAG state | supply 5.057e18; holderCount 1; holderAt(0)=H `0x0a130D1b00aeCb498ad85dA19f60943cA62d0437` (`balanceOf=4.985e18`); feeRecipient `0x659d5A6aA4017f034FBee9778B3541A2dcc17653` holds 0.072e18 (< minShare 1e18, not in registry); nav18 `361.071950406102326123` USD; mintFeeBps 30; minShareBalance 1e18; distributor `0x6B67...`; agent `0x3a25fDAfe4F4c9C4A13F7565b0Db1D7A1f9074f4`; curator `0x0dde4839...`; guardian `0xc93B74B4...`; lastRebalance **1791477585 = 2026-10-08T16:39:45Z** |
| VMAG policy | rebalanceCooldown 86400 s; maxTurnoverBps 2500 (25% NAV/rebalance); maxSlippageBps 100 (1%); supplyCap 1e21; maxSupplyCap 1e24; isFullyBacked true |
| Distributor state | USDG6 balance **145,571 raw**; phase **Idle(0)**; cycleId **1**; `pot()` **616,333,606 raw** (stale from cycle 1); `eligible()` 23.883e18 (stale); `paidOut()` 616,333,605 raw (stale); `nextDistribution()` **1,789,576,274** (2026-09-16T16:31:14Z, past); `canStart()` **true**; `snapshotSize()` 2 (stale); interval 604800 (7 days); admin Safe `0xc7aBc67f...`; `excluded(H)=false`, `excluded(VMAG)=true` |
| Historical cycle 1 | VMAG `Rebalanced` block 58,690,985 (ts 1788971458 = 2026-09-09T16:30:58Z) swept 616,325,078 raw ($616.325078); CycleStarted block 58,691,148 (ts 1788971474 = 2026-09-09T16:31:14Z) pot 616,333,606 raw; snapshot blocks 58,691,171/190; CycleFinished block 58,691,190 `paidOut=616,333,605` raw ($616.333605), 2 holders, eligible 23.883e18 (H 4.985 + 18.898 long-term holder) |
| Trench fixed family | TrenchIndexVault `0xa891B60A...` nav $10.000136, principal6 9,999,999 raw; TrenchCurve SRV quote 99,000 raw ($0.099); TrenchBasketDistributor `0x2E627299...` fixed checkpointed `balanceOfAt`; SRV launch distributor `0xC351dA41...` USDG 30,000 raw < minPot $1 |

### 1.2 Bug path in deployed code

`BasketDistributor.snapshotBatch` (source `evidence/BasketDistributor_v2_source.sol`):

```solidity
for (uint256 i = cursor; i < end; i++) {
    address holder = basket.holderAt(i);
    if (excluded[holder] || _seen[cycleId][holder]) continue;
    _seen[cycleId][holder] = true;
    uint256 balance = basket.balanceOf(holder); // live balance, not checkpoint
    if (balance == 0) continue;
    _holders.push(holder); _bals.push(balance); elig += balance;
}
```

`_seen` only blocks the same address twice, not the same economic balance moved to a fresh address.
`BasketToken2._refreshHolder` (source `evidence/BasketToken2_source.sol`) maintains `_holders` with
swap-remove: on balance < `minShareBalance` it moves the last holder into the removed slot and pops;
on balance ≥ min it appends. Sequence:

1. Mint gross `3,009,027,081,243,731,194` VMAG → net `3,000,000,000,000,000,001` to attacker A
   (fee `9,027,081,243,731,193` VMAG to feeRecipient). Transfer 1e18 to fresh L → registry `[H, A, L]`.
2. `startCycle()` fixes `pot = USDG.balanceOf(dist)` (uses live balance, not stale `pot()`).
3. `snapshotBatch(1)` snapshots H; `snapshotBatch(1)` snapshots A (~2.000000000000000001e18).
4. A transfers full balance to fresh B → A removed; last holder L swap-moves to A's slot behind cursor;
   B appended `[H, L, B]`; `snapshotBatch(1)` snapshots B with A's old balance; L missed.
5. Eligible = H + A_snapshot + B = `8.985000000000000002e18` (true H+B+L = `7.985000000000000001e18`).
6. `distributeBatch(10)` pays H, A, B: attacker receives `4/8.985 = 44.52%` of pot vs fair `3/7.985 =
   37.58%`; extra = `6.92%` of pot. Redeem B+L back to 7 constituents; loss = mint fee + gas + swap friction.

Fork results (`evidence/fork_exploit_control.log`, 8/8 PASS at pinned block 143752595):
- `test_deployedAttack_currentPot_negative`: pot **145,571** raw → payout **64,806** raw
  ($0.064806), fee value **$0.644537439**, net before gas **-$0.579731439**; measured internal
  `attack()` gas 1,729,408; full conservative tx gas estimate 5,000,000 → **-$0.727770** after gas.
- `test_deployedAttack_futureTrigger_pot2USD`: modeled pot **2,000,000** raw → payout **890,372**
  raw, net before gas **+$0.245952**; after 5M gas **+$0.097905**.
- `test_manual_doubleCount_sequence_pot2`: eligible **8.985000000000000002e18**, fair eligible
  **7.985000000000000001e18**, attacker payout **890,372**, fair payout **751,408**, extra **138,964**.
- `test_negative_control_noDoubleCount_fairOnly`: same setup without A→B transfer; eligible
  **7.985000000000000001e18**, payout **751,408**; net before gas +$0.106871 (negative after gas) —
  proves double count is the source of the extra ~$0.139.
- `test_negative_control_non_agent_rebalance_reverts`, `test_negative_control_non_admin_setExcluded_reverts`,
  `test_negative_control_snapshot_when_idle_reverts`: trigger/admin gating proven on fork.
- `test_negative_control_trench_fixed_distributor_source_check`: live registry invariants still hold.
- Old pin 143614000 run (`evidence/fork_exploit_oldpin_143614000.log`) reproduces dossier numbers
  exactly (fee value $0.643735564254122878; current net before gas -$0.578929564; pot-$2 net
  +$0.246636436). New pin reflects only NAV drift (+$0.449213 total; fee +$0.000802).

### 1.3 Live state reads (pinned block 143752595; `evidence/raw_rpc_pinned_143752595.json`)

| Call | Result |
|---|---|
| `USDG6.balanceOf(VDIST)` | `145571` raw ($0.145571) |
| `VDIST.phase()` / `cycleId()` | `0` (Idle) / `1` |
| `VDIST.pot()` / `eligible()` / `paidOut()` | `616333606` / `23883233015213076480` / `616333605` (stale from cycle 1) |
| `VDIST.nextDistribution()` / `canStart()` | `1789576274` (past) / `true` |
| `VDIST.snapshotSize()` / `interval()` | `2` / `604800` |
| `VMAG.totalSupply()` / `holderCount()` | `5057000000000000000` / `1` |
| `VMAG.holderAt(0)` / `balanceOf(H)` | `0x0a130D...0437` / `4985000000000000000` |
| `VMAG.balanceOf(feeRecipient)` | `72000000000000000` (< 1e18 minShare, excluded from registry) |
| `VMAG.nav18()` | `361071950406102326123` ($361.071950; per VMAG $71.400425) |
| `VMAG.mintFeeBps()` / `minShareBalance()` | `30` / `1000000000000000000` |
| `VMAG.distributor()` / `agent()` / `lastRebalance()` | `0x6B67...` / `0x3a25fDAf...` / `1791477585` |
| `VMAG.rebalanceCooldown()` / `maxTurnoverBps()` / `maxSlippageBps()` | `86400` / `2500` / `100` |
| `VDIST.admin()` / `excluded(H)` / `excluded(VMAG)` | `0xc7aB...` / `false` / `true` |
| `FACTORY2.basketCount()` / `allBaskets()` | `6` / VVIRT, VCT, VMAG, VBILL, MEME, MEMEFUND |
| Trench vault / curve | nav `10000135600026720000` ($10.000136), principal6 `9999999`; curve phase 1, USDG balance `99000` raw ($0.099) |
| Sibling V2 distributor USDG balances | VMAG 145,571; VVIRT 0; VCT 0; VBILL 0; MEME 0; MEMEFUND 0 |

### 1.4 Difference table: dossier vs live

| Claim | Dossier (pin 143614000, 2026-12-22 early) | Live (pin 143752595, 2026-12-22T01:29:58Z) | Difference / explanation |
|---|---:|---:|---|
| USDG balance / current pot | 145,571 raw ($0.145571) | 145,571 raw ($0.145571) | **unchanged**; but `pot()` storage is 616,333,606 raw (dossier says pot=145,571 conflating storage with balance) |
| VMAG supply / holderCount / H balance | 5.057 / 1 / 4.985 | 5.057 / 1 / 4.985 | unchanged |
| nav18 / fee value | 360.622737354... / $0.643735564 | 361.071950406... / $0.644537439 | +$0.449213 NAV (+0.1245%), fee value +$0.000802; oracle drift |
| Current-pot payout / net before gas | 64,806 raw / -$0.578930 | 64,806 raw / -$0.579731 | payout unchanged; fee difference only |
| Modeled pot-$2 net before gas | +$0.246636 | +$0.245952 | NAV drift |
| Distributor cycle history | not mentioned | cycleId 1 paid 616.333605 USDG at block 58,691,190; `canStart()` true since 2026-09-16 | historical cycle proves trigger mechanism; stale pot storage |
| VMAG guardian/feeRecipient | not stated in dossier | guardian `0xc93B...`, feeRecipient `0x659d...`; Safe `0xc7aB...` is distributor admin | liveness metadata clarification; no effect on permissionless bug |
| Permissionless trigger | not claimed (conditional) | `rebalance()` reverts `NotAgent` from non-agent | confirmed: trigger is agent-only, cannot manufacture |
| V2 siblings pots | 0 (all others) | 0 at pin for VVIRT/VCT/VBILL/MEME/MEMEFUND | unchanged; no new sibling pot |
| Trench fixed | fixed source | source uses `balanceOfAt(snapBlock)/min(prevSnapBlock)`; vault nav $10.000136, curve $0.099 | unchanged; no extraction |

Bug still present? **Yes** — deployed immutable code, same hashes at all pins; holder registry still
single H, fee 30 bps, balance 145,571 raw, canStart true. Path reachable? **Yes, but only at current
$0.145571 pot (net negative)**; profitable path requires future pot ≥~$1.45 fee-only. Any upgrade/pause?
Distributor/basket immutable; guardian can pause minting/supply cap/feeRecipient but not needed;
distributor admin can only set exclusion list (not pot); agent can rebalance (external trigger).

## 2. Cross-chain funding and repatriation (ETH treasury)

- **ETH → Robinhood Chain:** canonical Arbitrum Nitro Delayed Inbox `0x1A07cc4BD17E0118BdB54D70990D2158AbAD7a2D`
  `depositEth()` selector `0x439370b1`, ~10 min, L1 gas only (live estimate 92,957 gas @ mainnet gasPrice
  59,245,550 wei = 0.000005507 ETH ≈ **$0.00815**); bridge `0xDf8755334ce7A73cCF6b581C02eA649AE3E864b3`.
  Fallback Across Ethereum ETH→Robinhood ETH: 0.001 ETH → **0.000995327693 ETH**, fee 0.000004672307
  ETH (~$0.00691, 0.467%), fill ~2s, minDeposit 0.000338272106 ETH, max 140.78 ETH. Gas token is ETH.
- **Capital USDG6 acquisition:** Across Ethereum USDC→Robinhood USDG6 live: **215 USDC → 214.843685
  USDG**, fee **0.156315 USDC** (0.0727%), fill ~1s, min 0.500120 USDC, max ~?; **1,000 USDC →
  999.294231 USDG**, fee 0.705769 USDC (0.0706%). Fallbacks: Relay (100 USDC on Base→99.92 USDG in ~2s
  per Vimen docs), canonical bridge + Uniswap V3 USDG/WETH 0.01% pool `0x52e65b17fb6e5ba00ed806f37afcd2daa50271ca`
  (~$8.04M reserve, price $1.00026), or swap within Robinhood Chain. Vimen docs note Relay supports
  USDC/USDG from Ethereum/Base/Arbitrum/Solana/Bitcoin; no canonical USDC/USDT on chain.
- **Robinhood Chain → ETH treasury (profit asset USDG6):** Across USDG6→Ethereum USDC live:
  **1 USDG → 0.986051 USDC**, fee 0.013949 USDG (1.395% at tiny size), fill ~8s, minDeposit **0.500120
  USDG**; **890,372 raw ($0.890372) → 876,500 raw USDC**, fee 13,872 raw (1.558%); **64,806 raw current
  payout → 400 AMOUNT_TOO_LOW** (below minDeposit; cannot even bridge current payout). Then mainnet
  Uniswap V3 USDC/WETH 0.05% `0x88e6A0c2dDD26FEEb64F039a2c41296FcB3f5640` (~$0.01 L1 gas + 0.05%),
  or keep USDC. Fallback canonical 7-day Outbox `0xf0ce991ea4A0d2400A4AB49b20ae333f6Dce3DE9` + L1 claim
  gas (7-day challenge), or Relay/LiFi/0x.
- **Net repatriated value:** at current state **not realizable** (payout 0.064806 USDG below minDeposit
  and trade is -$0.728 after gas). At modeled $2.00 pot: on-chain net after gas **+$0.097905**; after
  Across fee 13,872 raw ($0.013872) + mainnet swap ~$0.0104 ≈ **+$0.0736**, before constituent round-trip
  swap costs (0.1%-2% of ~$215 = $0.21-$4.3; can wipe it out) → conservative all-in break-even pot ≥$3.

## 3. Private mempool / front-running

- Robinhood Chain is an Arbitrum Nitro L2 with a centralized sequencer and **no public pending-tx
  mempool and no known Flashbots Protect / MEV Blocker / bloXroute private relay**. Submit via the
  official sequencer RPC `https://rpc.mainnet.chain.robinhood.com/` or a trusted private RPC
  (`PRIVATE_RPC_URL`); ordering is FIFO. No bundle/private-orderflow endpoint documented (UNVERIFIED).
- Copycat/front-run analysis: our `VimenAttack.attack` executes the whole mint → transfer L → startCycle
  → snapshot H/A → transfer A→B → snapshot B → distribute → redeem B/L in **one atomic transaction**, so
  no searcher can insert a sandwich or between-step front-run. Once a large pot exists, a competitor
  could copy the same atomic attack in the same/earlier block (they need ~$215 constituent capital or a
  flashloan) if they see the tx; mitigation: trusted/private RPC, preflight + sign and submit promptly
  after observing the trigger, use sequencer private orderflow if available (UNVERIFIED), and keep
  `MIN_POT_USDG`/`MIN_PROFIT_USDG` guards. At current pot ($0.1456) no rational copycat exists.
- Do not submit a future profitable attack to a public mempool without explaining this race.

## 4. Flashloan feasibility

- **Verdict: unnecessary at live state; atomic-capital trade is within budget.** The attack is atomic in
  one transaction and requires 7 constituent tokens worth ~**$214.85** (3.009027 gross VMAG × $71.4004);
  this is < $500 and the constituents are returned in-kind at the end of the same tx (only fee/dust lost).
  `flashloan_feasible=false` (not needed; hypothetical lenders not fork-proven), fee $0.
- Hypotheses tested:
  1. **Atomic flashloan of constituents:** Robinhood Chain has Uniswap V3/V4 pools in stock tokens/USDG;
     one could flash-borrow the 7 constituent amounts, run attack, redeem B+L to repay, fee 0.05%-2% of
     ~$215 = **$0.11-$4.30** (plus pool availability/depth constraints). UNVERIFIED exact pool depth/fee;
     adds cost and raises break-even pot; not needed because $215 capital fits budget. No Aave/Balancer
     fork proof on Robinhood; `UNVERIFIED`.
  2. **Acquisition-only flashloan / USDC-USDC borrow:** same as (1) if user lacks capital; not needed.
  3. **LP/receipt/PT token flashloan:** no receipt token for VMAG; constituents are stock tokens (could
     flash borrow from their pools as above); no PT/loop.
  4. **Flashloan + collateralized loop:** not applicable; one-shot pot cycle; no yield/loop.
  5. **Non-atomic substitute:** none needed; the whole sequence is atomic in one tx, so a flashloan could
     be wrapper-integrated if capital were short, but fee/gas reduce net and current pot is far below
     break-even anyway.
- Exact math: capital $214.85 constituents + $0.15 gas + $0.16 bridge/swap fees ≈ $215.16; even a
  0.05% flash fee ($0.107) is avoidable by using own capital; any flashloan adds cost without changing
  the current pot.

## 5. Minimum capital and loopability

- All-in minimum capital (future trigger): constituents **$214.8458** (gross 3.009027081 VMAG ×
  $71.400425/VMAG at pin) + gas est **$0.1480** (5M gas @ 20.014M wei baseFee, ETH $1,479.43) +
  Across USDC→USDG fee **$0.1563** = **$215.1502** (plus optional 0.1-1% constituent swap friction
  $0.21-$2.15, so ~$215.4-$217.3). Fits the **$500** budget with >$280 unused; **not capital-gated**.
  Current execution at $0.145571 pot still loses $0.728 after gas because revenue is $0.0648 vs fee $0.6445.
- **Loopability: no at current state (`loopable=false`, `loops=0`).** Current pot is below fee-only
  break-even $1.447792; executing once now yields loss. At a future trigger, after a successful cycle
  phase returns Idle and `nextDistribution = block.timestamp + 604800` (7 days), so another loop requires
  new agent sweeps to refill pot above break-even; each loop is one-shot per pot, capital recovered,
  profit per loop = `pot*(4/8.985) - fee - gas - acquisition friction`. Binding constraint = live
  agent-triggered USDG pot balance; decay/stop when pot < break-even after costs. No deterministic loops.
- Break-even arithmetic: attacker share 4/8.985 = 0.445186; fee value $0.644537439; fee-only pot threshold
  = $0.644537439/0.445186 = **$1.447792**; adding gas $0.148047 → **$1.780342**; adding constituent
  friction ~0.1%-1% (~$0.2-$2) → **~$2.2-$4.0** (conservative guard $3.00).

## 6. Maximum profit and siblings

- **Maximum extractable now: $0.00** (best action is not to execute; executing at live pot yields
  **-$0.727770** after gas). Gross current payout 64,806 raw ($0.064806) < fee $0.644537.
- At modeled future pot **$2.00**: attacker payout **$0.890372**; fair payout $0.751408; extra
  $0.138964; fee $0.644537; net before gas **+$0.245952**; after 5M gas **+$0.097905**; after
  Across+mainnet repatriation (~$0.024) ~**+$0.074** before constituent swap costs.
- Arithmetic for arbitrary future pot P (fee-only, 3 net VMAG double-count setup): profit = `P * 4/8.985
  - $0.644537439 - gas/swap`; single-address capacity cap: max single `rebalance` sells ≤25% NAV
  (25% × $361.072 = **$90.268** USDG); at P=$90.268, 3-VMAG double-count payout $40.183, net after
  fee+gas ~**$39.39**; a larger single-address/JIT mint could capture more of pot but requires larger
  capital and pays 0.3% fee (JIT analytic max at P=$90 ≈ $71 profit with ~$2,900 capital, not fork-run;
  double-count setup is capital-efficient at ~$215). Total pot can accumulate over multiple agent
  rebalances/cycles, but each requires the agent trigger; no current pot and no guaranteed future trigger.
- **Sibling table** (full detail in `evidence/siblings_and_overlap.json`, `evidence/vimen_siblings_pin.json`):

| Target | Chain | Address | TVL / liquidity | Estimated extractable | Status / evidence |
|---|---|---|---:|---:|---|
| VMAG BasketDistributor (target) | Robinhood | `0x6B67aa11...0Ee93` | USDG 145,571 raw ($0.145571); VMAG NAV $361.07 | $0 now | NO-GO: pot < $1.4478 fee-only; future agent trigger; fork-proven bug; `raw_rpc_pinned...`, `fork_exploit_control.log` |
| VVIRT BasketDistributor | Robinhood | `0x263bBfe1...c6F9` | USDG 0; pot stale 2.377914 paid cycle 5 | $0 | phase Idle; canStart false; nav reverts stale feed |
| VCT BasketDistributor | Robinhood | `0xcd452f0d...7700` | USDG 0; pot stale 84.699279 paid cycle 5 | $0 | phase Idle; canStart false; nav reverts stale feed |
| VBILL BasketDistributor | Robinhood | `0x847FBE96...8287` | USDG 0; fee 10 bps; nav $503.5735 | $0 | no pot now; lower future fee break-even (~$0.7-1.0+gas) if swept |
| MEME BasketDistributor | Robinhood | `0xfeCe7d94...5Cd2` | USDG 0; supply 0; fee 50 bps | $0 | cannot distribute (NothingToDistribute) |
| MEME FUND BasketDistributor | Robinhood | `0x5636C413...7dD` | USDG 0; supply 0.025; fee 50 bps | $0 | no pot; nav stale |
| Trench fixed distributor + TrenchIndexVault | Robinhood | `0x2E627299...4F3d` / `0xa891B60A...FD1D` | vault nav $10.0001; curve quote $0.099; pot 0 | $0 | fixed `balanceOfAt(snapBlock)/min(prevSnapBlock)`; source verified, not fork-attacked |
| SRV launch fixed distributor | Robinhood | `0xC351dA41...0E69` | USDG 30,000 raw ($0.03) < minPot $1 | $0 | cannot start; fixed checkpointed version |
| V1 BasketFactory curated/legacy (3+7 baskets) | Robinhood | `0x6D8C85C8...3BEf` / `0x51dB1A45...F988` | basketCount 3 / 7 | $0 | no BasketDistributor/holder registry; FeeSplitter only; not same bug |
| Cross-chain Vimen | none | n/a | — | $0 | DefiLlama lists Vimen only Robinhood Chain; deploy scripts require chainid 4663 |

- Duplicate/overlap check: only EX-76 mentions Vimen/VMAG/BasketDistributor; no other EX dossier or prior
  report references `0x6B67...` or Vimen. No better sibling has a live pot. Capped by agent-triggered pot,
  constituent liquidity/exit, and no cross-chain deployments.

## 7. Timing, locks and maturity

- **No time lock or maturity >24h** (`maturity_days=0`, `maturity_date=""`). `nextDistribution` is already
  past (2026-09-16T16:31:14Z), `phase=Idle`, `canStart()=true`; the only missing input is a large enough
  USDG pot. VMAG rebalance cooldown is 1 day and has been over since last rebalance 2026-10-08T16:39:45Z
  (74d+ dormant).
- **Next trigger:** agent-only `BasketToken2.rebalance` sweeping USDG surplus to distributor. Permissionless
  trigger? **No** — non-agent `rebalance()` reverts `NotAgent` (fork-proven); curator can rotate agent
  (`setAgent` onlyCurator), guardian/admin cannot sweep pots; no public harvest/poke raises pot. Historical
  cycle 1: block 58,690,985 Rebalanced swept 616.325078 USDG (2026-09-09T16:30:58Z), cycle started 16s
  later at 58,691,148. Visualise/timing: monitor `USDG6.balanceOf(VDIST)` and `VMAG Rebalanced` events;
  when pot ≥ threshold, execute atomically.
- Dated execution calendar: **T0 2026-12-22 01:30 UTC** monitor (current pot $0.145571; no trigger;
  preflight aborts) → **unknown future T1** agent `rebalance` sweep (max single sweep ≤25% NAV = $90.268
  at current NAV; NAV $361.072) raising pot to ≥$1.4478 fee-only / ≥$3 conservative all-in → **T1 + same
  block/seconds** `VimenAttack.attack` atomic sequence (mint, snapshot, transfer, distribute, redeem;
  profit USDG to owner, constituents back) → **T1 + ~8s** Across USDG6→Ethereum USDC (if payout ≥0.500120
  USDG) → **T1 + ~1 block** mainnet USDC→ETH (or hold USDC). No lock; if agent never sweeps or pot stays
  low, no execution/stop condition.

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract: deployed distributor double-count works but cycle phase/ordering changes (holderCount !=1, feeRecipient crosses 1e18, NAV feed stale) | M | M | Preflight checks holderCount==1, holderAt(0)==H, H not excluded, fee 30 bps, canStart; `VimenAttack` reverts atomically; fork-proven 8/8 at pin | Stale registry/feed can abort; gas only |
| Market: pot remains $0.145571; fee-only break-even $1.4478 / all-in ~$3; NAV $361.07 can drift; constituent prices/NAV feeds stale (VVIRT/VCT/DOS stale) | H | H | Do not execute below `MIN_POT_USDG=$3`; monitor distributor USDG balance/rebalance events; use conservative guard | No profit now; future trigger uncertain |
| Execution: gas/baseFee/ETH price, RPC/nonce, 7 approvals, deploy cost, preflight | M | M | Dry-run default, chain-id 4663, MIN_POT/MIN_PROFIT guards, gas float guard, atomic attack, preflight read | Gas ~$0.15 + approvals; failed tx loses gas |
| MEV/front-running/copycat: once pot ≥$3, competitor copies atomic attack or sequencer reorders | M | H | Single atomic tx internally safe; submit via trusted/private RPC, sequencer FIFO; pre-sign/prompt submit; current pot too low for copycat | Race can steal pot; no private relay known (UNVERIFIED) |
| Bridge/exit: Across USDG6→USDC 1.395%-1.558% at small size, minDeposit 0.500120 USDG; canonical Outbox 7-day; USDG depeg | M | M | Bridge only payout ≥0.50012 USDG via Across; keep USDC/ETH fallback; check quote live; at current payout bridge rejects (AMOUNT_TOO_LOW) | Repatriation costs ~$0.024 at $0.89; thin margin at $2 pot |
| Constituent acquisition/liquidity: 7 stock tokens on Robinhood pools; swap fees/slippage 0.1%-2% round trip; thin MSFT/AMZN/PLTR-like legs | H | M | Acquire only 3.009 VMAG worth (~$215); use USDG->stock routes; cost adds $0.21-$4.3, raises break-even; use `MIN_POT_USDG=$3+`; retain/redeem in-kind | Can make $2-$3 pot unprofitable; principal tied up if exits thin |
| Regulatory/legal: DeFi exploit, no KYC/allowlist; stock tokens may be regulated securities/RWA; tokenized stocks jurisdiction restrictions | M | M | Do not execute; legal review before any live attack; no KYC on permissionless contracts but tokenized stock regulatory risk | Potential regulatory/compliance risk if executed |
| Counterparty/admin: agent/curator/guardian/Safe can delay/rebalance; agent dormant 74d; guardian can pause minting; feeRecipient can change; far future agent actions unknown | M | M | No admin role assumed; preflight live checks; monitor events; atomic execution only after pot exists | Trigger may never occur or be front-run by agent/others |
| Token behavior: VMAG is custom BasketToken2; constituents are proxies/tokenized stocks with own pause/blacklist; deal() only for fork | M | M | Fork-proven real VMAG `mint`/`redeem` paths; preflight checks balances; use real token approvals; max slippage risk | Constituent freeze/depeg could trap principal ~$215 |

- **Worst-case loss including gas/bridge:** If not executed now, **$0** loss (do nothing; current attempt
  would lose **~$0.728**). If a future trigger is chased and attack reverts/sandwiched, gas + approvals
  ≈ **$0.15-$0.25**; if constituents are acquired and the attack succeeds but pot is tiny/wrong or stock
  exit is thin, loss = gas ~$0.15 + round-trip stock swap fees/slippage **$0.21-$4.3** (worst if 2%:
  ~$4.45) plus potential principal mark-to-market on ~$214.85 while unwinding; if agent never triggers,
  no funds locked unless you pre-bought constituents (market risk on $215).

## 9. Execution package

- Files: `broadcast/README.md` (commands/env names/addresses/expected output/abort conditions/explorer/
  bridge/private-mempool route); `broadcast/run.sh` (preflight + dry-run default + chain-id 4663 check +
  `CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX76` gate; currently aborts on pot < `MIN_POT_USDG`); `broadcast/submit.sh`
  (guarded wrapper); `broadcast/foundry.toml` (solc 0.8.24 via_ir); `broadcast/src/VimenAttack.sol`
  (atomic attack + L/B holder contracts + minPot/minProfit guards); `broadcast/script/Exploit.s.sol`
  (`vm.startBroadcast(PRIVATE_KEY)`, preflight reads, deploy, 7 approvals, `attack`); `broadcast/test/ForkProof.t.sol`
  (8 tests incl. negative controls); `broadcast/unsigned_txs.json` (unsigned calldata templates).
- Exact commands (copy-paste) and env names in `broadcast/README.md`; required `RPC_URL` (chain 4663),
  `PRIVATE_KEY`; optional `MIN_POT_USDG` (default 3,000,000 raw=$3), `MIN_PROFIT_USDG` (default 100,000
  raw=$0.10), `MIN_ETH_WEI`, `PRIVATE_RPC_URL`, `CONFIRM_BROADCAST`. No keys/secrets in any file.
- Preflight checks: chain 4663; distributor basket==VMAG, usdg==USDG6; VMAG.distributor==VDIST; phase 0;
  canStart true; holderCount==1; holderAt(0)==H; H not excluded; mintFeeBps 30; minShare 1e18;
  `USDG6.balanceOf(VDIST) >= MIN_POT_USDG`; sender ETH >= MIN_ETH_WEI; sender holds all 7 required
  constituent amounts for gross 3.009027081 VMAG. Dry-run simulates deploy+approvals+attack with
  `forge script ... --fork-url "$RPC_URL" --sender "$SENDER" -vvvv` (no broadcast).
- Simulation/fork evidence: `evidence/fork_exploit_control.log` (8/8 PASS at pin 143752595, current
  negative + modeled pot-$2 positive + fair-only control + trigger/admin reverts),
  `evidence/fork_exploit_oldpin_143614000.log` (reproduces dossier numbers at old pin).
- Private-mempool submission: Robinhood has no public mempool/private relay; submit via official sequencer
  RPC `https://rpc.mainnet.chain.robinhood.com/` or trusted `PRIVATE_RPC_URL`; the attack is one atomic tx
  (deploy/approvals separate); sequencer FIFO; do not expose a large-pot attack to public mempool.
- Rollback/exit: attack reverts atomically on any failure (no constituent loss, gas only; approvals
  remain revocable); if deployed contract/approvals land but attack fails, no funds held by attack
  contract; retry after fixing pot/state; if attack succeeds, redeem B+L returns constituents to owner
  and USDG profit is sent to owner; cycle becomes Idle with nextDistribution + 7 days (604800s), so a
  repeat needs new pot.

## 10. Verdict and reasoning

**NO-GO (`no_go`) at current state.** The V2 `BasketDistributor` bug is real, immutable, and fork-proven
at block 143752595 (and 143614000), but the live USDG pot is only **$0.145571** (145,571 raw), well below
the **$1.447792** fee-only break-even (and $1.780342 fee+gas; ~$3+ all-in with constituent swap costs).
Executing now pays **$0.064806** (64,806 raw) vs a 30 bps mint fee worth **$0.644537**, net
**-$0.579731 before gas** and **≈ -$0.727770 after gas** (5M gas @ 20.014 gwei, ETH $1,479.43).
Current `canStart()` is true and `nextDistribution` is past, but **no permissionless trigger exists**:
the pot can only grow via an agent-only `BasketToken2.rebalance` sweep (agent `0x3a25...`, last rebalance
2026-10-08, dormant 74d); non-agent calls revert `NotAgent` (fork-proven). Historical cycle 1 paid
$616.333605 after a $616.325078 sweep, proving the trigger mechanism works but remains agent-timed.
All other 5 V2 distributors have 0 USDG pot; Trench is fixed; V1 baskets have no distributor; Vimen has no
cross-chain deployments. Dossier's stated `pot()`=145,571 was balance-only; stale `pot()` storage is
616,333,606 raw (paidOut 616,333,605). NAV drift explains fee value $0.643735→$0.644537.

**What flips the verdict:** observable agent `rebalance` sweep(s) raising `USDG6.balanceOf(VDIST)` to
**≥ ~$1.45** fee-only (conservative package guard **≥ $3.00** for gas + constituent swap costs), with
`holderCount()==1`, `holderAt(0)==H`, `phase Idle`, `canStart()` true, and live quote/exit still sane.
At that point the package is ready and the category would become `executable_within_budget` (capital
~$215.15 < $500, no lock), expected net = pot×4/8.985 − $0.644537 fee − gas/swap/repatriation (≈ +$0.074
at pot $2 before stock swap costs; larger at pot ≥$3). Until then it remains `no_go`.

Residual caveats: exact future trigger timing/pot UNVERIFIED (agent off-chain); exact constituent
acquisition/slippage for ~$215 UNVERIFIED (adds cost); flashloan depth UNVERIFIED/unnecessary; Trench
fixed behavior source-verified not fork-attacked.

## 11. Evidence index

- `evidence/pinned_block_143752595.json` — pinned header/hash/ts/baseFee/latest block.
- `evidence/raw_rpc_pinned_143752595.json` — raw RPC at pin for both findings (distributor/basket/token/factory/
  Trench state, code hashes, balances).
- `evidence/code_hashes.json` — runtime sizes/keccak (VMAG, VDIST, USDG6, factory, etc.) identical across pins.
- `evidence/vimen_siblings_pin.json` — all 6 V2 baskets/distributors, Trench vault/curve, V1 basket counts.
- `evidence/vimen_rebalance_cycle_history.json` — all VMAG `Rebalanced` events (29), total swept,
  historical cycle 1 events with block/timestamp details, latest rebalance block.
- `evidence/fork_exploit_control.log` — 8/8 PASS fork tests at pin 143752595 (current negative, pot-$2
  positive, manual double/fair controls, admin/agent revert controls).
- `evidence/fork_exploit_oldpin_143614000.log` — dossier-pin reproduction (fee $0.643735564, net
  -$0.578930 before gas; pot-$2 +$0.246636).
- `evidence/bridge_and_market_raw.json` — raw Across quotes (ETH→RH, USDC→USDG6 215/1000, USDG6→USDC
  1/890372/64806 too low), GeckoTerminal canonical USDG pools, DefiLlama prices.
- `evidence/eth_mainnet_funding.json` — mainnet Chainlink ETH/USD ($1,479.4314), gas 59,245,550 wei,
  depositEth estimate 92,957 gas, mainnet block 26,682,730.
- `evidence/calculations.json` — exact arithmetic for pin, fee/payout/break-evens, capital, delta vs dossier.
- `evidence/siblings_and_overlap.json` — duplicate/overlap check, sibling table, cross-chain check.
- `evidence/unverified.json` — UNVERIFIED items and exact blockers.
- `evidence/BasketDistributor_v2_source.sol`, `evidence/BasketToken2_source.sol`,
  `evidence/Trench_BasketDistributor_fixed_source.sol` — source artifacts.
- **UNVERIFIED blockers:** future agent rebalance timing/pot (off-chain agent; dormant 74d); realized
  constituent acquisition/slippage for ~$215 (not fork-quoted); flashloan pool depth/fee (unnecessary,
  not fork-proven); Trench fixed distributor not fork-attacked (source-verified).
