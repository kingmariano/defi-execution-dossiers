# EX-113 — Beracana — Berachain

**Verdict:** NO-GO · **Category:** no_go
**Confidence:** HIGH · **State checked at:** 2026-12-24T20:14:06Z / Berachain block **30564265**
**Dossier:** `extractables/executable_now/EX-113-beracana-sandwich.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

- **The bug is live and permissionless:** vault `0x9a61…b867` `reinvest()` calls strategy `getReward()`, takes an 8% fee, and swaps iBGT→WBERA in the shallow fee-20000 pool `0x03Ea…d89B` with hard-coded `amountOutMinimum = 1 wei`. Fresh fork of block 30,564,265 reproduces the exact standalone trace (33.036536440455735260 iBGT claimed, 2.642922915236459 fee, 0.171709903969538136 iBGT swapped, 0.13250900933390894 WBERA out, 30.221903621249738304 retained).
- **Optimized extraction is tiny:** no front-run is needed. Calling `reinvest()` then buying iBGT cheap on the shallow pool and selling on the deep fee-3000 pool with y=0.135 WBERA yields **0.036602565155613634 WBERA gross ($0.00247)**, net **0.0343965 WBERA = $0.00232** after gas. Looping y=0.13 yields 34 profitable rounds, cumulative gross **1.236188492886946817 WBERA**, gas 32.56M → 0.065112 BERA, **net 1.171076 WBERA = $0.07905** (at BERA $0.0675).
- **Absolute ceiling < $5:** even capturing 100% of all 33.036536 iBGT in this path at the deep-pool fair price (1.02410885 WBERA/iBGT), ignoring 8% owner fee, gas and pool losses, is **$2.2837 < $5**.
- **No economic repatriation:** max gross $0.0834; Relay BERA→ETH fee index median $0.81/$100 (lowest $0.69/$100) and CEX ETH withdrawal fee 0.00015 ETH = $0.232 both exceed profit; standalone realizable to ETH treasury = **$0**.
- **Flashloans are unnecessary and same-pool atomic flash is impossible:** working capital is 0.13–0.135 WBERA (~$0.0091) dust; Uniswap V3 `flash()` on the deep pool locks the pool (`LOK`) so the required deep swap in callback reverts on fork; canonical Aave/Morpho code absent and Balancer V2 Vault holds 0 WBERA/iBGT. No flashloan fee applies.

## 1. Dossier re-derivation against live state

- **Chain/addresses:** Berachain mainnet chain id 80094; vault `0x9a6125b077f1bAf6F7F4936DEDC5C2765393b867`; V1 strategy `0x78beda3a06443f51718d746aDe95b5fAc094633E`; shallow pool `0x03Ea726B2fcF01C9819A9ECAACc81f3Aa1cBd89B` (fee 20000, tickSpacing 400, token0 WBERA token1 iBGT); deep pool `0x12bf773F18cEC56F14e7cb91d82984eF5A3148EE` (fee 3000, tickSpacing 60, token0 WBERA token1 iBGT); iBGT `0xAC03CABA51E17C86C921E1F6CBFBDC91F8BB2E6B`; WBERA `0x6969696969696969696969696969696969696969`; router `0xEd158C4b336A6FCb5B193A5570e3a571f6cbe690`; asset LP `0x38FdD999fE8783037dB1bbFe465759e312f2d809`; owner/fee recipient `0x041eC512BfCd393A670F3Bc3931417b943194523`.
- **Fresh pin:** block **30564265**, hash `0x5aa5db457df93537274339fcaaeff2703eb35112ac46465193445a8a8919f4a8`, timestamp 1798143246 (2026-12-24T20:14:06Z); `eth_gasPrice` = **2 gwei**, baseFee 1 gwei, block gasLimit **36,000,000**; reads in `evidence/live_reads/bera_live_state.json`.
- **Code hashes (fresh pin, and vault at dossier pin 30506858 identical):** vault 18,989 B `keccak 0x24e447292174c762dc674a65358eae443d5d14039bf980c879710b83fb4936e0`; strategy 9,176 B `0x708ec275…8043b`; shallow 22,041 B `0x98f957e6…a851`; deep 22,041 B `0x0fdbb7c9…229c`; iBGT 4,912 B `0x6f85ddfa…007a`; WBERA 2,596 B `0xf4ccaf96…28fb`. Not paused/upgraded; no proxy change.
- **Live solvency/state:** vault iBGT `0`; strategy iBGT `924320765626090406240` (924.320765626090406240); vault `totalAssets` `3290653527571418954` (3.290653527571418954 LP), `totalSupply` `2808025329508684784` (2.808025329508684784); shallow balances 36.220129315021859373 WBERA / 44.266087918244930759 iBGT; deep balances 29,199.06493316848 WBERA / 108,832.46250389102 iBGT; shallow fee 20000/liquidity 618051132179399204; deep fee 3000/liquidity 737333583877431729381801 (V3 slot0 7-word encoded; deep spot price = 0.9764587048 iBGT per WBERA = 1.0241088487 WBERA/iBGT).
- **`reinvest()` callability:** `eth_call` from `0x…dEaD` succeeds at fresh pin and latest (`0x`); fork execution at pin succeeds with gasUsed **673,554** (anvil tx `0xa16d…2080`, status 1) and exactly reproduces dossier trace values. Router calldata deadline is 1798029649 (< current block.timestamp 1798143246) but observed deployed router accepted the swap and call succeeded in `eth_call` and fork tx; no deadline revert observed (exact router source unverified).
- **Deployed bug path:** `reinvest()` is permissionless (no access control observed; any caller succeeds). Trace: vault→strategy `getReward()`/0x3d18b912 harvests iBGT; vault transfers 8% fee 2.642922915236459 iBGT to owner `0x041e…4523`; V3 `exactInputSingle` params tokenIn iBGT, tokenOut WBERA, fee 20000, recipient vault, `amountIn 30393613525219276…` (30.393613525219276 iBGT), `amountOutMinimum = 1 wei`, `sqrtPriceLimitX96 = 0`. Pool absorbs only 0.171709903969538136 iBGT, pays 0.13250900933390894 WBERA; remaining 30.221903621249738304 iBGT stays in vault.

| Dossier claim | Live observation at fresh pin 30564265 | Difference / assessment |
|---|---|---|
| Vault "30,651 B runtime" | `eth_getCode` = 18,989 bytes at both dossier pin 30506858 and fresh pin | Dossier runtime size wrong; codehash live `24e44729…36e0` |
| Deep pool 30,533.86462995174 WBERA / 107,528.84258931896 iBGT; implied 0.97297 iBGT/WBERA post-cycle | 29,199.06493316848 WBERA / 108,832.46250389102 iBGT; slot0 spot 0.9764587 iBGT/WBERA | Balances changed (-1,334.80 WBERA, +1,303.62 iBGT) from out-of-range liquidity activity over ~32h; spot price moved only ~0.36%; bug/reward unchanged |
| Vault/strategy/shallow state | vault iBGT 0, strategy 924.320765626090406240, totalAssets 3.2906535275714193, shallow 36.220129315021859373/44.266087918244930759 | Identical; strategy reward not yet harvested since dossier |
| Reinvest standalone: 33.036536 iBGT, 8% fee 2.642923, 30.393614 sold attempt, 0.171710 swapped, 0.132509 WBERA, 30.221904 retained | Fork reproduces 33.036536440455735260 / 2.642922915236459 / 0.171709903969538136 / 0.13250900933390894 / 30.221903621249738304; gas 673,554 | Exact match |
| PoC net +$0.0002486 using 1 WBERA start, X=0.05, back-run with ~0.95 WBERA leftover | Optimized back-run-only y=0.135 gives gross 0.036602565 WBERA, net $0.00232 single cycle; 34-round loop net 1.171076 WBERA = $0.07905 | Dossier PoC was non-optimal (over-sized back-run); our optimized extraction is 9.3× higher per cycle, still tiny |
| "reward ≈ 33 iBGT ≈ $200 at the pin" | 33.036536 iBGT × 1.02410885 WBERA/iBGT × $0.0675 = **$2.2837** | Dossier overstates by ~87×; decisive correction |
| "second reinvest swapped next reward tranche (~2.66 iBGT after fee)" | Fresh fork same-block second `reinvest()` without back-run reverts `SPL`; with back-run `strategy getReward` yields 0 new iBGT (strategy stays 891.284229185634670980), vault retained iBGT falls mostly via 8% fee (2.42 iBGT/call to owner) and only ~0.02–0.12 iBGT swapped | Not reproduced; second-call value is retained-balance fee drain, not new rewards |
| Vault totalAssets 3.2906535275714193; owner 0x041e…4523 | exact match | Match |
| "5x leverage; banks revert DoS" | Not re-audited (outside profit path); owner/strategy reads unchanged; banks not used in attack | Out of scope; no effect on sandwich path |

## 2. Cross-chain funding and repatriation (ETH treasury)

- **ETH → BERA (gas token):** Relay supports Ethereum→Berachain (`depositEnabled: true`, depository `0x4cd00e387622c35bddb9b4c962c136462338bc31`), but native BERA `supportsBridging:false`; bridgeable assets are WETH `0x2f6f07cdcf3588944bf4c42ac74ff24bf56e7590` and USDC `0x549943e04f40284185054145c6e4e9568c1d3241`; swap WETH/USDC→BERA on Berachain DEX (small amount). Live Relay quote endpoint is rate-limited without API key (`/quote/v3` requires key) — live quote UNVERIFIED; LayerHop fee index 2026-11-21: Ethereum→Berachain median $0.30/$100 (30.5 bps; lowest Relay 18 bps/$0.18), estimated ~1s. Fallback: CEX BERA withdrawal on Berachain after USDT/ETH deposit/trade: OKX 0.00011–0.00013 BERA (min 0.0012), Bybit 0.000001 (min 0.00001), Binance 0.001 (min 0.1), HTX 0.00084 (min 0.25), Kraken 0.001 (Dec-24 fee snapshot).
- **BERA → ETH (profit):** Relay BERA→Ethereum fee index median **$0.81/$100** (81.4 bps; lowest Relay $0.69/$100 at 69 bps) plus L1 source gas; or DEX-swap WBERA→WETH/USDC and bridge. CEX fallback: deposit BERA to exchange, sell BERA/USDT, withdraw ETH on Ethereum fee 0.00015 ETH = **$0.232** (Binance snapshot 2026-12-24) plus trade spread; USDT ERC20 withdrawal fee 0.4 USDT.
- **Net repatriated value:** max on-chain gross 1.236188 WBERA = **$0.0834**; all fixed bridge/CEX costs ($0.02–$0.232) exceed it. **Standalone realizable value to ETH treasury = $0.** Keeping BERA on Berachain is the only non-loss option; even zero bridge fee leaves $0.079 net < $5.

## 3. Private mempool / front-running

- **Route:** No verified public private-mempool/builder relay for Berachain (no Flashbots Protect/MEV Blocker/bloXroute/Merkle/Titan Berachain endpoint found). Use `PRIVATE_RPC_URL` set to your own/trusted Berachain RPC/validator; `run.sh --broadcast` requires `PRIVATE_RPC_URL` + `CONFIRM_BROADCAST=YES`. Do not use a public mempool.
- **Copycat analysis:** `reinvest()` is permissionless and observable. A searcher can (a) call `vault.reinvest()` first, harvesting the shallow dislocation; our helper's next round then earns less/zero and reverts `ROUND_LOSS`/profit floor (only gas lost), or (b) replicate the back-run itself. Value per cycle is $0.002–0.003 and total $0.08; helper is beneficiary-only and atomic per tx (20 rounds ≈ 14M/10M gas < 36M block limit). No inventory can be stolen; worst-case MEV loss is gas (~0.0005 BERA/attempt).

## 4. Flashloan feasibility

| Hypothesis | Provider / interface / asset / amount / fee | Proof / result |
|---|---|---|
| Atomic flashloan of required asset (WBERA inventory) | Uniswap V3 deep pool `0x12bf…48EE` has `flash()` and holds 29,199 WBERA; fee tier 3000 = 0.3%; 0.135 WBERA fee ≈ 0.000405 WBERA. Also canonical Aave V3 Pool `0x87870B…` code=**0**; Morpho Blue code=0; Balancer V2 Vault `0xBA1222…` code=1546 but WBERA=0, iBGT=0 (`lender_probes.json`) | **Atomic same-pool flash fails on fork:** callback deep swap reverts `LOK` because deep pool is locked during `flash()` (`evidence/beracana_flash_test.log`). Shallow pool flash would similarly lock shallow swaps. No third-party WBERA lender verified. Even if available, fee < profit 0.0366 WBERA, but capital dust |
| Acquisition-only flashloan | Borrow WBERA/iBGT to acquire position, repay from exit | Not needed: only 0.13–0.135 WBERA (~$0.0091) working capital; held as BERA/WBERA, not token acquisition. No atomic acquisition needed |
| LP/receipt/PT token flashloan | Vault shares / LP / PT receipts | Not applicable: attack needs no LP/receipt/PT token; no lending/flash market for these receipts found |
| Flashloan + collateralized loop | Borrow against collateral, loop reinvest/back-run | Not applicable/no collateral market; and total extractable capped by 33.0365 iBGT ($2.28) regardless of leverage; no loop amplification |
| Cross-chain / non-atomic substitute | Multi-block funding/execution | Not needed: each round is atomic on Berachain; same state persists across blocks; working capital dust. Cross-chain borrowing adds bridge cost/time and no benefit |
| **Final determination** | — | **Unnecessary (capital is dust)** — 0.13–0.135 WBERA + gas ≈ 0.20 BERA ($0.0135) on-chain; same-pool flash proven impossible (`LOK`), no external lender liquidity; flashloan fee = $0 |

## 5. Minimum capital and loopability

- **All-in minimum capital:** working capital y=0.135 BERA (reused each round; returned with profit at end of each `runRounds` call) + total gas for full 34-round sequence 32.56M × 2 gwei = 0.065112 BERA = **0.200 BERA ≈ $0.0135** on-chain. Add funding/bridge floor ~$0.02–$0.10 (Relay flat execution/destination gas or CEX deposit/trade) → all-in ≈ **$0.05**. Fits **$500** trivially; no capital gate.
- **Loopability:** **true**, 34 profitable rounds measured on fork with y=0.13 (round 35 no profit/zero-vault stop). Profit per round ≈ 0.03660 WBERA gross, slightly declining ~4e-7 WBERA/round; cumulative gross 1.236188 WBERA; gas 0.065112 BERA; cumulative net **1.171076 WBERA = $0.07905**. Binding constraint: each `reinvest()` charges 8% of retained vault iBGT to owner `0x041e…` (owner got 28.58 of 30.26 iBGT retained) and vault balance reaches 0 at round 34; no new iBGT reward accrues in same block. Stop condition: vault iBGT == 0 or round profit ≤0; package stops on zero-profit/`ROUND_LOSS`.
- **Sizing:** single-cycle optimal back-run y=0.135 WBERA (grid 0.01–0.31 step 0.005; profit 0.036602565 WBERA gross, 1,103,028 gas → net $0.00232). `x=0` front-run not needed; front-run variants with x>0 were lower (best x=0.005,y=0.13 = 0.03631 WBERA vs back-run-only 0.03660), so the package uses back-run-only.

## 6. Maximum profit and siblings

- **Single cycle (fresh pin 30564265, gas 2 gwei, BERA $0.0675):** y=0.135 back-run gross **0.036602565155613634 WBERA**; gas 1,103,028 → 0.002206056 BERA; net **0.034396509 WBERA = $0.0023218**.
- **Loop:** y=0.13 repeated, 34 profitable rounds; gross **1.236188492886946817 WBERA**; gas 32,556,099 → 0.065112198 BERA; net **1.1710762949 WBERA = $0.079048**. Greedy per-round y search yielded 1.2199 WBERA gross; y=0.13 loop was best measured.
- **Upper bound:** 33.036536440455735260 iBGT × 1.0241088487 WBERA/iBGT × $0.0675 = **$2.2837** (even 100% capture of all claimed/retained iBGT with zero fee/gas), **< $5**. Future reward accrual not included ("now"); would require waiting.
- **Sibling scan (`evidence/live_reads/sibling_scan.json`, 41 contracts with nonzero `totalFunds` from wave-18 recon; all live `reinvest()` calls):**

| Target | Chain | Address | TVL / totalFunds | Estimated extractable | Status / evidence |
|---|---|---|---:|---:|---|
| vCANA-V1 (target) | Berachain | `0x9a61…b867` | totalFunds 3,126.0; shallow TVL ~$5.4; reward 33.04 iBGT ($2.28) | $0.079 net now (ceiling $2.28) | **Live zero-slippage bug**; `amountOutMinimum=1` fee-20000; 34 loops fork-proven |
| vCANA-V1 gen2 | Berachain | `0x8045e269…41da` | 0.805 iBGT (~$0.056) | ≤$0.056 (not optimized) | `reinvest()` swaps 0.01425 iBGT in fee-20000 shallow **with nonzero minOut 0.013546 WBERA (~7% slip)**; no hardcoded 1 wei bug |
| vCANA-V1 small | Berachain | `0x68de03e6…5417` | 0.893 iBGT | ≈0 | reinvest swaps in deep fee-3000 with exact minOut (not zero) |
| vCANA-V1 small | Berachain | `0x0dd3443c…f5cc` | 0.081 iBGT | ≈0 | deep fee-3000, nonzero minOut |
| vCANA-V5 | Berachain | `0x2bb415f6…c0f`, `0x9ad65438…522b` | 0.0077 / 0.0075 | ≈0 | router swap with nonzero amountOutMinimum (8.04e14/1.59e15) |
| vCANA-V3 big | Berachain | `0x1B0FbC8a…3051` | 10,244 iBGT (~$10k) | $0 via reinvest | `reinvest()` only claims 2,459.36 wiBGT (`0x4f3C…`) to vault then checks BUSD balance 0; **no swap/shallow path** in reinvest trace |
| vCANA-S5 / S1 / V2 gen2 | Berachain | `0x4335…`, `0x740f…`, `0xe57f…` | 331 / 20 / 7.1 units | 0 | reinvest only calls getReward/balanceOf; no token transfer/swap |
| vCANA-S6 etc small | Berachain | `0xdd0a…`, `0x68de…`, `0x0dd3…` | 0.08–0.013 | ≈0–$0.001 | nonzero minOut or no swap |
| Other 30 candidate vaults | Berachain | see `sibling_scan.json` | various | 0 | reinvest reverts `BAL#402` / `Insufficient liquidity` / `Contract not whitelisted` / custom `0xaf8d8a95` |
| Banks canaBERA/canaNECT | Berachain | `0x7686…`, `0x439c…` | 18,036 / 15,800 units | 0 | `deposit/withdraw/work` revert `Bera transfers not allowed` / underflow DoS; separate issue; `reinvest` selector absent/reverts |
| Other EX dossiers / prior reports | all | grep `extractables/`, `pocs/`, `execution-campaign/reports/` | — | — | Only EX-113 / `pocs/INDEX.csv` row 113; no Beracana siblings elsewhere; no other chains (addresses/beracana.json records Berachain only) |

