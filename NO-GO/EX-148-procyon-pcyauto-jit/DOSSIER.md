# Procyon — PCYAutoCompound pending-reward JIT share inflation (EXTRACTABLE)

- **Campaign/target:** remaining-defi-categories, wave 22, agent 25, target A `procyon` (queue/audit rank 1099; Farm / `farm-leverage`; Cronos).
- **Primary contract (bug):** `PCYAutoCompound` `0x63A3F0a1DC1944FfA8C8fA7cc1F9fb212ce69E9D` (Cronos, created by the current Procyon deployer `0xc89c6cfd9d72cee7d1804b9d54b36b02d30e5038`, block 4280438; verified source `PCYAutoCompound` = CakeVault-style auto-compounder for PCY staking in Procyon MasterChef pid 0).
- **Coupled protocol state:** `PCYAutoCompound.balanceOf()` excludes pending MasterChef rewards (`pendingPCY(0, vault) = 221,772.593149285887739476 PCY` at pin 113650000), while `deposit()` calls `_earn()` -> `MasterChef.deposit(0, bal, treasury)`, which calls `updatePool(0)` and realizes those pending rewards **after** the depositor's shares were minted at the pre-reward share price. Classic state-desync JIT / reward sandwich.
- **Verdict:** `EXTRACTABLE`, confidence `HIGH`. (No EX number assigned; parent assigns EX IDs from EX-01.)

## Chain and addresses

- Chain: Cronos EVM (chain id 25). Pinned block: **113650000** (2026-12-23). State values read via `cronos.drpc.org` and `evm.cronos.org` (identical code hashes for MasterChef/PCY/vault/pair at pin on both RPCs).
- `ProcyonFarming` (MasterChef, new) `0x27e85F98B48D447D0148AFeCa7b149b0E69c2c2e`; owner `ProcyonTimelock 0x06d8Dfb08f3d87CF2d0bDe11BC4063683404022B`; `pcyPerBlock=1e17`, `totalAllocPoint=21410`, 20 pools, `pcy.balanceOf(MC)=42,845.907808723395990936 PCY`.
- `PCYToken` (new) `0xAd421C4F5F091f597361080d47B6F44ED44F155a`; owner = MasterChef; total supply `1,255,736,322,940,951,240,723,177` base units (18d).
- `PCYAutoCompound` `0x63A3F0a1DC1944FfA8C8fA7cc1F9fb212ce69E9D`; `token=PCY`, `masterchef=MasterChef`, `PCYPID=0`, `admin=0xC89C6cfd...`, `treasury=0x782eC06a743c8e35283945d6c4D19e03af25E681`; `withdrawFee=500` (5%), `withdrawFeePeriod=604800 s`, `paused=false`.
- Related AMMs (sinks for extracted PCY): `ProcyonPair` WCRO/PCY `0xFa7Eb59bf6c92796d897e6C252BD6a2a862A408b` (reserves 6.09248253978568 WCRO / 23,654.677405 PCY), PCY/USDC `0xf0AE7f424d0ef955C38B613df5cadB2A64288E6A` (reserves 79,188.572089 PCY / 0.725615 USDC).
- Related contracts discovered via lineage (all verified/vetted; no larger unprivileged path found): `ProcyonTimelock 0x06d8...`, `ProcyonFarmingReferral 0x464071...`, `PCYPresale 0x7FCB...` (holds 39.40171 unclaimed PCY), `ProcyonLock` x3 (`0x58B2`, `0xEc61`, `0x20eb`; empty), `ProcyonFund 0xa37c...` (owner-only withdrawal, 150,000 PCY), old deployment family (`0x54132d...` old MasterChef, old PCY `0xABf88...`, old vault `0x762051...`, factory `0x280b...` with 22 pairs, router `0x2117...`), all pairs standard UniswapV2 fork, unknown clusters zero value. Full list in `addresses/procyon.json` and result JSON `address_discovery.lineage`.

## Bug

`PCYAutoCompound` (verified source `waves/wave_22/work/procyon/evidence/autocompound_new.sol`, explorer source `https://explorer.cronos.com/contract/cronos-mainnet/0x63A3F0a1DC1944FfA8C8fA7cc1F9fb212ce69E9D/Contract.sol`) has these coupled functions:

