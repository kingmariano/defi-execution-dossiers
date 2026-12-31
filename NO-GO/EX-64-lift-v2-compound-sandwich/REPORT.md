# EX-64 — LIFT V2 — Arc (LaunchHook.compound sandwich)

**Verdict:** NO-GO · **Category:** no_go
**Confidence:** HIGH · **State checked at:** 2026-12-22T01:04:56Z (pinned Arc block 37616682)
**Dossier:** `extractables/executable_now/EX-64-lift-v2-compound-sandwich.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

LIFT V2's `LaunchHook.compound(...)` selector `0x3ded483f` is permissionless and spends
pool creator pending fees in a swap with no meaningful slippage bound, so an attacker
can atomically buy BIRDIE, call `compound` at the manipulated spot, and sell BIRDIE
back. The bug is **still live** at pinned Arc block 37616682: hook runtime 22,832 bytes,
keccak `0x4ab6ea22...`, BIRDIE pending low/high unchanged at `56,958,626` raw each,
`compound` `eth_call` succeeds, and fork reproduction yields **1,273,341 raw USDC =
1.273341 USDC gross** with optimized params `F=100e6, L=3.72e16, B=2.8239e25,
maxQuote=1e12` (dossier's params yield 1,040,856 raw). **However the maximum is below
the campaign's $5 threshold:** net on Arc after first-use helper deployment/gas
(2,304,845 gas × 25 gwei = 0.0576 USDC) is **~1.216 USDC**, net from an ETH treasury
after bridge/swap is **~1.05 USD**, one-shot pending is drained (leftover 0.000054 /
0.320268 USDC), and immediate repeat reverts selector `0x11d1c18c` (240-block cooldown).
**NO-GO: real live bug, but sub-$5 one-shot profit.**

## 1. Dossier re-derivation against live state

- **Protocol/chain:** LIFT V2 launchpad, Arc mainnet chain ID 5042. Pinned block
  **37616682** (hash `0x26e4bb394e31d0054d91143e2d54416cd2bfe0071e3104c502da5f58d73070b7`,
  timestamp 1797901496 = 2026-12-22T01:04:56Z). Latest cross-check at
  37619911 (01:23Z) still showed identical hook/pending BIRDIE state.
- **Deployed code (unchanged from dossier pins):**
  - LaunchHook `0xca55CDde6578F6f8113dd339520E13418Abc2acC`: **22,832 bytes**, keccak
    `0x4ab6ea2220eabb882838be7c877e0e9cf53791295c43f68e5c24c8e96fac7ac7`, sha256
    `b9b450a1f8671dfef9326050d7021f4b0b658aa7681a790bd6533dc05c5feb9d`.
  - LaunchpadFactoryV4 `0x1ca37B3C40e89aaD48b5ad3352269c2293CFD3DA`: **23,963 bytes**,
    keccak `0xea66f55fcf33d914e8512a7743b55d37157bf5c90fae6df9b4c18e3890fbddf6`.
  - BIRDIE `0x5EEAc08de1E49a049281DA67Eae4b90AeB9D0087`, poolId
    `0xe27e6335685d6751b6b1819b66b35032e9ae58599136c4bbaa5a226ab16e662b`, distributor
    clone `0x86551549D9B88675551d56DFF171AfEDab36ce75`.
- **Bug path:** `compound(PoolKey,uint256 liquidityDelta,uint256 burnTokenAmount,
  uint256 maxQuote)` is callable by anyone. It spends low-bucket pending fees to add
  locked liquidity and high-bucket pending fees to buy/burn launched tokens, swapping
  `quote -> token` with `sqrtPriceLimitX96` near `MIN_SQRT` and no min-out/TWAP guard;
  attacker controls `liquidityDelta`, `burnTokenAmount`, and `maxQuote`. Front-buy
  pushes spot up; compound buys BIRDIE at manipulated price; back-sell returns to
  USDC in one transaction.
- **Live state read (pinned 37616682):**
  - Hook USDC `balanceOf` = `385,075,048` raw; native 18dp balance
    `385,075,048,000,000,000,000`.
  - PoolManager USDC balance = `2,456,679,941,385` raw (dossier pin
    `2,448,687,895,055`; +7,992.04633 USDC from other pool activity).
  - BIRDIE `pendingOf` = `(56,958,626, 56,958,626)` raw; `grossOf` = `(14,124,
    56,498)`; `distributorOf` = `0x865515...`.
  - StateView `getSlot0(BIRDIE poolId)` = sqrtPriceX96
    `60827564770269157395104624433191723212`, tick `409199`, lpFee `0`,
    protocolFee `0`; `getLiquidity` = `1,302,504,264,530,229,671`.
  - BIRDIE totalSupply `1,000,000,000e18`; PoolManager BIRDIE balance
    `999,999,999,999,999,999,963,876,016` (almost all supply).
  - `compound(PoolKey(USDC,BIRDIE,0,200,HOOK), 3.6e16, 2.8e25, 1e12)` `eth_call` at
    pinned block **succeeds** returning
    `0x000...02f47159 000...02fe5230` (no cooldown revert; enough pending).
- **Reproduction on fork at block 37616682** (MockUSDC model for Arc 0x3600, seeded
  exact pinned hook/PM balances; see `evidence/live_fork_test.log`):
  - Pinned state test passes (codehash/size/pending/balances/tick/liquidity).
  - Optimized attack `F=100e6, L=3.72e16, B=2.8239e25, maxQuote=1e12`:
    **profit 1,273,341 raw USDC**, attacker BIRDIE 0, hook USDC `385,075,048 ->
    281,808,293`, pending low `56,958,626 -> 54`, pending high `56,958,626 -> 320,268`.
  - Immediate repeat of `compound` **reverts**; revert selector `0x11d1c18c`
    (cooldown/pending).
  - Independent negative controls: same 100 USDC front/back round trip **without**
    compound loses `−9,749,999` raw (`−9.75` USDC); `compound` alone gives caller
    **0** USDC (pending still decreases).
- **Still live/reachable?** Yes: codehash, pending, token state, and `compound`
  eligibility are unchanged and permissionless; no victim/keeper needed. Not fixed.

### Difference table (dossier vs live)

| Item | Dossier claim (block 37571719) | Live observation (block 37616682 / latest) | Difference |
|---|---|---|---|
| Hook codehash/size | `0x4ab6ea22...`, 22,832 bytes | Same exact hash/size at pin | None |
| Factory codehash/size | `0xea66f55f...`, 23,963 | Same exact hash/size | None |
| Hook USDC balance | 385,075,048 raw | 385,075,048 raw | None |
| PoolManager USDC | 2,448,687,895,055 raw | 2,456,679,941,385 raw at pin; 2,474,236,745,430 latest | +7,992.04633 USDC (other pools) |
| BIRDIE pending low/high | 56,958,626 / 56,958,626 | 56,958,626 / 56,958,626 | None |
| BIRDIE state/fees | poolId/distributor verified; pool liquidity not stated | tick 409199, lpFee 0, liquidity 1.3025e18, distributor matches | Consistent; additional live state |
| PoC gross profit | 1,040,856 raw (1.040856 USDC) at F=100e6,L=3.6e16,B=2.8e25 | Same original params reproduce 1,040,856 raw; optimized `B=2.8239e25,L=3.72e16` yields **1,273,341 raw** | Dossier params suboptimal by +232,485 raw (+0.232485 USDC) |
| Net profit | ~1.03 USDC (~1.029) | 1.273341 gross; on-Arc first-use net 1.2157; ETH-treasury all-in ~1.05 | +0.18 before bridge / +0.02 all-in |
| Cooldown | 240 blocks per pool | Immediate repeat reverts selector `0x11d1c18c`; exact 240-block length from decompile | Confirmed revert; length UNVERIFIED by block roll |
| CATTAX sibling | coarse grid negative | Optimized live grid best **−0.1944 USDC** (loss); all higher B/L revert pending-limit error | Confirms negative |
| Pending pools | 14 pools non-zero pending | Live scan: exactly 14 pools pending >0; 124 gross-only; 275 total | Matches |

## 2. Cross-chain funding and repatriation (ETH treasury)

- **ETH → Arc:** Across v3 SpokePool Ethereum
  `0x5c7BCd6E7De5423a257D81B442095A1a6ced35C5` → Arc
  `0x9b4A302A548c7e313c2b74C461db7b84d3074A84` (CCTP domain 26). Live 100 USDC
  quote: output `99.9858` USDC, fee `0.0142` USDC (`0.0142%`), fill ~2 s, min
  `0.500133` USDC, max instant `27,292.314873` USDC, max short delay `466,654.937738`.
  Fallback: Circle CCTP USDC burn-and-mint (Arc domain 26; no protocol transfer fee
  standard ~15 min; fast transfer lower fee with seconds fill). No wrapped USDC on Arc.
- **Arc → ETH:** Across Arc→Ethereum: 1.2635 USDC quote → fee `0.01444` USDC, output
  `1.24906`, fill ~8 s, min `0.500133`; 100 USDC quote → fee `0.024315` USDC, output
  `99.975685`. Then Uniswap V3 mainnet USDC→ETH 0.05% pool
  `0x88e6A0c2dDD26FEEb64F039a2c41296FcB3f5640` (L1 base fee 0.06475 gwei; ~156k gas
  incl. approve ≈ $0.015). Fallback: CCTP standard no fee ~15 min / fast transfer; CEX.
- **Gas token acquisition:** Arc native gas token is **USDC** (18dp native; ERC20
  interface `0x3600...0000` 6dp; native balance = ERC20 balance × 1e12). Bridging USDC
  supplies both working capital and gas; keep ~0.05 USDC buffer. Gas price at check
  25 gwei; no separate gas-token purchase.
- **Net repatriated value after all costs (ETH treasury):**
  - Gross attack: **1.273341 USDC**.
  - First-use Arc gas: helper deployment `1,896,198` + approval ~`46,000` + attack tx
    `362,647` ≈ `2,304,845` gas × 25 gwei = **0.057621 USDC** → on-Arc net 1.215720.
  - Bridge-in 100 USDC fee 0.014200; bridge-out 101.2157 USDC fee ~0.024611; ETH→USDC
    swap 0.05% = 0.05; USDC→ETH swap 0.05% = 0.050608; L1 swap gas ~$0.015 each.
  - **All-in net ≈ $1.0463** if starting from ETH treasury and returning to ETH.
    Starting with USDC on Ethereum: ~$1.1613. If helper predeployed and keeping USDC on
    Arc: ~$1.2643.

## 3. Private mempool / front-running

- **Arc:** permissioned Malachite-BFT L1 with ~0.5 s blocks; USDC native gas;
  transactions ordered by priority fee. Public nodes do not gossip transactions to
  outsiders (no public mempool in the Ethereum sense); no Flashbots Protect / MEV
  Blocker equivalent documented. Submit through own node or private/sequencer RPC
  (`https://rpc.mainnet.arc.io` or provider endpoint, or the shrine/other private
  relay if used only for building) with adequate priority fee; default `BROADCAST_RPC_URL`
  is `RPC_URL`.