- Cap: vault iBGT reward/retained balance (33.0365 iBGT), shallow pool depth and 2% fee, 8% owner fee leak per reinvest; no larger zero-slippage sibling found. Even total pool TVL cannot be extracted without forced vault sells.

## 7. Timing, locks and maturity

- **Gate:** none beyond calling permissionless `reinvest()`: no role, no epoch/oracle, no lock; anyone can call at any block. `maturity_days=0`, `maturity_date=""`.
- **Best window / next gate:** immediate while strategy holds 924.320765… iBGT (33.036536 claimable) and shallow pool still 36.22 WBERA / 44.27 iBGT; if another actor calls `reinvest()` first, first-round reward is consumed (our script aborts `STRATEGY_REWARDS_LOW`/profit floor).
- **Dated calendar:** T0 preflight/chain/code/reserves → deploy helper (~785k gas) → call1 `runRounds(0.13e18,20,0)` (~13.6M gas, ~5-10s) → call2 same (~10.0M gas, drains to vault iBGT=0 at round34) → funds (principal+1.236 WBERA) already returned to beneficiary; no lock >24h; stop. Future reward accrual over hours/days is not required/not counted; profit too small to justify waiting.

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract: unverified vault/strategy behavior changes or hidden guard | L | M | Preflight checks 4 code hashes, fees, token orientation, baseline reserves/strategy iBGT; helper reverts on `ROUND_LOSS`/profit floor | Non-upgradeable bytecode observed; source unverified residual |
| Smart contract: vault owner fee (8%) drains iBGT / another caller consumes reward | M | H | First call claims reward immediately in same tx; script aborts if strategy iBGT <890e18; owner fee only reduces future retained balance, not first tx | Copycat can harvest reward first; loss gas only |
| Market: deep/shallow price drift or pool drained | M | M | Fresh fork optimization; min profit floor 1 WBERA; helper reverts on loss; tiny amount limits impact | Slippage/price shift can abort; gas lost (~0.0005 BERA) |
| Execution: RPC failure, gas spike, nonce/ordering | L | L | Trusted RPC; gas price 2 gwei; each call atomic and under 36M gas; 20 rounds/call; 2 txs | Gas loss <0.005 BERA per failed call |
| MEV/front-running/copycat | M | L | `PRIVATE_RPC_URL` own/trusted node; atomic single-tx back-run; beneficiary-only helper; tiny value | Public mempool searcher can call reinvest first (gas loss) |
| Bridge: Relay/CEX failure, fixed fees, delay | H | M | Live chain metadata + fee index saved; fallback CEX; keep BERA on-chain if bridge uneconomic | Fixed fee $0.02–$0.23 > profit $0.08 → realized $0; funding ~$0.10 max loss |
| Regulatory/legal: token/MEV, KYC for CEX, sanctions | L | L | Permissionless on-chain call, no KYC/allowlist on contracts; CEX fallback own account; consult local law | Low; no securities action |
| Counterparty/admin: owner can pause/upgrade/withdraw; router behavior | L | M | Code hashes stable across pins; no pause/blacklist path observed; deadline anomaly noted but live call succeeds | Owner could theoretically change strategy; abort if codehash changes |
| Token behavior: iBGT/WBERA fee-on-transfer/rebase | L | L | Standard ERC20 observed (balances move 1:1 in traces); fixed addresses/token0/token1 checks | Low |

