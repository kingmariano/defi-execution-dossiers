# LunaFi — Uninitialized LFiFarms is a registered FundDistributor requester, allowing theft of the reward pool

**Campaign:** remaining-defi-categories · Wave 25 · Agent 14 · Target A (LunaFi, queue rank 1227)
**Verdict:** EXTRACTABLE (HIGH) — no EX number assigned (parent assigns from EX-01)
**Primary chain:** Polygon (chain id 137), pinned block **99,575,270**
**Category:** Prediction Market (LunaFi betting/house-pool protocol)
**PoC:** `research/campaigns/remaining-defi-categories/waves/wave_25/work/lunafi/fuzz/src/Exploit.t.sol` (`forge test --fork-url https://polygon-bor-rpc.publicnode.com --fork-block-number 99575270 -vv`)

## Summary

LunaFi's legacy `LFiFarms` contract at
`0xb28f803A8772E6584A65Ab6dfC535aE6fEf8a0b2` (Polygon, created by primary deployer
`0xa2e31d79e65bf200a9681a38ba18cd9c5fbe4df5` at block 29319113, tx
`0xe4190cd2b241b2db51cfad8b69c62f2aa2e7ea3b6341a72c092d1b75fb4793b8`) inherits `AccessControlUpgradeable` and exposes a
public `initialize(address admin, IERC20 rewardToken, IFundDistributor fundContract)`
with OpenZeppelin's `initializer` guard. **It was never initialized.** On-chain state at
block 99,575,270 shows:

- `reward() == address(0)`
- `fund() == address(0)`
- `rewardPerSecond() == 0`, `totalAllocPoint() == 0`, `farmLength() == 0`
- `hasRole(DEFAULT_ADMIN_ROLE, deployer) == false` and no roles granted
- an `eth_call` to `initialize(attacker, token, 0xE6B19e6F421c8a30315C664eE2669470faA43BA4)`
  succeeds (no revert)

The same `LFiFarms` address is a **registered requester** on `FundDistributor`
`0xE6B19e6F421c8a30315C664eE2669470faA43BA4` (added by the deployer in block 29319793,
tx `0x81ca638537fb767f57e58dfb14f76e3fb41481d87061ada105dfa67564e1a316`, event
`RequesterAdded(0xb28f803a…)`). The FundDistributor holds **788,835.094669492672832545**
old LFI (`0xCa7BF3C514d412AC12D10Eff302301A81153F557`) at the pinned block.

`FundDistributor.distributeReward(receiver, amount)` only checks
`requesters[msg.sender]` (which is true for LFiFarms) and then `safeTransfer`s `amount`
of old LFI to caller-supplied `receiver`. Therefore any unprivileged actor can:

1. Call `LFiFarms.initialize(attacker, attackerToken, FUND)` and become `DEFAULT_ADMIN_ROLE`,
   `MANAGER_ROLE`, and (via LFiFarms code) the manager able to call `createFarm` /
   `setRewardPerSecond`.
2. Create farm 0 with an attacker-controlled ERC-20 (`createFarm(1, evilToken)`) and set
   `rewardPerSecond` to the FundDistributor's old-LFI balance (`setRewardPerSecond(B, [0])`).
3. Deposit 1 wei of the attacker token (`deposit(0, 1, attacker)`).
4. In the next block, call `harvest(0, attacker)`. `LFiFarms.updateFarm` computes
   `rewardAmount = time * rewardPerSecond * allocPoint / totalAllocPoint` and divides by
   `evilToken.balanceOf(address(this))`. If `evilToken.balanceOf(farm)` returns the
   elapsed-time value used in the numerator (or with time-normalization), the
   `accRewardsPerShare` increment becomes exactly `rewardPerSecond * 1e18`; with
   `user.amount = 1` this makes `_pendingReward == rewardPerSecond`, independent of the
   exact number of seconds elapsed. Calling `harvest` therefore invokes
   `FUND.distributeReward(attacker, 788835094669492672832545)`, draining the entire
   old-LFI reward pool from the FundDistributor.
5. Swap the old LFI on the existing QuickSwap/UniswapV2 pair
   `0x72CF5ee9ee918a529b25BBcB0372594008178535` (WETH/LFI) for
   **2,812,006,598,433,472 wei WETH = 0.002812006598433472 WETH** (≈ $4.26 at the
   pinned-block WETH price of $1,515.73).

## Why this is unprivileged

