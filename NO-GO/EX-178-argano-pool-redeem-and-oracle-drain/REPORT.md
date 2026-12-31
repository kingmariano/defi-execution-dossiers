# EX-178 — Argano — Polygon

**Verdict:** NO-GO · **Category:** no_go
**Confidence:** HIGH · **State checked at:** 2026-12-24T21:50:33Z (Polygon block 99,629,000)
**Dossier:** `extractables/executable_now/EX-178-argano-pool-redeem-and-oracle-drain.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

Argano's 8,595-byte Polygon `Pool` omits the `10**missing_decimals` divisor in `redeem`, and its
permissionless `Treasury.updateOracles()` + dust Uniswap-V2 pair `sync()` lets anyone set the oracle
to attacker-chosen low/high values over two 601 s windows. All three live pools are still vulnerable at
fresh block **99,629,000** (code hashes unchanged, not paused, not migrated): `0xc477` holds 344,749 raw
USDT, `0x941256` holds 334,671 raw USDT, `0x934175` holds 1,037 sats WBTC. Fork-proven extraction is
0.343352 USDT + 0.332671 USDT + 1,026 sats WBTC = **$1.178 gross** at fresh prices. After 8.25M gas
@280 gwei (2.31 POL = $0.132), Relay funding ($0.322 ticket incl. gas), QuickSwap consolidation and LiFi
USDT→ETH exit fees, **all-in net = $0.958** (realizable at current state). That is **$4.04 below the
$5 GO threshold**; the pools are tiny and fixed bridge fees consume ~6% of gross. No atomic flashloan
can span the 1-block collect delay + two 601 s oracle windows, and capital is dust ($0.125 tokens).
**NO-GO.**

## 1. Dossier re-derivation against live state

- **Chain / pins:** Polygon PoS (chain id 137). Dossier pin block **99,577,324** (`0x5ef6dec`, hash
  `0x24d89d…7be1`, timestamp 1798071514 = 2026-12-24T00:18:34Z). Fresh pin **99,629,000** (`0x5f037c8`,
  hash `0x49884a8a67544ba467febbeee4720ccf886572d9f648dec1437a639f80d30da6`, timestamp 1798149033 =
  2026-12-24T21:50:33Z). Raw headers/RPC in `evidence/block_headers.json` and
  `evidence/live_state_and_raw_rpc.json`.
- **Code unchanged (keccak256 runtime, fresh & dossier pins identical):**
  - Bug A Pool `0xc477EB0071f9BB9cf17b6364d5d2b9EE4540e8F5`: 8,595 B, `0x5d5bab09e421d6a7b74057e8f375a019372d60433839a9ab67addeaf4b2ec529`
  - Bug B Pools `0x941256B916aDD1e0939C955c5c621768F83E5ed0` and `0x9341755A2DC178c1278B5cB701e8436187c1A881`: 8,619 B, `0xe30f539c15ce0fbc028cea6565c817e26380c775b1e496054bad0303f65866a2`
  - Treasuries `0x9ad9960C788a5345ac37bE638a5593b8e00f8982` / `0xABF0480DF2E9876C373CD6d6C963E95447BF750C`: 18,841 B, `0x140327176fafec96bd96fa563a0dd011035aac42af8efabd7937037b881a5461`
  - Dollar `0xb98084b918e0F5C769a2BfC1DC820b4515Dd696E` / `0x8082E780047C0bde420DD730AD3C0D7659a58027` (4420 B), Share tokens (5130 B), pairs `0x29D241…` / `0x35195c…` (8742 B, `0xf9ffcb58…0b71`).
- **Live state at fresh pin:** Pool U1 collateral `344,749` raw USDT; Pool U2 `334,671` raw USDT; Pool B
  `1,037` sats WBTC. `migrated=false`, `mint_paused=false`, `redeem_paused=false` on all three;
  `collect_redemption_delay=1` (all), `redemption_delay=1` (U1) / 30 (U2, B); `unclaimed_pool_collateral=0`
  (except adapter `0x250` = 104,040 liability). `getMissing_decimals()` = 12 (USDT pools) / 10 (WBTC);
  `getCollateralPrice()` = 999,400 (USDT) / 48,485,109,921 (WBTC at $48,485.11). Treasury U stored
  `dollarPrice()` = 124,318,615 (stale), `effective_collateral_ratio()` = 668,003,
  `target_collateral_ratio()` = 1,000,000, `collateral_ratio_paused=false`. Treasury B stored
  `dollarPrice()` = 48,485,061,435 (stale), `effective_collateral_ratio()` = 1,000,000,
  `collateral_ratio_paused=true`. Pair U reserves `(1,000,000,000 AGOUSD, 1 raw USDT)`, Pair B reserves
  `(1 WBTC sat, 100,000,000 AGOBTC)`, both `blockTimestampLast=1754601335` (stale).
- **Bug path still reachable (fork block 99,629,000, `evidence/fork_test_fresh_pin.log`):**
  - Bug A: `Pool.mint(1 raw USDT,0,0)` calls permissionless `updateOracles()` → D=999,399,999, P=999,400,
    e=668,003, mints 997,000,000 raw AGOUSD. Buggy `redeem(516 wei AGOUSD,0,0)` computes collateral output
    without `/10**12`: claim **343,353 raw USDT**; after `vm.roll(+2)` `collectRedemption()` pays it;
    attacker +343,352 raw, pool U1 ends 1,397 raw. Immediate `collectRedemption()` reverts (negative control).
  - Bug B USDT: after 601 s low oracle D=998,409 and main mint 1,009 raw, then 999 raw USDT + `sync()`,
    601 s high oracle D=998,410,574, redeem/collect pays **+332,671 raw USDT**; pool U2 left 1,001 raw.
  - Bug B WBTC: seed 29 sats, low D=47,281,661,007, main mint 210 sats, 9 sats WBTC + sync, high
    D=472,817,046,442, redeem/collect pays **+1,026 sats WBTC**; pool B left 2 sats.
  - Negative control: normal 8,619-byte pool `0x941256` does **not** drain on Bug A formula (claim 0 for
    516 wei, attacker loses 1 raw USDT; log in fork test).
- **Dossier vs live differences:**

| Item | Dossier said | Live observation | Explanation |
|---|---|---|---|
| Pin timestamp | 1798071553 | Block 99,577,324 timestamp **1798071514** | 39 s header mismatch in dossier text |
| Bug A claim/profit | 343,352 raw claim / 343,351 profit (line 48/87); table line 88 says 343,351 | Fresh fork: claim **343,353**, profit **343,352**, pool end 1,397 | P rose 998,900→999,400 at fresh pin; rounding +1 raw |
| Bug B USDT / WBTC | 332,671 raw / 1,026 sats | **332,671 raw / 1,026 sats** | unchanged |
| Gross USD | ~$1.158 | **$1.17832** | WBTC price $46,979.74→$49,002.82; USDT 0.9993 |
| Gas / net | Gas 7.24M ~$0.114 → net ~$1.04 | 8.25M gas @280 gwei = 2.31 POL **$0.1317**; all-in net **$0.958** | Dossier omitted cross-chain funding/exit/consolidation fixed fees (~$0.06–0.09) |
| Gas token / POL price | POL $0.0562 | POL **$0.057030** | fresh DefiLlama 1798150721 |

## 2. Cross-chain funding and repatriation (ETH treasury)

- **ETH → Polygon:** Relay live quote (2026-12-24T22:25Z) **0.0002 ETH → 4.940989866625717386 POL**
  (`requestId 0x…`, fees gas $0.009176 + relayer $0.031472 incl. service $0.02036; ~1–4 s; source gas
  32,416 @ ~0.245 gwei). Total treasury outlay **$0.32158** (0.0002 ETH = $0.312404 + $0.009176 gas).
  Fallbacks: LiFi/LayerSwap 0.0002 ETH → **5.36791217 POL** (source gas ~$0.0825; worse), Across
  SpokePool `0x5c7BCd6E7De5423a257D81B442095A1a6ced35C5`, Stargate, or CEX POL withdrawal. Gas-token is
  POL; 4.941 POL covers 2.31 POL exploit gas + ~2.21 POL token acquisition + ~0.42 POL leftover.
- **Token acquisition:** Buy 3,012 raw USDT ($0.00301) + 248 sats WBTC ($0.1215) on Polygon with ~2.21
  POL via QuickSwap/Uniswap V3. Live QuickSwap route [WPOL,USDT,WBTC]: 2.22 POL → 125,110 raw USDT →
  256 sats WBTC; 0.57 POL → 32,123 raw USDT.
- **Polygon → ETH:** Consolidate all value to USDT: Bug A+B final wallet USDT 679,035 raw; swap 1,274
  sats WBTC → **612,666 raw USDT** via QuickSwap WBTC/USDT pair `0x7847350b4c25f564b5a165389fdceea99e1ed3bd`
  (reserves 174,974 sats / 85,010,842 raw USDT); swap leftover ~0.421 POL → ~23,725 raw USDT. Total
  **1,315,426 raw USDT**. LiFi/Relay live quote 1,323,500 raw USDT → **0.000824198434433059 ETH**
  (fees: LiFi fixed $0.0033 + relayer gas $0.0070 + service $0.0209; source gas $0.0086; ~4 s);
  scaled output for 1,315,426 raw ≈ **0.00081917 ETH = $1.27956**. Fallback: bridge USDT and WBTC
  separately via LiFi/Relay (1274 sats WBTC → 0.000385085 ETH; 679,035 raw USDT → 0.000414441 ETH),
  Across, or CEX. **Net repatriated value = $1.27956 − $0.32158 = $0.95798.** Fixed bridge/exit fees
  (~$0.06–0.09) plus 5% price/spread drag on tiny tickets are a material share of the $1.178 gross.

## 3. Private mempool / front-running

- Polygon PoS has no canonical Flashbots Protect or MEV Blocker relay. Use **bloXroute Protect Polygon**
  `https://polygon.rpc.blxrbdn.com` (or another private validator RPC via `PRIVATE_RPC_URL`), chain id 137
  checked. Submission command:
  `PRIVATE_RPC_URL=$PRIVATE_RPC_URL PRIVATE_KEY=$PRIVATE_KEY CONFIRM_BROADCAST=YES ./run.sh stage <N> --broadcast`.
