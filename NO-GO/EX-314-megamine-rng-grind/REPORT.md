# EX-314 — Megamine — MegaETH

**Verdict:** NO-GO · **Category:** `no_go`
**Confidence:** HIGH · **State checked at:** 2026-12-30T04:37:57Z / MegaETH block **35,808,466** (`0x8c37d29818dc192556ed3bee0ac8e230222576d4625488f08ec332e4ffe38883`)
**Dossier:** `extractables/conditional/EX-314-megamine-rng-grind.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

- The bug is real in unchanged MegaETH bytecode (`GridMining` codehash `0xab6cffdd…c5dcb0`, 13,061 bytes): `reset()` settles a round using `block.prevrandao`/parent hash/round storage with no VRF, and a settlement helper can call `reset()` then atomically revert unless `winningBlock == wantedBlock`, letting a caller selectively settle a favorable block.
- A 0.05 ETH counterparty deposit produces the dossier's PoC payout **0.043652425 ETH** (net +0.043649925 ETH = **$67.34** at ETH $1,542.71). **No counterparty deposits exist on chain**: round 19,346 has been ended and empty since 2026-12-19T11:00:13Z (10.73 days), `totalDeployed=0`, `settled=false`, and a full log scan of blocks 35,651,575–35,808,466 over 16 ranges returned **0 events**.
- The only live permissionless path is self-mining one block per 60-second round and forcing your own block to win: `0.9 MINE`/round for a `0.000000075 ETH` stake loss plus gas. The sole MINE liquidity venue is one Uniswap V3 1% pool holding **0.000231040879257534 WETH ($0.3564)**; the 12-round optimum (10.8 MINE → 0.000211333802428613 WETH = $0.3260 gross) nets **$0.27** after stake, gas, Across roundtrip and L1 gas. The cumulative curve turns down after 12 rounds and can never reach $5 at current pool liquidity.
- **Expected net now = $0.27; max extractable at current state = $0.27** (the $67.34 result is conditional on a third-party deposit ≥ 0.00372 ETH appearing). All-in minimum capital = **$0.52** (Across minDeposit 0.000324275 ETH ≈ $0.50 + L1 gas + stake/gas).
- Flashloan is **unnecessary** (capital is dust: 0.0000025 ETH stake + ~0.0000087 ETH gas) and no verified lender exists on MegaETH (Aave/Morpho canonical addresses have no code; canonical Balancer address holds unrelated recovery-contract code).
- Decisive blocker: no victim/counterparty deposits and live self-mining is hard-capped at <$0.36 gross by exit liquidity. **NO-GO.**

## 1. Dossier re-derivation against live state

**Target:** MegaETH mainnet (chain id 4326), public RPC `https://mainnet.megaeth.com/rpc`. Fresh pin **35,808,466**, timestamp `1798605477` = **2026-12-30T04:37:57Z**, hash `0x8c37d29818dc192556ed3bee0ac8e230222576d4625488f08ec332e4ffe38883`; header and 4 surrounding blocks are saved raw in `evidence/raw_rpc_pin.json`.

| Contract | Address | Live code size | Live keccak codehash |
|---|---|---:|---|
| GridMining (vulnerable) | `0x04aa48b2a431a8BB163A00003A37DB7f41209c5d` | 13,061 | `0xab6cffdd7bd4b88724cdefaf25e4d92fc2b0a69e782eb751a3dc7bab07c5dcb0` |
| MINE token | `0x16513005E80A20683b3527f977Ff74166F6Bcf73` | 8,690 | `0x82d120118f0e01cd144c124d2b028bc03ebd40d08183e5c44d5708aaf23a8759` |
| Treasury | `0x34cDb86Ab4BE37E5C5ED74bBa2c0cAF581c4e872` | 5,951 | `0x503732e8309f7587be91a4bfe0114b2844b579e6bf52fedc370d24fe0e92b0dd` |
| Staking | `0x572eDDC077b122CBa0D6E314b25153FC988b975F` | 7,922 | `0x4c9d23efd760153184ad8a8524a055c7b44b96bf46101a8ce5c3fad414c4cac8` |
| AutoMiner | `0x00EA3dD7c83cAf3052826e1c8F2b3366a3d86913` | 13,457 | `0x6d7cf080f46e76e998236bdc74ac4eb33c6f1ac838e5fd23c88f7c4f9633c4d4` |
| RewardVault | `0x20f7f8B322D0920caAd6DA2EAea715AA5E995289` | 5,963 | `0x6fe747d83aa89af5c6135b4654479a2dc5b37ab7b181b5822dfdcbfb7489451b` |
| EscrowVault | `0x5b17a20e55159eaF32cB067F05196eC20C1A66AD` | 5,061 | `0x2861451216c4c7eca54c528cb7ba25192d3dd4c2ae377ffd514c2af1c15dd3fb` |
| MINE/WETH Uni V3 1% pool | `0x35a20d23D81210c74BAB3Ca2D896360C90dF7352` | 22,142 | `0x7e9ae9550ad4986ba8903b08c4ecfd41007d1dfdf5a2afc1d5691c6f7562921d` |

