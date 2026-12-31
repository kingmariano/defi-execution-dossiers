# Multi-Chain Miner — lineage-discovered BNB_FACTOR_v3 compounding drain (+0.0577 BNB) and MATIC_STAKE clone pool drain (+4.9225 POL)

- **Protocol:** Multi-Chain Miner (DefiLlama `Ponzi`, track `services-tools`, queue rank 1259, wave 26 agent 5)
- **Chains:** BNB Smart Chain (56), Polygon (137), Avalanche (43114), Fantom (250) — all four readable and lineage-swept
- **Primary finding:** BSC `BNB_FACTOR_v3` at `0xB91Ffc5a421D636D24654f3A68c12F62103CD364` (deployed by Multi-Chain Miner deployer `0x8285A2...` nonce 1564) — **EXTRACTABLE, HIGH** confidence; 0.057727928103586748 BNB net profit from a 0.02 BNB two-account setup after 65 compounds (~195 days) + 2.8 days.
- **Secondary finding:** Polygon `0x3DE0FcaC293C4b51D56a4930DD5a1982f9F59181` (unverified MATIC_STAKE clone; same deployer nonce 0) — +4.9225 POL from 10 POL after 6 hours; same contract family as BNB_STAKE/MATIC_STAKE.
- **No EX number assigned** (parent assigns campaign EX IDs from EX-01)
- **PoC:** `work/multi-chain-miner/fuzz/test/MultiChainMinerAudit.t.sol`
- **Test log:** `work/multi-chain-miner/fuzz/mcm_test.log`
- **Addresses/lineage:** `addresses/multi-chain-miner.json`

## Why these are in scope (lineage sweep)

Multi-Chain Miner's DefiLlama adapter (`multichainMiner.js`) lists only 8 miner contracts. The wave mandate requires resolving the deployers and enumerating every contract they created, adding any value-holding family not in the adapter set. All 8 adapter miners were created by three EOAs (plus `ceoAddress2` admin `0x0ca0...` who created no contracts):

- `0x8285A274316496165682E984Ebd11183814aeb2F` — nonces BSC 3064 / Polygon 952 / Avalanche 540 / Fantom 1428; 32 live contracts found (including all four BSC/Polygon/Avalanche/Fantom stake, IOU, factor, refund, token and miner families).
- `0x91e6720D677de9a3b33A79b1E2AD6c09ef153ebe` — nonces BSC 1000 / Polygon 1723 / Fantom 150 (Avalanche 0); 11 live contracts.
- `0xec68ff91ed112c5aa5361a126896a80e3d308af7` — nonces BSC 953 / Polygon 12 / Fantom 89 (Avalanche 0); 8 live contracts.
- `0x0ca0DC61C5672Aa066Eb684230FB3b4107e435E3` — `ceoAddress2` in all adapter miners; nonces 1229/102/99/115; full CREATE derived-address sweep found 0 live contracts.

51 live contracts across the four chains were code-size/hash clustered (45 runtime hash clusters; immutables/source variants). Value-holding clusters outside the original 8: `BNB_STAKE` / `MATIC_STAKE` / `BNB_IOU` / `MATIC_IOU`, `BNB_FACTOR_v3` (`0xB91F...`, `0xf807...`), `BUSD_FACTOR_v3` (`0x74c6...`, `0xbd03...`), `BNB_FACTOR_REFUND` (`0xefa1...`, `0x1c60...`, `0xf595...`, `0x5903...`), `BNB_CHRISTMAS_MINER` (`0xa217...`), `ChainToken` (`0xca45...`), `BINANZILLA_POOLS` (`0x57c0...`), `METAPRINT_STAKING` (`0xdf4a...`), `PULSECAKE_MINER` (`0x4a88...`), `CAKE_FACTOR_v2` (`0x8e98...`), `PULSE_MOON_FACTOR` (`0x53f3...`), and unverified stake contracts on Polygon/Avalanche/Fantom. All were checked; the two families below have unprivileged net-positive paths. Others: dust/illiquid/no DEX pair or locked/unreachable (details in `addresses/multi-chain-miner.json` and result `lineage.value_holding_clusters_not_in_set`).

## Finding 1 — BNB_FACTOR_v3 `0xB91F...` compounding + referral-gated withdraw

