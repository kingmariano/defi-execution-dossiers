# EX-104 — TCV Platform — Arbitrum One

**Verdict:** NO-GO · **Category:** no_go
**Confidence:** HIGH · **State checked at:** 2026-12-24 (Arbitrum block 536384515, hash `0x1e3b944e5929fef165f4e7d7370440f126d12b73e511c654df880c551666d771`, ts 1798143056)
**Dossier:** `extractables/executable_now/EX-104-tcv-platform-legacy-vault-total-liquidity0-drain.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

Three legacy TCV vaults (`0xC0CD…`, `0x4491…`, `0xDE28…`) still use legacy router `0xb02f…12aD` and have `totalLiquidity0() == 0` at live block 536384515. Anyone can seed a tiny `addLiquidity` (sets `totalLiquidity0 = current[attacker]`) then `removeLiquidity(current)` to burn 100% of the Uniswap V3 position and take all vault assets. Fresh fork test at the pinned block drained all three vaults. **Live gross extractable is $1.93, net now $1.72** after Arbitrum gas/L1 (~$0.18) and Across bridge/funding (~$0.04). Minimum working capital is **$1.76** (seed floats are returned in the same vault cycle), well under $500. Verdict is **NO-GO solely because net profit is < $5** (and <$2 even before fixed costs); no flashloan is needed. Not a false positive.

## 1. Dossier re-derivation against live state

- Chain: Arbitrum One (chain id 42161). Dossier pin 535999103; fresh pin 536384515 (~385k blocks later).
- Beacon `0x235f6b14AEea4cE81D382b8cFb48db9bC1F9A8c3` (code size 938, hash `0x8610ac67…`); `implementation()` returns `0xCDD7dc1f4971E293ffdCDCD32125Bb95436806be` (code size 24,076, hash `0xbdc7c635…`). Dossier's beacon address had **41 hex chars** (typo `0x235f6b14AEea4cE81D382b8cFb48dbb9bC1F9A8c3`); canonical live beacon above used.
- Factory `0xCa2396933E02Fb7636126a914aE5f5512ab31077` (code hash `0x0fb38047…`) `0x264a6208()` returns **10** vaults. All 10 enumerated via `0x66a82a51(0,10)`: only indices 0 (`0xC0CD6C42…`), 2 (`0x4491DBE7…`) and 4 (`0xDE28B776…`) use legacy router `0xb02f47f326586a78c0a4b77762a068adF1aE12aD` and have `totalLiquidity0=0`; the other 7 use v2 router `0x79A5ff6f838aBf6C1a54170242A53a733EfCB47a` and have nonzero `totalLiquidity0`.
- Legacy router code hash `0x…` (36,999 bytes) exposes `addLiquidity` selector `0xf9a1b348` and `removeLiquidity` selector `0xee0ced34` (matching decomp). Vault implementation `0xCDD7…` `totalLiquidity0()`/`getVaultAmounts()`/`totalLiquidityNFT()` read live.
- Fresh live state (raw in `evidence/live_state.json`):
  - Vault 0 `0xC0CD…`: `totalLiquidity0=0`, `totalLiquidityNFT=7051010693008`, `getVaultAmounts()=(686348644091389021, 141327)` = ARB/USDC.
  - Vault 2 `0x4491…`: `totalLiquidity0=0`, `totalLiquidityNFT=561675421076238661`, `getVaultAmounts()=(48194589437054, 2210777883610011196)` = WETH/ARB; `current(manager 0x805d…)=462915771244357914`.
  - Vault 4 `0xDE28…`: `totalLiquidity0=0`, `totalLiquidityNFT=33499542361`, `getVaultAmounts()=(130, 874380934911810)` = WBTC/WETH; `current(manager)=2419539353`.
- Bug still present and reachable: fork test `broadcast/test/Ex104Fork.t.sol` at pin 536384515 (log `evidence/fork_test.log`) calls router `addLiquidity`/`removeLiquidity` as fresh `0xBEEF`, drains all three vaults to `(0,0)` with `totalLiquidityNFT -> 0`; negative control confirms direct `vault.mint()` reverts `NR` (router-only) and v2 vault has nonzero `totalLiquidity0` and different router.
- Exact fork net profit (pre-existing assets minus 1–2 wei rounding): vault0 686348644091389019 ARB + 141326 USDC units; vault2 48194589437053 WETH wei + 2210777883610011195 ARB wei; vault4 130 WBTC sats + 874380934911810 WETH wei. Live prices (DefiLlama at pin, `evidence/valuation_live.json`): WETH $1538.03, ARB $0.105185, WBTC $48351.23, USDC $0.99981 → **gross $1.9278**.
- Exit quotes (Uniswap V3 QuoterV2, block 536396947, `evidence/exit_liquidity.json`): 0.0009225755 WETH→1,425,141 USDC units = $1.425141; 2.8971265 ARB→306,557 USDC units = $0.306557; 130 sats WBTC→0.000040434910513557 WETH = $0.06219; 141326 USDC→0.000091396687325637 WETH = $0.14057; **exit all-in $1.934459**. Pools hold 10,350 WETH + 3.22M USDC (WETH/USDC 500), 480.3M ARB + 4.38M USDC (ARB/USDC 500), 146.4 WBTC + 3,959 WETH (WBTC/WETH 500) — dust trade impact <$0.01.

| Dossier claim | Live observation | Difference |
|---|---|---|
| Pinned block 535999103 | Fresh pin 536384515, same raw vault assets/totalLiquidity0=0 | State unchanged numerically |
| Gross total ≈ $1.90 at WETH $1512, WBTC $47031, ARB $0.1043 | Live gross $1.9278 at WETH $1538, WBTC $48351, ARB $0.1052 | +$0.028 price move |
| Beacon `0x235f…dbb9b…` (41 hex chars) | Canonical `0x235f6b14AEea4cE81D382b8cFb48db9bC1F9A8c3` (40 hex) | Dossier typo |
| Min capital "None" (seed returned) | Seed floats: vault0 $0.0031, vault2 $0.1387, vault4 $1.6026; sequential min capital $1.7589 incl gas/approvals | Dossier ignored temporary seed float |
| Gas "< $0.05" | Fork-measured ~3.03M execution gas for all 3 vaults (6 txs), at 0.026 gwei = $0.126 + L1 data fee ~$0.05 | Dossier underestimated gas ~5x |
| Vault5 "$1.383" | Vault index 4 live $1.4077 (WETH $1538) | Price change |

## 2. Cross-chain funding and repatriation (ETH treasury)

- **ETH → Arbitrum (funding):** Across V2 SpokePool route, WETH Ethereum `0xC02aaA39…` → WETH Arbitrum `0x82aF4944…`; quote `evidence/bridge_quotes.json`: 0.01 WETH input, fee 5,453,016,347,501 wei ($0.0084), output 0.009994547 WETH, fill 2 s, min deposit 0.000323763 WETH, spokePool source `0x5c7BCd6E…`; alternatively Across USDC (10 USDC fee $0.006529, fill 1 s, min 0.500119 USDC) then swap on Arbitrum. Gas token on Arbitrum is ETH itself (no separate gas token acquisition); seed tokens acquired by swapping WETH/USDC→ARB/WBTC/USDC on Arbitrum.
- **Arbitrum → ETH (repatriation):** Across WETH profit route 0.0009225755 WETH input, fee 12,756,314,508,673 wei = **$0.0196**, output 0.000909819 WETH, fill 6 s, min deposit 0.000323763 WETH; USDC route $1.927841 input fee 17,665 units = **$0.0177**, output 1.910176 USDC, fill 7 s, min 0.500119 USDC. Both above min. Fallback: Arbitrum canonical bridge withdrawal (~7-day delay, higher L1 claim gas), CEX deposit/withdraw, or swap to USDC and use Stargate/Relay.
- **Net repatriated value:** gross exit $1.9345 − gas $0.1263 − L1 data fee estimate $0.05 − bridge fee $0.0196 − funding/swap buffer $0.02 = **$1.7186 net now** (`evidence/calculations.json`).

## 3. Private mempool / front-running

Arbitrum One has a centralized FIFO sequencer and **no public gossiped mempool**; there is no canonical Flashbots Protect relay on Arbitrum. Transactions go to the sequencer RPC (`https://arb1.arbitrum.io/rpc` or a private provider node such as dRPC/QuickNode/Alchemy). Submission command: `RPC_URL=<private-arbitrum-rpc> CONFIRM_BROADCAST=YES_BROADCAST_EX104 ./submit.sh` (or `./run.sh --broadcast`). Copycat analysis: if `addLiquidity` lands first, `totalLiquidity0` becomes nonzero and any copycat can mint and take a pro-rata share of vault assets before the attacker's `removeLiquidity`; at ~$1.93 total the copycat gain is tiny but can destroy most upside. Mitigation: submit both calls atomically via a helper contract, or land `removeLiquidity` immediately in the next tx via direct sequencer RPC with priority fee. Worst-case loss is gas plus temporarily locked seed (seed is recovered only after remove; if front-run/diluted, seed is still in attacker's `current` pro-rata claim). No private relay endpoint is verified for Arbitrum (UNVERIFIED third-party protected endpoints require accounts/keys).

