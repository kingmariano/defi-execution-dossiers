# EX-390 — Arbius V6 zero-work emission farm — Arbitrum One (chain id 42161)

**Verdict:** GO · **Category:** `maturity_gated` (profit after ~1 h claim delay; 800 AIUS validator stake unlock takes 3 days)
**Pinned evidence block:** `537958746` (`0x4aaa039bf5f51654bdcdf477fea3155cbb7a3a8e0a1335a0ae75fb4d44b09d68`, 2026-12-30T05:33:39Z)
**Expected net at pinned state (N=1700 task batch):** ~$36.33 all-in (gross live DEX quote $121.47 − buy $57.25 − task gas $27.70 − fixed/bridge/L1 ~$0.19; see `../REPORT.md`).

## What this does

`V2_EngineV6` (proxy `0x9b51Ef044d3486A1fB0A2D55A6e0CeeAdd323E66`, impl `0x343a63593e4509e105ea0a1635f2ac5e865cc0bf`) pays emission rewards on `claimSolution` for any task/CID; there is no inference verification. `MasterContesterRegistry.getMasterContesters()` is empty, so `submitContestation` always reverts `NotMasterContester`. A validator with `validatorDeposit(FARMER, 800e18)` can submit self-owned tasks to model 1, signal arbitrary solution CID commitments, submit solutions, wait `minClaimSolutionTime = 3600 s`, and claim. Only the 10% task-owner reward (~1.0579 AIUS/task) is liquid; the 80% validator reward is credited to staked balance but cannot be withdrawn while `totalHeld` is below staked balance (a known `totalHeld` accounting bug), so this package counts only the liquid owner rewards + recovery of 800 AIUS principal + pre-existing `totalHeld` 1.0468 AIUS. Batch N=1700 is the optimum under current pool quotes/gas; rewards decay sharply when `pseudoTotalSupply` crosses the `diffMul` inflection point, so do not exceed the planned batch without re-deriving.

Helper contract `ArbiusFarmer` is deployed by the executing EOA; owner = broadcaster, validator = helper, task owner = EOA. It chunks 1700 tasks into 34 chunks of 50 to stay well within transaction gas limits.

## Files

- `run.sh` — default read-only preflight (cast checks + Solidity preflight simulation; no key, no broadcast).
- `submit.sh` — phased wrapper. Default without `--broadcast`: forge simulation only. With `--broadcast`: requires `CONFIRM_BROADCAST=YES`, `CONFIRM_ARBITRUM=YES`, `PRIVATE_KEY` (env only), `FARMER` (except deploy).
- `script/Preflight.s.sol` — checks chain id, engine version/paused, code hashes in `run.sh`, model1 fee/rate, gauge multiplier, empty masterContesters, AIUS balance, logs `PREFLIGHT_OK`.
- `script/Farmer.s.sol` — phase runner: `deploy|stake|submit|solve|claim|withdraw-init|withdraw|sell|status`; reads `PRIVATE_KEY`, `RPC_URL`, `FARMER`, `TOTAL_TASKS`, `CHUNK_SIZE`, `CHUNK_START`, `CHUNK_END`, `MIN_WETH_OUT` from env.
- `src/ArbiusFarmer.sol` — batch helper: `submitChunk(n)`, `solveChunk(i)`, `claimChunk(i)`, `approveEngine()`, `initiateWithdraw(amount)`, `withdraw(count)`.
- `unsigned_tx_plan.json` — unsigned call intent/calldata plan (no keys/signatures).
- `lib/forge-std/` — vendored Foundry dependency (unlisted in `verdict.json`).

## Env vars (names only; never write values in files)

`RPC_URL` (Arbitrum One RPC; default public `https://arb1.arbitrum.io/rpc`), `PRIVATE_RPC_URL` (optional private/ordering route), `PRIVATE_KEY` (env only; never commit/print), `FARMER` (deployed helper address), `TOTAL_TASKS` (default 1700), `CHUNK_SIZE` (default 50), `CHUNK_START`, `CHUNK_END`, `MIN_WETH_OUT` (wei; set from live quote at execution), `CONFIRM_BROADCAST=YES`, `CONFIRM_ARBITRUM=YES`.

## Exact commands