### Deployed code / state
- Verified Etherscan V2 source `BNB_FACTOR_v3`, solc `0.6.12`, runtime 10,211 B, codehash `0xa7eef53c78e8...`; created by `0x8285A2...` nonce 1564, BSC block pinned `141120961`.
- `started() = true`, `INVEST_MIN_AMOUNT = 0.01 ether`, plans: plan 0 compounds for 100 days at `percent = 25` (2.5%/day); plans 1–3 non-compounding 7%/6.5%/6%/day.
- `feePolicy`-equivalent hardcoded fees: 6% deposit fee (4% dev split, 0.5% assoc, 1% buyback, 0.5% marketing); `WALLET_LIMIT = 5000 BNB`; `CUTOFF_STEP = 3 days`; `DEV_FEE = 4%` on withdrawal `divAmount`; referral percents `[70,30,15,10,5]` bps (7% direct).
- At BSC block 141120961: contract native balance = **62,296,019,716,426,339 wei = 0.062296019716426339 BNB**; `totalInvested = 76.765 BNB`; `totalRefBonus = 0`; `chainTokenRewards = 15.5M CTN` (CTN has no DEX pair).

### Bug / root cause
Two coupled state inconsistencies make the pool withdrawable by an unprivileged attacker:

1. **`compound()` extends principal accounting and the reward term without funding.** Plan-0 `cDeposits` have `finish = start + 100 days + compoundExtension`. Each `compound()` call for a cDeposit computes `share = amount * 25 / 1000`, `compoundAmount = share * period / 1 days`, adds `compoundAmount` to `cDeposits[i].amount`, and adds `period` to `compoundExtension`, while resetting `cCheckpoint` and (for an account with no `ncDeposits`) `cutoff = block.timestamp + 3 days`. This lets a 0.01 BNB plan-0 deposit compound at 2.5%/day indefinitely (with a call at least every 3 days), producing a nominal balance far above the pool.
2. **`withdraw()` is gated on `referralBonus > 0` and charges a 4% `devFee` on `divAmount` after attempting to cap.** `withdraw()` computes `divAmount` and `referralBonus`; `totalAmount` is only set to `divAmount + referralBonus` inside `if (referralBonus > 0)`. A helper address depositing the 0.01 BNB minimum with the attacker as referrer credits `users[attacker].bonus += amount*7% = 0.0007 BNB`, leaving `bonus` untouched while the attacker compounds. On withdrawal:
   - `contractBalance` is checked against `totalAmount`; if smaller, `totalAmount` is capped and then `devFee` transfer is attempted after sending full balance (reverts if capped exactly, so the attacker tunes the final wait below the cap).
   - At 65 compounds × 3 days = 195 days (`cDeposit.amount` becomes 1.100398972908382120 BNB nominally), a final 2.8-day wait yields:
     - `divAmount = 0.077027928103586748 BNB`
     - `referralBonus = 0.000700000000000000 BNB`
     - `totalAmount = 0.077727928103586748 BNB`
     - `devFee = 0.003081117124143469 BNB`
     - `totalAmount + devFee = 0.080809045227730217 BNB <= poolAfterDeposits = 0.081096019716426339 BNB`
   - The attacker receives `0.077727928103586748 BNB`; contract left with `0.000286974488696122 BNB`.

Combined attacker setup cost is 0.02 BNB (attacker 0.01 plan 0 + helper 0.01 plan 1). Combined net = **+0.057727928103586748 BNB** (`0.067727928103586748 BNB` for attacker's own 0.01 after helper's 0.01 cost). Helper's deposit is intentionally forfeited; the helper only serves to set `bonus > 0`.

### Before / after state (BSC pin 141120961)
| Item | Before | After setup | After final withdraw |
|---|---:|---:|---:|
| `BNB_FACTOR_v3` native balance | `62,296,019,716,426,339 wei` (0.0622960197 BNB) | `81,096,019,716,426,339 wei` (0.0810960197 BNB; 0.02 deposits less 0.0012 fees) | `286,974,488,696,122 wei` (0.0002869745 BNB) |
| Attacker's cDeposit nominal amount | 0 | `0.01 BNB` | `1.100398972908382120 BNB` nominal (not transferable principal) |
| Attacker referral bonus | 0 | `0.0007 BNB` (helper deposit) | 0 (consumed) |
| Attacker cumulative cash out | 0 | 0 | `0.077727928103586748 BNB` received |
| Combined attacker+helper cash P&L | 0 | `-0.02 BNB` | **`+0.057727928103586748 BNB`** |
| `BNB_FACTOR_v3` `totalInvested` | `76.765 BNB` | `76.785 BNB` | `76.785 BNB` |

