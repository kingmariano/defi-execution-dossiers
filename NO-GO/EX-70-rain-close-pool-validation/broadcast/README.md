# EX-70 — Rain `closePool(uint256)` invalid winner / early close — Arbitrum One broadcast package

**Verdict: NO-GO · category `no_go` · Arbitrum One (chainId 42161) · pinned block `535522070`**
**DO NOT broadcast for profit.** The bug is live and fork-reproducible, but every one of the 53 vulnerable non-AI pools has its **pool owner as an existing voter**; any owner/voter can call `openDispute()` inside the 2-hour `DISPUTE_WINDOW`, after which the attacker gets 0 and loses the bond (fork: `-10 USDT` on 0x729b, **`-56,202.0775 RAIN` (~$93.4)** on big RAIN pool, `-13 USDT` on live pool). Best single target is `$4.46` gross (below `$5`); combining 10 pools reaches `~$8.18` only if every owner stays silent. Package is complete for verification/reproduction and guarded against accidental broadcast.

## Package target set (optimal 10-pool under-$500 set)
- **9 ended pools (invalid winner 999):**
  - v1 current USDT (7): `0x729bF9bcf0ef11dF5C33a3597A58BCDc270bD2C7`, `0xA7e262C2951A04BaD026F404aacce7c3ea0E25D0`, `0x55f6f5C74EBfd2b97CDC34DF8DE6613F43B25bd5`, `0x4038233aF33e3967f98DbB9e2f0284918029fBC6`, `0x748458aE0e6f18aB5938EeBf71e430045bDC8914`, `0x37FCb3eAC003da322F78A819e7Ef37b2eCEfaA32`, `0x02d233e1d20e6cAbcba330e4c72De6ee4382aE43` (10 USDT bond each)
  - v2 earlier2 USDT: `0x5969e2ae7aFBb090c3ac891f67C8A6546dA62251` (100 USDT bond)
  - v2 earlier2 big RAIN: `0x373294BC2f56e495714C19C4E94e28dD7b89df66` (56,202.0775 RAIN bond, ~$93.4)
- **1 live pool (early close with valid winner 3 + 3 USDT option-3 votes):** `0x0000ee6167936E03B58d80D2F4a3A5B6EEC86f6f` (10 USDT bond + 3 USDT votes)
- **Capital needed:** `183 USDT` (70+100+10 bonds + 3 live votes) + `56,202.077502644738819929 RAIN` (~94.3158 USDT to buy). Total min all-in ~`$277.82` (fits `$500`); total parallel bond need for all 52 ended pools is `3,790 USDT + 186,527.81 RAIN` (~`$4,100`), so only a subset fits.
- **Excluded:** `0x64c78a44dCFeB47B408934C4430B681e84994F98` (v1 earlier, 20 USDT bond, measured 0 fee to proposer); 35 v2-earlier USDT pools (100 USDT bond for 0.03 USDT fee each); other RAIN pools (bond cost > fee).

## Files
- `src/RainExecutor.sol` — batch executor: `closeInvalid(address[])` calls `closePool(999)` (missing `1..numberOfOptions` validation), `closeLive(pool,3,3e6)` calls `enterOption(3,3e6)` then `closePool(3)`, `claimAll(address[])` calls `claim()` after `DISPUTE_WINDOW`, `sweep(address[])` returns USDT/RAIN/ETH to beneficiary. Beneficiary = deploying EOA only.
- `script/Exploit.s.sol` — Forge script with two guarded broadcast stages and a full dry-run simulation. `DRY_RUN=true` (default) simulates close → `vm.warp(7202)` → claim → sweep on a fork with local `deal`/`vm.prank` (no key, no broadcast). `DRY_RUN=false` requires `PRIVATE_KEY`, `EX70_STAGE=close|claim`, and for claim `EX70_EXECUTOR`.
- `run.sh` — chain-id 42161 check, preflight (`poolFinalized()==false` on live/bigRain/0x729b, target pools ended), dry-run default, `CONFIRM_BROADCAST=YES_BROADCAST_EX-70` + `PRIVATE_KEY` gate for `--broadcast-close` / `--broadcast-claim`.
- `foundry.toml` — solc 0.8.26, `libs=["lib"]` (vendored forge-std, not listed in verdict files; not needed for address/key security).
- `lib/forge-std/` — vendored test/script helpers (`Script`, `StdCheats`, `console2`).

