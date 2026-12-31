# EX-18 — Rezerve Money — Ethereum mainnet (AppStaking `buyPosition` declared-value front-run)

**Verdict:** NO-GO · **Category:** no_go
**Confidence:** HIGH · **State checked at:** 2026-12-22T00:22:35Z (Ethereum block 26682321)
**Dossier:** `extractables/conditional/EX-18-rezerve-money-appstaking-buy-frontrun.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

The bug is real and reproduces on a live fork at block 26682321: `AppStaking.increaseAmount(tokenId,0,X)`
allows a position owner to restore `declaredValue` at zero extra stake after `splitPosition`, and
`buyPosition` charges the buyer that declared value with no slippage/backing check. But the attack is
**purely a seller-side front-run of a third-party buyer's `buyPosition(tokenId)` transaction**. There
is no permissionless trigger: self-buy reverts (`Cannot buy your own position`), two attacker addresses
lose the 1% resell fee (13 RZR), and on-chain activity shows **zero `PositionSold` events since
2025-11-26T09:52:11Z** (26 all-time; last at block 23,882,144, ~2.9M blocks / ~391 days ago) and zero
direct AppStaking txs in the ~41h before pin. **Expected net now = $0** (no victim); the conditional
ticket (1,000 RZR armed, 1,300 RZR sale) would net **$540.98 face / ~$516.19 DEX-exit** if a genuine
buyer existed, with ~$431.28 minimum capital (fits $500) and a 3-day lock on the retained 990 RZR.
**Decisive blocker: requires a victim buyer who is not present; cannot manufacture the trigger.**

## 1. Dossier re-derivation against live state

- Protocol / chain: Rezerve Money AppStaking, Ethereum mainnet (chain ID **1**), pinned live block
  **26682321** (2026-12-22T00:22:35Z) vs dossier pin 26,677,439 (~4,882 blocks / ~16.3h earlier).
- Deployed addresses / hashes (raw in `evidence/rpc_reads.txt`):
  - `AppStaking` proxy `0xcD43c9c6ECCA33a0C3EF6E509f7559c5C5e46399` codehash
    `0xc85f3e28967e09e119e04ddca9f0308532ce9c7160c84de7fac1db2a6b4ccacd`.
  - EIP-1967 implementation slot at pinned block = `0x000...f5df434c01802d7629ae80985ed2e60b7f8a920a`
    (`0xF5df434c01802D7629AE80985ed2e60B7f8a920A`), codehash
    `0x343e35d38f099af0636b66dd92448bab7d51b74f436b672491c44349ce7b7b95` — identical to dossier.
  - RZR `0xb4444468e444f89e1c2CAc2F1D3ee7e336cBD1f5`; tracking token
    `0x5De77CCaBC90B4681E83D0588FB91A54f8F70AaF`; burner `0xc09efF55A915188A848aa8316Be36B5eF1096eE7`;
    authority `0x43A38A7Ba3417D675b7a78BF026A9cf6fA45417D` (`underEmergencyPause()=false`).
  - EIP-1967 proxy/impl bytecode hashes unchanged; verified source copied to
    `evidence/AppStaking.source.sol` (sha256 `a08cb71caa4711d1046928e9c19a479d61997f94c996a6c344e1d0cb3c579d8c`).
- Exact bug path (deployed verified source):
  - `increaseAmount` (line ~312): requires `addtionalDeclaredValue > 0 || additionalAmount > 0`; when
    `additionalAmount == 0` it skips token transfer, updates `taxPerSecond`, then
    `position.declaredValue += addtionalDeclaredValue` and clamps `amount>0`; zero extra RZR is accepted.
  - `splitPosition` (line ~372): splits `amount` and `declaredValue` pro-rata by `splitRatio` into a
    new NFT owned by `to`, leaving the original small.
  - `buyPosition` (line ~260): `price = position.declaredValue`, pulls `price` RZR from buyer, pays
    seller `price - resellFee` and burner `resellFee` (1%), transfers NFT; no minimum/maximum price
    parameter and no `declaredValue <= amount` check. `seller != msg.sender` is required.
- Live state reads at pinned block: `totalStaked=174087635622882362709041` (174,087.6356 RZR),
  AppStaking RZR balance `176365947288075862154208` (176,365.9473 RZR), `lastId=427`,
  `periodFinish=1761953411`, `rewardRate=8483258166344954`, RZR totalSupply
  `1469159625462227262449555`, burner RZR `10783444520183003704716`; authority
  `underEmergencyPause()=false`. `variables()` live: harbergerTaxRate `5%` (`0.05e18`),
  resellFeeRate `1%` (`0.01e18`), withdrawCooldownPeriod `259200` s (3 days), buyCooldownPeriod
  `86400` s (1 day), low/high demand 80%/95%, maxDepositFee 150%.
- Fork reproduction (`evidence/live_fork_test.log`, test `test_positive_frontrun`): seller creates
  1,000 RZR / declared 1,300 RZR, splits 99% (keeps 990 RZR / declared 1,287 RZR), restores declared
  1,300 RZR on ~10 RZR via `increaseAmount(...,0,1287e18)`; buyer pays 1,300 RZR; seller receives
  1,287 RZR; buyer gets 10 RZR amount; seller economic gain 1,277 RZR. Negative controls: self-buy
  reverts; two attacker addresses lose 13 RZR + gas; no-restore leaves buyer paying 13 RZR for 10 RZR
  (same 1.3x as entry) — all in `evidence/negative_controls.txt`.
- Is the path still reachable? Code/state/pause: yes, **if a buyer calls `buyPosition(tokenId)`**.
  No pause; but the trigger is third-party orderflow, not permissionless. On-chain `PositionSold`
  logs: 26 total, earliest block 23,286,265 (2025-09-04), latest block **23,882,144**
  (2025-11-26T09:52:11Z); zero logs in the last 5,000 blocks (Etherscan V2); zero direct AppStaking
  transactions in 26,670,000..26,682,321 (latest direct tx block 26,574,737, ~2026-12-07).
- Related Sonic legacy variant: proxy `0xd060499DDC9cb7deB07f080BAeB1aDD36AA2C650` points to
  implementation `0x7b2947621a72af5D4d0F60bD75d98552fA40D064` at Sonic block 84436383 (impl slot
  live); has same `buyPosition` price-from-declaredValue pattern per dossier, restore step differs;
  not fork-reproduced here (UNVERIFIED), related surface only.

### Difference table (dossier vs live at block 26682321)

| Item | Dossier (block 26,677,439) | Live (block 26,682,321) | Difference |
|---|---:|---:|---|
| Proxy / impl codehash | 0xc85f3e28... / 0x343e35d3... | identical | unchanged |
| totalStaked / lastId / rewardRate | 174087.6356 RZR / 427 / 8483258166344954 | identical | unchanged |
| resellFee / withdraw cooldown / pause | 1% / 3 days / unpaused | 1% / 3 days / `underEmergencyPause()=false` | unchanged |
| RZR price | $0.4303372679 (DefiLlama ts 1797840484) | **$0.4236350798** (ts 1797898078) | −1.56% |
| 1,300 RZR victim ticket face gain | ~1,277 RZR = $549.5 | 1,277 RZR = **$540.98** | live price lower |
| DEX-exit net at ticket | not computed | **$516.19** (buy $431.17, sell 1,287+990 RZR $947.47, gas $0.11) | dossier ignored round-trip swap slippage |
| Victim orderflow | "any position with a buyer-submitted buyPosition"; PoC `vm.prank` funded buyer | **0 live `PositionSold` since 2025-11-26; 0 direct txs in 41h** | decisive: no victim exists; dossier PoC fabricated buyer |
| Sonic legacy variant | same pattern, not reproduced | impl slot live, unchanged; not reproduced | related UNVERIFIED |

Dossier where wrong/imprecise: (1) it classifies the path as EXTRACTABLE / conditional HIGH while
resting entirely on an attacker-invented buyer in the PoC (`vm.prank`); there is no on-chain buyer
demand. (2) It reports face-value seller gain $549.5, ignoring DEX round-trip slippage (net ~$516)
and the 3-day lock on the 990 RZR retained stake (cash-only immediately liquid delta is +287 RZR
against the 1,000 RZR staked). (3) For a real front-run the attacker can inflate up to the victim's
balance/allowance, not just 1,300 RZR — the modeled ticket is illustrative, not the true max.

## 2. Cross-chain funding and repatriation (ETH treasury)

- Target chain is **Ethereum mainnet = the treasury chain**; chain ID 1, native gas token ETH. **No
  bridge is needed or used** for funding or repatriation; this avoids bridge contract/counterparty
  risk entirely.
- **ETH → RZR (arming capital):** Uniswap V2 Router02 `0x7a250d5630B4cF539739dF2C5dAcb4c659F2488D`,
  path ETH→WETH→RZR via pair `0xaa38D5755d313f03390Dce8b570fB01Cc591DfFd` (token0 RZR / token1 WETH,
  reserves 72,805.439767281466539029 RZR / 20.817184906614944011 WETH). Exact-out for 1,000 RZR
  costs 0.2907833229268544987 WETH = **$431.17** at ETH $1,482.79 (includes 0.3% fee + ~$7.54 price
  impact/slippage). Gas token ETH is already held; no bridge/CEX needed.
- **RZR → ETH (repatriation):** same Router02/pair RZR→WETH then unwrap WETH to ETH. At live
  reserves, 1,287 RZR → 0.3605325175 WETH ($534.59); 990 RZR → 0.2784455661 WETH ($412.88);
  separate exits total $947.47 (combined 2,277 RZR → 0.629479116 WETH = $933.39). Pair WETH-side
  liquidity $30.87k / total ~$61.8k; fallback Curve scrvUSD pool ~$3.6k (worse).
- **Net repatriated value (conditional on victim):** armed 1,000 RZR cost $431.17 + setup gas
  $0.11; victim sale yields 1,287 RZR cash + 990 RZR stake (3-day cooldown); exit both → $947.47 →
  **$516.19 net** before small unstaking gas/streaming tax (~0.5 RZR over 3 days ≈ $0.2). With no
  victim, net = −$0.11 gas and $431 capital parked in a position (recoverable after 3-day unstake).

## 3. Private mempool / front-running

- Ethereum mainnet requires private orderflow. The seller must observe a third-party pending
  `buyPosition(tokenId)` tx (if public mempool) and land `increaseAmount(tokenId,0,delta)` before it.
  Private submission: **Flashbots Protect** `REDACTED/fast`, **MEV Blocker**
  `https://rpc.mevblocker.io`, or bloXroute/Merkle/Titan. Exact command via package:
  `RPC_URL=REDACTED/fast MODE=inflate TOKEN_ID=<ID> VICTIM_CONFIRMED=YES
  CONFIRM_BROADCAST=YES ./submit.sh --broadcast` (key only in env). For strict ordering submit a
  Flashbots bundle via relay `eth_sendBundle` with `[signed_inflate_tx, signed_victim_tx]` in the
  same block (both txs signed locally by user; no keys in files/commands).