1. Dry-run (read-only; no key required):
```bash
cd execution-campaign/reports/EX-390-arbius-emission-farm/broadcast
./run.sh --dry-run
```
Expected: chain_id=42161, paused=false version=6 masterContesterCount=1 getReward=44934986503739102020, empty `getMasterContesters()`, engine AIUS balance 277404010287970022081762, Solidity log `PREFLIGHT_OK`, then `DRY-RUN COMPLETE`.

2. Deploy helper (live; after explicit env confirmation):
```bash
export RPC_URL="<arbitrum-rpc>"
export PRIVATE_KEY="<env-only>"
export CONFIRM_BROADCAST=YES CONFIRM_ARBITRUM=YES
./submit.sh --phase deploy --broadcast
# copy FARMER_DEPLOYED value into FARMER
export FARMER=0x<deployed-helper>
```

3. Acquire AIUS and stake (need ~805.95 AIUS = 800 stake + 5.95 task fees; buy on Uniswap V3 1% pool `0xD177F2e74813C86300CBEB76aaB4bb4E97E113C4` via the 0.05% WETH route using live quote; do not use unlimited slippage):
```bash
export TOTAL_TASKS=1700 CHUNK_SIZE=50
./submit.sh --phase stake --broadcast
```
`stake` approves engine, calls `validatorDeposit(FARMER, 800e18)`, calls `FARMER.approveEngine()`, transfers 5.95 AIUS task fees to FARMER.

4. Submit tasks + signal commitments (34 chunks; each chunk = one tx; allow >=1 Arbitrum block before solve):
```bash
./submit.sh --phase submit --broadcast
# optional split: CHUNK_START=0 CHUNK_END=10, then CHUNK_START=10 CHUNK_END=34 ...
```

5. Solve chunks (must be a later block than signal; `bulkSubmitSolution` rate limit is 1 s per solution, so 50-solution chunks need >50 s spacing; `solve-all` automates with 55 s sleep between chunks, total ~30 min, or run per chunk manually):
```bash
./submit.sh --phase solve-all --broadcast
# manual per-chunk alternative (space >=51s):
# CHUNK_START=0 CHUNK_END=1 ./submit.sh --phase solve --broadcast; sleep 55; ...
```

6. Wait at least 3601 seconds after the last solve blocktime, then claim all 34 chunks (owner rewards land in EOA wallet; validator rewards credited to FARMER):
```bash
./submit.sh --phase claim --broadcast
```

7. Initiate validator withdraw for `min(totalHeld, staked)` (will recover 800 AIUS principal + 1.0468 AIUS pre-existing totalHeld + 5.95 AIUS task fees; unlock = now + 259200 s):
```bash
./submit.sh --phase withdraw-init --broadcast
# copy returned WITHDRAW_INITIATED count into WITHDRAW_COUNT
export WITHDRAW_COUNT=<count>
```

8. After 3-day unlock (maturity ~2027-01-02T07:15:39Z for pinned state + ~40m solve window + 1h claim + 3d unlock):
```bash
./submit.sh --phase withdraw --broadcast
```

9. Sell all AIUS (owner rewards + withdrawn amount) -> WETH via Uniswap V3 SwapRouter `0xE592427A0AEce92De3Edee1F18E0157C05861564` exactInputSingle fee=10000 pool `0xD177F2e74813C86300CBEB76aaB4bb4E97E113C4`, unwrap WETH to ETH. Set `MIN_WETH_OUT` from live QuoterV2 quote (for 1902 AIUS at pin: 0.077455805856456245 WETH):
```bash
export MIN_WETH_OUT=<wei from live quote minus 1-2%>
./submit.sh --phase sell --broadcast
```

10. Repatriate ETH/WETH Arbitrum -> Ethereum via Across SpokePool `0xe35e9842fceaCA96570B734083f4a58e8F7C5f2A` (Arbitrum) -> `0x5c7BCd6E7De5423a257D81B442095A1a6ced35C5` (Ethereum), WETH/WETH, live quote ~0.0000105 ETH fee (~$0.016) for 0.06 WETH, ~2s; fallback Relay native ETH quote ~0.00009 ETH fee (~$0.14), or canonical Arbitrum bridge withdrawal (7-day challenge). Set `MIN_OUT` and never leave WETH stranded.

## Addresses / explorer links

