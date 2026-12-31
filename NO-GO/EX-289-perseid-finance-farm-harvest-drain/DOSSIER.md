# Perseid Finance — repeated permissionless `harvest()` drains the entire PED reward balance via discontinuous reward-debt branch (`perseid-finance-farm-harvest-drain`)

- **Protocol:** Perseid Finance (Scroll; chain id 534352; DefiLlama slug `perseid-finance`, category Leveraged Farming, deprecated/dead)
- **Track:** `farm-leverage`
- **Status:** EXTRACTABLE (no EX number assigned; parent assigns campaign EX ID)
- **Primary contracts (Scroll, pinned block 37,304,000, hash `0x331fde84f548121e330a8207311c9ba73163661e82f9c6012c7a238c7f72da77`, timestamp `1,798,434,338`):**
  - Farm proxy: `0xC692CA3066C84012C616989Bc7fD9659f16DDCFd` (TransparentUpgradeableProxy, admin `0xE87CeDCe6Fc0968fb609AB42DB0Ee3830dFE9676` (ProxyAdmin, owner `0x938cE9DbB4e3ABB3a79919950206De662cCf18B5`))
  - Farm implementation (current): `0x55fc34Fca0756B3E2D605000E5Aeacb196DC6C90` (unverified; runtime 22,416 bytes, keccak `0x1f5ec69ecb33afbaf53c97313923e8cbd9672f08e9b6cba8a0fd3c21b4c7ba19`)
  - Reward token `PED`: `0xfeC65bFB6e5BbCC9ab8aE98f62A8AaB2EA51c495` (Sourcify exact match, solc 0.8.21; 50M fixed supply)
  - Pool-1 vault (PED custody): `0x5b3e4986Ff936e990edA27E47b1D80FdBC80A12e` (holds `912,557.108596039123383207 PED`)
  - Existing staker used in PoC: `0x37F3aCc2Da7A3749a982Ab364F2e7f340476d67A` (holds `896,381.299124309029192989 PED` in `userInfo[1]` at pin)
  - Other related protocol contracts (full 36-row inventory in `research/campaigns/remaining-defi-categories/addresses/perseid-finance.json`): old farm `0xD21De5dDEa60039100A67876932A6Aa418155013` (impl `0x1845a832...`, 4,842,119.3 MMT reward balance), old token `0x34EECCd54c35c52cf012FC427AdD369CdC31252E` (MMT), vesting `0x2B17E2DCDb59386D6Faf41de2A85965293B068f0` (5M PED), `0x66Ff60A25B8d79804940220E940a2C944E4fd102` (500k MMT), ProxyAdmin `0xE87CeDCe6Fc0968fb609AB42DB0Ee3830dFE9676`, 16 vault proxies, 8 implementations.
- **PoC:** `research/campaigns/remaining-defi-categories/waves/wave_39/work/perseid-finance/fuzz/test/PerseidExploit.t.sol` → `test_exploit_harvest_repeated_drain` and `testFuzz_harvest_drain_loop` (1,000 fuzz runs). Local fork log: `work/perseid-finance/evidence/poc.log`.
- **Confidence:** HIGH (fork execution against deployed bytecode/state; exact wei-level state deltas; no admin/privileged role used).

## 1. Bug

The current farm implementation (`0x55fc...`, delegatecalled by the farm proxy `0xC692...`) has a broken reward-debt branch in its pending-reward calculation. The observable behaviour at the pinned block is:

1. `pendingRewardToken(1, staker)` before the first harvest returns `92,300.103446639784131891 PED` for staker `0x37F3...` (amount `896,381.299124309029192989 PED`, old `rewardDebt = 6,324,111.880639282821553116`).
2. `harvest(1, staker)` advances `rewardDebt` to `6,416,411.984085922605685007` (`= amount * accTokenPerShare / 1e18`, the standard MasterChef snapshot).
3. **Instead of returning 0 once `rewardDebt >= accrued` (`amount * accTokenPerShare / 1e18`), `pendingRewardToken` returns `accrued - rewardDebt / 5`.** Immediately after the first harvest this is `6,416,411.984085922605685007 - 6,416,411.984085922605685007 / 5 = 5,133,129.587268738084548006 PED` (exactly `4/5` of accrued).
4. The subsequent `harvest()` calls in this branch do **not** change the user's `rewardDebt` (storage slot 1 stays at `6,416,411.984085922605685007` across repeated calls), so every call recomputes and transfers the same `5,133,129.587268738084548006 PED` until the farm's PED balance is exhausted.
5. `harvest(pid, to)` is permissionless and pays `to`; the branch applies to every user with a nonzero `userInfo[pid].amount`. No owner/role/privileged call is involved.