### Economics (pin prices)
- BNB at pin: **$453.28** (DefiLlama `coins.llama.fi/prices/current/coingecko:binancecoin`, timestamp 1798075000).
- Gross combined profit: `0.057727928103586748 × 453.28 = $26.17`.
- Gas: 68 tx total (2 invest + 65 compound + 1 withdraw); conservative 10.2M gas at BSC gas price 50,000,000 wei (0.05 gwei) = `0.00051 BNB = $0.23`; net ≈ **+$25.94**. Even at 1 gwei (0.0102 BNB gas ≈ $4.62), net ≈ **+$21.54**.
- Capital lockup: `0.02 BNB` (~$9.07) for ~198 days (65 three-day compounding intervals + 2.8 days); earnings become material as nominal accounting grows exponentially; helpers not needed after first referral bonus. Trigger: anyone with 0.02 BNB and a second address can call `invest`/`compound`/`withdraw`; no role, allowlist, signature, oracle, flash loan, or bridge.
- Gate: timing/staleness only (`compound()` must be called at least every 3 days so `cutoff` does not truncate accrual, ~65 calls over 195 days, then a final wait <=3 days tuned to leave room for the 4% dev fee). Contract can be drained earlier by other users or if its balance is withdrawn first (pool competition), and if `referralBonus` is kept 0 the withdraw path reverts (single-deposit control). The trigger is deterministic at the pinned state.

### Why unprivileged
`invest(address,uint8)`, `compound()`, and `withdraw()` are public with no access control. The helper is a normal attacker-controlled address; `referrer != msg.sender` check is bypassed because the helper is the depositor and attacker is the referrer. Contract owner/CEO roles only receive fees (`ceo1`/`ceo2`/assoc/buyback/marketing) and cannot sweep contract BTC; `renounceOwnership`/`transferOwnership` are irrelevant. CTN minted during invest/compound is a separate token with no DEX pair (`DexScreener pairs=null`), not counted in economics.

## Finding 2 — Polygon MATIC_STAKE clone `0x3DE0...` inflated daily percent drains 6.832 POL

### Deployed code / state
- Address `0x3DE0FcaC293C4b51D56a4930DD5a1982f9F59181` on Polygon (137), created by `0x8285A2...` nonce 0, runtime 6,995 B, codehash `0xfaa528f86b39...`; unverified source, but every selector matches `BNB_STAKE`/`MATIC_STAKE` (owner, renounceOwnership, transferOwnership, invest(address,uint8), withdraw, forceWithdraw(uint256), getContractBalance, getPlanInfo, getPercent, getResult, getUserDividends, etc. — 33/33 selectors matched).
- At Polygon block `99579466`: owner/dev/pro = `0x8285A274316496165682E984Ebd11183814aeb2F`; `INVEST_MIN_AMOUNT = 10 ether`, `PERCENT_STEP = 3`, `PERCENTS_DIVIDER = 1000`, `PENALTY_STEP = 500`, `startUNIX = 1628455228`, `totalStaked = 10 POL`, `getPercent(0) = 5969` (596.9%/day), `getResult(0,10e18) = (5969, 835.66e18, finish≈now+14d)`.
- Native balance = **6,832,140,625,000,000,000 wei = 6.832140625 POL**.

### Bug / path
`getPercent(plan)` adds `3 × (block.timestamp − startUNIX) / 1 days` to base plan percent; after ~5.4 years since `startUNIX` (2021-08-08), plan 0 yields 5,969/1000 per day. `getUserDividends` for plan <4 pays `amount × percent/1000 × elapsed/1 days` capped at deposit finish, and `withdraw()`:
- requires `totalAmount > 0`;
- caps `totalAmount` to `address(this).balance` if dividends exceed balance;
- sets `user.checkpoint = block.timestamp` before `msg.sender.transfer(totalAmount)`.

