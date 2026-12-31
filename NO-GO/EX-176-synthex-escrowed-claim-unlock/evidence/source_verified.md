# EX-176 — deployed code / source verification

Live pin: Arbitrum One block **536383473**, hash `0x106160f4f8875d322b30ae9175a47b27d5ca7c6852d4eb46b8f47c0ffcdcefc5`, timestamp `1798142744` (2026-12-24T20:05:44Z).
Raw reads: `live_state_arbitrum.json`.

## Deployed bytecode

| Contract | Address | Code len | Code hash |
|---|---|---:|---|
| EscrowedSYX proxy | `0xd4b3e086ad2132aCFd51b692ee3c58DA84218888` | 680 B | `0x932cddc50793da935ccf915651ad67f6b746e9936fcc5614f0ff492563782c75` |
| EscrowedSYX implementation (EIP-1967 slot) | `0x2f3a10b141b0A036fF5c93220a46bE0b7cda887f` | 22,002 B | `0x75aee1e9dc64a32fef027dc275f0cec0dfe81d1822ae913817750d0f26c1ab49` |
| SYX proxy | `0x18Fa738852eDa3FE309459c97782c44aFa5C199b` | 680 B | `0x932cddc50793da935ccf915651ad67f6b746e9936fcc5614f0ff492563782c75` |
| SYX implementation (EIP-1967 slot) | `0x6adfda982910f9396a40524b2e18a4ca13158e91` | 10,701 B | `0x95a8380d62f9a75502e9d412fa2a236098067cb89e961166aab7910c3928718e` |

EIP-1967 implementation slot `0x360894...bbc` returns the implementation addresses above on both proxies. The admin slot `0xb531...6103` is zero on both (no transparent-proxy admin; EscrowedSYX is UUPS with `_authorizeUpgrade` gated by `synthex.isL1Admin`).

## Verified source (Etherscan V2 bundle in research wave_25; extracted to `/tmp/synthex_src` during audit)

`src/EscrowedSYX_2f3a10/contracts__token__redeem__BaseTokenRedeemer.sol`:

```solidity
function _unlockInternal(address _account, bytes32 _requestId) internal virtual {
    uint amountToUnlock = unlocked(_requestId);
    if (amountToUnlock == 0) { return; }
    if (TOKEN.balanceOf(address(this)) < amountToUnlock) {
        amountToUnlock = TOKEN.balanceOf(address(this));
    }
    TOKEN.safeTransfer(_account, amountToUnlock);
    unlockRequests[_requestId].claimed += amountToUnlock;
    reservedForUnlock -= amountToUnlock;
    emit Unlocked(_account, _requestId, amountToUnlock);
}
```

`src/EscrowedSYX_2f3a10/contracts__token__EscrowedSYX.sol`:

```solidity
function claimUnlocked(bytes32[] calldata _requestIds) external whenNotPaused {
    for(uint i = 0; i < _requestIds.length; i++){
        _unlockInternal(msg.sender, _requestIds[i]);
    }
}
```

`unlockRequests` key is `keccak256(abi.encodePacked(user, unlockRequestCount[user]))` (`_startUnlock`), but `_unlockInternal` never checks that `_requestId` belongs to `_account`. `unlocked()` only checks request existence and `block.timestamp >= requestTime + lockPeriod` (plus linear unlock math). `claimUnlocked` is `whenNotPaused`, and `paused()` was false at pin.

## Guards / authority

- `pause()` / `unpause()`: `onlyL2Admin` (`synthex.isL2Admin(msg.sender)`).
- `_authorizeUpgrade`: `onlyL1Admin`.
- `claimUnlocked`: no role, no whitelist, no signature, only `whenNotPaused`.
- Live state at pin: `paused=0`, `lockPeriod=15,552,000`, `unlockPeriod=4,838,400`, `percUnlockAtRelease=500`, `reservedForUnlock=10,000e18`, victim `unlockRequestCount=1`, `unlocked(reqId)=10,000e18`.

## On-chain request

- Single `UnlockRequested` log for EscrowedSYX over full history (chunked `eth_getLogs` from deployment block 82,762,900 to pin): block `0x7f807c7` = **133,695,431**, tx `0x87aab5a53a767f07cf60a8cff40baa3ab61315c5494f444426c8073946342442`, user `0x25d5c669c18C13CD09ee4576E1B5D2f35fE5d2c7`, requestId `0xfc2b6bc93d57f826632c4b23b260873b3a01c12dae7b2fd93b1f5e7de03d05f4`, amount `10,000e18`.
- `unlockRequests(reqId)` = `(amount=10,000e18, claimed=0, requestTime=1695435176)`.
- EscrowedSYX SYX balance = `10,000,000e18`; SYX totalSupply = `10,000,000e18`; SYX balance of victim = 0.