The GridMining codehash and runtime size match the dossier's pin 35,651,574. All core state is unchanged at the fresh pin (raw calls in `evidence/raw_rpc_pin.json`; decoded in `evidence/live_state_pin.json`):

- `currentRoundId() = 19346`; `gameStarted() = true`; round 19,346 `startTime=1797677953`, `endTime=1797678013` (ended 2026-12-19T11:00:13Z), `totalDeployed=0`, `settled=false`; `getRoundDeployed(19346)` is all zeros.
- `GridMining` ETH balance = `16,984,821,130,505,064` wei (0.016984821130505064 ETH); MINE balance = `2,165.862610210107960788`; `totalUnclaimed = 1,796.729984919317102365`; `beanpotPool = 0.3 MINE`; `accRoastingPerUnclaimed = 305,991,174,527,426,984`.
- `MINE.totalSupply = 55,802.579900431621316164`, `totalMinted = 55,967`, `MAX_SUPPLY = 3,000,000`, `minter = GridMining`, `minterFrozen = false`.
- Staking `totalStaked = 1,545.032861201748667047 MINE`; Treasury `vaultedETH = 0.004 ETH`, `buybackThreshold = 0.05 ETH`; AutoMiner `accumulatedFees = 1.1017 ETH`, `getActiveUserCount = 0`; RewardVault MINE = 1 wei; EscrowVault MINE = 1,296.4 MINE; both owner/operator = `0xFB54803E…b154E716`.
- MINE/WETH pool `token0=MINE`, `token1=WETH`, `fee=10000` (1%), `liquidity=14,200,859,046,319,017`, `sqrtPriceX96=1276268286952885039266602151`, tick `-82572`; pool balances **1.624820997149397781 MINE** and **0.000231040879257534 WETH**. Actual pool `factory()` is `0x68b34591F662508076927803c567Cc8006988A09`; querying fee tiers 100/500/3000/10000 returns only the 10000 pool. (The canonical Uniswap V3 factory address `0x1F98…1F984` on MegaETH is an unrelated 2,109-byte recovery/forwarding contract, not a factory.)
- Logs `eth_getLogs(GridMining, 35,651,575..35,808,466)` returned **0** over 16 ranges, 0 errors (`evidence/grid_logs_since_dossier_pin.json`); the game has been idle for 10.73 days.

**Bug path confirmed live by fresh-pin fork (`evidence/fork_test_log.txt`, `evidence/fork_tests/`):**
- `Fresh.t.sol::test_fresh_poc_grind` at block 35,808,466: `reset()` advances empty round 19,346 → 19,347; attacker stakes `2,500,000,000,000` wei on empty block 0; a simulated `0xBEEF` counterparty deposits `0.05 ETH` on the other 24 blocks; after `endTime`, `Grinder.settleIf(19347,0)` loops over candidate entropy values and reverts atomically on unfavorable outcomes; on favorable outcome round settles with `winningBlock=0`; `claimETH()` pays **43,652,424,999,999,994 wei**; `claimBEAN()` pays **0.9 MINE** after the 10% MINE transfer tax.
- `Multi.t.sol::test_multi_round_self_mine` at the same pin: three self-only rounds each pay `2,425,000,000,000` wei ETH (stake `2,500,000,000,000` → net `-75,000,000,000` wei/round) and `0.9 MINE`/round; `test_empty_round_no_reward` confirms an empty round pays no BEAN; `test_sell_mine_quotes` reproduces exact pool sell quotes.
- `FreshExtra.t.sol::test_gas_and_cumulative` measures `reset()` gas 108,332, `deploy([0])` gas 201,361, and fresh pool sell quotes for 1/3/5/12/25/50 rounds.
- `blocks_around` 35,808,462–35,808,466 show constant `mixHash` `0x2200cba8f325…` while `parentHash` changes every block, so the next block's outcome is computable from the parent as claimed; conditional revert is atomic.