- Engine proxy: `0x9b51Ef044d3486A1fB0A2D55A6e0CeeAdd323E66` — https://arbiscan.io/address/0x9b51Ef044d3486A1fB0A2D55A6e0CeeAdd323E66
- Impl V2_EngineV6: `0x343a63593e4509e105ea0a1635f2ac5e865cc0bf` — https://arbiscan.io/address/0x343a63593e4509e105ea0a1635f2ac5e865cc0bf
- AIUS: `0x4a24B101728e07A52053c13FB4dB2BcF490CAbc3` — https://arbiscan.io/address/0x4a24B101728e07A52053c13FB4dB2BcF490CAbc3
- MasterContesterRegistry: `0x64Dd63B7e41D0DfD3B55fC9ae5990464a7890F9D`
- Voter: `0x80E9B3dA81258705eC7C3DC89a799b78f2c68968`
- Model1 id: `0xa473c70e9d7c872ac948d20546bc79db55fa64ca3254a4b229aaffddb7f86aae0` (fee 0.0035 AIUS, rate 1e18, gauge multiplier 0.4708488525)
- Uniswap V3 AIUS/WETH 1% pool: `0xD177F2e74813C86300CBEB76aaB4bb4E97E113C4` — https://arbiscan.io/address/0xD177F2e74813C86300CBEB76aaB4bb4E97E113C4
- Uniswap V3 SwapRouter: `0xE592427A0AEce92De3Edee1F18E0157C05861564`
- WETH: `0x82aF49447D8a07e3bd95BD0d56f35241523fBab1`

## Preflight abort conditions

Wrong chain id (≠42161), stale RPC head (>600 s), engine proxy/impl codehash mismatch, `paused()==true`, `version()!=6`, `MasterContesterRegistry.getMasterContesters().length != 0` (contestation becomes possible), model1 fee != 0.0035 AIUS or rate != 1e18, model1 gauge not alive / multiplier materially changed, `getReward()==0`, `getValidatorMinimum() > 800e18`, insufficient AIUS balance for deposit + 5.95 fees, missing env confirms/key/FARMER, or `MIN_WETH_OUT==0` on sell (enforce nonzero in production). Also abort if engine paused by owner `0x1298...` or `veStaking.veRewards`/token balance changed unexpectedly.

## Private mempool / ordering

Arbitrum One is a centralized-sequencer L2 with no Ethereum-style public mempool. There is no public Flashbots Protect/MEV Blocker relay verified for Arbitrum One at this pin; bloXroute/Timeboost private lanes require separate access (UNVERIFIED). Default route: direct submission to the Arbitrum sequencer via `RPC_URL` / own node. Mitigation: task/solution IDs are bound to `msg.sender = ArbiusFarmer` and validator stake is held by the helper, so a copycat cannot steal solutions or claims (they can only copy harmless submitTask/claim txs); the only MEV-visible value tx is the final AIUS->WETH sell — set a nonzero `MIN_WETH_OUT`, consider splitting the sell, and use a private `PRIVATE_RPC_URL` if you have a subscribed builder/protect endpoint. Never submit through an untrusted public relay.

## Rollback / exit plan

- Deploy fails: no state changed; only gas.
- Stake tx reverts: no principal moved; only gas.
- Submit/solve/claim chunk reverts: helper retains previously submitted chunks; resume from next chunk index using `CHUNK_START`/`CHUNK_END`; unclaimed owner rewards remain in engine credit / helper stake.
- Claim succeeds but sell fails: AIUS stays in owner EOA; retry approve+sell separately; do not re-run claim phase (already claimed milestones prevent double claim).
- Validator withdraw: `initiateValidatorWithdraw` locks 800+ AIUS for 3 days; can call `cancelValidatorWithdraw(count)` in engine before unlock to restore staked balance; after 3 days `withdraw(count)` sends to owner.
- Worst-case loss: task gas (~$27.7 for N=1700) + bridge/fixed (~$0.3) if engine paused/admin fixes bug mid-run; principal 800 AIUS (~$57) is recoverable after 3-day unlock unless engine upgraded/paused maliciously; pool price can fall between pin and exit (thin pool: 32,375 AIUS / 2.493 WETH; 10000 AIUS sell = 0.3266 WETH).
