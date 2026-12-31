# xApp — transferable staking-receipt ERC20 with un-checkpointed reward debt lets a fresh address retroactively claim the entire funded XFI reward pool

**Protocol:** xApp (`slug: xapp`, queue/audit rank 3438, DefiLlama id 6131).
**Track:** `staking-restaking` / category Staking Pool.
**Chain:** CrossFi EVM chain id 4158 (`crossfi-mainnet-1`), state read at Tendermint/ABCI height **10,748,935** (block time 2026-09-15T22:00:11.471677161Z; latest height unchanged as of 2026-12-30).
**Primary vulnerable contract:** `StakingRewardsNative` (lpUSD pool, ERC20 receipt `Staked lpUSD` / `slpUSD`) at **`0xBA9826C84304118bd444EFC6980753aA8083b4A4`**, runtime 7,927 bytes, code hash `0xec77897a141bc0972765705e9b5c0141a1f89cfc052c2f977dd321cfbed50a10`.
**Verdict:** **EXTRACTABLE** — confidence **HIGH**. No EX number is assigned here; the parent assigns the campaign EX ID.

> **Summary:** `StakingRewardsNative` inherits OpenZeppelin `ERC20` and lets users transfer the staking receipt token, but it computes rewards from `balanceOf(account)` and never syncs reward debt on receipt transfers (no `_beforeTokenTransfer` / `_afterTokenTransfer` override and no update on `transfer`/`transferFrom`). `earned(account)` uses the receiver's default `userRewardPerTokenPaid[receiver] == 0`. At the pinned state the contract still holds **145.502950933785081638 XFI** and `rewardPerTokenStored = 61,729,294,993,406,982,647,924,909`; the reward period is finished (`periodFinish == lastUpdateTime == 1,753,784,611`), so `rewardPerToken()` equals the stored value with zero further accrual. An attacker stakes **T = 2,357,113,441,022 LP** units (2.0154% of the lpUSD XSwap pair LP supply), transfers the `slpUSD` receipt to a fresh address whose `userRewardPerTokenPaid` is 0, and that fresh address calls `getReward()`: `earned = T * rewardPerTokenStored / 1e18 = 145,502,950,933,771,649,672 wei XFI` is paid out. The fresh address then burns the receipt via `withdraw(T)` and recovers 100% of the LP principal. Net result: the attacker keeps the same T LP tokens and pockets **145.502950933771649672 XFI**, draining the contract to 13,431,966 wei XFI residual. No privileged role, signature, oracle, flash loan or reentrancy is used.

---

## 1. Scope, discovery and lineage

- **DefiLlama:** `/protocol/xapp` id 6131, category Staking Pool, chain CrossFi, `address: null`, module `xApp/index.js`, `deadUrl: true`, TVL series all $0 (pool2 token snapshot empty). Historical adapter `DefiLlama-Adapters/projects/xApp/index.js` (added by commit `62bce88038` 2025-05-02, removed by `ca9a0728f5` "Migrate and refactor CEX adapters" 2026-06-22):
  `tokensAndOwners = [[0x90b71b077BD5b7Ae47a19153Cd8E7BB5b8077E80, 0x96500a433E0b67B3438cf01677E38c9EFDeF4a56],[0xae5BcC1Ef83CC3d3a8f69E9eB5380458eDbC1788, 0xBA9826C84304118bd444EFC6980753aA8083b4A4]]`, `pool2: sumTokens2({chain:'crossfi', resolveLP:true})`.
