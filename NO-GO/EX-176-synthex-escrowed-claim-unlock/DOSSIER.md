# SynthEx — EscrowedSYX claimUnlocked() lets anyone steal another user's unlocked SYX claim

- Protocol: SynthEx (SYX), Arbitrum One (chain id 42161)
- Track: basis-options / Synthetics
- Affected contract: EscrowedSYX proxy `0xd4b3e086ad2132aCFd51b692ee3c58DA84218888` (impl `0x2f3a10b141b0A036fF5c93220a46bE0b7cda887f`, verified `EscrowedSYX`/`BaseTokenRedeemer`)
- Related: SYX token proxy `0x18Fa738852eDa3FE309459c97782c44aFa5C199b` (impl `0x6adfda982910f9396a40524b2e18a4ca13158e91`)
- State block: Arbitrum 536119075 (fork tests on current frontier block 536125529; protocol dormant)
- Fuzz/tests: `research/campaigns/remaining-defi-categories/waves/wave_25/work/synthex/fuzz/`
  - `test/SynthExFork.t.sol` → `test_claimUnlocked_steals_victim_request`
  - 2,000-run fuzz `testFuzz_claimUnlocked_attacker_cannot_exceed_victim_claim`
  - state/authority matrix `test/SynthExStateMatrix.t.sol` (6 tests)

## Bug

`BaseTokenRedeemer` keys unlock requests as `keccak256(abi.encodePacked(user, unlockRequestCount[user]))`, but `_unlockInternal(address _account, bytes32 _requestId)` never checks that `_requestId` belongs to `_account`. `claimUnlocked(bytes32[] calldata _requestIds)` passes `msg.sender` as `_account`:

```solidity
function claimUnlocked(bytes32[] calldata _requestIds) external whenNotPaused {
    for (uint256 i = 0; i < _requestIds.length; i++) {
        _unlockInternal(msg.sender, _requestIds[i]);
    }
}

function _unlockInternal(address _account, bytes32 _requestId) internal virtual {
    uint amountToUnlock = unlocked(_requestId);
    if (amountToUnlock == 0) return;
    if (TOKEN.balanceOf(address(this)) < amountToUnlock) {
        amountToUnlock = TOKEN.balanceOf(address(this));
    }
    TOKEN.safeTransfer(_account, amountToUnlock);
    unlockRequests[_requestId].claimed += amountToUnlock;
    reservedForUnlock -= amountToUnlock;
    emit Unlocked(_account, _requestId, amountToUnlock);
}
```

`unlocked()` verifies only that the request exists and that `block.timestamp >= requestTime + lockPeriod`. Therefore any caller can pass an existing matured requestId in `claimUnlocked` and receive the request's SYX to their own address.

## On-chain state at pin

- `EscrowedSYX.TOKEN()` = `0x18Fa...199b` (SYX)
- `lockPeriod` = 15,552,000 s (180 days), `unlockPeriod` = 4,838,400 s (56 days), `percUnlockAtRelease` = 500 bps
- Only one request exists (`UnlockRequested` at block 133,695,431, tx `0x87aab5a53a767f07cf60a8cff40baa3ab61315c5494f444426c8073946342442`):
  - user `0x25d5c669c18C13CD09ee4576E1B5D2f35fE5d2c7`
  - requestId `0xfc2b6bc93d57f826632c4b23b260873b3a01c12dae7b2fd93b1f5e7de03d05f4` (= `getRequestId(victim,0)`)
  - amount `10,000e18` (10,000 SYX); `claimed = 0`
  - `unlocked(requestId)` at block 536125529 = `10,000e18` (fully matured)
- `unlockRequests[reqId]` = `(amount 1e22, claimed 0, requestTime 1695435176)`
- Victim esSYX balance = `1,138.980095759128646454e18`; esSYX contract SYX balance = `10,000,000e18`; SYX total supply = `10,000,000e18`
- `paused()` = false; no role or auth check on `claimUnlocked`

## Path