**Dossier difference table:**

| Dossier claim (block 35,651,574) | Live at 35,808,466 | Difference |
|---|---|---|
| `currentRoundId=19346`, round 19346 empty/ended/unsettled; same balances | identical | none (state frozen for 10.73 days) |
| Grid codehash `0xab6cff…` / 13,061 bytes | identical | none |
| ETH price $1,532.40, hypothetical 0.05 ETH victim net ≈ $66.89 | ETH $1,542.71; net 0.043649925 ETH = **$67.34** | price moved; arithmetic corrected |
| “game idle for 9 days” at dossier pin | 10.73 days idle at fresh pin | time advanced, no activity |
| Says value exists for any future round with counterparty deposits | true, but still 0 deposits and 0 logs since dossier pin | acute liveness gate remains |
| Dossier did not quantify live self-mining stream | 0.9 MINE/60s at -0.000000075 ETH stake/round; exit pool hard-caps gross at $0.3564 | added; doesn't change NO-GO |

## 2. Cross-chain funding and repatriation (ETH treasury)

**ETH → MegaETH (live Across quote 2026-12-30T04:53:23Z, quoteBlock 26,740,860; `evidence/bridge_quotes.json`, raw `evidence/bridge_across_eth_to_mega_0005.json`):**
- Route: Across SpokePool Ethereum `0x5c7BCd6E7De5423a257D81B442095A1a6ced35C5` → MegaETH SpokePool `0x3Db06DA8F0a24A525f314eeC954fC5c6a973d40E`, native ETH, fill 5 s.
- 0.0005 ETH input → `0.000499514449151411` ETH output; relay fee `485,550,848,589` wei = `0.000000485550848589` ETH ($0.00075). 0.001 ETH input → `0.000999464480401411` ETH, fee `535,519,598,589` wei.
- `limits.minDeposit = 324,275,244,827,809` wei = **0.000324275244827809 ETH (~$0.5002)**; max instant 57.59 ETH. L1 deposit gas ~150,000 × 0.078 gwei = 0.0000117 ETH (~$0.018).
- Gas token: eth is native on MegaETH; no separate gas-token acquisition. Fallback: canonical MegaETH L1 bridge `L1StandardBridgeProxy 0x0CA3A2FBC3D770b578223FBB6b062fa875a2eE75` `depositETH` (~minutes after finalization) or LI.FI/Bungee/Relay aggregator.

**MegaETH → ETH (`evidence/bridge_across_mega_to_eth_0005.json`):**
- Route: MegaETH SpokePool `0x3Db06D…d40E` → Ethereum SpokePool `0x5c7B…35C5`, fill 5 s. 0.0005 ETH input → `0.000487678417310543` ETH output, fee `12,321,582,689,457` wei = `0.000012321582689457` ETH (~$0.0190); 0.001 ETH input → 0.000986777554257147 ETH, fee `0.000013222445742853` ETH. `minDeposit = 0.000324275244827809 ETH`.
- Fallback: canonical L2StandardBridge `0x4200000000000000000000000000000000000010` then prove/finalize at OptimismPortalProxy `0x7f82f57F0Dd546519324392e408b01fcC7D709e8` after ~7-day challenge, or Relay/Bungee/CEX.

**Net repatriated value:** bridge fee roundtrip = `0.000012807133538046` ETH ($0.01976); L1 deposit gas ≈ `0.0000117004248` ETH ($0.01805); total bridge+L1 = **$0.0378**. The live self-mining optimum earns 0.000211333802428613 WETH ($0.3260), which is **below Across's 0.000324275 ETH minDeposit**; bridging out requires topping up ~0.000113 ETH from the user's other L2 balance (still fine economically, but shows the scale). After all costs net = **$0.2735**.