- Copycat analysis: `Treasury.updateOracles()` is public; between stages 3→4 and 4→5 the pair reserves and
  oracle are observable. A copycat could call `updateOracles` at a different time, move pair reserves, or
  front-run the redeem/collect in the same block. Mitigation: send update+mint/redeem/collect as private
  bundles/transactions, re-read `dollarPrice()`, pair reserves and pool balance immediately before each
  stage, and abort if computed profit < gas. Total value at risk is ~$0.24 working capital / $0.32 bridge
  ticket; worst-case loss from MEV/abort is gas + source gas (~$0.05–$0.35). The $1.18 gross is below the
  economic incentive for sophisticated MEV on Polygon, but not zero.

## 4. Flashloan feasibility

1. **Atomic flashloan of required asset:** Required assets are USDT (1 raw for Bug A; 3,011 raw for Bug B
   USDT) and WBTC (248 sats for Bug B WBTC). Live providers at pin 99,629,000: **Aave V3 Polygon Pool**
   `0x794a61358D6845594F94dc1DB02A252b5b4814aD` has **12,410,909.864019 USDT** and **775.14327748 WBTC**
   underlying liquidity, `FLASHLOAN_PREMIUM_TOTAL=5` bps (fork-tested: flashLoanSimple of 247 sats WBTC
   premium **1 sat**; 1 raw USDT premium **1 raw**); **Balancer V2 Vault** `0xBA1222…` holds 33,367.220335
   USDT + 7.27629044 WBTC with 0% flash fee (fee collector `0xce8868…` `getFlashLoanFeePercentage()=0`).
   Repayment math is trivial (1 raw USDT → repay 2 raw; 247 sats → repay 248 sats) **but no atomic
   flashloan can span the required state/time**: Bug A requires `block.number - redeemBlock >= 1` before
   `collectRedemption()`; Bug B requires two ≥600 s oracle updates (fork uses +601 s each). A single tx
   cannot wait blocks/601 s and repay.
