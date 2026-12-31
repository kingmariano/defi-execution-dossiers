# OneDollarDCAE — Permissionless `executeInvestment` caller reward siphons up to ~9% of user principal per execution; `burnForFee` skips holding-time ramp for non-depositors

- **Protocol:** OneDollarDCAE ($DCAE) — DCA Tools / `farm-leverage` track (wave 26 agent 12; queue rank 1273)
- **Chain:** Arbitrum One (chain id 42161), single chain, live at `0xa87619defaa9b63f5d78ea69a4fbadea7341347e`
- **Pinned block:** `536128538` (timestamp `1798071559`, 2026-12-24 00:19:19 UTC)
- **Verdict:** **EXTRACTABLE — HIGH** (conditional on a user depositing into the next batch slot; see gate)
- **No EX number assigned** (parent assigns campaign EX IDs from EX-01)
- **PoC:** `research/campaigns/remaining-defi-categories/waves/wave_26/work/onedollardcae/fuzz/test/OneDollarDCAE.t.sol`
- **Evidence log:** `research/campaigns/remaining-defi-categories/waves/wave_26/work/onedollardcae/fuzz/evidence/onedollar_forge_test.log`

## Addresses (Arbitrum, verified)

| Role | Address | Evidence |
|---|---|---|
| **OneDollarDCAE main** | `0xa87619defaa9b63f5d78ea69a4fbadea7341347e` | 15,320 B, runtime hash `0x4d04897c9db31714c4dd372e1cb3caa18ba9e4a379777dab4107ccc422cca35f`; Arbiscan verified `OneDollarDCAE` v0.8.28 (creation bytecode + source match GitHub `xiaopao2025/OneDollarDCAE/contracts/OneDollarDCAE.sol`); created by EOA `0x73f58434fa4cf7dc8af19411015781231476b21e` tx `0xe7a29480...29fb3` block 305469991 |
| **Oracle** | `0xf0a358c3eb979f7efbb2fd5f69899eadaec97d80` | 2,339 B, runtime hash `0xc7420e0d0f6e548feae67309436795bac7e6f651625978404c4c282d80c4dbf2`; verified `Oracle` v0.7.6; same deployer tx `0x30234a36...60ec` block 305469223; `pool()` = `0xc473e2aEE3441BF9240Be85eb122aBB059A3B57c` (Uniswap V3 USDC/WETH 3000); `getTwap(1800)` = `1522084807` at pin |
| **DCAE token** | `0x0c083720131a22f576815ee6a691c7ed94e86ab3` | 4,289 B, runtime hash `0x2e9baa88de0e965ec1402dfe2257c62a7aab2e83b0ba7158356126ae06ff4936`; ERC20 `DCA WETH`/`DCAE`, 18 decimals, `owner()=main`; created internally by main constructor in tx `0xe7a29480...` (Etherscan `contractFactory=0xa87619...`); supply 40447869872863418 raw held by two users + sink `0x0000000009ae004a920069b8e1a189b82403a130` |
| Dependencies | USDC `0xaf88d065e77c8cC2239327C5EDb3A432268e5831`, WETH `0x82aF49447D8a07e3bd95BD0d56f35241523fBab1`, Uniswap V3 SwapRouter `0xE592427A0AEce92De3Edee1F18E0157C05861564`, Uniswap V3 Factory `0x1F98431c8aD98523631AE4a59f267346ea31F984` | immutables in main/Oracle; code hashes identical on `arb1.arbitrum.io/rpc`, `arbitrum-one.public.blastapi.io`, `arbitrum.publicnode.com` |

Lineage: deployer EOA `0x73f584...` nonce 3, only 4 txs (incoming funding, Oracle CREATE, OneDollarDCAE CREATE, outgoing USDC transfer to first user `0x1210...`); no factories, no other contracts. Full lineage in `addresses/onedollardcae.json`.