## 4. Flashloan feasibility

1. **Atomic flashloan of required asset:** not needed; required **seed float is dust** and returned in the same vault cycle. Exact seed: vault0 0.01 ARB + 2059 USDC = $0.0031; vault2 21799833350221 WETH wei + 1 ARB = $0.1387 (desired 0.001 WETH); vault4 148 sats WBTC + 995449064361137 WETH wei = $1.6026 (desired 0.001 WETH). Max sequential seed $1.6026. Still tested live lenders at Arbitrum (pin 536396075, `evidence/flashloan_lender_reads.json`): Aave V3 Pool `0x794a61358D6845594F94dc1DB02A252b5b4814aD` exists (code size 2,400), `FLASHLOAN_PREMIUM_TOTAL()=5` (5 bps); Balancer V2 Vault `0xBA12222222228d8Ba445958a75a0704d566BF2C8` flash-loan fee **0 bps** (`getFlashLoanFeePercentage()=0`) with live liquidity 107.2788 WETH, 45,096.08 ARB, 2.9128 WBTC, 7,017.06 USDC, 411.0045 GMX. If Aave-borrowed, fee on $1.60 ≈ $0.0008; Balancer fee $0. Both feasible in principle but add contract complexity for <$0.001 saving.
2. **Acquisition-only flashloan:** not needed; seed tokens are acquired from own wallet (~$1.60) or DEX swap with negligible impact; acquiring via flashloan still leaves gas/approvals and cannot reduce capital below $500 budget.
3. **LP/receipt/PT token flashloan:** not applicable — no LP/receipt token is required; attacker mints vault shares (`current`) directly with router seed, and vault position is an internal Uniswap V3 NFT not transferable to attacker.
4. **Flashloan + collateralized loop:** not applicable — no loop; vault is drained in one seed/mint/burn cycle and `totalLiquidityNFT` becomes 0; no collateral market for vault shares.
5. **Cross-chain / non-atomic variant:** not needed; action is single-chain Arbitrum and effectively atomic per vault if batched; no cross-chain repayment.
6. **Final determination:** **unnecessary** — required capital is dust ($1.76 all-in < $500); gas only exposure; flashloan_fee_usd 0.

