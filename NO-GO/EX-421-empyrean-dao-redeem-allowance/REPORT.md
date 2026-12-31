# EX-421 — Empyrean DAO — Aurora

**Verdict:** NO-GO · **Category:** no_go
**Confidence:** HIGH · **State checked at:** 2026-12-31T00:20:28Z / Aurora block 231435955 (hash `0x27bba58bf3705784afd9194a20a2e98a72b93fb6829c0a50ce95e06f486bb22a`)
**Dossier:** `extractables/executable_now/EX-421-empyrean-dao-redeem-allowance.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

RD4 at `0x134DADF075cB331f22934D318D5D463C9c0Fb932` is still enabled on **Aurora mainnet (chainId 1313161554)** and its public `redeem()` still drains the deployer EOA's standing USDC.e allowance at a fixed 1.400142 USDC/EMPYR while the only EMPYR pool (Trisolaris TLP `0x6e46...`) prices EMPYR at ~$0.000065. Fresh fork proves the path: 4 raw USDC.e buys 49,979,921 raw EMPYR, which redeems for the deployer's entire **69,978 raw USDC.e ($0.069960 max gross)**.
**Every number is below the $5 floor by ~70x**: max gross is **$0.06996**; on-Aurora net after fresh gas is **+$0.02774** (373,834 gas × 70M wei × ETH $1,613.21 = $0.04222). All-in from an ETH treasury is **negative** (even a 100k-gas Ethereum L1 Rainbow Bridge deposit at live 0.628 gwei costs **$0.1014** > gross, plus a second L1 tx to withdraw after 12-16 h). One-shot, no loop, no time-accruing stream. **NO-GO (`no_go`).**

**Chain metadata correction:** the group assignment JSON and `pocs/INDEX.csv` labeled chain "Avalanche"; the actual deployed chain and chainId are **Aurora** (1313161554). The contracts do not exist on Avalanche. This package uses Aurora.

## 1. Dossier re-derivation against live state

- **Fresh pin:** Aurora block **231435955**, timestamp `1798676428` = **2026-12-31T00:20:28Z**, hash `0x27bba58bf3705784afd9194a20a2e98a72b93fb6829c0a50ce95e06f486bb22a` (`evidence/pin_block_raw.json`); `eth_chainId` = `0x4e454152` = **1313161554** (`evidence/gas_fresh.json`). Dossier pin was 231404000 (timestamp 1798657758, 2026-12-30T19:09:18Z); +31,955 blocks (~5h11m).
- **Deployed code unchanged:** RD4 runtime = **1,144 bytes**, keccak `0xdf081dfc6c8c15eb213c0074c3945969cf3a70b4c20a044800e68acde830c7a6` (sha256 `386868ef...`), identical to dossier hash. RD3/RD1/RD2 = 1,143 B keccak `0x233316c1...`; EMPYR = 5,239 B keccak `0x68058929...`; USDC.e = 5,179 B keccak `0xe15be156...`; TLP pair = 9,199 B keccak `0x124c24ef...` (`evidence/code_hashes_fresh.json`).
- **Live state at pin** (`evidence/state_reads_raw.json`, `evidence/rd4_storage_fresh.json`, `evidence/sibling_scan_fresh.json`):
  - USDC.e `0xB12BFcA5A55806AaF64E99521918A4bf0fC40802`: `balanceOf(deployer)` = **69,978 raw** (0.069978 USDC); `allowance(deployer, RD4)` = **999,107,354,379,646 raw**; `balanceOf(EMPYR token)` = **915,000,000 raw** (unchanged locked 915 USDC).
  - RD4 storage: slot0 = `0xD6b8CB253FD756c9f8570b07867968E336D39619` (owner), slot1 = EMPYR `0xE9F226...`, slot2 = USDC.e `0xB12B...`, slot3 = deployer payer, slot4 = `0x136e4df82d94bc78` = **1,400,142,262,470,753,400** (enabled multiplier).
  - TLP `0x6e46c69FE35eF5BB78D7f35d92645C74245a6567`: token0 = USDC.e, token1 = EMPYR, reserves **78,806 raw USDC / 1,211,775,817,488 raw EMPYR** (unchanged).
- **Bug path still present/reachable:** public `redeem()` (selector `0xbe040fb0`) has no access control; it takes the caller's full EMPYR balance, `EMPYR.transferFrom(msg.sender, 0x...dEaD, amount)`, computes `out = floor(amount * slot4 / 1e21)`, and calls `USDC.e.transferFrom(deployer, msg.sender, out)` using the standing allowance. No proxy/pause/role/whitelist/oracle/victim.
- **Fresh fork proof** (`evidence/fork_test.log`, `evidence/FreshPinPoC.t.sol`, tests run at fork block 231435955):
  - `test_fresh_exploit_max` PASS: exact-out `49,979,921` raw EMPYR costs **4 raw USDC**; attacker USDC 4 → **69,978 raw**; deployer USDC 69,978 → **0**; gross gain **69,974 raw** = $0.069960 at USDC $0.999794; internal gas **289,834** (4-tx estimated **373,834**); locked 915 USDC unchanged.
  - `test_negative_controls` PASS: RD1/RD2 (slot4 = 0, disabled) and RD3 (zero-address burn) all revert on `redeem()`.
  - `test_overcap_reverts` PASS: `49,979,922` raw EMPYR → floor payout 69,979 > deployer 69,978 → `redeem()` reverts.
- **Dossier differences (full table `evidence/dossier_reconciliation.md`):**
  - **Chain metadata:** assignment/INDEX say Avalanche; dossier and live chain are **Aurora**. No Avalanche deployment.
  - **Max amount error:** dossier claimed max 49,979,207 raw EMPYR → 69,977 raw USDC leaving 1 raw; live exact floor math gives `49,979,921` raw EMPYR → **69,978 raw USDC** (deployer left 0), and 49,979,922 reverts. Fresh fork confirms. Minor +1 raw USDC correction; verdict unchanged.
  - Gas: dossier 290,078/374,078 vs fresh 289,834/373,834; ETH price $1,556.42 → $1,613.21; on-Aurora net $0.03837/$0.02922 → **$0.02774** gross-net after gas (higher ETH, max-path still similar). Same state/allowance/reserves/code.
  - Dossier omitted bridge/repatriation economics; all-in from ETH treasury is negative (see §2).

## 2. Cross-chain funding and repatriation (ETH treasury)

Raw evidence: `evidence/bridge_routes.md`, `evidence/bridge_quote_probe.json`, `evidence/l1_gas_fresh.json`, `evidence/economics_calc.json`.

- **ETH → Aurora:** **Rainbow Bridge** (official, `https://rainbowbridge.app/`, docs `https://doc.aurora.dev/bridge/from-ethereum`). Asset: native ETH (also Aurora gas token; no swap needed for gas). Aurora help page `help.aurora.dev/article/15-bridge-fee` says the bridge itself charges **no fee**; transfers from Ethereum take **~10-20 minutes**; no documented minimum. Live Ethereum L1 gas price at `ethereum-rpc.publicnode.com` = **0.628 gwei** (628,489,642 wei) (`l1_gas_fresh.json`); a 100,000-gas deposit call = **$0.1014**, 150,000 gas = **$0.1521**, even 21,000 gas = $0.0213. The exact deposit contract call gas/quote/minimum is **UNVERIFIED** (LI.FI does not support Aurora — verified in `bridge_quote_probe.json`; `bridge.aurora.dev` DNS failed) but every contract-call deposit cost exceeds the $0.06996 gross. Failure modes: L1 spike, relayer delay, bridge pause. Fallbacks: CEX with Aurora support (KYC/min unknown) or Near Intents (Aurora/Near→other chains, fixed fee > value).
- **Aurora → ETH repatriation:** Rainbow Bridge withdrawal requires **two transactions** (Aurora initiate + Ethereum finalize) and takes **up to 16 hours (12 average)** per `doc.aurora.dev/bridge/to-ethereum`; cannot be canceled. L1 finalize gas ≥$0.10 at current gas. Even ignoring the swap, repatriation costs exceed the entire $0.07 gross. Fallback: leave on Aurora (~$0.0277 net) or CEX deposit if supported.
- **Gas-token acquisition:** ETH itself is Aurora gas token; same deposit supplies both gas and the 4 raw USDC via a tiny swap on Aurora (or USDC.e bridge). No separate token needed.
- **Net repatriated value:** **$0** (negative all-in). Illustrative 150k-gas deposit + 150k-gas finalize + Aurora gas = **−$0.2764**; even a single 21k L1 tx + Aurora gas leaves only ~+$0.0176, still <$5 and below any real deposit call.