- **Full deployment set recovered on CrossFi at height 10,748,935** (Tendermint ABCI `/abci_query /store/evm/key` for code/storage, Cosmos LCD for auth `code_hash`/bank balances; EVM JSON-RPC rpc.mainnet.ms is 525 and xfiscan.com is Cloudflare 521, so ABCI is the only readable path):
  1. `0x96500a433E0b67B3438cf01677E38c9EFDeF4a56` — `Staking` (lpXFI **v1**, ERC20 `Staked lpXFI` / slpXFI), runtime 13,853 B, code hash `0x1e5b2d8a9ac0536f39371a52961a4408646be3e76d7c65b2e2eded12042c2429`. Immutables: stakingToken = lpXFI pair `0x90b71b077BD5b7Ae47a19153Cd8E7BB5b8077E80`, rewardsToken = WETH(deBridge) `0xa084d905e3f35C6b86B5e672C2e72B0472ddA1e3`. Holds LP **209,156,172,827,230,342,846**; native XFI balance 404.990618372674090989 XFI.
  2. `0xBA9826C84304118bd444EFC6980753aA8083b4A4` — `StakingRewardsNative` (lpUSD, `Staked lpUSD` / slpUSD), runtime 7,927 B, code hash `0xec77897a141bc0972765705e9b5c0141a1f89cfc052c2f977dd321cfbed50a10`. Immutable stakingToken = lpUSD pair `0xae5BcC...`; native XFI balance **145.502950933785081638 XFI**; receipt totalSupply 85,076,665,833,395; holds LP 85,076,665,833,395.
  3. `0x85ad90c682c732648335367fd49bfaaf4dfd77d4` — newer `Staking` (lpXFI **v2**, `Staked lpXFI` / slpXFI), runtime 15,329 B, code hash `0xe1e747e435cafccf5c0180b8cd9737d166543702f013eb27e806a6c1fbb55d21`; same storage layout slots 0–21 plus slots 22–24 (`minStakeAmount` = 0, two reward-rate cap configs = 0). Holds LP **651,817,029,228,866,340,487**; native XFI balance 1 XFI.
- **LP pairs / tokens:** lpXFI pair `0x90b71b077BD5b7Ae47a19153Cd8E7BB5b8077E80` (token0 minimal-proxy-8bd5 `0x8bd5fe9286b039cc38d9b63865a8e87736382ccf` / token1 WXFI `0xC537D12bd626B135B251cCa43283EFF69eC109c4`; totalSupply 904,765,937,934,597,747,216; reserves 123399742029586357356 / 7925341983542593358005); lpUSD pair `0xae5BcC1Ef83CC3d3a8f69E9eB5380458eDbC1788` (token0 USDC(deBridge) `0x7bbce151...`, token1 minimal-proxy-8bd5 `0x8bd5fe92...`; totalSupply 116,954,370,527,771; reserves 168,017,423 / 90,625,599,069,969,055,674). Both pairs are created by the XSwap factory `0x3ca837175312070f4e4ff64972a199122ee03805` (UniswapV2-style, runtime hash `0x94422cba21f733fd0e3124681f07a9d20638fcda0caa817cb7b32e73e3f6712e`).
- **Lineage (mandatory):** deployer/owner EOA **`0x840ac87f01256245bcd56be53a49445bc4b64eaa`** (auth sequence 268, empty code hash, XFI balance 236,630,170,682,466,276 wei). All 268 nonce-derived CREATE addresses were queried via LCD: **37 contracts with code** across 26 code-hash clusters. Nonce 45 → `0x9650...` (lpXFI v1), nonce 46 → `0xBA98...` (lpUSD), nonce 245 → `0x85ad...` (lpXFI v2). A scan of both LP pairs' `balanceOf` for all 37 deployer-created contracts found only these three holding xApp LP tokens (v1: 209,156e18 lpXFI; lpUSD: 85,076e12 lpUSD; v2: 651,817e18 lpXFI). Other deploys are unrelated ecosystem contracts by the same EOA (tokens/staking/other protocols) with no xApp LP or link; no missing value-holding xApp staking family. Owner/deployer created the three staking contracts directly (no staking factory); xSwap factory creates pairs only. Deployer tx creation hashes are unobtainable because public Tendermint history is pruned before height 10,732,001 and EVM RPC/explorer are dead; CREATE address derivation + code-hash/storage match recovers the current complete set. Full data: `waves/wave_69/work/xapp/recon/lineage.json`, `addresses/xapp.json`.
- **Source equivalence:**
  - `StakingRewardsNative` at `0xBA98...` matches `crossfichain/staking-xfi` branch `audit/fixes` (`contracts/StakingRewardsNative.sol`, solc 0.8.19 optimizer 1000): compiled runtime **7,927 B**, deployed runtime **7,927 B**; 112 diff bytes total = 80 immutable bytes (`stakingToken` patched to `0xae5BcC...`, 4 references) + 32 trailing metadata-hash bytes; **all logic byte-identical** (`work/xapp/recon/equivalence.txt`).
  - `Staking` v1 at `0x9650...` matches branch `audit/fixes` `contracts/Staking.sol`: compiled runtime **13,853 B**, deployed runtime **13,853 B**; 172 diff bytes = 140 immutable bytes (stakingToken `0x90b71b...`, rewardsToken `0xa084d9...`) + 32 metadata bytes; logic byte-identical.
  - `Staking` v2 at `0x85ad...` is a newer variant of the same source (same storage slots 0–21, ABI superset adding `minStakeAmount()`/`setMinStakeAmount(uint256)` at slot 22, two rate-cap configs at slots 23–24 and setter `0x26e86860(uint256,uint256)`; all three config slots are 0). Decompiled with heimdall-rs 0.9.2; only the `StakingRewardsNative` path at `0xBA98...` is relied on for the EXT.