## 5. Minimum capital and loopability

All-in minimum capital (sequential, reuse returned seeds): max seed vault4 **$1.6026** + gas for two calls ~$0.05–0.13 + L1 buffer ~$0.05 + approval buffer ~$0.03 = **$1.7589** (from ETH treasury add ~$0.02 funding + $0.02 repatriation = ~$1.80). Fits the $500 budget with ~$498 headroom; no shortfall. Loopability: **not loopable** — each of the 3 vaults can be drained once; after `removeLiquidity` the vault Uniswap position NFT is burned (`totalLiquidityNFT=0`) and no new vaults have nonzero legacy assets. Total loops = 0 repeats (3 distinct one-shot vaults); binding constraint is total pre-existing vault assets, not capital.

## 6. Maximum profit and siblings

Optimized at live liquidity: **max gross $1.9345** (3 vaults, dust exit impact <$0.01 in deep Uniswap V3 pools: WETH/USDC 500 holds 10,350 WETH + 3.22M USDC; ARB/USDC 500 holds 480.3M ARB + 4.38M USDC; WBTC/WETH 500 holds 146.4 WBTC + 3,959 WETH). Max net now after gas/L1/bridge/funding **$1.7186**. Capped by total vault assets and fixed Arbitrum gas/L1/bridge costs; no way to exceed ~$1.94 from these vaults.

