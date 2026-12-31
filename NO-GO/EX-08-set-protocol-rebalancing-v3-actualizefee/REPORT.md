# EX-08 — Set Protocol V1 `RebalancingSetTokenV3.actualizeFee()` — Ethereum INTBTC

**Verdict:** NO-GO · **Category:** `no_go`
**Confidence:** HIGH · **State checked at:** 2026-12-22T00:50:00Z / Ethereum block **26682328** (ts 2026-12-22T00:22:23Z)
**Dossier:** `extractables/executable_now/EX-08-set-protocol-rebalancing-v3-actualizefee.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

- **Bug is real, atomic, and still live.** INTBTC `0xb32c…0aA0` is still in `Default` state with
  `entryFee=0`, `unitShares=193658`, `totalSupply=121,039,980,428,806,178,590`, and Vault baseSet backing
  `B=234,402,735,008,971,360` wei ($13,152.19 at live cUSDC exchange rate). At block 26682328 the first
  permissionless `actualizeFee()` mints 7.9207 fee rSet, sets `u1=181,763`, residual
  `r=14,080,644,864,207,637,667`, donation `D=140,806,448,643` wei; the second same-block call has zero fee
  and can bump `unitShares` to `181,764`; the attack is fork-proven at block 26682328 (PASS) with a
  same-contract no-donation control (zero profit).
- **But the dossier's `executable_now` framing is wrong for the campaign wallet.** The PoC's 12.4M cUSDC
  capital is sourced via Foundry `vm.prank` from unprivileged EOA `0xAa2c…bd10`; that holder's private key
  is not ours. The live pop-ups are: cUSDC **mint guardian-paused**; cDAI **also paused**; DEX inventory is
  only **22,987.80 cUSDC ≈ $582**; zero-fee Balancer flashloan is only **39,358.75 cUSDC ≈ $996.69** — all
  below the **$1,436.04 break-even capital**. A $500 attempt **loses** 2.21572072 cUSDC ($0.0561) + gas
  $0.2767 = **-$0.3328**.
- **Minimum capital layers at live state:** break-even **$1,436.04**; net positive after gas
  **$62,627.70** (profit $0.3367, gas $0.3158, net +$0.0209); net >$5 **$970,304.08** (gross $5.3304,
  net $5.0146); protocol B cap $13,152.19 needs 94.4 billion cUSDC tokens, but **total cUSDC supply is
  only 290,086,685.75 tokens ($7.35M)** — the dossier's max bound is impossible. Even using every cUSDC
  token in existence caps gross profit at ~**$40.40**; the largest observable single holder (30.4M
  cUSDC contract) could extract only **$4.21 gross / $3.89 net**, and the 12.4M EOA holder **$1.683 gross
  / $1.367 net**. No existing holder reaches $5 except the theoretical all-supply case.
- **NO-GO:** capital-gated >100× the $500 budget; cUSDC cannot be acquired at a sane price (mint paused,
  DEX has ~$582, flashloan max ~$997 below break-even); minimum net-positive capital $62.6k earns $0.02
  per one-shot tx; $5 net needs ~$970k; not loopable; profit and live acquisition paths fail the brief's
  $5 / token-acquirability / economic-viability NO-GO rules.

## 1. Dossier re-derivation against live state

### 1.1 Contracts, chain, pinned block

| Item | Value |
|---|---|
| Chain | Ethereum mainnet, chain id **1** (DefiLlama / dossier lineage: Set Protocol V1 on Ethereum only) |
| Pinned block | **26682328** (`0x76008be390a2e1b45fcc85840d00b06d878fc392fbff843170e33b649784f860`), ts `1797898943` = `2026-12-22T00:22:23Z`, baseFee 64,692,988 wei, eth_gasPrice 89,289,809 wei (0.089289809 gwei) |
| Latest block seen | 26682407 (chain live) |
| Dossier pin | 26675900, ts `1797821675` (~21.4 h / 6,428 blocks earlier) |
| INTBTC rSet | `0xb32c960c46f28059C2B5F1C3eCC2b9DD77aB0aA0`, 18,224 bytes, hash `0xd18acd8832e87c8db17449e7e8da7d0c3687826b9141f1b43f92ba8de31c2699` (identical at old pin and live) |
| baseSet (currentSet) | `0x8eC8CC152af1E680D5ee6D475AA6fcC866191984`, naturalUnit `1e12`, components `[cUSDC]`, units `[221,572,072]`, totalSupply `234,417,000,000,000,000` |
| V1 Core / Vault / TransferProxy | `0xf55186CC537E7067EA616F2aaE007b4427a120C8` / `0x5B67871C3a857dE81A1ca0f9F7945e5670D986Dc` / `0x882d80D3a191859d64477eb78Cca46599307ec1C` |
| cUSDC | `0x39AA39c021dfbaE8faC545936693aC917d5E7563`, 8 decimals, underlying USDC; `exchangeRateStored=253,233,129,766,811` = **$0.0253233129766811/cUSDC**; `getCash=3,925,338,122,217` (~39,253.38 USDC); `totalSupply=29,008,668,575,270,919` raw = 290,086,685.75 tokens |
| Fee calculator / recipient | `0x5b9E7b611272E75220DE588c097A9C1BF4c4af82` (6,384 bytes, hash `0xff3509b6…dca5`) / `0xF532A30A48bC18b4074C6930F335e5dB107CE555` |
| cUSDC pause state | `mintGuardianPaused(cUSDC)=true`, `borrowGuardianPaused(cUSDC)=true`, `transferGuardianPaused()=false`; redeem exit works (fork test 1 cUSDC → 25,323 raw USDC) |

All five key deployed code hashes (INTBTC, baseSet, Vault, Core, fee calculator) are byte-for-byte identical
at old pin 26675900 and live pin 26682328 (`evidence/code_hashes.json`). Source excerpt in
`evidence/source_excerpts.sol` confirms `actualizeFee()` is public/permissionless and
`calculateNewUnitShares()` uses `divCeil`.

### 1.2 Bug path in deployed code

`RebalancingSetTokenV3.actualizeFee()` (`actualizeFee ~4332-4357`):

```solidity
function actualizeFee() public {
    IncentiveFee.validateFeeActualization();                        // only State.Default
    (uint256 feePercent, uint256 feeQuantity) = IncentiveFee.handleFees();
    uint256 newUnitShares = IncentiveFee.calculateNewUnitShares();  // divCeil(B*N/S)
    validateUnitShares(newUnitShares);                              // only > 0
    unitShares = newUnitShares;
    emit IncentiveFeePaid(feeRecipient, feeQuantity, feePercent, newUnitShares);
}
```

1. First call resets streaming fee timestamp; mints fee rSet to feeRecipient (attacker holds none),
   increasing supply `S0=121.039980…e18 → S1=128.960721…e18` and lowering `unitShares` to
   `u1 = ceil(B*N/S1) = 181,763`. Residual `r = S1*u1 - B*N = 14,080,644,864,207,637,667`;
   donation threshold `D = floor(r/N)+1 = 140,806,448,643` wei baseSet ($0.00790).
2. Attacker issues baseSet with cUSDC, issues `Q=k*N` rSet at `u1` (paying `k*u1` baseSet), transfers
   `D` baseSet to Vault backing.
3. Second same-block `actualizeFee()` returns `feePercent=0` but recomputes
   `u2 = ceil((B+k*u1+D)*N/(S1+k*N)) = u1+1` (since `0 < D*N-r ≤ N < S1+k*N`).
4. Redeem `Q` rSet at `u2` returns `k*u1+k` baseSet; profit = `k - D` baseSet wei; redeem baseSet in
   naturalUnit multiples to cUSDC, withdraw cUSDC. The vault must remain solvent: `k ≤ B+D`.
   At $500 capital `k=49,024,604,532 < D=140,806,448,643`, so `k-D < 0` and the trade loses.

### 1.3 Live state reads (raw, at pinned block 26682328)

| Call | Result |
|---|---|
| `rSet.totalSupply()` | `121039980428806178590` |
| `rSet.unitShares()` | `193658` |
| `rSet.naturalUnit()` | `100000000` |
| `rSet.currentSet()` | `0x8eC8CC152af1E680D5ee6D475AA6fcC866191984` |
| `rSet.rebalanceState()` | `0` (Default) |
| `rSet.entryFee()` | `0` |
| `rSet.rebalanceFee()` | `61419793330291276` (dossier pin `61395278158034831`) |
| `Vault.getOwnerBalance(baseSet, rSet)` | `234402735008971360` |
| `Vault.getOwnerBalance(cUSDC, baseSet)` | `51940260402024` raw = 519,402.604 cUSDC |
| `Vault.getOwnerBalance(cUSDC, rSet)` | `221504360` raw |
| `Vault cUSDC balance` | `78920675194272` raw (~789,206.75 cUSDC) |
| `cUSDC.exchangeRateStored()` | `253233129766811` |
| `Comptroller.mintGuardianPaused(cUSDC)` | `true` |
| `Comptroller.borrowGuardianPaused(cUSDC)` | `true` |
| `EOA 0xAa2c…bd10` code/balance | 0 code bytes; `1240066945219794` raw = 12,400,669.452 cUSDC ($314,026) |
| `contract 0xcd915…33d0` code/balance | 1,409 code bytes (ArcProxy); `3040318535299967` raw = 30,403,185.353 cUSDC ($769,909) |
| `ETH/USD Chainlink` | `148,682,440,000` = $1,486.8244 |

Live fork at block 26682328 (`evidence/fork_exploit_control.log`): first `actualizeFee` gives
`u1=181,763`, `S1=128,960,721,277,388,688,609`, `D=140,806,448,643`; with 12.4M cUSDC (test-only holder
sourcing) attack succeeds: `uAfterSecond=181,764`, `profitBaseWei=30,648,588,858,396`,
`profitCusdcRaw=6,647,162,160` (66.4716216 cUSDC); no-donation negative control start=end=`1,240,000,000,000,000`
raw cUSDC (zero profit). At $500 the attack **reverts** as a loss (control `test_500USD_attempt_loses`:
start `1,974,465,191,266` → end `1,974,243,619,194`, loss exactly 1 baseSet unit = 221,572,072 raw cUSDC,
plus 0.908218 baseSet units stranded dust).

### 1.4 Difference table: dossier vs live

| Claim | Dossier (block 26675900) | Live (block 26682328) | Difference / explanation |
|---|---:|---:|---|
| INTBTC supply / unitShares / B | 121039980428806178590 / 193658 / 234402735008971360 | same / same / same | **unchanged**; no actualizeFee/issuance/redeem since dossier pin |
| entryFee / state | 0 / Default | 0 / Default | unchanged |
| rebalanceFee | 61395278158034831 | 61419793330291276 | streaming fee accrual (+0.04%) |
| cUSDC price | $0.025316461 (DeFiLlama) | $0.025323313 (Compound exchangeRateStored) | +0.027% |
| ETH price | $1,504.379 | $1,486.8244 | -1.17% |
| ETH gasPrice | 56,739,919 wei (0.05674 gwei) | 89,289,809 wei (0.08929 gwei) | +57% |
| After-first-actualize `u1` / D | 181768 / 466,366,438,176 | **181763** / **140,806,448,643** | residual/D changed with fee accrual; attack works dynamically |
| 12.4M cUSDC demo profit | 66.4716216 cUSDC / $1.6828 | 66.4716216 cUSDC / **$1.6833** | same floor redemption (30 baseSet units); profitBaseWei 30.322e12 → 30.649e12 |
| 12.4M demo gas / net | $0.2076 / +$1.4752 | **$0.3158 / +$1.3675** | live gas higher |
| Capital gate | "capital-only; existing cUSDC holders can execute" | **min break-even $1,436; net>0 after gas $62,628; net>$5 $970,304; cUSDC mint paused; DEX $582; flashloan $997** | dossier understated acquisition/economic gates |
| Max bound | ≤ B ~$13,150, requiring ~94.4B cUSDC | B=$13,152.19 but **requires 94.4B cUSDC > total cUSDC supply 290.09M ($7.35M)** | dossier max bound is **infeasible**; true supply-capped max ~$40.40 gross |
| "executable_now" | capital-only gate | **NO-GO for $500 wallet; $500 attempt loses $0.3328** | dossier relied on `vm.prank` from EOA holder 0xAa2c… not controlled by attacker |

Dossier errors: (a) it treated `vm.prank` from an external EOA holder as an attacker capital source; an
arbitrary wallet does not control that EOA; (b) it did not flag that `VM` max profit requires more cUSDC
than exists in total supply; (c) it did not quantify minimum break-even/$5 capital or DEX/mint/paused
liquidity caps. The bug mechanism and PoC execution are nonetheless correct and reproduced live.

## 2. Cross-chain funding and repatriation (ETH treasury)

- **Target chain = treasury chain.** Ethereum mainnet is the treasury; **no bridge is needed in either
  direction**: `ETH → Ethereum` and `Ethereum → ETH` are the same chain. Gas token ETH is already on the
  treasury chain; if starting from USDC, swap USDC→ETH via Uniswap V3 USDC/WETH fee=500 pool
  `0x88e6A0c2dDD26FEEb64F039a2c41296FcB3f5640` (deep, 0.05% fee) or CEX.
- **Capital acquisition route (the blocker):** to run the attack you must control cUSDC before the tx.
  - Compound **mint is guardian-paused** (`mintGuardianPaused(cUSDC)=true`); cannot mint cUSDC from USDC.
  - DEX inventory: Uniswap V2 cUSDC/WETH pair `0x477fA5406598f8eb1945291867E1654C4d931659` holds
    21,445.84 cUSDC; Uniswap V3 cUSDC/USDC fee=500 `0x3D61c8C42d6cdA9CeFBEbe6e322597DDC37692Ff` holds
    1,539.73 cUSDC; Uniswap V2 cUSDC/USDC pair `0xa2a118303AD63B255E72130bc7242093856176eD` holds
    2.225 cUSDC. Total **22,987.80 cUSDC ≈ $582**. Buying $62.6k–$970k of cUSDC is impossible from these
    pools at any sane price; even $582 of acquisition moves price and costs fees vs 5.36 ppm profit.
  - Flashloan of cUSDC: Balancer V2 `0xBA12222222228d8Ba445958a75a0704d566BF2C8` holds 39,358.75 cUSDC
    ($996.69, fee 0) — below $1,436.04 break-even; Uniswap V4 PoolManager `0x000000000004444c5dc75cB358380D2e3dE08A90`
    holds 218.02 cUSDC; Aave V3/V2, Morpho, Maker DssFlash, dYdX hold 0 cUSDC. Borrowing USDC/DAI and
    minting cUSDC/cDAI is blocked (both cUSDC and cDAI mints are guardian-paused).
- **Repatriation/exit of profit:** profit is cUSDC on Ethereum. Compound `cUSDC.redeem` works (fork test:
  1 cUSDC → 25,323 raw USDC = $0.025323; cash 39,253 USDC covers the $40 max supply-capped profit or
  $13k B cap). Then USDC→ETH via Uniswap V3 `0x88e6…5640` (fee 0.05%, deep) or keep USDC/CEX. No bridge
  risk or fee, but acquisition is the blocker. Net repatriated value for the $500 route is **-$0.333**
  (loss); for a holder with 12.4M cUSDC net after gas is **+$1.367**; for largest observable holder
  30.4M cUSDC **+$3.892**; all < $5.

## 3. Private mempool / front-running

- **Ethereum mainnet private submission is mandatory.** Public mempool exposure lets a searcher/copycat
  see the pending `actualizeFee`/donation/attack sequence; they could front-run `actualizeFee()` (changing
  `u1`/residual) or copy the atomic attack with their own capital and take the ceil-bump residual, causing
  our tx to revert or earn 0. Use:
  - **Flashbots Protect** — `PRIVATE_RPC_URL=REDACTED` (default in `run.sh`/`submit.sh`),
    `forge script ... --rpc-url "$PRIVATE_RPC_URL" --broadcast` or `cast send --rpc-url REDACTED ...`.
  - **MEV Blocker** — `PRIVATE_RPC_URL=https://rpc.mevblocker.io`.
  - **bloXroute / Merkle / Titan** private RPC/bundle endpoints (user-supplied env `PRIVATE_RPC_URL`).