- **Legacy/frontend check:** old `GarageInc/xapp` frontend addresses on testnet (`0x1E1B4c...`, `0xB867C7...`, `0x74f4B6...`) return HTTP 404 (no account/code) on CrossFi mainnet. xApp docs (`docs.crossfi.org/ecosystem/xapp`) describe lpXFI/lpUSD staking, BP, esXFI and WETH rewards, matching the three on-chain contracts. CrossFi current RPC `rpc.mainnet.ms` returns Cloudflare 525 and explorer xfiscan origin 521.

## 2. The bug (state-inconsistency / reward accounting)

Deployed `StakingRewardsNative` (exact logic verified against deployed runtime):

```solidity
contract StakingRewardsNative is IStakingRewardsNative, ERC20, Ownable, ReentrancyGuard, Pausable {
    IERC20 public immutable stakingToken;
    uint256 public periodFinish;        // slot 8
    uint256 public rewardRate;          // slot 9
    uint256 public rewardsDuration = 60 days; // slot 10
    uint256 public lastUpdateTime;      // slot 11
    uint256 public rewardPerTokenStored; // slot 12
    mapping(address => uint256) public userRewardPerTokenPaid; // slot 13
    mapping(address => uint256) public rewards;                // slot 14

    modifier updateReward(address account) {
        rewardPerTokenStored = rewardPerToken();
        lastUpdateTime = lastTimeRewardApplicable();
        if (account != address(0)) {
            rewards[account] = earned(account);
            userRewardPerTokenPaid[account] = rewardPerTokenStored;
        }
        _;
    }

    function earned(address account) public view returns (uint256) {
        return (balanceOf(account) * (rewardPerToken() - userRewardPerTokenPaid[account])) / 1e18
            + rewards[account];
    }
    // stake/withdraw/getReward all use updateReward(msg.sender)
    // transfer/transferFrom are inherited OpenZeppelin ERC20._transfer/_approve with NO updateReward hook
}
```

**Coupled-state invariant broken:** `ERC20 balanceOf(user)` ↔ `userRewardPerTokenPaid[user]` (and `rewards[user]`). Every mutation of the receipt balance must synchronize the reward checkpoint, exactly like a Synthetix `StakingRewards` `_beforeTokenTransfer` hook. `stake`/`withdraw` do sync via `updateReward`, but `transfer`/`transferFrom` (inherited OZ ERC20) move `balanceOf` between addresses without ever touching either user's reward checkpoint. A brand-new address `B` has `userRewardPerTokenPaid[B] = 0`; when `B` later enters any `updateReward(B)` path (`getReward`, `stake`, `withdraw`), `earned(B)` credits `balanceOf(B) * rewardPerTokenStored / 1e18` — retroactive rewards for the entire contract lifetime, even though `B` never staked during any reward period. Conversely the sender `A` retains no claim after transfer (its `balanceOf` is 0), so transferring from a staker to a fresh address converts the entire historical `rewardPerTokenStored` into a fresh-address payout instead of paying the actual historical stakers.

