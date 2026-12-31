# EX-360 — CoChilli (`CochilliGameBeta`) — Base — guarded broadcast package (NO-GO)

**Verdict: NO-GO (`no_go`).** The bug is real and fork-proven at fresh Base block **77062031**: place paired long+short bets, execute only the winning side (1.7x payout), wait `cancelBuffer=86,400s`, then `cancelBet` the losing side for a 100% principal refund → net +0.7×stake per round from LP custody. However the primary game's real old-TOSHI balance (64,219,736.9 TOSHI) has only ~**$1.07** spot value at live ETH price ($1,539.00/ETH) and fork-simulated exit across all 8 WETH pools returns ~**$1.03**; after acquisition and gas the maximum cumulative net is ~**$0.89**, far below $5. Other live unpaused clones hold only dust or zero-value mock tokens; the one $10.5 USDbC clone is paused/admin-gated. See `../REPORT.md`, `../evidence/calculations.json`, `../evidence/fresh_fork.log`.

## Addresses / live pin (Base chain id 8453, block 77062031, timestamp 1798602781 = 2026-12-30T03:53:01Z)

| Role | Address | Live state at pin |
|---|---|---|
| Primary vulnerable game | `0x119C8F1a2A05304ba5A2C0507D3192A539000F94` | runtime 10,862 B, codehash `0xf0e64f2442efb9b900c084c3bd9bb0531b2a5c4f98b6e22a5491726c8add36de`, `paused=false`, `lockedLiquidity=0`, `nextBetId=27`, leverage 1700, minBet 700,000e18, maxBet 5,000,000e18, maxUtilizedLiquidity 17,000,000e18, cancelBuffer 86,400s |
| Game immutable token (old TOSHI) | `0x8544FE9D190fD7EC52860abBf45088E81Ee24a8c` | runtime 3,129 B, codehash `0x5101ea92e9f4afbce0eaecb4d94348ec49d2a3e30fc26d859c7d12ef6a447e01`; game balance 64,219,736.9 TOSHI |
| Stranded new TOSHI airdrop | `0xAC1Bd2486aAf3B5C0fc3Fd868558b082a531B2B4` | game balance 64,219,736.0 new TOSHI; no arbitrary-token sweep, not transferable by game |
| Pyth price receiver | `0x8250f4aF4B972684F7b336503E2D6dFeDeB1487a` | proxy 680 B impl `0x30dc7d7ce20d5fe2b365cf23901ea327eb28a86f`; getUpdateFee/dummy reverts `InvalidUpdateData` |
| Deep V2 exit pair | `0x58D3Cd60861d1350A0b5b3b52600BbFC48344836` | WETH/TOSHI reserves 0.01112762 WETH / 1,035,556,705.3 TOSHI |
| V3 exit pools | `0x5F0a153A64fD734c111b770da11de2C385Ca8042` (fee 10000), `0x2b3918676cdD5B82be25e77cB35F4fa017D90Afe` (fee 10000) | active liquidity + WETH/TOSHI balances recorded in `../evidence/live_state_raw.json` |
| Other V2 exits | `0xf419722a09d3FcBf9a7B2f31E6F69574Fd49E163`, `0xF94F61e2Cb07Dca2d2a58aaa384DE6ad387E23E7`, `0xE693BCA867cEfcba689c102d0Add8C3AA8d46b5f`, `0x5714669256C1eC8de5Ae4bC7D6E27B83090C2D03`, `0x94Fe2DC68a1ABD3053F380E51799E0f52700DB0F` | union exit simulation in `../evidence/exit_liquidity_sim.log` |
| Paused USDbC clone (not reachable) | `0x8D5b64b8D8904E4aEc79F10468F347534D2A1b79` | `paused=true`, USDbC balance 10.5, lockedLiquidity 10.5, admin-only unPause |
| Drained USDC clone | `0x9DbcD42F4c5881CCc87885aD05B060029C3FF6fB` | `paused=false`, USDC 1.0, lockedLiquidity 195.5 |

Explorer links: `https://basescan.org/address/0x119C8F1a2A05304ba5A2C0507D3192A539000F94`, `https://basescan.org/address/0x8544FE9D190fD7EC52860abBf45088E81Ee24a8c`, `https://basescan.org/address/0x8250f4aF4B972684F7b336503E2D6dFeDeB1487a`.