- **Copycat analysis:** `Attack.attack` is one atomic tx (internal sequence cannot be partially
  sandwiched once included), but the first `actualizeFee()` and state are public before inclusion if sent
  publicly. A searcher with ≥$62.6k cUSDC could replicate the same calculation from the pending tx and
  capture the profit; with $500 budget, copying still loses, but any large holder front-running us would
  revert our `sharesAfterSecond == sharesAfterFirst+1` guard (we lose gas only). Private RPC + atomic
  single tx + preflight simulation is the mitigation; no public mempool broadcast.

## 4. Flashloan feasibility

| Hypothesis | Provider / asset / amount / fee | Proof / math | Verdict |
|---|---|---|---|
| Atomic flashloan of required asset (cUSDC) | Balancer V2 Vault `0xBA12…F2C8`: **39,358.75 cUSDC** ($996.69), fee **0** (ProtocolFeesCollector `getFlashLoanFeePercentage()=0`); Uni V4 PoolManager 218.02 cUSDC; Aave/V2/Morpho/Maker/dYdX 0 | Break-even capital = $1,436.04 > Balancer max $996.69; profit at 39,358.75 cUSDC = 0 baseSet units (net −gas). Combined with $500 own = 59,103 cUSDC ($1,496.69) → profit wei 5.94e9 (<1e12) = **0 redeemable units**, net −$0.3158; combined with all DEX cUSDC too = 82,088.98 cUSDC ($2,078.76) → profit wei 6.30e10 **0 units**, net negative | **Impossible to profit** (max provider below break-even) |
| Acquisition-only flashloan (flash USDC/DAI, mint cUSDC) | Aave/Balancer USDC/DAI + Compound mint | **cUSDC mint guardian-paused = true; cDAI mint guardian-paused = true**; cannot mint receipt token | **Impossible** |
| LP/receipt/PT token flashloan | cUSDC is itself the Compound receipt; no separate PT/NAV receipt; Uni V4 218 cUSDC; Balancer 39,358 cUSDC | Same as above; max 39,358 < break-even; cUSDC is not an LP token | **Insufficient** |
| Flashloan + collateralized loop | Borrow USDC/DAI, mint cUSDC, issue baseSet, attack, redeem cUSDC, repay | Mint paused blocks receipt creation; even if unpaused, profit 5.36 ppm << Aave 0.05% (50 ppm) / DEX 0.05–0.3% fee; Balancer 0 fee would need ≥$62.6k DAI flash liquidity (Balancer DAI 69,742 DAI available, actually >$62.6k) — **if cUSDC mint unpaused**, Balancer DAI could fund $62.6k→profit $0.02 gross, still < gas? Wait profit $0.3367 gross, gas $0.3158 → net $0.0209; at $500k DAI profit ~$2.69 gross vs gas $0.32 → net ~$2.37; still <$5; at $1M DAI net ~$5.0. But **mint is paused**, so blocked now | **Blocked by mint pause; even unpaused, ROI ≤5.36 ppm and <$5 at realistic sizes** |
| Cross-chain / non-atomic substitute | Set Protocol V1 is Ethereum-only; no cross-chain cUSDC; non-atomic holder/OTC acquisition | No other chain sibling; holding 12.4M cUSDC is holder-only; borrowing/OTC untested/not available to $500 wallet | **No viable substitute** |

