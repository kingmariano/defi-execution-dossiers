# EX-55 — Universe Finance (legacy v1 vaults) — Ethereum mainnet

**Verdict:** GO · **Category:** `executable_within_budget`
**Confidence:** HIGH · **State checked at:** 2026-12-22T01:02:47Z (Ethereum block **26,682,521**; live head 26,682,655 at collection)
**Dossier:** `extractables/executable_now/EX-55-universe-finance-legacy-vault-feewriteoff.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

The two omitted Universe Finance legacy v1 vaults on Ethereum mainnet still omit crystallized
`tokensOwed` from `getTotalAmounts()`. At live block **26,682,521** their state, codehashes and
hidden pending fees are unchanged from the dossier pin: vault #1 holds **554.021262 USDC +
0.136792100105267154 WETH** hidden (`$756.97`) and vault #2 holds **0.00246087 WBTC +
0.034604453160301553 WETH** hidden (`$162.23`) — total hidden value **$919.19** at live Uniswap V3
pool prices. A fresh EOA can capture both in one 8-transaction sequence with **0.33 WETH
($489.59)** and **one-tx EOA-only `deposit`/`withdraw` calls**; an independent fork at block
26,682,521 reproduces the attack, exits USDC/WBTC to ETH, and nets **$352.24 now after
$0.23 gas** (gross after swaps $352.47). All-in capital **$489.82 < $500**. No role, oracle,
victim or wait; one-shot, not loopable. **GO: executable now within budget.**

## 1. Dossier re-derivation against live state

- **Protocol / chain:** Universe Finance legacy v1 vaults, Ethereum mainnet (chain ID 1).
- **Pinned block:** **26,682,521** (`0x0311223db99e3f39fbca270baea0a5dfe54f3456ee63a92b680b3c6cab75ebb2`,
  timestamp `1797901367` = 2026-12-22T01:02:47Z, baseFeePerGas `80,372,436` wei, gasLimit
  59,999,886, gasUsed 19,836,603). Chain alive; head advanced 26,682,521 → 26,682,655 during
  collection (`evidence/liveness.json`, `evidence/rpc_reads.json`).
- **Addresses / code (runtime read at pin via `eth_getCode`):**

| Contract | Address | Runtime | Codehash | Notes |
|---|---|---|---|---|
| Legacy vault #1 (USDC/WETH 0.3%) | `0xDba8d7Fd59a1406A5F101680230802B131c56aED` | 23,643 bytes | `0xbd389ef308a2d07f73053750bc2625b812302bd81a80c1584f9d0be0cf0a7856` | matches lineage/creation hash; `owner=0x101a...3165`; EIP-1967 impl/admin slots = 0 |
| Legacy vault #2 (WBTC/WETH 0.3%) | `0x49bA6F7E2C6eeEB6b8aFeBFa9333d23223592Af8` | 23,643 bytes | `0x38c4e12ca0d2ea9f2b6cfa4425ae2a66945c683c827b7f389e26be8773ca5407` | same owner, non-proxy; source unverified (bytecode-only) |
| UniV3 pool #1 | `0x8ad599c3A0ff1De082011EFDDc58f1908eb6e6D8` | — | — | USDC/WETH 0.3%, slot0 tick 203298, liquidity 5.4201386e18 |
| UniV3 pool #2 | `0xCBCdF9626bC03E24f779434178A73a0B4bad62eD` | — | — | WBTC/WETH 0.3%, slot0 tick 264406, liquidity 5.519514e16 |
| UniV3 WBTC/WETH 0.05% (vault swap path) | `0x4585FE77225b41b697C938B018E2Ac67Ac5a20c0` | — | — | used by vault #2; exit alternative |

- **Exact bug path in deployed behavior:** `getTotalAmounts()` computes UniV3 principal + pending
  fees from fee-growth and **omits `pool.positions(key).tokensOwed0/1`**. Before any touch,
  `V1.getTotalAmounts() = (554021262, 724073378267198020)` and
  `V2.getTotalAmounts() = (246281, 248532522179481313)`. A tiny `deposit(0, 1_000_000, 0)` WETH
  touches the position and crystallizes fees into `tokensOwed`:
  - V1 `tokensOwed = (554021262 USDC, 136792100105267154 WETH)`; reported totals fall to ~`(0, 587281... WETH)`.
  - V2 `tokensOwed = (246087 WBTC sat, 34604453160301553 WETH)`; reported totals fall to ~ `(0–200 WBTC sat, ~0.214 WETH)` after the position touch.
  The next `deposit(0, principal, 0)` mints shares priced on the under-reported totals; `withdraw(all)`
  collects `tokensOwed` into the vault and pays the attacker pro-rata. Trigger requires at least
  a few wei: `deposit(0, 1, 0)` reverts, `deposit(0, 1e6, 0)` succeeds (fork-verified).
- **Live state raw calls at block 26,682,521** (`evidence/rpc_reads.json`):
  - V1 `getTotalAmounts() = (554021262, 724073378267198020)`; `totalSupply = 278460074905262388`; `owner = 0x101a1B9D...`; token balances 2.304242 USDC / 0.00067836 WETH; `protocolFees = (2304242, 530689868930752)`.
  - V2 `getTotalAmounts() = (246281, 248532522179481313)`; `totalSupply = 208577691826019071`; balances 200 WBTC sat / 3424 WETH wei; `protocolFees = (0,0)`.
  - UniV3 #1 `slot0.sqrtPriceX96 = 2056938936350803089351879818938618` ⇒ ETH **$1,483.598444**; #2 `slot0.sqrtPriceX96 = 43663347263134950979296073392593820` ⇒ WBTC **$45,060.006878**.
- **Is the bug still present / path reachable?** Yes. Codehashes unchanged; totals/supply exactly
  match the dossier state; fork transaction replay succeeds at the live pin; no pause (`paused()`
  reverts with no selector behavior), no proxy upgrade slot; contracts are non-upgradeable.
- **Key discovery beyond dossier:** the dossier's USDC approval + `deposit(1e6,0,0)` trigger +
  direct 1-wei USDC donation is **unnecessary**. A WETH-only trigger `deposit(0,1e6,0)` works,
  then `deposit(0,0.33e18,0)` and `withdraw(all)` extract both USDC and WBTC hidden fees without
  the attacker ever holding USDC or WBTC. Negative controls: contract caller reverts (tx.origin
  gate); deposit+withdraw without trigger loses value (-$3.56 at 0.1 WETH); trigger-only loses
  ~349,533 wei WETH; repeat exploit after drain loses 2,754 wei.

**Difference table (dossier vs live):**

| Claim | Dossier (pin 26,680,490) | Live (pin 26,682,521) | Difference |
|---|---|---|---|
| V1 hidden fees | 554.021262 USDC + 0.1367921001 WETH | identical | unchanged |
| V2 hidden fees | 0.00246087 WBTC + 0.0346044532 WETH | identical | unchanged |
| V1/V2 totalSupply | 278460074905262388 / 208577691826019071 | identical | unchanged |
| Codehashes | lineage bd389e… / 38c4e1… | live bd389e… / 38c4e1… | unchanged |
| ETH price | $1,479.5368 | $1,483.5984 | +0.274% |
| WBTC price | $44,940.54 | $45,060.0069 | +0.266% |
| Hidden total value | ~$756.41 + ~$161.79 = $918.20 | $756.97 + $162.23 = **$919.19** | +$0.99 from prices |
| Path | approval + trigger + 1-wei USDC donation + deposit + withdraw ("2–3 txs") | WETH-only trigger + deposit + withdraw; **2 WETH approvals + 6 state calls = 8 EOA txs** (+2 router approvals +2 swaps +unwrap exit) | dossier understated tx count and missed WETH-only path |
| Capital | ~$889 for 0.6 WETH PoC; 10 WETH for $675.81 | 0.33 WETH = **$489.82 all-in** | fits $500; expected net $352.24 |
| `tx.origin` gate | EOA-only, contract path impossible | confirmed: contract caller reverts | consistent |

## 2. Cross-chain funding and repatriation (ETH treasury)

- **ETH → target chain:** none; target is Ethereum mainnet, the treasury chain. Gas token is
  native ETH. Capital asset WETH acquired by wrapping ETH (`WETH.deposit`) or existing treasury
  WETH; no bridge fee/time/minimum.
- **Target chain → ETH:** same-chain exit: Uniswap V3 `SwapRouter02`
  `0x68b3465833fb72A70ecDF485E0e4C7bD8665Fc45`, `exactInputSingle(fee=500)` on USDC/WETH 0.05%
  pool `0x88e6A0c2dDD26FEEb64F039a2c41296FcB3f5640` and WBTC/WETH 0.05% pool
  `0x4585FE77225b41b697C938B018E2Ac67Ac5a20c0`, then `WETH.withdraw(all)`. Fork exit measured
  **0.237575458401230171 ETH** gross = **$352.4666** after swap fees; exit gas 413,335. No bridge,
  no minimum, fill <1 block.
- **Gas-token acquisition:** ETH is native; no acquisition cost.
- **Fallbacks:** 0.3% Uniswap V3 pools (`0x8ad599…`, `0xCBCdF9…`); 1inch/CoW; hold USDC/WBTC/WETH
  in kind. Wrapping ETH fallback: CEX withdrawal.
- **Net repatriated value after all costs:** **$352.2359** at pinned base fee gas $0.2307;
  conservative 0.1 gwei effective gas → ~$352.18. Full detail in
  `evidence/funding_exit_routes.md`.

## 3. Private mempool / front-running

- **Private route:** Ethereum mainnet **Flashbots Protect RPC `REDACTED`**
  (`BROADCAST_RPC_URL` default) with exact command
  `CONFIRM_BROADCAST=YES_I_UNDERSTAND ACKNOWLEDGE_EOA_ONLY=YES_I_UNDERSTAND_EOA_SEQUENCE ./submit.sh`.
  Alternative **MEV Blocker `https://rpc.mevblocker.io`**.