| Target | Chain | Address | Live assets/TVL | Est. extractable | Status | Evidence |
|---|---|---|---|---:|---|---|
| TCV legacy vault 0 | Arbitrum | `0xC0CD6C42…` | 0.6863 ARB + 141327 USDC (~$0.213) | $0.213 gross / $0.19 net | live, legacy router, tl0=0 | live_state/fork log |
| TCV legacy vault 2 | Arbitrum | `0x4491DBE7…` | 48194589437054 WETH + 2.2108 ARB (~$0.305) | $0.305 gross | live, legacy router, tl0=0 | live_state/fork log |
| TCV legacy vault 4 | Arbitrum | `0xDE28B776…` | 130 sats WBTC + 0.000874 WETH (~$1.41) | $1.41 gross | live, legacy router, tl0=0 | live_state/fork log |
| TCV v2 vaults (7) | Arbitrum | indices 1,3,5–9 | combined ~$40+ | $0 | NOT vulnerable (v2 router, tl0>0) | live_state |
| TCV strategy-factory vaults (11) | Arbitrum | factory `0x0034b927…` | 2 empty (tl0=0, assets=0, NFT=0), others tl0>0 | $0 | router `0x17A73c65…` (strategy proxy), no legacy path; 2 empty | live reads |
| Same bug other chains | — | — | — | $0 | TCV factory 0xCa239… only Arbitrum deployment observed; no other pocs overlap | pocs/INDEX check |

Duplicate/overlap check: pocs/INDEX.csv only EX-104 matches TCV/these addresses; grep across all EX-01…EX-223 reports and extractables finds no other TCV/totalLiquidity0 finding (EX-01 false substring match in TBTCVault text).

## 7. Timing, locks and maturity

No gate, oracle, epoch, keeper or victim action required; the path is permissionless and live now. No lock: seed is returned in `removeLiquidity` within the same block/next tx; maturity 0 days. Execution calendar: T0 preflight/approve → T0 `addLiquidity` → T0+1 block `removeLiquidity` (or atomic helper same tx) → T0 swap/bridge → minutes to ETH. If `totalLiquidity0` becomes nonzero or `totalLiquidityNFT=0`, abort (already swept). Recommend highest-value vault4 first.

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract (revert on add/remove, impersonator, router changed, hidden guard) | L | H | Preflight router/tl0/NFT/assets; fork-tested at pin; direct `mint` gated NR confirmed | Residual: owner upgrade of beacon/router between preflight and send; abort on any state change |
| Market (WETH/WBTC/ARB price drop, exit slippage) | M | L | Exit dust size in deep pools; slippage <0.01%; compute net in live prices | Price move can reduce $1.93 gross further; still <$5 |
| Execution (gas spike, L1 data fee, nonce/ordering, failed tx) | M | M | Use low gas price guard, `--slow`; budget ~$0.18–0.25; abort if chain id/state changed | Worst-case loss gas + one seed tx (~$0.2–1.8 temporary); seed recoverable via retry unless copycat dilutes |
| MEV/front-running (copycat mints between add/remove, sequencer ordering) | M | M | Atomic helper or immediate next-tx remove via private sequencer RPC; do not use public shared RPC; keep seed dust | Copycat could take pro-rata share of $1.93 vault assets; max loss is profit + gas, not more than seed locked |
| Bridge (Across/Arbitrum bridge failure, min deposit, delay, wrapped asset) | L | M | Profit $1.93 > Across min $0.50; 6–7 s fill; fallback canonical Arbitrum withdrawal 7-day, CEX, or hold USDC | If bridge unavailable, profit remains on Arbitrum; max loss ~$0.02 fee + time |
| Regulatory/legal (sanctions, KYC, securities) | L | L | Permissionless contract, major tokens, small retail-size; no KYC endpoint; verify jurisdiction | Restriction could block bridge/CEX off-ramp; on-chain swap remains |
| Counterparty/admin (upgradeable beacon, manager/owner, router owner) | L | H | Live beacon implementation verified and owner not attacker; upgrade/pause would only stop new calls; funds are already in vault | Admin could upgrade/toggle to block drain before execution; monitor implementation slot at preflight; not controllable |
| Token behavior (USDC blacklist/non-standard, WBTC/ARB transfer behavior) | L | L | Standard Arbitrum WETH/ARB/WBTC/native USDC; amounts dust; preflight balances; transfer via router tested on fork | Blacklist unlikely for fresh EOA; worst case those tokens unsellable ($0.20) |

Worst-case loss: gas/L1/bridge ~$0.20–0.25 plus temporary seed $1.76 locked during a failed first tx; if copycat/seed stuck worst case ~$1.80, still far below $500. No principal can be lost beyond seed because path uses no leverage and no external borrowing.

