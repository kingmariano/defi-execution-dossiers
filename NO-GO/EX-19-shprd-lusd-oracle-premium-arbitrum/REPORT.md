# EX-19 — SHPRD — Arbitrum One

**Verdict:** NO-GO · **Category:** no_go
**Confidence:** HIGH · **State checked at:** 2026-12-22T01:20Z / Arbitrum block 535512713
**Dossier:** `extractables/executable_now/EX-19-shprd-lusd-oracle-premium-arbitrum.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

SHPRD vault `SVT-ADPI` (`0x963D…4117`) values its base LUSD component at Chainlink
`$1.0298326` while Arbitrum LUSD trades ~`$1.0005–1.0018`. At live pinned block
**535512713** the vault bytecode is unchanged (`0x78db4f68…`, 849 bytes), still holds the
same 910.3676 LUSD / 0.2866 WETH / 110.0383 UNI / 2056.2836 CRV, and the permissionless
`deposit → redeemEach` path still works. In a fork at the live pin, a 150 USDC cycle earns
**+1.131132 USDC gross** (optimum single cycle 175 USDC: **+1.165049 USDC gross**); four
150-USDC loops cumulatively earn **+1.854132 USDC gross** before the 5th loop loses
−0.016992. After Arbitrum gas (~$0.077/cycle), L1 data (<$0.01), and an Across+swap
ETH↔Arbitrum round-trip (~$0.12), **expected net now is ~$0.92 single / ~$1.39 max**. That
is below the $5 floor and the loop does not exceed it. The decisive blocker is **economic**
(profit < $5 after all costs; local LUSD depth only ~215 LUSD and mainnet LUSD is $1.0276,
so bridging LUSD in destroys the 2.7% spread). **NO-GO.**

## 1. Dossier re-derivation against live state

- **Protocol/chain:** SHPRD index vaults, Arbitrum One (chain id 42161). Vault
  `0x963DB1F54b9C2a72B9441d188BdB9A6A20764117` (EIP-1967 beacon proxy, 849 bytes, code
  hash `0x78db4f684b5afc7a7ed13ba65060ffaa49944072e309ef7fe55bfcd32204d50f`); share token
  `0xdb89a5c7bCfa867e3a3F28E8E34226F7B9da3A0D` (45-byte minimal proxy); impl
  `0x89241E8f00B431E7C6201240BcCB147F80242F03` (24,247 bytes, hash `0x9439dbf9…`); beacon
  `0xb7fCCEd2Aae943F478ccf570c3C10872f4EB9f6d`. Etherscan/Sourcify have no verified source
  for the vault/impl (beacon is `UpgradeableBeacon`); deployment code identity is pinned by
  bytecode hashes (`evidence/raw_rpc_pin_live.json`, `evidence/vault_proxy.bytecode.txt`,
  `evidence/vault_impl.bytecode.txt`).
- **Exact bug path:** `deposit(uint256,bytes[])` (selector `0xffab8573`) mints shares using
  component values from the vault's `getLatestPrice(feed)` = Chainlink
  `latestRoundData()` answer with no DEX/TWAP/deviation bound. At live pin
  `getLatestPrice(0x0411D28c94d85A36bC72Cb0f875dfA8371D8fFfF) = 102,983,260` (8-dec =
  **$1.02983260/LUSD**). Buying LUSD cheaply on Camelot (149.736673 LUSD for 150 USDC,
  implied $1.001759) and depositing mints shares at the inflated oracle value; after one
  timestamp increment `redeemEach(shares)` (`0xf2b51afe`) burns the shares and returns a
  pro-rata basket (LUSD/WETH/UNI/CRV/AAVE) minus 50 bp exit fee; selling the basket on
  Camelot/Uniswap returns more USDC than spent. Share mint/burn math is internally
  consistent — this is an oracle/market-value mismatch, not a share-accounting bug.
- **Live state read (pinned block 535512713, 2026-12-21T23:56:55Z,
  hash `0x53ff2a1e…`):**
  `getVaultStatus() = ([4466,2024,2248,0,1260], 209891314637, 51519859)`; share
  `totalSupply = 407398851365`; vault balances LUSD `910.367638155353774643`, WETH
  `0.286611344190445207`, UNI `110.038304539821501746`, CRV `2056.283581285978181742`,
  AAVE `0`; `tokens(0)=LUSD / feed 0x0411…`; `getSecurityProps() =
  [5000000000000,3000,1000000000,500000000000,30,0,500000000]`; feed
  `latestRoundData = (round 36893488147419103583, answer 102983260, startedAt 1797822374,
  updatedAt 1797822386, answeredInRound …)` — age ~20.8 h at pin but the vault accepts it
  (the fork evidence deposit/redeem succeeds at this block). Camelot v3 LUSD/USDC pool
  `0x3d7412…74b0` holds 158.834705 LUSD / 1,047.828715 USDC, `globalState` tick −276319
  → implied 1.000536 USDC/LUSD; Uniswap v3 0.05% pool `0x3d18c8…a13f` holds 56.277839 LUSD
  / 108.336151 USDC. Factory `0xF0EE0b31…` `countVault()` = 8; other 7 Arbitrum vaults
  have base USDC (and one reverts on RPL feed) — none has LUSD base.
- **Code/state change:** bytecode hash and all vault token balances/share supply are
  **identical** to dossier pin; only component oracle prices changed (NAV $2,113.40657541
  → $2,098.91314637; share price 51,875,614 → 51,519,859), and pool prices moved slightly.
- **Is the bug still present / path reachable?** Yes: `deposit` and `redeemEach` succeed
  for an unprivileged fork account at live block 535512713. No pause/whitelist/role needed;
  `deposit` failed only when called twice in the same timestamp after another deposit
  (vault timestamp guard), and fresh accounts work. **Dossier lock discrepancy:** dossier
  says PoC warps 1,000 s for a "TimeLock"; live fork probe shows `redeemEach` at
  `block.timestamp == depositTime` reverts with custom error `0x53d55585…<timestamp>`,
  while **wait 1 second succeeds** (`fork_live_pin.log`). There is no 1,000 s lock
  (`pocs/INDEX.csv` said `minSecurityTime=0`); the PoC's 1,000 s warp was unnecessary.

### Difference table — dossier vs live

| Item | Dossier claim | Live observation (blocks 535340873 pin → 535512713) | Difference |
|---|---|---|---|
| Vault code | 849 B, hash `0x78db4f68…` | same size/hash at live | none |
| NAV (8-dec USD) | `211,340,657,541` ($2,113.40657541) | `209,891,314,637` ($2,098.91314637) | −$14.493431 (component prices) |
| Share price / supply | `51,875,614` / `407,398,851,365` | `51,519,859` / `407,398,851,365` | price −355,755; supply unchanged |
| Vault balances | LUSD 910.367638…, WETH 0.286611…, UNI 110.0383…, CRV 2056.2835…, AAVE 0 | identical | none |
| LUSD feed answer | `102,983,260` ($1.02983260) | `102,983,260` | none (same answer; updatedAt 1797822386) |
| Lock | "warp 1,000 s — TimeLock/minimum lock" | same-timestamp redeem reverts; **+1 s succeeds** | prefix timestamp guard only, not 1,000 s |
| Proof at pin | 150 USDC → +871,901 raw USDC | fork at 535340873 reproduces **+871,901 raw** exactly | none |
| Proof at live | — | 150 USDC → **+1,131,132 raw**; 175 USDC → **+1,165,049 raw** | profit ~30–34% higher (lower share price/NAV) |
| Max loops | "profit declines as LUSD pool converges" | 150-USDC loops: 1,131,132 / 491,324 / 183,369 / 48,307 / −16,992 raw; cum **1,854,132 raw** | quantified; 4 positive loops, 5th negative |
| Other vaults | 963D only LUSD-base affected; others no positive direction | 8 Arbitrum vaults live; only 963D base LUSD; other 6 base USDC, `b6A1` reverts | confirmed |
| Chainlink staleness | fresh enough to pass check | age ~20.8 h at live pin, still passes (simulation works) | stale-ish but protocol accepts |

## 2. Cross-chain funding and repatriation (ETH treasury)

- **ETH → Arbitrum:** **Across** `ETH (Ethereum) -> ETH (Arbitrum)`, quote captured live
  2026-12-22 (`evidence/bridge_quotes.json`): 0.13 ETH → `0.129983265685184722 ETH`
  (relay fee `0.000016734 ETH` ≈ **$0.025**, source L1 gas ~$0.02, ETA **2 s**,
  `isAmountTooLow=false`); 0.01 ETH → `0.009994563909792191 ETH`, ETA 2 s, not too low.
  Then swap ~0.118 ETH → ~175 USDC on Arbitrum Uniswap v3 ETH/USDC 5 bp pool (fee ~5 bp,
  gas ~$0.02). Minimum practical input is tiny (~0.01 ETH); no fixed-minimum blocker.
- **Arbitrum → ETH:** **Across** `USDC (Arbitrum) -> USDC (Ethereum)`: 176 USDC →
  `175.968012 USDC` (fee `0.031988 USDC` = 18.18 bp, ETA **7 s**, not too low); 100 USDC →
  `99.975249 USDC` (fee `0.024751 USDC`). If ETH is required, swap USDC→ETH on Ethereum
  Uniswap v3 (~5 bp + ~$0.02 gas).
- **Gas token:** gas on Arbitrum is ETH; acquired in the same Across ETH route (keep
  ~0.001 ETH ≈ $1.49; actual gas spend ~$0.08/cycle).
- **Fallbacks:** canonical Arbitrum Bridge deposit (ETH, ~10 min, ~$0.04) and withdrawal
  (ETH/USDC, **7-day** challenge period, ~$0.10–0.30); Stargate V2; deBridge DLN; CEX
  Binance ETH withdrawal to Arbitrum. The 7-day canonical exit is worse for a $1 profit
  (time value/KYC), but Across is the primary and is live-quoted.
- **LUSD bridge economics (why bridging LUSD does not rescue the trade):** Arbitrum LUSD
  is canonical (`l1Address = 0x5f98805A…` mainnet LUSD). Live mainnet/Arbitrum oracle
  reference price is **$1.02758** (`evidence/defillama_lusd_price.json`, CoinGecko $1.026);
  LI.FI captured quote: 1,000 LUSD mainnet → Arbitrum via Arbitrum Bridge outputs
  `997.5 LUSD` (0.25% + ~$0.02, ETA ~10 min); reverse 1,000 LUSD Arb → Ethereum USDC via
  Squid outputs `993.94 USDC` (fee ~$2.69, ETA 23 min) or via Symbiosis outputs
  `962.40 LUSD` (3.76% fee). Buying LUSD at $1.0276 and redeeming at oracle $1.0298 minus
  50 bp exit fee and ~0.85% bridge round-trip is **negative**. The only cheap LUSD is the
  local Arbitrum DEX discount (~$1.0005), limited to ~215 LUSD in the two main pools.
  Bonus: LI.FI shows Arbitrum LUSD can be sold to USDC via Fly/Kyberswap at ~$0.994–0.996
  even for 1,000 LUSD (0.4–0.6% all-in), but that does not increase cheap *buy* depth —
  buying 500 USDC via Fly yields only 474.82 LUSD (avg $1.053 > oracle).
- **Net repatriated value:** 150 USDC single cycle: gross `+1.131132` − gas `0.0774` − L1
  `<0.01` − bridge/swap round-trip `~0.12` = **~$0.92 net**. Max 4 loops: gross
  `+1.854132` − gas `~0.35` − bridges/swap `~0.12` = **~$1.39 net**. All below $5.

## 3. Private mempool / front-running

- Arbitrum One has **no public mempool**: the centralized sequencer orders transactions
  FIFO; Timeboost (if enabled/available through your provider) is the only express-lane
  auction. Submit directly to the sequencer/direct Arbitrum RPC (`RPC_URL`) with `forge
  script ... --rpc-url "$RPC_URL" --broadcast` (or `cast send` to the executor); do **not**
  route through an Ethereum public relay. Flashbots Protect and MEV Blocker are
  Ethereum-mainnet-only, not Arbitrum.
- **Copycat/front-run analysis:** the package splits into one atomic `enter()` tx and one
  atomic `exit()` tx separated by at least one timestamp (~1 s); a watcher seeing `enter`
  can copy the same trade in the next block, but there is no victim orderflow to steal and
  the total spread is ~$1.85. The `exit` transaction has `require(finalUsdc >=
  minFinalUsdc)` so any sandwich/price move that pushes final below entry reverts
  atomically; shares remain in the executor. Residual copycat risk is bounded by the same
  ~$1–2 spread and does not change NO-GO.

## 4. Flashloan feasibility

| Hypothesis | Provider / asset / fee | Math / result | Verdict |
|---|---|---|---|
| Atomic flashloan of 150–175 USDC | Aave V3 Arbitrum USDC (0.05% premium = ~$0.09 on $175) / Balancer V2 (0%) | Atomic is **impossible** for the vault path: `redeemEach` requires `block.timestamp > depositTime` (same-tx timestamp cannot advance). Also 0.05% fee ($0.09) consumes ~8% of gross $1.16. | Impossible atomically; unnecessary |
| Acquisition-only flashloan (buy LUSD) | Aave/Balancer USDC | Same 1-second timestamp lock prevents repay in same tx; non-atomic loan not available uncollateralized. Own capital is $150 (dust, <$500). | Unnecessary / impossible atomic |
| LP/receipt/PT token flashloan | SHPRD share `0xdb89…A0D` | No lending market/flashloan source for SHPRD shares; deposit mints shares only after LUSD enters. | Not available / unnecessary |
| Flashloan + collateralized loop | Any | No share-collateral lending market; 1 s lock blocks atomic loop; own 150 USDC already <$500. | Not available / unnecessary |
| Non-atomic substitute | — | Requires holding LUSD/shares across ≥1 timestamp; flashloan cannot be held; own capital only. | Not needed (capital $150 is dust) |

**Conclusion:** flashloan unnecessary (capital $150–175 < $500 wallet budget), and atomic
flashloan impossible due the timestamp guard. No flashloan fee applies to the recommended
own-capital path.

## 5. Minimum capital and loopability

- **All-in minimum:** 150 USDC principal + Arbitrum gas (~0.001 ETH buffer, ~$0.09 spend) +
  bridge/swap round-trip ~$0.12 ⇒ **~$150.5 all-in**, fits the **$500** budget with
  ~$349.50 headroom. For the 175 USDC single-cycle optimum, ~$175.5 all-in.
- **Loopability:** binding constraint is **Camelot v3 LUSD/USDC depth (158.83 LUSD) and
  LUSD price convergence toward the $1.0298 oracle**. Live fork loop at 150 USDC/loop:
  loop 1 `+1,131,132` raw, loop 2 `+491,324`, loop 3 `+183,369`, loop 4 `+48,307`,
  loop 5 `−16,992` raw. Cumulative max **1,854,132 raw ($1.854132 gross)** after 4 loops;
  stop condition = marginal `delta <= 0` (loop 5). Decay is geometric (~−57%, −63%, −74%
  per loop) as the pool depletes and price rises; after ~4 loops there is no edge.
- **Net max after costs:** ~$1.39 (see §2), below $5.

## 6. Maximum profit and siblings

- **Live-liquidity-capped optimization** (fork at block 535512713, `fork_live_pin.log`):
  spend 50→`418,898`; 100→`794,741`; 125→`967,658`; 150→`1,131,132`; **175→`1,165,049`
  (single-cycle max)**; 200→`1,152,495`; 250→`1,127,427`; 300→`1,102,378`;
  400→`1,052,323` raw USDC. Sizes above ~175 are capped by Camelot LUSD balance/refund
  behaviour; direct Uniswap-v3 120 USDC buys are heavily negative (`−80,740` raw control).
  Four-loop max verified `1,854,132` raw gross; a mixed 175-first schedule adds <$0.05.
  Theoretical upper bound from vault's overvalued LUSD ($910.37 × $0.0293 ≈ $26.66) is
  unreachable because cheap LUSD supply is ~215 LUSD locally; bridging mainnet LUSD at
  $1.0276 is unprofitable.
- **Sibling table** (verified live at block 535512713 unless noted):

| Target | Chain | Address | TVL / liquidity | Estimated extractable | Status | Evidence |
|---|---|---|---|---:|---|---|
| SHPRD vault 963D (base LUSD) | Arbitrum | `0x963DB1F54b9C2a72B9441d188BdB9A6A20764117` | NAV $2,098.91; Camelot LUSD 158.83 + Uni 56.28 LUSD | **$1.39 net max** (4 loops) | live, vulnerable, <$5 | `raw_rpc_pin_live.json`, `fork_live_pin.log` |
| SHPRD vault aA25 (base USDC) | Arbitrum | `0xaA253d5937368F0ba0E9f4A79e57f8C6BF1c003F` | NAV $170.03 | none (base USDC ≈ market) | no positive direction | state scan |
| SHPRD vault 1f76 / 906C / `b6A1` | Arbitrum | `0x1f76…c3D0`, `0x906C…4D9F`, `0xb6A1…078A` | NAV $881.68 / $12.40 / reverts | none | base USDC; `b6A1` broken RPL feed | state scan |
| SHPRD KYC vaults 8736/389D/555D | Arbitrum | `0x8736…0c5E`, `0x389d…B3f3`, `0x555D…5b15` | NAV $1,580.73/$575.95/$1,578.16 | 0 | whitelist/KYC; unprivileged deposit reverts (dossier + state) | state scan |
| SHPRD ETH vaults E28E / e092 | Ethereum | `0xE28E…9817`, `0xe092…9C53` | ~$907 / dead 0 supply | 0 | base USDT; no positive oracle spread; dead | dossier + address scan |
| SHPRD BSC vaults (4) | BSC | addresses in dossier `addresses/shprd.json` | small | 0 | whitelist/KYC | dossier lineage |
| Other Arbitrum LUSD pools | Arbitrum | Camelot LUSD/WETH `0x3FEe…a642` ~$156; Uni LUSD/USDC `0x3D18…a13f` ~$165; others dust | ~$500 total | up to ~$1–2 extra if aggregating | base LUSD pools, same mechanism but limited | Dexscreener + LI.FI quotes |

- **Duplicate/overlap check:** grep of `extractables/` for SHPRD / vault address / LUSD
  premium finds only EX-19 (other LUSD mentions in EX-05/73/49/53 are unrelated protocols).
  No other EX exercises the SHPRD oracle premium. **Cap on total:** Arbitrum LUSD DEX
  depth, 50 bp vault exit fee, 5 bp/30 bp AMM fees and the $1.0276 mainnet LUSD price.

## 7. Timing, locks and maturity

- **Gate:** none external; requires LUSD oracle premium > DEX + fees, permissionless and
  executable now. Only timing nuance: `redeemEach` requires `block.timestamp > depositTime`
  (same-timestamp reverts; wait next timestamp ~1 s). This is not a >24 h lock.
- **Dated calendar (UTC):**
  - **T0 = 2026-12-22T01:20Z**: preflight, fund ~0.13 ETH across via Across (ETA 2 s)→
    swap to 150–175 USDC on Arbitrum.
  - **T0+~2 min**: deploy executor, approve USDC, `enter()` (buy LUSD, deposit) — receive
    shares.
  - **T0+~2 min+1 s** (next timestamp/block): `exit()` — redeemEach, sell LUSD/WETH/UNI/CRV
    to USDC; optionally repeat up to 4 loops (~1 min total).
  - **T0+~5 min**: Across USDC Arbitrum→Ethereum (ETA 7 s), swap USDC→ETH if needed.
  - **Maturity:** none (`maturity_days = 0`).
- No permissionless way to widen the spread; waiting only risks the oracle/DEX converging
  or pool depletion. Waiting is not economic.

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract: vault/exit revert, hidden guard, upgrade/pause | L | M | Bytecode hash 0x78db4f68 checked each run; `exit` min-final guard reverts atomically; fork simulation before broadcast | Closed source (unverified); proxy admin could upgrade, but no pause observed and hash unchanged |
| Oracle: Chainlink LUSD answer updates or becomes stale/reverts | M | M | Preflight checks feed > 100.5e6 and full simulation; if feed converges edge gone | Feed age ~20.8 h at pin; could update mid-tx; small $1 edge |
| Market: LUSD price converges / pool depth changes / 50 bp exit fee | H | M | Size optimized against live quote; stop at marginal <= 0; 4-loop decay measured | Spread can vanish before tx; max loss bounded by gas/slippage, not principal |
| Execution: gas spike, L1 data fee, nonce/RPC failure, wrong chain | L | M | Chain-id check, gas price read (~0.02 gwei), `--slow`, preflight balance/ETH check | L1 fee spike can erase <$1 profit; low severity |
| MEV/front-run/copycat | M | L | No Arbitrum public mempool; atomic enter/exit txs; direct sequencer RPC; exit min guard | Copycat can take part of ~$1 spread |
| Bridge: Across contract/delay, wrapped asset, CEX fallback | L | M | Across quote ETA 2–7 s, not-too-low; fallback canonical 7-day bridge/CEX; small amounts | Bridge outage delays $1–2; canonical fallback 7 days |
| Regulatory/legal: sanctions/KYC/allowlist | L | L | Permissionless vault/DEX; no KYC on 963D; use own non-sanctioned wallet; no securities | None material for $1 arb |
| Counterparty: vault manager/strategist rebalance, share holders | M | L | Position is short-lived and redeemed pro-rata; bytecode/state checks; no admin role used | Strategist could swap basket or oracle update; atomic exit protects |
| Token behavior: LUSD depeg/bridge canonical token | L | L | Local Arbitrum LUSD only; do not bridge in; min-out guard | Depeg would reduce gross but bounded |

**Worst-case loss including gas/bridge:** capital is 150–175 USDC; if the exit reverts
atomically, shares stay in the executor and retain NAV (only gas ~$0.09 + bridge/swap
~$0.12 lost; recoverable via `rescue`/retry). If the oracle premium vanishes and exit is
forced at a loss, max loss ≈ entry fees + 50 bp exit + DEX slippage (~$1–3) plus ~$0.2
gas/bridge; no flashloan debt. Even a complete LUSD basket impairment is ~$150–175, but
not expected.

## 9. Execution package

- `broadcast/README.md` — exact commands, env names, addresses, expected outputs, abort
  conditions, explorer/bridge/private-mempool/rollback.
- `broadcast/run.sh` — guarded driver; **default dry-run**, chain-id check (42161),
  bytecode-hash check, oracle-premium preflight, confirmation env gate
  (`CONFIRM_BROADCAST=YES_EX19_ARBITRUM`), full simulation before broadcast, timestamp
  wait, executor-address tracking.
- `broadcast/submit.sh` — guarded broadcast wrapper requiring the confirmation env.
- `broadcast/script/ShprdArb.s.sol` — Foundry script: `runFullSim()` (dry-run with deal +
  warp), `runEnter()` / `runExit()` using `vm.startBroadcast(pk)` reading `PRIVATE_KEY`
  and requiring `RPC_URL` env; exact chain id 42161.
- `broadcast/src/ShprdExecutor.sol` — atomic `enter()` / `exit()` / owner-only `rescue()`;
  same routes/addresses as PoC; `exit` enforces `block.timestamp > depositTime` and
  `finalUsdc >= minFinalUsdc`.
- `broadcast/unsigned_tx.json` — structured unsigned tx intents (deploy, approve, enter,
  wait, exit) with exact calldata/bytecode.
- `broadcast/foundry.toml` + vendored `broadcast/lib/forge-std/` (not listed in
  `verdict.json`).

**Exact commands/env** are in `broadcast/README.md`. Preflight/expected output/abort
conditions are implemented in `run.sh`; simulation evidence is
`evidence/dryrun_broadcast_script.log` (exit 0, `SIM_PROFIT_USDC_RAW 1131132`) and
`evidence/fork_live_pin.log`. Guard evidence: `evidence/guard_abort_check.log` (exits 1
with `ABORT: real broadcast requires CONFIRM_BROADCAST=YES_EX19_ARBITRUM`). Private-mempool
submission: direct Arbitrum sequencer RPC via `run.sh ... --broadcast` (`forge script ...
--rpc-url "$RPC_URL" --broadcast`). Rollback: retry `exit` after next timestamp; owner
`rescue(token, owner)` on executor; no partial swap risk because `exit` is atomic.

## 10. Verdict and reasoning

**NO-GO (`no_go`).** Decisive numbers at live pin block 535512713:
- Expected net now (150 USDC default): **~$0.92** (gross +$1.131132 − gas ~$0.077 − L1
  <$0.01 − bridge/swap round-trip ~$0.12).
- Maximum verified (175 USDC single: +$1.165049 gross; 4×150 USDC loops: +$1.854132 gross):
  **~$1.39 net after all costs**.
- Minimum all-in capital: **~$150.5** (fits $500 with ~$349.50 headroom); capital is not
  the blocker.
- Bind: **profit < $5** and the trivial loop does not exceed $5 (4 positive loops, then
  loss). Local cheap LUSD is ~215 LUSD; mainnet LUSD $1.02758 makes bridging in negative.

**What would flip to GO:** net max >$5 after all costs — e.g., Arbitrum LUSD DEX depth
grows above ~$1,000 at ≤$1.01 (or other cheap LUSD venue appears), the 50 bp exit fee is
removed/reduced, or the oracle/DEX premium widens enough that optimized loops clear $5
net; also a fully verified production RPC/sequencer route is required. If using mainnet
LUSD, it would require the $1.0276 price to converge down to Arbitrum levels (or a
zero-fee bridge) so the 2.7% spread survives.

**Residual caveats for parent:** (1) Dossier's "1,000 s lock" is not real; only a
same-timestamp guard, so the operation is 2 transactions ~1 s apart, not a 16.7 min lock
and not maturity-gated. (2) Dossier pin reproduces exactly (+871,901 raw at 535340873),
so this is a true finding, not a false positive — the rejection is purely the <$5
economic floor. (3) Vault/impl source is unverified on Etherscan/Sourcify; behavior was
verified on fork bytecode only.

## 11. Evidence index

- `evidence/raw_rpc_pin_live.json` — raw JSON-RPC reads at dossier pin 535340873 and live
  pin 535512713: block headers, code + keccak for vault/share/feed/impl/routers/pools,
  `getVaultStatus`, `getSecurityProps`, `getLatestPrice`, `latestRoundData`, `tokens(0..4)`,
  balances, share totalSupply, pool states, factory `countVault` (call list + raw results).
- `evidence/vault_proxy.bytecode.txt`, `vault_impl.bytecode.txt`, `share_proxy.bytecode.txt`
  — exact deployed bytecode at live pin.
- `evidence/fork_live_pin.log` — fork tests at block 535512713: state, lock probe, 150 PoC,
  size sweep (50..400), 4 loops + marginal loss, independent negative controls
  (fair-oracle mock −1,115,444 raw, Camelot round-trip −149,909 raw, Uniswap direct
  −80,740 raw).
- `evidence/fork_live_poc150.log` — focused live-pin state/lock/PoC PASS
  (+1,131,132 raw).
- `evidence/fork_pin_poc150.log` — dossier-pin reproduction PASS (+871,901 raw; identical
  to dossier).
- `evidence/dryrun_broadcast_script.log` — `run.sh` default dry-run PASS
  (`SIM_PROFIT_USDC_RAW 1131132`, exit 0).
- `evidence/guard_abort_check.log` — broadcast gate refuses without confirmation env.
- `evidence/bridge_quotes.json` — Across raw quotes and captured LI.FI LUSD/bridge quotes.
- `evidence/defillama_lusd_price.json` — live LUSD $1.0275806321507603 (confidence 0.99).
- `evidence/live_context.json` — gas prices, latest blocks, ETH USD reference.

**UNVERIFIED / blockers:** (a) Across/deBridge/LI.FI quotes are API quotes, not executed
on-chain in this workspace; exact landing amounts can vary with slippage/relayer state.
(b) Timeboost express-lane availability on Arbitrum One at execution time was not
live-quoted; standard sequencer FIFO is the documented fallback. (c) Vault/impl source is
unverified (closed source); behavior verified via deployed bytecode/forks. (d) CEX
fallback fees/KYC not live-quoted. (e) Future LUSD price/feed convergence cannot be
predicted; all verdict numbers are pinned-block-state dependent.