**Verdict:** `flashloan_feasible = false`; no tested provider can supply enough cUSDC; acquisition-only
mint paths are paused; non-atomic substitutes require existing cUSDC holder capital.

## 5. Minimum capital and loopability

### 5.1 All-in minimum capital (live state)

| Level | Capital USD | Gross profit USD | Gas USD | Net USD | Notes |
|---|---:|---:|---:|---:|---|
| $500 wallet attempt | 500.00 | 0 (loses $0.0561 principal equivalent) | 0.2767 | **-0.3328** | reverts in guarded Attack; unguarded loses 1 baseSet unit |
| Break-even (k=D) | 1,436.04 | 0.00 | 0.3158 | -0.3158 | zero profit before gas |
| Net positive after gas (6 baseSet units, $62,627.70) | 62,627.70 | 0.3367 | 0.3158 | **+0.0209** | requires already-held cUSDC; acquisition impossible |
| Net > $5 (95 units) | 970,304.08 | 5.3304 | 0.3158 | **+5.0146** | requires already-held cUSDC ≥ $970k |
| 12.4M cUSDC holder path | 314,026.03 | 1.6833 | 0.3158 | +1.3675 | holder EOA 0xAa2c…; not our wallet |
| Largest observable holder (30.4M cUSDC) | 769,909.38 | 4.2082 | 0.3158 | +3.8924 | contract ArcProxy; still < $5 |
| All cUSDC total supply | 7,345,955.93 | 40.3988 | 0.3158 | ~+40.08 | requires owning 100% of all cUSDC; unattainable |
| Protocol B cap ($13,152.19) | 2,390,583,729 | 13,152.19 | 0.3158 | ~+13,151.88 | requires 94.4B cUSDC > total supply 290.09M — **infeasible** |