Pinned state (block 536128538):
- `totalUsers = 2`; batch 1 has exactly 2 historical users (`0x1210...` and `0x2c29...`), both `balance = 0` today; both remain in `batches[1].users` forever. `userInfo(0x1210).investAmount=1e6`, `rewardRatio=100`; `userInfo(0x2c29).investAmount=3e6`, `rewardRatio=100`, `wETH=1064582448554677`. Contract `userInfo(address(0xa876...)).wETH = 22607220400310`; actual contract WETH balance = `1087189668954988` wei (= user2 + contract accounting, 1 wei rounding); USDC balance = `0`. Batch 1 last executed in block 332852026 at timestamp 1746284413; `nextInvestmentTime` was then set to 1746370813 (2025-05-04), far before the pin timestamp 1798071559, so batch 1 is immediately eligible once a valid investor exists. DCAE `totalSupply = 40447869872863418`; holders `0x1210...`=39376646540352013, `0x2c29...`=1064582448554677, sink `0x0000000009ae...`=6640883956728 (sums exactly to supply).

## Bug / root cause (deployed code, verified source)

`OneDollarDCAE.executeInvestment(uint256 batchNumber)` is **permissionless** — no owner/keeper/role check — and pays the caller out of the users' swapped principal:

```solidity
function executeInvestment(uint256 batchNumber) external nonReentrant {
    Batch storage batch = batches[batchNumber];
    _validateInvestmentEligibility(batch); // only block.timestamp >= nextInvestmentTime && users.length > 0

    (validInvestors, validShares, totalUSDC, totalRewardRatio, investorCount) =
        _processInvestmentBatch(batch);
    // totalRewardRatio = sum of user.rewardRatio (each 50..1000) for valid investors
    ...
    uint256 wETHReceived = _swapExactUSDCForWETH(totalUSDC);

    uint256 rewardAmount = (wETHReceived * totalRewardRatio) /
        (batch.users.length * 10000);                 // 0.00%..10% of swapped principal
    uint256 callerRewardAmount = (rewardAmount * 9) / 10; // 90% of rewardAmount
    uint256 remainingWETH = wETHReceived - rewardAmount;

    userInfo[msg.sender].wETH += uint128(callerRewardAmount);       // free WETH to caller
    userInfo[address(this)].wETH += uint128(rewardAmount - callerRewardAmount);
    ...
    dcaeToken.mint(msg.sender, callerRewardAmount);                 // free DCAE to caller
    for (...) { ... dcaeToken.mint(validInvestors[i], wethAmountsToMint[i]); }
}
```

1. **The reward is carved out of user principal, not protocol fees.** `wETHReceived` is the entire batch USDC→WETH swap output; `rewardAmount` is withheld before `remainingWETH` is split pro-rata by `investAmount`. Every batch execution transfers up to 10% of all users' invested principal to `msg.sender` (90% of rewardAmount) and to the contract (10%). Users' only choice is `rewardRatio` (default 100, min 50, max 1000) — they cannot set it to zero, and it is a user-controlled multiplier that increases the theft if high.
2. **Anyone can be the caller.** There is no role check and no requirement that the caller be a user or have any capital. An attacker can monitor deposits and call `executeInvestment(batch)` as soon as the batch is eligible, receiving WETH + DCAE with zero principal at risk (only gas). Because `nextInvestmentTime` is advanced by exactly 1 day after each execution, the caller can repeat this every day while users keep balances in the batch.
3. **Batch-slot amplification.** `rewardAmount` divides by `batch.users.length * 10000` but sums `rewardRatio` only over valid investors. An attacker can register 27 low-balance accounts (1 USDC deposit each) in the current 30-user batch with `setRewardRatio(1000)`, occupying 27 slots around the two historical zero-balance users; the next real user becomes slot #30 and lands in the same batch. On execution, `totalRewardRatio = 27*1000 + 100 = 27100`, `batch.users.length = 30` → `rewardAmount = 9.0333%` of the swapped principal; 90% of that (8.13% of swapped WETH, about **$83 on a 1000 USDC victim**) goes to an attacker caller address that never deposited. The 27 filler deposits (27 USDC total) are themselves invested and mostly recovered; net attacker profit comes from the victim's 1000 USDC (about +$80 net after their 27 USDC opportunity cost and gas, before DCAE value). The attacker can also simply call on any naturally occurring batch (default ratio 100 → caller takes 0.9% of swapped principal) with zero set-up.
4. **Secondary state bug — `burnForFee` has no caller burn-time initialization / holding ramp for non-depositors.** `_validateBurnEligibility` only checks `currentTime > user.burnTime`; for an address that never called `depositUSDC`, `user.burnTime == 0`, so `holdingTime = block.timestamp - 0` → `maxPeriods = 6` → full **112%** multiplier immediately, instead of the depositor path (initial `burnTime = deposit time + 30 days`, first burn multiplier 40%). A caller-only attacker who received DCAE from `executeInvestment` can `approve(main, max)` then `burnForFee()` immediately and burn the caller DCAE for extra WETH from `userInfo[address(this)].wETH`; the same bypass applies to any DCAE transferred to a fresh address. This amplifies the caller-reward path and breaks the documented 30-day/holding-time vesting.

