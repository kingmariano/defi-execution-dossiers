# Vooi — VooiStaking pending-withdrawal liabilities omitted from reward solvency guard

**Campaign:** remaining-defi-categories · wave 33 agent 15 (queue rank 1627)
**Target:** Vooi (`vooi.json`, Perps Aggregator, track `aggregators`)
**Chain / block:** Ethereum mainnet block **26,725,018**
**Verdict:** EXTRACTABLE / confidence **MEDIUM** (bug proof HIGH; economic gate capital/time/price — see Economics)
**Dossier path:** `extractables/vooi-staking-pending-withdrawal-solvency.md`
**CI PoC:** run `52193546966` (job `poc2`), artifacts `waves/wave_33/work/vooi/ci-artifacts/run-52193546966/`

## Contracts / addresses

| Role | Address | Evidence |
|---|---|---|
| Active VooiStaking proxy (`VS`, ERC20Pausable upgradeable) | `0xC02aCddce5A54E47615c2B908707d79eCd188373` | Etherscan verified `TransparentUpgradeableProxy`; impl slot `0x3fd73dbf09575e8b19d81079d342a7e3af50a905`; admin slot `0xaa853B849618677fF0bACcf35aB8e26A10B7bfba`; deployer `0xa33b473770aFF999dd661F819f0d5AF101482cA0` block 24,039,083 |
| VooiStaking implementation | `0x3fd73dbf09575e8b19d81079d342a7e3af50a905` | Etherscan verified `VooiStaking` v0.8.29; runtime hash `0x1d411561...` (same as legacy impl `0xe045db3f...`) |
| Staking token | `0xb31561F0e2aaC72406103b1926356D756F07A481` | VOOI fixed-supply ERC20Permit (1,000,000,000 VOOI), deployer `0xa33b...` |
| ProxyAdmin | `0xaa853B849618677fF0bACcf35aB8e26A10B7bfba` | owner `0xa33b...` (EOA with canonical MetaMask EIP-7702 delegation, execute only EntryPoint/self) |
| Legacy proxies (empty) | `0xDC9DcF4D155E22AaC005290C476f0fF48Ed6b0A1`, `0x5639aBC5546896e1d789e0f8353e08aA97b8B43E` | totalSupply 0, VOOI balance 0, initialized v1 |
| Airdrop vesting | `0x909117abDc0E78B56AeF9B6259F6c22A52B0f25a` | `CumulativeMerkleDropVested`, holds 4,715,136.291 VOOI; claimEnd passed (owner rescue only) |
| Team vesting | `0x0E9890720aA29bbf0277ca5Fb56BE2bA201063Be` | `VestingEscrow`, holds 50,038,071.553 VOOI; owner Safe `0x997855...`; claim pays fixed beneficiary only |
| CCIP VOOI escrow | `0x8B8461F822FDb00943C2c7d42aa17e1CDd5626F1` | `LockReleaseTokenPool 1.5.1`, owner Safe `0x7c2d...`, holds 157,779,111.791 VOOI backing BSC+Mantle minted VOOI |

State numbers at pin are in `waves/wave_33/work/vooi/evidence/vooi_staking_snapshot.json` and `ecosystem_snapshot.json`; full discovery is in `addresses/vooi.json` and `waves/wave_33/evidence/address_discovery.json`.

## Bug

`VooiStaking._checkRewardBuffer(uint256 amountAdded)` is the solvency guard used by `stake`, `cancelWithdraw`, and `compound`:

```solidity
function _checkRewardBuffer(uint256 amountAdded) internal view returns (bool isValid, uint256 required, uint256 available) {
    if (targetRewardApr == 0) {
        return (true, 0, 0);                 // skips backing check entirely when APR == 0
    }
    uint256 newTotalSupply = totalSupply() + amountAdded;
    uint256 contractBalance = stakingToken.balanceOf(address(this));
    if (contractBalance < newTotalSupply) {
        return (false, 0, 0);
    }
    required = (newTotalSupply * targetRewardApr * rewardBuffer) / (365 days * 10000);
    available = contractBalance - newTotalSupply;
    isValid = available >= required;
}
```

The intended 1:1 backing invariant is `stakingToken.balanceOf(this) >= totalSupply()`, but `withdraw(uint256 amount)` **burns VS shares immediately** while **leaving the VOOI in the contract** until the 7-day cooldown and `claimWithdraw()`:

- `withdraw`: updates rewards, accumulates `withdrawRequests[msg.sender].amount += amount`, sets `availableTimestamp = now + 604800`, then `_burn(msg.sender, amount)`. VOOI balance is unchanged.
- `claimWithdraw`: transfers the recorded VOOI and deletes the request.
- `_checkRewardBuffer` only subtracts `totalSupply() + amountAdded` from `stakingToken.balanceOf(this)`. It never subtracts the aggregate **pending withdrawal liabilities** `W = Σ withdrawRequests[user].amount`.