- **Budget comparison:** $500 is far below the $62,627.70 minimum net-positive capital (shortfall
  $62,127.70) and the $970,304 threshold for $5 net (shortfall $969,804). Even the break-even
  $1,436.04 exceeds $500 by $936.04 before gas.
- **Lock:** none; capital is returned in the same atomic tx (principal + profit). Gas $0.3158 at
  89,289,809 wei × 2,378,628 gas; `MIN_PROFIT_WEI` default 1e12 ensures at least 1 baseSet unit.

### 5.2 Loopability

**Not loopable (`loopable=false`, `loops=0`).** After one cycle, profit `p=k-D` is paid out of `B`
(`B' = B-p`) and stored `unitShares` remains `u1+1`. Calling `actualizeFee()` again recomputes
`u = ceil(B'*N/S) = u1` and residual grows by `p*N`, so the next donation threshold becomes
`D' = D + p` (to leading order); with the same capital, next `k = k`, so next profit `p' = k - D' = 0`.
Extracting additional profit requires strictly larger capital; cumulative profit `P` requires capital
growing by `P*u1` (u1 = 181,763× leverage) and is capped by B; total cUSDC supply caps cumulative gross
at ~$40.40. There is no trivial compounding loop; one profitable cycle per residual state. Waiting for
time-based fee accrual changes `S`/residual pseudorandomly but does not create a loop; a new cycle still
requires larger capital and only resets D.