## Addresses (Arbitrum One, chainId 42161, pinned block 535522070, ts 1797901879 = 2026-12-22T01:11:19Z)
| Role | Address |
|---|---|
| USDT (native Arbitrum USDT, 6 decimals) | `0xFd086bC7CD5C481DCC9C85ebE478A1C0b69FCbb9` |
| RAIN (18 decimals) | `0x25118290e6A5f4139381D072181157035864099d` |
| Live non-AI pool (v1 current, end 1863561600) | `0x0000ee6167936E03B58d80D2F4a3A5B6EEC86f6f` |
| Big RAIN ended pool (v2 earlier2) | `0x373294BC2f56e495714C19C4E94e28dD7b89df66` |
| 0x729b ended USDT pool (v1 current) | `0x729bF9bcf0ef11dF5C33a3597A58BCDc270bD2C7` |
| Vulnerable facets | v1 current `0x11525B5a7029c31663d0F730dd4e0feC7eA9a62c` (hash `0x3606b7…85c1`); v2 current `0x50B53163686f760427BE67b212003dCC023f6b3C` (hash `0x5c0ba2…ac33`); v2 earlier `0x61b09c9ea08575f91fff6de32bf3579dff05d572` / `0x17182c0b525bc94d45f8d1a8f425ae2cf45a90f9` (hash `0x16db23…5bef`); v1 earlier `0xfcc85893f66adf3657b7ffdd6ce034bb6cf23763` (hash `0xc583c6…1898`) |
| Claim facets | v1 `0x9603561F8c3CD24b34BDA135fCBf4A8f2D3E73dC`; v2 `0xabF0E9DBa8C8eC99a8e4f7c9C3E24fE1C8F99d11` |
| Dispute facet (v2/newer) | `0xda29a919af3d84d3b8b8f5f7421b77bf11b55399` |
| Uniswap V3 USDT/RAIN 0.3% pool (deepest RAIN liquidity) | `0x12A46B5De0C34ade7eEE54a2c3310001b303A20e` |
| Uniswap V3 WETH/USDT 0.05% pool | `0x641C00A822e8b671738d32a431a4fb6074e5c79d` |
| Uniswap V3 Quoter (old) | `0xb27308f9F90D607463bb33eA1BeBb41C27CE5AB6` |
| Arbitrum official bridge (L1 gateway router) | `0x4Dbd4fc535AcC7B0b4d6E6eA0a563E2C8cE7f0E9` |
| Explorer | `https://arbiscan.io/address/0x0000ee6167936E03B58d80D2F4a3A5B6EEC86f6f` |
| Dispute-example pools | `0x729b…d2c7`; `0x373294…df66` |

## Env vars (names only; never store secret values in files)
- `RPC_URL` — Arbitrum One RPC (dry-run default `https://arbitrum.gateway.tenderly.co`; archive state needed for pin; for broadcast use own/trusted RPC or sequencer path).
- `PIN_BLOCK` — optional dry-run fork pin (default `535522070`).
- `PRIVATE_KEY` — broadcast only; read inside Forge from env; never echo/commit.
- `CONFIRM_BROADCAST` — must equal `YES_BROADCAST_EX-70` for any broadcast stage.
- `EX70_STAGE` — `close` or `claim` (set by run.sh from `--broadcast-close|--broadcast-claim`).
- `EX70_EXECUTOR` — deployed `RainExecutor` address, required for `--broadcast-claim`.
- `EX70_USDT_IN`, `EX70_RAIN_IN` — optional overrides for tokens pulled from sender at close (defaults `183000000` raw USDT and `56202077502644738819929` raw RAIN; for live use `EX70_RAIN_IN=57000000000000000000000` (57,000 RAIN) buffer if bond quote drifts).
- `DRY_RUN` — internal (`true` dry-run default).

