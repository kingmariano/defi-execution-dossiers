# YFDAI — legacy staking reward-pool drain via new stake (`yfdai`)

- **Verdict:** `EXTRACTABLE` — confidence **MEDIUM**
- **Protocol / category:** YFDAI / Services (`services-tools`)
- **Chain:** Ethereum mainnet (chain id 1)
- **Pinned block:** **26,680,785** (`0x1971dd1`)
- **No EX number assigned** (parent assigns campaign EX IDs).

## Primary addresses

| Role | Address |
|---|---|
| Vulnerable legacy staking pool (`YfDAIstaking`) | `0xbeB955A0Af41C6553221DAeC9c9BeB9B7Ec216D9` |
| Staked/reward token (YFDAI) | `0xf4CD3d3Fda8d7Fd6C5a500203e38640A70Bf9577` |
| YFDAI/WETH Uniswap V2 pair (exit liquidity) | `0x84E34df6F8F85f15D24Ec8e347D32F1184089a14` |
| Uniswap V2 Router | `0x7a250d5630B4cF539739dF2C5dAcb4c659F2488D` |
| Legacy contract owner | `0xf29b6cfd7019df58267fbcba3c0915f66baca08e` (EOA; cannot sweep YFDAI because `transferAnyERC20Tokens` blocks the staking token) |
| Current same-template pools (smaller balances) | `0x44d771D0C998f524ff39aB6Df64B72bce1d09566` (0.006695851241187226 YFDAI), `0x4599cDa238Fb71573fd5A0076C199320e09BCfF0` (0.032436247557516194 YFDAI) |

The legacy pool was found during the mandatory deployer lineage sweep: `0xf29b6cfd...`, `0x55a5bc28...` and `0x9146721b...` created 26 YFDAI-family contracts; `0xbeB955...` is a same-deployer legacy staking pool holding **3.606510658501163750 YFDAI** at the pinned block with 24 holders and no deposit close/cap.

## Bug

`YfDAIstaking` credits new stakes at 100% of the post-fee amount and accrues rewards linearly at `rewardRate = 7200` / `1e4` per 365 days (72% APR) from the contract's **YFDAI balance**, which is not segregated from stakers' principal:

```solidity
pending = stakedAmount * 7200 * (now - lastClaimedTime) / (365 days * 1e4)
```

`deposit()` charges 1.5% (`stakingFeeRate = 150`), credits 98.5%, sets `stakingTime = now` and `lastClaimedTime = now`; `withdraw()` enforces a 72-hour cliff and charges 0.5%; `claimDivs()` pays `pending` from the contract's YFDAI balance. There is no end time, no emission budget, no reward-funded accounting, and no cap on new deposits. A new depositor therefore becomes entitled to a pro-rata slice of the existing YFDAI principal left in the contract (the contract is already insolvent versus all recorded holder liabilities), and after the 72-hour cliff the reward rate exceeds the 2% round-trip fees once the stake is held for about **10.1 days**.