## 3. Private mempool / front-running

- MegaETH has a single centralized sequencer and **no public mempool or Flashbots-style private relay** (docs.megaeth.com/architecture). Submit directly to `https://mainnet.megaeth.com/rpc` (or the `realtime_sendRawTransaction` path); there is no general MEV sandwich race.
- The `settleIf` call is atomic: an unfavorable `winningBlock` reverts the whole call and leaves round state unchanged, so failed attempts cost only gas. A copycat sees a pending `settleIf` only if submitted to the sequencer; even if copied, it must spend the same stake and can settle only once. Because no counterparty deposits exist, there is no profit to steal at the pin. For censorship resistance, forced inclusion via Ethereum L1 `OptimismPortalProxy 0x7f82f57F0Dd546519324392e408b01fcC7D709e8` is available (5–20 min normal, 12 h max).
- Private ordering recommendation if a victim deposit ever appears: submit `settleIf` directly to the sequencer with precomputed next-block outcome (parent hash known after block N-1; `mixHash` observed constant across 35,808,462–35,808,466).

## 4. Flashloan feasibility

All hypotheses tested with live reads (`evidence/raw_rpc_pin.json`, `evidence/flashloan_probes.json`):

| Hypothesis | Provider / asset / amount | Live proof | Determination |
|---|---|---|---|
| 1. Atomic flashloan of required asset | Required: 2,500,000,000,000 wei ETH = 0.0000025 ETH ($0.00386) stake + gas | Aave V3 canonical Provider `0x2f39…94E9e` and Pool `0x8787…fa4E2`: code length 0; Morpho Blue canonical `0xBBBB…FFCb`: code length 0; Balancer V2 canonical Vault address `0xBA1222…F2C8`: 2,109 bytes, codehash `0x0631eb…` = unrelated recovery/forwarding contract (selectors `recoverETH/transferTokensTo/changeForwardingAddress`), not Balancer | **unnecessary** (capital is dust). No verified MegaETH lender; not needed. |
| 2. Acquisition-only flashloan | No token acquisition; ETH only | Attack needs 0.0000025 ETH stake + ~0.0000087 ETH gas for 12 rounds | **unnecessary** |
| 3. LP/receipt/PT flashloan | MINE/WETH Uni V3 1% pool | Uni V3 pool has no ERC-20 LP receipt (NFT positions); GridMining uses no receipt token | **not applicable** |
| 4. Flashloan + collateralized loop | No lending market on MegaETH | Aave/Morpho probes have no code; no collateral market for MINE | **not applicable** |
| 5. Cross-chain / non-atomic substitute | Bridge ETH from treasury via Across | minDeposit 0.000324275 ETH ($0.50), fee $0.00075 in / $0.019 out, L1 gas $0.018; bridge minimum is ~100,000× the stake | **only practical funding route** (non-atomic) |
| 6. Final | — | — | **unnecessary** (`flashloan_feasible=false`, provider `""`, fee $0) |

## 5. Minimum capital and loopability

- **All-in minimum capital = $0.5233** (`evidence/calculations.json`): Across minDeposit 0.000324275244827809 ETH × $1,542.71 = $0.50024 + L1 deposit gas 0.0000117004 ETH = $0.01805 + stake 0.0000025 ETH = $0.00386 + one-round gas 721,185 × 1e6 wei = $0.00111. Fits the $500 budget easily.
- **Live loopable stream (self-mining only):** each 60 s round requires `reset()` + stake `MIN_DEPLOY=2.5e12` wei on one block + conditional settle + claims. Per round: ETH stake loss `-75,000,000,000` wei = `-0.000000075` ETH ($0.000116); gas 721,185 gas × 1e6 wei = 0.000000721185 ETH ($0.00111) if the next-block outcome is precomputed; MINE claim `0.9 MINE` after tax.
- **Cumulative curve (fresh fork sell quotes, all-in after stake + gas + Across roundtrip + L1 gas; table from `evidence/calculations.json`):**