- `deposit(uint256 _amount)` lines ~1657-1680:
  1. `uint256 pool = balanceOf();` — `balanceOf()` returns `token.balanceOf(address(this)) + masterchef.userInfo(PCYPID, this).amount`. It **does not include pending PCY rewards**.
  2. `token.safeTransferFrom(msg.sender, address(this), _amount)`; `currentShares = _amount * totalShares / pool;`
  3. Updates `user.shares`, `totalShares`.
  4. `_earn()` deposits all available PCY by calling `masterchef.deposit(PCYPID, bal, treasury)`.
  5. Inside `MasterChef.deposit`, `updatePool(0)` runs **after** the vault shares were minted. `updatePool` mints ~1.995M PCY (106M stale blocks) and computes the vault's pending reward; because the vault's `user.amount > 0`, MasterChef immediately transfers the vault's accumulated `221,772.59 PCY` pending reward to the vault (and mints a 4% referral commission to treasury).
  6. The newly arrived pending reward now sits inside the vault, owned pro-rata by the new shareholder mix, although the depositor paid the pre-reward price per share (`4.848269... PCY/share`).
- `withdraw(uint256 _shares)` lines ~1693-1730: computes `currentAmount = balanceOf() * _shares / totalShares` using the post-realization `balanceOf()` (which now includes the 221,772 PCY pending reward), burns shares and transfers PCY, charging 5% early-withdraw fee (within 7 days).

**Root cause:** share price denominator `balanceOf()` omits pending rewards, and `deposit()` triggers reward realization (`_earn` -> MasterChef `updatePool`/claim) after minting shares; coupled state `(totalShares, vested assets, pending rewards)` is inconsistent between share mint and reward credit. This is exactly the state-inconsistency pair `shares` ↔ `unclaimed rewards` not updated at the right ordering point. (`deposit()` calls `_earn()` only after share accounting; reward realization creates instant asset inflow not priced into the mint.)

## Attack path / PoC

Foundry fork test at pinned block 113650000: `research/campaigns/remaining-defi-categories/waves/wave_22/work/procyon/fuzz/test/ProcyonExploit.t.sol` (`testJITVaultExploit`) with 1000-run randomized-capital fuzz `test/ProcyonFuzz.t.sol` (`testFuzz_exploitProfitable`, 1000 runs PASS, random capital 1–20 WCRO after gas).

Attacker (unprivileged EOA `0xBEEF`, no roles):
1. Start with 8 WCRO (acquired with CRO; 8 WCRO ≈ $0.258 at `$0.032205/WCRO`).
2. Swap 8 WCRO -> `13,410.807203448129323801 PCY` via `ProcyonPair` WCRO/PCY (`0xFa7E...`).
3. `PCY.approve(vault)` and `vault.deposit(13,410.807... PCY)`; vault mints `2,766.101905991781569030` shares. During `_earn()` MasterChef pid0 is updated and transfers `221,772.593... PCY` pending rewards to the vault; vault `balanceOf()` jumps from `5,126.212783276185824951 PCY` to `240,309.613136010202888228 PCY` (price per share 4.848 -> 62.851 PCY/share).
4. `vault.withdraw(2,766.101905... shares)` immediately: currentAmount = 165,161.854... PCY; 5% early-withdraw fee is sent to treasury; attacker receives **165,161.854416177121192541 PCY**.
5. Sell 27.5% PCY to WCRO pair and 72.5% to PCY/USDC pair: attacker ends with **11.492643799596194258 WCRO** + **0.436246 USDC** (vs 8 WCRO initial).