- **Copycat analysis:** `compound` is permissionless and atomic; first successful tx
  drains BIRDIE pending from 113.92 USDC to ~0.32 USDC high / 0.000054 low. A copycat
  observing the tx can try to replay with higher priority fee for the same stale
  pending; if the original lands first, copycat reverts (cooldown `0x11d1c18c`/pending),
  if copycat lands first attacker loses gas/deployment (~$0.06) and the profit. Because
  no public mempool gossip exists, exposure is limited to sequencer/private-relay
  visibility, but the pending fee balances are visible on-chain to any watcher. No
  victim/keeper transaction is needed; attacker can trigger directly.

## 4. Flashloan feasibility

- **Atomic flashloan of 100 USDC front leg:** Not needed and no verified flash
  provider identified on Arc (Arc is a new L1; Aave/Balancer/Uniswap V3 flash markets
  not verified here; dossier also relied on own capital). Capital is only 100 USDC
  returned in the same tx; fits $500 budget. If a provider existed, fee would reduce
  the already sub-$5 profit.
- **Acquisition-only flashloan:** unnecessary; working capital 100 USDC fits budget
  and is returned same tx.
- **LP/receipt token flashloan:** not applicable; attack uses native USDC and
  PoolManager swaps; no vault/receipt collateral needed.