This is a coupled-state accounting bug: the `userInfo[pid][user].rewardDebt` ↔ `pool.accTokenPerShare` ↔ `pendingRewardToken` relationship is non-monotonic/discontinuous. Standard MasterChef semantics require `pending = max(0, amount * acc / 1e18 - rewardDebt)` and `rewardDebt = amount * acc / 1e18` after every harvest. The deployed branch violates both: it returns a positive value when accrued <= rewardDebt, and fails to advance rewardDebt in the repeated-payment branch.

Supporting decompilation/source artifacts: `work/perseid-finance/recon/heimdall/impl-abi.json`, `impl-decompiled.sol`, `pan-pendingRewardToken.sol`; `work/perseid-finance/recon/`. The implementation is unverified; its ABI and pending logic were recovered via Heimdall/Panoramix decompilation and confirmed dynamically by the fork PoC (no reimplementation assumptions).

## 2. Path and before/after state

Unprivileged actor: any address controlling an existing staker position in the farm (14 nonzero stakers remain in pool 1 at the pinned block; the largest is `0x37F3...` with 896,381.299 PED). No admin, owner, oracle, signature, or special role is required. `harvest(1, to)` can even be triggered by any third party; the payout accrues to `to`. A staker can self-call with `to = self`.

Minimal path:
1. (Precondition) Attacker controls one of the existing staker addresses with `userInfo[pid].amount > 0` — here `0x37F3aCc2Da7A3749a982Ab364F2e7f340476d67A` in pid 1. Fresh accounts cannot create a stake in the current new farm because `tokenPerBlock() == 0`; `deposit()` and `withdraw()` revert `"Farm: not start yet"` (verified in `test_fresh_attacker_cannot_create_stake`). This limits the exploitable actors to the existing stakers, all unprivileged EOAs/accounts (13 EOAs with zero code and one EIP-7702-delegated EOA `0x358ef...` owned by `0x49F5...`).
2. Call `harvest(1, staker)` (directly as staker or permissionlessly via any caller). First call pays `92,300.103446639784131891 PED` and updates `rewardDebt`.
3. Call `harvest(1, staker)` repeatedly. Calls 2–4 each pay `5,133,129.587268738084548006 PED`; call 5 pays the remaining `2,989,055.446193113817910899 PED`.
4. Stop when the farm balance is zero.

Before/after state (pinned block 37,304,000; measured in `test_exploit_harvest_repeated_drain`):

| Quantity | Before | After exploit |
|---|---:|---:|
| `PED.balanceOf(farm 0xC692...)` | `18,480,744.311445967855686808` | `0` |
| `PED.balanceOf(staker 0x37F3...)` | `3.477042464855234852` | `18,480,747.788488432710921660` |
| Staker PED gain | — | **`18,480,744.311445967855686808 PED`** |
| `userInfo[1][staker].amount` | `896,381.299124309029192989` | unchanged (`896,381.299124309029192989`) |
| `userInfo[1][staker].rewardDebt` | `6,324,111.880639282821553116` | `6,416,411.984085922605685007` after harvest 1; unchanged on calls 2–5 |
| `pendingRewardToken(1, staker)` | `92,300.103446639784131891` | `5,133,129.587268738084548006` after harvest 1 (not 0) |

Per-call breakdown from `evidence/poc.log`:

| Call | `pendingRewardToken` before | Paid to staker | Farm PED remaining |
|---:|---:|---:|---:|
| 1 | `92,300.103446639784131891` | `92,300.103446639784131891` | `18,388,444.207999338071554917` |
| 2 | `5,133,129.587268738084548006` | `5,133,129.587268738084548006` | `13,255,314.620730599987006911` |
| 3 | `5,133,129.587268738084548006` | `5,133,129.587268738084548006` | `8,122,185.033461861902458905` |
| 4 | `5,133,129.587268738084548006` | `5,133,129.587268738084548006` | `2,989,055.446193113817910899` |
| 5 | `5,133,129.587268738084548006` | `2,989,055.446193113817910899` | `0` |
| **Total** | | **`18,480,744.311445967855686808`** | |