| Rounds | MINE accumulated | Fork WETH out | Gross USD | Net USD after all costs |
|---:|---:|---:|---:|---:|
| 1 | 0.9 | 0.000114988285 | $0.1774 | $0.1384 |
| 3 | 2.7 | 0.000172024393 | $0.2654 | $0.2239 |
| 5 | 4.5 | 0.000190969172 | $0.2946 | $0.2507 |
| **12** | **10.8** | **0.000211333802** | **$0.3260** | **$0.2735 (max)** |
| 25 | 22.5 | 0.000220049642 | $0.3395 | $0.2710 |
| 50 | 45.0 | 0.224319517934 | $0.3461 | $0.2468 |
| ∞ (pool cap) | any | 0.000231040879 | $0.3564 | <$0.30 |

- Binding constraint: the sole MINE/WETH pool holds only 0.000231040879257534 WETH ($0.3564); selling 100 MINE yields at most 0.000226739343949641 WETH ($0.3498). Marginal additional MINE yield cannot create more WETH than the pool holds. Blind retry (25 failed `reset()` attempts per round) adds ~$0.005/round and lowers the 12-round net to ≈$0.23. The cumulative curve peaks at 12 rounds and declines; it can **never** reach $5 at current liquidity. Stop condition: do not run past ~12 rounds; exit only if pool WETH grows or a counterparty deposit appears.

## 6. Maximum profit and siblings

- **Maximum extractable at current state: $0.27 net** (12 rounds; $0.3564 gross pool-WETH cap). Hypothetical victim scenario: a third-party deposit of `V` ETH yields payout `0.8730485*V` (PoC V=0.05 → 0.043652425 ETH, net $67.34). Threshold for ≥$5 net is **V ≥ 0.003715 ETH** (at $1,542.71/ETH). No victim deposit exists.
- Sibling table (`evidence/siblings_overlap.json`):

| Target | Chain | Address | TVL / liquidity | Est. extractable | Status | Evidence |
|---|---|---|---:|---:|---|---|
| Megamine GridMining (primary) | MegaETH | `0x04aa…9c5d` | Grid 0.01698 ETH; no deposits; MINE/WETH pool 0.000231 WETH | $0.27 live; $0 if no victim | NO-GO; live self-mining capped <$0.35 | `evidence/raw_rpc_pin.json`, `evidence/calculations.json` |
| MineBean GridMining (lineage) | Base | `0x9632…a4f0` | live rounds, separate protocol EX-316 | $0 | **Not same bug**: verified source calls Chainlink VRF (`requestRandomWords`/`rawFulfillRandomWords`; `winningBlock = randomWords[0] % 25`) | `research/.../wave_42/work/minebean/source/extracted/GridMining/contracts__GridMining.sol` L381–445 |
| Other Megamine deployer contracts (Treasury/Staking/AutoMiner/RewardVault/EscrowVault) | MegaETH | listed in §1 | AutoMiner 1.1017 ETH fees; EscrowVault 1,296.4 MINE | $0 | owner/operator-only (`0xFB54`) in prior audit and unchanged at pin; no unprivileged path | `evidence/live_state_pin.json` |

- Duplicates/overlap: all 416 rows of `pocs/INDEX.csv` and existing `EX-01..EX-223` reports searched; only EX-314 targets Megamine. No overlap with EX-51, EX-150, EX-371, EX-400, EX-401. EX-316 is Base MineBean (different protocol and bug).

## 7. Timing, locks and maturity

