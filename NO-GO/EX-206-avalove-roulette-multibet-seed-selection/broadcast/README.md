# EX-206 AvaLove — broadcast package (NO-GO)

**Do not broadcast for profit.** At pinned block **104,003,208** the game holds a large nominal cUSD pool (101,772.82 cUSD) but the only cUSD market (**Trader Joe LB pair `0xb7D9cf2Fe9f21aB6bc9DA51399b6eeaB40462366`**) holds only **1.701368 USDC** (withdrawable reserve 1.701184 USDC). The entire cUSD pool therefore has a realizable USD ceiling of **$1.701184**. Fork execution shows a winning 10-bet round yields **+$1.066797** before gas and **+$0.751513** after ~2.67M gas at 20 gwei — and the expected value of attempting is **-$222.48** for a 290 cUSD batch (76% failure loses ~$292.53 of acquired cUSD). This package exists for auditability/reproduction only.

## Addresses / chain
- Chain: **Avalanche C-Chain**, chain id **43114**.
- Game: `0x98B2973f55E1a47BF9722C71aC0E8C24FDa1844F` (RouletteGameV3, cUSD Roulette), factory `0x001AfbeEdd4524f46f697356E19c83136f67DB9E`.
- Token: `0xBbdE1692Bce2D1D2e02DdDD8AeCebD21D1CaEF9C` (CasinoUSD, 6 decimals).
- Only exit pool: `0xb7D9cf2Fe9f21aB6bc9DA51399b6eeaB40462366` (Trader Joe LB, tokenX=cUSD, tokenY=native USDC `0xB97EF9Ef8734C71904D8002F8b6Bc66Dd9c48a6E`).
- Owner/creator (EOA, can `emergencyWithdraw()` entire pool): `0xAA1A1c49b8fd0AA010387Cb2d8b5A0fc950205aB`.
- Explorer: https://snowtrace.io/address/0x98B2973f55E1a47BF9722C71aC0E8C24FDa1844F (tx: `https://snowtrace.io/tx/<hash>`).

## Files
- `src/AvaloveAttacker.sol` — helper contract: `attack()` commits 10 identical number-1 bets at `poolBalance/3500` each; `revealIfHit()` computes `sha256(blockhash, player, stake, betId[j]) % 37` for each id and calls `revealMultiBet` with the winning id first; `sweep()` transfers cUSD to owner.
- `script/Preflight.s.sol` — read-only validation of chain/config/pair reserves/quote; **default dry-run**.
- `script/Attack.s.sol` — Foundry script with `vm.startBroadcast`, reads `PRIVATE_KEY` via env and requires `CONFIRM_BROADCAST=EX-206-ATTACK`; `ACTION=deploy|commit|reveal|sweep`.
- `unsigned_tx_deploy.json` — unsigned deployment tx params (bytecode included).
- `run.sh` / `submit.sh` — guarded wrappers (dry-run default; broadcast requires env confirmation).
- `foundry.toml` — solc 0.8.24, `evm_version = "paris"`.

## Commands
```bash
# Dry-run / read-only preflight (no key, no broadcast)
./run.sh

# Guarded sequence (only if you explicitly want to reproduce; NO-GO):
export RPC_URL="https://api.avax.network/ext/bc/C/rpc"
export PRIVATE_KEY="<key in env only>"
export CONFIRM_BROADCAST="EX-206-ATTACK"
# 1) deploy helper
ACTION=deploy ./submit.sh    # record deployed address as ATTACKER
# 2) fund helper with cUSD (buy via pair or transfer), then commit at block N
ACTION=commit ATTACKER=0xDeployed... ./submit.sh
# 3) reveal in block N+1..N+256 (run immediately; anyone can grief by submitting a losing order)
ACTION=reveal ATTACKER=0xDeployed... ./submit.sh
# 4) sweep cUSD to EOA
ACTION=sweep ATTACKER=0xDeployed... ./submit.sh
```
The helper must hold enough cUSD: each commit stakes 10 × `poolBalance/3500` (≈290.78 cUSD at pinned pool 101,772.82). Do not use a public mempool for reveal; see below. `PRIVATE_KEY` is read via `vm.envUint` and never printed/written.