2. **Acquisition-only flashloan:** borrowing 3,012 raw USDT + 248 sats WBTC has 5 bps fee < $0.00001, but
   the borrowed principal cannot be held across the 601 s waits and 1-block collect; acquisition via 2.21
   POL is cheaper and not time-bound.
3. **LP/receipt/PT token flashloan:** not applicable — Argano Dollar/Share supplies are 99.9% held by team
   EOAs and have no external market; no lender accepts AGOUSD/AGOBTC; Uniswap pair LP tokens are not needed
   for the transfer+`sync()` manipulation.
4. **Flashloan + collateralized loop:** not applicable — no lending market collateralizes AGOUSD/AGOBTC or
   pool LP; no loop.
5. **Non-atomic variant:** capital is dust, so best funding is own treasury ticket **0.0002 ETH → 4.941 POL**
   (cost $0.322); no flashloan required.
6. **Final determination:** **impossible** for an atomic flashloan (multi-block/time gates); **unnecessary**
   because capital is dust ($0.1245 tokens + ~$0.132 gas); if a hypothetical flashloan could span it, 5 bps
   fee on $0.13 ≈ $0.00007, immaterial. `flashloan_feasible=false`, `flashloan_fee_usd=0`.

## 5. Minimum capital and loopability

- **On-chain working capital:** 3,012 raw USDT ($0.00301) + 248 sats WBTC ($0.12153) + 2.10 POL exploit gas
  ($0.11976) = **$0.24430**.