## 3. Private mempool / front-running

- **Aurora has no verified Flashbots Protect / MEV Blocker / bloXroute private-mempool endpoint.** Transactions go to Aurora RPC/relayer and are ordered by block production. If executing, submit directly to a trusted Aurora RPC or own node with fresh nonce and immediate timing; no key-bearing URL is stored here.
- **Copycat analysis:** the 4-step EOA sequence (`USDC.transfer` → `TLP.swap` → `EMPYR.approve` → `RD4.redeem`) is visible; any observer can copy it for 4 raw USDC ($0.000004) + gas and drain the deployer first. A single helper contract could make it atomic but deployment/callback gas adds >200k gas (~$0.023+), exceeding the ~$0.06996 gross; not used. If front-run after our swap, `RD4.redeem()` reverts on insufficient deployer balance; worst-case loss = 4 raw USDC ($0.000004) + gas spent (~$0.03-0.042) (plus any bridge cost if funded cross-chain).

## 4. Flashloan feasibility

Full hypotheses in `evidence/flashloan_hypotheses.json`.

1. **Atomic flashloan of required asset (USDC.e 4 raw):** live `eth_getCode` at pin shows **0 bytes code** on Aurora for canonical Aave V3 Pool `0x87870Bca...`, Aave V3 provider `0x2f39d2...`, Aave V2 LendingPool, Balancer V2 Vault `0xBA1222...`, Uniswap V3 Factory, Morpho Blue, Euler (`flashloan_providers_fresh.json`). The **Trisolaris TLP pair itself** is UniswapV2-style and supports flash swap: reserves 78,806 raw USDC / 1,211,775,817,488 EMPYR, enough for 4 raw; fee 0.3% (~0.012 raw, integer rounding requires ~1 raw extra repayment). But the required capital is **4 raw USDC.e = $0.000004** — flashloan **unnecessary**; any receiver contract deployment/callback gas exceeds the whole $0.06996 gross.
2. **Acquisition-only flashloan:** same — borrowing 4 raw to buy EMPYR adds 30 bps + receiver gas; own capital is dust ($0.000004), so unnecessary.
3. **LP/receipt/PT token flashloan:** no receipt/PT/ERC-4626 wrapper for EMPYR or the TLP pair; TLP LP token not needed. **Not applicable.**
4. **Flashloan + collateralized loop:** no lending market for EMPYR/sEMPYR/TLP on Aurora (providers 0 bytes code); exploit is one-shot capped by deployer balance; after max drain deployer balance = 0. **Not applicable.**
5. **Cross-chain / non-atomic variant:** attack is atomic on Aurora already; no flashloan needed. Non-atomic funding from ETH costs ≥$0.10 L1 deposit gas; uneconomic.