- Trigger for the large PoC payout: a third-party deposit into a live round. The attacker can restart a round now (`reset()` on ended empty round 19,346 is permissionless, timestamp already past endTime), but **cannot manufacture counterparty funds**; depositing own funds on other blocks just loses fees to the protocol (self-only round returns 97% of stake minus 3% admin fee and yields only 0.9 MINE). Awaiting an organic victim has had zero activity for 10.73 days (0 logs) — not a viable timing gate.
- No lock or maturity >24h: 60-second rounds, immediate settlement/claims. Optimal self-mining window: ~12 rounds (~12 minutes at fastest, ~17 minutes if waiting ~25 s per favorable settlement block); stop at 12 rounds because marginal WETH out < marginal gas+stake.
- Dated calendar: **T0 now (2026-12-30T04:38Z)** — restart round 19,347 if trying; **T0+60s** round end; **T0+60–85s** favorable block `settleIf`; then claim ETH/BEAN and swap MINE on the sole pool; bridge out via Across in ~5 s (add top-up to reach 0.000324275 ETH minDeposit). If no organic deposit arrives, exit after 12 rounds with ~$0.27 net (or do nothing = $0).

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract — hidden guard/pause/upgrade could block reset | L | H | Grid codehash/size unchanged; owner EOA has admin setters but no pause in ABI; fork test executes actual deployed code | L (owner could upgrade? no proxy observed) |
| Smart contract — conditional-revert state corruption | L | M | `settleIf` reverts atomically; verified round remains unsettled and currentRoundId unchanged on revert (dossier Rng tests + fresh fork loop) | L |
| Market — MINE exit liquidity only 0.000231 WETH pool | H | H | Capped at $0.3564 gross; 12-round optimum; no alternative MINE pool found (Uni V3 factory all fee tiers; DexScreener no pairs) | H (decisive cap) |
| Market — no counterparty/victim ever deposits | H | H | Monitor for new deposits/logs; cannot manufacture; only proceed if deposit ≥0.003715 ETH | H (decisive) |
| Execution — failed settle attempts / gas | M | L | Precompute next-block outcome from parentHash (mixHash constant); or budget ~25 retries (~$0.004/round); gas 0.001 gwei | L |
| MEV/front-run — competitor settles first unfavorable | M | H | Submit directly to sequencer / private ordering; conditional revert prevents loss; monitor round state | M |
| Bridge — Across outage/min deposit | L | M | Fallback canonical L1/L2 bridge (~minutes/7-day challenge) or Relay/Bungee; minDeposit 0.000324275 ETH ($0.50) | L |
| Regulatory/legal — none (permissionless contract, no KYC/allowlist) | L | L | No securities/geo gate on GridMining; gambling-style game may have local restrictions | L |
| Counterparty — owner EOA `0xFB54` controls Treasury/Staking/AutoMiner/vaults | L | M | Not needed for exploit; no funds in those contracts touched | L |
| Token behavior — MINE 10% transfer tax, approvals | L | L | Accounted 0.9 MINE after 10% tax; no approvals needed | L |