- **All-in from ETH treasury:** 0.0002 ETH ticket ($0.312404) + $0.009176 source gas = **$0.32158**
  (also covers gas and token swaps; leftover POL is recovered). **Fits $500 budget easily**; no shortfall.
- **Loopable:** **No** (`loopable=false`, `loops=0`). Each exploit is a one-shot drain of a finite pool:
  after execution pool balances are 1,397 raw USDT, 1,001 raw USDT and 2 sats WBTC; no repeat value remains.
  The three legs are independent one-shots (profits: 0.343352 USDT, 0.332671 USDT, 1,026 sats WBTC), not
  compounding loops. Stop condition: after third collect, or abort if pool balances/migrated/paused change.

## 6. Maximum profit and siblings

- **Live gross:** USDT profit 676,023 raw = 0.676023 × $0.9993 = $0.675550; WBTC 1,026 sats =
  0.00001026 × $49,002.82 = $0.502768; **gross $1.178319**. Gas 2.31 POL = $0.131740; funding loss
  (ticket + gas − POL received value) $0.039794; return/source gas and bridge fees embedded in exit quote
  ~$0.048; token acquisition/Amm swap costs ~$0.0004; **net $0.95798**. Optimized size is fixed by the
  pools (drain 100%); cannot scale beyond live balances.
- **Sibling scan (all 606 Argano contracts, multicall at fresh pin 99629000;**
  `evidence/siblings_and_value_scan.json`**):**