**Final determination:** **unnecessary (capital is dust, $0.000004)**; `flashloan_feasible=false`, `flashloan_provider` = none used / not deployed (Aave V3, Balancer V2, Uniswap V3, Morpho, Euler all 0 bytes code on Aurora; TLP V2 flash swap available but unnecessary), `flashloan_fee_usd=0`.

## 5. Minimum capital and loopability

- **On-Aurora minimum:** 4 raw USDC.e = **$0.000004** + gas **373,834 × 70,000,000 wei = 0.00002616838 ETH × $1,613.21 = $0.042215** → **$0.04222** all-in on Aurora (well under $500). From an ETH treasury, add at least one Ethereum L1 deposit call (~$0.10 minimum at 0.628 gwei) → **≥$0.14**; still under $500 but already > gross.
- **Loopability:** **one-shot, not loopable** (`loopable=false`, `loops=0`). Max path drains deployer USDC balance 69,978 → 0; there is no remaining payout. Even the dossier's 69,977 path leaves 1 raw USDC, and obtaining 715 raw EMPYR to claim 1 raw costs ≥1 raw USDC → zero gross, negative gas. No epoch/reward/rebase/referral/vesting stream; cumulative profit is fixed at one capture ≤$0.06996.
- **Break-even:** at 373,834 gas, on-Aurora net turns negative if gas price > **0.1160 gwei** or ETH > **$2,673.44** (fresh live values `economics_calc.json`). Live gas 0.07 gwei / ETH $1,613.21 gives the thin +$0.02774.