## Files

- `script/CochilliRiskFree.s.sol` — Foundry script; read-only preflight by default; broadcast branch uses `vm.startBroadcast(vm.envUint("PRIVATE_KEY"))` and sends only one stage per run (multi-day flow).
- `run.sh` — guarded wrapper; default is dry-run (no key read, no tx sent).
- `submit.sh` — explicit broadcast entrypoint requiring double confirmation.
- `unsigned_txs.json` — unsigned tx templates (approve, placeBet long/short, executeBet, cancelBet); no signatures/keys.
- `foundry.toml`, `remappings.txt`, vendored `lib/forge-std/` (unlisted).

## Env vars (names only — never put key values in files)

- `RPC_URL` — Base mainnet RPC endpoint (default public `https://base-rpc.publicnode.com`).
- `PRIVATE_KEY` — only read by `forge`/script inside the confirmed broadcast branch; never printed or written by this package.
- `CONFIRM_BROADCAST=YES` AND `ALLOW_NOGO_EX360=YES` — both required for any broadcast (this is a NO-GO package).
- `STAGE=place|execute|cancel` — required for broadcast; each stage is one transaction group.
- Optional: `STAKE_WEI` (default 5,000,000e18, must be in [minBet,maxBet]), `BET_ID` (required for execute/cancel), `OPEN_PRICE_VAA` and `CLOSE_PRICE_VAA` (hex Pyth payloads for executeBet).
- Optional dry-run probe: `STAGE` defaults to `preflight`; no key is touched.

## Commands

Default **DRY RUN** (no key read, no tx sent; read-only preflight and state checks):

```bash
cd execution-campaign/reports/EX-360-cochilli-riskfree-bet-cancel/broadcast
RPC_URL="https://base-rpc.publicnode.com" ./run.sh
```

Expected output (recorded in `../evidence/broadcast_dryrun.log` at live state after pin):

```
chainid 8453
game_codehash_ok 1
paused 0
lockedLiquidity 0
availableLiquidity 17000000000000000000000000
game_old_toshi_balance 64219736900000000000000000
game_new_toshi_stranded 64219736000000000000000000
max_old_toshi_value_usd_approx_x1e8 108377473   (≈ $1.08 upper bound)
NO-GO: max exit value < $1.1, max net after costs ~$0.89; see ../REPORT.md
DRY-RUN COMPLETE
```

Broadcast is **not recommended** (NO-GO). Only if reproducing the audit path with explicit acceptance of the NO-GO and multi-day lock, use one stage per call from your own machine:

```bash
export RPC_URL="https://base-rpc.publicnode.com"
export CONFIRM_BROADCAST="YES"
export ALLOW_NOGO_EX360="YES"
export PRIVATE_KEY="<your key in env only>"          # never write to a file/history
export STAGE="place"
./submit.sh --broadcast
# after interval ends (60s+), pick winning betId and supply Pyth payloads:
# export STAGE="execute" BET_ID="<id>" OPEN_PRICE_VAA="<hex>" CLOSE_PRICE_VAA="<hex>"
# ./submit.sh --broadcast
# wait > endTime + 86400s, then:
# export STAGE="cancel" BET_ID="<losing id>"
# ./submit.sh --broadcast
```

`run.sh --broadcast` and `submit.sh` refuse without both `CONFIRM_BROADCAST=YES` and `ALLOW_NOGO_EX360=YES`; `PRIVATE_KEY` is read from env only by forge and never echoed.

## Preflight / abort conditions

