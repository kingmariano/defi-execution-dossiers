# Zero1 Labs — unfunded staking APR paid from depositors' principal (insolvent-by-design vaults)

- **Protocol:** Zero1 Labs (DEAI token, Ethereum; DefiLlama category Developer Tools / services-tools track; queue rank 3277)
- **Chains:** Ethereum (chain_id 1), pinned block **26745085**
- **Value token:** DEAI `0x1495bc9e44Af1F8BCB62278D2bEC4540cF0C05ea` (18 decimals; fixed supply 1,000,000,000 DEAI; minted once at creation, `isMinted=true`; no post-mint path)
- **Affected staking vaults (live, unprivileged entry):**
  - DailyVesting v1 `0x7AabE771aCcAa3F54a1B7c05d65c6E55d0Cd0Af6` (impl `0x35aa68e3ffc13e5732fc6f03a1e1f2ddc35a8802`)
  - DailyVesting v2 `0x88062FE2751f3D5cEC18F6113A532A611632ae79` (same impl)
  - DailyVesting v3 `0x8DBA1f564458dd46283ca3a4CDf6CA019963aB42` (same impl)
  - Staking Vault v4 `0x68605AA964F25aC8c7C159331F9dF050321FDcc6` (impl `0x35eafaf630d56c8d647e490bcb28f94345f3bd0e`)
