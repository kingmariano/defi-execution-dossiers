# EX-367 — KaiaFun diamond swap-return trust drain — Kaia

**Verdict:** NO-GO · **Category:** no_go
**Confidence:** HIGH · **State checked at:** 2026-12-30T03:57:45Z (Kaia block 236393763, hash `0xb8cdbfe75e234f487bc72c51457855de22e9db27a654ccd0e4a37402d4013552`)
**Dossier:** `extractables/executable_now/EX-367-kaiafun-swap-return-trust-drain.md` · **Broadcast package:** `broadcast/`
**Pinned verification block:** Kaia mainnet `236393763` (dossier pin `236269671`; state unchanged). KAIA price used: **$0.023711621025** (DefiLlama `coingecko:kaia` timestamp 1798605946); ETH $1,541.93.

## 0. TL;DR

KaiaFun's diamond at `0x080F8b793FE69Fe9e65b5aE17b10F987c95530Bf` still holds **`1,533,647,943,202,215,857 wei WKLAY`**
at fresh block `236393763` (identical to dossier pin). The trading facet `0x7bfdb9...` selector `0x1e00f168` trusts
a caller-supplied `swapper`'s returned `uint256`, mints curve tokens for free, and the sell path pays real WKLAY.
Fresh fork proof drains **`1,533,647,943,202,215,277 wei WKLAY`** (= 1.533647943 WKLAY; diamond left with 580 wei).
At live KAIA $0.0237116, gross is only **`$0.03637`**; local net after optimized gas (~2.3M gas × 27.5 gwei =
0.06325 KAIA ≈ $0.0015) is **`$0.03487`**, ~143× below the **$5** threshold; ETH-treasury net after bridge/CEX
minimums (~$0.06+) is **$0.00**. Also **dossier omitted a mandatory two-block guard**: same-block `sell` reverts
`"Modifiers: one block, one function"`, so the exploit is non-atomic (mint block N, sell block N+1).
**NO-GO — `no_go`.**

## 1. Dossier re-derivation against live state

- **Dossier pin:** Kaia `236269671`; fresh pin **`236393763`** (`0xb8cdbfe7...d4013552`, 2026-12-30T03:57:45Z).
  Fresh `gasPrice=27,500,000,000 wei` (27.5 gwei), `baseFeePerGas=25,000,000,000 wei`, gasLimit `500,000,000`.
- **Deployed code unchanged:** diamond 275 bytes keccak `0x9552e6cf463c18d3d58c1685a7a47ce9be9191c6014b0ad8ee518f3f463a33f8`;
  trading facet `0x7bfdb9245b6016635cfbfcc87fd43a51ff5e1b1b` 13,935 bytes keccak
  `0x0f9dcc7c4b2eb4087c32548f8efeecc3b59f75a9abe7c6ae59c9544f0a79e942`; both unchanged between dossier and fresh
  pins (fresh codehash equal to dossier-block codehash). Owner `owner()` = `0x3321d87c0b42d75b40c93b60d6cdbdcc9d5604f5`
  (EOA), diamond nonce 511, `facets()` returns 9 facets including the vulnerable trading facet. `WKLAY` decimals 18,
  symbol `WKLAY`, canonical wrapper `0x19Aac5f612f524B754CA7e7c41cbFa2E981A4432`; diamond native KAIA = 0.
- **Bug path still live:** `0x1e00f168` takes `(tokenIn, amountIn, swapper, tokens, pools, curveToken, minTokens)`,
  calls caller-supplied `swapper` selector `0xd44107a4`, trusts returned `uint256` as WKLAY received without checking
  `WKLAY.balanceOf(diamond)` delta, then mints curve tokens. Fork at `236393763` uses live `BadToken`/`BadSwapper`
  and live curve token `0x01827bdcF8010D25D69EF89A73242Ebd52E94D60` (KPKRW): free mint `98,040,090,605,492,181,338,373`
  raw token units; binary-searched sell amount `76,702,465,345,754,193,625,024`; `sell(0x0abd31a2)` pays
  `1,533,647,943,202,215,277 wei WKLAY`; diamond WKLAY after = `580 wei`; native KAIA still 0.
- **Dossier error — two-block guard:** the dossier PoC includes `vm.roll(block.number + 1)` before `sell` but the
  dossier text treats the path as immediately executable/atomic and never lists timing. Running the **exact
  deployed-code fork without the roll fails** with `"Modifiers: one block, one function"` at facet `0x7bfdb9...::sell`.
  Therefore the path requires tx1 (`mint` fake buy) in block N and tx2 (`sell`) in block N+1 or later; it is
  **non-atomic** and has a one-block copycat/race window. Verified in `evidence/negative_control_same_block_revert.log`
  and asserted in `broadcast/test/Ex367Fork.t.sol` (`same_block_drain_reverted=1`).