- **Collateralized loop:** not applicable; no lending/collateral path.
- **Non-atomic substitute:** not needed; entire attack is atomic in one transaction
  (`unlock -> swap -> compound -> unlock -> swap`). Cross-chain non-atomic variant not
  relevant.
- **Verdict:** flashloan unnecessary (capital is dust relative to $500; 100 USDC
  recycled atomically). Minimum all-in ~100.07 USDC (100 working capital + 0.058 gas +
  0.014 bridge-in), returned same tx.

## 5. Minimum capital and loopability

- **Minimum all-in capital:** 100 USDC front leg + ~0.058 USDC first-use gas + ~0.014
  USDC bridge-in ≈ **100.07 USDC**, fits **$500** with ~$400 headroom. Attack contract
  returns all USDC to caller in the same tx.
- **Loopability:** **not loopable now.** Pending buckets are almost fully consumed
  (`56,958,626 -> 54` low; `56,958,626 -> 320,268` high; total spent `113,596,930`
  raw). Immediate repeat reverts (selector `0x11d1c18c`, 240-block per-pool cooldown).
  A future repeat requires new swap fees to accrue above gas/price-impact threshold
  (at current ~1.12% capture, need >~$8 of pending to net ~$0.09? Actually to make
  economic >$5, need ~$450 pending given 1.12% capture). Binding constraint: pending
  fee inflow + 240-block cooldown; no self-sustaining loop.