- Chain id must be 8453; game codehash must equal `H_GAME`; old TOSHI codehash must equal `H_OLD_TOSHI`.
- Game must have `token()==OLD_TOSHI`, `pyth()==PYTH`, leverage 1700, minBet/maxBet/maxUtilizedLiquidity/cancelBuffer unchanged; `paused=false` for `place`/`execute`.
- `place`: `maxUtilizedLiquidity - lockedLiquidity >= 2*payout` (two max bets lock 17,000,000e18 exactly), sender old-TOSHI balance ≥ 2*stake.
- `execute`: `betIds(BET_ID).active==true`, `endTime < block.timestamp`, sender ETH balance ≥ live Pyth `getUpdateFee(openVAA)+getUpdateFee(closeVAA)`; legacy VAA payloads are rejected by the upgraded receiver (`InvalidUpdateData`) so a valid live PNAU/VAA update covering `[start,start+5]` and `[end,end+5]` is required (acquisition UNVERIFIED in this environment).
- `cancel`: `bet.user==sender`, `active==true`, `endTime + 86400 < block.timestamp`.
- Abort if any check fails; no partial broadcast in dry-run.

## Private mempool / ordering route

Base mainnet is an OP Stack L2 with a centralized Coinbase-operated sequencer; transactions are submitted via RPC and ordered by priority fee, with no Ethereum-style public pending-tx gossip mempool. No Flashbots Protect / MEV Blocker / bloXroute / Merkle / Titan private relay endpoint was verified for Base at pin. Submit directly to the official Base RPC or a private infrastructure RPC/own node with a modest priority fee. This exploit is inherently **non-atomic across >1 day** (place → execute winner → wait 86,400s → cancel loser): a copycat can observe the paired bets on-chain and copy the pattern, but must post its own 5M+5M capital and the game holds only 64.2M dust old TOSHI; worst-case loss if copied/failed is gas + recoverable principal (~$0.12), not principal loss beyond swap spread. Do not submit to a public Ethereum-style mempool because there is none on Base; avoid advertising large Pyth payloads before execution.

## Cross-chain ETH treasury routes / gas token

- **ETH → Base:** canonical OP Stack Base bridge on Ethereum: L1StandardBridge `0x3154Cf16ccdb4C6d922629664174b904d80F2C35.depositETH(uint32 minGasLimit, bytes extraData)` payable (Base L2StandardBridge `0x4200000000000000000000000000000000000010`); ~1–5 min, L1 gas only (~659,419 gas estimate = 0.0000518 ETH ≈ $0.080 at Ethereum gasPrice 78,574,007 wei) plus L2 execution; minimum any. Failure: low L2 gas limit can fail L2 leg; funds recoverable/replay on Base. Fallback: Relay/Across/LiFi fast bridges (Relay API 429, LiFi API 403 at pin — live quotes UNVERIFIED), or CEX.
- **Gas-token acquisition:** Base native gas token is ETH, acquired by bridging ETH via the same route; or swap USDC→ETH on deep Base DEX liquidity if starting from USDC.
- **Base → ETH:** canonical withdrawal via L2StandardBridge `0x4200000000000000000000000000000000000010` / L2ToL1MessagePasser `0x4200000000000000000000000000000000000016` then prove/finalize on Ethereum OptimismPortal `0x49048044D57e1C92A77f79988d21Fa8fAF74E97e` after 7-day challenge + L1 gas; fallback fast bridge Relay/Across/LiFi (quotes UNVERIFIED) or CEX (Coinbase Base withdrawal, KYC UNVERIFIED). Profit asset old TOSHI must first be swapped across the 8 pools to WETH/ETH (fork simulated aggregate 0.00077182 WETH for 73.98M TOSHI = $1.19 gross; net after buy/gas ~$0.89). For a ~$0.89 profit, fast-bridge fixed fees/7-day canonical delay dominate; net repatriated value likely near $0.

## Rollback / exit plan

- If `place` succeeds and `execute` fails (e.g., no valid Pyth payload), do nothing until `endTime+86400` and call `cancelBet` on BOTH bets (both are losing/unexecuted, each refunds principal) → recover 10M old TOSHI, loss only gas (~$0.02).
- If winner side executed, cancel the loser after `endTime+86400` to recover its principal; then swap all old TOSHI to WETH across the pools (approve/split per fork evidence) and unwrap/bridge only if economically worthwhile (it is not: <$5 total).
- If `cancel` fails, retry later (no expiry on cancel); no approvals to revoke beyond old-TOSHI allowance to game (revoke if abandoning).
- Do **not** bridge capital for this NO-GO; worst-case all-in loss is gas + swap spread (~$0.12 on Base, ~$0.20 from Ethereum including canonical bridge L1 gas).