| Target | Chain | Address | TVL / live value | Est. extractable | Status | Evidence |
|---|---|---|---|---:|---|---|
| Argano Bug A Pool | Polygon | `0xc477…e8F5` | 344,749 raw USDT ($0.3445) | $0.3430 gross | **LIVE exploitable** | fork test, code 8,595 B |
| Argano Bug B USDT Pool | Polygon | `0x941256…5ed0` | 334,671 raw USDT ($0.3344) | $0.3324 gross | **LIVE exploitable** | fork test, code 8,619 B |
| Argano Bug B WBTC Pool | Polygon | `0x934175…A881` | 1,037 sats WBTC ($0.5083) | $0.5028 gross | **LIVE exploitable** | fork test |
| Adapter Pool | Polygon | `0x250EFc…D00b` | 104,040 raw USDT ($0.1040) | $0 | `migrated=true`, unclaimed liabilities only | live call |
| Adapter Pool | Polygon | `0x610094…2043` | 313 sats WBTC ($0.1534) | $0 (unverified bricked path) | normal 8,619 formula, treasury bricked per dossier | live balance; `UNVERIFIED` no fork |
| Foundry | Polygon | `0xb4825e…fbdC` | 3 sats WBTC ($0.0015) | $0 (dust/locked) | no unprivileged sweep found | multicall scan |
| Other 27 Pools (8,595/8,619 clusters) | Polygon | e.g. `0xfb9c…`, `0x8a37…` | 0 | $0 | empty | multicall scan |
| 7,941-byte Pool cluster (9 pools) | Polygon | e.g. `0xd72d…` | 0 | $0 | empty | multicall scan |

- **Other chains / duplicates:** Argano lineage has 606 Polygon contracts only (no other chains); no
  duplicate/overlap in `pocs/INDEX.csv` (223 dossiers) or prior EX-01…EX-83 reports
  (`evidence/duplicate_check.txt`). **Cap:** pool collateral + fixed bridge/exit fees; there is no way to
  scale beyond ~$1.18 gross today. Sibling watch: 8 pools in buggy clusters currently empty could be
  funded later; re-scan if TVL appears.

## 7. Timing, locks and maturity

- **Gates:** Bug A `collect_redemption_delay=1` block; Bug B two oracle periods of 600 s
  (`PERIOD=600`, `updateRequiered=true` because pair last update 2025-08-07 / 2026-02 stale), minimum
  ~601 s each; both are permissionless (`Treasury.updateOracles()` proved callable by attacker in fork).
  No >24 h lock; `maturity_days=0`, `maturity_date=""`.
- **Best execution window:** immediate; pools are dormant and have stayed unchanged since dossier pin.
  A third party calling `refreshCollateralRatio()` would make USDT Bug B unprofitable (stale e=668,003
  → live calc ratio ~1,826/227), but Bug A and WBTC Bug B remain. Monitor call before funding.
