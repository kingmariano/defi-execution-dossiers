# EX-288 — Papparico Finance — Cronos

**Verdict:** NO-GO · **Category:** no_go
**Confidence:** HIGH · **State checked at:** 2026-12-30T01:35:20Z / block 114731770
**Dossier:** `extractables/executable_now/EX-288-papparico-finance-fpp-vault-cashback.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

`PapparicoVaults.deposit(1 wei, V_48M)` awards 5 FPP to every fresh address, and
`PapparicoBullishPools.cashback` converts FPP into MERY/CORGIAI/xPPFT/PPFT from
protocol-owned pools. The bug is live at fresh Cronos block **114731770** and a
fresh fork executes it: 48 CREATE2 children drain **979,400 MERY + 220 CORGIAI**,
sold on VVS for **$1.177985 USDC**. After live gas ($0.2794) on-chain net is
**$0.8985**; after ETH→Cronos→ETH bridge fees it is **~$0.8209**. This is below the
**$5 GO floor**, and **all four enabled cashback pools combined are worth only
$3.172604 gross even with zero gas**; the remaining two pools are disabled with zero
balance. Verdict: **NO-GO (`no_go`)**, economic only — the bug is real.

## 1. Dossier re-derivation against live state

- **Protocol/chain:** Papparico Finance on Cronos (chain id 25), pinned at block
  **114731770** (`0x6d6aafa`, hash `0x80595f8236b6abfa3203320573f8e23fab3e139050dea91d4fd39fd4af4667e7`,
  timestamp `2026-12-30T01:35:20Z`), vs dossier pin 114413199 (2026-12-28T04:59:35Z).
- **Deployed code unchanged** (`evidence/live_state_fresh.json` `codes`):
  Vaults `0x828c…d11e` runtime 20,041 B `0x9f94…c75686`; FPP `0x1e5b…82aa`
  6,036 B `0x84ce…7ce6d`; BullishPools `0xb1cf…a234` 11,562 B `0x6386…f71766`;
  PPFT `0x59ba…a260` 10,851 B; MERY `0x3b41…6d4d`; CORGIAI `0x6b43…57d0`;
  xPPFT `0x9611…bc1c`; WCRO `0x5c7f…1ae23`. All match dossier hashes.
- **Bug path in deployed code:** `PapparicoVaults.deposit` lines 124–129:
  `if (userIds[msg.sender] == 0) { ++idCounter; userIds[msg.sender]=idCounter; users.push(msg.sender); frequentPoints.addPoints(msg.sender, calculateFrequentPlayerPoints(_vType)); }`
  with `_vType=4 (V_48M)` returning 5 points and no minimum deposit check.
  `PapparicoBullishPools.cashback` (nonReentrant, enabled-pool check, FPP usePoints)
  transfers `ratio * fpp / 1e18` of the pool token.
- **Live state at fresh pin:** Vaults initialized true; `idCounter=384`
  (unchanged); `totalPointsUsed=9133` (unchanged); FPP roles `SOURCE_BENEFIT`→Vaults
  and `TARGET_BENEFIT`→Bullish both true. Bullish balances: MERY **982,050**,
  CORGIAI **62,120**, PPFT **6,934,020**, xPPFT **53,615** (all unchanged from
  dossier); ratios MERY `4150e18`, CORGIAI `55e18`, PPFT `1430e18`, xPPFT `5e18`,
  all enabled; disabled pools WCRO `73261580` (balance 0) and MOON `55332117`
  (balance 0). Vaults PPFT custody decreased by 8,727.953451 PPFT and
  `totalDepositedAllUsers` by 8,427.117556 PPFT since dossier pin due to user
  withdrawals — **does not affect cashback pools or the exploit**.
- **Live fork execution (`evidence/forge_fresh_exploit.log`, `broadcast_dryrun.log`):**
  48 children → 979,400 MERY + 220 CORGIAI; VVS swaps yield
  `1,174,117 + 3,868 = 1,177,985` raw USDC = **$1.177985**. MERY pool left 2,650
  MERY; CORGIAI pool left 61,900 CORGIAI.
- **Differences vs dossier:**

| Dossier claim (block 114413199) | Fresh live (block 114731770) | Effect |
|---|---|---|
| gross $1.246571 (DefiLlama marks) | **$1.177985** live VVS route | dossier overstates by $0.0686 |
| net $0.960984 on-chain | **$0.898518** on-chain; **$0.820898** after bridge | still <$5 |
| "xPPFT has no DEX pair" | **wrong:** VVS xPPFT/WCRO pair `0xA99F…b179` and xPPFT/USDC `0x647E…0FFd` exist; full 53,615 xPPFT only yields $0.578643 and needs ~2,145 children | adds $0.58 theoretical gross, still total $3.17 <$5 |
| Vaults PPFT custody / totalDeposited | 8,727.95 / 8,427.12 PPFT lower | unrelated user withdrawals |
| "MERY/CORGIAI pools unchanged" | confirmed | — |
| Net positive at pin (MEDIUM) | positive $0.90 but **<$5** | NO-GO under campaign rule |

## 2. Cross-chain funding and repatriation (ETH treasury)

- **ETH → Cronos:** Relay quote `0.0005 ETH` ($0.772619) → **23.484220476548887281 CRO**
  (out $0.735573, impact $0.037046, ETA ~1 min, chain 1→25); `0.01 ETH` →
  482.0000 CRO (out $15.097205, impact $0.317711). Saved raw:
  `evidence/bridge_quotes_relay.json`. Asset: native CRO; fee/spread ~4–5% at small
  size. Fallback: Crypto.com/CEX ETH→CRO withdrawal (KYC; fixed fee) or Cronos
  Bridge web app (bridge fee waived per docs, network gas only; exact CEX route
  min UNVERIFIED).
- **Gas token:** CRO native; 0.0005 ETH yields 23.48 CRO, enough for ~8.94 CRO gas +
  0.001 CRO swap; leftover ~14.54 CRO sold to USDC on VVS for ~$0.4533.
- **Cronos → ETH:** MERY/CORGIAI → USDC on VVS (`getAmountsOut`/fork swaps), then
  Relay `USDC Cronos → USDC Ethereum`: **2 USDC → 1.958611 USDC** (fee $0.037801,
  ETA ~4 min; 10 USDC → 9.917073, fee $0.0651). Fallback: Crypto.com/CEX USDC/CRO
  withdrawal (KYC + withdrawal fee > profit) or official Cronos Bridge USDC route
  (fee/limits UNVERIFIED). Inbound USDC contract `0xc212…0c59` (6 decimals).
- **Net repatriated value:** gross $1.177985 − gas $0.279435 − swap input $0.000031
  = $0.898518 on-chain; funding+return bridge cost ~$0.037+$0.038 ≈ $0.075 brings
  ETH-treasury net to **$0.8209** before Ethereum L1 submission gas. Every route is
  far below $5; fixed bridge/L1 costs further erode or exceed the profit.

## 3. Private mempool / front-running

- **Cronos has no Flashbots Protect, MEV Blocker, bloXroute bundle endpoint or
  public builder relay.** Transactions enter the Cronos Tendermint/Ethermint
  validator mempool via the RPC; there is no standard private bundle. Use your own
  or a validator-operated `PRIVATE_RPC_URL` (`submit.sh --broadcast` requires it),
  keep deploy + attack scripted, and note a public RPC operator/validator can see
  pending calldata.
- **Copycat analysis:** the attack calldata is fully visible once published; a
  searcher could replay the same `attack()` with a higher gas price and capture the
  MERY/CORGIAI. Because the entire extractable value is **$1.18 gross / $0.90 net**,
  front-running is not economically rational after ~$0.28 gas, but it would still
  deny the attacker. Mitigation: private/own RPC, single atomic attack tx; no bundle
  API exists on Cronos.

## 4. Flashloan feasibility

1. **Atomic flashloan of required asset (PPFT):** **unnecessary — capital is dust.**
   Required principal is 48 wei PPFT (worth ~$2e-24) + 0.001 CRO swap ($0.000031) +
   ~$0.2795 gas = ~$0.28, far under $500. Provider checks at pin
   (`evidence/lender_checks.json`, `live_state_fresh.json`): Aave V3 shared
   PoolAddressesProvider `0xa976…3CDb` code 0; Uniswap V3 factory `0x1F98…F984` code
   0; Morpho Blue `0xBBBB…FFCb` code 0; canonical Balancer Vault `0xBA12…F2C8` has
   1,456 B code but `flashLoanFeePercentage()` returns empty/non-decodable and PPFT
   balance 0 (not a usable Balancer Vault). VVS WCRO/PPFT pair `0xb036…09b7` exists
   with 55,660 WCRO / 37.07B PPFT reserves and supports Uniswap-V2-style `swap()`;
   borrowing 48 wei from it would add a 0.3% fee with zero benefit. **No flashloan
   needed.**
2. **Acquisition-only flashloan:** unnecessary; 0.001 CRO buys ~663 PPFT and the
   leftover returns to caller as dust. Own capital $0.001 CRO.
3. **LP/receipt/PT token flashloan:** not applicable — FPP is a non-transferable
   accounting point awarded by Vaults; no LP/PT token exists.
4. **Flashloan + collateralized loop:** not applicable — FPP is not collateral and
   each fresh address gets 5 FPP once; pooling flash capital cannot scale it.
5. **Cross-chain / non-atomic variant:** not applicable — exploit is single-tx atomic
   on Cronos with no lock beyond 48 wei PPFT dust.
6. **Final determination:** **unnecessary** (`flashloan_feasible=false`,
   `flashloan_provider=none`, `flashloan_fee_usd=0`).

## 5. Minimum capital and loopability

- **All-in minimum:** 0.001 CRO swap ($0.00003) + ~8.94 CRO gas ($0.2794) +
  bridge funding. Live Relay quote for 0.0005 ETH = **$0.772619**, which yields
  23.48 CRO and covers all gas/swap; practical ETH-treasury minimum **~$0.77**.
  Fits the **$500** budget; **no shortfall** (failure is economics, not capital).
- **Loopability:** not loopable. Only current cashback pool balances are finite:
  MERY supports 47 full children + one mixed child; extra CORGIAI children are
  **net-negative** (457,221 gas = $0.005414 cost vs 275 CORGIAI = $0.004835,
  −$0.000579/child); PPFT needs ~970 children for $0.324; xPPFT needs ~2,145
  children for $0.579; all gas-negative. One pass is optimal: loops=1 (not a
  repeatable stream), **cumulative max $0.8985 on-chain / $0.8209 after bridge**,
  never reaches $5. A new pool created by admin could add value but is not live,
  permissionless, or guaranteed — no maturity route.

## 6. Maximum profit and siblings

- **Optimized live max:** one 48-child pass + VVS exit = **$1.177985 gross,
  $0.898518 on-chain net, $0.820898 all-in after bridge**, before Ethereum L1 gas.
  Larger sizes do not exist: total balances of all four enabled pools sell for
  **$3.172604** (`calculations.md`/`calculations.json`), so even zero-gas maximum is
  <$5. `max_profit_usd` recorded as $0.898518 (best-case on-chain net).
- **Sibling table:**

| Target | Chain | Address | Live balance / liquidity | Est. extractable (gross) | Status | Evidence |
|---|---|---|---|---:|---|---|
| MERY pool 33423211 | Cronos | Bullish `0xB1CF…a234` / MERY `0x3b41…6d4d` | 982,050 MERY; MERY/USDC & MERY/WCRO deep | $1.177274 max | enabled, unchanged, gas-viable only MERY | `live_state_fresh.json`, `calculations.json` |
| CORGIAI pool 76523211 | Cronos | CORGIAI `0x6b43…57d0` | 62,120 CORGIAI; CORGIAI/USDC 1.766B vs 31,152 USDC | $1.092272 max | enabled; extra children gas-negative | same |
| PPFT pool 32165789 | Cronos | PPFT `0x59ba…a260` | 6,934,020 PPFT; PPFT/WCRO 37.07B vs 55,660 WCRO | $0.324415 max | enabled; ~970 children gas-negative | same |
| xPPFT pool 32168512 | Cronos | xPPFT `0x9611…bc1c` | 53,615 xPPFT; xPPFT/WCRO 21.64M vs 7,511 WCRO | $0.578643 max | enabled; ~2,145 children gas-negative; dossier "no pair" wrong | same |
| WCRO pool 73261580 | Cronos | WCRO `0x5c7f…1ae23` | 0 balance | $0 | **disabled** (`isEnabled=false`) | same |
| MOON pool 55332117 | Cronos | MOON `0x46E2…AB9A` | 0 balance | $0 | **disabled** | same |
| Other chains | — | 86 deployments inventory | only Cronos | $0 | no cross-chain contracts | `addresses/papparico-finance.json` chains={cronos} |

- **Duplicate/overlap check:** searched all 416 `pocs/INDEX.csv` entries and all
  existing `EX-*` reports for Papparico addresses/protocol; only EX-288 itself.
  No sibling/duplicate EX. Total caps by pool liquidity and gas, not bridge/legal.

## 7. Timing, locks and maturity

- **Gate:** none; first-deposit award and cashback are permissionless and immediate
  at any block while pools are enabled and funded. No oracle/epoch/keeper/victim.
- **Locks:** each child's 1 wei PPFT deposit is locked under V_48M (48-month vault
  term), but the locked amount is 48 wei total (~$2e-24), irrelevant. No >24 h lock
  on profit; maturity_days=0, maturity_date="".
- **Calendar:** T0 (any block now, preflight state gate) → deploy sweeper (~0.9M
  gas) → attack + VVS exits (~22.6M gas, one tx) → USDC received same block →
  Relay USDC→Ethereum (~4 min ETA) → ETH treasury. No time await increases profit;
  pool balances are static until someone else drains; delaying only adds
  front-run/state-change risk. No permissionless way to add new funded pools.

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract: Vaults/Bullish pause, role/ratio/rate change, admin disables pool or upgrade | L | H | Preflight checks roles/ratios/enabled/pool balances; abort on any change | Admin EOA `0x3837…` can disable pools at any moment; low practical due dead protocol |
| Smart contract: deposit/cashback reverts (deposit 0, no points, wrong vType) | L | L | Use 1 wei V_48M, prefund child, verified fork | none material |
| Market: MERY/CORGIAI price or VVS liquidity falls / slippage | M | M | Live `getAmountsOut`; cap size; immediate same-tx swap | Already net $0.90; <$5 by wide margin |
| Market: bridge spread/fees exceed $0.82 and kill profit | H | H | Use Relay quotes; would need own CRO; still <$5 even zero bridge | Route economic failure |
| Execution: RPC 429/archive failure, nonce/ordering, deploy succeeds attack fails | M | L | Local cache/retry or own RPC; atomic attack tx; empty sweeper has no funds | Gas loss only ~9 CRO ($0.28) |
| MEV/front-running: copycat sees pending attack calldata | M | M | No private relay on Cronos; use own/validator RPC; atomic tx | Copycat could steal $1.18 gross; no harm to non-participant |
| Bridge: Relay/Cronos Bridge failure, wrapped-asset or CEX KYC withdrawal block | L | M | Fallback Cronos Bridge/CEX; keep funds on Cronos or abandon (max $0.77) | Bounded ≤$0.77 |
| Regulatory/legal: CEX KYC/sanctions, tax reporting, circumvention of protocol terms | M | L | Use self-custody/on-chain routes; consult counsel; tiny amount | Reputation/legal risk may exceed $0.82 |
| Counterparty/admin: deployer EOA admin keys, protocol abandoned, token blacklist/upgrade | M | L | Check code/slots preflight; small size; no approval beyond 1 wei PPFT | Admin can freeze/disable at will |
| Token behavior: MERY/CORGIAI/USDC transfer hooks/taxes/rebase | L | M | Live fork swaps succeeded; exact balance deltas verified | Non-standard behavior on future pools only |

- **Worst-case loss:** ~$0.77 mathematical maximum (0.0005 ETH funding quote) if
  bridging and attack fail; on-chain-only loss is ~9 CRO ($0.28) gas. No principal,
  no flashloan, no locked capital beyond 48 wei PPFT dust. Upside $0.82 never covers
  the risk or $5 floor.

## 9. Execution package

- `broadcast/src/PapparicoSweeper.sol` — deployable executor: swaps CRO→PPFT via VVS,
  spawns 48 CREATE2 `PapparicoChild` contracts (each 1 wei PPFT → 5 FPP → cashback),
  sells MERY/CORGIAI→USDC, refunds leftover PPFT to caller.
- `broadcast/script/Exploit.s.sol` — Foundry script with `DRY_RUN=true` default
  (fork simulation, no key) and broadcast path reading `PRIVATE_KEY` from env,
  checking `CONFIRM_BROADCAST=true`, chain 25, sender balance ≥10 CRO, preflight
  state exactness, and asserting 48 children / USDC >$1.15.
- `broadcast/submit.sh` / `run.sh` — guarded launcher; dry-run default; broadcast
  requires `CONFIRM_BROADCAST=YES_BROADCAST_EX-288`, `PRIVATE_KEY`,
  `PRIVATE_RPC_URL` chain 25. `broadcast/unsigned_txs.json` holds unsigned deploy +
  attack tx reference JSON (actual compiled bytecode/calldata). `broadcast/README.md`
  has copy-paste commands, addresses, explorer links, preflight/abort conditions.
- **Exact dry-run command:** `cd broadcast && ./submit.sh --dry-run` (or
  `DRY_RUN=true forge script script/Exploit.s.sol:ExploitScript --fork-url "$RPC_URL" --fork-block-number 114731770 --gas-limit 60000000 -vv`).
  Verified output in `evidence/broadcast_dryrun.log`: `spawned_children: 48`,
  `usdc_out_units: 1177985`, MERY left `2650e18`, CORGIAI left `61900e18`.
- **Simulation evidence:** `evidence/forge_fresh_exploit.log` (independent fork test
  at pin), `evidence/broadcast_dryrun.log`, `evidence/submit_dryrun.log`.
- **Private-mempool submission:** no Cronos private relay; set `PRIVATE_RPC_URL` to
  your own/validator RPC and run `./submit.sh --broadcast`. Never expose key.
- **Rollback/exit:** attack is atomic; if it reverts no funds move. If deploy lands
  and attack fails, sweeper holds nothing; redeploy/retry or abandon. Worst loss is
  gas ~$0.28.

## 10. Verdict and reasoning

- **Verdict: NO-GO (`no_go`), confidence HIGH.** The bug is genuine and live, but
  (1) maximum on-chain net at fresh pin is **$0.8985**; all-in after bridge is
  **$0.8209**, far below the **$5** GO floor; (2) the sum of all four enabled pool
  balances at live VVS exit is **$3.172604 gross**, so no optimization can reach $5
  even at zero gas; extra CORGIAI/PPFT/xPPFT children are gas-negative.
- **What would flip the verdict:** substantial new cashback-token funding in enabled
  pools (e.g. >~$6–7 of liquid MERY/CORGIAI at current gas), materially lower Cronos
  gas/CRO price (gas is ~$0.28, still would need ~5–6× more pool value), or a
  zero-fee/on-Cronos exit; none exists now. Also a fresh pool with sane value and
  ratio would need a new assessment.
- **Residual caveats:** official Cronos Bridge exact USDC route/min UNVERIFIED;
  evidence uses live Relay quotes; Ethereum L1 deposit/withdraw gas not included
  but only lowers net. No secrets/keys used; no broadcast/sign/transfer.

## 11. Evidence index

- `evidence/live_state_fresh.json` — raw JSON-RPC at block 114731770: block header,
  codes/hashes, state reads, pool params/balances, VVS reserves/quotes, negative
  controls, lender code checks. RPC `https://evm.cronos.org` (keyless, public).
- `evidence/forge_fresh_exploit.log` — fresh Fork test at pin 114731770 (`test_exploit_and_exit`
  PASS: exit USDC 1,177,985 raw; gas measurements; 48 children; residues).
- `evidence/live_fork_test.sol` — fork test source used for the fresh log.
- `evidence/broadcast_dryrun.log` / `evidence/submit_dryrun.log` — Foundry script
  dry-run from `broadcast/` at pin; no key/broadcast.
- `evidence/calculations.json` / `calculations.md` — exact arithmetic, pool gross
  values, marginal child math, Relay bridge round-trip.
- `evidence/bridge_quotes_relay.json` — raw Relay quotes (ETH→CRO, USDC Cronos→ETH).
- `evidence/lender_checks.json`, `negative_controls.json` — flashloan hypotheses and
  revert controls.
- `evidence/reconciliation.md`, `unverified.md` — dossier vs live differences and
  unverified items.
- Pinned block/hash: Cronos **114731770** /
  `0x80595f8236b6abfa3203320573f8e23fab3e139050dea91d4fd39fd4af4667e7`
  (2026-12-30T01:35:20Z). No broadcast, sign, approve or fund movement occurred.