- **Same-block requirement / copycat:** the exploit is 8 EOA transactions. If submitted to a
  public mempool, a searcher seeing tx 1 (trigger) or tx 3 (inflated deposit) can copy the
  remaining calls with their own EOA and steal the hidden fees. Even sequential Protect txs
  expose state between blocks if tx 1 lands alone. **Recommended submission:** Flashbots relay
  `https://relay.flashbots.net` `eth_sendBundle` containing all 8 exploit txs (or 13 incl. exit)
  from the same EOA with sequential nonces in one bundle; abort/re-sign if any block is missed.
  Exact unsigned tx sequence/calldata is in `broadcast/tx.json` / `broadcast/calldata.txt`.
- **Non-EVM:** n/a (Ethereum mainnet).

## 4. Flashloan feasibility

- **Atomic contract flashloan: impossible for this path.** Both vaults require
  `tx.origin == msg.sender`; a flashloan borrower contract calling `deposit` has
  `msg.sender = contract != tx.origin = EOA` and reverts. Fork negative control
  `test_negative_contract_caller_reverts` reverts as expected.
- **Acquisition-only / LP / receipt / PT flashloan:** unnecessary. Capital is **$489.59** for
  the recommended 0.33 WETH package, below the $500 budget; a hypothetical Aave V3 WETH flashloan
  would add 0.05% = 0.000165 WETH (~$0.245) and still cannot pass the EOA gate.