- **Calendar (T0 ≈ now):** T0 status/preflight → ETH→POL Relay (~1–4 s) → acquire USDT/WBTC (~2 swaps) →
  Bug A stage 1/2 (~2 blocks) → Bug B USDT stages 3/4 (wait 610 s) / 5/6 (wait 610 s) → Bug B WBTC
  stages 7/8 (wait 610 s) / 9/10 (wait 610 s) → consolidate WBTC+POL to USDT → LiFi USDT→ETH (~4 s).
  Total ~21–25 minutes including four 601 s waits; all same day.

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract: pool paused/migrated/fixed/upgraded before execution | L | H | immutable bytecode verified at fresh pin; preflight checks `migrated`/`mint_paused`/`redeem_paused`, code size/hash and balances; re-fork immediately before | Pool could already be drained by another actor; abort |
| Smart contract: Bug B formula/oracle rounding changes due P/price move | M | M | script recomputes D/P/e and caps dRedeem; fork simulation threshold checks; abort if profit < gas | Minor rounding reduces profit by <$0.01 |
| Oracle manipulation: third party calls `updateOracles()` / moves pair reserves during 601 s windows | H | M | private submission, monitor `dollarPrice()`/pair reserves, re-check immediately before each stage; execute stages promptly | Copycat can disturb TWAP; abort/retry |
| Market: USDT/WBTC/POL price moves on tiny notional | L | L | notional ~$1.18; immediate exit; prices only affect USD value slightly | Negligible |
| Market: exit liquidity/slippage on WBTC→USDT and USDT→ETH | L | M | live QuickSwap/Uniswap V3 pools deep relative to $0.50; consolidate; LiFi live quote; check min output | Fixed bridge fee ~$0.03–0.07 dominates; net still $0.96 |
| Execution: gas spike on Polygon | L | M | gas 8.25M @280 gwei = $0.132; abort if gas cost > expected profit; lower bound net remains positive until POL > ~$4/POL | At extreme gas, abort; max gas loss ~$0.05–0.13 |
| Execution: RPC failure/nonce/ordering/key handling | M | M | guarded run.sh chain-id/preflight, env-only key, private RPC, stage-by-stage with sleeps; no key in files | Retry/recover from wallet; funds stay in EOA |
| MEV/front-run: copycat front-runs redeem/collect or perturbs pair | M | M | bloXroute Protect private route; same-block/private stages; value at risk ~$0.3; atomic collect per leg | Cannot guarantee no copycat; worst-case loss gas+ticket ~$0.35 |
| Bridge: Relay/LiFi failure, delay, wrapped-asset mismatch | M | M | Relay primary + LiFi fallback + Across/Stargate/CEX; small ticket; verify route output before sending | Bridge fees/slippage; if stuck, funds remain in wallet/POL on Polygon |
| Regulatory/legal: sanctions/KYC/MEV rules | L | L | permissionless on-chain functions, no KYC; user responsible for own jurisdiction | Low |
| Counterparty/admin: owner/strategist/timelock pause or upgrade | L | M | immutable pool code; admin EOAs cannot pause? (`mint_paused` owner-callable by admin? preflight checks); monitor state; execute promptly | Admin could pause before execution; abort |
| Token behavior: USDT blacklist, WBTC proxy/admin | L | L | tiny balances; USDT/WBTC standard on Polygon; preflight balances | Blacklist risk negligible for attacker EOA |
| Flashloan/time-gate: unable to flashloan full path | H | L | not needed; own capital $0.32; documented as impossible atomically | None |

- **Worst-case loss:** funding ticket 0.0002 ETH ($0.312) + Polygon gas (~$0.13) + token acquisition
  ($0.125, recoverable as USDT/WBTC if swaps succeed). If execution reverts after funding, ~$0.32–0.45
  is at risk (POL can be returned minus bridge fee ~$0.03). No locked capital, no leverage, no liquidation.

## 9. Execution package

- Files: `broadcast/README.md`, `broadcast/run.sh`, `broadcast/submit.sh`, `broadcast/foundry.toml`,
  `broadcast/script/Execute.s.sol`, `broadcast/unsigned_txs.json`, vendored `broadcast/lib/forge-std/`.
- Commands (env names only):
  `cd execution-campaign/reports/EX-178-argano-pool-redeem-and-oracle-drain/broadcast`;
  `export RPC_URL=<POLYGON_ARCHIVE_RPC>`; `./run.sh status`; `./run.sh simulate` (dry-run, no key);
  for live stages `export PRIVATE_KEY=<KEY>`; `./run.sh stage 1` (dry-run simulation);
  broadcast only with `export CONFIRM_BROADCAST=YES`, `export PRIVATE_RPC_URL=<PRIVATE_POLYGON_RPC>`,
  `./run.sh stage 1 --broadcast` (then stage 2 next block; stages 3..10 with 610 s sleeps between
  3/4, 4/5, 7/8, 8/9).
- Preflight/abort: chain id 137; no migrated/paused; pool balances above dust; computed dRedeem ≤
  attacker AGOUSD balance; forge simulation passes; profit guard thresholds.
