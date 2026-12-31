# Nsure — nETH share-price collapse mints reward-bearing CapitalStake units for dust

**Protocol:** Nsure (Nsure Network) — DeFi insurance
**Target:** `nsure` (queue rank 590, wave 12, agent 20)
**Chains:** Ethereum mainnet and Polygon PoS (finding is on Ethereum; Polygon state audited separately)
**Verdict:** **EXTRACTABLE** (confidence: **HIGH**)
**Primary bug classes:** U-05 share/NAV/exchange-rate conservation; U-07 reward/incentive accounting; U-08 rounding/precision; INS-01 capital pool solvency; INS-05 staking/mining reward accounting; INS-07 premium/share/unit accounting
**Contracts:**
- CapitalConverter (nETH): `0xa6b658Ce4b1CDb4E7d8f97dFFB549B8688CAFb84` (Ethereum)
- CapitalStake: `0xB98eD9800fCD2982d26Cf0E4a6B53C96bbeff6A6` (Ethereum)
- NSURE token: `0x20945ca1df56D237fD40036d47E866C7DcCD2114` (Ethereum)
- (Polygon family: `0x05F9583926CD311FE960F9Fe8B83bAB3E13AffC1` nETH, `0x96FE3b9B4f99C2bAD5102434128cdE68553b6242` nUSDC, `0x3c438CBEC8CF581f6843191228402B9A5801Fb76` CapitalStake, `0x6796aa527aD5FaC4b38d01A2fDF26625574d7a33` NsureMint)

## Summary

`CapitalConverter.calculateMintAmount()` prices nETH shares as
`minted = deposit * totalSupply / (smartBalance - deposit)`. After claim/operator payouts,
the converter's ETH backing had fallen to only **2,440 wei** while `totalSupply` was
~41 nETH (and then 99,327 nETH after the live exploit). A deposit of dust therefore mints
an enormous number of nETH shares. `CapitalStake` then treats each nETH unit as a
1:1 staking unit and distributes the NSURE emission (`1.8 NSURE / block`) pro-rata to
raw `user.amount`, with a 100,000 nETH total capacity (10,000 nETH per user).

An unprivileged actor can therefore:
1. force-seed 1 wei into the converter (or use the existing 2,440 wei residue),
2. call `convert{value: 243 wei}(243)` to mint ~10,000 nETH,
3. stake the minted nETH in `CapitalStake`,
4. claim NSURE emissions from the `CapitalStake` balance, and
5. sell NSURE on the market.

This is **already being exploited on Ethereum mainnet**: ten externally owned worker
contracts filled 99,278.7 nETH, i.e. 99.96% of the 100,000 nETH capacity, for a total of
only **2,440 wei** (10 × 244 wei), and have claimed 608,672.62 NSURE (~$227 at
$0.0003737/NSURE) with another 184,810.63 NSURE pending (~$69) at block 26680382.
The exploit path remains live for the remaining 682.642290828713010419 nETH capacity.

## Root cause

`CapitalConverter.sol` (verified source, Ethereum):

```solidity
function calculateMintAmount(uint256 _depositAmount) internal view returns (uint256) {
    if (totalSupply() == 0) {
        return _depositAmount.mul(uint256(1e18)).div(10**tokenDecimal);
    }
    uint256 initialBalance = smartBalance().sub(_depositAmount);
    return _depositAmount.mul(totalSupply()).div(initialBalance);
}

function convert(uint256 _amount) external payable nonReentrant whenNotPaused {
    require(_amount > 0, "CapitalConverter: Cannot stake 0.");
    require(_amount <= maxConvert, "exceeding the maximum limit");
    ...
    uint256 value = calculateMintAmount(_amount);
    _mint(_msgSender(), value);
}
```

There is no minimum share price, no solvency check (`smartBalance >= totalSupply` scaled),
and no pause when the converter becomes unbacked. Once `smartBalance()` is dust,
`initialBalance = smartBalance - deposit` is dust as well, so a dust deposit mints an
arbitrarily large share count.

`CapitalStake.sol` (verified source, Ethereum):

```solidity
function updatePool(uint256 _pid) public {
    ...
    uint256 nsureReward = multiplier.mul(nsurePerBlock).mul(pool.allocPoint).div(totalAllocPoint);
    bool mintRet = nsure.mint(address(this), nsureReward);
    if (mintRet) {
        pool.accNsurePerShare = pool.accNsurePerShare.add(nsureReward.mul(1e12).div(lpSupply));
        pool.lastRewardBlock = block.number;
    }
}
```