- **Worst-case loss:** full two-call gas 21.6M–32.6M × 2 gwei = 0.043–0.065 BERA (**$0.003–$0.0044**) plus funding/bridge fixed cost ~$0.02–$0.10; inventory 0.13 BERA returned (atomic revert on loss); worst-case ~**$0.11** including funding fees — no principal loss beyond gas/fees. Not a capital-destroying exploit.

## 9. Execution package

- **Files:** `broadcast/README.md` (addresses, exact commands, expected output, abort conditions, private route, cross-chain, rollback), `broadcast/run.sh`, `broadcast/submit.sh`, `broadcast/foundry.toml`, `broadcast/src/BeracanaBackrunExploit.sol`, `broadcast/script/Execute.s.sol`, `broadcast/unsigned_txs.json`.
- **Exact commands:** `cd execution-campaign/reports/EX-113-beracana-sandwich/broadcast && ./run.sh --dry-run`; live: `CONFIRM_BROADCAST=YES PRIVATE_RPC_URL="$OWN_BERACHAIN_RPC" ./run.sh --broadcast`. Env names only: `RPC_URL`, `PRIVATE_KEY`, `PRIVATE_RPC_URL`, `CONFIRM_BROADCAST`, optional `MIN_BALANCE_WEI`.
- **Preflight/expected output:** `Preflight OK: chain=80094 vault_hash=0x24e44729… sender=… bera_balance=… required=200000000000000000`; 3 txs (CREATE helper 785k gas, `runRounds(0.13e18,20,0)` ~13.59M, second ~10.03M); total 34 profitable rounds; script enforces p1+p2 ≥1.0 WBERA. Evidence: `evidence/broadcast_dryrun_summary.log` (exit 0 preflight/tx summaries/first trace), `evidence/broadcast_gate_abort.log` (exit 2 without confirmation), fork proofs/logs listed §11.
- **Private-mempool submission:** `CONFIRM_BROADCAST=YES PRIVATE_RPC_URL=<own/trusted Berachain RPC> ./run.sh --broadcast`.
- **Rollback/exit:** each `runRounds` call is atomic; on `ROUND_LOSS`/profit floor the whole call reverts, leaving principal untouched; successful call unwraps all WBERA and sends principal+profit (native BERA) to beneficiary; helper holds zero between calls.