- The farm's entire remaining reward custody is transferred to the staker in 5 transactions. Pool 1's recorded deposited balance (`912,557.108596039123383207 PED`) and the 8 pools' accounting are otherwise unchanged.
- No `vm.store`, no admin signer, no protocol state modification outside the public permissionless `harvest()` entrypoint. The PoC only uses a fork at the pin; the staker's prior position is historical protocol state, not a privilege.

## 3. Economics

- Asset stolen: **18,480,744.311445967855686808 PED** (36.96% of the 50,000,000 PED total supply).
- At the last GeckoTerminal/CoinGecko quoted PED price (`$0.0196932383773438`), nominal value is **~$363,946**; this quote has zero 24h volume and CoinGecko returns no tickers. On-chain the only PED/DEX market is iZiSwap pool `0x47ED4E0a52716e91a4F37914b04B2252B5B5fcDF` (PED tokenY / USDT `0xf55BEC...` tokenX), which at the pin holds `9,959,121.466 PED` and only **`4.817651 USDT`** (actual ERC-20 balance, 6 decimals), with `state()` active `liquidity = 0` / `liquidityX = 0`; DefiLlama reports TVL $0 and GeckoTerminal token total reserve is ~$19. Therefore the immediate realizable USD from selling is bounded by the pool's ~4.82 USDT (if swaps execute at all), while the **token quantity and protocol custody loss are proven exactly at the wei level**.
- Gas on Scroll at the pin: base fee ~`0.00012 gwei`; 5 functions x ~`85k` gas ≈ `0.43M` execution gas plus Scroll L1 data fee (historically receipt L1 fee field; current L1 fee depends on Ethereum blob/base fee). The extraction is a pure public call with no flash loan, capital lockup, oracle manipulation, slippage, or bridging; the marginal cost is gas only. For any positive PED realization above gas (or for a holder who already values the token), the attack is positive-net.
- Caveat: because the protocol is dead/illiquid, the economic value is primarily the protocol's remaining reward custody and the 37% of token supply; an attacker's realized USD is liquidity-bounded. The bug and full balance drain are nonetheless proven against deployed code/state.

## 4. Reproduction

Local Foundry (fork Scroll at block 37,304,000):

```bash
cd research/campaigns/remaining-defi-categories/waves/wave_39/work/perseid-finance/fuzz
forge test --match-contract PerseidExploitTest -vv
# or reproduce the 1,000-run fuzz:
FOUNDRY_FUZZ_RUNS=1000 forge test --match-contract PerseidExploitTest -vv
```

What the test does:
- `vm.createSelectFork("https://scroll-rpc.publicnode.com", 37304000)`;
- reads `PED.balanceOf(farm)` = `18,480,744.311445967855686808` and `getUserInfo(1, staker)`;
- calls `harvest(1, staker)` from an unprivileged `KEEPER` (`0xBEEF`) address—showing the call is permissionless so the payout address is only the staker `to`—and loops until the farm balance is 0;
- asserts each iteration paid positive PED, total paid equals the farm balance, and the staker received the entire `18,480,744.311445967855686808 PED`; `testFuzz_harvest_drain_loop` fuzzes the loop bound (5–10) for 1,000 runs;
- `test_fresh_attacker_cannot_create_stake` documents the precondition: `tokenPerBlock() == 0`, `deposit`/`withdraw` revert `"Farm: not start yet"`, and a zero-stake `harvest` pays nothing.

## 5. Root cause and fix

