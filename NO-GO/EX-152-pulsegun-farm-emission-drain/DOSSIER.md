# PulseGun Farm — dust-stake reward hyperinflation drains the Gun/WPLS pair

- **Protocol:** PulseGun Farm (Farm, queue rank 1121; wave 23 agent 11)
- **Chain:** PulseChain (chain id 369)
- **Verdict:** EXTRACTABLE — confidence **MEDIUM**
- **Pinned block:** 28382608 (`0x2dbc6199393584a15ae14fb6a6df6eaa120d5fdc75405baba259169ba4be523c`, 2026-12-23 18:37:45 UTC)
- **Class:** FARM-01 / FARM-10 / INV-FARM-10 (unbounded reward emission / emission over-mint) with U-02/U-03/U-07

## Addresses

| Role | Address | Notes |
|---|---|---|
| MasterChef (target) | `0x1b9DD75c79Ef7308bC9aD449A9171fC5406403D8` | verified source, code 13411, codehash `0x420c5249...`; owner/devaddr/feeAddress = `0x861d683aD80144C8c2353F3A9154f07adD0EbE4b` (EOA, code 0, nonce 354) |
| GunToken (reward) | `0xa39e7837B0c283e7ce07cfA7ca3DeEe58fbcbCd8` | verified source, code 10017, codehash `0x0128dba7...`; owner = MasterChef; tax=5%; `MARKETING_ADDRESS` = owner EOA `0x861d...`; immutable `PAIR_ADDRESS` = `0x9f498D94947ff4cF93F01c7f86C2f35f04683E6F` (actual verified GunToken source `raw/guntoken.sol`; the flattened MasterChef source embeds a stale GunToken copy with a different marketing constant) |
| Official Gun/WPLS pair | `0x9f498D94947ff4cF93F01c7f86C2f35f04683E6F` | reserves at pin: `3,277.419227867111609486` WPLS / `24,605,168,731.320720208072511321` Gun; WPLS side ≈ **$0.01655** |
| PulseX Gun/WPLS pair | `0xcdBC24Ea4bC1fcf04b50510C38d294d1e5cC8424` | external tax-free pair; reserves `37.533989995758974557` WPLS / `1,703,540.329245574291812136` Gun (≈ $0.00019) |
| GunFactory | `0x5c92d17f52987DED8D2c0Fa0d5fbfcD68A09B074` | creates the official pair + 5 other pairs; `feeTo=0`, `feeToSetter=owner` |
| GunRouter02 | `0xa79803f3168d0e34284bC127152F0e28d48270F2` | factory=GunFactory, WETH=WPLS |
| Pool 6 staking token | `0x4d3AeA379b7689E0Cb722826C909Fab39E54123d` | PEPE "Pepe from Ethereum" TokenProxy (impl `0x539A69DE...`); 18d; MC holds 34.5 PEPE |
| PEPE/WPLS PulseX pair | `0x36Aa4EDFde9B604c50dc138657646AEd8e0628Bc` | reserves `17,622,797.932994274624195573` PEPE / `14,051,941.512658932819686589` WPLS at pin |
| Legacy MasterChef v2 | `0xe80799d3c5d4778557f37e66eb3d536296e2baf5` | same runtime cluster as 0x8de2...; GunPerBlock=1e18 (old Test token 0xF072...); residual holdings ≈ $0.7; not the dust-drain target |

## Bug

Pool 6 is the only pool with `allocPoint = 10000` (totalAllocPoint = 10000), yet its configured emission is:

- `GunPerBlock = 1,000,000,000,000,000,000,000,000,000,000,000,000,000,000` = **1e42 wei = 1e24 Gun tokens per block**;
- `GunToken.mint` is `onlyOwner` and the owner is the MasterChef itself; there is **no cap, budget, or rate limit**;
- `updatePool` mints `GunReward` to the MasterChef plus `GunReward/10` to `devaddr`, and credits `accGunPerShare += GunReward*1e12/lpSupply` (`MasterChef.sol` source in `raw/pulse_mc.sol`, verified source).