## 10. Verdict and reasoning

**NO-GO (`no_go`) — decisive economics.** Bug confirmed live/permissionless and fork-reproduced exactly (HIGH confidence), but:
1. Max single-cycle net **$0.00232** (0.03440 WBERA); max 34-round cumulative net **$0.07905** (1.171076 WBERA after 0.065112 BERA gas; gross 1.236188 WBERA = $0.0834).
2. **Absolute ceiling from current state $2.2837** (100% capture of all 33.036536 iBGT at fair 1.02410885 WBERA/iBGT and $0.0675/BERA, ignoring 8% owner fee/gas) **< $5**.
3. Repatriation fixed costs exceed profit: Relay BERA→ETH fee index $0.69–$0.81 per $100/route + gas; CEX ETH withdrawal $0.232; standalone net to ETH treasury **$0**.
4. Flashloans unnecessary (0.13–0.135 WBERA dust); same-pool V3 flash locks pool (`LOK`) proven on fork; no Aave/Morpho/Balancer WBERA liquidity. Sibling scan (41 candidates, 11 reinvest-callable) found only target has hardcoded `amountOutMinimum=1` on fee-20000 pool; large 0x1b0f vault reinvest does not swap (claims wiBGT), others use nonzero minOut or revert.

**What would change the verdict:** a materially larger pending iBGT reward/retained balance (>~72 iBGT fully captured, 2.2× current total) or BERA price > ~$4.27 (63× current $0.0675) at current extraction, or discovery of another zero-slippage sibling with >$5 pool; none exists at fresh pin. Not a false negative: dossier's own PoC profit is $0.00025; we improved it ~9× per cycle and still <$5, plus corrected the dossier's 87× reward valuation error.