- **Root cause:** In implementation `0x55fc...`, `pendingRewardToken` (selector `0x1653fd33`) computes a positive `accrued - rewardDebt / 5` result in the `accrued <= rewardDebt` branch instead of returning 0, while `harvest` (selector `0x18fccc76`) transfers that result to `to` and does not update `rewardDebt` on repeat calls. This breaks the coupled `userInfo.rewardDebt ↔ pool.accTokenPerShare ↔ pendingRewardToken` invariant and turns a one-time reward claim into an unlimited drain of the farm's ERC-20 custody.
- **Fix:** Use the standard MasterChef accounting:
  ```solidity
  uint256 accrued = user.amount * pool.accTokenPerShare / 1e18;
  uint256 pending = accrued > user.rewardDebt ? accrued - user.rewardDebt : 0;
  // after computing/paying: user.rewardDebt = user.amount * pool.accTokenPerShare / 1e18;
  ```
  and never return a non-zero value from the `accrued <= rewardDebt` branch; always reconcile `rewardDebt` after every harvest. Also cap `pending` by the farm's actual reward-token balance or revert atomically rather than allowing transfers that exceed accounted reward budget (the farm currently holds unaccounted excess PED vs `totalUserRevenue`).
- If the farm is intentionally retired (`tokenPerBlock == 0`), sweep/renounce reward custody or migrate excess PED to a timelocked treasury instead of leaving a live permissionless `harvest`.

## 6. Risks and caveats

- **Precondition (existing staker):** the new farm's `deposit()` and `withdraw()` revert `"Farm: not start yet"` because `tokenPerBlock == 0`; a brand-new EOA cannot create a `userInfo` entry. The exploit is therefore available to any of the remaining stakers (14 nonzero `userInfo` entries in pool 1, plus other pools' users), not to an address with zero historical stake. Those stakers are unprivileged external actors; no admin/governance/insider role is used.
- **Related pumped/legacy instances:** the old farm `0xd21de5dd` (impl `0x1845a832...`, MMT reward token) does **not** exhibit the repeated-harvest bug in tests (after warp, harvest pays 9,720 MMT for a 0.001 WETH deposit and sets rewardDebt so `pendingRewardToken == 0`; `harvest` there reconciles correctly). It does continue emitting MMT past `bonusEndTime` (`tokenPerBlock` 4.05e18 / block) but with only 4.842M MMT balance and ~$75 of MMT pool liquidity; it is not promoted as a separate EX.
- **Fund-lock secondary observations (not attacker-extractable):**
  - Both vesting contracts (`0x2B17...` 5M PED; `0x66Ff...` 500k MMT) revert `TransferHelper: TRANSFER_FAILED` when the beneficiary calls `claim()` after the vesting period because the computed release exceeds contract balance; those balances are permanently stuck unless the contract holds more. `startVesting`/owner are owner-only; beneficiary fixed.
  - New-farm vault `totalAssets` exceeds actual custody by `5.128287039896402048 WETH` (vault `0x3f64`), `2,895.076636 USDT` (vault `0x5ca3`), `8,334.762344` (vault `0x42f2`), etc.; owner EOA `0x938cE9...` can `updateVault(address)` sweep remaining custody, so user withdrawals are already insolvent/admin-dependent. Not an attacker path.
- **No other unprivileged path found:** farm `deposit`/`withdraw` disabled; vault `deposit`/`withdraw` only callable by their farm (`Not farm caller` reverts); vault `initialize` already initialized on all proxies; ProxyAdmin owner EOA; `withdraw`/`deposit` on old farm is normal; PED token has no mint and owner cannot mint (fixed supply constructor); no other public function moves the farm's PED or vault custody.

## 7. References / discovery artifacts

- Address discovery and 35-deployment lineage: `addresses/perseid-finance.json`, `work/perseid-finance/recon/`.
- Decompiled farm implementation: `work/perseid-finance/recon/heimdall/impl-abi.json`, `impl-decompiled.sol`, `pan-pendingRewardToken.sol`, `pan-updatePool.sol`.
- L2 explorer / Sourcify: PED token Sourcify v2 exact match `contracts/tokens/Token.sol:Token` (solc `0.8.21`, optimizer off); Perseid farm/vault implementations unverified and recovered via Heimdall/Panoramix.
- Other calls verified at pin: `tokenPerBlock() == 0`, `startTimestamp() == 1698663706`, `bonusEndTime() == 1702983706`, `owner() == 0x938ce9...`, `getPoolLength() == 8`, `getPoolInfo(1)` / `pendingRewardToken(1,0x37F3...)` / `getUserInfo(1,0x37F3...)`; block hash `0x331fde...` at block `37304000`.