- Public-mempool warning: never submit the inflate tx publicly; searchers will see the inflated
  declaredValue and can warn the buyer, cause a revert, or copy the tactic against other buyers.
- Copycat/front-run analysis: only the token owner can call `splitPosition`/`increaseAmount`, so a
  third party cannot steal the seller's action; a copycat could only race the same buyer with a
  different token or inform the buyer. The decisive MEV issue is not theft from us but **victim
  privacy/orderflow absence**: if the buyer uses a private RPC or MEV-Share, we cannot see/order
  the tx; if the buyer re-simulates balances after our inflate (or wallet checks allowance), the
  buyer tx reverts; block builders may reorder/censor our bundle. We also cannot force a buyer to
  appear.

## 4. Flashloan feasibility

- **Atomic flashloan of RZR:** impossible as a trigger. Even if RZR were lendable, flashing RZR to
  create/split/inflate (or to buy) would have to be repaid in the same tx, but the theft requires a
  **separate victim buyer tx** to land after we own the position; an atomic flashloan cannot hold a
  position across another user's transaction. No verified RZR flashloan lender (Aave V3/Balancer/
  Morpho) on Ethereum was found for RZR; provider UNVERIFIED/none.
- **Acquisition-only flashloan:** unnecessary — 1,000 RZR costs $431.17, fits the $500 budget;
  borrowing costs/availability add friction for no benefit.
