# EX-282 calculations (Sonic block 84793680, ts 1798594525 = 2026-12-30T01:35:25Z)

All values re-derived from live calls in `raw_live_state_ex282.json`; machine-readable arithmetic in `calculations.json`.

## Live state
- HogVault `0x95857D...651D`: totalSupply 3,339.375921397854251833 HOGLP-shares; `balance()` = 7,311.564497691976380982 HOGLP; PPS 2.189500274839190345; vault HOGLP balance 0 (all in strategy).
- Strategy `0xA5dF...7e52`: `balanceOf()` 7,311.564497691976380982; holds 29.957095246151913708 GHOG + 4.799564493232755029 OS; `pendingShare(0,strategy)` = 6.915244184424522670 GHOG; total claimable GHOG 36.872339430576436378.
- HOGLP pair `0x784D...9a60` (OS/HOG stable): reserves 1,546.807637991129413538 OS / 424,576.944856675227265791 HOG; totalSupply 87,385.839825733391772970. LP price = 2*1546.807638/87385.839826 = 0.035399... OS = **$0.000898** (OS $0.02536784475).
- Fresh fork (block 84793680): harvest LP gain = **127.839494885348927424 HOGLP**; attacker with 3,097.773990254628021883 HOGLP deposit got **19.245247532215445550 HOGLP** net profit + **0.064074290613178765 OS** callFee.

## One-time stock economics (optimized)
- Deposit fee on withdrawal: MasterChef withFee 50 bps + strategy securityFee 10 bps = f=0.006.
- S = 7,311.564497691976380982 HOGLP; G = 127.839494885348927424 HOGLP.
- Optimal deposit D* = sqrt(G*S/f) - S = **5,169.799691948194 HOGLP** (value 5,169.8 × $0.000898 = **$4.64**).
- Max LP profit = (sqrt(G)-sqrt(f*S))^2 = **21.939 HOGLP** = $0.01970; plus callFee $0.001625 = **$0.02132 gross max**.
- Gas: 3.2M gas × 55 gwei = 0.176 S = $0.00437; stable-pair fees (~1 bp each leg) ~$0.001; **all-in net max ≈ $0.0159**.
- Fork at holder's 3,097.77 HOGLP: gross $0.01891, net ≈ $0.0135; net max at D* ≈ $0.0159. Both are **< $5 by >$4.98**.
- 100% of the ceiling can be proven without acquisition cost: even free HOGLP gives only $0.0213 gross. Capital all-in ~$4.81 (<< $500).
- Without deposit: caller only receives callFee 0.064074 OS = $0.001625, below harvest gas (~1.0M × 55 gwei = $0.0014 + deposit/approve); no profit path.

## Future stream (time-accruing check)
- GHogRewardPool `0xa714...f5ec`: sharePerSecond = 2.36e14 wei GHOG/s; totalAllocPoint 10,000; pool0 allocPoint 1,100 (11%); strategy staked 7,311.0985 of 45,068.9069 HOGLP (16.222%).
- Strategy emission = 2.36e14 × 0.11 × 0.162220 = 4.21124e12 wei/s = **0.000004211 GHOG/s = 0.36385 GHOG/day**; pendingShare confirms 6.915 GHOG accrued over 1,642,091 s = 4.211e12 wei/s.
- Observed conversion 127.8395 HOGLP / 36.8723 GHOG = **3.4671 HOGLP per GHOG** → daily LP gain 1.2615 HOGLP = **$0.001133/day**.
- Reward pool GHOG balance 33,858.3377 GHOG. Under current on-chain alloc, maximum future GHOG to this strategy = 33,858.3377 × 0.11 × 0.162220 = **604.18 GHOG** (1,660.5 days to exhaust at current rate) → 2,094.73 HOGLP → max JIT profit after 0.6% fee = (sqrt(2094.73)-sqrt(43.87))^2 = **1,532.3 HOGLP = $1.376 < $5**.
- Even if 100% of stream conversion were captured with zero deposit fee, $5 / $0.001133 per day = **4,413 days (~12.1 years)** — far beyond reward pool exhaustion and protocol lifetime. No live repeatable stream can reach $5.
- Hypothetical owner reallocation of all 33,858 GHOG to this strategy would be a privileged `set`/`operator` action (not permissionless) and is not a path.

## Sibling GHogVault (`0xbb501d...`, strategy `0x05974c...`)
- Fresh state: vault supply 41.255276585398807863 shares; `balance()` = 582.929035760134018233 HOGLP; strategy holds **1,295.386638402252091572 GHOG** + 0.269386 OS; pendingShare(1,strategy) = **37.173716995054405925 GHOG**; total windfall 1,332.560355 GHOG (~$8.77).
- `harvest()` **reverts at fresh block 84793680** with `BaseV1Router: INSUFFICIENT_A_AMOUNT` (verified eth_call + fork `test_ghogvault_harvest_reverts`).
- `addLiquidity()` requires both min amounts ≥98% of desired; current post-swap desired ratio is +3.81% above pool reserve ratio. Simulation shows GHOG reserve must increase to ≥1.5963× current (20,493 GHOG vs 12,840) for the check to pass.
- That requires selling ≥7,653 GHOG into the pool (~$50.3 at spot); there is no external GHOG market (GHOG-OS pair is the only pool), and even if 7,653 GHOG were free, the harvest mints only ~195.4 LP; comparing with S=582.93 vault LP and f=0.006, max JIT profit = 146.63 LP × $0.01567 = **$2.30 < $5**, before any manipulation loss. Not viable.