- **Collateralized loop / non-atomic substitute:** no collateralized market needed; EOA
  self-funds and recovers principal inside the same 8-tx sequence (withdrawals return principal
  immediately). **Verdict: flashloan unnecessary and atomic flashloan impossible due to
  EOA-only gate.** Proof: `evidence/fork_test.log`, `evidence/fork_test_source.sol`.

## 5. Minimum capital and loopability

- **Recommended all-in capital (0.33 WETH package):** principal `0.33 WETH` = **$489.5875** at
  pinned ETH; gas budget measured `1,934,745` gas × `80,372,436` wei = `0.00015550 ETH` =
  **$0.2307**; total **$489.8182 ≤ $500** (leaves $10.18 headroom for ETH price/base-fee drift).
  The smallest positive dust size is ~$0.6–1.5 (e.g. 0.001 WETH yields ~$1.9 gross), so the
  budget-sized package is capital-optimal under the $500 wallet; no bridge/flashloan/swap-in fee
  beyond the measured exit swaps.
- **Loopability:** **false / one-shot**. After `withdraw(all)` the hidden `tokensOwed` are
  collected and distributed; a second V1 round-trip loses 2,754 wei WETH (`evidence/fork_test.log`).
  Two independent vaults are both included in the same package; capital is reused sequentially
  across them (V1 withdraw returns the WETH before V2 deposit). No further hidden fees until new
  trading fees accrue, so no repeat loop at current state. Binding constraint: available hidden
  fees ($919.19 total) and the $500 capital budget (captures 0.33/(0.592+0.33)-type share →
  $352.24 net).

## 6. Maximum profit and siblings

- **Optimized size vs budget:** 0.33 WETH (largest safe size under $500 including gas and ETH
  price margin) → fork-exit net **$352.24**. Size table from combined fork sweep (no exit gas):
  0.01 WETH $18.92; 0.05 WETH $85.61; 0.10 WETH $153.71; 0.20 WETH $257.14; 0.25 WETH $297.76;
  0.30 WETH $333.09; 0.33 WETH $352.20 (token valuation; exit swap gives $352.47 gross).