## Commands (copy-pasteable)
Dry-run (default, simulation only, no key):
```bash
cd execution-campaign/reports/EX-70-rain-close-pool-validation/broadcast
export RPC_URL="https://arbitrum.gateway.tenderly.co"
./run.sh --dry-run
```
Direct forge equivalent:
```bash
DRY_RUN=true forge script script/Exploit.s.sol:ExploitScript \
  --fork-url "$RPC_URL" --fork-block-number 535522070 -vv
```
Expected dry-run output (verified 2026-12-22T01:55Z):
- Preflight: `chain=42161 live=0x0000ee…86f6f bigRain=0x373294…df66 0x729b=0x729b…d2c7 finalized=false ok`
- Logs: `dry_run_sim_sender 0xe321bD63CDE8Ea046b382f82964575f2A5586474`; `dry_run_executor 0x…`;
  - `dry_run_usdt_final 189542010` (189.542010 USDT; initial dealt 183 USDT → **profit 6,542,010 raw = 6.542010 USDT**);
  - `dry_run_rain_final 58794522721858627574929` (58,794.522721858627574929 RAIN; bond 56,202.0775 RAIN → **profit 2,592.445219213888755 RAIN**);
  - `dry_run_usdt_profit 6542010`, `dry_run_rain_profit 2592445219213888755000`.
- Forge prints `Script ran successfully` and `no transaction signed or broadcast`; no key.

Broadcast — **NO-GO; only for verification with explicit acceptance of bond-loss risk**:
```bash
cd execution-campaign/reports/EX-70-rain-close-pool-validation/broadcast
export RPC_URL="<Arbitrum One RPC>"
export PRIVATE_KEY="<loaded from secret manager; never echo>"
export CONFIRM_BROADCAST=YES_BROADCAST_EX-70
# Acquire 183 USDT + >=56,202.0775 RAIN (57,000 RAIN buffer recommended) in the sender EOA first.
./run.sh --broadcast-close
# wait > DISPUTE_WINDOW (7202 s; 2 hours) with no dispute; record EX70_EXECUTOR printed by script
export EX70_EXECUTOR="0x<executor printed above>"
./run.sh --broadcast-claim
```
Explorer links:
- `https://arbiscan.io/address/0x0000ee6167936E03B58d80D2F4a3A5B6EEC86f6f`
- `https://arbiscan.io/address/0x373294BC2f56e495714C19C4E94e28dD7b89df66`
- `https://arbiscan.io/address/0x729bF9bcf0ef11dF5C33a3597A58BCDc270bD2C7`
- Executor address printed as `EX70_EXECUTOR` in `--broadcast-close` logs.

## Abort conditions (run.sh + script)
- Chain id != `42161`; any of live/bigRain/0x729b already `poolFinalized()==true`; target ended pool `resolverIsAI()==true` or not ended; live pool state changed (`allFunds != 10,000,000` or `endTime <= now` or `resolverIsAI`).
- `0x729b allFunds != 397,649,998`; `0x5969 allFunds != 198,000,000`; big RAIN `allFunds != 864,148,406,404,629,585,000,000`.
- Sender USDT < `EX70_USDT_IN` or RAIN < `EX70_RAIN_IN`; `EX70_RAIN_IN < 56,202,077,502,644,738,819,929`; `CONFIRM_BROADCAST` or `PRIVATE_KEY` missing; `EX70_EXECUTOR` missing/no code for claim; claim attempted before 7202 s (reverts `DisputeWindowNotEnded`).
- If any owner/voter calls `openDispute()` before claim: DO NOT claim expecting profit; bond is lost to dispute resolver (`ResolutionProposerRefund` not paid); claim would yield 0 to attacker and revert/0 reward. `tooEarly()` is resolver-only.