So an attacker deposits the 10 POL minimum into plan 0:
1. `invest(address(0),0)` with 10 POL: fees 6% dev + 6% pro + 6% referral-sink to dev (since no referrer) = 18% = 1.8 POL; contract pool rises from **6.832140625 POL to 15.032140625 POL**.
2. Wait 6 hours (`21600s`): accrued dividends = `10 × 5.969 × 21600/86400 = 14.9225 POL` ≤ pool 15.032140625 POL. (Maximum safe wait before exceeding pool is 21758s ≈ 6.044h, which would yield 15.03214 POL; 6h is used in the deterministic PoC.)
3. `withdraw()` sends `totalAmount = 14.9225 POL` to attacker; `require` passes; no dev fee on withdraw in this contract. (The 6h amount is below the pool, so this passes whether the clone caps or sends the accrued amount; the deterministic PoC uses clean EOA `0x000000000000000000000000000000000000bEEF` because an initial test address had EIP-7702 delegation code on Polygon and `.transfer` 2300-gas OOGed.)
4. Attacker net = `14.9225 − 10 = +4.9225 POL`; contract residual = 0.109640625 POL. (`getUserDividends` also reaches 14.9225 POL; no referred bonus path needed.)

### Before / after state (Polygon pin 99579466)
| Item | Before | After invest | After 6h withdraw |
|---|---:|---:|---:|
| Stake contract POL balance | `6,832,140,625,000,000,000` | `15,032,140,625,000,000,000` | `109,640,625,000,000,000` (0.109640625 POL) |
| Attacker POL balance (started with 10 POL) | `10 POL` | `0` | `14.9225 POL` |
| Attacker net | 0 | `-10 POL` deposit | **`+4.9225 POL`** (withdraw 14.9225 POL) |
| Contract `getUserCheckpoint` | 0 | deposit timestamp | withdrawal timestamp |
| Contract residual | 6.832140625 POL | 15.032140625 POL | 0.109640625 POL |

### Economics
- POL at pin: **$0.05642701365** (DefiLlama timestamp 1798075000); gross profit `4.9225 × 0.056427 ≈ $0.2778`.
- Gas: two transactions (~300k gas total) at a conservative 100 gwei = 0.03 POL (~$0.0017); at actual Polygon gas 30 gwei ≈ 0.009 POL (~$0.0005); net ≈ **+$0.276**. Capital 10 POL ≈ $0.564; time gate ~6.0h (max safe 6.044h).
- Trigger: anyone calls `invest(address(0),0)` with 10 POL and `withdraw()` after 6h (up to 6.044h); no role/oracle/flash loan. The pool starts with 6.832140625 POL; net profit is 4.9225 POL at 6h (up to ~5.032 POL at 6.044h before exceeding pool balance). Competing existing depositor could withdraw first, reducing profit (falsifier). The contract is still live and dormant (`totalStaked=10 POL` since deployment, no newer withdrawals visible).

### Additional checks (not primary findings)
- `BNB_FACTOR_REFUND 0xefa1...` holds 2.04 BNB but `refund()` pays only `refundedBNB[msg.sender]` for 13 hardcoded addresses; `setRefunds`/`exit` only `von` (deployer). Attacker not among them; not extractable unprivileged.
- `BUSD_FACTOR_v3` pools hold ~0.174 BUSD each, below 10 BUSD min deposit; `BNB_FACTOR_v3 0xf807...` holds 0.001016 BNB below two-min-deposit setup cost; `BNB_CHRISTMAS_MINER 0xa217...` 0.000853 BNB; dust. `BUSD_MINTER 0xe597...` holds 6.4544 CAKE + 0.6923 BUSD: CAKE cannot be moved because BUSD_MINTER only calls BUSD (`busd`) in all functions; CAKE is stuck. `BINANZILLA_POOLS 0x57c0...` 951.55M BINANZILLA, `METAPRINT_STAKING` 0.133 METAPRINT, PULSECAKE/PULSE tokens have no DEX pairs (DexScreener `pairs=null`); illiquid/zero USD.
- Original 8 adapter miners: C AKE/BUSD/DOGE/ETH/MATIC/USDC/AVAX/FTM balances are tiny (total ≈$2.295 TVL reported by DefiLlama); referral math only yields ~3.14% fractional gain for ERC-20 `/7` miners at tiny deposit sizes and absolute profit ≤ fractions of a cent; native `/10` miners are negative before gas. Checked and not promoted.