## 6. Maximum profit and siblings

### 6.1 Live optimization and arithmetic

- **Live parameters (block 26682328):** `N=1e8`, `S0=121,039,980,428,806,178,590`, `u0=193,658`,
  `B=234,402,735,008,971,360`, `S1=128,960,721,277,388,688,609`, `u1=181,763`,
  `r=14,080,644,864,207,637,667`, `D=140,806,448,643` wei ($0.00790), baseSet units 1e12,
  cUSDC per baseSet unit 221,572,072 raw = 2.21572072 cUSDC = **$0.05610939**.
- **Profit formula:** `profitBaseWei = k - D`, `k = floor((avail-D)/u1)`, capital per baseSet unit
  $0.05610939, baseSet issued `n = floor(rawCusdc/221572072)`.
- **B cap:** `B = 234,402.735 baseSet units` = 519,402.604 cUSDC = **$13,152.194**; requires capital
  `(D+B)*u1 = 4.261e22 baseSet wei` ≈ $2.3906B / 94.4B cUSDC tokens — **> total cUSDC supply
  290,086,685.75 tokens**; impossible.
- **Total-supply cap:** all 290,086,685.75 cUSDC → 130,922,044 baseSet units → 720 whole baseSet units
  profit = **$40.3988 gross** (net ~$40.08) — unattainable (requires 100% of cUSDC).
- **Largest observable holder cap:** 30,403,185.35 cUSDC → 75 baseSet units = **$4.2082 gross / $3.8924
  net**; EOA holder 12,400,669.45 cUSDC → 30 units = $1.6833 gross / $1.3675 net.
- **Accessible-liquidity cap for our wallet:** $500 own + Balancer 39,358.75 + all DEX 22,987.80 =
  82,088.98 cUSDC ($2,078.76) → profit wei 63,018,637,835 < 1e12 = **0 redeemable baseSet units**, gross
  **$0**, net **-$0.3158** (gas). Therefore the live-liquidity-capped max for an actor without an existing
  cUSDC position is **$0 gross / negative net**. For reporting, `max_profit_usd` in `verdict.json` is the
  largest single-observable-holder gross (**$4.2082**, net $3.8924), still < $5; report also gives
  protocol B cap $13,152.19 (infeasible) and total-supply cap $40.3988 (unattainable).
- **Exit cap:** cUSDC redeem to USDC tested on fork (1 cUSDC → 25,323 raw USDC), cash 39,253 USDC covers
  even the $40 supply cap; USDC→ETH via Uniswap V3 `0x88e6…5640` deep. No exit liquidity bottleneck; the
  bottleneck is capital acquisition.