Therefore, during the 7-day unlock window, every pending withdrawal request is a real VOOI claim on the contract balance, but is invisible to the reward minting guard. `compound()` (public, unprivileged) can mint reward `VS` shares against that pending principal. `rewardBuffer = 0` additionally makes `required = 0`, so no future reward runway is required at all. The contract has **no global `totalPendingWithdraw` variable** (the coupled state is only per-user mapping entries), so the invariant `B >= S + W` is never checked.

A second, related effect: when `targetRewardApr == 0`, `_checkRewardBuffer` returns `true` before even the `contractBalance >= newTotalSupply` check, so any previously accrued rewards can be compounded with no backing check. On this deployment `targetRewardApr = 2000` (20%), so the active bug is the omitted `W` term (and `rewardBuffer = 0`), not the APR-zero branch; the latter is a latent footgun.

## Before / after state (block 26,725,018)

Initial snapshot (exact wei):

- `B` = VOOI balance of `0xC02a...` = `4,105,209,205,465,732,315,250,943` (`4,105,209.205465732315250943 VOOI`)
- `S` = `totalSupply()` = `3,843,008,699,956,174,515,007,218` (`3,843,008.699956174515007218 VS`)
- `W` = aggregate pending withdrawals from `WithdrawRequested`/`WithdrawCancelled`/`Withdrawn` logs, verified against `withdrawRequests(address)` for all 33 active accounts = `257,780,992,743,388,471,671,561` (`257,780.992743388471671561 VOOI`)
- `B - S` = `262,200,505,509,557,800,243,725` (`262,200.505509557800243725 VOOI`) → this is what `_checkRewardBuffer` treats as available backing
- `B - S - W` = `4,419,512,766,169,328,572,164` (`4,419.512766169328572164 VOOI`) → true unencumbered surplus
- Unclaimed rewards (sum `getAccumulatedReward` over all 242 historical stakers): `57,953.823538445846 VOOI` → already **13.1×** the true surplus
- `targetRewardApr = 2000` (20%), `rewardRate = 6,341,958,396`, `lastUpdateTime = 1,798,353,323`, `rewardPerTokenStored = 204,827,016,718,453,104`, `rewardBuffer = 0`, `cooldownPeriod = 604,800`, `paused = false`
- Top staker `0x0f12bE58A5B44860F2C1C0415eE8F27e50cfbb87`: stake `78,054.716117216117216117 VS`, accrued reward `11,641.611417540499760142 VOOI` (`0x0f12...` has nonzero accrued reward > surplus)

### Path A — existing staker (immediate)

1. `0x0f12...` calls `compound()`. Guard: `newTotalSupply = 3,843,008.699956... + 11,641.611417... = 3,854,650.311373... <= B = 4,105,209.205465...`, passes; `rewardBuffer=0` so no required reserve.
2. `_mint` mints `11,641.611417540499760142 VS` to `0x0f12...`. Assets unchanged.
3. Now `S' + W = 3,854,650.311373715014767360 + 257,780.992743388471671561 = 4,112,431.304117103486438921 > B = 4,105,209.205465732315250943` → **deficit 7,222.098651371171187978 VOOI** (exactly `reward - unencumbered_surplus`).
4. `withdraw(balanceOf)` burns all shares and records request; after `vm.warp(+7 days+1)` `claimWithdraw()` transfers `89,696.327534756616976259 VOOI` to `0x0f12...` (principal `78,054.716117216117216117` + reward `11,641.611417540499760142`; note the account also had `0.114468864468864469` VOOI wallet dust).
5. Post-exit: `B1 = 4,015,512.877930975698274684`, `S1 = 3,764,953.9838389587...`, `W = 257,780.992743388471671561`; `S1 + W = 4,022,734.976582346869462662 > B1` by **7,222.098651371171187978 VOOI**. Late claimers bear the shortfall.

### Path B — fresh attacker (capital/time, PoC)

At the pinned block a fresh address with `P = 1,000,000 VOOI` (funded by `deal` in the PoC, representing an attacker who acquires/holds VOOI) does:

1. `approve(staking, P); stake(P)`. `B = B0 + P = 5,105,209.205465732315250943`, `S = S0 + P = 4,843,008.699956174515007218`; surplus unchanged (`B-S=262,200.505509557800243725`, true unencumbered `4,419.512766169328572164`).
2. `vm.warp(+30 days)`. `getAccumulatedReward(attacker) = 16,438.356162432 VOOI` (20% APR × 30/365 × 1M).
3. `compound()`: guard passes because `B - S = 262,200.5055 > 16,438.3562`; mints `16,438.356162432 VS`.
4. `withdraw(P + reward)`; `vm.warp(+7 days + 1)`; `claimWithdraw()`. Attacker receives `P + 16,438.356162432 VOOI` (net gain `16,438.356162432 VOOI`; started with `P`, ends with `P + reward`).
5. Remaining state: `B1 = 4,088,770.849303300315250943`, `S1 = 3,843,008.699956174515007218`, `W = 257,780.992743388471671561`; `S1 + W - B1 = 12,018.843396262671472836 VOOI` deficit (proving `reward - initial surplus = 16,438.356162432 - 4,419.512766169328572164 = 12,018.843396262671...`).