At the pinned block pool 6 holds only 34.5 PEPE (lpSupply `34.5e18`). One block of emission is therefore ~`1e42/3.45e19 = 2.9e22` wei Gun per wei of stake; a **1.25e6 wei PEPE (1.25e-12 PEPE) dust stake** receives ~`3.624e28` wei Gun on the next block — **1.47× the entire Gun balance of the official Gun/WPLS pair** (`2.46e28` wei) — in a single block. (The 34.5 PEPE existing staker is also sitting on 4,279,945 blocks of un-minted backlog = `4.279945e48` wei Gun, but that backlog accrues to existing `user.amount` and is not attacker-capturable; the attacker only needs the next block's 1e42 wei.)

The attacker route:

1. Acquire dust PEPE by swapping `1,000,000 wei` WPLS (~1e-12 WPLS) on the real PulseX PEPE/WPLS pair `0x36Aa...`; `pepeOut = 1,250,356 wei` PEPE.
2. `PEPE.approve(MasterChef)`; call `deposit(6, pepeOut)` (public; `updatePool` runs before credit; attacker's stake is tiny, not the backlog recipient).
3. Mine one block; call `withdraw(6, pepeOut)` → `updatePool(6)` mints another `1e42` wei Gun and `safeGunTransfer` pays the attacker ~`3.624e28` wei Gun.
4. Sell the Gun into the official Gun/WPLS pair through `GunRouter02.swapExactTokensForTokensSupportingFeeOnTransferTokens(path=[Gun,WPLS])`. The 5% sell tax is collected and auto-swapped to marketing *before* the attacker's 95% is transferred (`GunToken._transfer` / `swapTokensForETH`); with R ≈ 1.47× reserve, marketing receives ~225.99 PLS (as native PLS from unwrapped WPLS) and the attacker still receives ~1,724.74 WPLS.

Because the Gun/WPLS pair price is set by its reserves and GunToken's `PAIR_ADDRESS` tax drain is sequential (marketing 5% sells first, attacker 95% sells second), the attacker's WPLS take is bounded by the pair's 3,277 WPLS; the tested dust stake captures 1,724 WPLS gross. A tax-free PulseX pair holds only 37.5 WPLS (separate test confirms gas exceeds that gain).

## Before / after state (PulseChain fork, block 28382608)

**Pinned pre-state:**
- MasterChef poolLength=7; pool6 `(PEPE, alloc=10000, lastRewardBlock=24102663, accGunPerShare=318840579710175203693669419607307800, depositFeeBP=0, balance=34500000000000000000)`.
- Gun totalSupply `12100000000001148981540586157461734693877265`; MC Gun balance `11000000000001044401451670858694202293457626`; GunToken marketingBalance `13807807154326506660272342`.
- Official pair `3,277.419 WPLS / 24,605,168,731.32 Gun`; PulseX pair at `37.534 WPLS / 1,703,540.33 Gun`; PulseX PEPE/WPLS `17,622,797.93 PEPE / 14,051,941.51 WPLS`.
- Attacker starts with WPLS dust `1,000,000 wei` (model capital; obtainable by wrapping PLS); no PEPE/Gun initially.

**Execution result (measured on fork; see `evidence_farm_test.log`):**
- PEPE bought: `1,250,356 wei`; deposit triggers `updatePool(6)` minting backlog `4,279,945e42 = 4.279945e48` wei Gun (+10% dev) — totalSupply jumps to `~4.70796e48` wei.
- Next block withdraw: `GunReward = 1e42` wei; attacker pending = **`36,242,202,898,549,411,140,410,219,749` wei Gun** (≈ `36,242,202,898.549411140410219749` Gun tokens); attacker receives that Gun.
- Official pair swap: after marketing's 5% auto-sell, attacker WPLS output = **`1,724.738888858654332648` WPLS**; marketing native gain = **`225.989773200278886333` PLS**; `gross WPLS profit ≈ 1,724.738888858654332648 WPLS` (vs 1e6 wei cost).
- Test measured gas for the full buy/deposit/withdraw/swap path: **`986,040` gas**; at pinned base fee `632,300,205,899,952 wei/gas` (`min actual tx gas price at block 28382608 = 632,800,205,899,952 wei/gas`) gas cost ≈ **`623.473295025588670080` PLS**; net ≈ **`1,101.265593833065662568` PLS** (≈ **`0.00556` USD** at WPLS = `5.0498e-6` USD from the PulseX WPLS/DAI pair). Break-even gas price = netWpls wei / 986,040 = `1.749157e15 wei/gas` (0.001749 PLS/gas); at the pinned block base fee (`6.323e14 wei/gas`) the margin is ~2.76×, while the latest observed base fee at block 28382820 (`2.81e15 wei/gas`) is above break-even. The timing gate is therefore gas price: attacker executes when base fee ≤ ~0.00175 PLS/gas (transient network congestion; at pinned state it is positive).

Tax-free alternative `test_emissionDrain_pulseX_route`: `37.532220510565438396` WPLS gain minus 1e6 wei cost vs `517.167190608453340128` PLS gas cost (817,914 gas) → net **-479.63 PLS**; not viable.

## Economics

- Reward math: 1 block * `GunPerBlock=1e42` wei distributed pro-rata to `lpSupply = 34.5e18 + 1.250356e6` wei PEPE; attacker share = `~3.62e-14`; attacker reward = `~3.624e28` wei Gun.
- Official pair post-tax output: `R=3.624e28`, tax `T=floor(5%R)=1.812e27`; marketing swaps `MB0+T ≈ 1.826e27` Gun first (out ≈ 225.8 WPLS to marketing as native PLS), then attacker's `0.95R ≈ 3.443e28` Gun swapped into updated reserves `(G0+MB, W0-out_mkt)` → out ≈ **1,724 WPLS**.
- Cost = `1e6 wei WPLS` (~$5e-12) + gas. At pinned min gas price (0.0006328 PLS/gas) gas cost = `623473295025588670080 / 1e18` PLS; net ≈ `1,101.265593833065662568` PLS ≈ **$0.00556** (micro-scale but net-positive in native units). Attacker can scale the stake to optimize the capture; best ratio from the closed-form pair math is R ≈ 4.49× reserve giving attacker ≈ 2,078 WPLS before gas (vs 1,724 for the tested 1.47×), still capped by the pair's 3,277 WPLS.
- Gate: **requires low gas / one block wait** (two transactions across blocks) and available PulseX PEPE liquidity (14M WPLS reserves at pin). No role, allowlist, signature, or privileged call; another profit source is limited to the two Gun/WPLS pools (~$0.017 combined) plus Gun/DAI (0.0016 DAI). The $37 TVL of the farm itself (pool2 PulseX WPLS/DAI LP 8,077.4 LP ≈ $36.59 and pool5 DAI 0.8336) is staked in allocPoint=0 pools and is **not** directly withdrawable by this path.

## PoC / reproduction

- Harness: `research/campaigns/remaining-defi-categories/waves/wave_23/work/pulsegun-farm/fuzz/`
  - `test/PulseGunFarm.t.sol` — `test_emissionDrain_officialPair_route` (the exploit), `test_emissionDrain_pulseX_route` (tax-free negative control), `test_pool6_sameBlock_depositWithdraw_noProfit`, `testFuzz_pool2_roundtrip` (1000 runs), `test_guntoken_pullTokens_public_dos`, `test_knownPositiveControl_mockVulnDetected`.
  - `test/PulseGunFarm.t.sol` invariant contract `PulseGunInvariantTest` / `FarmHandler` (user.amount == tracked, custody covers tracked) — written but not executed in this run because both shared heavy locks were held by sibling agents (lock1 by a sibling anvil for 7+ minutes, lock2 by a sibling invariant for 25+ minutes; `flock -w 300` timed out). Exact limit recorded: 1,000 fuzz runs + 9/9 deterministic tests completed against the deployed fork; no invariant call count is claimed.
  - `src/PulseGunInterfaces.sol`, `src/MockFarms.sol`.
- Command:
  ```bash
  cd research/campaigns/remaining-defi-categories/waves/wave_23/work/pulsegun-farm/fuzz
  forge test --fork-url https://rpc.pulsechain.com --fork-block-number 28382608 \
    --match-contract PulseGunFarmTest -vv
  ```
- Evidence log: `waves/wave_23/work/pulsegun-farm/fuzz/evidence_farm_test.log`.

## Secondary finding (non-extractable griefing)

`GunToken.pullTokens(uint256 amount)` is **public and unauthenticated**: it calls `_transfer(CONTRACT_ADDRESS, MARKETING_ADDRESS, amount)`, moving Gun held by the token contract to fixed `MARKETING_ADDRESS` (`0x861d683aD80144C8c2353F3A9154f07adD0EbE4b`, owner EOA) without decrementing `marketingBalance`. Calling `pullTokens(marketingBalance)` leaves the contract with 0 Gun while `marketingBalance` stays 1.3808e7 Gun, so the next sell to the official `PAIR_ADDRESS` triggers `swapTokensForETH` with an amount greater than the token contract balance and reverts (`ERC20: insufficient balance`). This permanently bricks sells to the official pair (unless re-funded) but sends the tokens to the fixed marketing address, not the attacker; no attacker value gain (tested in `test_guntoken_pullTokens_public_dos`). Reported as a non-extractable DoS/griefing issue, not the EXTRACTABLE path.

## Risks / limitations

- Economic value is tiny in USD because the attackable official pair holds only 3,277 WPLS (≈ $0.017) and the farm's ~$37 TVL is in unprotected-allocation pools; extraction is micro-scale (native-unit positive at pinned low gas, may flip negative at high base fee — trigger = low gas + available pair liquidity).
- Requires a one-block delay (deposit/withdraw) and PEPE dust purchase; no capital lockup beyond dust.
- Legacy MasterChef v2 (`0xe807...`, GunPerBlock 1e18, old Test token pair 0xc8A8/0x5a91) has the same structure but emission is 1e24× smaller; a dust stake cannot drain its pairs in one block (no immediate extraction); residual held value is ~$0.7 in old Gun/Test pairs.
- Centralization: owner/devaddr/feeAddress is a single EOA `0x861d...` that can change `GunPerBlock`, add/set pools or transfer ownership; no timelock. Not needed for the exploit.

## Fix direction

Cap/bound `GunPerBlock` and `GunToken.mint` to a funded budget (or remove emission / use a sane rate), require `GunPerBlock * time <= budget`, and prevent dust-stake emission from exceeding AMM liquidity; also make `pullTokens` access-controlled (and decrement `marketingBalance`).