### 6.2 Sibling table (same codehash `d18a…` Set Protocol V3 sets, live reads at ETH block 26682406)

| Target | Chain | Address | `u` | B value (pin) | Capital to capture B | Status / evidence |
|---|---|---|---:|---:|---:|---|
| **INTBTC** | Ethereum | `0xb32c960c…0aA0` | **193,658** | $13,148.64 | ~$2.546B | target; cUSDC mint paused; holder-capped $4.21 gross; evidence `siblings_live.json` |
| FLEXBTC | Ethereum | `0xcae169af…137d` | 173,698 | $80.89 | ~$14.05M | sibling; cUSDC paused; worse B; max $80.89 |
| BOCBP | Ethereum | `0xc39835d3…0323` | 608,903 | $2,685.16 | ~$1.635B | sibling; needs WBTC+cUSDC (cUSDC paused); worse u |
| MQFIP | Ethereum | `0x4d249156…f49a` | 4,902,653 | $445.64 | ~$2.185B | sibling; cDAI mint paused; worse u |
| GATOR | Ethereum | `0xf5c0e24a…02db` | 5,028,553 | $2,747.82 | ~$13.8B | sibling; cUSDC paused; worse u |
| FART | Ethereum | `0xffee21b4…7159` | 5,612,164 | $951.73 | ~$5.34B | sibling; WETH+cDAI; cDAI paused |
| ETHTA | Ethereum | `0x1ce9200c…8b68` | 7,191,732 | $2,838.73 | ~$20.4B | sibling; cDAI paused |
| ETHDAIS | Ethereum | `0xa12a696b…45e1` | 7,221,115 | $2,086.82 | ~$15.1B | sibling; cDAI paused |
| INTETH | Ethereum | `0x89c0b027…92ce3` | 9,925,885 | $1,622.92 | ~$16.1B | sibling; cUSDC paused |
| ASETH | Ethereum | `0x0bf54992…52f3` | 11,636,710 | $285.37 | ~$3.32B | sibling; cDAI paused |
| dust WETH/cDAI sets (u=1–2) | Ethereum | eta/FLEXETH/etc. | 1–2 | ≤$0.00005 | dust | not economic; profit < gas |

All listed siblings live values verified unchanged at ETH block 26682406: `entryFee=0`, `rebalanceState=0`,
same B/unitShares/supply; all have `u ≥ 173,698` and any with meaningful B use cUSDC/cDAI (both mint
guardian-paused) or WBTC+cUSDC. INTBTC has the best capital efficiency (`lowest u` among non-dust).
Compound balance of cDAI for flash is only 59.1 cDAI; cDAI DEX/mint also blocked. **No sibling is
executable within $500; none beats INTBTC meaningfully.**

**Duplicate/overlap check:** only EX-08 targets Set Protocol / INTBTC / `actualizeFee`; grep of all EX
dossiers and `pocs/INDEX.csv` shows no overlapping Set Protocol EX. Other EXs with first-deposit/share
rounding bugs are different protocols (EX-12 ICHI, EX-29 Infinite Trading, EX-39 Fractional Art, EX-52
Bunni, EX-74 Firebird) — same class, no duplicate target. DefiLlama/lineage confirms Set Protocol V1 only
on Ethereum; no cross-chain sibling.

## 7. Timing, locks and maturity

- **Gate:** permissionless `actualizeFee()` (only requires `rebalanceState == Default`); INTBTC is
  Default now. No oracle/epoch/keeper/admin gate; no fee gate (entryFee=0; first call resets fees; second
  call fee=0 at same block). Can be triggered by anyone; the only race is another caller/keeper calling
  `actualizeFee()` first, which only changes residual/fee state — `Attack` recomputes `u1/D` atomically
  and reverts if the bump/state invariant fails.
- **Lock/maturity:** **0 days / no lock** (`maturity_days=0`, `maturity_date=""`). Atomic single-tx;
  capital returned same tx. No >24h lock to shorten/bypass. At live state no gate can manufacture extra
  profit; time-based fee accrual changes residual but does not enable $500 profitability (5.36 ppm).