Rewards are distributed over `lpToken.balanceOf(address(this))` / `user.amount` in raw
nETH units. The contract has no nETH redemption value check, no TWAP/NAV oracle, and no
guard against the converter's broken share price. `deposit(0, amount)` is permissionless
(whenNotPaused, canDeposit=true) and capped only by raw nETH counts:
`capacityMax[0] = 100,000e18`, `userCapacityMax[0] = 10,000e18`.

## Live on-chain exploit evidence (Ethereum mainnet)

Attack deployment / setup:
- Worker 0 creation: `0x2b4c9e8f58d2cbfddde3cd79b62201eb61c1e1da74423adec0e04c1f71ee19fa` (block 26239380, contract `0xe83db6505774ad41aea05fbf6ec5739d42361727`, deployer `0x2e897f2423744b826e74a8b389e1b1b2dfb4bd36`).
- Setup tx: `0x3637be50963e27d6f60e197df993e5b0695b449e490c52910c37c4db726f4496` (block 26239385). Trace: worker receives 244 wei, creates child contract with 1 wei which selfdestructs into CapitalConverter (seed 1 wei), calls `convert{value:243 wei}(243)`, approves CapitalStake, deposits ~10,000 nETH. Result: `totalSupply` 41.182 → 10,048.408 nETH; `smartBalance` 1 → 244 wei.
- Factory `0xcf3b44f7ba850402593df3a50115547323737c99` created by EOA `0xc07fe29d5ab15d53084172c7594b2f6b26b34275` at block 26239697. Tx `0x9dad16fa731e9cde0818b5bd7bc8e05c74e45529a5658a4a7435e96798fc7935` (block 26239710, value 2,196 wei = 9×244) created and ran nine more workers: `0xa452a34d...`, `0xa4c487b6...`, `0xa09ecce4...`, `0xf6b986a2...`, `0xb0086807...`, `0xed167780...`, `0x711a8ea2...`, `0xd6183f48...`, `0xa4174bff...`. Each seeds 1 wei via selfdestruct, converts 243 wei, and stakes ~9,900–9,966 nETH.
- Final state after attack tx: `totalSupply = 99,327.063709171286989581 nETH`; `smartBalance = 2,440 wei`; CapitalStake `pool.amount = 99,278.7 nETH` (then 99,317.357709171286989581 nETH at pinned block 26680382 after further deposits/withdrawals). Attacker workers own ~99.96% of pool weight.
- Claims: tx `0xfcdb3ceeb2353fcd4684444ea5c3cc62bc4401f8879d93e680ac476a08e73f3b` (block 26239775) claimed all nine workers and swapped NSURE via Uniswap V2 router `0x7a250d56...`; further claims at blocks 26531961 (`0x36b1964a...`), 26579297 (`0x6e5d57b5...`), 26615884 (`0x52737bde...`).
- By block 26680382, NSURE transfers from CapitalStake to the ten worker contracts total **608,672.6193008018 NSURE**; their current `pendingNsure(0,worker)` total is **184,810.62734699174 NSURE**; total captured/claimable **793,483.2466477935 NSURE** ≈ **$296.52** at $0.0003737/NSURE; gas for setup/claim txs ≈0.00236 ETH (~$5–8). Profitable by construction.
- Old large staker `0x297946c26171008ba8c0e5642814b5fe6b842ab7` also claimed 2,369,076.44 NSURE from CapitalStake in the same period (normal large staker).

## Current-state reproduction (foundry fork, block 26680382)

Pinned Ethereum state (`work/nsure/evidence/state_pinned.json`):
- CapitalConverter `totalSupply = 99,327.063709171286989581 nETH`, `smartBalance = 2,440 wei ETH`.
- CapitalStake pool0: `amount = 99,317.357709171286989581 nETH`, `capacityMax = 100,000e18`, `userCapacityMax = 10,000e18`, remaining capacity = **682.642290828713010419 nETH**.
- CapitalStake NSURE balance = `16,765,500.667856574434 NSURE`; `nsurePerBlock = 1.8e18`; `lastRewardBlock = 26,615,884`; totalAllocPoint = 1000; allocPoint = 1000.

PoC (`work/nsure/fuzz/test/NsureFork.t.sol::test_poc_current_residual_extraction`):

1. Attacker calls `CapitalConverter.convert{value: 17 wei}(17)`.
   - `minted = 17 * 99,327.063709171286989581e18 / 2,440 = 692.032820924554048697 nETH`.
2. Attacker approves CapitalStake and calls `deposit(0, 682.642290828713010419e18)` (min of minted and remaining capacity).
   - Pinned `user.amount` becomes 682.642290828713010419 nETH; attacker share = 682.642... / 100,000 = 0.682642%.