## 6. Maximum profit and siblings

- **Optimized size / max:** capped by deployer balance **69,978 raw USDC.e**. Exact-out `49,979,921` raw EMPYR (input **4 raw USDC**) → payout `floor(49,979,921 × 1,400,142,262,470,753,400 / 1e21) = 69,978 raw`. Net gross profit **69,974 raw = $0.069960**; net on Aurora after fresh gas **$0.027744**; net to ETH treasury **≤ $0**. Any larger EMPYR amount reverts because payout >69,978 (fork test_overcap_reverts).
- **Sibling table** (full detail `evidence/sibling_overlap_check.md`):

| Target | Chain | Address | Live balance/TVL | Est. extractable | Status / evidence |
|---|---|---|---|---|---|
| RD4 redeem (primary) | Aurora | `0x134DADF0...b932` | deployer 69,978 raw USDC + allowance 999.1B raw; TLP 0.078806 USDC/1211.78 EMPYR | gross max $0.06996; net Aurora $0.02774 | LIVE, fork-proven 3/3 tests at pin 231435955 |
| RD3 redeem | Aurora | `0xE3dEcE49...536C` | slot4 enabled, USDC 0 | $0 | dead: zero-address burn reverts; fork control PASS |
| RD1 / RD2 redeem | Aurora | `0xf1f5F229...1Ecc` / `0xcA1789B3...7488` | slot4=0, USDC 0 | $0 | disabled; fork control reverts |
| EMPYR token custody | Aurora | `0xE9F226a2...8fE1` | 915,000,000 raw USDC ($915) | $0 | permanently locked, no sweep/arbitrary call; unchanged in fresh fork |
| Treasury / Staking / Multisig | Aurora | `0x4606...` / `0xD080...` / `0x25C5...` | 10M XYZ / 320,986 EMPYR+52.37M sEMPYR / 117,751 EMPYR+188,003 sEMPYR | $0 unprivileged | admin/manager/multisig gated; dossier fuzz/invariant |
| TLP pair | Aurora | `0x6e46c69F...6567` | 78,806 raw USDC / 1,211,775,817,488 EMPYR | $0 standalone | external AMM used as cheap EMPYR source |
| DefiLlama / cross-chain siblings | Aurora only | `empyrean-dao` id 1227 chains=["Aurora"], deadFrom 2022-05-09 | — | — | 28 direct CREATEs by one EOA, 21 code hashes, no factory/other chain |

- **Duplicate/overlap check:** across all 435 `pocs/INDEX.csv` rows and existing EX-01..EX-416 reports, only EX-421 mentions Empyrean/these addresses; no earlier report mentions Empyrean, `0x134DADF0...`, deployer `0xD6b8...`, or EMPYR. Same-family pattern (fixed-rate redeem vs dust DEX) appears in EX-423 Jade/BSC and EX-431 WagmiDAO/Harmony but distinct contracts/chains; no double-count.
- **Caps:** hard cap = deployer USDC balance $0.06998 and dust TLP depth; locked $915 is unreachable; bridge fixed L1 costs cap realizable ETH treasury value at $0.

## 7. Timing, locks and maturity