## 3. Pinned state at height 10,748,935

ABCI height **10,748,935**, block time **2026-09-15T22:00:11.471677161Z** (timestamp ~1,789,509,611). `StakingRewardsNative 0xBA98...`:

| Storage/read | Value | Meaning |
|---|---:|---|
| slot 2 `_totalSupply` | 85,076,665,833,395 | = LP balance held by contract |
| slot 5 `_owner` | `0x840ac87f01256245bcd56be53a49445bc4b64eaa` | owner EOA (can pause/set duration/notify, not needed) |
| slot 6 `_status` | 1 | not in reentrancy lock |
| slot 7 `_paused` | 0 | not paused |
| slot 8 `periodFinish` | 1,753,784,611 | 2025-07-29; in the past |
| slot 9 `rewardRate` | 8,674,688,143,004 | wei XFI/sec |
| slot 10 `rewardsDuration` | 1,728,000 | 20 days |
| slot 11 `lastUpdateTime` | 1,753,784,611 | = periodFinish |
| slot 12 `rewardPerTokenStored` | 61,729,294,993,406,982,647,924,909 | 6.1729e25 |
| native XFI bank balance | 145,502,950,933,785,081,638 wei | 145.502950933785081638 XFI |
| block.timestamp (height 10748935) | ~1,789,509,611 | > periodFinish; `lastTimeRewardApplicable() = min(now, periodFinish) = periodFinish = lastUpdateTime` → `rewardPerToken() == rewardPerTokenStored` (zero live accrual) |
| `userRewardPerTokenPaid[FRESH]` | 0 (default) | fresh address never touched the contract |

`Staking` v1/v2 pinned state: v1 `totalSupply` 209,156,172,827,230,342,846, `totalSupplyLP` 2,091,561,728,272,303,428,460,000, `totalSupplyBP` 129,521,221,994,006,443,015,014, `totalSupplyST` 3,693,958,046,967,700,476,088,354, `nativeMultiplierStored` 18,061,026,493,763,399,289,603,109,084,492, `tokenMultiplierStored` 1,000,139,908,260,692,753,114,882,026,469, native XFI 404.9906, WETH rewards token `0xa084...` (not needed for this EX). v2 `totalSupply` 651,817,029,228,866,340,487, `totalSupplyLP` 6,518,170,292,288,663,404,870,000, `totalSupplyBP` 87,920,512,126,573,217,089,587, `totalSupplyST` 9,991,086,033,950,615,493,548, native XFI 1.0, slots 22–24 zero, periodFinish 1,763,803,401 (past). Full snapshot: `work/xapp/recon/xapp_state_evidence.json`.

## 4. Exploit path and before/after state

