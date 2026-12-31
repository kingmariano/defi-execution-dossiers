# EX-203 — GoldMiner — Sonic

**Verdict:** GO · **Category:** maturity_gated
**Confidence:** HIGH · **State checked at:** 2026-12-24T20:01:33Z / Sonic block 84,578,222 (`0x50a8fae`, hash `0x3e50073cf7aa6b8a31cdb9c4a87754580d5a047f5c2acd8e70489f1114fe87bc`)
**Dossier:** `extractables/conditional/EX-203-goldminer-miner-referral-drain.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

GoldMiner's `sellGold` resets `lastHatch` but never consumes `hatcheryMiners`, so each deposit accrues 100% of its gold every 24 h forever, and `hatchGold(ref)` credits 15% of the accrued gold to a second address. Using two attacker addresses and calling `hatchGold(B)` once per day doubles A's miners every day (free), then selling drains ~92% of the pool; fork-proven at fresh Sonic block 84,578,222 it extracts **8.233213 USDC + 3.519249 S ($8.321187 gross trading profit)** over 14 hatch days + 8 sell days from three pools (two undiscovered USDC pools plus native S). After Sonic gas, Relay funding/repatriation, Shadow swap and CCTP/Ethereum claim gas, **expected net now at maturity is $8.17** (max **$8.23** at 20 hatch days + 10 sells). All-in minimum capital from the ETH treasury is **$0.37**, far under $500. The binding gate is **time**: the recommended path matures **2027-01-08T20:01:33Z (15 days)**; hence **GO / maturity_gated** (RPC live, code hashes unchanged, pools untouched since at least block 83,000,000).

## 1. Dossier re-derivation against live state

- Chain id 146 (Sonic), fresh pin block **84,578,222** (0x50a8fae), timestamp `1798142493` = 2026-12-24T20:01:33Z; dossier pin 84,537,462 (2026-12-24T02:11:44Z). Raw reads: `evidence/raw_reads.json`.
- Code hashes unchanged exactly: native miner `0x112ab27F…DeCd5` 5,673 B `0x676047630689c122a17ecf46df537936d5cc1538b3c49b4428ad63d1fe24d803`; USDC miners `0x463e7241…C17c` and `0xbb140C06…3F95` both 7,159 B `0x1fc53e595a50e5528111b1573845da14cb813210a6af869561647afde818724a`; uninitialized 4th miner `0x2807…6cfe` 7,143 B `0xcd3010bd…bcad6f`; Pickaxe NFT 18,380 B. No EIP-1967 implementation slot (verified in dossier harness); no proxy/admin/pause.
- Bug path in deployed `GoldMiner`/`GoldMinerUSDC` (identical source snapshot at `research/.../wave_27/work/goldminer/source/`): `buyGold` converts purchase to gold, charges 7% `devFee`, then `hatchGold` computes `newMiners = getMyGold(msg.sender)/86400`, adds to `hatcheryMiners`, zeroes `claimedGold`, resets `lastHatch`, and credits `claimedGold[referrals[msg.sender]] += goldUsed*15/100` (self-ref blocked only). `sellGold` pays `calculateGoldSell(getMyGold)` minus 7% fee, resets `claimedGold`/`lastHatch`, adds `hasGold` to `marketGold`, and **never reduces `hatcheryMiners`**. `getGoldSinceLastHatch = min(86400, now-lastHatch) * hatcheryMiners`. Calling public `hatchGold(B)` daily therefore doubles A's miners each day while B sells the 15% referral stream.
- Live pool state at fresh pin matches dossier pin exactly and has been unchanged since block 83,000,000 (~12 days): native `3,825,486,287,321,771,063` wei (3.825486287321771063 S); USDC_A `8,398,868` raw (8.398868 USDC); USDC_B `550,768` raw (0.550768 USDC); uninit miner 0. `owner()=0x0a327C7C9DD7EA7a78914Bacb400149157839391` (recAdd same); slot5 initialized flags `…01`; `marketGold` matches dossier (`72,765,825,114,790,902,572`, `151,081,005,984`, `1,236,106,273,851,908,918`).
- Dossier PoC/harness read in full: `GoldMinerAudit.t.sol`, `Controls.sol`, `matrix_run.log`, `fuzz_run.log`, `economics.json`, `pinned_state.json`, source snapshots. Our fresh fork test `evidence/Optimized.t.sol` (log `evidence/fork_optimized.log`) re-derives the exploit with the corrected compounding strategy and reproduces exact code hashes/pool reads.
- **Difference table**

| Dossier claim (block 84,537,462) | Live / fork observation (block 84,578,222) | Reconciliation |
|---|---|---|
| Combined 14-day simple-sell extraction **$4.06** (10% deposit, no compounding) | 14 hatch days + 8 sell days: **$8.321187** trading profit; net after costs **$8.1718** | Dossier's own text notes `hatchGold` doubles miners daily but never quantified it; daily hatch compounding is the optimal path and extracts ~92% of pool vs ~45%. Dossier understates profit ~2×. |
| S price `$0.0254843`; ETH/ USDC $1 | S `$0.02499810` (CoinGecko 1798142221); USDC $1 | Minor price move (~2%); USDC pools dominate. |
| 14-day wall-clock wait | 14 daily hatch cycles + first A sell on day 15; >$5 already realized by day 14 | Maturity defined at 15.0 days = 2027-01-08T20:01:33Z; main sell day 15, residual sells through day 22. |
| Native leg deposit 0.3825 S (10%) | Optimal native deposit 0.0612078 S (1.60%) for 14-hatch plan; profit 3.519249 S | Larger % deposit is suboptimal when compounding; fork optimizer over 0.1%–30% found 1.60%/1.55% optimum for 14 days. |
| 4th miner uninitialized/0 value; Pickaxe NFT 0 value | Confirmed live: slot5 ends `…00`, 0 USDC/0 S; NFT totalSupply 837, 0 S | No change; not included in extraction. |

## 2. Cross-chain funding and repatriation (ETH treasury)

- **ETH → Sonic (gas + capital):** live Relay quote `0.0005 ETH → 29.710134929214890016 S` (`evidence/relay_eth_to_s_0.0005eth.json`, total impact −$0.0219 / 2.9%, ETA ~1 min, Relay deposit contract `0x4cd00e387622c35bddb9b4c962c136462338bc31` on Ethereum). Relay's relayer executes the destination swap, so no S is needed upfront. **Fallback:** Sonic Gateway Ethereum `TokenDeposit 0xa1E2481a9CD0Cb0447EeB1cbc26F1b3fff3bec20` supports WETH→Sonic WETH `0x50c42dEAcD8Fc9773493ED674b675bE577f2634b` (TokenPairs `0xf2b1510c…93e4` → Sonic `0x134E4c20…ba94`; ~10 min heartbeat + claim proof; needs S for Sonic claim), or a CEX S withdrawal (fee UNVERIFIED).
- **On Sonic conversion:** swap 6.0 S → ~0.1497 USDC on Shadow wS/USDC `0x324963c267C354c7660Ce8CA3F5f167E05649970` (live reserves 36.95M wS / 27,362.83 USDC = $118.6k liquidity; dynamic fee 2,195 ppm = 0.2195%; price ~$0.02500). Slippage on 6 S ($0.15) is negligible.
- **Sonic → Ethereum (profit):** Circle CCTP V2 standard transfer of final ~8.383 USDC: Sonic `TokenMessengerV2 0x28b5a0e9C621a5BadaA536219b3a228C8168cf5d` (domain 13; MessageTransmitter `0x81D40F21…4B64` `localDomain=13`) → Ethereum domain 0 recipient `TokenMessengerV2 0x28b5a0e9…8cf5d`/`MessageTransmitterV2 0x81D40F21…4B64`. Standard finality threshold 2000, maxFee 0, protocol fee 0 per Circle CCTP V2 docs; ~15 min attestation + Ethereum `receiveMessage` claim gas budget 350k gas @0.1047 gwei = $0.0562. (Live `getMinFeeAmount` calls reverted on the deployed messenger; docs list it but deployed proxy does not expose it; standard fee = 0 is per docs and fast-transfer only charges fees — exact standard fee consequences UNVERIFIED if Circle changes schedule.) Fallback: swap USDC→wS/USDT on Shadow (USDT/USDC pool $524k) + Sonic Gateway; or CEX deposit.
- **Residual native S → ETH:** final ~26.55 S via Relay (live quote 22 S → 0.000330019581526512 ETH, total impact −$0.044/-7.99%, ETA ~3.5 min; scaled linearly to 26.55 S gives ~0.0003982 ETH = ~$0.609, cost ~$0.0547); fallback swap S→USDC on Shadow + CCTP/keep S.
- **Net repatriated value:** final USDC ~8.383 + ETH from residual S ~$0.609 − Ethereum claim gas $0.056 − all other costs = **$8.17 net** over the $0.7646 starting ETH value (ledger `evidence/calculations.json`).

## 3. Private mempool / front-running

- Sonic has **no documented Flashbots Protect / MEV Blocker / bloXroute / Merkle / Titan private relay or sequencer private endpoint** for general user transactions; public RPC submission is visible. Mitigation: submit via a dedicated/private Sonic RPC or own node (`PRIVATE_RPC_URL`), keep amounts tiny, execute directly and promptly, do not pre-announce, monitor pool balance before each day, and process all three pools together.
- Copycat analysis: a searcher observing the T0 `buyGold` deposits sees three tiny deposits and can copy the same two-address compounding strategy; because the pool is finite (~$9.05) and shared, a copycat started before/with us reduces every participant's share and can drain the pool over days. The attack is not atomic (15-day accrual), so private mempool cannot fully protect it; value at risk is bounded at the <$0.60 sunk cost per attempt. Existing pools have been inert since at least block 83,000,000, lowering copycat likelihood.

## 4. Flashloan feasibility

All hypotheses tested with live reads and fork proof at block 84,578,222 (details `evidence/calculations.json` and `evidence/fork_optimized.log`):

1. **Atomic flashloan of required assets (USDC/S):** lenders verified live — **Balancer V2 Vault** `0xBA12222222228d8Ba445958a75a0704d566BF2C8` holds **47,327.426525 USDC** (raw 47,327,426,525; native S 0), fee **3 bps** (43 raw on 143,000 USDC; fork-tested `receiveFlashLoan` PASS, repayment 143,043 same tx); **Shadow wS/USDC Uniswap-V3-fork pool** `0x324963c2…9970` holds **27,362.830235 USDC** (raw 27,362,830,235), fee 2,195 ppm, fork-tested `flash(recipient,0,143000)` PASS with fee **314 raw**, repayment 143,314; **Aave V3 Sonic Pool** `0x5362dBb1…5eAA3` has **0 USDC in aUSDC** `0x578Ee1ca…11c6` (only 350,000 raw = 0.35 USDC dust in Pool), fork-test `flashLoanSimple(0.1 USDC)` reverts; canonical **Morpho Blue** has no code on Sonic. **Result: lenders exist, but atomic execution is impossible** — the profit requires 14 daily accrual cycles (`min(86400,dt)*miners`); an immediate buy + referral sell + A sell round trip loses **734,729 raw USDC ($0.734729)** before any flash fee.
2. **Acquisition-only flashloan:** unnecessary and loss-making — required deposits are **142,917 raw USDC ($0.142917) + 0.0612078 S ($0.001530)**; capital is dust under the $500 budget; any flash fee (43–314 raw) only reduces the $8.17 net.
3. **LP/receipt/PT token flashloan:** not applicable — positions are internal mappings (`hatcheryMiners`, `claimedGold`, `lastHatch`), no ERC20 LP/receipt/PT token exists.
4. **Flashloan + collateralized loop:** not applicable — no lending market accepts GoldMiner positions as collateral; no loop.
5. **Cross-chain / non-atomic variant:** only viable funding is own capital via Relay ETH→S + Shadow S→USDC ($0.37 minimum all-in); the gate is multi-day time, not capital.
6. **Final determination:** **unnecessary (capital is dust/under budget) and atomic impossible (15-day accrual)**. `verdict.json`: `flashloan_feasible=false`, `flashloan_fee_usd=0`, provider notes record tested lenders.

## 5. Minimum capital and loopability

- **All-in minimum capital:** **$0.367** from ETH treasury = Relay 0.0002 ETH input $0.3058 (`11.3819 S` quote) + Ethereum source tx gas 32,714 gas @0.1047 gwei $0.0052 + Ethereum CCTP claim gas reserve $0.0562 (0.0000368 ETH). On Sonic: swap ~6.05 S → ~0.151 USDC, deposit 0.142917 USDC + 0.061208 S, gas budget 0.682 S; residual S returned via Relay. **Fits $500 with ~1,360× headroom.**
- **Recommended package:** 14 hatch-day cycles + 8 sell days; 116 state-changing calls; measured internal gas 10,302,621 + 2,436,000 intrinsic + 400,000 DEX/CCTP/calldata budget = 13,638,621 gas ×50 gwei = 0.681931 S = $0.017047.
- **Loopability:** not repeatable after pools drain (`loopable=false`, `loops=0`): three pools are processed in parallel once; the 14 daily hatch cycles are compounding steps (profit streams: B referral sells ~$6.64 gross by day 14, A day-15 sell ~$1.33, residual days 16–22 ~$0.35). Stop condition: stop daily sells when pool balances < ~100 raw or when daily payout < gas (~0.0136 S/day ≈ $0.00034); after day 22 incremental payout is below gas. If a competing miner drains a pool, stop that pool and collect residue.

## 6. Maximum profit and siblings

- **Optimized max:** 20 hatch days + 10 post-sell days gives **$8.3862 pre-gas trading profit**, minus costs ($0.150 + $0.006 extra gas) = **$8.2305 net**. Asymptotic cap after 7% fees is ~93% of pool value = 0.93 × $9.04527 = **$8.4121** pre-gas. Liquidity/exit cap is the pool TVL itself ($9.045 total; USDC exit via CCTP, S via Relay/Shadow). Full arithmetic: `evidence/calculations.json`.
- **Sibling table** (all from deployer `0x0a327C…391`, nonce 218, 5 creations in dossier sweep; DefiLlama lists only Sonic for `goldminer`; no factory/CREATE2, no other chains found):

| Target | Chain | Address | TVL/liquidity at pin | Est. extractable | Status | Evidence |
|---|---|---|---|---|---|---|
| Native S GoldMiner | Sonic | `0x112ab27F…DeCd5` | 3.825486 S ($0.0956) | ~$0.088 included | included | codehash, balance |
| GoldMinerUSDC #1 | Sonic | `0x463e7241…C17c` | 8.398868 USDC | ~$7.74 included | included; highest value | codehash, balance |
| GoldMinerUSDC #2 | Sonic | `0xbb140C06…3F95` | 0.550768 USDC | ~$0.51 included | included | codehash, balance |
| Uninitialized 4th miner | Sonic | `0x28076497…6cfe` | 0 | 0 | no value | slot5 initialized=false |
| Pickaxe NFT | Sonic | `0x3bE27904…4d14` | 0 S/USDC, 837 supply | 0 | peripheral | code/reads |
| Other chains | — | — | — | 0 | none found | DefiLlama chains=[Sonic] |
- **Duplicates/overlap:** `pocs/INDEX.csv` has only EX-203 for GoldMiner; no other EX dossier or prior EX-01…EX-83 report targets GoldMiner. No overlap found.

## 7. Timing, locks and maturity

- **Gate:** wall-clock accrual. `getGoldSinceLastHatch` caps at 86,400 s × miners; permissionless but cannot be accelerated on-chain (each hatch needs ≥24 h for full doubling; early hatch yields proportionally less). No privileged keeper/oracle.
- **Maturity:** recommended path matures **2027-01-08T20:01:33Z** (T0 2026-12-24T20:01:33Z + 15 days; first full A sell day 15). By day 14, B's referral sells already exceed $5 net; residual sells extend to ~day 22 (2027-01-15). Full extraction asymptote ~93% of pool; no way to shorten beyond daily timer.
- **Dated calendar:** T0 2026-12-24T20:01Z — fund via Relay (~1 min), swap S→USDC, approve/open deposits, B referral sell; Days 1–14 (2026-12-25 → 2027-01-07 daily) — `hatchGold(B)` + B `sellGold`; Day 15 2027-01-08 — A `sellGold` all pools (~$8.0+ realized); Days 16–22 — daily A sells residual until payout < gas; Exit day 22 — CCTP USDC (~15 min attestation + Ethereum claim) and Relay S→ETH (~3.5 min).

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract: GoldMiner accrual/referral logic changed, paused or upgraded | L | H | No proxy/admin upgrade exists; re-run code-hash/preflight before every tx; abort on change | L |
| Smart contract: integer rounding/marketGold decay reduces later sells | M | L | Fork-proven exact payouts; stop when payout < gas; expected net includes decay | L |
| Market: USDC depeg/blacklist, S price move during 15-day wait | L | M | Canonical Sonic USDC/CCTP; S profit only ~$0.088; convert promptly | L |
| Market/competition: other miners or copycats sell/drain shared finite pool during wait | M | H | Pool inert since block 83M; monitor balance daily; 3 pools; abort if drained; sunk loss <$0.60 | M |
| Execution: RPC failure, nonce/order, partial phase, key handling | M | L | Private RPC, dry-run fork simulation, preflight state/hash gates, env-only keys, `--slow` | L |
| MEV/front-running: no private mempool on Sonic; copycat observes deposits/hatches | M | H | Direct/own RPC, random timing, immediate execution; value tiny; non-atomic exposure bounded | M |
| Bridge/funding: Relay quote/relayer failure, CCTP pause/attestation delay, Sonic Gateway liveness | L | M | Live quotes saved; tiny funding 0.0005 ETH; fallbacks Sonic Gateway/Shadow/CEX; CCTP standard fee 0 | M |
| Regulatory/legal: exploiting insolvent Ponzi-style scheme; sanctions/jurisdiction | M | H | Legal review before any broadcast; analyze only if permitted | M |
| Counterparty/admin: owner EOA can transfer ownership/renounce; recAdd gets 7% fees; no sweep | L | M | Verified no sweep/pause; owner cannot touch miners or withdraw; fee already in math | L |
| Token behavior: USDC blacklist/transfer pause; S gas volatility | L | M | Minimal balance; canonical tokens; exit via CCTP/Relay | L |
| **Worst-case loss** | — | — | Max sunk cost = $0.367 funding + ~$0.15 bridge/gas + $0.144 deposit ≈ **<$0.60** (no principal beyond budget; no leverage) | **<$0.60** |

## 9. Execution package

- Files: `broadcast/README.md`, `broadcast/run.sh`, `broadcast/submit.sh`, `broadcast/foundry.toml`, `broadcast/script/GoldMinerOps.s.sol`, `broadcast/unsigned_txs.json`.
- **Commands (env names only):** default dry-run/fork simulation:
  `cd execution-campaign/reports/EX-203-goldminer-miner-referral-drain/broadcast && RPC_URL="https://rpc.soniclabs.com" ./run.sh --dry-run`
  Expected logs: `SIM_USDC_PROFIT_RAW: 8233213`, `SIM_NATIVE_PROFIT_WEI: 3519248954670446478`, `DRY_RUN_SIMULATION_ONLY_NO_BROADCAST`.
- **Broadcast (user machine only, never run by analysis):** set env `RPC_URL`, `PRIVATE_KEY` (A), `REFERRAL_PRIVATE_KEY` (B), `REFERRAL_ADDRESS`, `CONFIRM_BROADCAST=YES`; run `OP=approve ./run.sh --broadcast`, `OP=open ./run.sh --broadcast`, `OP=referral_sell ./run.sh --broadcast`; then daily `OP=hatch` + `OP=referral_sell` for 14 days; then daily `OP=collect` for 8 days. `submit.sh` submits individual `unsigned_txs.json` entries (guarded; dry-run default).
- **Preflight/abort:** chain id must be 146; all target code hashes/owner match; `open` requires exact pin pool balances and A balances ≥142,917 raw USDC and ≥0.0612078 S; A≠B; `--broadcast` requires `CONFIRM_BROADCAST=YES` and env keys; key-bearing URLs refused; abort if any receipt reverts or pool balances move unexpectedly.
- **Private-mempool submission:** no Sonic private relay exists; use direct/own Sonic RPC (`PRIVATE_RPC_URL`) and do not use public mempool if avoidable.
- **Rollback/exit:** no on-chain rollback; abandon sunk deposit ≤$0.144 if state breaks; collect and bridge remaining USDC via CCTP and residual S via Relay; revoke approvals if desired. Worst-case loss <$0.60.
- **Simulation evidence:** `evidence/fork_optimized.log` (4/4 tests PASS including Aave zero-liquidity failure, Balancer/Shadow flash repayment, atomic-loss control, 14-day optimization) and `evidence/Optimized.t.sol`.

## 10. Verdict and reasoning

**GO — `maturity_gated`.** Bug live and code unchanged at block 84,578,222; pools hold $9.045; fork-proven strategy nets **$8.1718 now at maturity (2027-01-08T20:01:33Z)** and **$8.2305 max**, with **$0.367 minimum capital** (<$500) and **no lock of principal beyond small deposits** (deposits are recoverable progressively; the 15-day gate is accrual time). The dossier's $4.06 14-day simple-sell figure was understated because it did not exploit free daily `hatchGold` compounding; corrected number is $8.17 net. Residual caveats: competitive mining/copycat can reduce payout; USDC/S prices can move; Relay/CCTP/Shadow routes rely on live third-party liveness (fallbacks documented); standard CCTP fee = 0 per docs. This is a tiny (~$8) capture with >$0.5 worst-case loss; execute only if legal/operational risk acceptable for the size.

## 11. Evidence index

- `evidence/raw_reads.json` — Sonic block headers (fresh 84,578,222 + dossier 84,537,462), code/hashes/bytecode, pool balances at blocks 83,000,000–84,578,222, token metadata, storage slots, owner/params, deployer nonce, exit pools, lenders (Balancer/Shadow/Aave), CCTP/Gateway mappings, whale balance.
- `evidence/fork_optimized.log` + `evidence/Optimized.t.sol` — forge fork at block 84,578,222: 4/4 PASS (optimized 14-day compounding + 8 post sells exact logs; Balancer/Shadow flash tests; Aave zero-liquidity flash failure; atomic round-trip loss control).
- `evidence/calculations.json` — full price/size/cost ledger, min capital, max, deposit optimization, flashloan hypotheses, loopability.
- `evidence/relay_eth_to_s_0.0005eth.json`, `..._0.001eth.json`, `..._0.002eth.json`, `evidence/relay_s_to_eth_22s.json`, `relay_s_to_eth_26.55s_rate_limited.json` — raw live Relay quotes (reverse 26.55 S request hit Relay v2 rate limit; linear conservative model documented in calculations).
- **UNVERIFIED:** exact future Sonic base fee / L1 data-like fees over 22 days (Sonic is L1; current 50 gwei used); exact CCTP standard fee after future Circle upgrades (docs say 0; live `getMinFeeAmount` unavailable on deployed proxy); exact Relay reverse quote for 26.55 S (scaled from live 22 S quote; rate-limited); legal characterization of exploiting a Ponzi-style contract.