1. Attacker observes `UnlockRequested` event (or computes `keccak256(abi.encodePacked(victim, index))` for any address/index with `unlockRequestCount > 0`).
2. At/after `requestTime + lockPeriod` (already true), attacker calls `EscrowedSYX.claimUnlocked([requestId])`.
3. `_unlockInternal(msg.sender=attacker, requestId)` computes `unlocked(requestId)=10,000e18`, transfers `10,000e18` SYX from EscrowedSYX to attacker, increments `claimed`, and decrements `reservedForUnlock`.
4. Victim's subsequent `claimUnlocked([requestId])` computes `10,000e18 - 10,000e18 = 0` and receives nothing.

## Before/after

| Account | Before | After |
|---|---:|---:|
| Attacker SYX | 0 | 10,000 SYX |
| Victim request.claimed | 0 | 10,000 SYX |
| Victim claimable `unlocked(reqId)` | 10,000 SYX | 0 |
| EscrowedSYX SYX balance | 10,000,000 SYX | 9,990,000 SYX |
| `reservedForUnlock` | 10,000 SYX | 0 |

## Economics / exploitability

- Direct theft in kind: 10,000 SYX = 0.1% of the 10,000,000 SYX total supply.
- Realizable USD value at time of audit: **$0**. There is no SYX DEX market: Dexscreener `/latest/dex/tokens/0x18Fa...` returns `pairs: null`; GeckoTerminal and CoinGecko return 404; Uniswap V3 factory pools (fee 100/500/3000/10000), Uniswap V2 and SushiSwap V2 `getPair(SYX,WETH)` all return `address(0)`; all 10,000,000 SYX supply is held by the EscrowedSYX contract itself (no circulating float). Immediate USD net after gas is therefore **~ $0 (negative after gas)**.
- The bug is nevertheless an unconditional unprivileged theft of another user's property/claim (any matured request is stealable by any address), and would have immediate value if SYX is ever listed, bridged, redeemed or sold OTC. If SYX had the last on-chain oracle/market price, the loss equals the full matured claim (10,000 SYX here; any future unlock request is equally exposed).
- No capital lockup, flash loan, oracle, or role is required. Gas on Arbitrum ~ $0.01–$0.05.

## PoC / reproduction

```bash
cd research/campaigns/remaining-defi-categories/waves/wave_25/work/synthex/fuzz
forge test --match-contract SynthExClaimUnlockedTest -vv
```

`test_claimUnlocked_steals_victim_request` forks Arbitrum, pranks `ATTACKER=address(0xBEEF)`, calls `claimUnlocked([0xfc2b...])`, and asserts:
- attacker SYX balance is exactly `10_000e18`;
- `unlockRequests[reqId].claimed == 10_000e18`;
- `unlocked(reqId) == 0`.

`testFuzz_claimUnlocked_attacker_cannot_exceed_victim_claim(uint256 warped)` warps timestamp up to +10 years and verifies attacker receives `unlocked(reqId)` (≤10,000e18) in all 2,000 runs.

## Risks / scope notes

- The contract has a 180-day lock + 56-day linear unlock; this is fully respected by `unlocked()`; the bug is missing requester binding, not premature payout.
- No other user can claim a request before `lockPeriod` (reverts `UNLOCK_NOT_STARTED`).
- `EscrowedSYX` is not upgradeable by unprivileged users; only L1/L0 admin (`SyntheX` admin Safe `0x46bd90fe...`, 2-of-3 with no modules, plus deployer L0) can pause/upgrade. The admin Safe is initialized (nonce 12, owners 3/threshold 2) and not bypassed by this bug.
- A second unprivileged value path was investigated and found non-extractable in USD: `SyntheX.claimReward` can accrue over-allocated esSYX (core holds 8,636,618.20177 esSYX; rewardRate 0.1 esSYX/s per pool since May 2023) to any address that mints ≥1 Pool LP share, but esSYX is non-transferable except by AUTHORIZED_SENDER and cannot be redeemed except by waiting 180 days to SYX; no market exists. `PoolC` holds ~66,328.4488 lUSDC (currently ~1,682 USDCe market value) but lUSDC holders have non-zero LP debt and the lUSDC price source reverts `Price not fresh` (Lodestar oracle stale), so `getAccountLiquidity`, `withdraw`, `exitCollateral`, and `liquidate` all revert for those accounts.