- **Dated calendar:** `T0 = execution block` (pinned 2026-12-22T00:22:23Z; any block while state
  unchanged): deploy Attack → approve cUSDC → atomic attack (actualize → issue baseSet → issue rSet →
  donate D → actualize bump → redeem rSet/baseSet → withdraw cUSDC) → same/next tx `cUSDC.redeem` to USDC
  → Uniswap V3 USDC/WETH swap to ETH or hold USDC. No maturity date; no scheduled gate. For our $500
  wallet, T0 attempt reverts/loses $0.33, so calendar is: **do not execute**.

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract: state changed by another `actualizeFee`/issuance, hidden guard, no bump, revert | M | M | `Attack` recomputes `D/u1/k` atomically and requires `uAfterSecond==uBeforeSecond+1==uFirst+1` and `totalBase>=qtyBase+minProfitWei`; fork PASS at block 26682328 | L-M |
| Market: cUSDC exchange rate/depeg/liquidity, Compound cash 39,253 USDC, ETH gas/price | M | M | cUSDC redeem fork-tested; cash covers $40 cap; profit margin thin vs gas; preflight block/state | M |
| Execution: gas spike/limit, nonce/ordering, RPC failure | H | M | At 12.4M path net $1.37 vs gas $0.32; at min positive capital net $0.02 is fragile; abort if simulation reverts; private RPC; use `MIN_PROFIT_WEI` | M |
| MEV/front-running: public mempool copycat/front-run of actualizeFee/donation | H if public | M | Submit via Flashbots Protect `REDACTED` / MEV Blocker `https://rpc.mevblocker.io` / bloXroute; atomic attack; preflight; worst case lose gas only | L-M |
| Bridge: none (Ethereum mainnet == treasury chain) | L | L | No bridge used; same-chain ETH/USDC settlement | L |
| Regulatory/legal: DeFi exploit, no KYC, securities/tax | L | L | Ethereum DeFi, no KYC; proceeds from existing rSet holders; consult counsel if large; not a blocker | L |
| Counterparty: Core/Vault/SetToken admin upgrade/timelock, feeRecipient, holder actions | M | M | Code hash unchanged; Vault owner timelock 7d; `entryFee=0`/Default preflight; permissionless call; no admin role needed | L-M |
| Capital/token acquisition: cUSDC mint paused, DEX ~$582 inventory, flashloan max $997 < break-even | H | H | No mitigation within $500; would require cUSDC holder/OTC or mint unpause; abort | H |

**Worst-case loss including gas/bridge:**
- **$500 budget attempt:** loses **0.0561 USD** principal-equivalent (1 baseSet unit; plus 0.908 baseSet
  dust ~$0.051 illiquid) + gas **$0.2767** = **$0.3328** (guarded `Attack` reverts earlier, losing only
  gas ~$0.28 if it had capital; with $500 it reverts at `k<=D` and loses gas only).
- **Existing holder 12.4M cUSDC path:** worst case tx reverts/front-run → gas **~$0.316**; capital is
  returned on revert; if successful net +$1.367. No bridge fees.
- **Acquired large-capital route:** impossible on DEX/mint; if one force-acquired via OTC, round-trip DEX
  fees 0.05–0.3% on $62.6k–$970k = **$31–$2,910** loss >> 5.36 ppm profit; flashloan Aave 0.05% on $1M =
  $500 fee >> ~$5 profit; worst case capital loss from price/slippage. Not recommended.

## 9. Execution package

Files under `broadcast/`:

- `README.md` — exact commands, env names, addresses, expected output, abort conditions, explorer links,
  private-mempool route (Flashbots Protect/MEV Blocker/bloXroute).
- `run.sh` — guarded runner: preflight `cast` reads, chain-id 1, default dry-run, broadcast requires
  `--broadcast` AND `CONFIRM_BROADCAST=YES`; reads `RPC_URL`/`PRIVATE_KEY`/`CUSDC_AMOUNT`/`MIN_PROFIT_WEI`
  from env only; sends via `--fork-url "$RPC_URL" --rpc-url "${PRIVATE_RPC_URL:-REDACTED}"`.
- `submit.sh` — guarded private-mempool submitter (same gates, default dry-run).
- `script/Exploit.s.sol` — Foundry script with `vm.startBroadcast(pk)`: deploys `Attack`, approves cUSDC,
  calls `attack(amount,minProfitWei)`.
- `src/Attack.sol` — atomic exploit contract with full state checks, profit/bump guards, return of cUSDC
  and baseSet dust, allowance reset.
- `test/ForkProof.t.sol` — standalone fork tests at block 26682328: `test_exploit_large`,
  `test_control_noDonation_noProfit`, `test_500usd_attempt_reverts`.
- `unsigned_txs.json` — unsigned calldata templates for actualizeFee/approve/attack (chainId 1, no keys).
- `foundry.toml` — solc 0.8.24 config; no vendored dependencies.

**Exact commands (env names only):**

```bash
cd broadcast
export RPC_URL="https://ethereum-rpc.publicnode.com"
export PRIVATE_KEY=...                 # env only, never in files/command line
export CUSDC_AMOUNT=1974465191266       # $500 example; will revert because k<=D
MIN_PROFIT_WEI=1000000000000 ./run.sh   # default preflight + dry-run (no broadcast)
CUSDC_AMOUNT=1239996804887031 MIN_PROFIT_WEI=1000000000000 ./run.sh   # 12.4M cUSDC holder example only
CONFIRM_BROADCAST=YES ./run.sh --broadcast                            # requires --broadcast + YES; NO-GO
export PRIVATE_RPC_URL="REDACTED"
forge test --match-path test/ForkProof.t.sol -vv                      # local fork proof + controls
```

**Expected output:** preflight `chain=1 entryFee=0 rebalanceState=0 unitShares=193658 totalSupply=121039980428806178590 B=234402735008971360 mintPaused=true`; fork proof logs exploit end cUSDC `1,240,006,647,162,160` for 12.4M capital, control start=end `1,240,000,000,000,000`, $500 attempt success flag `0` (reverts). See `evidence/fork_live_params.log`, `fork_exploit_control.log`, `fork_small_capital_exit.log`.