- **Gate:** none. Public `redeem()` is callable now; no oracle/epoch/keeper/victim/allowlist. Best window is immediately while deployer balance/allowance/state persist. No lock >24 h and no maturity (`maturity_days=0`); the constraint is simply value < costs.
- **Dated calendar:** T0 = 2026-12-31T00:20:28Z (fresh pin) → execute atomically/same block (4 sequential EOA txs if EOA path) → receive 69,978 raw USDC.e same block; no gate. Repatriation via Rainbow Bridge would need 12-16 h finalize, but is uneconomic and irrelevant to NO-GO.
- **Falsifiers / what closes path:** deployer revokes allowance or moves 69,978 raw USDC; RD4 owner calls `setRedeemMultiplier(0)`; RD4 bytecode/hash changes; TLP reserves change so 4 raw no longer buys 49,979,921 EMPYR; ETH/gas rises above break-even. Preflight script aborts on any change.

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract: hidden guard/upgrade/bytecode change blocks redeem | L | M | Fresh codehash `0xdf081dfc...` verified; no proxy; preflight aborts on codehash/slot4/reserve change | Low; path reverted in fork if changed |
| Market: ETH/gas rise above break-even (0.116 gwei or ETH $2,673) | M | H | Fresh gas/ETH check; net only $0.02774; do not execute (NO-GO) | Thin margin gone; loss gas |
| Execution: 4 separate EOA txs, partial landing/revert, RPC failure | M | M | Preflight state + balance checks; `--slow`; abort on mismatch; no principal beyond 4 raw | Loss gas up to ~$0.042 if redeem reverts |
| MEV/front-running: copycat drains deployer first (no Aurora private relay) | H | H | No verified private relay; atomic helper gas > profit; submit direct trusted RPC/own node; do not execute | Worst-case loss 4 raw + gas (~$0.042); copycat takes payout |
| Bridge/funding: ETH→Aurora L1 gas ≥$0.10, deposit delay; Aurora→ETH 2-tx 12-16h finalize | H | H | Rainbow no protocol fee but L1 gas > gross; fallback CEX/Near Intents; leave on Aurora only ~$0.0277 | All-in ETH treasury negative (~−$0.276 illustrative) |
| Regulatory/legal: CEX KYC/AML/sanctions; token/securities characterization | L | L | Use compliant venue; no token issuance/sale; tiny residual | Minimal |
| Counterparty/admin: deployer revokes allowance/moves USDC; owner disables RD4 | M | H | Preflight requires exact 69,978 balance + allowance ≥69,978 + slot4 multiplier; abort otherwise | Path closes cleanly; no loss beyond gas |
| Token behavior: USDC.e blacklist/fee; EMPYR non-standard transfer | L | L | USDC.e/Native USDC standard 5,179 B; EMPYR 5,239 B standard ERC20 (no fee); fork transfer/approve succeeded; 915 USDC untouched | None material |

- **Worst-case loss:** on-Aurora max loss if path closes/front-run = gas up to ~$0.042 + 4 raw USDC ($0.000004) ≈ **$0.0422**; if funded from ETH treasury and machine aborts after bridge, sunk L1 deposit gas ~$0.10-0.15 => worst-case ~**$0.20** (still < $500). No protocol collateral/lock beyond dust.

## 9. Execution package

Files: `broadcast/README.md`, `broadcast/foundry.toml`, `broadcast/run.sh`, `broadcast/submit.sh`, `broadcast/unsigned_txs.json`, `broadcast/script/Ex421Redeem.s.sol`, `broadcast/test/Ex421Fork.t.sol`, vendored `broadcast/lib/forge-std/` (unlisted).

- `run.sh`: default dry-run/preflight only (no key needed; runs read-only `forge script`); `--fork-sim` runs fork tests at pin 231435955; chain-id 1313161554 enforced; key-bearing RPC URLs refused; live preflight verifies codehash, multiplier, deployer balance 69,978, allowance ≥69,978.
- `--broadcast` requires `CONFIRM_BROADCAST=YES_BROADCAST_EX421` **and** `PRIVATE_KEY` from env; script also checks sender ≥4 raw USDC and ≥0.00001 ETH gas; never prints key. `submit.sh` is the explicit broadcast wrapper.
- Exact commands:
  ```bash
  cd execution-campaign/reports/EX-421-empyrean-dao-redeem-allowance/broadcast
  RPC_URL="https://mainnet.aurora.dev" ./run.sh            # dry-run preflight (no key)
  RPC_URL="https://mainnet.aurora.dev" ./run.sh --fork-sim # forge fork test at pin
  # NO-GO: do not broadcast; guarded path:
  RPC_URL="https://mainnet.aurora.dev" PRIVATE_KEY="$PRIVATE_KEY" CONFIRM_BROADCAST=YES_BROADCAST_EX421 ./run.sh --broadcast
  ```
