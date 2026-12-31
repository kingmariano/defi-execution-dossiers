# EX-159 — Nexter / Bhavish BhavishBalancerVault share-mint denominator desync — Polygon

**Verdict:** NO-GO · **Category:** `no_go`
**Confidence:** HIGH · **State checked at:** 2026-12-24T21:06:44Z / Polygon block 99624300 (hash `0x511a022f26994d2b46a74e35e4ddf446138540ea90399fc8d6d07d56b055fb5a`, ts 1798141983; dossier pin 99566592)
**Dossier:** `extractables/conditional/EX-159-nexter-bhavish-vault-share-desync.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

- **Bug is real and live at fresh Polygon block 99624300.** `BhavishBalancerVault 0x8BA54959441124C315843057cA415DA0C815E161` (verified cluster codehash `0x42ddc99ca952606af7e494b0f2fe1033b15fb219f855f2a44bb126321046a23e`, 13,555 B) still has `totalAssets() = 109.815303118527421585 POL`, `vaultDeposit.totalDeposit = 3.258822708961150279 POL`, `shares = 25,336,084.807757960464619840e18`; `A/D = 33.697845x`.
- **The exploit works fresh:** `deposit` mints shares with denominator `totalDeposit` (stale 3.2588 POL) while `redeem` pays from `address(this).balance` (109.8153 POL). Fresh fork at block 99624300 PASS: 0.1 POL deposit + next-block withdraw nets **3,172,118,149,530,996,092 wei = 3.172118149530996092 POL**; optimized boundary deposit `floor(D²/(A-2D)) = 102,808,966,677,844,410 wei = 0.102808966677844410 POL` nets **3,258,496,826,690,254,143 wei = 3.258496826690254143 POL** after the 0.01% performance fee (gas 252,634 for deposit+withdraw, max net after gas/swap **≈$0.1761**).
- **Live value is tiny:** at live POL/WMATIC $0.056021175, gross max = **$0.182545**; on-chain net after gas (~0.1127 POL) and 0.05% DEX swap fee = **$0.176138**; all-in from ETH treasury via CEX min withdrawal = ~$0.034 capital, and fixed Ethereum exit fees/minimums exceed the profit. **NO-GO because max net ~$0.176 << $5**, one-shot with no loop.
- **Fresh negative controls:** same-block withdraw reverts (strict `userLastDepositTime + 0 < block.timestamp`); contract caller deposit reverts (`isContract` check; `lossyWrapper=0`); only 1 of 58 scanned vaults has A>D (this target).

## 1. Dossier re-derivation against live state

- **Protocol / chain / address:** Nexter (Bhavish Finance) `BhavishBalancerVault` on Polygon PoS (chain id 137): `0x8BA54959441124C315843057cA415DA0C815E161`. Admin `bhavishAdmin=0x9728f7772f95a7346c22C831Ff6bAC565662d8dA`, SDK `0x4e60a426ea122cb35c35fbda9f5f732995b9e226`, protector `0x15da7ded81cbffefb27af4098bbedae65afc3201`.
- **Code/state pin:** At fresh pin 99624300 block hash `0x511a022f…fb5a` (timestamp 1798141983, 2026-12-24T19:53:03Z), bytecode is 13,555 B, keccak `0x42ddc99ca952606af7e494b0f2fe1033b15fb219f855f2a44bb126321046a23e`; same hash at dossier pin 99566592 (`0x43…` header hash `0xecaf5bc7…5398`, ts 1798055414). `eth_call` values at both pins are identical; **raw reads in `evidence/polygon_pinned_state.json` and `evidence/live_checks.json`**.
- **Exact bug in deployed `BaseVault` (verified cluster source `137_BhavishBalancerVault_0x42ddc9`):**
  - `convertToShares(amount) = amount * supply / vaultDeposit.totalDeposit` (mint denominator = stale `totalDeposit = 3.258822708961150279 POL`).
  - `convertToAssets(shares) = shares * totalAssets() / supply` (redeem numerator = live `address(this).balance = 109.815303118527421585 POL`).
  - `deposit(address _user, address _provider) external payable whenNotPaused nonReentrant` → `_depositToVault(_user, msg.value, _provider)`; caller must be EOA equal `_user` (or `lossyWrapper`, which is `0x0`); `maxCapacity=10000e18`; mints `X*S/D` shares and adds X to `totalDeposit`.
  - `withdraw(address _user, uint256 _shares) external nonReentrant` → `_withdrawFromVault(_user,_shares)` requires EOA caller==`_user` and `userLastDepositTime[_user] + lockPeriod < block.timestamp` with `lockPeriod=0` (strictly next timestamp/block); `previewWithdraw` computes `percent=100`, amount=X, `redeemShares = shares*A'/S'`, `profit=redeemShares-X`, fee = `profit*1/10000` (performanceFeeRatio=1, withdrawFeeRatio=0); sends `redeemShares-fee`; subtracts full `redeemShares` from `totalDeposit`.
- **Live configuration:** `paused=false`, `lockPeriod=0`, `withdrawFeeRatio=0`, `performanceFeeRatio=1`, `predictionPerc=4500`, `minPredictionPerc=9000`, `previousRoundId=52438`, `penultimateRoundId=52437`, `supportedCurrency="MATIC"`, `assetPair=(bytes32("ETH"),bytes32("USD"))` (raw `0x455448…555344…`), `lossyWrapper=address(0)` (raw `0x000…000` from `lossyWrapper()` selector `0xf37b0af4`).
- **Fresh fork proof (`evidence/NexterFresh.t.sol`, `evidence/fork_test.log` at block 99624300):**
  - `test_exploit_0_1` PASS: A0=109,815,303,118,527,421,585; D0=3,258,822,708,961,150,279; S0=25,336,084,807,757,960,464,619,840; deposit 0.1 POL mints 777,461,281,894,485,595,457,990 shares; after `vm.warp+1`/`vm.roll+1` withdraw sends 4,172,118,149,530,996,092 wei total (initial 1 POL → net gain **3,172,118,149,530,996,092 wei**); same-block withdraw success=0.
  - `test_boundary_max` PASS: x_max=102,808,966,677,844,410 wei; shares=799,299,910,236,043,690,945,415; preview_fee=325,882,270,896,115 wei; preview_redeemShares=3,361,631,675,638,994,668 wei ≤ totalDeposit+deposit=3,361,631,675,638,994,689; final balance 4,258,496,826,690,254,143 wei vs initial 1 POL → **net +3,258,496,826,690,254,143 wei POL** (gas 252,634).
  - `test_contract_caller_blocked` PASS: contract caller deposit success=0 (EOA-only check, `lossyWrapper=0`).
- **Difference table (dossier vs live):**

| Item | Dossier claim (pin 99566592) | Fresh live (pin 99624300) | Difference / assessment |
|---|---:|---:|---|
| Pin / header | 99,566,592 | 99,624,300 (`0x511a022f…fb5a`, ts 1798141983) | +57,708 blocks (~24h); state unchanged |
| Codehash / size | `0x42ddc9…6a23e`, 13,555 B | same hash and size at both pins | unchanged, verified source cluster matches |
| `totalAssets` / `totalDeposit` / `shares` | 109.815303118527421585 / 3.258822708961150279 / 25,336,084.807757960464619840e18 | identical exact wei | unchanged; A/D 33.697845× |
| `paused` / `lockPeriod` / fees / lossyWrapper | false / 0 / wfee 0 / pfee 1 / zero (dossier listed zeros) | false / 0 / 0 / 1 / `address(0)` raw confirmed | unchanged; added lossyWrapper=0 + EOA guard proof |
| VaultConfig predictionPerc/minPredictionPerc/rounds | omitted | 4500 / 9000 / 52438 / 52437 | not material to share path; `performPrediction` operator-gated/not used |
| Net on 0.1 POL | 3.172118149530996092 POL (~$0.177 at $0.0558) | fork exact **3.172118149530996092 POL**; at live POL $0.056021 = $0.1777 | confirmed exact wei |
| Optimized max | X≈0.1028 POL, profit approaches D≈3.2588 POL | X=102,808,966,677,844,410 wei; net after fee **3.258496826690254143 POL = $0.182545 gross**; after gas/swap **$0.176138** | confirmed boundary; live price slightly higher |
| Gas | Forge gas 289,324; net after gas ~3.16 POL | Forge boundary gas 252,634; at live 280 gwei = 0.07073752 POL ($0.00396); + swap gas est 0.042 POL ($0.00235) | gas tiny, both micro |
| Other vaults | all others A<=D (ratios 0.10–1.00) | 58 vaults scanned: only target A>D=33.697845; all others A<=D (max other ratio 1.0; many 0.0–0.86); Mantle `0xca011259…624d` not vault (reverts, balance 0) | confirmed no sibling exploitable; expanded count |
| Secondary Oddz/BhavishPrediction repeat-claim | stale July/Aug 2022 rounds, no new bettor | not re-tested live; no change to primary; excluded | residual risk not counted |

## 2. Cross-chain funding and repatriation (ETH treasury)

- **ETH → Polygon:** Primary **Across V3 WETH route**: Ethereum SpokePool `0x5c7BCd6E7De5423a257D81B442095A1a6ced35C5` → Polygon SpokePool `0x9295ee1d8C5b022Be115A2AD3c30C72E34e7F096`, input WETH `0xC02a…6Cc2` (wrap ETH), output WETH `0x7ceB23fD6bC0adD59E62ac25578270cFf1b9f619`, live quote 0.005 WETH → fee `0.003225619970652 ETH` (~64.5%, $4.97 fixed gas dominates tiny size), ~2s; native-ETH token route `ROUTE_NOT_ENABLED`; `isAmountTooLow=false`. Fallback canonical Polygon PoS bridge: L1 RootChainManager `0xA0c68C638235ee32657e8f720a23ceC1bFc77C77` (code 2,949 B) / L2 ChildChainManager `0xA6FA4fB5f76172d178d61B04b0ecd319C5d1C0aa` (2,949 B), 7-day exit challenge; or **Binance CEX**: ETH deposit on Ethereum gas ~$0.0036, sell/buy POL, withdraw POL on Polygon min `0.44 POL` ($0.0246), fee `0.1 POL` ($0.0056), enabled, 200 conf (~5–10 min). Gas token = POL.
- **Polygon → ETH:** Primary **Across** Polygon SpokePool `0x9295ee1d…F096` → Ethereum SpokePool `0x5c7B…35C5`: live 3 USDC quote fee `0.027525 USDC` (~0.9175%, ~$0.0275), ~7s; live 0.05 WETH quote fee `0.0000236042107 WETH` (~0.0472%, ~$0.0364), ~6s. Fallback Binance CEX: deposit USDC Polygon (USDC `0x3c49…3359`, min withdraw 5 USDC fee 0.12 USDC > profit), or deposit POL (min withdraw 0.44 POL) and trade to ETH, withdraw ETH Ethereum min `0.001 ETH` ($1.54), fee `0.00015 ETH` ($0.2312). **Fixed minimums/fees exceed the $0.18 profit**, so ETH-treasury repatriated net at standard routes is effectively $0/needs accumulation; value can remain as USDC/POL on Polygon (realizable DEX exit exists).
- **DEX exit liquidity:** Top Uniswap V3 WPOL/USDC pool `0x9B08288C3Be4F62bbf8d1C20Ac9C5e6f9467d8B7` has $932,589.77 liquidity (fee tier read live), price $0.05630; QuickSwap pool $92,056; 3.26 POL sale price impact negligible (<0.001%); 0.05% swap fee ≈$0.00009. DEX exit confirmed deep (`evidence/prices_exit_liquidity.json`).
- **Net repatriated value:** on-chain gross $0.182545 − gas $0.006316 − swap fee $0.000091 = **$0.176138** on Polygon; subtracting CEX funding cost (~$0.0036 ETH deposit gas + $0.0056 POL withdraw fee) ≈ $0.167 if routing from ETH CEX; ETH exit via bridge/CEX fixed costs make full ETH round-trip negative/not executable at this size.

## 3. Private mempool / front-running

- **Polygon PoS (EVM, chain 137):** Public Bor/Heimdall validator mempool; no canonical private mempool/Flashbots Protect equivalent. Use own/private RPC or a private relay (bloXroute/Merkle/QuickNode private tx, paid/UNVERIFIED) and submit deposit/withdraw separately; no Flashbots bundle. **Copycat/front-run analysis:** shares are internal non-transferable balances keyed to `msg.sender`/`_user`; a copycat cannot withdraw your shares (`msg.sender == _user` required by `_withdrawFromVault`; contract callers rejected). The only ordering risk is an admin/operator transaction (`performClaim`/`performRefund` or pause) changing D/A between deposit and withdraw; preflight checks state immediately before both txs. If a copycat deposits ahead of you, it only dilutes the share price by increasing D and can reduce your profit; because our optimized X uses full D-bound, front-running deposit may cause withdraw underflow/revert (funds remain recoverable next block after recomputing smaller X). Submitting deposit+withdraw with minimal gap and private RPC mitigates.

## 4. Flashloan feasibility — tested hypotheses

| Hypothesis | Provider / asset / fee / live liquidity (pin 99624300) | Result / exact math |
|---|---|---|
| 1. Atomic flashloan of required asset (0.102809 POL) | Required asset = native POL to deposit. Aave V3 Polygon Pool `0x794a61358D6845594F94dc1DB02A252b5b4814aD` has `FLASHLOAN_PREMIUM_TOTAL=5` (5 bps) and WPOL aToken `0x6d80113e533a2c0fe82eabd35f1875dcea89ea97` holding **28,307,492.511797009319336598 WPOL** underlying; Balancer V2 Vault `0xBA12222222228d8Ba445958a75a0704d566BF2C8` holds **870,233.277607606787699255 WPOL**, flash fee 0%. Wrap/unwrap WPOL to native POL is possible, but flashloan receiver is a contract. | **Impossible atomically**, two independent deployed guards: (a) `_depositToVault` and `_withdrawFromVault` both reject contract callers unless `msg.sender == lossyWrapper`; live `lossyWrapper() = address(0)` and fork `test_contract_caller_blocked` deposit success=0. An EOA cannot be a flashloan receiver; a helper contract cannot call deposit/withdraw. (b) Even if contract callers were allowed, `withdraw` requires `userLastDepositTime + lockPeriod < block.timestamp` with lockPeriod=0; deposit and withdraw cannot execute in the same block/timestamp, so same-tx repayment is impossible. Hypothetical Aave fee would be `0.102809*0.0005 = 0.0000514 POL` ($0.0000029) and Balancer 0, but unusable. |
| 2. Acquisition-only flashloan | Borrow 0.103 POL-equivalent WPOL/USDC, unwrap to POL, deposit; repay from withdraw proceeds in same tx. Live lenders/liquidity same as row 1 (Aave WPOL 28.3M, Balancer 870k; Aave USDC aToken 11,028,749.67, USDT 12,550,630.95, WETH 9,466.78). | **Impossible atomically** for the same EOA-only + next-block timestamp lock reasons; a non-atomic uncollateralized loan cannot be repaid across a block, and collateralized borrowing requires >0.1 POL collateral plus interest/gas exceeding the ~$0.18 profit. Acquisition-only flashloan is therefore unusable; own capital is dust ($0.006–$0.012). |
| 3. LP / receipt / PT token flashloan | Vault shares are internal `mapping(address => uint256) userShares` accounting entries, **not** ERC20/LP/PT tokens; there is no receipt token to borrow or transfer. No LP/PT market exists for this vault. | **Not applicable**; no transferable share token can be flashloaned; borrowing external LP tokens does not grant vault `userShares`. |
| 4. Flashloan + collateralized loop | Could borrow WPOL against external collateral and hold across blocks via Aave variable debt; no need/benefit. | **Unnecessary/dominated:** required principal is 0.102809 POL ($0.00576) + gas; collateralized borrow of $0.006 against >$0.006 collateral costs gas/interest and cannot loop because after optimal withdrawal `D_new≈0` and deposit's `convertToShares` divides by `totalDeposit` → division-by-zero/revert; no repeatable loop. |
| 5. Cross-chain / non-atomic substitute | Two block-separated EOA txs on Polygon; fund 0.102809 POL from own ETH treasury via Binance CEX (min 0.44 POL, fee 0.1 POL) or Across (0.005 WETH fee 0.003226 ETH > profit). | **Best non-atomic = own capital** ~$0.012 on-Polygon / ~$0.034 all-in from ETH treasury via CEX; no flashloan; cross-chain fixed fees dwarf the $0.18 gross profit. |
| **Final determination** | **Impossible atomically** (EOA-only guard, lossyWrapper=0, next-block strict timestamp) and **unnecessary** (capital dust ~$0.006–$0.012); no fee applies. | `flashloan_feasible=false`, `flashloan_provider="none — EOA-only lossyWrapper=0 + next-block lock; 0.103 POL capital is dust"`, `flashloan_fee_usd=0`. |

## 5. Minimum capital and loopability

- **Optimized size and formula:** `Xmax = floor(D²/(A−2D)) = floor(3,258,822,708,961,150,279² / (109,815,303,118,527,421,585 − 2×3,258,822,708,961,150,279)) = 102,808,966,677,844,410 wei = 0.102808966677844410 POL`. Profit before fee = D exactly 3.258822708961150279 POL; performance fee 0.01% = 325,882,270,896,115 wei; net = **3.258496826690254143 POL**. Max deposit inequality: `redeemShares <= D+X`; at Xmax preview redeem=3,361,631,675,638,994,668 ≤ D+X=3,361,631,675,638,994,689 (leaves 21 wei headroom, no underflow).
- **All-in minimum capital:** deposit 0.102808966677844410 POL ($0.00576) + deposit/withdraw gas 252,634×280 gwei = 0.07073752 POL ($0.00396) + swap gas estimate 0.042 POL ($0.00235) = **0.215546 POL = $0.01208 on-Polygon working capital**. From ETH treasury via Binance: POL withdraw min 0.44 POL + fee 0.1 POL ($0.03026) + Ethereum deposit gas $0.0036 ≈ **$0.03385**. Both fit the **$500** budget; shortfall $0.
- **Loopability:** **not loopable.** The optimal single cycle extracts the full stale liability `D`: at Xmax, `D_new = D + X − redeemShares = 3,258,822,708,961,150,279 + 102,808,966,677,844,410 − 3,361,631,675,638,994,668 = 21 wei`; a second deposit divides by `D` in `convertToShares` (21 wei denominator mints astronomical shares) and withdrawal cannot satisfy `redeemShares <= D+X` (`A>2D` with D≈0), so it reverts/unusable. If a non-max 0.1 POL first cycle leaves D_new=0.086387315890847157 POL, only ≤0.0863 POL extra can be extracted in a second micro-cycle (total remains bounded by initial D≈3.2588 POL); not a repeatable loop. `loopable=false`, `loops=0`. Binding constraint = stale `totalDeposit` D = 3.2588 POL; stop after one optimized cycle.

## 6. Maximum profit and siblings

- **Maximum extractable:** gross before fee = D = **3.258822708961150279 POL** = $0.182545; net after 0.01% fee = **3.258496826690254143 POL** = **$0.182545 gross USD**; net on Polygon after gas+swap = **$0.176138**. `max_profit_usd=0.1825`.
- **Sibling table (all 58 Bhavish vault contracts scanned live at pin 99624300; raw in `evidence/sibling_vault_scan.json` / `polygon_pinned_state.json`):**

| Target | Chain | Address | A / D / ratio | Est. extractable | Status / evidence |
|---|---|---|---:|---:|---|
| **BhavishBalancerVault (this)** | Polygon 137 | `0x8BA54959441124C315843057cA415DA0C815E161` | A=109.8153 POL, D=3.25882 POL, **ratio 33.697845** | **net 3.2584968 POL = $0.182545 gross / $0.176138 net** | **Live; fork PASS 0.1 and Xmax; codehash `0x42ddc9…6a23e`** |
| Same-cluster sibling `0x61a45b…` | Polygon 137 | `0x61a45b589da5d5457996ffad20cc6a20390bdca6` | A=1 wei, D=2.58999 POL, ratio 3.86e-19 | $0 | A<D; no profit; paused false, lock 0 |
| Same-cluster sibling `0x773b56…` | Polygon 137 | `0x773b56a4d65b7f1b9ad19bf22dd969f6eb623443` | A=0.652338 POL, D=1.305738 POL, ratio 0.49959 | $0 | A<D |
| Same-cluster sibling `0x8af3ee…` | Polygon 137 | `0x8af3ee5735282ede40e876d8fe32f3f090e0bdf1` | A=0, D=1.61675 POL, ratio 0 | $0 | A<D, no balance |
| Largest other `BhavishNativeVault` `0x3bc0d5…` | Polygon 137 | `0x3bc0d5a68f5b77497150cdbdb6f54df64dd46af2` | A=149.0210 POL, D=166.4600 POL, ratio 0.8952 | $0 | A<D; lock 86400s |
| Other 54 vault instances (Native/Balancer/NoLoss) | Polygon 137 | see `polygon_pinned_state.json` | all A<=D; e.g. 0x5ac587 A=0.6585/D=1.3184=0.4995; 0xbc236e NoLoss A=1 POL D=0 (no shares) | $0 | None have A>D with D>0; 29 with balance/deposit listed |
| Mantle deployment (DefiLlama shows Mantle TVL history) | Mantle 5000 | `0xca0112597B795728d0aFC33dB2E3eD56D95F624d` | code 22,982 B, native balance 0, `vaultDeposit()` reverts | $0 | not Bhavish vault; artifacts `created_contracts_5000.json` no 13.5k-byte vault clusters |
| Legacy Oddz/BhavishPrediction stale refund | Polygon 137 | prediction contracts | all rounds July/Aug 2022, no active/bettable round | $0 | residual risk not counted; no unprivileged new bettor |
| Duplicate check other EX dossiers | all | `pocs/INDEX.csv` | — | 0 duplicate | grep Nexter/Bhavish only EX-159 |

- **Caps:** hard cap D=3.2588 POL; gas/DEX/bridge fees; single cycle; governance/admin/owner can change `totalDeposit` via `performClaim`/`performRefund` or pause before tx.

## 7. Timing, locks and maturity

- **Gate:** `withdraw` requires `userLastDepositTime + lockPeriod < block.timestamp`; lockPeriod=0, so next block with strictly greater timestamp (~2s on Polygon, 2s blocks) is sufficient. Deposit and withdraw are permissionless EOAs, no role/oracle/victim. Can be first by sending deposit and waiting next block; cannot manufacture earlier than next timestamp. **No >24h lock:** `maturity_days=0`, `maturity_date=""`.
- **Dated execution calendar (from pin 2026-12-24T19:53:03Z):**
  - T0 (any time): acquire/fund EOA with ≥0.215546 POL on Polygon (or 0.44 POL via Binance withdrawal, ~5–10 min + $0.0036 ETH gas + 0.1 POL fee).
  - T0+1 block: `deposit{value: 102808966677844410}(EOA, address(0))`; share balance 799,299,910,236,043,690,945,415.
  - T0+2 blocks (~4s): `withdraw(EOA, shares)` receives ~3.361631675638994668 POL gross (net gain 3.258496826690254143 POL vs start after fee).
  - T0+2 blocks + ~15s: swap POL→USDC in Uni V3 pool (fee 0.05%, gas 0.042 POL); net ~$0.176 on Polygon; ETH exit fixed min/fees exceed profit (retain on Polygon/CEX or accumulate).
  - Stop/abort if `paused=true`, `lockPeriod!=0`, `lossyWrapper!=0`, `totalDeposit` changed, or codehash mismatch.

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract: paused/lockPeriod/admin changes, code upgrade (immutable cluster but config admin) | L | H | Preflight reads codehash 0x42dd…, paused=false, lock=0, lossyWrapper=0, A>2D immediately before deposit and withdraw; abort on mismatch | Admin can call performClaim/performRefund/setLockPeriod/setMaxCapacity or pause before withdraw |
| Smart contract: deposit/withdraw underflow or revert | M if suboptimal X | M | Use exact Xmax=floor(D²/(A−2D)) with computed headroom (21 wei) or conservative 0.1 POL; preflight preview; withdraw next block; if D changes recompute smaller X | If front-run deposit changes D/withdraw underflow, retry smaller X next block; gas sunk |
| Market: POL price falls / DEX liquidity thin | L | L | POL price used live; top pool $932,589; 3.26 POL impact negligible; mark-to-market $0.1825 gross | Price could move against, but <$5 regardless |
| Execution: gas spike/RPC failure | L | L | Polygon gas 280 gwei × 252,634 = 0.0707 POL ($0.004); retry; checkpoint share balance | If initial deposit tx lands but withdraw delayed, admin could alter state; monitor |
| MEV/copycat: copycat deposits ahead, sandwich/ordering | L | M | EOA-only shares cannot be stolen; private/own RPC; minimize gap between deposit/withdraw; preflight state | Front-run deposit dilutes share price / can force withdraw revert; retry/recompute; no direct share theft |
| Bridge/repatriation: Across/CEX min fees > profit, channel/CEX outage | H | M | Live quotes show 3 USDC Across fee $0.0275, 0.05 WETH fee $0.0236; Binance ETH min $1.54 > profit; keep USDC/POL on Polygon or accumulate | ETH-treasury net $0 unless accumulated; no loss beyond gas/funding |
| Regulatory/legal: KYC/sanctions/CEX terms | L | L | Permissionless vault calls; lawful self-custody; small notional | CEX may freeze/deny; on-chain path unaffected |
| Counterparty/admin: bhavishAdmin / operator role, no upgrade | L | M | Verified immutable cluster; admin changes only config; no proxy observed; preflight | Admin/operator could change D or pause; owner/role keys are centralized |
| Oracle/model: no oracle used; `totalAssets = address.balance`, assetPair label only | L | L | Direct balance/accounting reads; no external price oracle in path | None material |
| Economic: profit ~$0.176 net << $5 threshold | H | H | Documented NO-GO; run.sh requires explicit NO-GO acknowledgements; do not broadcast | **Decisive NO-GO** |

- **Worst-case loss:** own capital only: deposit 0.102809 POL + gas 0.11274 POL = 0.21555 POL (~$0.0121) on Polygon; from ETH treasury via CEX funding min+fees ~0.44+0.1 POL + ETH deposit gas ≈ $0.0339. If deposit lands and admin pauses before withdraw, principal 0.1028 POL temporarily locked until unpause/recovery (or `performClaim` changes D requiring recompute); worst case ~$0.034 plus gas, no borrowed funds/no liquidation exposure. If swap/bridge fails, tokens remain self-custody on Polygon.

## 9. Execution package

- **Files:** `broadcast/README.md`, `broadcast/run.sh` (dry-run default; preflight chain id 137, vault codehash, A>2D, paused false, lockPeriod 0, lossyWrapper 0; double confirmation; sender balance/share checks), `broadcast/submit.sh` (delegates to `run.sh --broadcast`), `broadcast/foundry.toml`, `broadcast/script/EX159Attack.s.sol` (`OPERATION=deposit|withdraw`, `DRY_RUN=1` default, env-only key), `broadcast/unsigned_txs.json`, `broadcast/calldata.txt`.
- **Commands (copy-paste):**
  - Dry-run: `RPC_URL="https://polygon.drpc.org" ./broadcast/run.sh --dry-run`
  - Broadcast (NOT recommended / NO-GO): `export RPC_URL="https://polygon.drpc.org"; export PRIVATE_KEY="<key-from-env>"; export CONFIRM_BROADCAST="YES_I_UNDERSTAND_EX159_NO_GO"; export ACKNOWLEDGE_NO_GO="YES_I_UNDERSTAND_SUB5_USD_SHARE_DESYNC"; OPERATION=deposit ./broadcast/run.sh --broadcast`; wait ≥1 block; `OPERATION=withdraw ./broadcast/run.sh --broadcast`.
- **Preflight / expected output:** codehash `0x42dd…6a23e`, A=109815303118527421585, D=3258822708961150279, shares=25336084807757960464619840, ratio 33.697845, paused=false, lockPeriod=0, lossyWrapper=0x0; dry-run log `evidence/broadcast_dryrun.log` ends `DRY-RUN complete. No transaction broadcast.`; missing confirmation log `evidence/broadcast_gate_abort.log` shows `ABORT: set CONFIRM_BROADCAST=...`.
- **Simulation/fork evidence:** `evidence/NexterFresh.t.sol` + `evidence/fork_test.log` at block 99624300 PASS all 3 tests (0.1 exploit, boundary max, contract caller blocked). **No broadcast performed.**
- **Private-mempool submission:** Polygon has no canonical private mempool; use `BROADCAST_RPC_URL` private/own node or private relay (bloXroute/Merkle if configured); never expose deposit/withdraw to public mempool when attempting; `./broadcast/submit.sh` with explicit env gates.
- **Rollback/exit plan:** after deposit, if withdraw reverts wait next block and recompute `X` from current A/D; if admin pauses/locks, no withdrawal until unpaused/period passes; shares remain stored per EOA `userShares` (non-transferable), `getUserShares` read on preflight; after withdraw, swap POL→USDC via Uniswap V3 pool and terminate.

## 10. Verdict and reasoning

- **NO-GO — category `no_go`.** The denominator desync is real, live and fork-reproduced at fresh Polygon block 99624300 with identical state to dossier pin; fresh optimized extraction is **3.258496826690254143 POL = $0.182545 gross / $0.176138 net** at live POL $0.056021175, far below the $5 threshold.
- **Decisive blockers:** (1) maximum extractable is capped by stale `totalDeposit = 3.258822708961150279 POL` → $0.1825 gross / $0.1761 net on-chain << $5; (2) one-shot: after optimized cycle D_new=21 wei, deposit division-by-zero/no repeat loop; (3) ETH treasury repatriation fixed fees/minimums (Across min/fee $0.023–$0.028; CEX ETH min $1.54; USDC Polygon min $5/fee $0.12) exceed profit; (4) surface is tiny ($0.18), not capital-gated or flashloan-financeable (EOA-only + next-block lock).
- **What would flip the verdict:** a new Bhavish/other vault instance with same bug and A>D where D (not A) reaches ≥ ~$5/POL = ~89 POL stale totalDeposit, or another chain deployment with meaningful D; or admin action that writes a larger `totalDeposit` without adding balance (none found); or if POL price/accounting changes such that D×price ≥$5 (not plausible at live $0.056; would require POL ~$1.53 and D~3.26, still under $5 at current D). Until then NO-GO.
- **Residual caveats parent must know:** 58 vault addresses from `cluster_sources.json` scanned; unlisted deployments outside that cluster inventory are not exhaustively proven absent; `performClaim`/`performRefund` external behavior and legacy Oddz/BhavishPrediction stale refund secondary were not re-tested because no active rounds found; Mantle adapter address is not a vault; gas costs measured in Forge; historical exact state verified at both pins via drpc; no broadcast.

## 11. Evidence index

| File | Contents |
|---|---|
| `evidence/polygon_pinned_state.json` | Pinned Polygon block 99624300 header/hash/time, dossier pin 99566592 header, target codehash/size/config/assetPair/admin, all 58 vaults scanned (balances, vaultDeposit, vaultConfig, paused, codehash), candidates A>D, dossier-pin state |
| `evidence/live_checks.json` | Focused live state + lossyWrapper raw zero + codehash comparison + note on EOA/next-block guards |
| `evidence/sibling_vault_scan.json` | Summary table of 58 vaults, candidate list (only target), max other ratio, Mantle note |
| `evidence/NexterFresh.t.sol` | Independent fork test: 0.1 POL exploit, boundary Xmax, contract caller blocked |
| `evidence/fork_test.log` | Fork PASS logs at block 99624300: exact shares, fee, redeem, net 3,258,496,826,690,254,143 wei, gas 252,634; 0.1 net 3,172,118,149,530,996,092 wei |
| `evidence/provider_liquidity.json` | Aave V3 Polygon Pool/premium=5 bps and WPOL/USDC/USDT/WETH aToken liquidity; Balancer V2 Vault WPOL/USDC/USDT/WETH balances, fee 0% |
| `evidence/prices_exit_liquidity.json` | DefiLlama POL/ETH prices, gas/block headers, DexScreener POL/USDC/WETH top pools + fee tier, Binance network fees/minima |
| `evidence/bridge_routes.json` | Live Across suggested-fees quotes ETH↔Polygon, Polygon→ETH USDC/WETH; canonical Polygon PoS bridge and Across/CEX routes, code checks |
| `evidence/calculations.json` | Exact A/D/S, Xmax math, gross $0.182545, on-chain net $0.176138, funding $0.0036, min capital $0.01208 / $0.03385, threshold check |
| `evidence/broadcast_dryrun.log` / `broadcast_gate_abort.log` | Dry-run preflight/script output at pin/current block and missing-confirmation abort; no broadcast |

**UNVERIFIED blockers/caveats:** (1) Cluster inventory of 58 vaults from dossier artifact; any unlisted Bhavish deployment outside this inventory not exhaustively proven absent. (2) `performClaim`/`performRefund`/legacy OddzPrediction stale rounds not re-tested live (no active/bettable rounds observed in dossier artifacts; admin/operator-only gating for prediction not primary). (3) Across/CEX fees are live public API estimates, not executed; Across minimum amounts/exact fill may differ. (4) L1/staking wrapper details not relevant (native POL directly). (5) No full Polygon archive state at arbitrary historical block beyond drpc pins; both dossier and fresh pins directly read and matched. (6) No transaction signed, broadcast, transferred or approved; all tests local forks.