**Worst-case loss:** stake `0.0000025 ETH` ($0.00386) per round + gas (~$0.0011/round; ~$0.004 with retries) + bridge/L1 costs ~$0.038 roundtrip if funding from Ethereum. At 12 rounds worst-case loss ≈ **$0.08** (if MINE can't be sold / all attempts fail), far below $500. No user funds, no collateral, no approvals.

## 9. Execution package

`broadcast/` package files (dry-run default):
- `src/SettleAttacker.sol` — helper with `settleIf(roundId,wantedBlock)` calling `GRID.reset()` then reverting unless `getRound(roundId).winningBlock == wantedBlock`; also `deploy`, `claimETH`, `claimBEAN`, `withdraw`, `sweepToken`.
- `script/Phase1Start.s.sol` — preflights `MIN_DEPLOY == 2_500_000_000_000`, `gameStarted`, current round ended and `totalDeployed==0`; calls `reset()`, deploys `SettleAttacker`, stakes MIN_DEPLOY on empty block 0; aborts on state mismatch.
- `script/Phase2Settle.s.sol` — one `settleIf` attempt + `claimETH`/`claimBEAN`/`withdraw` (intentionally reverts atomically if outcome mismatches).
- `grind.sh` — guarded per-block loop until favorable settlement then claims/withdraws; default dry-run; `--broadcast` requires `CONFIRM_BROADCAST=YES` and env `PRIVATE_KEY`.
- `run.sh` — default dry-run forge simulation (no broadcast); cleans `out/cache/broadcast` nested artifacts; `--broadcast` requires `CONFIRM_BROADCAST=YES`/`PRIVATE_KEY`/`RPC_URL`.
- `submit.sh` + `unsigned_tx.json` — guarded raw `reset()` calldata template (`0xd826f88f`, chainId 4326, gas 250000).
- `README.md` — exact commands, env names, abort conditions, explorer link, private-order route, rollback plan.
- `foundry.toml`, vendored `lib/forge-std/` (not listed in verdict files).

Exact dry-run commands (verified passing at fresh pin 35,808,466):
```bash
cd execution-campaign/reports/EX-314-megamine-rng-grind/broadcast
RPC_URL=https://mainnet.megaeth.com/rpc ./run.sh      # simulation only; logs currentRoundId 19346, newRoundId 19347
RPC_URL=https://mainnet.megaeth.com/rpc ./submit.sh   # prints unsigned reset() template only
```
Expected dry-run logs: `currentRoundId 19346`, `roundEndTime 1797678013`, `gridBalance 16984821130505064`, `newRoundId 19347`, `attackerContract 0x…`. Broadcast (NOT recommended, NO-GO) requires `CONFIRM_BROADCAST=YES`, `PRIVATE_KEY`, `RPC_URL`; Phase 2 needs `SETTLE_ATTACKER`, `ROUND_ID`, `WANTED_BLOCK`. Keys only from env; no key-bearing URL stored. Rollback: if Phase 1 lands and no favorable settle, attacker loses only the 2.5e12 wei stake + gas; no approvals/collateral; if another caller resets first, abort and reuse nothing.

## 10. Verdict and reasoning

**NO-GO / `no_go`.** The deployed flaw is live and fork-proven, but at the pinned state round 19,346 has no deposits and has been idle 10.73 days (0 logs across 35,651,575–35,808,466). The only permissionless live stream (self-mining 0.9 MINE per 60s round via forced favorable settlement) is hard-capped by the sole MINE/WETH pool's 0.000231040879257534 WETH ($0.3564) and nets at most **$0.27** after all costs, far below the $5 threshold; the cumulative curve turns down after 12 rounds.

**Single decisive blocker:** no counterparty deposits and insufficient exit liquidity for the live self-mining cash flow. **What would flip the verdict:** any organic third-party deposit ≥ 0.003715 ETH into a restarted/active round (e.g., 0.05 ETH → net $67.34, executable_within_budget), or a material increase in MINE/WETH exit liquidity (>~$5 of WETH depth for 12+ rounds). Re-run `reset()` state and deposit scan before any action.

**Residual caveats for the parent:** ETH $1,542.71 (DefiLlama 2026-12-30T04:56:39Z); Across quote timestamp 1798606403; fork tests use 0xBEEF as simulated counterparty only; no on-chain broadcast. The `setVRFConfig`/owner functions remain admin-only and outside this finding.

## 11. Evidence index

- `evidence/raw_rpc_pin.json` — block 35,808,466 header, 4 surrounding blocks, 57 eth_call raw results, code/codehash for 10 contracts, flashloan probes, logs and gas price.
- `evidence/live_state_pin.json` — decoded live state reconciliation.
- `evidence/fork_tests/Fresh.t.sol`, `evidence/fork_tests/Multi.t.sol`, `evidence/fork_tests/FreshExtra.t.sol` — fresh-pin fork harnesses.
- `evidence/fork_test_log.txt` — full `forge test` output: Fresh 3/3 PASS (payout `43652424999999994`), Multi 3/3 PASS, FreshExtra 1/1 PASS.
- `evidence/calculations.json` — all arithmetic: prices, gas, pool balances, cumulative 1/3/5/12/25/50-round curve, victim threshold, bridge fees, min capital $0.5233, net $0.2735.
- `evidence/grid_logs_since_dossier_pin.json` — 16-range log scan, 0 events, 0 errors.
- `evidence/flashloan_probes.json` — provider probes and determination.
- `evidence/dossier_claims_check.json` — dossier-vs-live comparison and errors.
- `evidence/siblings_overlap.json` — sibling/duplicate search.
- `evidence/bridge_quotes.json`, `evidence/bridge_across_eth_to_mega_0005.json`, `evidence/bridge_across_mega_to_eth_0005.json` — live Across routes/fees/limits and fallbacks.
- **UNVERIFIED:** none material. Canonical fallback bridge addresses are from MegaETH docs, not live-quoted; primary route is live-quoted. No victim deposits exist to verify execution of the hypothetical $67.34 path against a real counterparty (fork-simulated only).
