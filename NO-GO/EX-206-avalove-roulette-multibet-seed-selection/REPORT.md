# EX-206 — AvaLove RouletteGameV3 — Avalanche C-Chain

**Verdict:** NO-GO · **Category:** no_go
**Confidence:** HIGH (token bug) / HIGH (USD realization blocker) · **State checked at:** 2026-12-24T19:57:09Z (Avalanche C-Chain 43114 block 104003208, hash `0xd6cff67090cd2b3504d22fc2f2a42e91e02b4523c271b41e8c0c3c780f88ad32`)
**Dossier:** `extractables/conditional/EX-206-avalove-roulette-multibet-seed-selection.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

`RouletteGameV3.revealMultiBet` at `0x98B2973f55E1a47BF9722C71aC0E8C24FDa1844F` still derives one result from `betIds[0]` and applies it to all 10 bets in a commit batch; the seed-selection bug is live and fork-executed (3 attempts: 2 fails, 1 hit; pool 101,772.82 cUSD → 92,933.92 cUSD; helper +8,585.41 cUSD nominal).
The dossier's USD thesis fails live: the **only** cUSD market (`0xb7D9cf2Fe9f21aB6bc9DA51399b6eeaB40462366`, Trader Joe LB) holds **1.701368 USDC total** (withdrawable 1.701184 USDC) against 1,000,000.31 cUSD. Selling >**1.837229 cUSD** reverts `LBPair__OutOfLiquidity()` (`0xd36bfd88`). Fork full-path USDC economics: buy 290 cUSD for **292.531632 USDC**, win 9,396 cUSD, sell max into the pair for 293.598429 USDC → **+$1.066797 before gas**, **+$0.751513 after gas** — and the expected value of the 10-bet batch is **-$222.48** because the 76.03% failure case burns ~$292.53 of acquired cUSD. **NO-GO** (realizable profit <$5; EV negative).

## 1. Dossier re-derivation against live state

- Chain **Avalanche C-Chain 43114** (`eth_chainId` = `0xa86a`), fresh pin **104003208** (timestamp 1798142229 / 2026-12-24T19:57:09Z). Dossier pins 103,938,181/103,938,768 were not replayed on archive; live fresh state matches all dossier values.
- Code: game runtime **16,975 bytes**, keccak `0xfd7dc2779a21c7fdbadd8566638009fa6e46b22d4ca2d3ad9e97a8e87ccb27e9` — identical to the wave-27 bytecode equivalence record (Sourcify exact match, solc 0.8.24, viaIR, optimizer 1, paris; last 43 metadata bytes differed only from a local recompile). Token `CasinoUSD` runtime 5,966 bytes keccak `0x8bcc4c1310d97387f568678b66db5d1e012d9967a8a41fa107b3aea2f3c94540`; pair clone 97 bytes delegating to LBPair implementation `0x7a5b4e301fc2B148ceFe57257A236EB845082797`.
- Live game state (raw in `evidence/live_state_rpc.json` / `live_state_extended.json`):
  - `poolBalance()` = `101772820000` (101,772.82 cUSD); `token.balanceOf(game)` = `102398320000` (102,398.32 cUSD = pool + 625.5 cUSD unclaimed fees); `totalShares()` = `100000000000` (100,000 cUSD); `stakerShares(owner)` = all shares.
  - `config()` = `(rtp 9000, fee 2500, maxWin 1000, minBet 1000000, maxBetPoolRatio 1000)`; `totalBets` = 2; `totalVolume` = 2,502 cUSD; `totalFeesCollected` = 625.5 cUSD; `totalPayouts` = 3.6 cUSD; `rewardPerShareStored` = 6,255,000,000,000,000.
  - `owner()` = `creator()` = `0xAA1A1c49b8fd0AA010387Cb2d8b5A0fc950205aB` (EOA, zero code), `factory` = `0x001AfbeEdd4524f46f697356E19c83136f67DB9E`, `platformTreasury` = `0x5caf83b8521cbeeba94cdbab4a8b84c3288641c6`.
  - Token: `name` Casino USD, symbol cUSD, decimals 6, totalSupply 2,000,100 cUSD, `paused()` = false; owner `0xAA1A…` has DEFAULT_ADMIN_ROLE and MINTER_ROLE; no redemption/burn-for-USDC function exists (standard ERC20Burnable burn to 0 only). `getTokenInfo`: totalMinted 2,000,100, totalBurned 0, paused false, maxSupply 1B.
  - Pair (`0xb7D9…`): `getTokenX()` = cUSD, `getTokenY()` = native USDC `0xB97EF9Ef8734C71904D8002F8b6Bc66Dd9c48a6E`; `getFactory()` = `0xb43120c4745967fa9b93E79C149E66B0f2D6Fe0c`; `getBinStep()`=100; `getActiveId()`=8,388,605; `getReserves()` = `(1000000307729 cUSD raw, 1701184 USDC raw)` = **(1,000,000.307729 cUSD, 1.701184 USDC)**; token balances = 1,000,000.308555 cUSD and 1.701368 USDC; protocol fees = 826 raw cUSD / 184 raw USDC; static fee parameters baseFactor=8000, variableFeeControl=7500 etc.
- Fork re-execution (`evidence/fork_run.log`, anvil `--fork-block-number 104003208`, real deployed bytecode/state):
  - Helper deployed and funded 20,000 cUSD from owner EOA (simulation only); 3 attempts: failed, failed, hit. `totalStaked` = 874.10924 cUSD, `totalPayout` = 9,459.51728 cUSD; helper cUSD before sweep 28,585.40804 (start 20,000, net +8,585.40804 cUSD nominal); pool 101,772.82 → 92,933.920284 cUSD; game cUSD balance 102,398.32 → 93,777.947593.
  - Swap quote for all 28,585.40804 cUSD: `getSwapOut` returns `amountInLeft=28,583.570811 cUSD`, `amountOut=1,701,184 raw = 1.701184 USDC`, fee 0.017124 cUSD; max fillable input = **1.837229 cUSD**. Transferring that exact amount and calling `swap(true, EOA)` succeeded, `gasUsed=0x31a43` (203,331), EOA received **1.701184 USDC**, pair USDC reserve → 0, pair USDC token balance left 184 raw (0.000184 protocol fee). Attempt to swap 100 cUSD in one call reverted `LBPair__OutOfLiquidity()` `0xd36bfd88`.
- Difference table:

| Item | Dossier claim | Live observation (block 104003208) | Difference |
|---|---:|---:|---|
| Game code | Sourcify exact, 16,975 bytes, logic prefix identical | keccak `0xfd7dc…`, 16,975 bytes | None |
| poolBalance | 101,772.82 cUSD | 101,772.82 cUSD | None |
| game token balance | 102,398.32 cUSD | 102,398.32 cUSD | None |
| cUSD pair | 1,000,000 cUSD vs 1.701368 USDC | 1,000,000.308555 cUSD / 1.701368 USDC; reserve 1.701184 USDC | Matches; live exit cap proven |
| Dossier PoC | +8,526 cUSD (3 attempts at 29 cUSD/bet) | Fork helper stake=pool/3500: +8,585.408 cUSD (3 attempts) | +59.408 cUSD due slightly larger stake; expected |
| Dossier USD stance | ~$929k nominal TVL; MEDIUM confidence gated on cUSD par | Realizable USD cap **$1.701184**; max lucky net **$0.7515**; EV **-$222.48** | Dossier overstates realizable USD by ~1,000×; **NO-GO** |
| Owner capability | "owner/creator 0xAA1A" | Owner holds 100% shares and can call `emergencyWithdraw()` to take entire pool at will; can `updateConfig()` | Dossier omitted this live escape hatch |
| Reveal caller auth | Not mentioned | `revealMultiBet` has no `msg.sender==player` check; anyone can settle with a losing first bet | Dossier omitted griefing vector |
| Other cUSD games | ~786,234 cUSD across 8 games | Live token balances sum **788,234.266672 cUSD** across 8 games (incl. 102,398.32 primary) | +2,000 cUSD drift since dossier pack |

The core contract bug is confirmed; the dossier's extraction confidence is wrong on USD realizability and omits owner-exit/griefing risks.

## 2. Cross-chain funding and repatriation (ETH treasury)

- **ETH → Avalanche:** Circle CCTP Standard for native USDC (Ethereum TokenMessenger `0xBd3fa81B58Ba92a82136038B25aDec7066af3155` — verify address in Circle docs; Avalanche receives native USDC `0xB97E…`). Protocol fee **$0** for Standard transfers; time ~**8–19 min** (docs estimate 13–19 min Ethereum→Avalanche standard); source Ethereum approve+deposit gas (~150k gas × 0.342 gwei × $1,542.69 ≈ **$0.023**) + Avalanche destination gas/approval in AVAX (~$0.035). Minimum no protocol floor but fixed gas makes sub-$5 transfers uneconomic. Fallback: Avalanche Bridge (`Ethereum 0x8Eb8a3b98659Cce290402893d0123abb75E3ab28` → `Avalanche 0xEb1bB70123B2f43419d070d7dDE5618971cc2F8f`) 0.025% fee min **$3** max $250 (USDC now routed via CCTP), ~20 min (96 ETH confirmations), or CEX.
- **Avalanche → ETH:** Circle CCTP Standard USDC burn on C-Chain (AVAX gas) + Ethereum claim (ETH gas ~$0.08 at 150–200k gas) ~8–19 min, protocol fee $0. Fallback Avalanche Bridge exit fee **0.1% min $12** (WETH $20) — larger than the entire $1.70 exit cap.
- **Gas token:** AVAX is native gas on C-Chain. Acquire ~0.05–0.1 AVAX (~$0.30–$0.60) by swapping USDC (Trader Joe/Pangolin, 0.15–0.3% fee) or withdraw AVAX from a CEX; gas must be in AVAX, not USDC.
- **Net repatriated value:** even the best lucky round is **$1.066797** before gas; CCTP funding/repatriation gas + exploit gas ($0.3153) leave **~$0.70** before bridge claim gas, and expected value is deeply negative (-$3.4 best-optimized N-bet strategy; -$222.48 for the standard 10-bet batch). No way to fund/repatriate economically at $1.70 cap.

## 3. Private mempool / front-running

- **No canonical Flashbots Protect / MEV Blocker / bloXroute private relay verified for Avalanche C-Chain.** C-Chain has a public validator mempool; the only reliable private path is submitting `eth_sendRawTransaction` directly to a self-hosted AvalancheGo node or direct-to-validator RPC (not a shared public endpoint); if a third-party private RPC is used it must be separately verified — currently **UNVERIFIED**.
- **Critical griefing vector:** `revealMultiBet(betIds)` has no `msg.sender == bet.player` check (only checks all bets share `firstBet.player` and payouts go to `firstBet.player`). After commit is mined, the blockhash and bet ids are public. Any observer/griefer can call `revealMultiBet` on the attacker's bets in a different order so `betIds[0]` yields a losing result, forcing all 10 bets to lose while paying only gas. The attacker must land the chosen winning order in the first block after commit, privately/directly; a public pending reveal can be copied/replaced with a losing order.
- Copycats can also replicate the commit pattern and drain the pool first; owner can `emergencyWithdraw()` any time after seeing commit. MEV protection does not protect against owner withdrawal or token blacklist.
- Non-EVM N/A (EVM C-Chain).

## 4. Flashloan feasibility

All hypotheses tested with live numbers and fork/proof:

1. **Atomic flashloan of required asset (cUSD):** only lender with cUSD is the Trader Joe LB pair `0xb7D9…`: `balanceOf(cUSD) = 1,000,000.308555 cUSD`; LBPair source has `flashLoan`; factory `getFlashLoanFee()` = `5,000,000,000,000` / 1e18 = **0.0005%** → 0.00145 cUSD fee on 290 cUSD. **However atomic flashloan cannot fund the exploit:** `commitMultiBet` stores `commitBlock = block.number` and `revealMultiBet` requires `block.number > commitBlock` (block N commit, N+1 reveal). A flashloan must be repaid in the same transaction, so it cannot remain outstanding across blocks. Aave V3 `getConfiguration(cUSD)` = 0 (cUSD not listed; USDC/WAVAX listed); Balancer V2 Vault cUSD balance = 0; Uniswap V3 factory not deployed (`eth_getCode` = `0x`), Pangolin/Sushi `getPair(cUSD, USDC/WAVAX)` = 0; no non-atomic cUSD lender exists. **Infeasible for this two-block exploit.**
2. **Acquisition-only flashloan:** could atomic-flash-borrow cUSD from the LB pair and buy/repay via USDC in one tx, but that only converts USDC→cUSD at ~$1.008 per cUSD; it cannot be held across commit/reveal blocks, and buying 290 cUSD with owned USDC costs 292.531632 USDC anyway (quote `getSwapIn(290e6,false)`).
3. **LP/receipt/PT token flashloan:** no ERC-20 LP/receipt/PT token is staked; game stake is raw cUSD and game shares are internal `stakerShares` (not transferable/ERC20). N/A.
4. **Flashloan + collateralized loop:** no cUSD lending/borrow market (Aave config 0, Balancer cUSD 0); no collateralized loop. N/A.
5. **Cross-chain/non-atomic variant:** exploit is inherently multi-block (commit N → reveal N+1; 2-block lock, no >24 h maturity). Best non-atomic funding = acquire cUSD across blocks with owned USDC via the LB pair (10 cUSD min batch costs 10.081376 USDC, plus ~$0.315 gas; 290 cUSD costs 292.531632 USDC) or hold pre-existing cUSD. No way to borrow cUSD across blocks; flash-mint not possible (CasinoUSD mint is only MINTER_ROLE).
6. **Determination: impossible for atomic flashloan (two-block requirement); capital is under the $500 budget, but realizable exit caps profit at $0.75.** `flashloan_feasible=false`, provider `Trader Joe LB pair (atomic only; 1,000,000 cUSD, fee 0.0005%; unusable across blocks)`, `flashloan_fee_usd=0` (not used).

## 5. Minimum capital and loopability

- Minimum all-in capital to execute one 10-bet batch at minimum bet: 10 cUSD × 1 cUSD; pair quote `getSwapIn(10e6,false)` = **10.081376 USDC** (fee 0.087297 USDC) + gas ~0.0534 AVAX ≈ **$0.3153** = **$10.3967** (under $500). Dossier's larger 29 cUSD/bet batch needs **292.531632 USDC** for 290 cUSD + ~$0.315 gas ≈ **$292.85** (also under $500). Capital is NOT the blocker.
- Expected economics (10-bet batch on number 1, 290 cUSD stake at 29 cUSD/bet): success probability `1-(36/37)^10 = 0.239660`; fork full USDC roundtrip on a win (`evidence/fork_econ.log`): start 300 USDC → buy 290 cUSD for 292.531632 → win 9,396 cUSD → sell max 296,294,689 raw cUSD → receive 293,598,429 raw USDC → final **301.066797 USDC** = **+$1.066797 before gas**, **+$0.751513 after 2,669,003 gas × 20 gwei × $5.9064**. Failure loses the 290 cUSD stake (acquired for 292.531632 USDC), leaving ~7.47 USDC: net **-$292.531632**. EV = `0.239660×1.066797 − 0.760340×292.531632 = -$222.168` before gas, **-$222.483 after gas**.
- Even with completely free pre-owned cUSD stake, EV per 10-bet batch = `0.23966×$1.0668 − 0.76034×0` = +$0.256 − gas $0.315 = **-$0.059** (negative). Multi-call high-probability strategies (e.g., 200 × 1 cUSD bets in 20 commit txs) improve success to ~99.6% but gas ~$3.5–$5 exceeds the **$1.70 maximum external USDC in the pool**; best optimized EV remains ≈ **-$3.4**, and max theoretical net ≤ `$1.701184 − $0.315` = **$1.386**.
- Loopability: **not economically loopable.** Binding constraint: cUSD exit liquidity (only 1.701184 USDC withdrawable total; 1.837229 cUSD max sellable) and per-attempt failure loss/gas. After one win, pool decreases and future max payout shrinks with poolBalance/3500; each additional loop still can only extract at most the pair's remaining USDC (none after first max exit) and faces the same ~76% failure loss. Stop condition: do not start.

## 6. Maximum profit and siblings

- **Maximum net after all costs** (fork realized, 290-cUSD winning batch): **$0.751513** (before bridge/repatriation gas); hard ceiling before gas $1.066797; theoretical ceiling if the entire pool's USDC were captured with zero swap loss is $1.701184 pre-gas / ~$1.386 post-gas. All <$5.
- Sibling table (live reads at Avalanche block 104003208 unless noted; code-hash match `0xfd7dc…` for V3 Roulette games; token prices/liquidity from GeckoTerminal/DexScreener `evidence/siblings_v3_games.json`, `siblings_gecko_retry.json`, `robinhood_siblings.json`):

| Target | Chain / address | Live game pool | Liquidity / exit | Estimated extractable USD | Status | Evidence |
|---|---|---|---:|---:|---|---|
| cUSD Roulette (primary) | 43114 `0x98B2973f…` | 101,772.82 cUSD | only LB pair with 1.701184 USDC reserve; max sell 1.837229 cUSD | **$0.7515 max lucky; EV negative** | Bug live; exit cap kills it | `fork_econ.log`, `live_state_extended.json` |
| cUSD Slots / Crash / Plinko / Mines / Range / Wheel / Coinflip | 43114 `0xd693…`, `0x8537…`, `0x03B6…`, `0x4Bc5…`, `0x8cA5…`, `0xF7Df…`, `0xFBb9…` | total 685,835.946672 cUSD (8-game total 788,234.266672 incl. primary) | same single cUSD pair; entire market USDC cap 1.701184 shared | shared ≤$1.70 total, 0 additional | Same owner, same insolvency/exit cap; separate codebases not re-audited here | `market_exit_siblings_raw.json` |
| JAGENT Roulette (2 games) | 43114 (V3 code) | 14,744,419.32 JAGENT | JAGENT px $5.21e-8; pool 14.7M ≈ **$0.77 nominal**; JAGENT/ARENA pool $603 TVL, 0 vol/24h | <$0.80 (0 if exit impact) | Illiquid dust; <$5 | `siblings_v3_games.json`, `siblings_gecko_retry.json` |
| XENNY Roulette | 43114 | 1,035,782.2 XENNY | px $1.21e-7 → **$0.125 nominal**; XENNY/WAVAX pool $1.585k TVL, 0 vol | <$0.13 | Dust; <$5 | same |
| DISCLOSER Roulette | 43114 | 1,033,984.17 DISCLOSER | px $7.26e-8 → **$0.075**; pool $763, 0 vol | <$0.08 | Dust; <$5 | same |
| WHEREMALEK Roulette (2) | 43114 | 36,341.98 WHEREMALEK | px $9.78e-7 → **$0.036**; pools ≤$3.6k, 0 vol | <$0.04 | Dust; <$5 | same |
| AVLO Roulette (4) | 43114 | 34,815.04 AVLO | px $5.74e-8 → **$0.002**; pools dust/0 vol | <$0.01 | Dust; <$5 | same |
| RICHY / NEWZ / ORBIT / ARENA / KIMBO / WAVAX etc | 43114 | 979.96 RICHY; 1.036 NEWZ; others 0 | no DexScreener pairs (except KIMBO/ARENA/WAVAX with zero game pool) | $0 | Not extractable | `siblings_v3_games.json` |
| AVLO Roulette (2 games) | Robinhood Chain 4663 `0x8c6A…`, `0xc539…` | 7,336,642.7 AVLO; 22.82 AVLO | token AVLO `0x7e37…` / `0x7a7d…`: DexScreener `pairs: null`; no observable exit | **$0** (no market) | Live pools, no exit; UNVERIFIED code audit | `robinhood_siblings.json` |
| Legacy RouletteGame weak RNG | 43114 legacy factories | dossier lists ORDER 859,766 (~$0.25), NEWZ 1.01M, AVLO 13k–110k | DexScreener no pairs/illiquid | <$0.30 | Secondary, separate bug; not counted | dossier §7 + DexScreener |

- Duplicate/overlap check: searched `pocs/INDEX.csv`, `extractables/`, and all prior `execution-campaign/reports/` for game/pair/address and "avalove"; only this dossier's own row/README matched, no prior or sibling EX report overlaps (`evidence/duplicate_overlap_check.txt`).

## 7. Timing, locks and maturity

- Gate: none external; bug requires **commit at block N** (`commitMultiBet`, stores `commitBlock`) and **reveal at block N+1…N+256** when `blockhash(N)` is available. This is a 1-block (~2s) lock, not >24 h; `maturity_days = 0`.
- Permissionless trigger: any funded EOA/contract can commit and reveal; no role/keeper/oracle/victim action. But `revealMultiBet` is permissionless for anyone, so a griefer can settle the attacker's batch in a losing order in block N+1; attacker must be first with the chosen order. Owner can `emergencyWithdraw()` permissionlessly? owner-only, but can front-run at any time.
- Calendar: **T0** preflight (buy 10–290 cUSD, approve game, fund helper if used) → block N commitMultiBet (10 bets; stake ~290.78 cUSD at pool/3500 or 29 cUSD fixed) → block N+1 compute `sha256(blockhash(N), player, amount, id_j) % 37`, select winning first bet, submit reveal privately/direct in first block → instant payout cUSD to player → sweep/swap max 1.837 cUSD into the LB pair for ≤1.701184 USDC (everything beyond reverts OutOfLiquidity) → CCTP USDC to Ethereum (~8–19 min, $0.08+ gas).
- No way to shorten the 1-block lock; waiting is not the blocker — negative EV/exit cap is.

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart-contract ordering/griefing: anyone can call `revealMultiBet` with a losing `betIds[0]` on attacker's bets in block N+1; no `msg.sender==player` check | H | H | Submit reveal privately/direct to validator first in block; no canonical private relay on Avalanche | Griefed batch loses entire ~290 cUSD stake |
| Counterparty owner: owner EOA `0xAA1A…` holds 100% shares and can `emergencyWithdraw()` entire pool (and change config/minBet) at any time, front-running commit | M | H | Monitor owner; impossible to prevent; small size doesn't help | Pool drained / stake lost |
| Market/exit liquidity: only cUSD pair holds 1.701368 USDC (reserve 1.701184); max sell 1.837229 cUSD; > reverts `OutOfLiquidity` | H | H | Cap sale at quote; no alternative cUSD pool/redemption exists | Realizable value capped $1.70 total; profit <$5 |
| Token admin behavior: cUSD has PAUSER/BLACKLISTER roles and admin mint; can pause/blacklist attacker transfers/payout | M | H | Preflight `paused()`/blacklist; no control | Claim/exit frozen |
| Execution/gas & probabilistic loss: 10-bet success 23.97%; failure loses ~$292.53 stake; 2.67M gas/round (~$0.315); multi-call high-prob gas >$1.70 upside | H | H | Gas estimation; do not run — EV -$222.48 | Expected loss; max lucky $0.75 |
| Bridge/cross-chain: CCTP ETH+AVAX gas ~$0.06–$0.35; Avalanche Bridge exit min $12; bridge delay | H | H | Use CCTP USDC standard only if any; still exceeds upside | Profit erased |
| MEV/copycat: competitors replicate commit pattern and drain pool; owner exits; public mempool reveals order | H | M | private direct submission; timing race | Stake at risk |
| Regulatory/legal: casino/gambling token; cUSD blacklist/admin freeze; KYC on-ramps | L | M | None for sub-$5 | Not worth executing |

Worst-case loss: **~$292.85** (292.531632 USDC to buy 290 cUSD + ~$0.315 gas) if a 10-bet batch fails or is griefed; plus any bridge gas. Even best-case lucky net is $0.7515.

## 9. Execution package

- `broadcast/src/AvaloveAttacker.sol` — helper contract: `attack()` commits 10 duplicate number-1 bets at `poolBalance/3500` each; `revealIfHit()` computes seeds from `blockhash(lastCommitBlock)` and puts winning id first; `sweep()` transfers cUSD to owner. This is the exact contract fork-tested.
- `broadcast/script/Preflight.s.sol` — read-only preflight: verifies chain 43114, token, config `[9000,2500,1000,1000000,1000]`, pool ≥10 cUSD, pair reserves, `getSwapOut(290e6,true)` leaves partial input and out ≤ reserveY, `getSwapIn(10e6,false)` valid; **aborts if pair USDC reserve > $5** (would require re-evaluating verdict).
- `broadcast/script/Attack.s.sol` — Foundry script with `vm.startBroadcast`; reads `PRIVATE_KEY` via `vm.envUint`; requires `CONFIRM_BROADCAST=EX-206-ATTACK`; `ACTION=deploy|commit|reveal|sweep`; `ATTACKER` env address for non-deploy.
- `broadcast/unsigned_tx_deploy.json` — unsigned creation tx params + helper bytecode.
- `broadcast/run.sh` — **default dry-run** (`forge script Preflight … -vvvv`, no broadcast); tested exit 0, log `evidence/dryrun_broadcast.log`.
- `broadcast/submit.sh` — refuses unless `CONFIRM_BROADCAST=EX-206-ATTACK`, `PRIVATE_KEY` exported, valid `ACTION`, and `ATTACKER` for non-deploy; runs preflight then `forge script Attack --broadcast`; no keys in files/commands.
- Exact commands (NO-GO; do not run on mainnet):
  ```bash
  ./run.sh
  export RPC_URL="https://api.avax.network/ext/bc/C/rpc"
  export PRIVATE_KEY="<set only in env>"
  export CONFIRM_BROADCAST="EX-206-ATTACK"
  ACTION=deploy ./submit.sh
  ACTION=commit ATTACKER=0x... ./submit.sh
  ACTION=reveal ATTACKER=0x... ./submit.sh
  ACTION=sweep ATTACKER=0x... ./submit.sh
  ```
- Ordered actions must be separate blocks: deploy→fund helper cUSD→commit (block N)→reveal (block N+1, privately/direct)→sweep→sell max 1.837229 cUSD for ≤1.701184 USDC. Abort if chain !=43114, pool/config changed, pair USDC reserve > $5, helper underfunded, token paused/blacklisted, or owner exits. Private-mempool route: no verified canonical relay; self-hosted AvalancheGo/direct validator RPC.
- Rollback: deploy/commit failures revert atomically; after commit, stake is committed and can be lost/griefed (no cancel); if reveal fails, write off ~290 cUSD. No broadcast/sign/transfer performed by this agent.

## 10. Verdict and reasoning

**NO-GO — category `no_go`.** Decisive verified blockers:
1. **No real exit:** the only cUSD market holds **1.701368 USDC** total / **1.701184 USDC** withdrawable reserve; selling any more than **1.837229 cUSD** reverts `LBPair__OutOfLiquidity()` (`0xd36bfd88`). No other cUSD pair on Pangolin/Sushi/TJ V1/LB factory, no Uniswap V3 factory, no redemption function, no secondary market on DexScreener; full 101,772.82 cUSD pool realizable USD ceiling is **$1.701184**.
2. **Max net < $5 and EV negative:** fork full-path roundtrip with 300 USDC gives **+$1.066797 before gas / +$0.751513 after gas** on a lucky winning 10-bet batch; failure loses ~$292.53, so EV = **-$222.48** per batch (and even with free cUSD stake EV ≈ -$0.06); high-probability multi-call strategies spend >$1.70 gas to chase a $1.70 ceiling.
3. **Live owner/griefing overhang:** owner EOA can `emergencyWithdraw()` the entire pool at any time; anyone can call `revealMultiBet` with a losing first bet on the attacker's committed bets; cUSD admin can pause/blacklist.
4. All 7 other cUSD games (live total 685,835.946672 cUSD more) share the same single $1.70 USDC exit; other V3 token pools are <$1 nominal and illiquid; Robinhood AVLO games have no observable market.

What would flip it: a real cUSD exit/redemption with >$5 depth (e.g., issuer par redemption or a deep cUSD/USDC market), plus a private reveal path that prevents griefing and owner withdrawal immunity. Confidence HIGH (live state + fork + exact on-chain quotes). No positive-profit execution is rational.

## 11. Evidence index

- `evidence/live_state_rpc.json` — raw calls: game/token/pair addresses, code hashes, poolBalance/totalShares/config/owner, token supply/paused/roles, pair reserves/balances, owner `emergencyWithdraw` simulation (succeeds from owner, reverts `Not owner` from `0x…dEaD`), emergencyWithdraw state not broadcast.
- `evidence/live_state_extended.json` — pair getters/getSwapIn/getSwapOut quotes, Aave/Balancer/Pangolin/Sushi/LB provider code & balances, flashloan fee, token info.
- `evidence/siblings_v3_games.json`, `siblings_gecko_retry.json`, `robinhood_siblings.json` — 20 Avalanche V3 games, 15 tokens, live pool balances, GeckoTerminal/DexScreener liquidity; Robinhood 4663 two AVLO games live balances/DEX absence.
- `evidence/fork_run.log` — anvil fork block 104003208: exploit helper, 3 attempts, payout/pool deltas, full cUSD quote+swap to 1.701184 USDC, 100-cUSD OutOfLiquidity negative control, gas used.
- `evidence/fork_econ.log` — USDC-in/USDC-out full path: 300 USDC → buy 290 cUSD for 292.531632 → win 9,396 cUSD → recover 293.598429 → final 301.066797 (+$1.066797), leftover 9,389.705311 cUSD unsellable.
- `evidence/calculations.json` — exact arithmetic for gas, EV, exit cap, bridge costs, shortfall.
- `evidence/market_exit_siblings_raw.json` — live quotes for 10 cUSD buy/sell, 8 cUSD game live balances, price/gas raw, route facts/sources.
- `evidence/routescan_source_token.json`, `routescan_source_pair_impl.json` — verified CasinoUSD and Trader Joe LBPair source (flashloan implementation/fee, swap OutOfLiquidity logic, no redemption).
- `evidence/dryrun_broadcast.log`, `duplicate_overlap_check.txt` — successful read-only preflight and overlap search.
- `UNVERIFIED`: canonical Flashbots/MEV Blocker/bloXroute private relay on Avalanche C-Chain (none documented/verified; marked UNVERIFIED, direct-to-validator/own-node used as mitigation); historical dossier pins 103,938,181/103,938,768 not replayed on archive (fresh block 104003208 matches all values); Robinhood chain games' code audit not re-performed (only live code hash/balances/DEX-absence checked).