- **LP/receipt/PT-token flashloan:** no relevant RZR LP/receipt/PT market; not applicable.
- **Collateralized loop:** no loop; each victim requires a new buyer tx and a seller-owned token;
  no recursive collateral path.
- **Non-atomic substitute:** simply hold RZR/capital (or pre-arm position) and wait for a real
  buyer; that is the only path and it is exactly what is missing. Verdict: **not feasible /
  unnecessary (capital fits budget; lever requires victim orderflow)**; provider "", fee $0.

## 5. Minimum capital and loopability

- All-in minimum capital to arm the documented 1,000 RZR / 1,300 declared ticket:
  - Buy 1,000 RZR via Uniswap V2: **0.2907833229 WETH = $431.17** (spot $423.64 + $7.54 fee/slippage).
  - Setup gas measured at fork: createPosition 395,669 + splitPosition 399,439 + increaseAmount
    143,658 + approve ~40,000 = 984,766 gas (liquid RZR approve adds ~40k; total ~1.025M);
    at 75,002,072 wei (0.075 gwei snapshot) = 0.0000739–0.0000769 ETH = **$0.110–$0.114**.
  - Total **$431.28** — fits $500 (headroom ~$68.7); no shortfall. Smaller positions scale capital
    and profit linearly; dust positions cannot clear gas/4-decimal RZR amounts.
