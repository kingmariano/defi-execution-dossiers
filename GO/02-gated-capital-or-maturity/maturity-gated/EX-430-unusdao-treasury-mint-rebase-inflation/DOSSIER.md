# UnusDao — permissionless UDO inflation through upgraded Treasury `mintRewards` + stale `Distributor.nextEpochBlock`, captured via flash-stake/rebase

**Verdict:** `EXTRACTABLE` (confidence HIGH)
**Target:** `unusdao` — DefiLlama `Reserve Currency`, Binance Smart Chain (chain id 56)
**Queue rank:** 3375  **Wave:** 68  **Agent:** 14
**Pinned block:** `142437000` — hash `0xaffc69d1cad68e65952716642a97b1e7c524070b0176529021d745b51277faf0`, timestamp `1798664878` (2026-12-30 21:07:58 UTC)
**PoC:** `research/campaigns/remaining-defi-categories/waves/wave_68/work/unusdao/fuzz/FlashRebase.t.sol` (`test_FlashRebase124k`)
**Evidence log:** `research/campaigns/remaining-defi-categories/waves/wave_68/work/unusdao/evidence/unusdao_poc_output.txt`

## Protocol and addresses

UnusDao is a BSC Olympus-style reserve-currency fork. The DefiLlama adapter (`projects/unusdao/index.js`) uses the canonical family:

| Role | Address |
|---|---|
| UDO token | `0xB91Ec4F9D7D12A1aC145A7Ae3b78AFb45856C9c8` |
| sUDO | `0x76D91700CE49968DC314a23287343Ed9A0571eD0` |
| Treasury proxy | `0x01CDdb5C0986B8521F93A9A5C6d84D6994a82742` |
| Treasury current implementation | `0x55A615bc01Cf6BE93db8879fcC1d77953EdF5b35` (deployer nonce **1984**, runtime hash `0xb8d6ea4781392926cbe0821ced7143a908e4d2580777932a466167b5eedf2043`) |
| Treasury old implementation | `0x70A47eAb0104e11bF38bbBbc68f6Ba8D5813560c` (nonce 5, runtime hash `0x5a9fd3fcc8e9e9a058883a3081f2f73e0311e261fee1b8aa403a8ea7c86a19d7`) |
| Staking proxy | `0xC34AF465Aac5928afec7e3642BD8Ca7873a7F2b2` (impl `0xcd975a78...`) |
| StakingDistributor proxy | `0x9788E7Cbd9Ae8138D0EEE170ecBb67B09dcb0573` (impl `0x5cb93779...`) |
| BondingCalculator proxy | `0x97eaF49656a2a8BB52d9E48c566319F86fF07860` |
| ProxyAdmin | `0x5387eaCE35FC39d24169CB783b8881FB8F92555A` |
| DAO Safe 4/7 | `0xD21EeEd8775a816bCb0222F328eB4A026969D2Bf` |
| Biswap UDO/BUSD pair | `0x1F9E3432a89E53dA95AC85c76CCb129841166e69` |
| BUSD | `0xe9e7CEA3DedcA5984780Bafc599bD69ADd087D56` |

All row deployments, lineages and runtime-hash clusters are in `addresses/unusdao.json` and `work/unusdao/recon/`.

## Bug chain

1. **Treasury implementation was upgraded to `0x55A615bc...` (nonce 1984), whose `mintRewards(address,uint256)` removed the `excessReserves()` check** present in the original verified source (`0x70A47eAb...`, `Treasury.sol` line `require(_amount <= excessReserves(), "Insufficient reserves")`).
   - Decompiled `0x55A6` `mintRewards` only checks `isRewardManager[msg.sender]` and calls `UDO.mint(recipient, amount)`; it never calls `excessReserves()`.
   - At the pinned block, `Treasury.excessReserves()` itself reverts with `SafeMath: subtraction overflow` because `totalReserves = 14,158,139,174,273` (≈14,158.139 UDO) while `UDO.totalSupply = 5,122,973,727,010,890` (≈5,122,973.727 UDO), `totalDebt = 0`. The old implementation would therefore have rejected any reward. The new implementation permits it.
2. **Distributor `nextEpochBlock` is stale by 152 epochs.** `nextEpochBlock()` returns `140,975,789` while block number is `142,437,000`. `epochLength = 9,600`. `Distributor.distribute()` is permissionless and each call:
   - requires `nextEpochBlock <= block.number`,
   - adds `9,600` to `nextEpochBlock`,
   - calls `Treasury.mintRewards(info[0].recipient, nextRewardAt(200))`, where `info[0] = (rate=200, recipient=Staking 0xC34A...)`,
   - `nextRewardAt(200) = UDO.totalSupply * 200 / 1,000,000` = 0.02% of UDO supply per call.
   
   Because `nextEpochBlock` lags by `(142,437,000 - 140,975,789) / 9,600 = 152` full epochs, an attacker can call `distribute()` **152 times in one transaction** (block number is fixed inside the transaction), minting 0.02% of supply each time (compounding to **159,169.961393672 new UDO**, +3.107% supply).