## Path (forked Arbitrum, block 536128538)

State at pin: `totalUsers=2`, both batch-1 users have zero USDC balance, contract USDC=0, contract WETH `1087189668954988` wei, DCAE supply `40447869872863418`.

1. Attacker creates 27 filler addresses (`filler0..26`); each is dealt 2 USDC and calls `USDC.approve(main, max)`, `depositUSDC(1e6)` (1 USDC), then `setRewardRatio(1000)`. `totalUsers` moves from 2 to 29; all 27 are appended to `batches[1].users` (batch 1 has 30 slots; 2 historical + 27 = 29).
2. Victim is dealt 1000 USDC, approves, calls `depositUSDC(1000e6)` then `setInvestAmount(1000e6)` (default ratio 100). Victim becomes user #30 in batch 1; batch 1 now full. `userInfo(victim).balance = 1000e6`; `batch.users.length = 30`.
3. Zero-capital attacker address `caller` (never deposited; `userInfo(caller).burnTime=0`) calls `executeInvestment(1)`; batch 1's `nextInvestmentTime` is 1746370813 << pin timestamp.
4. Contract computes valid investors = 28 (27 fillers + victim; two old users skipped due balance 0), `totalUSDC = 27*1e6 + 1000e6 = 1027e6`, `totalRewardRatio = 27*1000 + 100 = 27100`.
5. Uniswap V3 router exactInputSingle swaps 1027 USDC → WETH (0.3% pool fee; 30-min TWAP minOut from `Oracle.getTwap(1800)=1522084807` checks ~0.667 WETH minimum). `wETHReceived` = **0.672062210144998758 WETH** (`672,062,210,144,998,758` wei; exact value from PoC log).
6. `rewardAmount = wETHReceived * 27100 / (30*10000) = 9.0333% * wETHReceived`; `callerRewardAmount = 90% * rewardAmount = 8.13% * wETHReceived` is credited to `userInfo[caller].wETH` and minted as DCAE to `caller`; contract keeps 0.9033% as its own wETH accounting; `remainingWETH = 90.9667% * wETHReceived` is split by investAmount: victim gets `remaining * 1000/1027 ≈ 88.6% * wETHReceived`, fillers get `remaining*27/1027 ≈ 2.39%`.
7. `caller` withdraws WETH via `withdrawWETH()` (or holds it), and can burn the caller DCAE immediately via `burnForFee()` because `burnTime=0` (secondary bug) to take additional contract-accounted WETH. The attacker can repeat with a fresh batch / new eligible day.

## Before / after state (fork block 536128538; exact numbers from PoC)