- Loopability: **false, 0 loops**. Binding constraint is a third-party buyer tx per token; no
  permissionless way to manufacture a buyer. Self-buy reverts; two attacker addresses round-trip at
  −13 RZR (1% resell fee) + gas. Profit per victim at the modeled ticket = $516.19 DEX-exit net
  (face $540.98); cumulative only by finding multiple independent victims. Stop condition: no
  pending/confirmed victim `buyPosition`; time-box arming, otherwise unstake after 3 days.

## 6. Maximum profit and siblings

- At live state the only executable profit now is **$0** (no victim). Conditional on a 1,300 RZR
  victim `buyPosition` against an attacker-owned restored token: seller economic gain 1,277 RZR =
  **$540.98 face**; after buying 1,000 RZR for $431.17, selling 1,287 RZR cash ($534.59) and
  unstaking/selling 990 RZR ($412.88) after 3 days, **net $516.19** (combined single sale $502.10).
  Per-victim upper bound is not fixed at 1,300: a front-run can raise declaredValue up to the
  victim's RZR balance/allowance (subject to victim tx gas/simulation). Hard caps: victim RZR
  balance/allowance and RZR exit liquidity (~$30.9k WETH side of pair; selling >~20k RZR moves
  price materially). Buyer loss at 1,300 ticket = ~1,290 RZR = $546.49; burner fee 13 RZR = $5.51.
- Arithmetic shown: V2 exact-out formula and sell formula in `evidence/calculations.txt`; fork gas
  and state in `evidence/live_fork_test.log`.
- Sibling table:

| Target | Chain | Address | TVL / liquidity | Estimated extractable | Status | Evidence |
|---|---|---|---:|---:|---|---|
| AppStaking Ethereum (primary) | Ethereum | `0xcD43...6399` | 174,087.6 RZR staked; 176,365.9 RZR held; 427 positions | $0 now; $516.19 net per modeled victim (face $540.98) | live code/state; NO victim orderflow | `rpc_reads.txt`, `live_fork_test.log`, `activity_summary.txt` |
| AppStaking Sonic legacy | Sonic (146) | proxy `0xd060...C650` impl `0x7b2947...D064` | not measured | not evaluated | related pattern; impl live; not fork-reproduced | `rpc_reads.txt` note / `unverified.txt` |
| Staking4626 lstRZR secondary observation | Ethereum | `0xB33f...52CB` (impl `0xD694...Af5`) | ~124.9k lstRZR supply; ~14.2k RZR gap per dossier | not reproduced | separate issue; `harvest()` onlyExecutor; UNVERIFIED | dossier note / `unverified.txt` |
| RZR exit market | Ethereum | Uniswap V2 pair `0xaa38...DfFd` | 72,805 RZR / 20.817 WETH (~$61.8k) | caps exit size | live | `rpc_reads.txt` |
| Other positions/markets | Ethereum | token IDs 1..426 | lastId 427 | none active | no `PositionSold` since 2025-11-26 | `positionsold_events.json`, `activity_summary.txt` |