**Residual caveats for parent:** Relay live quote unavailable (rate-limited; metadata + dated fee index used); source unverified; future reward accrual not projected; sibling non-reinvest functions not exhaustively audited.

## 11. Evidence index

- `evidence/live_reads/bera_live_state.json` — fresh pin/head headers, code hashes, vault/strategy/pool balances, slot0/liquidity/fee/tokens, eth_calls, dossier-pin code read.
- `evidence/live_reads/sibling_scan.json` — 41 nonzero-totalFunds candidate contracts, code size, reinvest selector/call result.
- `evidence/live_reads/lender_probes.json` — Aave/Balancer/Morpho/UniV3 code + WBERA/iBGT balances (all zero).
- `evidence/live_reads/bridge_routes_prices.json` — prices, Relay chain metadata, LayerHop fee index, CEX fee snapshot, XDC WanBridge quotes (shared with EX-112).
- `evidence/calculations.json`, `evidence/calculations.md` — state reconciliation, single-cycle/loop math, upper bound, gas/capital/repatriation.
- `evidence/BeracanaFresh.t.sol`, `beracana_fork_reinvest_sequence.log`, `beracana_fork_grid_and_loops.log` — fresh-pin reinvest trace and x/y grid/sequence.
- `evidence/BeracanaBackrun.t.sol`, `beracana_fork_backrun_grid_loop.log`, `beracana_fork_greedy_loop.log`, `beracana_fork_fine_grid_loop.log` — back-run-only optimization (y=0.135 single, y=0.13 34-round loop).
- `evidence/BeracanaFlash.t.sol`, `beracana_flash_test.log` — atomic deep-pool flash `LOK` failure.
- `evidence/SiblingTrace.t.sol`, `sibling_trace_1b0f_v3.log`, `sibling_trace_8045_v1g2.log`, `sibling_trace_68de_v1.log` — key sibling reinvest traces.
- `evidence/broadcast_dryrun_summary.log`, `evidence/broadcast_gate_abort.log` — broadcast dry-run/gate evidence.
- `evidence/unverified.md` — exact UNVERIFIED items/blockers.