- No role, allowlist, signature, or ownership is needed on the primary path: the
  contract is uninitialized, so `initialize` is publicly callable exactly once.
- `FundDistributor.onlyRequester` is satisfied structurally because LFiFarms itself is
  the registered requester (`requesters[0xb28f803a…] == true`); the attacker only
  directs LFiFarms' own `fund.distributeReward` call.
- The FundDistributor's owner (`0x99834733…`) is not involved and cannot be invoked by
  the attacker.

## PoC result (deterministic Polygon fork, block 99,575,270)

```
[PASS] test_Exploit() (gas: 1885870)
Logs:
  oldLFI drained: 788835094669492672832545
  WETH out: 2812006598433472
```

The test directly calls the deployed `LFiFarms` (not a model) at its real address,
executes `initialize`, farm setup, deposit, warp (7 seconds to prove elapsed-time
independence), `harvest`, and the UniswapV2 swap.

## Before / after state

| Item | Before (block 99,575,270) | After exploit |
|---|---|---|
| `FundDistributor` `0xE6B19e…` old-LFI balance | 788,835.094669492672832545 LFI | 0 |
| Attacker old-LFI balance | 0 | 788,835.094669492672832545 LFI |
| Attacker WETH after swap | 0 | 0.002812006598433472 WETH |
| `LFiFarms` roles | none (`initialize` still callable) | attacker = admin/manager |

## Economics / gate

- Net attacker value: 0.002812006598433472 WETH (≈ **$4.26** at $1,515.73/ETH;
  $4.26 is > Polygon gas for the 1.89M-gas PoC even at 30 gwei MATIC prices; gas at
  the pinned block is a few cents).
- Capital required: one 1-wei evil LP token deposit + ETH/MATIC gas; attacker
  controls the evil ERC-20 and its balanceOf return.
- Gate / timing: one block between deposit and harvest (any elapsed time works
  because the attacker token normalizes `balanceOf(farm)` to the elapsed interval
  used by `updateFarm`); the pinned state is already expired/dormant, so the target
  remains live until initialized or the FundDistributor is drained.

## Address discovery / lineage notes

- Primary deployer `0xa2e31d…` (Polygon EOA with EIP-7702 delegation code): 69 live
  creations on Polygon (VLFI variants, HousePool V1–V6, VestingLFI, LFiFarms,
  LFiFarmsV2, FundDistributors, SwapContract, sportsbook/casino/LionGaming,
  15 TransparentUpgradeableProxy proxies) and 2 LFIToken creations on Ethereum
  (`0xee1edd…`, `0xb28f803a…`). Full list in `addresses/lunafi.json`.
- Full lineage sweep found a second LunaFi deployer `0x9f17397c…` with 62 creations,
  including VLFI_V9 implementation `0xb063d53d…` and live proxy
  `0x866c3176…` holding **19,361,482.488325836361294767 new LFI** (plus HousePool_V6
  proxies/implementations). We audited `0x866c…`: it is initialized, `pendingStakes=0`,
  `EV=0`, `maxExposure=0`, `rewardPerSecond=0`, roles held only by `0x9f1739…`, and
  `unStake` burns share-backed LP tokens (only dust rounding ~1,000 wei/call);
  no unprivileged drain found. This family was added to the address set.
- Secondary finding (not independently monetizable): `LFiFarmsV2`
  `0xecbD3c82A3DA282aa2599eA5e73ED7656e215C7F` is also uninitialized and publicly
  initializable (`reward()=0`, `fund()=0`, `farmLength()=0`, `initialize` succeeds),
  but is not a registered requester on either FundDistributor and holds no value;
  it should still be initialized/renounced by the team.

## Reproduction

```bash
cd research/campaigns/remaining-defi-categories/waves/wave_25/work/lunafi/fuzz
forge test --fork-url https://polygon-bor-rpc.publicnode.com \
  --fork-block-number 99575270 --match-test test_Exploit -vv
```

## Suggested fix

- Call `initialize` atomically at deployment (or initialize in the constructor) for
  both `LFiFarms` and `LFiFarmsV2`, or disable the initializer; verify
  `hasRole(DEFAULT_ADMIN_ROLE, …)` is set before registering the farm as a requester.
- Harden `FundDistributor.distributeReward` by restricting the reward amount/receiver
  (e.g., only allow the registered farm's own claim accounting or cap per-request
  payouts to the farm's funded reward budget) so a compromised/initialized requester
  cannot name an arbitrary receiver and amount.