**Abort conditions:** wrong chain; entryFee≠0/state≠Default/B=0; sender lacks cUSDC; `k<=D`;
`sharesAfterSecond!=sharesFirst+1`; `totalBase<qtyBase+minProfitWei`; `endCusdc<=startCusdc`;
`redeemQty<qtyBase`; missing confirmation env. **Rollback/exit:** `Attack` is atomic and reverts all
state on guard failure (capital stays with sender except gas); there is no partial state. If deploy and
approve land but attack is not sent, simply leave allowance/Attack unused (or revoke approve); no funds
are held by Attack until `attack()` pulls them, and `attack()` returns all cUSDC plus baseSet dust.

## 10. Verdict and reasoning

**NO-GO · category `no_go` · confidence HIGH.**

- **Decisive blocker:** capital-gated far beyond $500 with no economical acquisition path: minimum
  break-even **$1,436.04**, minimum net-positive after gas **$62,627.70** (net +$0.0209), minimum net>$5
  **$970,304.08**; a $500 attempt **loses $0.3328**; cUSDC mint guardian-paused; DEX inventory only
  **$582**; zero-fee Balancer flashloan only **$996.69** (below break-even); no sibling better
  (`u ≥ 173,698`, all cUSDC/cDAI mint paused). One-shot, not loopable.
- **Dossier was wrong:** `executable_now` relied on test-only `vm.prank` capital from EOA holder
  `0xAa2c…bd10` ($314k cUSDC) that the attacker does not control; max B bound $13,152 requires 94.4B
  cUSDC tokens > total supply 290.09M ($7.35M); true single-holder max <$5 (largest observable holder
  $4.21 gross / $3.89 net); live gas is $0.3158 (not $0.2076) and net at the demo size is +$1.3675.
- **What flips a NO-GO:** (a) attacker already controls a large existing cUSDC position and accepts a
  one-shot ~5.36 ppm gain — but largest observable holder yields only $4.21 gross < $5, so even that is
  below the $5 rule unless a single holder >~35.7M cUSDC exists; (b) cUSDC/cDAI mint unpauses AND a
  zero-fee flashloan source ≥$970k (for >$5 net) with atomic mint→attack→redeem loop (mint pause blocks
  currently); (c) a zero-fee/ultra-low-fee acquisition path for ≥$62.6k cUSDC (DEX inventory/liquidity
  must grow by >100× with <5 ppm fee); (d) protocol changes B/entryFee/residual to make profit rate
  materially >5.36 ppm. Absent those, NO-GO.

## 11. Evidence index

- `evidence/pinned_state.json` — block 26682328 header/hash/timestamp, INTBTC/baseSet/Vault/cUSDC reads,
  fee actualization live parameters, holder balances/code, post-dossier deltas.
- `evidence/code_hashes.json` — five deployed runtime hashes at old pin 26675900 and live 26682328
  (all unchanged; INTBTC `d18a…` matches dossier).
- `evidence/source_excerpts.sol` — exact verified source lines for `actualizeFee`, `calculateNewUnitShares`,
  `validateUnitShares`, fee calculator interface.
- `evidence/fork_live_params.log` — Forge fork at block 26682328: S0/S1/u1/r/D, break-even math.
- `evidence/fork_exploit_control.log` — live exploit PASS (`u 193658→181763→181764`, profit 66.4716216 cUSDC)
  and no-donation control PASS (zero profit).
- `evidence/fork_small_capital_exit.log` — $500 attempt loses 1 baseSet unit (2.21572072 cUSDC) + 0.908
  baseSet dust; cUSDC redeem exit PASS (1 cUSDC → 0.025323 USDC).
- `evidence/flashloan_and_liquidity.json` — Balancer/UniV4/Aave/Morpho/Maker/dYdX cUSDC balances,
  Balancer 0 fee, DEX cUSDC inventory/reserves, access combo math, conclusion.
- `evidence/siblings_live.json` — 10 sibling V3 sets live at block 26682406 with u, B, capital to capture,
  components, status; dust sets note; cross-chain/duplicate notes.
- `evidence/economics_calculations.json` — full arithmetic for all capital layers, gas, max caps,
  $500 loss, loopability proof.
- `evidence/exit_and_bridges.json` — same-chain (no bridge), cUSDC redeem, USDC/WETH route, gas token.
- `evidence/unverified.json` — **UNVERIFIED:** key control of EOA `0xAa2c…bd10` (blocker: no key/signature;
  test-only vm.prank capital); exact DEX slippage to buy $62.6k+ cUSDC (blocker: pools only hold ~$582,
  cannot source); exact max if owning all 290.09M cUSDC (blocker: fork cannot own all; exact formula
  $40.40 gross); future block/state of actualizeFee residual (blocker: permissionless state changes;
  Attack recomputes atomically); whether largest holder ArcProxy can execute (blocker: contract/owner
  unknown; $4.21 gross is upper bound); whether cUSDC mint pause can be lifted (blocker: guardian/governance
  action unknown).
