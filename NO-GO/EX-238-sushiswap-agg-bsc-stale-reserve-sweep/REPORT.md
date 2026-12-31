# EX-238 — SushiSwap Aggregator RouteProcessor12 stale WBNB reserve sweep — BSC

**Verdict:** NO-GO · **Category:** no_go
**Confidence:** HIGH · **State checked at:** 2026-12-30T01:20:40Z / BSC block 142278764 (hash `0xe3843b8bc8c98da240fababc7e06133f4ceb6fcaabbb1eb95b3c8b1f7de0881d`)
**Dossier:** `extractables/executable_now/EX-238-sushiswap-agg-bsc-stale-reserve-sweep.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

The bug is real and still live at fresh BSC pin **142278764**: Sushi `RouteProcessor12` (`0xB365…9091`) has a missing canonical-pool check in `uniswapV3SwapCallback`, letting a fake V3 pool pull any token balance above RP12's stored reserve. At pin the live WBNB excess is **487,740,640,610,310 wei = 0.00048774064061031 WBNB**, worth **$0.22229** at live Pancake V2 WBNB/USDT price **$455.7487/BNB** (gross). Fork-proven sweep on a fresh fork at block 142278764 succeeds and leaves the reserve untouched. After BSC gas (~$0.01077) and an optional unwrap/swap exit the on-chain net is **~$0.2082 USD** (or **$0.2115** if left as BNB). That is **far below the $5 floor**, is one-shot (gap becomes 0; no loops), and is **uneconomic to fund/repatriate from the Ethereum treasury** (bridge round-trip fixed fees > $1 vs $0.22 gross). **NO-GO.** The dossier's vulnerability analysis is correct, but its headline net (~$0.215) simply confirms the finding is dust; the max capped by live state is $0.2223 gross.

## 1. Dossier re-derivation against live state

- **Protocol/chain:** SushiSwap Aggregator (`RouteProcessor12`/`RouteProcessor13` family), BSC chain id 56. Target RP12 `0xB36599414542F6630d411485d968f25592cA9091`; RP13 sibling `0x82595Fc9B72C0A3e5E0D4d83759cB3E56191BeFb`; WBNB `0xbb4CdB9CBd36B01bD1cBaEBF2De08d9173bc095c`.
- **Deployed code:** fresh `eth_getCode` at block 142278764 gives RP12 runtime size **24,383 bytes**, keccak **`0xfd8f99600f5116c93bb79d5f766d30168f25aa396798519f596a23119558e977`** — identical to dossier pin 141883958 (so no upgrade/fix). RP13 runtime 23,804 bytes, keccak `0x2a43b4e2681f00a128b32c35664e0ad0297023c0e475c5978319c8af4e3d3a71`.
- **Bug path verified in deployed code:** `processRoute` selector `0x01a8a270`; route frame `version=1, uint40=0, poolNumber=1, cmd=4, token=WBNB, poolType=1, pool=<FakePool>, dir=0, to=<attacker>, roundingReserve=0, uint48=0`. RP12 sets `lastCalledPool` to attacker-supplied pool, calls `pool.swap(...)`; callback only checks `msg.sender == lastCalledPool` and calls `_transferAboveReserve`, which reverts if requested > balance − reserve. The fake pool passes `amount = gap` and forwards received WBNB to the attacker. No role, signature, allowance, principal, or victim is needed.
- **Live state (raw RPC saved in `evidence/live_state_bsc_pin.json`):**
  - RP12 WBNB balance = **14,792,243,769,110,891 wei**; stored reserve at `keccak256(abi.encode(WBNB, 0xe4d9…95c7)) = 0x12e29a13…eb04f` is **14,304,503,128,500,581 wei**; excess = **487,740,640,610,310 wei**. These are **exactly identical** to the dossier's values at its pin (141883958): the stale gap has persisted unchanged for ~394k BSC blocks.
  - RP12 native BNB balance **9,905,715,469,375,064 wei** equals its NATIVE reserve slot `0x2331321bcc5658` (gap **0**). RP13 native **16,379,425,807,186,931 wei** equals reserve (gap 0). RP13 WBNB balance 2,314,551,891,224,508 vs reserve 2,314,551,891,224,507 (gap 1 wei).
  - Full batch scan of **466 token addresses** (all 458 from prior Ethereum reserve evidence plus BSC majors) found **only** the RP12 WBNB gap > 1 wei. Every other token has ≤1 wei excess (reserve = balance − 1). Native sweep attempts revert (`transferAboveReserve: out of balance`) because the native reserve equals the balance; see `evidence/negative_controls.json` and `evidence/fork_poc_fresh.log`.
- **Path still reachable?** Yes. Fork test `Fresh238::test_wbnb_rp12` at exact block 142278764 PASSes: RP12 WBNB 14,792,243,769,110,891 → 14,304,503,128,500,581, reserve unchanged, attacker gain 487,740,640,610,310 wei, no pool funds left behind. No pause/upgrade/guard exists on RP12 for this path.
- **Difference table (dossier vs fresh live):**

| Claim | Dossier (block 141883958) | Fresh live (block 142278764) | Difference |
|---|---|---|---|
| RP12 codehash | `0xfd8f9960…58e977` | same | unchanged |
| RP12 WBNB balance/reserve/gap | 14,792,243,769,110,891 / 14,304,503,128,500,581 / 487,740,640,610,310 | identical | unchanged |
| BNB price | $464.29 (Dexscreener 2026-12-27) | **$455.7487** (Pancake V2 WBNB/USDT reserves at block 142278764) | −$8.54 (−1.84%) |
| Gross USD | $0.22645 | **$0.22229** | −$0.00416 |
| Gas USD | $0.01097 (472,548 gas @ 0.05 gwei) | **$0.01077** | slightly lower due BNB price; gas price 0.05 gwei unchanged, baseFee 0 |
| Net USD | ~$0.21548 (keep BNB) | **$0.21152** keep BNB; **$0.20823** after Pancake swap to USDT | lower; still dust |
| Native BNB sweep | not mentioned | reserves equal balances; sweep reverts | no additional value; confirmed negative control |
| Ethereum sibling gaps | ~$0.07 aggregate | prior evidence gaps stETH/stLINK/STRCx/A7A5 sub-dollar; fresh spot-check RP12 stETH ~0.00001666 stETH, same dust order; full fresh ETH scan rate-limited | no material sibling found |

## 2. Cross-chain funding and repatriation (ETH treasury)

- **ETH → BSC (gas BNB):** Relay (`relay.link`) native ETH→BNB route, deposit contract on Ethereum `0x4cd00e387622c35bddb9b4c962c136462338bc31`; prior fresh-campaign live sample on this chain (EX-101, 2026-12-24) quoted 0.15 ETH (~$229) → 0.49910 BNB (~$227.84), impact ~0.69%, ~1 s; smaller amounts work down to ~0.10 ETH. Fallback: deBridge DLN DlnSource `0xeF4fB24aD0916217251F553c0596F8Edc630EB66` (ETH input: flat **0.001 ETH** (~$1.5 at prior $1,538 ETH) + ~4 bps transfer + solver margin), Stargate (LayerZero) BSC pool, or CEX Binance ETH→BNB withdrawal (KYC/minimum). **Live ETH↔BSC quotes could not be refreshed on 2026-12-30 (Relay API returned HTTP 429); fee figures are prior-campaign live quotes and are marked UNVERIFIED for freshness.** Fixed fees are clearly > $0.22 regardless.
- **BSC → ETH (repatriation):** sell BNB→USDT on Pancake V2 pair `0x16b9a82891338f9bA80E2D6970FddA79D1eb0daE` (live reserves 6,188,848.32 USDT / 13,579.52 WBNB; 0.25% fee; $0.22 size has negligible impact; swap gas ~0.000006 BNB), then Relay BNB→ETH or deBridge DLN (prior quote flat **0.005 BNB** (~$2.28) + ~4 bps, ~minutes). Fallback: Stargate BSC USDT pool `0x138EB30f73BC423c6455C53df6D89CB01d9eBc63`, CEX BNB deposit/ETH withdrawal. **All routes have fixed cost >$1, while gross is $0.2223.**
- **Gas-token acquisition:** BNB is obtained directly by bridging native ETH to BNB via Relay/deBridge; minimum practical amount ~$1-$2. No smaller economic route exists for a $0.21 gross.
- **Net repatriated value:** **$0** (actually negative once any bridge/CEX fixed fee or ETH gas is included). Keeping the $0.21 on BSC is the only positive on-chain number and does not reach the $5 GO floor.
- **Dated calendar:** none required; permissionless atomic sweep can execute immediately at T0 if one accepts uneconomic funding.

## 3. Private mempool / front-running

- BSC has **no canonical Flashbots Protect/MEV Blocker public default** like Ethereum. Use a private/low-latency route: **bloXroute BSC Protect/BDN** (account/auth in env), **48Club validator private RPC**, **NodeReal MegaNode private mempool**, or your own BSC node. Exact package command: `CONFIRM_BROADCAST=YES_I_UNDERSTAND ACKNOWLEDGE_NO_GO=YES_I_UNDERSTAND_NET_0_21_USD PRIVATE_KEY=… PRIVATE_RPC_URL=<private-bsc-endpoint> ./run.sh --broadcast` (env names only; never put key/URL in files). Fallback where no private relay is available: submit the single atomic tx directly via a trusted RPC; because it is a simple public sweep with no secret, a copycat can see the calldata and race the same gap.
- **Copycat/front-run analysis:** The path is permissionless and gap is only 0.0004877 WBNB; any searcher watching the mempool can replicate the same call and take the dust. It is atomic, so funds cannot be stolen mid-tx; the risk is being pre-empted before inclusion. Worst-case loss is gas ~$0.0108 plus potential failed tx gas. No private route changes the dust economics.

## 4. Flashloan feasibility

1. **Atomic flashloan of required asset (WBNB):** Technically available at **Aave V3 BSC Pool `0x6807dc923806fE8Fd134338EABCA509979A7e0cB`**, WBNB aToken `0x9B00a09492a626678E5A3009982191586C444Df9` holding **124,924.075229197952093129 WBNB** live; `FLASHLOAN_PREMIUM_TOTAL() = 5` (0.05% = 5 bps). Interface: `flashLoanSimple(receiver, WBNB, amount, data, referralCode=0)`; repayment = amount × 1.0005. Exact math for a gap-sized borrow `0.00048774061061031 WBNB`: fee = 243,870,320,305 wei (0.000000243870320305 WBNB ≈ $0.000111); repayment 0.000487984510930615 WBNB. Borrowing WBNB adds no capability (attack needs zero input principal) and returns the same capped sweep; net remains ~$0.21 < $5. Larger borrows (e.g., 1 WBNB fee 0.0005 WBNB ≈ $0.228) exceed the entire gross gap. **Unnecessary / economically irrelevant.**
2. **Acquisition-only flashloan:** Not applicable — no token acquisition is needed; only BNB gas (0.0000236274 BNB ≈ $0.01077). A flashloan of WBNB cannot pay gas.
3. **LP/receipt/PT token flashloan:** Not applicable — the exploit pulls RP12's own WBNB excess via the callback; no LP/PT receipt token is involved; RP12 holds no LP position.
4. **Flashloan + collateralized loop:** Not applicable — no collateral/loop; there is no yield or repeatable stream and gap is consumed in one tx.
5. **Cross-chain / non-atomic variant:** None improves value. BSC WBNB gap is 0.0004877 WBNB; Ethereum crossings add fixed fees > value. Other-chain RP12/13 balances are either reserve-synced or ≤1 wei token gaps; all chain siblings found are dust (`evidence/siblings.json`).
6. **Final determination:** **Unnecessary (capital is dust):** only gas principal 0.0000236274 BNB (~$0.01077); no borrow needed; any flashloan adds fee/repayment with zero added sweep; max net ~$0.21 < $5.

## 5. Minimum capital and loopability

- **All-in minimum capital (on-chain):** ~**$0.0108 USD** gas only (0.0000236274 BNB for 299,960 deploy + 122,588 `processRoute` + 50,000 unwrap gas at 50,000,000 wei/gas and $455.7487/BNB). No principal/allowance/lock. Add ~$0.0027 gas + ~$0.00056 fee if swapping to USDT; minimum all-in for USD exit ~**$0.014 USD**. Fits the $500 budget trivially, but profit is $0.21.
- **If funded from ETH treasury:** first BNB bridge fixed cost > $1 (deBridge flat 0.001 ETH, Relay minimum ~0.10 ETH sample), so all-in capital to play from ETH is >$1 and net to ETH treasury is negative; this dominates the $500 budget discussion.
- **Loopability:** **not loopable** (`loops = 0`). Binding constraint is a finite one-shot balance surplus: after sweep RP12 WBNB balance equals reserve, so a second sweep of WBNB sees gap 0 and reverts (`transferAboveReserve: out of balance`). Token rounding gaps are ≤1 wei each; no time accrual/epoch/reward stream exists. Stop condition: one transaction; no repeat or maturity.

## 6. Maximum profit and siblings

- **Optimized size:** Fixed by live gap; requesting more than `balance − reserve` reverts (fork negative control). Max gross = 487,740,640,610,310 wei WBNB = **$0.22229**; max on-chain net after unwrap+swap = **$0.20823** (or $0.21152 if keeping BNB); max to ETH treasury = **$0** (negative after bridge).
- **Sibling table:**

| Target | Chain | Address | TVL / live gap | Estimated extractable | Status | Evidence |
|---|---|---|---|---|---|---|
| RP12 WBNB stale reserve | BSC | `0xB365…9091` | WBNB gap 0.0004877406 WBNB ($0.2223) | $0.21 net | LIVE, fork-proven at 142278764 | `evidence/live_state_bsc_pin.json`, `evidence/fork_poc_fresh.log` |
| RP12/RP13 all other tokens | BSC | both RPs | 466 tokens scanned; only 1 wei gaps | <$0.0001 | LIVE but dust | `evidence/live_state_bsc_pin.json` |
| RP12/RP13 native BNB | BSC | both RPs | reserve = balance (gap 0) | $0 | negative control revert | `evidence/negative_controls.json` |
| RP13 WBNB | BSC | `0x8259…BeFb` | gap 1 wei | $0 | dust | `evidence/live_state_bsc_pin.json` |
| RP12/RP13 Ethereum rebasing-token gaps | Ethereum | same RP12/13 addresses | stETH/stLINK/STRCx/A7A5 gaps ~0.00001666 stETH etc.; prior aggregate ~$0.07 | ~$0.05-$0.10 total, gas-dominated | prior full scan + fresh spot check; full fresh scan UNVERIFIED (RPC 429) | `evidence/siblings.json` |
| RP12/RP13 native/tokens other chains | Base/Optimism/Arbitrum/Polygon/Avalanche | same RP12/13 addresses | native gaps 0 (correct padded slot); spot WETH/WPOL/WAVAX/USDC/USDT gaps ≤1 wei | $0 in spot check | LIVE reserves synced; full token-list scan UNVERIFIED | `evidence/native_spot.json` values in `evidence/siblings.json` |

- **Total capped:** ~$0.21 on BSC; no sibling found with ≥$5. Caps are fixed on-chain gap and sub-dollar sibling dust; exit depth is ample but irrelevant at $0.22.
- **Duplicate/overlap check:** `pocs/INDEX.csv` contains only EX-238 for SushiSwap Aggregator/RouteProcessor12; `EX-337` is Sushi Furo (different contract/protocol); no prior `EX-01..EX-223` report overlaps this RP12/13 sweep. No duplicate GO.

## 7. Timing, locks and maturity

- **Best execution window:** immediate; permissionless, atomic, no gate/oracle/epoch/victim. Can be included in any BSC block while codehash/gap remain unchanged.
- **Locks > 24 h:** none (`maturity_days = 0`, `maturity_date = ""`). No way to grow the gap permissionlessly; it only exists from stale accounting and can shrink if RP12 flows/reserve sync.
- **Dated calendar:** T0 now → single tx deploy FakePool + processRoute + optional withdraw/swap (same block/seconds) → keep BNB/USDT on BSC; no maturity or lock; ETH repatriation not economic.

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract: RP12 callback/reserve guard behavior or upgrade/fix | L | H | Re-run preflight live codehash `0xfd8f…e977`, balance/reserve/gap; fork simulation; abort on any gap/codehash change | Live codehash unchanged; upstream could add canonical-pool guard/sweep |
| Smart contract: request > gap reverts; reserve protected | M | M | Request exactly balance−reserve (487,740,640,610,310 wei); negative controls tested | None at current state |
| Market: BNB price / Pancake exit slippage | L | L | Live Pancake V2 reserves deep ($6.19M USDT); dust size negligible impact; unwrap/swap quote | BNB price move changes $0.22 by cents |
| Execution: gas price spike/revert/nonce/RPC failure | M | L | Dry-run fork at pin; private/low-latency RPC; gas cost ~$0.011; abort gates in run.sh | Worst-case loss gas ~$0.011 per attempt |
| MEV/front-run: copycat sweeps public gap first | H | L | Private BSC route (bloXroute/48Club/NodeReal/own node), single atomic tx | Because path is public and no secret, a searcher may pre-empt dust; no principal at risk |
| Bridge/cross-chain: ETH↔BSC funding/repatriation fee/liveness | H | H | Do not bridge for $0.21 gross; if testing, use Relay/deBridge with fallback Stargate/CEX | Fixed fees > gross; net to ETH treasury negative regardless |
| Regulatory/legal: none material (public sweep of unaccounted router dust) | L | L | Self-custody, lawful jurisdiction; no KYC/allowlist on path | No material issue |
| Counterparty/admin: Sushi owner/admin cannot pause this RP12 path? code immutable/no pause; owner rescue possible | L | L | No admin dependency for execution; monitor codehash | Owner could sweep/upgrade RP12 if capability exists; not our reliance |
| Token behavior: WBNB standard wrap/unwrap; no fee-on-transfer/rebase | L | L | Live WBNB balanceOf/withdraw in fork; reserve mapping confirmed via vm.load | None |
| Worst-case loss | — | — | Gas-only path: lose ~$0.011 per reverted/front-run attempt; bridge attempt loses fixed fee >$1 if tried | Worst-case ~$0.011 on-chain; no principal locked |

## 9. Execution package

- `broadcast/README.md` — commands, addresses, env names, expected output, abort conditions, explorer links, private route, rollback, economics.
- `broadcast/run.sh` — guarded runner: default `--dry-run` (local fork, no key required); `status` preflight checks chain id 56, RP12 codehash, live balance/reserve/gap == expected; `--broadcast` requires `CONFIRM_BROADCAST=YES_I_UNDERSTAND`, `ACKNOWLEDGE_NO_GO=YES_I_UNDERSTAND_NET_0_21_USD`, `PRIVATE_KEY`, `PRIVATE_RPC_URL` (chain id 56).
- `broadcast/submit.sh` — wrapper for `--broadcast` with identical gates.
- `broadcast/script/Exploit.s.sol` — no-dependency Foundry script; `DRY_RUN=1` forks `RPC_URL` and pranks a local actor; `DRY_RUN=0` uses `vm.startBroadcast(PRIVATE_KEY)` from env, deploys FakePool, calls `processRoute`, unwraps WBNB.
- `broadcast/src/FakePool.sol` — fake V3 pool implementing `swap` and calling RP12 callback.
- `broadcast/unsigned_tx.json` — unsigned calldata template (no key/signature/nonce/gas).
- **Exact commands:**
  ```sh
  cd execution-campaign/reports/EX-238-sushiswap-agg-bsc-stale-reserve-sweep/broadcast
  export RPC_URL=<bsc-rpc>          # env name only; chain id 56
  ./run.sh status
  ./run.sh --dry-run                # no key; expects preflight gap=487740640610310 and SweepRun
  # NOT RECOMMENDED (NO-GO; double-gated):
  export PRIVATE_KEY=<signer-key-in-env>
  export PRIVATE_RPC_URL=<private-bsc-rpc-in-env>
  export CONFIRM_BROADCAST=YES_I_UNDERSTAND
  export ACKNOWLEDGE_NO_GO=YES_I_UNDERSTAND_NET_0_21_USD
  ./run.sh --broadcast
  ```
- **Expected dry-run output (live at block 142288227 during validation):** preflight `chain=56`, RP12 codehash `0xfd8f…e977`, `WBNB_balance=14792243769110891 WBNB_reserve=14304503128500581 gap=487740640610310 wei`; trace emits `SweepRun(actor=0x…bEEF, dryRun=true, rpBalanceBefore=14792243769110891, reserve=14304503128500581, requested=487740640610310, wbnbReceived=487740640610310, rpBalanceAfter=14304503128500581, bnbAfter=1000487740640610310)`; `Script ran successfully.`
- **Abort conditions:** missing RPC_URL; chain id ≠ 56; codehash ≠ `0xfd8f…e977`; no gap; gap ≠ 487,740,640,610,310 wei (state changed); `PRIVATE_KEY` set during dry-run; missing/incorrect broadcast acks or private RPC env; private RPC chain id ≠ 56; any forge simulation failure.
- **Simulation/fork evidence:** `evidence/fork_poc_fresh.log` (Fresh238 tests at block 142278764: positive RP12 WBNB sweep PASS; native/over-gap negative controls revert), `evidence/dry_run.log`.
- **Explorer links:** RP12 https://bscscan.com/address/0xB36599414542F6630d411485d968f25592cA9091 ; WBNB https://bscscan.com/address/0xbb4CdB9CBd36B01bD1cBaEBF2De08d9173bc095c ; Pancake V2 pair https://bscscan.com/address/0x16b9a82891338f9bA80E2D6970FddA79D1eb0daE .
- **Private-mempool submission:** set `PRIVATE_RPC_URL` to bloXroute BSC Protect/BDN, 48Club validator, NodeReal private, or own node; run `./run.sh --broadcast` (never public mempool).
- **Rollback/exit plan:** if FakePool deploy lands but processRoute fails, gas for deploy is spent (~300k gas ≈ $0.007); no token balance is stranded (FakePool holds 0), retry or abandon. If processRoute succeeds, WBNB is delivered to signer; unwrap `withdraw` to BNB; if unwrap fails, WBNB remains in signer wallet, sellable on Pancake V2. No approvals or locks exist; no rollback required.

## 10. Verdict and reasoning

**NO-GO** (`no_go`, confidence HIGH). The bug is a genuine live permissionless sweep, but the live state caps it at **0.00048774061061031 WBNB gross ($0.22229)**; net on BSC after gas is **$0.2082-$0.2115**, far below the $5 threshold; the gap is one-shot (no loop/maturity); and ETH-treasury funding/repatriation costs fixed fees > $1, making all-in treasury net negative. The single blocking fact is **live capped value < $5 and uneconomic repatriation**. What would flip the verdict: a materially larger token balance above reserve on RP12/RP13 (on BSC or a bridgeable chain) at a fresh pin, or a funded BSC gas position with no bridge cost plus a gap ≥ ~$5.10 gross; then re-derive with the same live-state/fork package. Residual caveats: sibling full token scan on non-BSC chains and full fresh Ethereum re-scan were rate-limited/UNVERIFIED (prior ETH evidence and spot checks show dust); bridge quotes not refreshed live (Relay API 429) but fixed fee floor is far above gross.

## 11. Evidence index

- `evidence/live_state_bsc_pin.json` — BSC block 142278764 header/hash/timestamp/gas, RP12/RP13 codehash, WBNB balance/reserve/gap slot, native reserves, 466-token scan gap summary.
- `evidence/market_liquidity_bsc.json` — Pancake V2 WBNB/USDT reserves, BNB price $455.7487, depth, V3 pool addresses, exit arithmetic.
- `evidence/fork_poc_fresh.log` — Foundry fork PoC at block 142278764 with positive RP12 WBNB sweep and native/over-gap negative controls.
- `evidence/negative_controls.json` — enumerated negative controls and revert reasons.
- `evidence/siblings.json` — BSC full scan, Ethereum prior/spot gaps, other-chain native spot checks, duplicate check.
- `evidence/calculations.json` — exact gross/gas/fee/net arithmetic and flashloan math.
- `evidence/dry_run.log` — broadcast package dry-run output with SweepRun event.
- `UNVERIFIED`: fresh Relay/deBridge ETH↔BSC quote (API 429; prior live quote cited; fixed fee floor ≫ gross); exhaustive full token-list scan on non-BSC chains (native and major-token spot checks show gap 0/≤1 wei; prior Ethereum full scan shows sub-dollar rebasing gaps).