3. **Staking.rebase() is permissionless and `epoch.endBlock = 21,830,189` is also stale.** `Staking.rebase()` has no caller restriction and `epoch.endBlock <= block.number` remains true for ~12,563 more calls. It calls `sUDO.rebase(epoch.distribute, epoch.number)` and then sets `epoch.distribute = contractBalance() - sUDO.circulatingSupply()`. All newly minted UDO sits in Staking; two `rebase()` calls distribute the accumulated excess to sUDO holders (the first distributes the pre-stake epoch excess, the second distributes the rewards minted by the 152 `distribute()` calls).
4. **Flash-stake capture.** Anyone can flash-borrow UDO from the Biswap UDO/BUSD pair `0x1F9E...` (reserve `124,435.928772493 UDO` at pinned block), call `Staking.stake(amount, attacker)` to receive sUDO 1:1, call `Distributor.distribute()` until false (152 times), call `Staking.rebase()` twice, then `Staking.unstake(all sUDO, false)` to receive UDO principal + share of the minted rewards, and repay the flash loan.

No privileged role is used: `Distributor.distribute()`, `Staking.stake()`, `Staking.rebase()`, and `Staking.unstake()` are all public/external with no role checks on these paths.

## Exact path (Foundry fork at block 142437000)

`FlashRebaser` in `work/unusdao/fuzz/FlashRebase.t.sol`:

1. `IPair(0x1F9E...).swap(124,000e9 UDO, 0, receiver, hex"01")` — flash-borrows 124,000 UDO (token0).
2. Callback:
   - approves UDO and sUDO to Staking;
   - `Staking.stake(124,000e9, receiver)` → sUDO balance = 124,000e9 (rebase in `stake` also starts epoch accounting);
   - `while (Distributor.distribute()) {}` → 152 successful `distribute()` calls; each mints `UDO.totalSupply * 200 / 1e6` to Staking;
   - `Staking.rebase(); Staking.rebase();` → both `sUDO.rebase` distributions to sUDO holders, including receiver;
   - `Staking.unstake(sUDO.balanceOf(receiver), false)` → receiver receives UDO principal + reward share;
   - repay pair `124,000e9 * 10000 / 9975 + 1e9` = 124,310.776... UDO (Biswap flash invariant).
3. After swap returns, receiver holds `3,868,023,642,513` raw UDO = **3,868.023642513 UDO**.
4. Receiver transfers all leftover UDO to the same Biswap pair and calls `pair.swap(0, amountOut, receiver, "")`, receiving **0.386579369488283776 BUSD** (pair BUSD reserve falls `12.89167341467009` → `12.50509404518180`; pair UDO reserve changes `124,435.928772493` → `128,615.729357361`).
5. Total gas including `FlashRebaser` deployment: **3,685,431 gas** (measured `gasleft()` before `new FlashRebaser()` to after the BUSD sale).

## Before / after state at block 142437000

| Quantity | Before | After | Delta |
|---|---:|---:|---:|
| UDO totalSupply (raw 1e9) | 5,122,973,727,010,890 | 5,282,143,688,404,562 | **+159,169,961,393,672 (+3.107%)** |
| UDO in Staking | 4,598,013,601,382,430 | 4,753,003,762,191,234 | +154,990,160,808,804 |
| Biswap pair UDO reserve | 124,435,928,772,493 | 128,615,729,357,361 | +4,179,800,584,868 (includes flash fee + sold reward) |
| Biswap pair BUSD reserve | 12,891,673,414,670,088,427 | 12,505,094,045,181,804,651 | **−386,579,369,488,283,776** |
| Attacker BUSD profit | 0 | 386,579,369,488,283,776 raw | **0.386579369488283776 BUSD** |
| Attacker leftover UDO | 0 | 3,868,023,642,513 raw (pre-sale) | 3,868.023642513 UDO |

## Economics (wei / BUSD reconciliation)