- **Difference table (dossier vs live/fresh):**

| Item | Dossier (block 236269671) | Live/fresh (block 236393763) | Difference / reconciliation |
|---|---|---|---|
| Diamond WKLAY | 1,533,647,943,202,215,857 wei | same | unchanged at fresh pin |
| Native KAIA in diamond | 0 | 0 | confirmed |
| Max WKLAY profit | 1,533,647,943,202,215,277 wei | same | fork proof reproduces exactly |
| Timing / atomicity | "immediate; any unprivileged EOA…"; PoC silently rolls block | **requires next block**; same-block sell reverts `Modifiers: one block, one function` | **dossier error corrected**; non-atomic |
| Gas | ~3,020,872 path + helper deploys | optimized helper: deploy 907,053 + drain 1,247,198 measured; conservative total 2.3M incl intrinsic/calldata | 0.063 KAIA ≈ $0.0015 at 27.5 gwei |
| USD value | "modest ~1.53 WKLAY" (no live price) | gross **$0.03637** at KAIA $0.0237116; local net **$0.03487** | far below $5 threshold (~143×) |
| Two-block proof | PoC rolls +1 | fork without roll fails; with roll passes | verified independently |

## 2. Cross-chain funding and repatriation (ETH treasury)

- **ETH → Kaia:** **Kaia Bridge Aggregator** (`https://portal.kaia.io/trade/bridge`; HTTP API
  `bridge-aggregator-api.kaia.io` requires a Kaia API key) routes via Rhino.fi, Layerswap, RocketX, Chainlink CCIP,
  Wormhole, and Stargate. Documented minimums: Rhino from ~0.06 USDT, Layerswap ~0.2–1 USDT; Wormhole ~no minimum
  but needs destination claim gas, ~20 min from Ethereum/Base. Fallback: CEX withdrawal of KAIA directly to Kaia
  (Binance/Kaia docs; KYC, fixed withdrawal fee) or Stargate USDT/ETH to Kaia then swap to KAIA on DragonSwap.
  Gas token is native KAIA; required ~0.063 KAIA (~$0.0015). **Fixed bridge/CEX minimum ~$0.06+ exceeds the $0.0364
  gross**, so an ETH-treasury cold-start loses money before execution.
- **Kaia → ETH:** unwrap WKLAY→KAIA on canonical `0x19Aac5f612f524B754CA7e7c41cbFa2E981A4432`; swap 1.5336 KAIA →
  USDT/ETH on **DragonSwap** (KAIA/USDT v3 pool TVL ~$231.78k, 24h volume ~$66.06k, fee 0.1%) or KlaySwap; then
  bridge USDT/ETH out via Kaia Bridge Aggregator (min ~$0.06–1) or CEX deposit (~$1+ fixed). Output before bridge
  ~$0.0363 minus ~$0.00004 swap fee/slippage; after bridge minimum net **~$0.00**. Fallback: hold KAIA dust on Kaia.
  No economically sane path to repatriate $0.036 to the ETH treasury.

## 3. Private mempool / front-running

- **Kaia has no known private bundle/mempool relay** (public EVM node RPC / block producer ordering; no Flashbots
  Protect/MEV Blocker/bloXroute Kaia product verified). Mitigation: submit both transactions via a direct
  low-latency Kaia node, `STEP=mint` then immediately `STEP=drain` in the earliest next block, check state between
  steps, and do not expose calldata through a slow shared RPC. No principal is locked, so worst case is gas.
- **Copycat/front-run analysis:** because the exploit requires two blocks, a searcher observing the `mint` tx in
  block N can deploy their own helper and mint free curve tokens in block N (or N+1) and race to sell in block N+1;
  if they sell first, diamond WKLAY drops to 580 wei and our `drain` fails/reverts. Loss to us is gas only
  (~0.0619 KAIA ≈ $0.0015) plus zero principal. This race is why non-atomicity is documented even though value is
  below threshold.

## 4. Flashloan feasibility

**Final determination: unnecessary (required principal is zero; exact numbers).** The exploit needs **no upfront
token/ETH principal**: `BadToken` returns `balanceOf=1 ether`, `approve/transferFrom=true`; `BadSwapper` returns
`2 ether` for `0xd44107a4`; the diamond mints curve tokens without receiving WKLAY. The only cash cost is gas:
measured fork deploy 907,053 gas + drain 1,247,198 gas = 2,154,251 gas; conservative 2,300,000 gas × 27.5 gwei =
`0.06325 KAIA` = **$0.00150**. Hypotheses tested:

1. **Atomic flashloan of required asset (WKLAY/KAIA):** not applicable/impossible as an atomic loan. Required
   principal = 0; WKLAY is obtained only by `sell` in block N+1, so any flashloan would have to span blocks and
   cannot be repaid same-tx. No verified Kaia flashloan provider (Aave V3 not deployed on Kaia; no verified Kaia
   lender address) was found; no lender is needed even if one existed.
2. **Acquisition-only flashloan:** not applicable — acquisition cost is zero (fake transferFrom returns true).
3. **LP/receipt/PT token flashloan:** not applicable — no LP/receipt/PT token involved; tokens are free-minted via
   caller-supplied swapper.
4. **Flashloan + collateralized loop:** not applicable — no collateral/leverage/position; one-shot drain.
5. **Cross-chain / non-atomic variant:** the actual path is inherently non-atomic (block N mint, block N+1 sell).
   Best funding is own KAIA gas (~$0.0015) or bridge/CEX minimum ~$0.06; a flashloan cannot fund gas or span the
   mandatory block boundary.

## 5. Minimum capital and loopability

- **All-in minimum:** zero principal + local gas `0.06325 KAIA` ≈ **$0.0015** (deploy+drain 2.3M gas × 27.5 gwei).
  If starting cold from ETH treasury, Kaia Bridge Aggregator/CEX minimum fixed cost ~**$0.06** (and exit minimum
  ~$0.06+), so all-in funded outlay ~$0.06 but treasury net negative; fits $500 budget numerically, but profit is
  143× below the $5 GO threshold.
- **Loopability:** no loop. The single drain extracts `1,533,647,943,202,215,277 wei` and leaves diamond WKLAY 580
  wei; no repeatable stream/epoch/farm. `loopable=false`, `loops=0`; binding constraint is total diamond WKLAY
  reserve (protocol TVL $0.036686 per DefiLlama, matching the reserve). Stop condition: diamond WKLAY ≤ ~580 wei
  or `estimateSell` returns 0.

## 6. Maximum profit and siblings

- **Optimized primary max:** sell amount `76,702,465,345,754,193,625,024` raw curve tokens drains
  `1,533,647,943,202,215,277 wei WKLAY` = **1.533647943 WKLAY**, gross `$0.036365` at $0.0237116/KAIA; local net
  after gas `$0.034866` (swap to USDT fee ~$0.00004 reduces to ~$0.03483). All-in ETH-treasury net `$0.00`.
  Cannot exceed diamond WKLAY balance `1,533,647,943,202,215,857 wei` (native balance 0; no other source contract
  owing WKLAY in this diamond).
- **Sibling table:**

| Target | Chain / address | TVL / liquidity | Estimated extractable | Status / evidence |
|---|---|---|---|---|
| KaiaFun diamond / trading facet | Kaia `0x080F8b793FE69Fe9e65b5aE17b10F987c95530Bf` / `0x7bfdb9...` | 1.533647943 WKLAY = $0.03637; 469 tokens share same reserve | **$0.03637 gross; $0.03487 local net; $0.00 ETH treasury** | live; fork proof at 236393763; NO-GO |
| KaiaFun protocol TVL | DefiLlama `kaiafun` | $0.0366864725 (Dec 30 2026) | matches single diamond reserve within price timing | no other tracked pool |
| Other KaiaFun curve tokens | all tokens on same diamond | same single WKLAY reserve | cannot add value (same cap) | `estimateSell`/sell pays from diamond balance |
| Other chains | no KaiaFun deployment found on Ethereum/Base/BSC/etc; DefiLlama lists chain Klaytn only; owner 0x3321... EOA | 0 | $0 | no cross-chain sibling |

- **Duplicate/overlap check:** `pocs/INDEX.csv` line 368 only EX-367 mentions KaiaFun; grep `execution-campaign/reports/EX-*`
  shows no prior KaiaFun report; no overlap with EX-01..EX-223 or other wave groups. Total protocol TVL/cap
  ~$0.036 makes any duplicate GO impossible.

## 7. Timing, locks and maturity

- **Gate:** none for the bug itself — `0x1e00f168` is permissionless and `sell` is permissionless; but the
  **same-block guard** requires tx2 `sell` in a block strictly after tx1 `mint` (`block.number > mintBlock`).
  Wait is ~1 Kaia block (block time ~1 s; fresh block numbers increment). No oracle/epoch/keeper/victim.