3. Roll forward 2,628,000 blocks (1 year at 12s/block) and call `claim(0)`.
   - `updatePool` mints `2,628,000 * 1.8 = 4,730,400 NSURE` (below remaining NSURE max supply 25,954,308.17), increasing `accNsurePerShare`; attacker pending = 32,291.71092536144 NSURE.
   - Test asserts `gained > 30,000e18` and passes: `NSURE gained after 1yr warp = 32,291.7109253614 NSURE`; attacker cost = 17 wei.
   - USD value at DefiLlama price $0.00037369984249251067 = **$12.07/year** for 17 wei capital; timing gate ≈ gas cost breakeven at current low price. The prior actor already proved the full-capacity path (~$300 net).

Reproduce:
```bash
cd research/campaigns/remaining-defi-categories/waves/wave_12/work/nsure/fuzz
set -a; . [local-workspace]/.env; set +a
export ETH_FORK="https://lb.drpc.org/ogrpc?network=ethereum&dkey=$DRPC_API_KEY"
forge test --match-test 'test_poc_current_residual_extraction|test_matrix' -vv
forge test --match-test 'testFuzz' -vv
```

## Before / after state (current PoC, block 26680382 → block 26680382 + 2,628,000)

| Item | Before | After (1 yr warp + claim) |
|---|---|---|
| Attacker ETH | 1 ether (test deal; real cost 17 wei) | 1 ether − 17 wei |
| CapitalConverter totalSupply | 99,327.063709171286989581 nETH | 99,327.755741991... nETH (+692.032820924554048697) |
| CapitalConverter smartBalance | 2,440 wei | 2,457 wei |
| CapitalStake pool0 amount | 99,317.357709171286989581 nETH | 100,000 nETH (capacity full) |
| CapitalStake NSURE balance | 16,765,500.667856574434 NSURE | −32,291.71092536144 NSURE (plus newly minted) |
| Attacker user.amount | 0 | 682.642290828713010419 nETH |
| Attacker NSURE claimable | 0 | 32,291.71092536144 NSURE |

## Polygon posture (audited, not the exploit venue)

- Polygon nETH converter `0x05F958...` is backed 1:1 (`totalSupply 21,985.1201 nETH`, MATIC balance 21,985.1201 MATIC); nUSDC converter `0x96FE3b...` is backed 1:1 (`978.667466 nUSDC` vs `978.667466 USDC`). No share inflation there.
- Polygon CapitalStake pools (21,934.12 nETH, 978.462882 nUSDC) have stale `lastRewardBlock` (27,373,531 / 27,320,671) but `CapitalStake.updatePool` calls `nsureMint.mint(address(this), 962,181 NSURE)` against `NsureMint 0x6796aa...` which holds only **3,374.985 NSURE**. `NsureMint.mint` returns `false` (no revert) when its balance < amount, so `updatePool` silently does not update `accNsurePerShare`/`lastRewardBlock`; no new rewards accrue and the existing 59,293.82 NSURE balance is reserved for existing stakers (acc frozen). Polygon rewards therefore are not drainable via the same path. `MerkleDistributor 0xe22e...` is paused (`paused=true`); `ClaimPurchaseMint` has zero NSURE.
- NSURE token on Polygon is a bridge `UChildERC20Proxy 0x2D61...` (impl `0xF831...`), supply 2,220,229.75; no Nsure-owned mint role.

## Risks / notes

- **Live mainnet exploit** already ran from block 26239385 onward; the worker contracts still hold ~99,278.7 nETH staked (locked unless signer-signed `unstake`) and continue receiving ~1.799 NSURE/block. Their pending rewards are claimable at will.
- The nETH converter is owned/operated by Gnosis Safe `0x1995dc62...` (3/5 owners, no modules). The privileged owner/operator payout history that drained converter ETH to 2,440 wei is not an unprivileged path, but it created the precondition. Any further payout/claim makes the share price worse.
- **Fix:** enforce backing invariant in `CapitalConverter.convert` (require `smartBalance * 1e18 >= totalSupply` before mint, or redeem/burn supply when paying out, or pause conversion when unbacked), price CapitalStake rewards by underlying value/TWAP rather than raw nETH units, cap reward weight per unit of backing, and migrate/rescue existing stakers.

## Artifacts

- `research/campaigns/remaining-defi-categories/addresses/nsure.json`
- `research/campaigns/remaining-defi-categories/waves/wave_12/work/nsure/evidence/eth_deployments.json`
- `research/campaigns/remaining-defi-categories/waves/wave_12/work/nsure/evidence/state_pinned.json`
- `research/campaigns/remaining-defi-categories/waves/wave_12/work/nsure/fuzz/test/NsureFork.t.sol`
- `research/campaigns/remaining-defi-categories/waves/wave_12/work/nsure/fuzz/test/MockControls.t.sol`
- `research/campaigns/remaining-defi-categories/waves/wave_12/results/nsure.json`