- **Decay/stop condition:** first call maximizes capture of the current 113.92 USDC
  pending; further calls only earn newly accrued fees; stop when expected capture <
  gas/exit cost or `compound` reverts on pending/cooldown.

## 6. Maximum profit and siblings

- **Live-state optimized max gross: 1,273,341 raw = 1.273341 USDC** (F=100e6,
  L=3.72e16, B=2.8239e25, maxQuote=1e12; pending nearly exhausted). Grid scans show
  optimum around F=100e6, L~3.72e16, B~2.8239e25; higher B/L revert custom error
  `0xeb5d280b` (required pending > available), lower sizes reduce profit. Dossier's
  1.040856 USDC is reproduced exactly at its parameters; optimization adds 0.232485
  USDC, still <$5.
- **Net after costs:** 1.2157 on Arc first-use; **~$1.05 all-in ETH treasury**;
  maximum ~1.2643 on Arc if helper predeployed & USDC already there.
- **Cap:** hook USDC balance 385.08 USDC plus EURC 42.97 across 275 pools; BIRDIE
  pending 113.92 USDC; highest pending CATTAX 182.12 USDC is tax-negative; total
  pending across 14 pools `345,613,791` raw (~$346) and gross-only `82.4` quote units;
  even 1.12% aggregate capture bound ≈ $4.8 < $5. Liquidity is not the cap; tax and
  pending are.

### Sibling / duplicate table

| Target | Chain | Address | TVL/liquidity/pending at pin | Estimated extractable | Status/evidence |
|---|---|---|---|---|---|
| BIRDIE (primary) | Arc 5042 | token `0x5EEA...0087`, poolId `0xe27e...662b` | pending low/high 56,958,626 / 56,958,626 (113.92 USDC); quote/USDC pool liq 1.3025e18; tick 409199 | **1.273341 USDC gross**; 1.05 ETH-treasury net | Live fork PASS; `arc_live_reads_pinned.json`, `live_fork_test.log` |
| CATTAX | Arc | token `0x9015F66c...0087`, poolId from launch log | pending low 80,147,788 / high 101,968,431 (182.12 USDC); tick 403521; 5%+5% tax (dossier) | Best optimized **−0.1944 USDC** (loss); stricter params revert pending error | `optimizer_grids.log`, `siblings_live_pending_275.json` |
| ARC (EURC) | Arc | token `0xe5a98da9...0087` | pending high 35,630,600 EURC (~38.13 USD), low 0; 6 EURC-quote launch | Not individually fork-tested; pending < BIRDIE and 2%+2% tax; ~<$0.5 expected | Dossier + live pending scan |
| UP (2 pools) / UNCOOL / LIFT / JOAN etc. | Arc | tokens in `siblings_live_pending_275.json` | 14 pools with pending >0; top after ARC: UP 4.92/4.47 USDC, UNCOOL 2.97 EURC, LIFT 0.76 USDC + 3.89 gross, JOAN 0.52 USDC; 124 gross-only pools | Each pending <5 USDC; capture ratio <1.2%; near-zero/negative after gas/tax | `siblings_live_pending_275.json` (275 launches) |
| Robinhood Chain V4 | Robinhood 4663 | factory `0xC739...`, hook `0x2c6686...` | different bytecode (23,282 / 23,315 bytes); live; pending not enumerated | UNVERIFIED | `addresses/lift-v2.json`; not fork-tested |
| Other EX dossiers | — | grep `extractables/`, `pocs/INDEX.csv` | No duplicate LIFT V2 EX; only EX-64 references it | — | unique |