- **Maturity/lock:** no >24h lock; `maturity_days=0`, `maturity_date=""`. The two-block requirement is a 1-block
  delay (~1 s), not a lock; execution calendar: T0 preflight → tx1 `STEP=mint` (deploy `KaiaDrain`, constructor
  fake-mints curve tokens in block N) → wait for block > N → tx2 `STEP=drain` (sell, unwrap WKLAY→KAIA, send KAIA)
  → optional swap/bridge (uneconomic). Because value is $0.036, do not bridge; verdict NO-GO regardless.

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract: diamond/facet upgraded/changed, guard blocks same-block sell, codehash changed | L | M | Preflight chain 8217, diamond/facet codehash exact, diamond WKLAY exact, owner exact; fork proof includes same-block revert assertion | L |
| Timing/copycat: searcher sees mint tx in block N and sells first in N+1, draining WKLAY before us | M | M | Direct low-latency Kaia node; monitor block/balance; execute drain earliest next block; no principal at risk; worst-case gas only ~$0.0015 | M |
| Market/exit: KAIA price, DragonSwap slippage/liquidity for 1.53 KAIA, WKLAY unwrap | L | L | KAIA/USDT v3 TVL ~$232k, fee 0.1%; unwrap canonical; value ~$0.036; price barely matters for sub-$5 conclusion | L |
| Execution: gas price spike, RPC error, helper/constructor failure | L | L | Gas at 27.5 gwei; measured deploy/drain gas; preflight and forge dry-run; abort on revert | L |
| MEV/front-run: no private mempool on Kaia | M | M | Two-block race bounded to gas/opportunity ($0.035 dust); no funds locked; do not submit through slow public RPC | M |
| Bridge/repatriation: Kaia Bridge Aggregator/CEX minimums > gross, Wormhole claim gas | H | M | Live docs show min ~$0.06 (Rhino) to $1 (Layerswap/CEX); gross $0.0364 cannot cover; keep dust on Kaia; verdict NO-GO | H |
| Regulatory/legal: exploit/MEV classification, KYC for bridge/CEX fallback | M | L | Small self-custody dust; no CEX/bridge needed; lawful jurisdiction | L |
| Counterparty/admin: diamond owner EOA can migrate facets? Owner-only migration selector exists but not needed; owner cannot change reserve math without upgrade | L | M | Preflight owner/facets/codehash; no owner action required for exploit; fork uses live deployed bytecode | L |
| Token behavior: WKLAY canonical wrapper unwrap, ERC20 return values | L | L | Live `decimals/symbol` verified; fork `withdraw` succeeds; standard WKLAY | L |
| Worst-case loss: gas only (no principal) | M | L | deploy 907k + drain 1.247M gas ≈ 0.0619 KAIA ≈ $0.0015; abort if drain fails; no flashloan | L |

**Worst-case loss:** if `mint` succeeds but `drain` fails/loses race, loss is gas for both transactions
~0.0619 KAIA ≈ **$0.0015** (plus bridge/CEX minimum ~$0.06 if cold-funded); no principal/position/lock is at risk.

## 9. Execution package

- **Files:** `broadcast/src/KaiaDrain.sol` (constructor fake-mints curve tokens; `drain()` requires later block,
  computes max sell, sells, unwraps WKLAY→KAIA, sends to owner), `broadcast/script/Ex367.s.sol` (`STEP=mint`/`drain`
  with `vm.startBroadcast`, chain-id 8217 and `CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX367` gates),
  `broadcast/test/Ex367Fork.t.sol` (fresh fork proof at 236393763 including same-block revert assertion),
  `broadcast/run.sh`, `broadcast/submit.sh`, `broadcast/unsigned_txs.json` (two unsigned templates, no keys),
  `broadcast/foundry.toml`, `broadcast/README.md`; evidence files in §11.
- **Exact commands:** see `broadcast/README.md`:
  ```bash
  cd execution-campaign/reports/EX-367-kaiafun-swap-return-trust-drain/broadcast
  export RPC_URL="<Kaia mainnet read RPC>"
  ./run.sh                       # preflight + fork proof at block 236393763 (no signing/broadcast)
  # broadcast only if policy ever changes (NO-GO):
  export CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX367
  export PRIVATE_KEY="<your key in env>"
  export PRIVATE_RPC_URL="<direct Kaia node RPC>"
  STEP=mint ./submit.sh --send
  # read helper address, wait >=1 block, then:
  HELPER_ADDRESS="<deployed KaiaDrain>" STEP=drain ./submit.sh --send
  ```