Duplicate/overlap check: `grep -ril "rezerve\|appstaking\|RZR" extractables/` returns only EX-18;
`pocs/INDEX.csv` lists only EX-18; no other report overlaps.

## 7. Timing, locks and maturity

- Exact gate: a third-party buyer transaction `buyPosition(tokenId)` (and the buyer's approval/
  balance) against a token we own. Next occurrence is **unknown / off-chain demand**; cannot be
  triggered permissionlessly (self-buy reverts; cannot force a buyer). Historical frequency: 26
  sales over ~83 days (2025-09-04..2025-11-26), then **none for ~391 days** up to 2026-12-22 — very
  low and currently zero orderflow. On-chain monitoring command: watch `PositionSold`/pending
  `buyPosition` selector `0x0fd9eab4`; private-mempool/own-node needed to see pending victims.
- Locks >24h: retained 990 RZR split NFT is locked behind `withdrawCooldownPeriod = 259,200 s`
  (3 days) if exited via `startUnstaking`→`completeUnstaking`; 1,287 RZR sale cash is liquid
  immediately. If a sale happened at T0 = 2026-12-22T00:22:35Z, `startUnstaking` at T0 gives
  `withdrawCooldownEnd = 1,798,158,155` = **2026-12-25T00:22:35Z**; full economic realization
  matures then. Shorten/bypass: sell the split NFT to another buyer (needs another victim) or
  accept a discount OTC; no receipt/borrow market for RZR positions. Profit at maturity same
  $516.19 net (plus price exposure over 3 days).
- Dated calendar (conditional; gate absent means never starts):
  - T0 2026-12-22T00:22Z: preflight; verify a real third-party pending `buyPosition(tokenId)` for a
    token we own (currently none) — if absent, DO NOT ARM.
  - T0+δ: arm (approve, create 1,000/1,300, split 990, restore 1,300 declared) if not already done.
  - Victim block B: submit inflate (`increaseAmount(tokenId,0,delta)`) privately before victim tx
    (Flashbots bundle); victim tx executes; seller receives 1,287 RZR cash in block B.
  - T+0..minutes: sell 1,287 RZR→WETH→ETH ($534.59 gross).
  - T+~minutes: call `startUnstaking` on newTokenId (990 RZR stake).
  - T+3 days = **2026-12-25T00:22Z**: `completeUnstaking` 990 RZR; sell→WETH→ETH ($412.88 gross);
    total DEX-exit net ~$516.19 (minus small gas/streaming tax).

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Counterparty/victim: no real buyer `buyPosition` tx exists | H (0 sales ~391d; none live) | H (zero revenue) | Do not arm without confirmed live victim tx; monitor mempool/PositionSold | Decisive NO-GO blocker; cannot manufacture trigger |
| Smart contract: bug fixed/paused/upgraded (governor/guardian emergency pause) | L–M | H | Preflight reads impl hash, `underEmergencyPause`, variables; code hash pinned | Admin can pause/upgrade; impl owner not renounced |
| Smart contract: tx revert/rounding/tax/cooldown | L | M | Fork-tested exact deployed bytecode; params bounded; ownerOf checks | 1-wei split rounding; tax accrual on inflated declared value (~0.53 RZR/3d) |
| Market: RZR price drop / exit slippage over 3-day lock | M | M | Sell 1,287 RZR cash immediately; exit stake at maturity; monitor pair depth | RZR is volatile; pair WETH side ~$30.9k; price could fall 10–50% |
| Execution: inflate tx not ordered before victim | H (if victim uses private RPC/re-simulates) | H | Private bundle `[inflate, victim]` via Flashbots; priority fee; inspect victim allowance | If victim tx private or wallet simulation sees inflation, victim reverts and we hold dust + gas loss |
| MEV/copycat: searchers see strategy/buyer; builder censorship | H if public mempool | H | Private submission only; do not use public mempool; atomic-ish bundle | Other sellers can compete for same buyer; builder can drop bundle |
| Bridge: none (Ethereum treasury chain) | L | L | None needed; RZR/WETH on-chain only | No bridge risk |
| Regulatory/legal: RZR token/securities, jurisdiction, sanctions | L–M | M | Permissionless on-chain; no KYC/CEX; counsel if material size | Token classification/legal risk; not the binding blocker |
| Operational/key: key handling, nonce, RPC | L | H | Env-only keys, chain-id/confirm gates, dry-run, local signing | User error / RPC outage; not blocking |