| Item | Before (fork block 536128538) | After attacker `executeInvestment(1)` / caller withdrawal |
|---|---:|---:|
| Victim USDC balance (after deposit) | 0 (deposited 1000 USDC into main) | 0 (fully invested, `userInfo(victim).balance = 0`) |
| Contract USDC balance | 1,027,000,000 raw (1027 USDC: 27 fillers + 1000 victim) | 0 (all swapped) |
| Contract WETH balance | 1,087,189,668,954,988 wei | 673,149,399,813,953,746 wei immediately after `executeInvestment` (= previous + `wETHReceived` 672,062,210,144,998,758); **618,510,742,129,165,348 wei** after caller `withdrawWETH()` (−54,638,657,684,788,398). Contract holds all remaining user WETH entitlements. |
| Victim credited `userInfo(victim).wETH` | 0 | **595,280,029,693,509,124 wei** (0.595280029693509124 WETH) |
| Victim fair pro-rata share before caller/contract cut | — | **654,393,583,393,377,563 wei** (0.654393583393377563 WETH) |
| Victim shortfall (principal diverted) | — | **59,113,553,699,868,439 wei** (0.059113553699868439 WETH; 8.796% of WETH received) |
| Caller `userInfo(caller).wETH` credit | 0 | **54,638,657,684,788,398 wei** (0.054638657684788398 WETH; 8.13% of WETH received) |
| Caller WETH token balance after `withdrawWETH()` | 0 | **54,638,657,684,788,398 wei** |
| Caller DCAE gain (`dcaeToken.balanceOf(caller)`) | 0 | **54,638,657,684,788,398 wei** (same raw amount; minted by executeInvestment) |
| 27 filler accounts combined WETH credit | 0 | **16,072,560,801,724,751 wei** (0.016072560801724751 WETH) |
| Contract own `userInfo(address(this)).wETH` credit | 22,607,220,400,310 wei | 28,678,182,365,286 wei (+6,070,961,964,976 wei = 10% of rewardAmount; 0.9033% of WETH received) |
| `rewardAmount` withheld from investors | — | **60,709,619,649,764,887 wei** (0.060709619649764887 WETH = 9.03333% of WETH received) |
| DCAE totalSupply | 40,447,869,872,863,418 wei | **increases** by `wethAmountsToMint` minted to each of the 27 fillers + victim (source: `dcaeToken.mint(validInvestors[i], wethAmountsToMint[i])`) plus caller mint **54,638,657,684,788,398 wei** (PoC-logged caller gain); exact post-total not emitted by PoC |

## Economics

- Victim principal invested: **1000 USDC**; filler principal: 27 USDC (attacker-owned, largely recovered).
- Gross diverted from investor pro-rata to caller+contract: `rewardAmount = 9.0333%` of swapped WETH. Caller gets 90% of that, contract 10%.
- At pin ETH≈$1,522.08 (USDC/WETH TWAP `1.522e9` raw; Uniswap pool), WETH received from 1027 USDC = **0.672062210144998758 WETH ($1,022.94)**. Caller WETH credit = **0.054638657684788398 WETH ($83.16)** (8.13% of swapped WETH); victim shortfall vs no-cut pro-rata = **0.059113553699868439 WETH ($89.98)**; contract cut = 0.006070961964976489 WETH ($9.24); 27 fillers combined = 0.016072560801724751 WETH ($24.46). Attacker group (caller + 27 fillers) receives 0.070711218486513149 WETH ($107.63) against 27 USDC spent → **net ≈ +$80.63** (≈ +$80.5 after ~$0.03 gas), plus caller DCAE (burnable via secondary bug; not required). Zero capital for the caller; fillers' 27 USDC is the only temporary capital and is largely recovered after execution.
- Gas: Arbitrum execution of `executeInvestment` ~0.5–1.0 M gas at ~0.02 gwei ≈ 0.00002 ETH (~$0.03); negligible vs $80.
- **Gate / trigger:** requires a victim depositor to land in the attacker-prepared batch (or any batch with funded users). The current state has `totalUsers=2`, both balance 0, contract USDC=0, so there is no immediate funded batch at pin; the extraction is conditional on a new user deposit (named event). Attacker can pre-position 27 accounts at any time before a victim's first deposit (total cost 27 USDC, recoverable); once victim deposits, attacker calls `executeInvestment(1)` immediately. No role, signature, oracle, allowlist, flash loan, bridging or slippage control is needed; the only gate is the victim deposit.

