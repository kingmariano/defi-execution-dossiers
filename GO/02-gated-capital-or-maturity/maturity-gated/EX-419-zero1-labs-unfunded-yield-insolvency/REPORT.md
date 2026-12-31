# EX-419 — Zero1 Labs — Ethereum

**Verdict:** GO · **Category:** maturity_gated
**Confidence:** MEDIUM · **State checked at:** 2026-12-31T00:16:11Z / Ethereum block **26746630** (`0x4bc1ad3a4239d926fbb0b2585e56a00f434e65be194348cd473180fbf7db6966`, base fee 0.2357716 gwei, gasPrice 0.366421561 gwei)
**Dossier:** `extractables/conditional/EX-419-zero1-labs-unfunded-yield-insolvency.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

Zero1 Labs' four DEAI staking vaults promise 10–25% APR with no reward reserve and a fixed-supply
token (no mint path); interest is paid out of other depositors' principal. At fresh block
**26746630**, `DailyVesting v3` (`0x8DBA…aB42`) holds **5,422,482.72 DEAI** and still pays **25% APR**
for a **23,667,687 s (273.93-day)** linear vest. A fresh fork reproduces the full cycle: 0.3115 ETH
($498.51) buys 1,168,594.48 DEAI, stakes, claims 1,390,896.50 DEAI after the lock (222,302.02 DEAI
interest), sells back to ETH for 0.356490637 ETH; after 1.2M conservative gas the **expected net is
$71.30** (all-in **$499.22 ≤ $500**). The gate is **maturity**: full profit requires waiting to
**2027-09-30T22:37:38Z** from a pin-time stake; claims are linear so the position can be partially
unwound earlier. **GO — maturity_gated** (confidence MEDIUM: future DEAI price/liquidity and
owner rescue/pause risk across 274 days).

## 1. Dossier re-derivation against live state

Evidence: `evidence/raw_rpc_eth_26746630.json`, `evidence/live_state_eth_26746630.json`,
`evidence/code_hashes.json`, `evidence/pin_block.json`, `evidence/fork_test.log`.

- **Pin:** Ethereum mainnet chain id 1, block **26746630**, hash `0x4bc1ad3a4239d926fbb0b2585e56a00f434e65be194348cd473180fbf7db6966`, timestamp **1798676171** = 2026-12-31T00:16:11Z. Dossier pin was 26745085 (timestamp 1798657511 = 2026-12-30T19:05:11Z, 1,545 blocks / 5.18 h earlier). All relevant code/state unchanged except normal ongoing claims.
- **Deployed code unchanged:**
  - `DAILY1/2/3/VAULT4` proxies: 2,227 B, keccak `0x4d9be648c5bf39973670d9f8b481d5d0b971e6a2db2deccc6b98cde21c5dd83e`, EIP-1967 impl slots -> `0x35aa68e3FFC13E5732fC6f03A1e1f2ddc35A8802` (DAILY1/2/3) and `0x35eAfaf630d56C8D647e490bcB28f94345f3bD0E` (VAULT4).
  - DailyVesting impl `0x35aa…8802`: 6,229 B, keccak `0x16eced29beb2d1b0fbb4bba67fdb510d7c6e31ec4ab7aecdd3c1fbb2af59b5cb` (verified source, solc 0.8.15). ProxyAdmin owners / vault owner remain EOA `0xFA330efFB7E7ee28eF11e4D0460391E9fc4409e2`.
  - DEAI `0x1495…05ea`: 18 decimals, `totalSupply = 1,000,000,000e18` (1e27), no reserve/mint to vaults; DailyVesting has no funding function except `stake()` and owner `rescueERC20Token`.
- **Bug path in deployed DailyVesting source:** `claim()` calls `_getWithdrawAmount(msg.sender, 0)`:
  - `percentAmount = balance * APY / 1e27`; `perSecond = percentAmount / 31,104,000` (360-day year).
  - `balanceByLockedPeriod = min(secondPassed, lockPeriod) * (balance / lockPeriod)`.
  - `_percentByLockedPeriod = min(secondPassed, lockPeriod) * perSecond`.
  - Contract transfers `amount = balanceByLockedPeriod + percentByLockedPeriod - payed` from its own DEAI balance. There is no yield source, so interest is funded by other stakers' principal; `token.balanceOf(vault) == totalVesting - totalClaming` exactly at pin, proving no external reserve.
- **Live state at fresh pin (all raw fields in `evidence/live_state_eth_26746630.json`):**
  - DAILY1: balance **1,180,676.680262092444363217 DEAI**, APY 15%, lockPeriod **7,889,229 s** (91.31 d), `isVestingStop=false`, `isClaimStop=false`, totalVesting 49,165,042.0617, accTotalVesting same.
  - DAILY2: balance **963,297.531826209648192517 DEAI**, APY 20%, lockPeriod **15,778,458 s** (182.62 d), open.
  - DAILY3: balance **5,422,482.722852778467418397 DEAI**, APY 25%, lockPeriod **23,667,687 s** (273.93 d), open, `totalVesting=17,094,163.060166880383591950`. This is the primary target.
  - VAULT4: balance **6,751,785.108261540608429064 DEAI** (`perSecondInterestRate=3,170,979,198` = 10% APR, announce delay 864,000 s, `totalDeposited=37,216,889.872822379258648294`, `totalClaimed=1,176,050.312170688131604530`). Since dossier pin, `totalClaimed` rose by **12,789.855210408950614855 DEAI** and `balance` fell by exactly the same amount — claims are actively draining the vault.
  - Also read 7 lineage vesting proxies (no APR): P1WEI 1 DEAI, P60400 60,400.605 DEAI, P42735 42,735.487 DEAI, P3243 3,243.799 DEAI, P2939094 2,939,094.740 DEAI, P0 0, P9653794 9,653,793.978 DEAI. Not part of the yield path.
- **Unprivileged reachability:** `stake()` only requires `!isVestingStop`, `_amount > 0`, `totalHardCap==0` (read 0), and `addressInfo[sender].balance==0` (fresh address). `claim()` checks `!isVestingStop` only. Fork tests confirm stake + claim work; owner-only rescue/upgrade calls revert from unprivileged caller (`test_owner_rescue_negative_control::unprivileged rescue reverts`). Owner rescue itself **succeeds** (positive control) — see risks.
- **Fork proof (7/7 PASS at block 26746630, `evidence/fork_test.log`, `fork_rec.log`, `fork_more.log`, `dryrun_3115.log`):**
  - `test_compare_vaults_500usd`: DAILY1 net $12.19 at 91.31 d; DAILY2 net $37.36 at 182.62 d; DAILY3 net **$71.68** at 273.93 d (0.3124 ETH input).
  - `test_sweep_v3_sizes` / `test_sweep_more_sizes`: monotonic until ~6–8 ETH; peak **8 ETH input -> net $268.89** after 1.2M gas (unconstrained, >$500 capital).
  - `test_recommended_sizes_with_conservative_gas`: 0.02 ETH -> **$5.06**; 0.3115 ETH -> **$71.30**; 8 ETH -> **$268.89**.
  - `test_v4_10pct_365d`: 0.3124 ETH in VAULT4 for 365 days + 10d announce -> net **$36.65** (worse than DAILY3).
  - `test_flashloan_hypotheses`: lender balances zero for DEAI; same-block claim = **0**.
  - `test_owner_rescue_negative_control`: unprivileged rescue reverts, owner rescue succeeds.

### Difference table (dossier vs fresh live)

| Item | Dossier (block 26745085) | Live at block 26746630 | Difference |
|---|---|---|---|
| Vault3 balance/lock/APY | 5,422,482.722852778467418397 / 23,667,687 / 25% | identical | none |
| Vault1/2 balances/APY/lock | 1,180,676.680262… / 963,297.531826…; 15%/20% | identical | none |
| Vault4 balance | 6,764,574.963471949559043919 | 6,751,785.108261540608429064 | **−12,789.855210408950614855 DEAI** (claims since pin); `totalClaimed` +12,789.855210409 exactly |
| Vault4 `totalWithdrawal` | 29,289,054.452390150518614700 (balance-implied) | balance-implied 29,289,054.452389015051861470; raw slot `0x6b56ee02` = 30,224,950.543730530943272090 | balance identity holds to the wei; raw slot 0x6b56ee02 differs by constant 935,896.091341 DEAI (non-simple counter) |
| DEAI price | $0.0003486403829741693 (DefiLlama 2026-12-30) | DefiLlama $0.00034667813984635434 (ts 1798675684); Uniswap V3 pool spot 2.1765448e-7 WETH × ETH $1,600.36 = **$0.00034833** | −0.6% vs dossier oracle, pool matches dossier |
| Interest-profit example 100k DEAI v3 | $6.6322 (dossier price) | $6.5945 at live DefiLlama; 0.3115 ETH full-budget fork net **$71.30** | live token price slightly lower; full-budget sizing needed for $5+ |
| Gas | “$0.5–5” | 0.3664 gwei; conservative 1.2M gas = 0.0004397 ETH = **$0.70** | live gas cheap |
| Flashloan | “no flash loan needed” | proved impossible atomic (same-block claim=0; time lock) and unnecessary (capital ≤ $500) | confirmed with exact lender balances |

Bug still present, path reachable, no upgrade/pause: **yes**. Code hashes unchanged; vault open; fork succeeds.

## 2. Cross-chain funding and repatriation (ETH treasury)

Evidence: `evidence/bridge_and_exit.json`, `evidence/calculations.json`.

- **ETH → target chain:** Not applicable — the vaults are on **Ethereum mainnet**, the treasury chain. ETH is the native gas token. Wrap `0.3115 ETH` via `WETH.deposit()` (`0xC02aaA39b223FE8D0A0e5C4F27eAD9083C756Cc2`), swap WETH→DEAI on Uniswap V3 pool `0x1385Fc1Fe0418ea0B4Fcf7Adc61FC7535AB7F80d` fee 3000 via `SwapRouter 0xE592427A0AEce92De3Edee1F18E0157C05861564`. No bridge fee, time, or minimum.
- **Target chain → ETH:** After `claim()`, approve router and swap DEAI→WETH on the same Uniswap V3 pool (fee 3000, live reserves **21,298,462.516 DEAI / 1.495853 WETH**, tick -153412, sqrtPriceX96 36962674796513683579884416), then `WETH.withdraw()`. Fork proof: 0.3115 ETH → 1,168,594.476 DEAI → after lock 1,390,896.498 DEAI → **0.356490637 ETH**; gross +0.044990637 ETH; net after gas **+0.044550931 ETH ($71.30)**. Exit is same-chain, no bridge risk.
- **Gas-token acquisition:** ETH already in treasury; no acquisition needed.
- **Fallbacks:** DEX aggregator (1inch/0x) routing through the same V3 pool if router path changes; split exit if pool depth shifts. No CEX listing verified for DEAI — do not rely on CEX. No other WETH pair on Dexscreener (only a V4 DEAI/BEARDY pair with no volume, unusable).
- **Net repatriated value:** **$71.30** at spot Chainlink ETH/USD $1,600.36.

## 3. Private mempool / front-running

- **Ethereum mainnet has a public mempool.** Exact private route: **Flashbots Protect** `REDACTED` (or `REDACTED/fast`) or **MEV Blocker** `https://rpc.mevblocker.io`, set as `BROADCAST_RPC_URL` and run `./submit.sh stake|claim`; do not submit to a public RPC. Alternative: Flashbots `eth_sendBundle` for atomic claim+sell.
- **Copycat analysis:** The stake itself is a time-locked position; a copycat starting after you cannot steal your interest because DAILY3 pays your own linear accrual and the vault has 5.42M DEAI (far more than one $500 stake's ~222k interest). A copycat staking a large amount could drain the vault's existing balance before your maturity; monitor vault DEAI balance and consider early partial claims. The exit claim reveals 1.39M DEAI for sale (~$572 notional); a public sell can be sandwiched. Use private RPC / bundle for claim and sell; worst case slippage on $572 at 1.5 WETH pool is material but bounded; `MIN_WETH_OUT=0.33 ETH` aborts a bad fill.
- **Worst-case ordering loss:** stake tx reverts = gas only (~$0.1); exit sandwich beyond min-out = revert gas only. If vault is drained/paused, principal is at risk (see §8).

## 4. Flashloan feasibility

Evidence: `evidence/flashloan_analysis.json`, `evidence/fork_test.log` (`test_flashloan_hypotheses`).

1. **Atomic flashloan of DEAI:** **impossible**. Tested live providers:
   - Uniswap V3 DEAI/WETH pool `0x1385…` holds **21,298,462.516 DEAI**; supports `flash(recipient,amount0,amount1,data)` with **0.30% fee** (<0.3% = 3000/1e6). Borrowing the recommended 1,168,594.476 DEAI would owe **3,505.78 DEAI** fee (repay 1,172,100.259 DEAI). Same-block `claim()` pays **0 DEAI** (fork-proven); principal only unlocks linearly over 23,667,687 s → cannot repay in the same tx.
   - Aave V3 Pool `0x87870Bca3F3fD6335C3F4ce8392D69350B4fA4E2`: `getReserveData(DEAI)` returns all zeros (DEAI not listed); Pool DEAI balance 0. Balancer V2 Vault DEAI balance 0; Morpho Blue DEAI balance 0; Euler connector DEAI balance 0.
2. **Acquisition-only flashloan:** **impossible**. Borrowing 0.3115 WETH (e.g. Balancer 0% or Aave 0.05% = 0.00015575 WETH ≈ $0.25) to buy DEAI still leaves the DEAI locked in DAILY3 for 273.93 d; no same-tx proceeds to repay.
3. **LP/receipt/PT token flashloan:** **not applicable**. DailyVesting stores positions in internal `mapping(address => VestingInfo)` (`balance`, `payed`, `lockTime`); there is no ERC20/ERC721 receipt, PT, or LP token. Position is non-transferable and cannot be flash-borrowed or posted as collateral.
4. **Flashloan + collateralized loop:** **not applicable**. No DEAI lending market (Aave reserve absent; Balancer 0 DEAI; Morpho 0 DEAI); no market accepts the vesting position as collateral; leverage cannot bridge the time lock.
5. **Cross-chain / non-atomic variant:** All vaults are on Ethereum mainnet where the ETH treasury sits; no bridge route exists or is needed. Atomic is impossible due to the 23.67M s linear vesting; best non-atomic funding is own capital ($499.22 all-in, within the $500 budget).
6. **Final determination:** **impossible atomically** (time-locked linear vesting, same-block claim = 0) and **unnecessary** (required capital $499.22 < $500 budget). `flashloan_feasible=false`, `flashloan_fee_usd=0`.

## 5. Minimum capital and loopability

- **Recommended full-budget strategy (0.3115 ETH):** principal 0.3115 ETH = **$498.51214**; conservative gas 1.2M × 0.366421561 gwei = 0.000439705873 ETH = **$0.70369**; **all-in $499.2158 ≤ $500** (no bridge, no flashloan fee, token acquisition slippage included in fork swap). Expected net at maturity **$71.2975** ($0.044550931 ETH). Net return **14.28%** over 273.93 days on all-in capital.
- **Absolute threshold to clear $5 net:** 0.02 ETH principal ($32.01) + $0.70 gas = **$32.71 all-in** → net **$5.06** after 273.93 d (fork `test_recommended_sizes`). 0.015 ETH nets $3.64 after conservative gas (below $5). So minimum ~$33 all-in.
- **$500 fits?** Yes with $0.78 headroom; `min_capital_usd` in verdict reports the recommended all-in $499.22.
- **Loopability:** Binding constraint is the 273.93-day lock plus finite vault balance / owner risk. After full lock, `addressInfo.balance` is set to 0, so the same address can restake principal and repeat while DAILY3 has DEAI. Per-cycle profit for 0.3115 ETH ≈ **$71.30**; cumulative 1 cycle $71.30 (maturity 2027-09-30), 2 cycles ~$142 (maturity 2028-06-30), until vault balance is exhausted (~24 cycles of ~222k DEAI interest against 5.42M DEAI = ~18 years, but other stakers/owner will drain/pause long before). Decay: each cycle reduces vault balance by ~222k DEAI; no compounding beyond full principal re-stake. Stop condition: DAILY3 DEAI balance < amountToWithdraw (~1.39M DEAI at full lock) or owner pauses/rescues or net < gas. Not a fast stream; primary execution is **1 cycle**.
- **Early partial unwind:** `claim()` is linear over 273.93 d; you can claim a pro-rata slice of principal+interest at any time (same-block = 0, so flashloan cannot exploit). This reduces principal-at-risk but gas per claim (~$0.1) argues for e.g. monthly claims if worried about owner rescue.

## 6. Maximum profit and siblings

- **Budget-capped optimum (recommended):** 0.3115 ETH -> net **$71.30** (all-in $499.22).
- **Unconstrained optimum:** size sweep on the live V3 pool shows net peaks at **8 ETH input** (~$12,802.88 principal, $12,803.58 all-in) → **$268.89 net** after 1.2M gas: buys 5,488,933.87 DEAI, claims 6,533,095.14 DEAI (interest 1,044,161.27 DEAI < 5.42M vault balance), sells for 8.1684574 ETH. Above 8 ETH net declines (10 ETH $267.66, 15 ETH $255.25, 30 ETH $197.10) because V3 price impact dominates and the vault interest cap (28.5M DEAI stake) is approached. This larger optimum is `capital_gated` beyond the $500 budget and is not the primary recommendation.
- **Sibling vaults at the same protocol** (live, block 26746630):

| Target | Chain | Address | TVL/balance | Est. net at ~$500 | Status | Evidence |
|---|---|---|---|---|---|---|
| DailyVesting v1 (15%, 91.31d) | Ethereum | `0x7AabE771aCcAa3F54a1B7c05d65c6E55d0Cd0Af6` | 1,180,676.68 DEAI ($409) | $12.19 | live/open, lower APR | `fork_test.log` |
| DailyVesting v2 (20%, 182.62d) | Ethereum | `0x88062FE2751f3D5cEC18F6113A532A611632ae79` | 963,297.53 DEAI ($334) | $37.36 | live/open, lower APR | `fork_test.log` |
| DailyVesting v3 (25%, 273.93d) | Ethereum | `0x8DBA1f564458dd46283ca3a4CDf6CA019963aB42` | 5,422,482.72 DEAI ($1,879) | **$71.30** | live/open, **best (primary)** | `fork_test.log` |
| Staking Vault v4 (10%, 10d announce) | Ethereum | `0x68605AA964F25aC8c7C159331F9dF050321FDcc6` | 6,751,785.11 DEAI ($2,340) | $36.65 at 365d | live/open, lower APR; impl unverified | `fork_test.log` |
| 7 lineage vesting proxies | Ethereum | see `siblings_overlap.json` | ~13.1M DEAI total | $0 | no unprivileged yield/claim path | recon + negative controls |
| Other chains/deployers | — | none | — | $0 | Zero1/DEAI only Ethereum; deployer creations all Ethereum | `siblings_overlap.json` |

- **Cap:** V3 pool exit depth (1.496 WETH / 21.30M DEAI) and vault DEAI balance 5.42M; max budget strategy $71.30; unconstrained $268.89. **Overlap:** `pocs/INDEX.csv` only EX-419 for Zero1/DEAI; no prior EX-01..EX-416 report matches; no duplicate/same-target overlap.

## 7. Timing, locks and maturity

- **Gate:** DAILY3 `lockPeriod` = **23,667,687 s = 273.9316 days** from the stake block timestamp; no owner/oracle/keeper gate needed. Stake is permissionless any time while `isVestingStop=false`. `claim()` allowed at any time; full payout only at `stakeTime + 23,667,687 s` (at pin-time T0 2026-12-31T00:16:11Z → **maturity 2027-09-30T22:37:38Z**). Stake later shifts maturity by exact elapsed seconds.
- **Cannot shorten/bypass:** No transferable receipt/secondary market; no early-exit/borrow market; partial linear claims only advance a fraction (and reduce remaining accrual? No — cumulative total stays `balance+interest` at full lock, but you can recover pro-rata principal earlier).
- **Dated calendar (pin T0 = 2026-12-31T00:16:11Z):**
  - **T0 (2026-12-31):** preflight, stake 0.3115 ETH via DAILY3 (maturity timestamp recorded = T0+23,667,687s).
  - **T0 → 2027-09-30:** optional monthly partial `claim()` slices (linear) to reduce exposure if owner-vault risk increases; monitor DAILY3 DEAI balance and owner/impl state.
  - **2027-09-30T22:37:38Z:** full claim (principal + ~222,302 DEAI interest).
  - **Same block / private RPC:** swap DEAI→WETH on V3 fee 3000, unwrap WETH to ETH; expected 0.356490637 ETH gross, $71.30 net after gas.
  - **Repatriation:** already Ethereum ETH treasury; no bridge.

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract: owner calls `rescueERC20Token` or `setVestingStop`/`setLockPeriod`/`setApy` via ProxyAdmin (no timelock) during 274d | M | H | Owner EOA dormant since 2026-08-07; preflight codehash/lock/APY; monitor; claim linearly early to reduce exposure; worst case lose unclaimed principal ≤$498.51 | Owner can still rug/pause at any time |
| Smart contract: vault drained by other stakers before your claim; `claim()` reverts (insufficient balance) | M | H | Vault has 5.42M DEAI vs our 1.39M claim; claims are ~55k/115k DEAI events; monitor balance; claim early/split; abort if vault < amount due | Vault is insolvent by design; first-come |
| Market: DEAI price/liquidity falls over 274d; V3 pool removed or ETH price moves | H | H | Profit requires ~14% return; exit immediately at maturity; split swap; MIN_WETH_OUT=0.33 ETH; worst case principal $498.51 partially/fully lost if DEAI→0 | Unhedged 274d altcoin exposure |
| Execution: gas spike, RPC/archive failure, nonce/ordering, wrong chain | L | L | Chain-id/codehash/preflight guards; private RPC; 1.2M gas budget (10× spike still nets ~$64); retry | Minimal |
| MEV/front-run: sandwich on exit swap / copycat drains vault balance | M | M | Flashbots Protect/MEV Blocker `BROADCAST_RPC_URL`; `MIN_WETH_OUT`; stake tx time-locked; split exit | Builder/private route residual |
| Bridge: none (Ethereum mainnet same-chain) | L | L | No bridge required; ETH native treasury | None |
| Regulatory/legal: exploiting insolvent yield scheme; securities/tax/sanctions | L | M | Permissionless public contracts, no KYC/allowlist; comply with local law; document basis | Jurisdiction-dependent |
| Counterparty/admin: owner EOA + ProxyAdmin; no timelock; owner could upgrade impl | M | H | Pin impl slot/codehash in preflight; owner dormant 4.5 months; monitor; linear early claims | Upgrade can change rules |
| Token behavior: DEAI fixed-supply 18-dec ERC20; no fee-on-transfer/blacklist observed | L | L | Fork test exact transfers; fixed supply; check codehash/allowance | Standard ERC20 risk |
| Oracle/valuation: DEX price/ETH oracle variance; dossier used DefiLlama mark | L | L | Fork quotes exact V3 swap; report uses live pool + Chainlink ETH/USD $1,600.36; no oracle dependency in vault | Valuation moves with market |

- **Worst-case loss:** if owner rescues or vault drains immediately after stake and no partial claims made: **~$498.51 principal + $0.70 gas ≈ $499.21** (plus any failed exit gas ~$0.1). Partial monthly claims reduce this pro-rata. If DEAI price falls 20% over 274d, net flips negative (~−$28 at full exit) even if vault pays. Upside capped by vault balance/V3 depth ($71.30 budget; $268.89 unconstrained).

## 9. Execution package

- **Files:** `broadcast/README.md`, `broadcast/foundry.toml`, `broadcast/src/EX419Cycle.s.sol`, `broadcast/test/EX419Fork.t.sol`, `broadcast/run.sh`, `broadcast/submit.sh`, `broadcast/unsigned_txs.json`; vendored `broadcast/lib/forge-std/` unlisted. Evidence in `evidence/`.
- **Exact commands/env (names only):**
  ```bash
  cd execution-campaign/reports/EX-419-zero1-labs-unfunded-yield-insolvency/broadcast
  READ_RPC_URL="<archive Ethereum RPC>" ./run.sh --preflight     # or set INFURA_API_KEY
  READ_RPC_URL="<archive Ethereum RPC>" ./run.sh --dry-run       # fork at block 26746630, no key/tx
  export CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX419
  export PRIVATE_KEY="<from env/keystore>"
  export BROADCAST_RPC_URL=REDACTED
  READ_RPC_URL="<archive Ethereum RPC>" ./submit.sh stake
  # wait 23,667,687 s from stake timestamp (or run claim early for partial pro-rata)
  READ_RPC_URL="<archive Ethereum RPC>" ./submit.sh claim
  ```
- **Preflight/abort conditions:** chain id 1; DAILY3 proxy/DEAI/WETH/Router/Pool/impl codehash match pin; impl slot still `0x35aa…8802`; `isVestingStop=false`; `lockPeriod=23667687`; `APY=25e25`; DAILY3 DEAI ≥300,000; pool WETH ≥0.5; script `MIN_DEAI_OUT=1.05M DEAI`, `MIN_WETH_OUT=0.33 ETH`; claim checks `getContractInfo(who).amountToWithdraw>0` and vault balance ≥ amount due; broadcast requires `CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX419`.
- **Simulation evidence:** `evidence/fork_test.log`, `fork_rec.log`, `fork_more.log`, `dryrun_3115.log`, `run_dryrun.log`.
- **Private-mempool submission:** set `BROADCAST_RPC_URL` to Flashbots Protect `REDACTED` or MEV Blocker `https://rpc.mevblocker.io`; `submit.sh` wraps `forge script ... --broadcast`; never use public mainnet RPC for exit.
- **Rollback/exit plan:** if stake reverts → gas only; if claim reverts due to pause/insolvency → monitor owner/state and claim partial slices; if swap reverts after claim → DEAI stays in wallet, retry with fresh min-out/split/aggregator; if vault is paused after stake, owner must unpause for `claim()` (`isVestingStop` gates both).

## 10. Verdict and reasoning

**GO — `maturity_gated` (confidence MEDIUM).** The unfunded-yield insolvency path is live on Ethereum mainnet at block 26746630; the code is verified, unchanged, open, and fork-proven. An unprivileged 0.3115 ETH stake in DailyVesting v3 (`$499.22` all-in, ≤$500) produces **$71.30 expected net** after gas/slippage at the **273.93-day maturity 2027-09-30T22:37:38Z** from pin time (0.02 ETH minimum yields $5.06). Atomic flashloan is impossible (same-block claim = 0; 23.67M s linear vest) and unnecessary (capital within budget). Residual risks are real and explain MEDIUM confidence: (1) the owner EOA/ProxyAdmin can rescue tokens, pause, or change lock/APY with no timelock — worth ~$499 worst case; (2) the 274-day unhedged DEAI price/liquidity exposure and vault first-come insolvency can erase the ~14% expected return. Positives: owner has been dormant since Aug 2026, claims still pay, vault holds 5.42M DEAI (≈24× our interest), and the exit pool is live and fork-proven. The parent should package this as GO with explicit maturity/owner risk; do not present it as atomic or risk-free.

## 11. Evidence index

- `evidence/pin_block.json` — block 26746630 header hash/timestamp/basefee/gas.
- `evidence/raw_rpc_eth_26746630.json` — raw JSON-RPC calls/results at pin (all vault reads, code, slots, pool, lenders).
- `evidence/live_state_eth_26746630.json` — decoded live vault/pool state and V4 balance-identity reconciliation.
- `evidence/code_hashes.json` — keccak256/size for all checked contracts.
- `evidence/calculations.json` — exact recommended/threshold/unconstrained arithmetic and size sweep.
- `evidence/flashloan_analysis.json` — all six flashloan hypotheses with provider balances/fees.
- `evidence/bridge_and_exit.json` — same-chain ETH treasury/exit route, pool quote, fork proof.
- `evidence/siblings_overlap.json` — vault comparison, lineage proxies, overlap check.
- `evidence/owner_activity.json` — owner/deployer last tx + recent vault claims.
- `evidence/fork_test.log`, `evidence/fork_rec.log`, `evidence/fork_more.log`, `evidence/dryrun_3115.log`, `evidence/run_dryrun.log` — fork/script evidence.
- `evidence/UNVERIFIED.md` — future gas/price/liquidity/owner action, Vault4 unverified source, raw slot 0x6b56ee02 note.
- **UNVERIFIED blockers:** future 2027 gas and DEAI price/pool liquidity; future owner action; future other-staker claims; Vault4 impl source unverified (not in primary path). All live-state and fork claims above are verified at block 26746630.
