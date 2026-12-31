# P2PFlip — selective-revert (revert-on-loss) steals any open flip stake

- **Protocol:** P2PFlip (Luck Games, queue rank 1122; wave 23 agent 11)
- **Chain:** Matchain (chain id 698)
- **Verdict:** EXTRACTABLE — confidence **HIGH**
- **Pinned block:** 189735117 (`0xf99d3c170cd218490ca0d616e8ab232df0a3d1c8330e436cde9b9681073b0bdc`, 2026-12-23 18:37:56 UTC)
- **Class:** NFT-08 (luck-game RNG, atomicity & house-bankroll solvency — selective revert of losing bets; the NEAR Kangaroo Coin Flip lesson on EVM), U-03/U-09 (unprivileged entry / ordering)

## Addresses

| Role | Address | Code / notes |
|---|---|---|
| Current proxy | `0xb71348d7035bC86bbb82471d2963789863E64b60` | ERC1967Proxy, 170 bytes, codehash `0x864cc9ad...`; owner = feeRecipient = `0x8C5e70A65F6Ad1cAe7f9F242e43eE40116d5AF43`; `activeFlipCount()=0`, `nextFlipId()=460`, `feeBP()=50` at pin |
| Current implementation | `0x035B9134c1e561c8436D6C940423D9618514C43D` | `CoinFlipGame` v2, 19,011 bytes, codehash `0xcdb4e00a...`; verified source v0.8.28 on Matchscan |
| Legacy v1 implementation | `0xc65Fd5A0D9b2F20672FB01A2C21e0F628079bEF6` | `CoinFlipGame` v1, 20,161 bytes; same `_resolveFlip` weakness; behind two unused proxies |
| Legacy proxies | `0x26a1ae7d394cebcaa2206156f154b138e9bd7050`, `0xb439e7b6e22b2c6a7839da4b3aabab995518783f` | zero native/USDT/MAT, `nextFlipId=1`, `activeFlipCount=0` |
| Deployer EOA | `0x2ffb0b046adf12e98a2391f69d1a31af3e2cfa1a` | nonce 5, created all 5 contracts (nonce 0 v1 impl, 1 & 2 legacy proxies, 3 v2 impl, 4 current proxy) |
| Owner/feeRecipient EOA | `0x8C5e70A65F6Ad1cAe7f9F242e43eE40116d5AF43` | code length 0, nonce 10 |

Custody at pin: `0.082593758515683156` native (BNB) + `11.020000` USDT (6d) + `10.349434777777776999` MAT (18d); `pendingWithdrawals`/`sessionBalances` are the matching liabilities; no active flips exist at the pinned block.

## Bug

`acceptFlip(flipId)` both accepts the challenge and immediately resolves the coin flip in the same transaction (`CoinFlipGame.sol:221-245`, `_resolveFlip` `375-416`):

```solidity
function acceptFlip(uint256 flipId) external payable nonReentrant {
    ...
    flip.acceptor = msg.sender;
    emit FlipAccepted(flipId, msg.sender);
    _resolveFlip(flipId, msg.sender);   // resolves and credits payout immediately
}

function _resolveFlip(uint256 flipId, address acceptor) internal {
    uint256 randomness = uint256(keccak256(abi.encodePacked(
        block.prevrandao, blockhash(block.number - 1), block.timestamp, acceptor)));
    address _winner = (randomness % 2 == 0) ? flip.creator : acceptor;
    ...
    flip.winner = _winner;
    flip.resolved = true;
    ...
    pendingWithdrawals[_winner][flip.tokenAddress] += payout;
}
```

Any contract can call `acceptFlip` as the acceptor, then read the public `flips[flipId].winner` (or `getFlip(flipId)`) in the same transaction and revert if it lost. Because the revert reverts the entire transaction, including `acceptFlip`'s state writes and stake transfer, a losing attempt costs only gas and leaves the victim's flip open and unchanged. The attacker retries on later blocks until `randomness % 2 == 1` (acceptor wins, probability ~1/2 per block); on the winning block the transaction is kept, the victim's stake is forfeited, and the attacker contract immediately calls `withdraw` to collect `2X - fee`.

The outcome is fully caller-checkable inside the transaction, so no randomness prediction is required. (Secondary weakness: the "randomness" itself is low-entropy on Matchain — `block.prevrandao`/mixHash was observed as structured values like `0x01f40102...0096`, `0x00000102...01c2`, `0x00fa0102...03b6` across blocks 189735090–189735117, with coarse timestamps — but the selective-revert path exploits atomicity, not prediction.)

## Path

1. Victim calls `createFlip(token, X)` (native or USDT/MAT) → open flip with `creator=victim`, `acceptor=0`, `amount=X`, stake transferred to the game contract.
2. Attacker deploys/uses a helper contract with `acceptFlip{value:X}(flipId)` + `if (getFlip(flipId).winner != address(this)) revert Lost(); GAME.withdraw(token);`.
3. On a losing block the helper reverts; the whole call (including `acceptFlip`) rolls back. Victim's flip remains open; attacker's stake remains in the helper. Only gas is spent.
4. The attacker repeats across blocks (`vm.roll/vm.warp/prevrandao` vary) until the computed winner is the helper.
5. On a winning block the call succeeds: `flip.winner = helper`, `resolved=true`, `pendingWithdrawals[helper] += 2X - fee`, `pendingWithdrawals[feeRecipient] += fee`, and `withdraw` transfers the payout. The victim's `X` is gone.