**PoC log summary at block 113650000 (`poc_output.txt`):**
- `pendingPCY_before = 221772593149285887739476`
- `vault_shares_before = 1057328372202225690325`, `vault_balanceOf_before = 5126212783276185824951`, `pps_before = 4848269391087276338`
- `pcy_bought = 13410807203448129323801`, `attacker_shares = 2766101905991781569030`
- `vault_balanceOf_after_deposit = 240309613136010202888228`, `pps_after_deposit = 62851836087232160173`
- `pcy_received_from_vault = 165161854416177121192541`
- `final_wcro = 11492643799596194258` (initial 8e18 -> net +3.492643799596194258 WCRO)
- `final_usdc = 436246` (6d)
- `gas_used = 934111`; gas price 378.75 gwei => gas cost `0.353772... CRO` ≈ `$0.011393`
- `gross_usd_e6 = 548726` ($0.548726); **net USD ≈ $0.537333** after gas at CRO $0.032205 / WCRO $0.032205 / USDC $1.

## Economics

- Attacker capital: 8 WCRO = $0.25764 (returned/profited); no flash loan/privileged role; EOA only; two+ transactions (swap, approve, deposit, withdraw, sell) within the 7-day early-withdraw window (5% fee already included).
- Gross extraction: 3.492643799596194258 WCRO + 0.436246 USDC = `$0.548726`.
- Gas (934k gas @ 378.75 gwei = 0.3538 CRO) = `$0.011393`.
- **Net profit ≈ $0.537333** (about 4.5 WCRO-equivalent) per attack. Profit comes from the 5% withdrawal fee/trading slippage being far smaller than the captured share of 221,772 PCY pending rewards; PCY sale drains WCRO/PCY and PCY/USDC AMM liquidity (LP depositors bear the sale slippage; existing vault shareholders lose ~72% of their pending reward claim).
- Fuzz bound: any capital 1–20 WCRO tested positive after gas (1000 runs).
- Related old deployment `PCYAutoCompound (old) 0x762051d44D68199774a651b5958e385639B76719` has the same flaw with `pendingPCY(0,vault_old)=16,225,023,132,182,961,069,250,455` old PCY (old MC `0x54132d...`), but old PCY liquidity is only `0.7006 WCRO / 0.2 PCY` in pair `0x4E87b2...`; expected extra net is ~$0.01–0.02, not included in the headline number. Primary PoC is the new vault.

## Risks and notes

- **Risks:** capture is bounded by on-chain PCY liquidity (~6.09 WCRO + 0.7256 USDC + dust ≈ $0.92 maximum sellable into current AMMs), so headline USD is small but strictly positive net after gas; it is a genuine state-accounting exploit that steals rewards from existing vault depositors and can be repeated after each stale emission accrual (the same `pendingPCY` accrues again after ~106M blocks? Actually after `updatePool` lastRewardBlock resets; future accrual is normal ~0.01868 PCY/block, so the large one-time pending is the main window; the exploit condition also recurs whenever rewards accrue between vault actions, because `balanceOf()` always omits pending).
- **Risks / secondary observations:** old vault same issue; MasterChef’s public `updatePool`/`massUpdatePools` can mint 106M blocks of stale PCY to `devAddress` (0xc89c EOA) and pool stakers (inflation DoS/dilution, no direct theft); MasterChef deposit/withdraw accounting standard and no LP-drain path found; pair/AMM/router/factory are standard UniswapV2 forks; timelock is standard Compound timelock admin=deployer; presale/fund/lock have only owner withdrawals or buyer-only claims; referral onlyOperator gated; all non-vault value-holding contracts checked.
- **Permissions/role boundaries:** attacker needs only PCY (buyable) and gas; no admin/keeper role, no owner path, no flash loan. `notContract` restrict means EOA transactions only, which our PoC emulates (`vm.startPrank(attacker, attacker)` with code-free `0xBEEF`).

## Reproduction

```
cd research/campaigns/remaining-defi-categories/waves/wave_22/work/procyon/fuzz
forge test --match-contract ProcyonExploitTest --fork-url https://cronos.drpc.org --fork-block-number 113650000 -vv
forge test --match-contract ProcyonFuzzTest --fuzz-runs 1000 --fork-url https://cronos.drpc.org --fork-block-number 113650000 -vv
```

State evidence: `waves/wave_22/work/procyon/evidence/state_pin.json`; PoC output: `waves/wave_22/work/procyon/fuzz/poc_output.txt`; verified sources: `waves/wave_22/work/procyon/evidence/`.