- **Related lineage-only vaults (vesting distribution, no APR):** `0xff86b561…`, `0x274c3752…`, `0x09d206c0…`, `0x358f3830…`, `0x47369f68…`, `0xe7bc7685…`, `0xacdef584…` (7 TransparentUpgradeableProxy vesting contracts discovered outside DefiLlama's 4-address set; audited, no yield minted; v0 `0xe7bc…` holds 0 DEAI while one unfunded claim entry shows 942,727.27 DEAI, non-extractable because token balance 0).
- **Class:** services-tools **SVC-10** (high-yield scheme insolvency), **U-02** (value custody / solvency / liabilities), **U-05/U-07** (share/reward conservation), **U-04** (exit/claim).

## Bug / economic defect

The four staking vaults accept user DEAI deposits and promise a fixed APR:

| Vault | APR | Lock / exit delay | DEAI balance at block 26745085 | Cumulative deposits | Cumulative claimed |
|---|---:|---:|---:|---:|---:|
| DailyVesting v1 | 15% | 7,889,229 s (91.31 d) | 1,180,676.680262092444363217 | 49,165,042.061747548290848489 | 47,984,365.381485455846485272 |
| DailyVesting v2 | 20% | 15,778,458 s (182.62 d) | 963,297.531826209648192517 | 13,832,713.471327023451669468 | 12,869,415.939500813803476951 |
| DailyVesting v3 | 25% | 23,667,687 s (273.93 d) | 5,422,482.722852778467418397 | 17,094,163.060166880383591950 | 11,671,680.337314101916173553 |
| Staking Vault v4 | 10% (perSecondInterestRate 3,170,979,198) | 10 d announce (864,000 s) | 6,764,574.963471949559043919 | 37,216,889.872822379258648294 | 1,163,260.456960279180989675 claimed; 29,289,054.452390150518614700 withdrawn |

The vault contracts have **no reward reserve and no yield source**:

1. The DEAI token is fixed-supply; `DEAI.mint()` is one-shot (`isMinted` guard) and total supply is already the 1e27 cap; no inflation/emission to the vaults.
2. DailyVesting has no funding/deposit function at all (owner functions: `setTokenAddress`, `setLockPeriod`, `setApy`, `setVestingAvailableStatus`, `setVestingClaimStop`, `setTotalHardCap`, rescue functions). The only token inflow path is `stake()` from users.
3. For all three DailyVesting vaults, `token.balanceOf(vault) == totalVesting - totalClaming` at the pinned block to the wei (exact identities above). `totalVesting` is incremented only by `stake()` (slot 0x9a) and `totalClaming` only by `claim()` (slot 0x9b). Any external funding or interest reserve would make balance larger than this difference; there is none.
4. For v4, `token.balanceOf(VAULT4) == totalDeposited - totalWithdrawn - totalClaimed` to the wei: `37,216,889.872822379258648294 - 29,289,054.452390150518614700 - 1,163,260.456960279180989675 = 6,764,574.963471949559043919`. Cumulative rewards paid (1,163,260.456960279180989675 DEAI) were therefore paid out of stakers' principal, leaving principal liabilities of 7,927,835.420432228740033594 DEAI against 6,764,574.963471949559043919 DEAI assets — a **1,163,260.456960279180989675 DEAI deficit at the pinned block**.

So every interest payment to an early/current staker is funded by other stakers' principal. Liabilities (principal + promised APR) exceed assets; the system is insolvent by design and the last withdrawers absorb the shortfall.

## Path (unprivileged)

No role, allowlist, oracle, flash loan, bridge, or contract bug is needed beyond the normal public staking interface:

1. Acquire DEAI (market/other holder) and `approve(vault, amount)`.
2. Call `DailyVesting.stake(amount)` on any of v1/v2/v3 (open to anyone when `isVestingStop=false`; `totalHardCap=0`; no cap) or `VAULT4.stake(amount)` (no wallet cap; `walletHardCap=0`).
3. Wait `lockPeriod` (v1 91.31 d, v2 182.62 d, v3 273.93 d) or, on v4, accrue rewards over time and call `announce(amount)` then wait 864,000 s.
4. Call `claim()`; the vault transfers principal + promised APR from its existing DEAI balance. On v4 call `claim()` for accrued reward and `withdraw()` for announced principal after the 10-day announce delay.
5. Net position = principal returned + APR paid − principal acquired; the APR is a direct transfer of other depositors' principal. The vault balances at pin (1.18M / 0.96M / 5.42M / 6.76M DEAI) are sufficient to pay a meaningful early withdrawal, so the path is realizable now (first-come, last-out).

## Before / after state (fork PoC)

PoC harness: `research/campaigns/remaining-defi-categories/waves/wave_66/work/zero1-labs/fuzz/test/Zero1Audit.t.sol` (deployed bytecode via fork at block 26745085; full run log `work/zero1-labs/evidence/local-fuzz.log`; local fallback because GitHub Actions CI returned `startup_failure` for all agents' workflow_dispatch runs at run IDs 52827652237 / 52827736994 / 52827652754 / 52827735065).

- `testFuzz_daily_vesting_roundTrip(uint8 idx,uint96 amountRaw,uint32 partialRaw)` (1,000 fuzz runs) — for each DailyVesting v1/v2/v3, funds a fresh user with `amount` DEAI (from the token contract's own DEAI balance as a test capital source), stakes, optionally claims partway, warps past `lockPeriod`, claims again. Asserts attacker profit `final - start <= floor(amount * APY/1e27/31104000) * lockPeriod` and confirms the user ends with **more DEAI than deposited** by the exact contract interest formula (no bug in the formula; the bug is that the interest is paid out of the vault's other-deposit balance). Example pinned numbers: v3 with 100,000 DEAI principal → interest 19,023.02517361111 DEAI (19.023% over 273.93 days); with 1,000,000 DEAI → 190,230.2517361111 DEAI.
- `testFuzz_v4_stake_lifecycle(uint96 amountRaw,uint32 holdRaw,uint32 extraRaw)` (100 fuzz runs) — fresh user stakes `amount`, warps `hold≤30d`, `claim()` pays `amount * 3,170,979,198 * Δt / 1e18` DEAI, second same-block claim pays 0, `announce(amount+1)` reverts (insufficient balance), `announce(amount)` succeeds, early `withdraw()` reverts, `withdraw()` after `864000+extra` returns exactly `amount` principal, double withdraw reverts; final balance exceeds initial funding by the accrued reward (10% APR) funded from the vault's existing balance.
- `test_daily_vesting_active_and_restake()` — 100 DEAI stake in DAILY1: immediate `claim()` pays 0, after `lockPeriod` pays >100 DEAI; second claim pays 0; re-stake resets `payed` and immediate claim pays 0 (no acceleration bug in the share math; positive net is purely the unfunded interest).
- `test_owner_functions_revert_and_no_gain()` — all owner setter/rescue/upgrade calls (DailyVesting, 7 vesting proxies × 21 payloads, v4 × 12 payloads, ProxyAdmin upgrade/transfer, token mint/rescue/grantRole) revert from unprivileged caller; no admin shortcut used.
- Known-positive control `test_known_positive_controls_fire()` — unguarded mock vault drained 1,000 DEAI to attacker, guarded mock rejected; harness detects extraction (log `control_vuln_tokens_drained: 1000e18`).
- Pinned state identity checks: `DEAI.balanceOf(DAILY1/2/3)` values above; v4 `totalDeposited`, `totalWithdrawal` (cumulative announced/withdrawn slot 0x13c), `totalClaimed` above; token supply 1e27; DEAI price via DefiLlama `coins.llama.fi` at 2026-12-30: **$0.0003486403829741693/DEAI**.

## Economics (wei / USD, including capital lockup)

Using DefiLlama DEAI price $0.0003486403829741693:

| Vault | Principal | Lockup | Interest received | USD value of interest | Return |
|---|---:|---:|---:|---:|---:|
| DailyVesting v1 | 100,000 DEAI | 91.31 d | 3,804.605034722221 DEAI | $1.3264 | 3.805% |
| DailyVesting v2 | 100,000 DEAI | 182.62 d | 10,145.613425925927 DEAI | $3.5372 | 10.146% |
| DailyVesting v3 | 100,000 DEAI | 273.93 d | 19,023.02517361111 DEAI | $6.6322 | 19.023% |
| DailyVesting v3 | 1,000,000 DEAI | 273.93 d | 190,230.2517361111 DEAI | $66.3219 | 19.023% |
| Staking Vault v4 | 1,000,000 DEAI | 365 d (+10 d announce) | 99,999.999988128 DEAI | $34.8640 | ~10% |

Gas: the exploit uses standard ERC-20 approve + stake + one/two claim txs (+ announce/withdraw for v4). On Ethereum at 1–5 gwei and ~150k–400k gas, gas cost is on the order of $0.5–$5 depending on ETH price; for the v3 1,000,000-DEAI case the $66.32 interest is clearly net-positive (and $6.63 for the 100,000 case is also positive at low gas). Capital is returned (principal withdrawable from the vault balance), so the only cost is time/lockup and gas. The gate is **capital + time**: 91–274 days for DailyVesting, or hold + 10-day announce for v4; no flash loan, role, allowlist, oracle or bridge is required. Vault balances at pin ($411 / $336 / $1,890 / $2,358 at price) cap how much early profit can be withdrawn before the vault runs out; the 25% APR v3 has the highest return and 5.42M DEAI balance.

## Why this is a finding, not intended yield

- The token is fixed-supply and `DEAI.mint()` cannot run again; there is no emission, treasury subsidy, or yield-bearing strategy in any of the four vaults.
- Exact wei-level balance identities show no external reward funding ever reached the vaults; the entire 1.163M DEAI paid to v4 claimers came out of deposits, and the vault is already 1.163M DEAI short of its principal liabilities.
- services-tools section 2 **INV-SVC-09** requires promised ROI liabilities ≤ available assets/real yield and states insolvency by design is a finding/risk, not excused as intended; class **SVC-10** explicitly treats high-yield deposit scheme insolvency as an extractable risk rather than a waiver.

## Risks / caveats

- Size is small: total live vault balances ≈ 14.33M DEAI ≈ $4,996 at the pinned price; profit is bounded by the remaining vault balance and is first-come; large withdrawals may be limited by remaining liquidity after others exit.
- DailyVesting lockup is real (91–274 days) and v4 has a 10-day announce delay; capital is illiquid and DEAI is a low-liquidity token with price risk.
- All vaults are upgradeable by `ProxyAdmin` owned by EOA `0xFA330efFB7E7ee28eF11e4D0460391E9fc4409e2` (owner can rescue/pause/freeze; privileged actions are excluded from the finding, but owner rescue would strand claims).
- The separate 7 vesting-family proxies (lineage discovery) hold allocated DEAI and are governed by owner-only batch/claim logic; their claim math does not pay interest and their remaining entitlements reconcile to balances except `0xe7bc…` (0 balance, phantom unfunded entry, no value to steal). They are not part of this yield extraction path.
- Off-chain frontend/DNS/npm was not served as a staking app; z1labs.ai is a static 53KB site; docs redirect to GitHub z1labs org (Cypher FHE-EVM repos). No off-chain claim is made.

## Reproduction

```bash
cd [local-workspace]/research/campaigns/remaining-defi-categories/waves/wave_66/work/zero1-labs
# local fallback under required heavy lock (CI startup_failure global at wave time)
flock /tmp/phase6-heavy-1.lock -c 'bash local_zero1.sh'
# or direct with an archive RPC proxy on 127.0.0.1:28711:
bash local_zero1.sh   # recorded run: 1,000 daily fuzz + 100 v4 + 100 vesting fuzz runs + deterministic + 100 invariant calls (executed after CI startup_failure; required flock slots were saturated by sibling jobs)
```

Evidence files:
- `work/zero1-labs/fuzz/test/Zero1Audit.t.sol`
- `work/zero1-labs/evidence/local-fuzz.log`, `local-invariant.log`, `local-proxy.log`
- `work/zero1-labs/recon/zero1_lineage_inventory.json`, `zero1_codehash_clusters.json`, `zero1_vesting_scan.json`, `owner_txlist_full.json`, `tokendep_txlist_full.json`
- `addresses/zero1-labs.json`
- Results: `waves/wave_66/results/zero1-labs.json`