## PoC / reproduction

```bash
cd research/campaigns/remaining-defi-categories/waves/wave_26/work/onedollardcae/fuzz
forge test -vv   # test file forks Arbitrum at pinned block 536128538 via blastapi archive in setUp()
```

Tests in `test/OneDollarDCAE.t.sol` (all against deployed main `0xa876...`, USDC, WETH, DCAE on Arbitrum fork):
- `test_callerRewardTheft_victim1000USDC` — full 27-filler + victim + zero-capital caller execution, asserts caller WETH > 0, caller DCAE > 0, victim `balance=0`, and victim credited WETH < fair pro-rata share (logs exact values).
- `test_burnForFee_uninitialized_burnTime_maxMultiplier` — caller-only address gets DCAE from `executeInvestment`, approves, calls `burnForFee` immediately (no 30-day wait) and receives WETH.
- `testFuzz_callerRewardScalesWithVictim` — fuzz victim amount 10–1000 USDC; caller WETH gain > 0 every run.

## Risks / limitations

- **Victim-dependent (conditional):** no funded USDC batch exists at pin (`executeInvestment` currently reverts `No funds to invest` because both batch-1 users have balance 0). The finding requires a new user deposit; the caller itself cannot create net-positive value from its own funds (self-funded execution loses the 0.3% swap fee + 0.1% reward cut). The attacker can pre-fill 27 batch slots in advance for 27 USDC recoverable, leaving exactly one slot for the next depositor; any real user depositing into batch 1 after 27 attacker accounts becomes the victim. If users deposit through a different frontend/batch order the attacker can adapt (fill to 29 totalUsers) at gas-only cost per account.
- **Token-value limitation:** DCAE has no liquid market; its value is a pro-rata claim on `userInfo(main).wETH` burned via `burnForFee`, so the primary loot is the WETH caller reward (8.13% of swapped principal in the amplified case; 0.9% default); DCAE burn adds ~0.0005 ETH in the 1000 USDC test, not required for profitability.
- **Current TVL dust:** only 0.001087 WETH and 0 USDC sit in the contract at pin; the profitable path is against new depositor principal. OneDollarDCAE's only live user activity was historical (user1 executed 81 daily investments in 2025 and withdrew; user2 still has 0.001064 WETH entitlement and 0.001064 DCAE).
- **No admin/privileged path used:** deployer has no remaining role in the contract (all functions permissionless/ownerless); DCAE mint only by main; no upgradeability.

## Fix direction

- Remove/route the caller reward: pay any keeper incentive from a disclosed protocol fee/budget rather than from user principal; require caller to be a registered keeper or make reward amount 0/fixed tiny; never compute reward from user-set `rewardRatio` and user `wETHReceived`.
- Cap `rewardAmount` at a small explicit basis-point floor (or 0) and exclude invalid/zero-balance users consistently; make `totalRewardRatio` bounded independent of batch membership; prevent user-set ratio from increasing caller cut.
- Initialize `userInfo[msg.sender].burnTime` on first interaction / require a depositor-relative holding period before `burnForFee` and include the transfer-received timestamp; do not let `burnTime == 0` yield max holding multiplier.
- Add tests asserting `sum(investorWETH) + rewardAmount <= wETHReceived` with caller reward = 0/limited, and that non-depositor callers cannot extract principal.