At the pinned block the legacy pool holds **3.606510658501163750 YFDAI** (plus its 24 holders' recorded deposits), so a new stake can extract legacy principal as "rewards" while paying only the 1.5% + 0.5% fees. The 30-day PoC below uses 61 YFDAI and drains 3.555715068493150684 YFDAI of the pool's pre-existing balance in rewards.

## Path (unprivileged)

1. Attacker wraps ETH and uses the Uniswap V2 router `swapETHForExactTokens` to buy **61 YFDAI** (path WETH→YFDAI).
2. Attacker approves `0xbeB955...` and calls `deposit(61e18)`. The contract takes 0.915 YFDAI fee (1.5%, sent to owner) and credits 60.085 YFDAI; contract YFDAI balance becomes 63.691510658501163750 YFDAI (3.606510658501163750 pre-existing + 61 deposit − 0.915 fee).
3. Attacker waits 30 days (cliff is 72 hours). Pending rewards = `60.085 * 7200 * 30 days / (365 days * 1e4)` = **3.555715068493150684 YFDAI**.
4. Attacker calls `claimDivs()` (receives 3.555715068493150684 YFDAI) and `withdraw(60.085e18)` (receives 59.784575 YFDAI after 0.300425 YFDAI 0.5% fee). Attacker's YFDAI balance is **63.340290068493150684 YFDAI**; the legacy pool's balance drops from 63.691510658501163750 to **0.050795590008013066 YFDAI**.
5. Attacker approves the router and swaps all 63.340290068493150684 YFDAI back to ETH. Starting from 10 ETH of test capital, attacker ends with **10.001638784890219102 ETH**, a net **0.001638784890219102 ETH** profit.

No owner, admin, or privileged call is used. The only requirements are capital to buy/stake YFDAI, the 72-hour cliff + 30-day holding period, and the legacy pool not being drained first by existing holders.

## Before / after state (Ethereum block 26,680,785)

| Quantity | Before | After |
|---|---:|---:|
| Legacy staking YFDAI token balance | `3606510658501163750` wei (3.606510658501163750 YFDAI) | `50795590008013066` wei (0.050795590008013066 YFDAI) |
| Attacker YFDAI after buy + deposit | `0` (staked, 60.085 credited) | `63340290068493150684` wei after claim + withdraw (63.340290068493150684) |
| Pending YFDAI at day 30 | — | `3555715068493150684` wei (3.555715068493150684) |
| Attacker ETH initial | `10.000000000000000000 ETH` | `10.001638784890219102 ETH` |
| Attacker initial YFDAI purchase cost | — | 61 YFDAI bought via WETH; full cycle in PoC includes buy and sell |
| Victim holder sample (first holder `0x60c568...`) | `985000000000000000` + second `84985033641505084` + third `3` wei deposited vs 0.0067 YFDAI balance in current core pool | legacy pool balance falls below total holder liabilities; holder claims can revert |

PoC log: `waves/wave_13/work/yfdai/evidence/old_staking_poc.log`.

## Economics (Ethereum block 26,680,785)

| Item | Value |
|---|---:|
| ETH/USD reference (Chainlink at block 26,680,785) | $1,797.88 |
| Gross ETH profit (full buy→stake→claim→withdraw→sell cycle) | `0.001638784890219102 ETH` |
| Gross USD value | **$2.9463** |
| PoC gas (buy + deposit + claim + withdraw + sell in one test) | 765,106 gas |
| Base fee at pin | 0.127644522 gwei |
| Gas cost | `0.000097661589649332 ETH` = **$0.1756** |
| **Net USD** | **$2.7708** |
| Capital locked | 61 YFDAI ≈ 0.0516 WETH ≈ **$92.8** for 30 days |
| Annualized return on capital | ≈ 37% (30-day gross $2.95 / $92.8), paid from the legacy contract's pre-existing YFDAI balance, not from new yield |

The finding remains positive at multiple-x gas prices (breakeven is roughly 10× the pinned base fee). At 25 gwei (≈200× base fee) gas would exceed the $2.95 gross and the trade would not be worth executing.

## Secondary / related findings (not the primary exploit)

- `0x44d771D0...` (current core staking) and `0x4599cDa2...` (safetrade staking) use the same 72% APR template but hold only 0.006695851241187226 and 0.032436247557516194 YFDAI; their new-stake profit is dust (< $0.01) before gas.
- `WethVaultTimely` `0x290e5484...` and `DaiVaultTimely` `0x7e537E8B...` reconcile deposits exactly to balances (5.000347550109592042 WETH / 4,251.840852065050083747 DAI), but their YFDAI reward balances (0.191913658484355613 / 0.000090429944875298 YFDAI) are far below accrued holder rewards; reward claims can revert (DoS), not attacker profit. Their reward conversion uses Uniswap V2 spot `getAmountsOut`, but payout is hard-capped by the tiny YFDAI balance and 0.5% exit fee; manipulation is net-negative.
- `VaultProRata` vaults `0x75E9F410...`, `0x8D704D41...`, `0x26572Bf2...`, `0x175d6cbA...` reconcile `totalTokens()` exactly to LP-token balances (1.426449201364863576 / 0.834539558330090669 / 5.432250725502374587 / 35.304355763115823447 LP). Deposit/withdraw fee is 0.5%; disburse/withdraw functions are owner-gated or beneficiary-proportional; no unprivileged gain.
- `FarmProRata` `0xc0c135D2...` has deposits closed (`now + 60 days > deploy + 180 days`) and `contractBalance()` 63 wei; holds 4.766223025367492084 YFDAI and 16,380.958923200652145349 VEN (disbursed 149,999.999999999999999937 VEN of 150,000), no attacker path.
- Lineage extras: old `VaultTimely` `0x85Ca1aAc...` holds 102.568489985332254127 DAI with 0 YFDAI reward balance; old staking `0xbeB955...` is the primary value pool; `Bridge` `0xe9Dd4B1E...` (impl `0xec3D73da...`) holds 0.2 YFDAI, claim requires ECDSA signer signature bound to token/to/chain/amount/convertHash with `claimHashs` replay guard and `getClaimCount()=0`; `ConstantReturnStaking` `0x6579f9cC...`/`0x510bCA78...` hold 56,453.835497843631161522 / 85,675.209279300209518064 VEN but new deposits after the 1-year reward window earn 0 and `reInvest` fails to increment `totalTokens` (self-DoS only); `DAO1` token `0xCE3f6f...` holds 111.605005 USDT with no sweep; YFDAI token holds 7.360990747623535883 YFDAI + 11.95463 DAI + 160.234392 USDT with no ERC-20 sweep.

## Risks / limits

- The 30-day lockup is a real time/capital gate; existing stakers may claim/withdraw first and reduce the legacy balance, reducing or eliminating the reward capture.
- The profit is small ($2.77 net at pinned gas), and gas spikes or YFDAI pool slippage can turn it negative.
- YFDAI/WETH liquidity is thin (V2 pair reserves 3.416418866354742324 WETH / 4,097.920695941869335874 YFDAI at pin); the PoC includes actual buy and sell slippage, and the profit is what remains after that.
- The legacy contract rewards are paid from principal; this is an underfunded-pool insolvency issue, not real yield.

## Reproduction

```bash
cd research/campaigns/remaining-defi-categories/waves/wave_13/work/yfdai/fuzz
forge test --fork-url "$BLOCKPI_RPC_URL" --fork-block-number 26680785 \
  --match-test test_oldStaking -vvv
```

(Environment file `[local-workspace]/.env` supplies `BLOCKPI_RPC_URL`; the test is also runnable with any Ethereum archive RPC.)

Files:

- PoC: `waves/wave_13/work/yfdai/fuzz/test/OldStakingPoC.t.sol`
- Log: `waves/wave_13/work/yfdai/evidence/old_staking_poc.log`
- Economics: `waves/wave_13/work/yfdai/evidence/economics.json`
- Full state at pin: `waves/wave_13/work/yfdai/evidence/state_pin_26680785.json`
- Matrix/fuzz/invariant logs: `rows.log`, `fuzz_1000.log`, `invariant_2000.log`
- Address set: `addresses/yfdai.json`
- Main harness: `waves/wave_13/work/yfdai/fuzz/test/YfdaiFork.t.sol` (15-row matrix, 6×1,000 fuzz tests, known-positive/patched control, 2,000 invariant calls)