Worst-case loss: if you arm without a victim, you spend ~$0.11 gas and lock ~$431 of RZR for at
least 3 days (recoverable after cooldown minus ~0.5 RZR streaming tax and gas, but exposed to RZR
price decline; a 50% RZR drop = ~$215 unrealized loss). If a buyer tx is targeted but reverts after
inflate, you still hold the inflated position (tax accrual 5%/yr on declared value; can unstake
after 3 days) and lose gas/bundle fees (~$0.10–$1). There is no scenario where the victim pays
without a real buyer; worst-case capital-at-risk ≈ **$431 + gas** until unstaked.

## 9. Execution package

- Files: `broadcast/README.md`, `run.sh`, `submit.sh`, `foundry.toml`,
  `src/RezerveFrontRunExecutor.sol`, `script/RezerveFrontRun.s.sol`, `unsigned_txs.json`,
  `calldata/approve_staking_max.txt`, `calldata/increaseAmount_token427_restore_1287e18.txt`,
  `calldata/buyPosition_token427.txt`.
- Default read-only preflight: `RPC_URL=https://ethereum-rpc.publicnode.com ./run.sh` (prints
  emergencyPause=false, totalStaked, lastId, variables, no state change).
- Dry-run arm simulation (no broadcast): `MODE=arm SENDER_ADDRESS=0xe97493f0999F14D0F38293b55a316Cf22af0b53c
  RPC_URL=https://ethereum-rpc.publicnode.com ./run.sh` (verified: 4 txs simulated, tokenId 427,
  newId 428, restore 1,287e18 declared; `SIMULATION COMPLETE...`).
- Dry-run inflate simulation: `MODE=inflate TOKEN_ID=<OWNED_ID> TARGET_DECLARED_VALUE_WEI=<WEI>
  SENDER_ADDRESS=<OWNER> ./run.sh` (required; owner/cooldown checks).
- Broadcast (currently NO-GO; hard-gated): `CONFIRM_BROADCAST=YES VICTIM_CONFIRMED=YES MODE=inflate
  TOKEN_ID=<OWNED_ID> PRIVATE_KEY` in env then `./submit.sh --broadcast`; run.sh refuses without
  both confirmations, chain id 1, unpaused state, and non-preflight mode.
- Expected output / abort conditions: preflight values above; arm aborts on insufficient RZR/bad
  params; inflate aborts on not owner / in cooldown / target<=current; broadcast aborts if victim
  not confirmed. Private-mempool route: `RPC_URL=REDACTED/fast` (or MEV Blocker)
  plus optional Flashbots `eth_sendBundle` ordering with the victim raw tx.
- Rollback/exit: if arm lands with no buyer, `startUnstaking` both tokens, wait 3 days (259,200s),
  `completeUnstaking` to recover RZR; sell 990+10 RZR on V2; inflated small token accrues 5%/yr
  harberger streaming tax on declared value (capped by amount). If inflate lands without buyer,
  same unstake path; never self-buy. If victim tx lands after inflate, sell cash 1,287 RZR and
  unstake 990 RZR after 3 days.
- Simulation evidence: `evidence/live_fork_test.log`, `evidence/broadcast_preflight.log`,
  `evidence/broadcast_arm_dryrun.log`; fork test source `evidence/fork_tests/RezerveLive.t.sol`.