## Before / after state (Matchain fork, block 189735117)

**Native (1 native unit stake; `feeBP=50` → fee = 1% of stake):**
- Before: victim balance 1e18; attacker helper balance 1e18; `activeFlipCount=1`; contract balance `base + 1e18`; flip `resolved=false, acceptor=0`.
- Losing attempt (reverts): flip still `resolved=false, acceptor=0`; `activeFlipCount=1`; attacker balance still 1e18; contract balance still `base + 1e18`; victim pending 0.
- Winning attempt (kept): flip `resolved=true, winner=helper, acceptor=helper`; `activeFlipCount=0`; attacker helper balance = `payout = 2e18 - 0.01e18 = 1.99e18` (net **+0.99e18** vs its 1e18 start); `pendingWithdrawals[feeRecipient] += 0.01e18`; victim balance 0 / victim pending 0; contract balance `base + fee`.

**USDT (10 USDT stake, 6 decimals):**
- Before: victim 10,000,000; attacker helper 10,000,000; game 11,020,000 (pin) + 10,000,000.
- Losing attempt: revert; flip open; attacker still 10,000,000; game unchanged.
- Winning attempt: attacker receives `19,900,000` (19.9 USDT), net **+9.9 USDT**; victim loses 10 USDT; feeRecipient accrues `100,000` (0.1 USDT); game final balance = pin 11,020,000 + 100,000 = 11,120,000.

Both scenarios executed on the forked deployed proxy bytecode (no reimplementation) in `waves/wave_23/work/p2pflip/fuzz/test/P2PFlip.t.sol`:
`test_selectiveRevertNativeAttack` and `test_selectiveRevertERC20Attack` pass; `testFuzz_selectiveRevertAlwaysLeavesVictimOpenUntilWin` passed 1,000 fuzz runs.

## Economics

Fee = `floor(2X * 50 / 10000) = 0.01 X` (1% of stake). On success attacker receives `2X - 0.01X = 1.99X`, after paying `X` stake → **net +0.99X**; victim loses `X`; feeRecipient gains `0.01X`.

- USDT minimum flip stake is 1 USDT (`minERC20Stake[USDT] = 1_000_000`), so minimum victim loss is 1 USDT and attacker net is **+0.99 USDT** per successful flip (minus gas).
- Matchain gas price at pin: `1,000,000 wei/gas` (base fee 0). A helper `acceptFlip` + winner read + withdraw costs roughly ~250–500k gas ≈ `2.5e11–5e11 wei` ≈ 0.00000025–0.0000005 native (negligible versus 0.99 USDT). Losing attempts cost only gas.
- Expected attempts to first win ≈ 2 blocks (~1–2 seconds on Matchain); attacker capital is never at risk: losing attempts revert and return the stake; a flash loan also reverts cleanly on a losing attempt (or the attacker uses own dust).
- Gate: **requires an open flip created by another player** (`activeFlipCount=0` at pin; no live victim flip exists at block 189735117). The protocol is live (`nextFlipId=460`, recent historical flips), and every new flip created by any player is immediately stealable by this path. There is no victim-side action beyond normal `createFlip`.

## PoC / reproduction

- Harness: `research/campaigns/remaining-defi-categories/waves/wave_23/work/p2pflip/fuzz/`
  - `src/SelectiveAcceptor.sol` — attacker wrapper with `attackNative` / `attackToken` that checks `getFlip(id).winner` and reverts `Lost()` on loss.
  - `test/P2PFlip.t.sol` — live fork tests at Matchain block 189735117 (`test_selectiveRevertNativeAttack`, `test_selectiveRevertERC20Attack`, `testFuzz_selectiveRevertAlwaysLeavesVictimOpenUntilWin`, `test_pinnedStateAndAuthority`, `test_cancelAndHonestResolutionAccounting`).
  - `evidence_test.log` — 5/5 pass; fuzz 1,000 runs.
- Command:
  ```bash
  cd research/campaigns/remaining-defi-categories/waves/wave_23/work/p2pflip/fuzz
  forge test --fork-url https://rpc.matchain.io --fork-block-number 189735117 \
    --match-path test/P2PFlip.t.sol -vv
  ```

## Risks / limitations

- Current live state has zero open flips; the exploit is a **live core-path vulnerability** that fires on the next third-party flip, not a drain of already-pending withdrawals/session balances (those are keyed to `msg.sender` and not directly touchable).
- Same `_resolveFlip`/`acceptFlip` code exists in v1 implementation `0xc65F...`; its two proxies hold zero value and `nextFlipId=1` (unused), so no current value there.
- Block producers/relayers could censor a specific retry, but the attacker can use a fresh helper/address and retry across blocks; no protocol-side mitigation exists (no commit-reveal, no delayed settlement, no EOA-only check).

## Fix direction

Do not resolve inside the acceptor's transaction in a way the acceptor can inspect and revert. Use a commit/reveal or delayed resolution where the random seed is fixed and outcome can only be settled later by a third party/keeper without the acceptor's transaction choosing to revert (or make acceptance non-reverting with a pull-based outcome the acceptor cannot selectively cancel), and replace the predictable `prevrandao/blockhash/timestamp` seed with a verifiable randomness source (VRF/commit-reveal with domain separation).