1. **Capital:** Attacker obtains `T = 2,357,113,441,022` lpUSD pair LP units (2.0154% of LP total supply 116,954,370,527,771), e.g. by minting the pro-rata share of the pair liquidity: ~3.386 USDC (168.017423 USDC reserve × 2.0154%) + ~1.826 minimal-proxy-8bd5 tokens (90.6256 reserve × 2.0154%). This LP is recovered at step 6, so the net capital cost is only gas + tiny add/remove-liquidity rounding.
2. **Stake:** `approve(staking, T); stake(T)`. The `updateReward(msg.sender)` modifier runs first: `rewards[A] = 0`, `userRewardPerTokenPaid[A] = rewardPerTokenStored = RPT`; then `stakingToken.safeTransferFrom` + `_mint(A, T)`. Now `balanceOf(A)=T`, `userRewardPerTokenPaid[A]=RPT`, `earned(A)=0`; contract LP balance = 85,076,665,833,395 + T, `_totalSupply = 85,076,665,833,395 + T`.
3. **Transfer receipt to fresh address B:** `A` calls `slpUSD.transfer(B, T)`. Inherited OZ ERC20 moves `balanceOf` only; `userRewardPerTokenPaid[B]` remains 0; `balanceOf(B)=T`; `earned(B) = floor(T * (rewardPerTokenStored - 0) / 1e18) + 0 = floor(T * RPT / 1e18)`.
   With `T = floor(145502950933785081638 * 1e18 / 61729294993406982647924909) = 2,357,113,441,022`, `earned(B) = 145,502,950,933,771,649,672 wei XFI` (remaining 13,431,966 wei residual in contract, below one wei of linear resolution at this T; the contract cannot pay more because its XFI balance is 145,502,950,933,785,081,638).
4. **Fresh address claims:** `B.getReward()`. Modifier recomputes `rewardPerTokenStored = rewardPerToken() = RPT` (`dt=0` since periodFinished), `rewards[B] = earned(B) = 145,502,950,933,771,649,672`, `userRewardPerTokenPaid[B] = RPT`; body sets `rewards[B]=0` and sends that exact amount via `payable(msg.sender).call{value: reward}("")`. B receives **145.502950933771649672 XFI** without ever having staked.
5. **Recover LP:** `B.withdraw(T)` burns T receipt, transfers T LP pair tokens from contract to B; B's LP principal is fully restored (contract LP balance returns to 85,076,665,833,395; pair balanceOf(B)=T). `earned(B)` is now 0 because paid=RPT.
6. **Result:**

| Item | Before | After |
|---|---:|---:|
| Contract native XFI | 145,502,950,933,785,081,638 wei | 13,431,966 wei |
| Fresh address B XFI | 0 | 145,502,950,933,771,649,672 wei |
| Attacker/B LP pair tokens | T (after setup) | T |
| Contract `_totalSupply` | 85,076,665,833,395 | 85,076,665,833,395 (after stake/withdraw) |
| `userRewardPerTokenPaid[B]` | 0 | RPT (after getReward) |

**Net attacker profit = 145.502950933771649672 XFI**, zero LP loss, no capital lockup beyond one transaction sequence. At the DefiLlama WXFI price on 2026-12-30 (`coins.llama.fi` `crossfi:0xC537...` price **$0.00461898928234609**, confidence 0.99), 145.503 XFI ≈ **$0.6718** (native XFI price proxy); CrossFi gas is negligible (<$0.001), so the extraction is net positive in USD terms. Even if price is discounted 10×, gross is positive; the real limitation is **chain liveness**.

## 5. Secondary observation (not relied on for the verdict)

In `Staking` v1/v2 (audit/fixes source for v1, same storage/ABI family for v2), `compoundBP()` increases `userVariables[msg.sender].balanceLP` and `totalSupplyLP` by accrued BP **without minting** the ERC20 receipt; `withdraw(amount)` burns receipt and subtracts `amount*1e4` from `balanceLP`, leaving the compounded-BP portion as an unbacked phantom `balanceLP`/`totalSupplyLP` position that keeps reward/BP weight after all receipt/LP is withdrawn; `emergencyWithdraw()` attempts `_burn(msg.sender, balanceLP/1e4)` and reverts when `balanceLP > balanceOf` (compounded BP makes them diverge). At the pinned state both v1 and v2 reward periods are finished (`periodFinish < block.timestamp`, `lastTimeRewardApplicable == lastUpdateTime`), so no new native/token rewards accrue and this secondary issue is not currently net-positive; it remains a latent accounting flaw if rewards were ever restarted.

## 6. Risks / caveats