## Expected fork result (block 104,003,208, `evidence/fork_run.log`)
- 3 attempts: 2 failed, 1 hit; `totalStaked=874.10924 cUSD`, `totalPayout=9,459.51728 cUSD`; helper cUSD +8,585.40804 cUSD nominal.
- Whole 28,585.40804 cUSD balance swap quote: `getSwapOut` returns `amountInLeft=28,583.570811 cUSD`, `amountOut=1,701,184 USDC raw (1.701184 USDC)`, max sellable input = `1.837229 cUSD`.
- Actual swap of 1.837229 cUSD → **1.701184 USDC**; pair USDC reserve goes to 0 (retains only 0.000184 USDC protocol fee); swapping 100 cUSD reverts `LBPair__OutOfLiquidity()` (`0xd36bfd88`).
- Full USDC-in/USDC-out path with 300 starting USDC (`evidence/fork_econ.log`): buy 290 cUSD for 292.531632 USDC → win 9,396 cUSD → max sale recovers 293.598429 USDC → final 301.066797 USDC → **net +$1.066797 before gas**; leaving 9,389.705311 cUSD unsellable.
- Gas: commit 10 bets 1,486,057 + winning reveal 1,182,946 = 2,669,003 gas; at live 20 gwei and AVAX $5.9064 = **$0.315284** → lucky round net **$0.751513**. Maximum possible net is <$1.39 even if all pool USDC captured with zero swap slippage.

## Abort / preflight conditions
- Chain id != 43114; pool < 10 cUSD; config changed from `[9000,2500,1000,1000000,1000]`; pair reserves changed so USDC reserve > $5 (re-run economics); token paused/blacklisted; game owner calls `emergencyWithdraw()` (takes entire pool) or `updateConfig()` (can raise `minBet`, change RTP) before/after commit.
- Missing/zero cUSD funding in helper causes `safeTransferFrom` revert.
- Reveal must occur after commit block (`block.number > commitBlock`) within 256 blocks (`blockhash` non-zero); if reveal misses/griefed, all 290 cUSD stake is lost (bets can be settled by anyone with a losing first-bet order).

## Private mempool / ordering
- No canonical Flashbots Protect / MEV Blocker / bloXroute private relay verified for Avalanche C-Chain. C-Chain has a public validator mempool; safest route is a self-hosted AvalancheGo node or direct submission to a trusted validator RPC (`eth_sendRawTransaction`), not a public shared RPC.
- **Griefing risk:** after commit is mined, blockhash and all bet data are public. Anyone can call `revealMultiBet` on the attacker's bets with a losing first bet order (the function has no `msg.sender == bet.player` check and pays `firstBet.player`, i.e., the attacker, only if result wins). A griefer can force the batch to lose at gas cost. To be first, submit reveal privately/directly in the first block after commit, or use a private transaction path if one is available; otherwise do not run.
- Copycats observing commit can replicate and drain the pool first; owner can `emergencyWithdraw()` at any moment.
- Token admin has PAUSER/BLACKLISTER roles on cUSD; it can pause or blacklist attacker transfers, blocking payout/exit.

## Rollback / exit
- Deploy/commit failures revert atomically (lose gas). Once commit lands, 290+ cUSD is at risk in the game; there is no cancel. If reveal fails/griefed, write off the stake. If successful, sweep cUSD then swap at most `getSwapOut` fillable amount (≈1.84 cUSD) for ≤1.701184 USDC; the remaining cUSD is unsellable and should not be counted. Repatriate USDC via Circle CCTP standard (Avalanche→Ethereum, ~8–19 min, protocol fee $0, AVAX burn gas + ETH claim gas) — total costs exceed the ≤$0.75 lucky profit; fallback Avalanche Bridge exit charges min $12.

## Evidence
`../evidence/live_state_rpc.json`, `live_state_extended.json`, `siblings_v3_games.json`, `siblings_gecko_retry.json`, `robinhood_siblings.json`, `fork_run.log`, `fork_econ.log`, `calculations.json`, `market_exit_siblings_raw.json`, `routescan_source_token.json`, `routescan_source_pair_impl.json`, `dryrun_broadcast.log`.