## 9. Execution package

- `broadcast/script/Ex104Exploit.s.sol` — Foundry script, chain id 42161, reads `PRIVATE_KEY` from env, `EX104_PREFLIGHT_ONLY=0` required to broadcast; preflight requires router=legacy, `totalLiquidity0=0`, NFT>0, assets>0, sender seed balances; loops selected vaults via `EX104_VAULT`.
- `broadcast/test/Ex104Fork.t.sol` — fork proof at block 536384515 with whale/`vm.prank` seeds; positive + negative controls (no signing/broadcast).
- `broadcast/run.sh`, `submit.sh`, `unsigned_tx.json`, `README.md`.
- Commands (from `broadcast/`): `export RPC_URL=<arbitrum-rpc>; ./run.sh --dry-run` (default read-only); `./run.sh --fork-sim` (local fork test); for broadcast export `PRIVATE_KEY` and `CONFIRM_BROADCAST=YES_BROADCAST_EX104` and run `./run.sh --broadcast` or `./submit.sh`. Env names only: `RPC_URL`, `PRIVATE_KEY`, `CONFIRM_BROADCAST`, `EX104_VAULT`, `FORK_URL`.
- Preflight checks: chain id 42161; each vault router/legacy, tl0=0, NFT>0; sender WETH≥0.001001, ARB≥1.01, WBTC≥148 sats, USDC≥2059 units; ETH gas >0. Expected output: `seeded current/totalLiquidity0` equal (2059 / 21799833350221 / 148), `vault assets after drain 0 0`. Abort on any mismatch or zero residual/NFT. Simulation evidence: `evidence/fork_test.log`, `evidence/broadcast_dryrun_preflight.log`.
- Private-mempool submission command: use direct/private Arbitrum RPC: `RPC_URL=<private-arb-rpc> CONFIRM_BROADCAST=YES_BROADCAST_EX104 ./submit.sh` (no canonical Flashbots relay on Arbitrum; see §3).
- Rollback/exit: if addLiquidity succeeds and removeLiquidity fails, retry `removeLiquidity(current,0,0,vault,sender,0,false)`; if copycat mints first, burn your pro-rata `current` to recover as much as possible; if completely blocked, seeds remain in your vault claim and can be retried, otherwise write off dust. If bridge fails, keep WETH/USDC on Arbitrum and use fallback.

## 10. Verdict and reasoning

**NO-GO (`no_go`)** — decisive verified blocker: **maximum all-in extractable is $1.93 gross, $1.72 net now after gas/L1/bridge/funding, far below the $5 minimum**; even ignoring all costs gross is <$2. The bug is real and live (not a false positive); report's economics were checked live. What would flip the verdict: a new legacy vault with >~$6 assets, a >2.6x increase in WETH/WBTC prices or additional legacy vaults deployed with `totalLiquidity0=0` and assets; also new deposits into these legacy vaults. Residual caveats: L1 data fee is an estimate ($0.05) because public RPC receipts omit l1Fee; exact fee does not change the <$5 verdict. Arbitrum private relay availability is UNVERIFIED (no canonical service).

## 11. Evidence index

- `evidence/live_state.json` — pins/hash, code hashes for factory/beacon/impl/router/vaults, all 10 factory vaults, state/balances.
- `evidence/fork_test.log` — forge test at pin 536384515: all 3 drains + negative controls; gas measurements.
- `evidence/valuation_live.json` — DefiLlama live prices and exact profit token amounts.
- `evidence/exit_liquidity.json` — Uniswap V3 QuoterV2 quotes at block 536396947, pool addresses/reserves, gas price.
- `evidence/bridge_quotes.json` — Across suggested-fees quotes (Arbitrum↔Ethereum WETH/USDC, funding).
- `evidence/flashloan_lender_reads.json` — Aave V3 Arbitrum Pool premium 5 bps, Balancer Vault 0 bps and token balances.
- `evidence/calculations.json` — all arithmetic: gross/exit/net, gas/L1, min capital, seed per vault, dossier comparison.
- `evidence/broadcast_dryrun_preflight.log` — guarded read-only dry-run output.
- UNVERIFIED: exact Arbitrum L1 data fee per tx (estimated $0.05 total); strategy-factory vault internals (`0x17A73c…` router proxy) only checked for assets/NFT (all empty or nonzero tl0); no verified private Arbitrum relay endpoint; L1SLOAD/fee changes possible.