- **Maximum extractable value:** total hidden fees are fixed at **$919.19** gross. As deposit
  capital grows the attacker's share `x/(R+x)` approaches 1 (`R1≈0.588`, `R2≈0.214`); after
  0.05% exit swap fee and gas, asymptotic max net = **$918.63**. Practical: 0.6 WETH vault #1
  alone returns $362.92 gross at live price (dossier $362.65), matching arithmetic.
- **What caps total:** hidden fees ($919.19), not liquidity. Exit pools hold tens of millions of
  USD (USDC/WETH 0.3% pool liquidity 5.42e18, WBTC/WETH 5.52e16); $189 USDC / $64 WBTC swaps are
  negligible impact. Not capped by bridge/legal.

**Sibling / duplicate table:**

| Target | Chain | Address | TVL / hidden value | Estimated extractable | Status | Evidence |
|---|---|---|---|---|---|---|
| Universe legacy vault #1 | Ethereum | `0xDba8d7Fd59a1406A5F101680230802B131c56aED` | hidden 554.021 USDC + 0.13679 WETH = $756.97 | included in package (max gross $756.97) | live vulnerable | `rpc_reads.json`, `fork_test.log` |
| Universe legacy vault #2 | Ethereum | `0x49bA6F7E2C6eeEB6b8aFeBFa9333d23223592Af8` | hidden 0.00246087 WBTC + 0.03460 WETH = $162.23 | included in package (max gross $162.23) | live vulnerable | `rpc_reads.json`, `fork_test.log` |
| Other Universe deployments (148 lineage entries, 54 codehash clusters; Polygon current v0.7.6) | Ethereum/Polygon | `lineage_contracts.json` | current vaults include owned tokensOwed via PositionHelper | $0 | fixed/different implementation; no other 23,643-byte legacy runtime | `wave_12/.../lineage_contracts.json`, `evidence/siblings.json` |
| Other EX dossiers | n/a | EX-01..EX-83 | — | $0 | no duplicate; only EX-55 targets Universe Finance | `pocs/INDEX.csv`, grep |

Full detail in `evidence/siblings.json`.

## 7. Timing, locks and maturity

- **Best execution window:** immediately (T0 = 2026-12-22 UTC). No oracle/report/epoch/gate;
  hidden fees are already accrued and only change if someone trades/collects.
- **Locks > 24 h:** none. Principal is returned in the same bundle/sequence; maturity = **0 days**
  (`maturity_date` empty). Dated calendar:
  - 2026-12-22 T0 01:02 UTC — preflight read (codehash, totals, gas, WETH balance).
  - 2026-12-22 T0+1 block (~12 s) — Flashbots Protect/bundle: approve WETH×2, V1 trigger,
    V1 deposit 0.33 WETH, V1 withdraw; V2 trigger, V2 deposit 0.33 WETH, V2 withdraw (same block).
  - 2026-12-22 T0+1–2 blocks — router swaps USDC/WBTC→WETH, unwrap WETH→ETH.
  - 2026-12-22 same day — ETH in treasury; no maturity/exit queue/bridge.

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract: deposit/withdraw reverts, hidden guard/state change | L | H | Preflight codehash/totals; fork-simulated exact sequence; bundle atomicity; abort on mismatch | L |
| Smart contract: owner-only setters / fee config (`owner=0x101a…`, non-proxy) | L | M | No upgrade slot; owner inactive; private same-block bundle; re-check state before broadcast | L |
| Market: ETH/WBTC price move changes USD value / budget >$500 | M | M | 0.33 WETH leaves $10.18 headroom; 0.33 vs 0.335; token amounts fixed; exit swap uses deep pools | L |
| Market: exit swap illiquidity/slippage | L | L | Deep Uniswap V3 0.05%/0.3% pools; fork exit measured; fallback aggregator | L |
| Execution: contract wallet/relayer used; tx.origin != msg.sender reverts | L | L | Explicit EOA-only gate; script uses EOA PK only; dry-run verifies | L |
| Execution: partial sequence lands (trigger only or big deposit without withdraw) | M | M | Flashbots same-block bundle; fallback retry withdraw from same EOA; capital still recoverable | M |
| MEV/front-running/copycat: searcher copies trigger/deposit in public mempool | H (public) / L (private) | H | Flashbots Protect / MEV Blocker + relay bundle all txs same block; pre-signed nonces | L |
| Bridge: none (Ethereum mainnet) | L | L | Same-chain exit; no bridge dependency | L |
| Regulatory/legal: recovery of idle protocol/user fee dust without admin role; could be disputed | L | M | Permissionless on-chain public function; no sanctions/KYC/allowlist in path; non-custodial self-execution | L |
| Counterparty: another actor drains hidden fees first | M | M | Private bundle; check totals just before broadcast; abort if totals zero/changed | M |