- **Expected output / abort conditions:** preflight logs deployer USDC 69,978, allowance 999,107,354,379,646, max EMPYR 49,979,921, payout 69,978, net 69,974 raw; fork sim 3/3 PASS. Aborts if chain≠Aurora, RD4 codehash changed, multiplier ≠1,400,142,262,470,753,400, deployer balance ≠69,978, allowance <69,978, TLP reserves changed, exact-out input ≠4, sender <4 raw USDC. Explorer links in `broadcast/README.md`. Private mempool route: none verified on Aurora; use own node/trusted RPC, accept copycat risk; rollback/exit: stop on revert, sell EMPYR back to TLP for dust, worst-case loss gas+4 raw.

## 10. Verdict and reasoning

**NO-GO (`no_go`, HIGH confidence).** Decisive blockers:
1. **Hard value cap <$5:** maximum extractable gross is **69,974 raw USDC.e = $0.06996** (deployer USDC balance 69,978 raw minus 4 raw swap input; fresh fork proof at pin 231435955). This is ~71× below the $5 GO floor even before gas, bridge, or exit.
2. **One-shot not loopable:** max path leaves deployer balance **0**; no repeatable stream, no epoch/vesting accrual; cumulative profit cannot reach $5.
3. **All-in negative from ETH treasury:** live L1 gas 0.628 gwei makes a 100k-gas Rainbow Bridge deposit $0.1014 > entire gross, plus a second L1 withdrawal finalize tx after 12-16 h; on-Aurora net only +$0.02774 after gas and break-even at 0.116 gwei/$2,673 ETH.
4. **Unreachable larger value:** 915 USDC locked in EMPYR token has no sweep/arbitrary-call; treasury/staking/multisig value is admin-gated.

**What would flip the verdict:** deployer USDC balance/allowance increasing by >~5,000,000 raw USDC (for >$5 net) with the same RD4 path and gas/bridge conditions; or a new unprivileged path reaching the locked 915 USDC or a >$5 sibling. Dossier overstatement to know: max EMPYR is 49,979,921 not 49,979,207 (+1 raw USDC) and assignment chain is Aurora not Avalanche. No broadcast/sign/transfer was performed; all work read-only/forked.

## 11. Evidence index

- `evidence/pin_block_raw.json` — raw `eth_getBlockByNumber` at 231435955; `gas_fresh.json` chainId/gas price; `all_rpc_raw.json` full RPC request/response log.
- `evidence/code_hashes_fresh.json`, `rd4_storage_fresh.json`, `state_reads_raw.json`, `swap_math_fresh.json`, `sibling_scan_fresh.json`, `sibling_overlap_check.md`.
- `evidence/fork_test.log` + `FreshPinPoC.t.sol` — fresh fork 3/3 PASS (max exploit, negative controls, over-cap revert).
- `evidence/economics_calc.json` + `economics_calc.py` — all-in arithmetic; `prices_fresh.json`; `l1_gas_fresh.json`; `bridge_routes.md`; `bridge_quote_probe.json`; `flashloan_hypotheses.json`; `flashloan_providers_fresh.json`; `dossier_reconciliation.md`.
- `evidence/UNVERIFIED.md` — (1) Rainbow Bridge exact live deposit/withdrawal contract address, gas units, minimum amount/quote not available via keyless API (LI.FI does not support Aurora; bridge.aurora.dev DNS failed) — no impact because gross <$5 and any L1 contract call > gross; (2) Aurora private relay absence not exhaustively enumerated; (3) full Aurora bytecode-hash sibling search not possible via used endpoints; no impact.