## 7. Timing, locks and maturity

- **Gate:** none; `compound` is permissionless and currently eligible (no cooldown
  active; `eth_call` succeeds). Best execution window is immediately while BIRDIE
  pending low/high = 56,958,626 each; any keeper/user `settle`/`compound` can consume
  it first.
- **Trigger manufacture:** attacker calls `compound` directly inside the same tx;
  no victim/keeper/oracle wait. No permissioned role required.
- **Locks >24h:** none (maturity_days 0). Pending fees are not locked; 240-block
  cooldown after compound is ~2 minutes at 0.5 s blocks, but pending is drained so no
  repeat profit.
- **Dated calendar:** T0 now: deploy helper / approve / atomic attack tx (single
  block). T0+seconds: bridge profit USDC Arc→Ethereum (~8 s) and swap to ETH; all
  within minutes. No maturity date.

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract: hook logic/params/bytecode changes or pause | L | H | Codehash/size check, pending exact check, compound eth_call preflight; abort on change | L |
| Smart contract: unverified Arc hook source / hidden upgrade | L | M | No proxy; immutable bytecode 22,832 bytes exercised at pin; source unverified (decompiled) | L |
| Market: BIRDIE price/liquidity move or pool drained | M | M | Live fork simulation; fixed params; atomic tx; no leftover token assert | M |
| Execution: Arc USDC precompile not executable in local revm | M | M | Node `eth_call` compound verified; fork uses MockUSDC exact balances; `--skip-simulation` fallback; dry-run test | M |
| Execution: gas spike / deployment cost | L | L | Gas ~2.3M at 25 gwei = 0.0576 USDC; budget headroom; preflight | L |
| MEV/copycat/front-run | M | M | No public mempool gossip; private RPC; atomic tx; first-call drains pending; priority fee | M |
| Bridge/repatriation: Across/CCTP failure or min/fee | L | M | Across 2-8 s + CCTP standard fallback; profit tiny; can leave USDC on Arc | L |
| Regulatory/legal: launchpad/MEV or sanctions | L | L | Permissionless DeFi, no KYC/sanctions list in path; $1.27 notional | L |
| Counterparty: factory owner EOA / creator tax / fee distributor | L | L | No admin calls in path; hook factory set once; pending already accrued | L |
| Economic threshold: profit < $5 | H | H | Documented NO-GO; abort broadcast requires explicit override | H (decisive) |

- **Worst-case loss:** atomic attack revert leaves state unchanged; loss is helper
  deployment + approval + failed attack gas ≈ **0.0576 USDC**, plus bridge-in/out fees
  if attempted (~$0.04). If attack succeeds but USDC return transfer fails (should not),
  100 USDC remains in owner-only helper and recoverable via `sweep`. No 100 USDC
  principal is at risk in a revert. Bridge failure with funds in flight worst case
  ~100 USDC delayed/recoverable via CCTP/relayer, plus ~$0.02 fees.

## 9. Execution package

- **Files:** `broadcast/README.md`, `broadcast/run.sh`, `broadcast/submit.sh`,
  `broadcast/foundry.toml`, `broadcast/calldata.txt`,
  `broadcast/src/LiftSandwich.sol`, `broadcast/src/MockUSDC.sol`,
  `broadcast/test/EX64Fork.t.sol`, `broadcast/script/EX64Attack.s.sol`.
- **Exact dry-run command:**
  `cd broadcast && RPC_URL=https://rpc.blockdaemon.mainnet.arc.io ./run.sh --dry-run`
  (preflight + pinned fork test at block 37616682; no keys). Actual output in
  `evidence/broadcast_dryrun.log`.