- **Chain liveness:** CrossFi mainnet's latest Tendermint block is height **10,748,935** with block time **2026-09-15T22:00:11Z**, unchanged when checked on 2026-12-30 (~3.5 months stalled); EVM RPC `rpc.mainnet.ms` returns 525 and explorer `xfiscan.com` origin returns 521. The exploit is fully state-proven at the pinned height, but actual execution requires the chain to resume producing blocks / accept transactions. If the chain is permanently halted, the XFI is stranded and no transaction can be broadcast; the verdict records the code/state-proven extraction path at the last readable height, not a claim that a live mempool currently exists.
- **Reward pool is finite:** contract holds 145.502950933785081638 XFI; maximum extractable is 145.502950933771649672 XFI with this T (residual 13,431,966 wei). Multiple fresh addresses can split the claim but cannot exceed balance.
- **Owner/admin:** owner `0x840ac...` can `pause()` staking (not transfer/getReward), `setRewardsDuration` only after periodFinish, `notifyRewardAmount(reward)` payable onlyOwner (could alter balance/rate); owner `setRewardsDuration` has no zero check (revert on next notify) and `notifyRewardAmount` allows `msg.value==0` when `reward>0` (test convenience) but onlyOwner. Owner cannot pause `transfer`/`getReward`/`withdraw` (withdraw not `whenNotPaused`), so owner actions do not block this path unless they drain via a new notify? `notifyRewardAmount` does not allow arbitrary withdrawal, only accounting.
- **LP acquisition:** requires holding T LP (or obtaining via add-liquidity/burn); XSwap pair is a standard UniswapV2 pair and `mint`/`burn` are permissionless; LP capital is recovered.
- **No mainnet broadcasts or private-key actions were performed.**

## 7. PoC and reproduction

- Harness: `research/campaigns/remaining-defi-categories/waves/wave_69/work/xapp/poc/test/XAppRewardTheft.t.sol`
- Foundry config: `.../work/xapp/poc/foundry.toml` (solc 0.8.24, fs read permission `./runtime`, no forge-std)
- Exact deployed runtime bytes fetched from CrossFi ABCI `/store/evm/key` key `0x01 || codeHash`:
  - `work/xapp/poc/runtime/stakingRewardsNative_lpUSD_runtime.bin` (7,927 B, code hash `0xec7789...`)
  - `work/xapp/poc/runtime/xswap_pair_runtime.bin` (8,872 B, code hash `0x94422c...`)
  - Source equivalence proof: `work/xapp/recon/equivalence.txt`
- Pinned storage slots exactly from height 10,748,935 (`xapp_state_evidence.json`), native balance via Cosmos bank `xfi` denom, block `vm.roll(10748935+1)`, `vm.warp(1789509611)`; exact pair slot0/1/5/6/7/8 and contract slots 2,3,4,5,6,8,9,10,11,12 set on the etched runtimes.
- Reproduce from `work/xapp/poc`:
  - `forge test --fuzz-runs 1000 -vv` — **3 tests pass**:
    - `test_exploit_transferReceiptToFreshAddressRetroactiveRewards()` — logs `stolen_xfi_wei: 145502950933771649672`, `staking_residual_wei: 13431966`, asserts fresh address earns/payouts exactly 145.502950933771649672 XFI, contract balance drops accordingly, LP T is returned, residual 13,431,966 wei.
    - `testFuzz_receiptTransferRetroactiveReward(uint64)` — **1,000 fuzz runs**, random T ∈ [1, 2,357,113,441,022], asserts `earned(FRESH) == floor(T*RPT/1e18) > 0`, `getReward()` pays it, `earned` clears to 0, `withdraw(T)` returns all T LP.
    - `test_patched_control_noRetroactiveReward()` — control: same stake+transfer state but setting fresh receiver's `userRewardPerTokenPaid = RPT` (simulating a proper `_beforeTokenTransfer` sync) makes `earned(FRESH) == 0`, confirming the accounting driver is the missing checkpoint sync.
- Log: `work/xapp/evidence/poc_test.log`; result JSON: `waves/wave_69/results/xapp.json`; address set/lineage: `addresses/xapp.json`, `work/xapp/recon/lineage.json`.