- **Preflight/expected output:** chain 8217; diamond codehash `0x9552e6cf...a33f8`; facet codehash
  `0x0f9dcc7c...e942`; diamond WKLAY `1533647943202215857`; owner `0x3321d87c...04f5`; dry-run
  `testTwoBlockExploit PASS`, `same_block_drain_reverted=1`, `deploy_gas=907053`, `drain_gas=1247198`,
  `kaia_profit_wei=1533647943202215277`.
- **Abort conditions:** chain mismatch; codehash/owner/WKLAY mismatch; `STEP` invalid; for `drain` missing
  `HELPER_ADDRESS`/wrong owner/`currentBlock <= mintBlock`; wrong `CONFIRM_BROADCAST`; missing keys. If drain
  reverts or diamond WKLAY already 580 wei, abandon; do not resend blindly.
- **Simulation/fork evidence:** `evidence/fork_tests.log`, `evidence/dryrun.log`,
  `evidence/negative_control_same_block_revert.log` (no-roll test fails `sell failed`), `evidence/raw_rpc_reads.json`.
- **Private-mempool submission:** no private mempool exists on Kaia; use direct node (`PRIVATE_RPC_URL`), both
  steps back-to-back on next block; no public wait.
- **Rollback/exit:** tx1 if reverts: gas only; tx1 succeeds: helper holds free tokens, must call `drain` in later
  block. tx2 if reverts/racing seller drains first: helper tokens unsellable worth ~$0.036, loss gas only; no
  approvals/positions to revoke; owner can retry `drain` later if WKLAY still present.

## 10. Verdict and reasoning

**NO-GO — `no_go`.** Decisive verified blockers: (1) gross extraction `1,533,647,943,202,215,277 wei WKLAY` is
**$0.03637** at live KAIA $0.0237116; after local gas (`~0.06325 KAIA` / **$0.00150**) local net is **$0.03487**,
~143× below the $5 GO threshold; (2) ETH-treasury net is **$0.00** because Kaia Bridge Aggregator/CEX minimums
(~$0.06–$1) and exit gas exceed the entire gross; (3) total protocol TVL (DefiLlama $0.036686) equals the one
diamond reserve and cannot support a loop; (4) the dossier omitted a mandatory **two-block** sell guard
(`Modifiers: one block, one function`), making execution non-atomic and copycat-exposed (still only gas at risk).
**What would flip:** a new/deployed KaiaFun diamond with WKLAY reserves ≥ ~136 WKLAY (~$5+ at current price)
and repeated live fee/reserve growth, or a much higher KAIA price (>~$3.26/KAIA for 1.53 WKLAY to cross $5); no
such sibling exists at pin. Also fix dossier's atomicity claim before any future use.

## 11. Evidence index

- `evidence/pinned_block.json` — fresh Kaia block 236393763 header vs dossier 236269671.
- `evidence/raw_rpc_reads.json` — exact eth_call/getCode/getBalance reads at fresh and dossier pins (diamond WKLAY/native, owner, facets, estimateSell, code hashes, nonces, decimals/symbol).
- `evidence/fork_tests.log` — fresh fork proof at 236393763 (PASS; `deploy_gas=907053`, `drain_gas=1247198`, `kaia_profit_wei=1533647943202215277`, same-block drain reverted).
- `evidence/negative_control_same_block_revert.log` — exact PoC without `vm.roll` FAILS `sell failed` (`Modifiers: one block, one function`), proving dossier's atomicity omission.
- `evidence/dryrun.log` — `run.sh` preflight + fork simulation, no signing/broadcast.
- `evidence/broadcast_gate_abort.log` — confirms `--broadcast` refuses without `CONFIRM_BROADCAST`.
- `evidence/calculations.json` — exact gross/local net/gas/min-capital and dossier reconciliation.
- `evidence/flashloan_liquidity.json` — all flashloan hypotheses with exact zero-principal/gas/two-block math.
- `evidence/bridge_routes.json` — Kaia Bridge Aggregator providers/minimums, DragonSwap exit, CEX fallback.
- `evidence/siblings_scan.json` — DefiLlama TVL, token/reserve cap, sibling and duplicate checks.
- `evidence/price_snapshot.json` — KAIA/ETH price sources/timestamps.
- `evidence/unverified.json` — `UNVERIFIED` items (facet source unverified, Aggregator keyed API quote, CEX fee, explorer enumeration) and confidence calibration.
- `evidence/README.md` — provenance summary.

**Hard-rule confirmation:** No transaction was signed, broadcast, approved, transferred, or moved; no funds
were touched; no keys/secrets/key-bearing URLs in files; only read-only RPC/API/fork/local work was performed.