- **Worst-case loss:** if all 8 exploit txs land but exit swaps fail, attacker holds USDC/WBTC/WETH
  worth ~$352 + returned 0.33 WETH principal; no loss. Worst-case catastrophic loss if deposit
  lands and withdraw is permanently disabled: **0.33 WETH principal = $489.59 + gas $0.23 =
  $489.82** (bounded by vault solvency). With an atomic Flashbots bundle, partial state loss is
  impossible; worst-case loss is gas + builder payment (~$0.25–$1).

## 9. Execution package

- Files: `broadcast/README.md`, `broadcast/run.sh`, `broadcast/submit.sh`,
  `broadcast/foundry.toml`, `broadcast/script/EX55UniverseLegacyDrain.s.sol`,
  `broadcast/tx.json`, `broadcast/calldata.txt` (vendored `broadcast/lib/forge-std/` not listed).
- Commands (env names only): dry-run `RPC_URL="${RPC_URL}" BLOCK_NUMBER=26682521 ./run.sh --dry-run`
  (or omit `BLOCK_NUMBER` for latest); broadcast via
  `CONFIRM_BROADCAST=YES_I_UNDERSTAND ACKNOWLEDGE_EOA_ONLY=YES_I_UNDERSTAND_EOA_SEQUENCE ./submit.sh`
  with `PRIVATE_KEY`, `RPC_URL`, `BROADCAST_RPC_URL` in env.
- Preflight checks: chain id 1; codehashes; live totals nonzero; broadcast chain id 1; WETH
  balance ≥ 0.33 WETH + 1e6 wei; ETH gas ≥ 0.0005 ETH; confirmation env gates.
- Expected dry-run output: `dry_run_net_eth_profit_wei 237575458401230171`,
  `dry_run_net_usd_1e18 352466580457442538237` (fork at block 26,682,521).
- Simulation evidence: `evidence/broadcast_dryrun.log`, `evidence/fork_test.log`,
  `evidence/fork_test_source.sol`.
- Private-mempool command: `BROADCAST_RPC_URL=REDACTED ./submit.sh`; bundle
  endpoint `https://relay.flashbots.net` `eth_sendBundle` for same-block 8-tx bundle.
- Rollback/exit: if any exploit tx reverts, approvals cost gas only; if big deposit lands without
  withdraw, call `V1.withdraw(shares)`/`V2.withdraw(shares)` from the same EOA again; if exit swap
  fails, hold tokens and retry 0.05% or 0.3% pools; no loss of principal.

## 10. Verdict and reasoning

**GO — `executable_within_budget`.**
- Bug is live and unchanged at block **26,682,521**; both vault codehashes/state match the
  dossier; fork replay at the live pin proves extraction and independent negative controls.
- Expected net now: **$352.24** after swap and gas at 0.33 WETH capital (**$352.47 gross exit**,
  **$0.2307 gas**); max extractable **$918.63** at full hidden-fee capture.
- All-in capital: **$489.82** ≤ $500; no lock/maturity; no role/victim/oracle; no flashloan needed.
- Blockers: none. Residual caveats: EOA-only gate and 8-tx bundle must be submitted privately
  same-block; legacy source unverified (deployed-bytecode proof); owner-only setters exist but
  no proxy upgrade and owner inactive; actual priority fee may trim net by <$0.1.

## 11. Evidence index

- `evidence/block_26682521` data is inside `evidence/rpc_reads.json` (full block header) and `evidence/liveness.json`.
- `evidence/rpc_reads.json` — raw RPC calls/results at block 26,682,521 (block header, code,
  getTotalAmounts, totalSupply, token balances, positions, pool slot0/liquidity, gas price).
- `evidence/code_hashes.json`, `evidence/v1_runtime.hex`, `evidence/v2_runtime.hex`.
- `evidence/fork_test.log`, `evidence/fork_test_source.sol` — foundry fork test at 26,682,521
  (positive both-vault exploit + exit, size sweep, negative controls).
- `evidence/broadcast_dryrun.log` — `run.sh --dry-run` output.
- `evidence/calculations.json` — exact arithmetic, sizes, gas, max profit.
- `evidence/funding_exit_routes.md` — exit route, fees, fallbacks.
- `evidence/siblings.json` — sibling/duplicate table.
- `evidence/UNVERIFIED.md` — unverified source/owner semantics/gas priority items with exact blockers.
