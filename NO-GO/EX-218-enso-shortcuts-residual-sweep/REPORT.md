# EX-218 — Enso — Sei / Monad / Gnosis / Optimism (shared EnsoShortcuts residual sweep)

**Verdict:** NO-GO · **Category:** no_go
**Confidence:** HIGH · **State checked at:** 2026-12-24T20:12:00Z (fresh pins below)
**Dossier:** `extractables/executable_now/EX-218-enso-shortcuts-residual-sweep.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

The permissionless `EnsoRouter.routeSingle` → shared `EnsoShortcuts.executeShortcut` Weiroll arbitrary-command sweep is **still live and fork-proven** on deployed bytecode at fresh pins (Sei, Monad, Gnosis, Optimism). It can move the shared executor's stranded ERC20 dust to any recipient in one atomic call with **zero token principal** (gas only ≈ **$0.00064**). However, the optimized live gross across all productive chains is only **$0.529334**, and after target-chain gas + 0.30% DEX exit fees the in-chain net is **$0.527110** — far below the **$5** GO threshold. Repatriation to the ETH treasury further reduces this (the one live exact relay quote, Optimism wstETH, gives $0.0438 → $0.0133 ETH, a 69.6% cost). **Expected net now: $0.5271 in-chain upper bound; max: $0.5271; min capital: $0.00064 gas-only.** NO-GO: dust value < $5, mutable one-shot residual, no loop.

## 1. Dossier re-derivation against live state

- **Deployed code (unchanged):** V2 router `0x300b3D30aaBf46b05983284f0297D966E92bbeB2` on Sei = 3,211 bytes, keccak `0xdd0c1a746ca8695b…`; Monad router `0xCfBAa9Cfce952Ca4F4069874fF1Df8c05e37a3c7` = 3,211 bytes, keccak `0x8088cb2f6eace6ce…`; shared V2 shortcuts `0xE532C864B7eD73B5188B8410AD2Acd4a7ed7BA26` (Sei, 5,260 B) / `0x0d14f7c957bd15f5Bec423F9b1B51E122D90Fc76` (Monad, 5,260 B) / `0x4Fe93ebC4Ce6Ae4f81601cC7Ce7139023919E003` (Gnosis/Optimism/Ethereum/BSC, 5,314 B); V1 router `0x80EbA3855878739F4710233A8a19d89Bdd2ffB8E` (Optimism, 3,682 B); V1 shortcuts `0x7d585B0e27BBb3D981b7757115EC11F47c476994` (Optimism/Ethereum/Gnosis, 9,045 B). Live `shortcuts()` and `executor()` links match: Sei/Monad/Gnosis/OP V2 router → shortcuts, shortcuts.executor() == router; OP V1 router.enso() == V1 shortcuts and V1 shortcuts.executor() == V1 router. Source from verified tree confirms `_transfer` for `TokenType.Native` accepts `msg.value == 0`, `_execute` calls `shortcuts.call(data)`, `executeShortcut` guard is only `msg.sender == executor`, and Weiroll `VM._execute` calls arbitrary target/calldata as the shortcuts contract.
- **Live state (raw reads in `evidence/live_state_fresh.json`):**

| Chain / fresh pin | Shared executor | Token / live raw balance | Dossier raw (old pin) | Difference |
|---|---|---|---|---|
| Sei 1329 / **250636443** | V2 `0xE532…7BA26` | WSEI `0xE30f…8C7` = `9915753549928844757` (9.91575355) | `9915753549928844757` @250534330 | raw identical; pin +102,113 blocks |
| Monad 143 / **133678149** | V2 `0x0d14…Fc76` | WMON `0x3bd3…433A` = `18564609245723592659` (18.56460925) | same @133519677 | raw identical; pin +158,472 |
| Gnosis 100 / **49958819** | V2 `0x4Fe9…E003` | WETH `0x6A02…f6e1` = `9913033460713` (0.000009913) | same @49949487 | raw identical; pin +9,332 |
| Optimism 10 / **161272069** | V2 `0x4Fe9…E003` | weETH `0x5A7f…CBFF` = `2232785579304` (0.0000022328) | `1901565474161` @161248119 | **changed** +331,220,105,143 raw (+0.0000003312 weETH); dossier stale |
| Optimism 10 / **161272069** | V1 `0x7d58…6994` | wstETH `0x1F32…4Ebb` = `22839332049383` (0.000022839) | same | identical |
| Optimism 10 / **161272069** | V1 `0x7d58…6994` | OP `0x4200…0042` = `90926762846400328` (0.09092676) | same | identical |
| BSC 56 / **141281265** (estimate at 141284131) | V2 `0x4Fe9…E003` | BTCB `0x7130…Ead9c` = `30773193561` (0.00000003077) | same @141171593 | raw identical; excluded (gas-negative) |
| Ethereum 1 / **26702502** | V2 shortcuts | DAI `1040414627439` raw (0.00000104 DAI) | DAI dust | identical dust; gas $0.104 makes it negative; excluded |
| Ethereum 1 / **26702502** | V2 router | USDC `19930000` raw (19.93 USDC) | 19.93 stuck | live same; **not sweepable** (router has no rescue function; routeSingle only pulls from msg.sender; source selectors only route functions/immutable shortcuts; allowance read at archive pin was inaccessible/UNVERIFIED, code contains no approve path) |

- **Simulation proof (fresh pins, `evidence/simulations_fresh.json` + `evidence/traces/*.log`):** `eth_call` succeeds on all primary V2/V1 targets; `cast call --trace` shows `executeShortcut` → `token.transfer(0x…bEEF, fullBalance)` → `Transfer(from: shortcuts, to: 0x…bEEF, fullBalance)` on Sei (122,128 gas est.), Monad (78,997), Gnosis (77,223), Optimism weETH (74,050), wstETH (77,045), OP (77,352), BSC (68,986). Negative control: direct `executeShortcut` from non-router reverts `0x39218f3b` (`negative_controls.json`); Foundry fork test at Sei pin 250636443 passes both sweep and negative control (`evidence/fork_test_fresh.log`).
- **Price reconciliation (DefiLlama/CoinGecko 2026-12-24, `evidence/prices_defillama.json`):** WSEI live $0.0301888 (SEI $0.0301984; dossier $0.0307283); WMON $0.0086888 (dossier $0.0085360); Gnosis WETH $1538.03 (dossier ETH $1545.90); weETH $1706.55; wstETH $1915.89 (dossier $1938.11); OP $0.0645688 (dossier $0.0641276); BTCB $48353.05 (dossier BTC $47799.98). Note legacy Sei `USDC.n` `0x3894…` is depegged (~$0.0926) after Sei IBC disable; native Sei USDC `0xe15f…2392` is the liquid exit pool at ~$1. Dossier gross $0.531522 vs live all-listed gross **$0.530823**; optimized productive gross **$0.529334** (excludes BSC $0.001488 and ETH dust).
- **Gas reconciliation:** dossier estimated ~$0.0026; live estimates at fresh pins with live gas prices and OP L1 fees give **$0.000637** total optimized (Sei 122,128×55 gwei = 0.006717 SEI $0.000203; Monad 78,997×102 gwei = 0.008058 MON $0.000070; Gnosis 77,223×10.53M wei ≈ $0.000001; Optimism 228,447 gas×1,009,338 wei + L1 fees 5,096,845,984 wei = $0.000364). Line-by-line in `evidence/calculations.json`.

## 2. Cross-chain funding and repatriation (ETH treasury mandatory)

- **ETH → target chains (live Relay quotes, `evidence/bridge_quotes_relay.json`; input 0.01 ETH ≈ $15.38):**
  - Optimism: `0.01 ETH → 0.009981982660646173 ETH`, impact -$0.027692 (-0.18%), ~2 s, single deposit step to Relay contract `0x4cd00e387622c35bddb9b4c962c136462338bc31`; fallback canonical `OptimismPortal`/L1StandardBridge (minutes/L1 gas).
  - Gnosis: `0.01 ETH → 15.245974088034503422 xDAI`, -$0.145834 (-0.95%), ~4 s; fallback Omnibridge/xDAI bridge or CEX.
  - Monad: `0.01 ETH → 1736.551893220405708781 MON`, -$0.227697 (-1.48%), ~1 s; fallback CEX/other bridge.
  - BSC: `0.01 ETH → 0.033425500216899927 BNB`, -$0.108228 (-0.70%), ~1 s; path gas-negative, excluded.
  - Base: `0.01 ETH → 0.00997984124052434 ETH`, -$0.031021 (-0.20%), ~1 s; fallback canonical Base bridge.
  - **Sei:** Relay does not list 1329; route is Stargate v2 (LayerZero) or native USDC CCTP v2 (`USDC 0xe15fC38F6D8c56aF07bbCBe3BAf5708A2Bf42392`) to Sei then DEX swap USDC→SEI for gas; fallback CEX (Binance SEI/USDT live $0.03013, withdrawal fee/min UNVERIFIED). Exact Sei bridge quote unavailable because LI.FI/Relay/Squid quote APIs rate-limited/unsupported at collection time — **UNVERIFIED fee** (fixed bridge fee alone will exceed the $0.299 WSEI leg).
- **Target chain → ETH:** one live exact repatriation quote: Optimism wstETH `0.000022839332049383 wstETH → 0.000008662977008434 ETH`, impact -$0.030526 (**-69.59%**), ~5 s, 2 steps (approve + deposit to `0x5567954cd026cebfe486062cb75848e0f1c12e58`). Other tiny legs returned Relay 429/400 (below minimum/rate-limited); exact quote **UNVERIFIED**. Fallbacks: unwrap/swap to WETH/USDC on target DEX, then canonical bridge/CEX or keep proceeds on target chain. Sei native USDC→Ethereum via Circle CCTP v2 is ~5 s but Ethereum mint gas ~$0.10 exceeds the $0.30 leg; legacy USDC.n cannot be redeemed/bridged out (IBC disabled). **Even at zero bridge cost total gross is $0.5308 < $5; with any real funding/repatriation cost the ETH-treasury net is lower (≤ $0.5271 in-chain upper bound).**

## 3. Private mempool / front-running

- **Sei/Monad:** no documented Flashbots Protect/MEV Blocker endpoint; Sei ~400 ms blocks/single-block finality, Monad RPC to validators. Use direct private/own-node RPC (not shared public RPC), pre-simulate locally, submit one atomic tx; do not publicize calldata. No pending-tx privacy guarantee; any searcher observing the tx can copy the exact sweep with its own recipient and win the dust. Worst-case loss = gas only ($0.0002 Sei / $0.00007 Monad).
- **Optimism:** OP Stack centralized sequencer, no public pending-tx mempool; no documented Flashbots Protect endpoint; submit via private RPC/own node forwarding straight to sequencer. Single atomic call; copycat can only race after observing or via sequencer ordering.
- **Gnosis:** EVM public mempool; use own node/private RPC or MEV Blocker where available; Flashbots Protect not available for Gnosis. **BSC:** private tx via validator/BlockRazor/own node if ever used (excluded gas-negative).
- The transaction is atomic; there is no multi-tx ordering dependency. Copycat risk is high if submitted to a shared public RPC because the residual balance is public; mitigate with private/own-node submission and fast inclusion.

## 4. Flashloan feasibility

| Hypothesis | Provider / asset / amount / fee / repayment | Verdict / math |
|---|---|---|
| 1. Atomic flashloan of required asset | **Required borrowed asset = 0.** No token principal; only native gas: Sei 0.006717 SEI ($0.000203), Monad 0.008058 MON ($0.000070), Gnosis ~$0.000001, OP 0.000000296 ETH-equivalent ($0.000364). If one insisted on borrowing, available live lenders at pins: Optimism Aave V3 aUSDC `0x38d6…22e5` holds `1730295550772` = 1,730,295.55 USDC (premium 5 bps = 0.05%), Balancer V2 Vault `0xBA12…F2C8` holds 5,168.388156 USDC + 17.688427 WETH; Gnosis Balancer Vault holds 1,630.085014 USDC + 5.438259 WETH; Base (illustrative) Aave aUSDC 24,161,045.95 USDC / Balancer 52,071.99 USDC + 21.317 WETH (`flashloan_providers_live.json`). A $0 borrow has $0 fee and $0 repayment. | **Unnecessary (capital is dust):** gas-only $0.000637 << $500; no token acquisition or repayment leg; profitable sweep does not need any loan. |
| 2. Acquisition-only flashloan | Tokens already sit in the shared executor; no DEX purchase/swap is needed to acquire the asset; exit swap happens after. | **Not applicable / unnecessary**; no acquisition cost. |
| 3. LP/receipt/PT token flashloan | No LP/receipt/PT token is held or required; sweep transfers the executor's own ERC20 balance directly. | **Not applicable.** |
| 4. Flashloan + collateralized loop | No lending/loop exists; after one call the residual balance is 0; each chain/token is independent and one-shot. Aave/Balancer liquidity cannot create more residual. | **Impossible/not applicable**; loops = 0; no leverage benefit. |
| 5. Cross-chain / non-atomic variant | Each sweep is a single atomic same-chain call; no lock, epoch, victim or signature gate. Only funding native gas from Ethereum is non-atomic (bridge/CEX, quoted above). | **Atomic feasible but unnecessary**; no flashloan can span bridge funding, and bridge fees exceed profit. |
| 6. Final determination | **Unnecessary (capital is dust)** — required principal $0, gas $0.00064, flashloan fee $0, 0 repayment; under $500 budget by ~$499.9994. | `flashloan_feasible=false`, `flashloan_provider="unnecessary; gas-only, zero principal"`, `flashloan_fee_usd=0`. |

## 5. Minimum capital and loopability

- **All-in minimum capital:** $0.000637 gas-only if gas tokens already exist on target chains (or ≤ $0.00064 for Sei-only $0.000203). If funding gas from an Ethereum treasury with no target gas token, live relay quote requires ~0.01 ETH (~$15.38) per chain including fees ($0.03–$0.23); 4 chains ≈ $61.5, which fits the $500 budget but is >100× the total profit. **Fits $500? Yes** (gas-only $0.00064; funding route $15–$62). No lock, no flashloan fee, no token acquisition.
- **Loopability:** **not loopable** (`loopable=false`, `loops=0`). Constraint: residual balance is mutable public dust and becomes 0 after the first successful tx; future deposits by Enso users could create new dust but are unsolicited and unowned (one-shot per state). Per-loop profit: Sei $0.298244 (WSEI), Monad $0.160750 (WMON), Gnosis $0.015200 (WETH), Optimism $0.003681/$0.043504/$0.005731 (weETH/wstETH/OP); cumulative $0.527110; decay to $0 immediately after sweep; stop condition: shortcuts balance == 0 or gross < gas.

## 6. Maximum profit and siblings

- **Optimized live profit (arithmetic in `evidence/calculations.json`):**

| Chain | Token | Live raw | USD price | Gross USD | Gas USD | 0.30% exit fee | Net in-chain USD |
|---|---|---:|---:|---:|---:|---:|---:|
| Sei | WSEI | 9915753549928844757 | $0.0301888 | 0.299345 | 0.00020284 | 0.000898 | 0.298244 |
| Monad | WMON | 18564609245723592659 | $0.0086888 | 0.161304 | 0.00007042 | 0.000484 | 0.160750 |
| Gnosis | WETH | 9913033460713 | $1538.03 | 0.015247 | 0.00000081 | 0.000046 | 0.015200 |
| Optimism | weETH | 2232785579304 | $1706.55 | 0.003810 | 0.00011792 | 0.000011 | 0.003681 |
| Optimism | wstETH | 22839332049383 | $1915.89 | 0.043758 | 0.00012204 | 0.000131 | 0.043504 |
| Optimism | OP | 90926762846400328 | $0.0645688 | 0.005871 | 0.00012252 | 0.000018 | 0.005731 |
| **Optimized total** | | | | **0.529334** | **0.0006366** | **0.001588** | **0.527110** |
| BSC (excluded) | BTCB | 30773193561 | $48353.05 | 0.001488 | 0.001576 | 0.000004 | **-0.000093** |
| Ethereum (excluded) | DAI dust | 1040414627439 | $1.00 | 0.00000104 | ~0.104 | 0 | **-0.104** |

- Max profit = $0.527110 net in-chain (one-shot optimum; size cannot be increased because balances fixed and small; giant exit pools mean slippage is negligible: Sei native WSEI/USDC pool `0xcca2352200a63ebAaba2D40BA69b1d321174f285` has $4.16M liquidity, 0.30% fee; WMON/USDC $488,709; OP/wstETH $32,694–$49,513; OP/WETH $140,966–$388,440; BTCB/WETH $13.96M).
- **Sibling table (`evidence/live_state_fresh.json`, dossier 26-chain scan):**

| Target | Chain | Address / contract | Live balance / liquidity | Est. extractable net | Status / evidence |
|---|---|---|---:|---:|---|
| Sei V2 shortcuts | Sei 1329 | `0xE532…7BA26` | 9.915754 WSEI, $0.299 gross | $0.298 | live, fork-tested at 250636443 |
| Monad V2 shortcuts | Monad 143 | `0x0d14…Fc76` | 18.564609 WMON, $0.161 gross | $0.161 | live, trace-proven at 133678149 |
| Gnosis V2 shortcuts | Gnosis 100 | `0x4Fe9…E003` | 0.000009913 WETH, $0.015 gross | $0.015 | live, trace-proven at 49958819 |
| Optimism V2 shortcuts | Optimism 10 | `0x4Fe9…E003` | 0.000002233 weETH, $0.0038 gross | $0.0037 | live, trace-proven; balance grew vs dossier |
| Optimism V1 shortcuts | Optimism 10 | `0x7d58…6994` | 0.000022839 wstETH + 0.090927 OP, $0.0496 gross | $0.0492 | live V1 legacy, trace-proven |
| BSC V2 shortcuts | BSC 56 | `0x4Fe9…E003` | 0.00000003077 BTCB, $0.00149 gross | -$0.00009 | live, trace-proven, gas-negative |
| Other 26-chain residual dust | multiple | shared shortcuts V1/V2 | dossier scan: ETH USDS/CVX/DAI/ETHFI, ETH V1 CRVUSD/rETH, Base/Polygon/Arbitrum dust | <$0.01 net | not individually re-swept; UNVERIFIED amounts, all below gas |
| Stuck router USDC | Ethereum 1 | router `0xF755…22Cf` | 19.93 USDC | $0 | no sweep/rescue path in router; excluded |

- **Caps:** one-shot fixed balances (not scalable), gas/exit fees, bridge/repatriation fixed costs. **Duplicates/overlap:** grep of `pocs/INDEX.csv`, all 223 dossiers, prior EX-01–EX-83 reports finds no duplicate Enso residual-sweep finding; other Enso mentions are venue/context only. No overlap with EX-219 (GlueX unrelated).

## 7. Timing, locks and maturity

- **Gate:** none. `routeSingle` is permissionless; `TokenType.Native` with `msg.value=0` and zero `accountId/requestId` pass; no signature/role/epoch/oracle/keeper. Executable **now** at every fresh pin. `maturity_days=0`, no maturity date/lock.
- **Calendar:** T0 preflight (chain-id, codehash, live shortcuts balance) → same block: call `routeSingle` (Sei ~400 ms blocks/fast finality) → verify shortcuts balance 0 and recipient delta → swap token to USDC/WETH on target DEX → bridge/CEX or retain. No wait > 24 h. **Timing risk:** residual is public/mutable; another caller may sweep first; execute promptly/privately. Any unsolicited future transfer into shortcuts creates a new one-shot opportunity, not a recurring loop.
- **Ways to shorten/bypass locks:** N/A (no lock).

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract: code upgrade/pause/admin or shortcuts/executor semantics change before tx | L | H | Verify router `shortcuts()`, shortcuts `executor()`, live code keccak/size and eth_call trace before sweep; abort on mismatch | V1/V2 deployed code has no visible pause; contract could be redeployed only as new address, existing stays live |
| Smart contract: Weiroll command malformed/revert/return mismatch | L | L | Exact tested 32-byte command + state; fork test + dry-run; revert loses gas only | Gas loss ~$0.0006 |
| Market: residual dust price/exit slippage; legacy USDC.n depeg; no deep exit on some tokens | M | M | Exit via native Sei USDC pool 0xcca235 ($4.16M) / deep OP/BSC pools; value capped at <$0.53; ignore low-liq dust | Realizable value could fall slightly; verdict unchanged NO-GO |
| Execution: gas spike, RPC failure, wrong chain, nonce/key handling | M | L | run.sh chain-id/balance checks; dry-run default; private RPC; abort on failure; key only from env | Gas loss only; no principal |
| MEV/front-running: searcher copies sweep after seeing tx | H | H | Private/own-node RPC; single atomic tx; low-profile timing; no public mempool on OP; own-node on Sei/Monad/Gnosis | Copycat can win dust; worst case gas only; no principal at risk |
| Bridge/repatriation: bridge failure/delay/minimum, L1 mint gas ($0.10+), legacy USDC.n not redeemable | H | M | Live Relay quotes; fallback canonical/CEX; keep on target chain; do not bridge if fee >= leg value | Bridge cost ~69.6% on OP wstETH quote; fixed costs can make repatriation net negative; still <$5 |
| Regulatory/legal: token classification/sanctions/KYC on CEX exit | L | M | Permissionless on-chain self-custody; no KYC contract path; user confirms jurisdiction; small amount | CEX fallback may require KYC/freeze; on-chain DEX avoids |
| Counterparty/token behavior: fee-on-transfer/rebase/blacklist/paused token, shared executor residual modified by third party | M | M | Uses standard tokens tested in traces; check balance/transfer result in fork; sweep full current balance; no approvals spent | Residual could be swept by third party or token paused; loss = opportunity, no principal |
| Admin/authority: router USDC stuck (no rescue); no privileged helper | L | L | Exclude router USDC; verified no rescue selector/path | 19.93 USDC remains unrecoverable by this route |
| Worst-case loss (incl. gas/bridge): gas $0.00064 if no funding; if bridging 0.01 ETH to each of 4 chains (~$61.5) and bridge fails/delays, up to ~$61.5 could be locked/lost vs max gain $0.53 | M | M | Do not bridge for dust; use pre-held gas or skip; test small; keep funds on target | Economically irrational to fund; verdict NO-GO |

## 9. Execution package

Files under `broadcast/`: `README.md`, `run.sh`, `submit.sh`, `foundry.toml`, `script/EX218Sweep.s.sol`, `test/EX218LiveState.t.sol`, `unsigned_tx.json`, `calldata.txt` (all listed in `verdict.json`). `run.sh` checks `RPC_URL`, `RECIPIENT`, `TARGET`, chain id, shortcuts live balance >0; defaults to `--dry-run`; dry-run simulates on a local fork without needing a key. Broadcast requires env `PRIVATE_KEY` (read only inside Foundry script via `vm.envUint`), `CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX218`, `ACKNOWLEDGE_NO_GO=YES_I_ACCEPT_SUB5_DUST_PROFIT`, and chain-id check on `BROADCAST_RPC_URL`. Expected dry-run output recorded in `evidence/broadcast_dryrun.log` (`Script ran successfully. DRY-RUN complete; no transaction broadcast.`); fresh fork test `2 passed` in `evidence/fork_test_fresh.log`. Private-mempool route: direct/private RPC (own node) per §3; `submit.sh` wraps `run.sh --broadcast`. Rollback/exit: no principal; failed call reverts atomically leaving state unchanged; after success shortcuts balance is 0 and tx cannot replay; exit via target DEX/bridge per §2. No keys or key-bearing URLs stored in any file.

## 10. Verdict and reasoning

**NO-GO (`no_go`)**, confidence HIGH. Live bug is genuine and fork-proven: permissionless `routeSingle` → shared `EnsoShortcuts.executeShortcut` transfers the executor's residual ERC20 balances to any recipient at fresh pins; code hashes/sizes match and traces/Foundry fork pass. The decisive blocker is economic: optimized gross is **$0.529334**, net in-chain after live gas and 0.30% exit fees is **$0.527110**, and ETH-treasury repatriation/funding costs further reduce this (live OP wstETH quote loses 69.6% to fees; some dust legs are below bridge minimum and Ethereum L1 gas is ~$0.10). Because gross < **$5**, the GO threshold cannot be met even with zero bridge cost, and the residual is mutable one-shot dust (no loop; max = net = $0.527110). **What would flip the verdict:** a persistent/new residual balance or set of sibling residuals with ≥$5 net extractable after gas/exit/bridge at current prices (e.g., >~$6–$7 gross to absorb funding/repatriation) — monitor shared shortcuts balances but do not fund an execution for the current $0.53. No secret/plan/broadcast was sent; read-only/fork simulation only.

## 11. Evidence index

- `evidence/live_state_fresh.json` — fresh block hashes/timestamps/gas/code hashes/sizes/links/balances for Ethereum, Sei, Monad, Gnosis, Optimism, BSC.
- `evidence/simulations_fresh.json`, `evidence/traces/*.log` — eth_call, gas estimates, full `cast call --trace` transfer logs at pins; BSC supplemental gas in `evidence/bsc_supplement.json`.
- `evidence/negative_controls.json`, `evidence/fork_test_fresh.log` — direct non-router `executeShortcut` revert (0x39218f3b) and fresh-pin Foundry fork test (2 passed).
- `evidence/calculations.json` — exact per-chain gross/gas/DEX-fee/net arithmetic and bridge quotes.
- `evidence/prices_defillama.json`, `evidence/geckoterminal_wsei_price.json`, `evidence/exit_pairs_enso.json` — live prices and DEX exit pools/liquidity.
- `evidence/bridge_quotes_relay.json` — raw live Relay funding/repatriation quotes (ETH→OP/Gnosis/BSC/Monad/Base; OP wstETH→ETH).
- `evidence/flashloan_providers_live.json` — live Aave/Balancer provider code/liquidity/premium reads.
- `evidence/router_stuck_check.json` — current-head router/shortcuts selectors, USDC balance 19.930000 and router→shortcuts allowance 0 (archive pin read blocked 403; source shows no approve/rescue path).
- `evidence/broadcast_dryrun.log` — run.sh dry-run output.
- **UNVERIFIED:** exact Sei bridge fee quote (all quote APIs rate-limited/unsupported for 1329; route Stargate/CCTP v2 documented, fallback CEX); exact Relay repatriation quotes for OP OP/weETH, Gnosis WETH, Monad WMON, BSC BTCB (400 below minimum/429 rate limit); 26-chain residual dust on non-primary chains not individually re-swept (dossier scan, all below gas and irrelevant to $5); router USDC allowance archive read blocked 403 (source shows no sweep path); some token price micro-differences vs dossier documented above.