- **Broadcast (NOT RECOMMENDED / NO-GO):** requires `PRIVATE_KEY`,
  `CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX64`,
  `ACKNOWLEDGE_NO_GO=YES_I_UNDERSTAND_SUB5_USD_ONE_SHOT`, sender ≥101 USDC; script
  `DRY_RUN=0 forge script script/EX64Attack.s.sol:EX64Attack --rpc-url
  $BROADCAST_RPC_URL --broadcast` (use `SKIP_SIMULATION=1` if local revm rejects
  0x3600 precompile). No key/secret in files.
- **Preflight/abort:** chain 5042; hook/factory codehash; pending exact `56,958,626`
  each; hook USDC ≥385,075,048; `compound` eth_call succeeds; sender USDC ≥101 USDC;
  chain id broadcast RPC 5042. Any mismatch aborts.
- **Private mempool:** Arc no public mempool gossip; direct private/own node RPC,
  priority fee; no Flashbots; atomic tx.
- **Simulation evidence:** `evidence/live_fork_test.log`,
  `evidence/broadcast_dryrun.log`, `evidence/optimizer_grids.log`.
- **Rollback/exit plan:** atomic revert rolls back swap/compound; if helper deployed
  but attack fails, `sweep(BIRDIE)` / revoke approval; 100 USDC stays with sender or
  recoverable from helper via `sweep`; worst-case gas ~0.06 USDC + bridge fees.

## 10. Verdict and reasoning

**NO-GO (`no_go`), confidence HIGH.** The exploit is technically live and
permissionless (not a false positive, not fixed): hook bytecode unchanged, BIRDIE
pending unchanged, `compound` eth_call succeeds, fork reproduces profit. Decisive
blocking facts: (1) optimized maximum gross is only **1.273341 USDC**; all-in net from
ETH treasury is **~$1.05** (on Arc after first-use gas ~$1.216), below the campaign's
**$5** threshold; (2) one-shot — pending drained to 0.320268 USDC high / 0.000054 low
and 240-block cooldown; no trivial loop exceeds $5; (3) sibling CATTAX (larger
pending) is tax-negative (best −0.1944 USDC); all other pending pools are much smaller,
aggregate upper bound <$5; (4) bridge/repatriation further reduces tiny profit.
**What flips it:** BIRDIE (or another low-tax pool) pending accrues enough that
optimized capture net of gas/bridge exceeds $5 — at observed ~1.12% capture, roughly
>$450 pending on a single low-tax pool (or a verified multi-pool batch/multi-claim
path whose total net >$5 with no cooldown conflict); or campaign threshold lowered
below $5. Until then, NO-GO.
**Residual caveats:** Arc USDC modeled with MockUSDC in local fork (exact pinned
balances; real node `eth_call` compound passed); exact 240-block cooldown from
decompilation; Robinhood deployment untested; other pools not individually optimized.

## 11. Evidence index

- `evidence/arc_live_reads_pinned.json` — raw pinned reads at block 37616682 (code
  hashes/sizes, balances, pending/gross, slot0/liquidity, supply, compound eth_call).
- `evidence/pinned_block_37616682.json` — raw block header (hash, parent, timestamp).
- `evidence/live_fork_test.log` — fork test at block 37616682: pinned state, optimized
  profit 1,273,341 raw, immediate repeat revert, no-compound round trip −9,749,999,
  compound-only gain 0.
- `evidence/optimizer_grids.log` — BIRDIE optimization and CATTAX negative grid.
- `evidence/siblings_live_pending_275.json` — live `pendingOf`/`grossOf` scan for all
  275 Arc launches (14 pending non-zero, 124 gross-only); logs and metadata.
- `evidence/broadcast_dryrun.log` — actual `run.sh --dry-run` output.
- `evidence/bridge_quotes.json` — Across/CCTP routes, prices, gas.
- `evidence/calculations.json` — exact arithmetic for gross/net/gas/siblings.
- `evidence/UNVERIFIED.md` — exact blockers for precompile modeling, cooldown length,
  RH deployment, other pools, time-sensitive quotes.
- `broadcast/README.md`, `broadcast/run.sh`, `broadcast/submit.sh`,
  `broadcast/script/EX64Attack.s.sol`, `broadcast/src/LiftSandwich.sol`,
  `broadcast/src/MockUSDC.sol`, `broadcast/test/EX64Fork.t.sol`,
  `broadcast/foundry.toml`, `broadcast/calldata.txt` — complete guarded package
  (including NO-GO package).