## Token acquisition / cross-chain routes (ETH treasury)
- **ETH → Arbitrum:** Relay intents `0.20 ETH` → `0.199885891733153531 ETH` on Arbitrum; relayer fee `0.000114108266846469 ETH` (~$0.169), source gas `0.000004081380436096 ETH` (~$0.006), ETA ~1 min (`evidence/bridge_quotes.json`). Fallback official Arbitrum bridge via `L1GatewayRouter 0x4Dbd4fc535AcC7B0b4d6E6eA0a563E2C8cE7f0E9` (L1 gas only, ~10-15 min; no bridge fee); CEX fallback KYC/withdrawal min. Gas token = ETH native on Arbitrum (funded in same transfer; keep ~`0.0005 ETH` for close+claim gas).
- **Acquire USDT:** swap WETH→USDT on Uniswap V3 0.05% pool `0x641C...c79d` (live quote `0.199386 WETH → 294.789902 USDT` at pin; 0.05% fee + minimal impact). Need 183 USDT for bonds/votes + 94.3158 USDT to buy RAIN bond = 277.32 USDT.
- **Acquire RAIN:** swap USDT→RAIN on Uniswap V3 0.3% pool `0x12A46...A20e` ($49.6k live liquidity); live quote: ~`94.3158 USDT` buys `56,202.0775 RAIN` (`190 USDT → 112,598.19 RAIN`; `94 USDT → 56,014.92`, `94.5 → 56,311.25`). RAIN is also on WETH 1% pool (`0xD130...`) but USDT route is better; RAIN 18 decimals.
- **Arbitrum → ETH:** after claims, sell all RAIN (bond + profit, ~58,794.52 RAIN) for ~`96.991408 USDT` on `0x12A46...A20e`; combine with USDT (total ~304.009 USDT), swap to WETH on `0x641C...c79d` (~0.205358 WETH) and unwrap; Relay `~0.2055 ETH` → `~0.2054 ETH` on Ethereum (relayer ~`0.0001206 ETH` + gas `0.000000721 ETH`, ETA ~3 min). Fallback official Arbitrum withdrawal via L1GatewayRouter/Outbox (7-day challenge, L1 prove/finalize gas; not primary) or CEX.
- **Net:** gross best-case `9.217618 USDT`; gas ~`$0.32`; DEX ~`$0.38`; bridge round-trip ~`$0.35`; **net best-case ~`$8.18` only if all 10 owners stay silent; expected/risk-adjusted is negative** (~`-$5` at 5% per-pool dispute probability; any single dispute loses 10–100 USDT or 56,202 RAIN).

## Private mempool / ordering
- **Arbitrum One has no public mempool** (sequencer-private queue; docs: transactions never gossiped, ordering by Priority Gas Auction since 2026-09-23; Timeboost express lane decommissioned). No canonical Flashbots-Protect/MEV-Blocker relay on Arbitrum. Submit via trusted RPC `https://arb1.arbitrum.io/rpc`, your own node, or direct sequencer endpoint `https://arb1-sequencer.arbitrum.io/rpc` (accepts only `eth_sendRawTransaction` / `eth_sendRawTransactionConditional`) with an appropriate priority fee. Batch close in one tx and claim in one tx; do not use public Ethereum mempool.
- **Copycat/front-run:** `closePool(999)` is permissionless and visible once sequenced; a competing bot could close one of the same pools first (taking the fee) or race `close` before you; use direct sequencer submission, preflight freshly, and expect no protection from public pending pools (none exist). The 2-hour dispute window is the dominant risk, not MEV.

## Rollback / exit
- **Close phase:** batch tx is atomic per `closeInvalid`/`closeLive` call; if a pool reverts, whole `closeInvalid` tx reverts (deploy/token transfer txs may have landed; executor holds tokens if close reverted — recover via a separate sweep? `sweep` only beneficiary and requires code; if executor deployed and holds tokens, beneficiary can call `sweep([USDT,RAIN])` via a recovery call/script; otherwise no funds lost except gas). If some pools closed and tx reverted? EVM atomic: none of that call's closes land; earlier separate deploy/transfer txs remain, tokens in executor.
- **Claim phase:** after 2h, `claimAll` is atomic; if any pool was disputed, its `claim` may pay 0/revert; if the batch reverts, call claim per pool or exclude disputed pool. Attacker loses bond on disputed pool (`10 USDT`, `100 USDT`, or `56,202 RAIN`) and may still claim undisputed pools; damage bounded to bonds already escrowed.
- **No recovery of a disputed bond** (transferred to dispute resolver); `tooEarly()` only callable by resolver. If owner does not dispute, claim returns bond + 0.3% fees; then sweep and repatriate.