## 10. Verdict and reasoning

**NO-GO — category `no_go`.** The code defect is real and fork-proven (declaredValue can be
restored at zero extra stake; `buyPosition` prices from declaredValue with no buyer slippage), and
capital $431.28 fits $500 (no capital gate), token RZR is liquid (Uniswap V2 ~$61.8k), and no bridge
is needed. But the **single decisive blocker** is that exploitation requires a third-party buyer
`buyPosition(tokenId)`:
- Attacker cannot self-buy (`Cannot buy your own position` reverts).
- Two attacker addresses round-trip at −13 RZR (−$5.51) plus gas; no victimless profit.
- On-chain demand is absent: 26 `PositionSold` events all-time, latest 2025-11-26T09:52:11Z (block
  23,882,144), zero in ~391 days; zero direct AppStaking txs in the 41h before pin. There is no
  permissionless way to manufacture a victim; the dossier's PoC fabricated the buyer with `vm.prank`.
- Expected net now = **$0**. Conditional modeled ticket (if a buyer existed): face $540.98 /
  DEX-exit net $516.19, min capital $431.28, 3-day lock on 990 RZR (maturity 2026-12-25T00:22:35Z).
- **What would flip to GO:** a verifiable live third-party buyer orderflow — e.g., a pending
  `buyPosition(tokenId)` tx for a token we own (or a real active marketplace/buyer committing to a
  tokenId) — at a price/allowance where the 1% fee and 3-day exit are acceptable. With such a
  victim, a private Flashbots bundle front-run would qualify as `executable_within_budget` (capital
  ~$431 < $500, immediate cash, 3-day retained-stake maturity), but without it the dossier remains
  a victim-dependent conditional that fails the "requires a victim who will not act" NO-GO rule.
- Residual caveats: no live mempool visibility from read-only RPC; 1,300 RZR ticket is illustrative
  (real max bounded by victim allowance/balance and RZR exit depth); Sonic legacy variant and
  Staking4626 observation not reproduced (UNVERIFIED).

## 11. Evidence index

- `evidence/pinned_block_26682321.json` — raw Ethereum block header (hash 0xfe246449...e1e5, timestamp 1797898955).
- `evidence/rpc_reads.txt` — chain id, EIP-1967 slot, code hashes (latest read; impl slot pinned),
  totalStaked/lastId/periodFinish/rewardRate/variables, authority pause=false, token balances,
  RZR/WETH reserves, gas.
- `evidence/positionsold_events.json` — all 26 PositionSold logs from Etherscan V2; `txlist_latest_page.json` —
  latest direct txs; `activity_summary.txt` — parsed timestamps/counts/no-activity summary.
- `evidence/defillama_prices.json` — ETH $1482.7917134 / RZR $0.4236350798 snapshots.
- `evidence/live_fork_test.log` — Foundry fork at block 26682321: positive front-run, gas, negative controls
  (self-buy, two-address loss, no-restore).
- `evidence/fork_tests/RezerveLive.t.sol`, `prior_RezerveAppStakingFrontRun.t.sol` — exact test sources.
- `evidence/AppStaking.source.sol` — verified source copy (sha256 `a08cb71c...579d8c`).
- `evidence/calculations.txt`, `negative_controls.txt`, `bridge_and_exit.txt`, `unverified.txt` — arithmetic, controls, routes,
  and UNVERIFIED blockers.
- `evidence/broadcast_preflight.log`, `broadcast_arm_dryrun.log` — exact `run.sh` dry-run outputs (no broadcast).

**UNVERIFIED blockers (exact):** live pending mempool has no observable `buyPosition` tx (public RPC
cannot inspect mempool; no own node/private feed); off-chain Rezerve UI/API buyer intent not checked;
victim's exact RZR balance/allowance unknown (no victim); Uniswap V2 router swap execution not
fork-run (exact constant-product math from live reserves); Sonic legacy AppStaking exploit not
fork-reproduced (impl slot/codehash only); Staking4626 lstRZR observation not re-tested; gas prices
and USD prices are snapshots; broadcast/private-bundle not executed (read-only campaign).