## PoC / reproduction
```bash
cd research/campaigns/remaining-defi-categories/waves/wave_26/work/multi-chain-miner/fuzz
set -a; . [local-workspace]/.env; set +a
export BSC_RPC=https://bsc-rpc.publicnode.com
export POLYGON_RPC="https://lb.drpc.org/ogrpc?network=polygon&dkey=$DRPC_API_KEY"
forge test --match-test "test_bnbFactorCompoundingDrain|test_polyStakeDrain|test_knownPositiveControl_leakyVault|test_bnbFactorSingleDepositNoBonusCannotWithdraw|test_bnbFactorWithoutDepositCannotWithdraw|test_polyStakeImmediateWithdrawReverts|test_polyStakeMinDepositReverts" -vv
```
Tests on deployed bytecode at pinned blocks:
- `test_bnbFactorCompoundingDrain` — deploys helper 0.01 BNB referral, attacker 0.01 BNB plan 0, 65×3-day compounds, 2.8-day final wait; asserts +0.0577 BNB attacker receipt and pool drained to dust.
- `test_polyStakeDrain` — deposits 10 POL, warps 6h, withdraws 14.9225 POL; asserts attacker final balance 14.9225 POL and pool residual 0.109640625 POL.
- `testFuzz_polyStakeDrain(uint32 waitSeconds)` — bound 6h..21750s; asserts attacker receives accrued dividends (4.9225..15.0261 POL) and pool decremented exactly.
- `test_knownPositiveControl_leakyVault` — deliberately leaky vault drained half its 10 ETH, confirming balance-delta harness detects known-positive.
- Negative controls: immediate stake withdraw reverts `User has no dividends`; below-min deposit reverts; single BNB_FACTOR deposit with no referral bonus reverts `User has no dividends`; no-deposit withdraw reverts.
- Additional fuzz: `testFuzz_polyStakeDrain` (1,000 runs if `--fuzz-runs` passed); BNB_FACTOR fixed-state path uses deterministic loop because 65-day compounding state is time-gated; `test_bnbFactorCompoundingDrain` itself is the deployed-code PoC.

## Risks / limitations
- **Timing / gas / pool competition:** BNB path requires ~198 days of sporadic compound transactions and a helper deposit; other users or the deployer's fee flows cannot directly sweep the pool, but other miners can withdraw first. Polygon path requires 6.0h (max safe 6.044h) and 10 POL deposit; if the existing depositor withdraws during the window or the pool balance drops, attacker profit shrinks/below deposit.
- **Source verification:** Polygon `0x3DE0...` is unverified; behavior is established from exact selector match, on-chain getters (dev/pro/startUNIX/getPercent/getResult) and a direct fork test against the deployed bytecode. BSC `0xB91F...` is verified BNB_FACTOR_v3 solc 0.6.12.
- **Tiny absolute values and token illiquidity:** BNB_FACTOR pool 0.0623 BNB (~$28); Polygon stake pool 6.832 POL (~$0.39); other lineage pools token balances lack DEX liquidity and are not counted.
- **Admin powers:** `ceo1=0x8285A2...`/`ceo2` can receive fees but have no sweep function in BNB_FACTOR_v3; `renounceOwnership` etc. not used. Multi-Chain Miner's other families have centralization; not required for these permissionless paths.
- **No admin/privileged path used** for either finding.

## Fix direction
- BNB_FACTOR_v3: cap plan duration/compoundExtension and compounded amount or make `compound()` fund rewards from actual yield; remove `referralBonus > 0` as a withdrawal precondition (or track/consume bonus separately without blocking dividends); cap `totalAmount` and dev fee consistently; enforce solvency invariant `sum claims <= address(this).balance`.
- Polygon stake: reset `startUNIX`/snapshot percent per deposit or cap total percent (per day ≤ advertised 0.3%/day); disallow unbounded `PERCENT_STEP * elapsed`; cap `getResult`/`getUserDividends` to pool balance and require funded rewards.