- Expected output: `BugA USDT profit raw 343352`, `BugB USDT profit raw 332671`, `BugB WBTC profit sats
  1026`, `DRY-RUN OK: fork PIN 99629000` (saved `evidence/broadcast_simulate.log` and
  `evidence/fork_test_fresh_pin.log`).
- Private submission command: `PRIVATE_RPC_URL=$PRIVATE_RPC_URL PRIVATE_KEY=$PRIVATE_KEY CONFIRM_BROADCAST=YES ./run.sh stage <N> --broadcast`.
- Rollback/exit: if stage 1 succeeds but stage 2 fails, `collectRedemption()` is permissionless and can be
  retried next block by the same attacker; if Bug B stages fail, attacker still owns seed AGOUSD/AGOBTC
  dust (worth ~$0.003/$0.12) and can bridge USDT/WBTC/POL back via LiFi/Relay independently. No multisig
  or contract holds funds besides pool dust.

## 10. Verdict and reasoning

**NO-GO (`no_go`).** Decisive verified facts: live exploit is still present and fork-proven, but total
gross extraction is **$1.17832** and maximum all-in net is **$0.95798** at fresh pin 99,629,000 — below
the $5 threshold by **$4.04**. Fixed cross-chain funding/exit fees and tiny-ticket swap drag consume
~$0.22 of gross; even before costs, gross $1.18 < $5. Atomic flashloan is impossible due 1-block collect
delay and two 601 s oracle updates; capital is dust ($0.3216 ticket), not capital-gated. No repeatable
loop: pools drain to 1,397 USDT / 1,001 USDT / 2 sats WBTC. Sibling scan of all 606 contracts found no
additional live value (only $0.0015 dust / liabilities). **What would flip the verdict:** pools' combined
collateral rising above ~$5.3 gross (e.g., new deposits in the 8 empty buggy-cluster pools or USDT/WBTC
balance growth), or a zero-fee exit/repatriation route plus >$5 gross; re-run `./run.sh simulate` and
recompute economics if TVL changes. Residual caveats: 0x610 bricked path not fork-tested; Across/Stargate/
CEX fallback quotes not captured live; no keys or broadcasts were made.

## 11. Evidence index

- `evidence/block_headers.json` — dossier 99,577,324 and fresh 99,629,000 headers/hashes/timestamps/baseFee.
- `evidence/live_state_and_raw_rpc.json` — raw JSON-RPC calls (headers, balances, pool/treasury/pair/oracle
  getters, code size/keccak) at both pins; bytecode hex elided in raw dump but keccak/length stored.
- `evidence/fork_test.sol`, `evidence/fork_test_fresh_pin.log` — Fresh Foundry tests at pin 99,629,000:
  Bug A, Bug B USDT/WBTC, immediate-collect and normal-pool negative controls, Aave flashloan proof.
- `evidence/broadcast_simulate.log` — guarded `run.sh simulate` output from the delivered package.
- `evidence/providers_and_flashloan_proof.json` — Aave V3/Balancer V2/Uniswap V3 live liquidity, fees,
  fork flashloan premiums, all five flashloan hypotheses and final determination.
- `evidence/providers_and_flashloan_proof.json` embeds `exit_quotes_extra` QuickSwap/Quoter quotes;
  `evidence/bridge_quotes.json` — fresh Relay/LiFi quotes.
- `evidence/calculations.json` — exact gross/gas/funding/acquisition/exit/net arithmetic, min capital,
  dossier reconciliation and verdict summary.
- `evidence/siblings_and_value_scan.json` — multicall3 scan of all 606 Argano contracts (native+USDT+WBTC).
- `evidence/duplicate_check.txt` — overlap check across 223 dossiers and existing reports (no matches).
- `UNVERIFIED`: 0x610 adapter pool's bricked-treasury path (not fork-tested; normal formula and live
  balance only); Across/Stargate/CEX fallback bridge quotes (only Relay/LiFi live quotes captured).