On-chain at block 142437000:
- WBNB/BUSD Pancake pair `0x58F87685...` reserves: `7,768.001703889461884786 WBNB` / `3,535,183.814388281438984017 BUSD` → **BNB = 455.0956538305 BUSD**.
- Network gas price at the pin: **50,000,000 wei = 0.05 gwei** (`cast gas-price`); base fee 0.
- Gas cost: `3,685,431 × 50,000,000 wei = 184,271,550,000,000 wei = 0.00018427155 BNB = 0.083861 BUSD`.
- Gross BUSD extracted from the Biswap pair: **0.386579 BUSD**.
- **Net = 0.386579 − 0.083861 = +0.302718 BUSD** (even if gas price were 0.1 gwei net is +0.2189 BUSD; profitable until ~0.23 gwei at that BNB price).
- No upfront attacker capital is required: UDO is flash-borrowed and BUSD is extracted from the pair; only gas is paid.
- Profit can be repeated once `nextEpochBlock` catches up (after ~9,600 blocks per epoch; at the pinned block 152 epochs were already banked). Selling the full reward into both UDO pairs (second pair `0x3649...` has another 0.5367 BUSD) or borrowing from both pools can increase gross extraction slightly; the single-pair PoC above already establishes positive net.

## Related issues / notes (secondary, not required for the EXTRACTABLE verdict)

- The same upgraded Treasury `0x55A6` still gates `manage` by `isReserveManager`/`isLiquidityManager` (manager set: deployer, two EOAs, `0x7a80...`, `0x624bb0...`, and EIP-7702 delegated EOA `0x664c3966...`). No unprivileged caller reaches manager roles; the EIP-7702 delegated account `0x664c` has an unprotected `initialize(address)` but only forwards value to a configured `destination` with empty calldata (verified on fork: calling `mintRewards` after setting destination to Treasury reverts because the fallback does not forward calldata). Not part of the exploit.
- `LPBondHelper` `0x849e...` holds 78.458659 BUSD; Foundry fork tests (`test_LPBondHelperExistingBUSDNotDrainable`, `testFuzz_LPBondHelperNoDrain`) show `quickBond` does not transfer the contract's pre-existing BUSD to an unprivileged caller.
- Early UnusDao treasury `0x8057...` holds 1,036,500 of the self-created `fBUSD` (`0x8688...`, not real BUSD) and its Distributor `0x1a0964...` has stale epoch state too, but all value is fake-token / fake-LP with no external market, so no realizable USD.
- DAO Safe `0xD21E...` (4/7, no modules, zero fallback handler) and staking carry real UDO/sUDO value but have no unprivileged path.
- Other custom contracts (`0xFC...` farms/random claim, auction `0x4A53...`, helper `0x6047...`, price calculator, etc.) were checked: no unprivileged extraction of their balances (unauthorized calls revert / attacker balances unchanged).

## PoC reproduction

```bash
cd research/campaigns/remaining-defi-categories/waves/wave_68/work/unusdao/fuzz
forge test --match-test test_FlashRebase124k -vv
# or full suite: forge test --match-test "test_FlashRebase|test_Attacker" -vv
```

Expected log (captured in `work/unusdao/evidence/unusdao_poc_output.txt`):
- `udo_supply_before: 5122973727010890`, `udo_supply_after: 5282143688404562`
- `leftover_udo: 3868023642513`
- `profit_busd: 386579369488283776`
- `total_gas: 3685431`
- `pair_busd_before: 12891673414670088427`, `pair_busd: 12505094045181804651`

## Fix

Restore the reserve check in Treasury `0x55A6` (and any future Treasury implementation), and refresh/limit `Distributor.nextEpochBlock` so a single transaction cannot consume 152 epochs of rewards:

```solidity
function mintRewards(address _recipient, uint256 _amount) external {
    require(isRewardManager[msg.sender], "Not approved");
    require(_amount <= excessReserves(), "Insufficient reserves");
    IERC20Mintable(UDO).mint(_recipient, _amount);
}
// in Distributor.distribute: do not let a permissionless caller advance more
// than one epoch per block/timestamp, or store lastDistributedBlock and cap
// catch-up increments to 1 per transaction.
```


## Skills contribution

- **nemesis-auditor:** paired Treasury reserve cap/mintRewards against Distributor nextEpochBlock/Staking rebase share accounting; intersection produced the flash-stake capture chain.
- **state-inconsistency-auditor:** found Treasury totalReserves < UDO supply (excessReserves reverts), stale nextEpochBlock 140,975,789 vs block 142,437,000 (152 epochs), and sUDO circulating vs Staking UDO 1-wei rounding; identified upgraded Treasury impl `0x55A6` missing the `excessReserves` check.
- **feynman-auditor:** questioned why upgraded `mintRewards` omits the reserve check and why public `distribute` can consume 152 epochs in one tx; validated the PoC state deltas and rejected the EIP-7702 `0x664c` path after testing calldata forwarding.