Both paths are executed against the deployed runtime bytecode at pinned block; logs in CI `run-52193546966`: `test_poc_topStakerCompoundsIntoPendingPrincipal` and `test_poc_freshAttacker30dStakeExtractsExistingBacking` PASS with those exact values.

## Economics

- Existing top staker: `11,641.6114175405 VOOI` at `$0.004978–$0.005/VOOI` (CoinGecko 2026-12-27) ≈ **$58.21**; immediate `compound` + 7 days cooldown; gas ~$1–3 net positive. It is permissionless and requires no role. The account already bears the stake; the extraction is the `7,222.098651371171` VOOI excess over the `4,419.512766169329` true surplus transferred from other claimants.
- Fresh attacker: `P = 1,000,000 VOOI` ≈ **$5,000** (`$0.005`); 30-day reward `16,438.356162432 VOOI` ≈ **$82.19**; lockup 37 days (30d accrual + 7d cooldown); gas ~4 txs ≈ $2–10; net positive ~**$72–80** in token terms if VOOI price and exit liquidity hold. Effective yield ~16% over 37 days annualized from the protocol's unfunded 20% APR; the marginal `12,018.84 VOOI` (`~$60.09`) comes from other users' pending-withdrawal/staked principal rather than any funded reward surplus.
- Trigger / gate: capital/timing/price gate; trigger is any public `compound()` by an account whose `getAccumulatedReward(account) > B - S - W` (currently `4,419.512766169328572164 VOOI`; **all 242 reward-bearing accounts** collectively hold `57,953.82 VOOI` > surplus). No flash loan, oracle, or admin role is required.
- Scale if all accrued rewards are compounded: total claims `S + W + R = 4,158,743.5162383488` vs `B = 4,105,209.2054657323` → **53,534.31077227653 VOOI** shortfall (~$267 at $0.005); rewards continue accruing at ~20% APY on ~3.84M VOOI (~768k VOOI/yr) while true surplus is only 4,419 VOOI, so the insolvency grows until owner pauses/funds/reduces APR.

## Risks / caveats

- The Economics are in VOOI token units; if VOOI price falls or exit liquidity is shallow, USD profit can be negative; hence confidence **MEDIUM**, not HIGH.
- The bug is not a flash-loan instant drain (rewards accrue only with time ∝ stake); the existing top-staker path is immediate for any account that already has accrued rewards.
- Admin (`owner` `0xa33b...` EOA with EIP-7702 delegation to canonical MetaMask `EIP7702StatelessDeleGator` address `0x63c0...`; `execute` only EntryPoint/self) can pause the contract or change APR/reward buffer, and can fund rewards; privileges are not permissionlessly obtainable.
- `recoverERC20` blocks the staking token, so the owner cannot sweep principal directly; owner could only pause/upgrade via ProxyAdmin (trusted EOA admin).
- Vooi V1 Linea pool was previously audited as NOT_EXTRACTABLE (prior campaign wave 30); no new bug found there.

## Fix

Track aggregate pending withdrawal liabilities and include them in the solvency guard:

```solidity
uint256 public totalPendingWithdraw; // maintain in withdraw/cancelWithdraw/claimWithdraw

function _checkRewardBuffer(uint256 amountAdded) internal view returns (bool isValid, uint256 required, uint256 available) {
    uint256 newTotalSupply = totalSupply() + amountAdded;
    uint256 contractBalance = stakingToken.balanceOf(address(this));
    uint256 liabilities = newTotalSupply + totalPendingWithdraw;
    if (contractBalance < liabilities) return (false, 0, 0); // always check, even APR==0
    required = (newTotalSupply * targetRewardApr * rewardBuffer) / (365 days * 10000);
    available = contractBalance - liabilities;
    isValid = available >= required;
}
```

Also enforce a non-zero `rewardBuffer`, fund the reward pool before setting APR, and add invariant tests `B >= S + totalPendingWithdraw` and `Σ rewards <= B - S - totalPendingWithdraw`.

## Reproduction

```bash
# harness: waves/wave_33/work/vooi/poc
forge test --match-test "test_poc_|test_snapshot_solvency_gap|testFuzz_stakeWithdrawNoProfit" -vv
# CI: run 52193546966 (20 tests, 1000-run fuzzes); artifacts under waves/wave_33/work/vooi/ci-artifacts/run-52193546966/
```

Key harness files: `work/vooi/poc/test/VooiStaking.t.sol`, `VooiFork.t.sol`, `VooiReentrancy.t.sol`, `VooiEcosystem.t.sol`, `BadVooiPool.sol`.
Evidence files: `work/vooi/evidence/vooi_staking_snapshot.json` (per-account pending requests and rewards), `ecosystem_snapshot.json`, `address_discovery.json`; `addresses/vooi.json`.
