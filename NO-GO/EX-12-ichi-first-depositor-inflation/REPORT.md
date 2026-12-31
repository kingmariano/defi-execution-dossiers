# EX-12 — ICHI (legacy ICHIVault) — Ethereum

**Verdict:** NO-GO · **Category:** no_go
**Confidence:** HIGH · **State checked at:** 2026-12-22T00:22:35Z / block 26682321 (Ethereum, chain id 1)
**Dossier:** `extractables/conditional/EX-12-ichi-first-depositor-inflation.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

Legacy ICHI `ICHIVault` 0.7.6 code (`0x2e39d3dAbF280E51a5FB20983Ae68884E5ebAE2a`, AUSD/USDT) does lack `MIN_SHARES`, and the historical first-depositor donation attack reproduces exactly on a fork at block **20630545** (attacker deposits 1 raw AUSD, donates 20 AUSD, victim deposits 5 AUSD → **0 victim shares**, attacker withdraws 25.000001 AUSD, **+5 AUSD**). But that pin is one block before the vault's first deposit (block 20630546, tx `0xf190...`); at live block **26682321** the same vault has `totalSupply()=10,012,507,202`, ~$10,003.88 in active Uniswap V3 positions, and the old sequence gives a victim 4,927,931 shares (not 0) while the attacker loses the 20 AUSD donation.

Live exploit requires the attacker to be first/dust depositor **and** a subsequent victim deposit; no such armed vault exists in the 118 Ethereum legacy vaults or in the 311 legacy vaults scanned on Arbitrum/Celo/Linea/Mantle/Polygon (the only zero-supply vaults with assets hold uncollectable `tokensOwed` fees, not active liquidity; fork-proven withdraw returns only the new deposit). Base/BSC/other chains are partially **UNVERIFIED** due RPC/API limits, but the victim requirement remains. Expected profit now **$0**; minimum capital for the hypothetical historical-style path is ~$20.05 AUSD + gas (<$500; PoC donated 20 AUSD + dust), non-atomic and victim-gated; no loopability. **NO-GO (`no_go`)**; complete guarded broadcast package in `broadcast/`.

## 1. Dossier re-derivation against live state

- **Addresses / chain:** Ethereum mainnet, chain id 1.
  - Legacy factory `0x5a40DFaF8C1115196A1CDF529F97122030F26112`; other Ethereum legacy factories `0x8Dd50926e12BD71904bCCc6D86DFA55D42715094`, `0xEAeC81F0eD4F622D4b389672d9859166C0832b3E`.
  - Dossier vault `0x2e39d3dAbF280E51a5FB20983Ae68884E5ebAE2a` (`token0=AUSD 0x00000000eFE302BEAA2b3e6e1b18d08D69a9012a` 6 dec, `token1=USDT 0xdAC17F958D2ee523a2206206994597C13D831ec7` 6 dec, `allowToken0=true`, `allowToken1=false`, `pool=0xe56f322182834d4b9Bc7E39d4e0f2863c19D07C6`, `ichiVaultFactory=0x5a40...`, `owner=0xfF7B5E167c9877f2b9f65D19d9c8c9aa651Fe19F`, `decimals=18`, `deposit0Max=10000000000000`, `maxTotalSupply=0`).
- **Pinned blocks:**
  - Historical/dossier block **20630545** (`0xc9fd03dbf7b3a42a5f6983fb7499efc05ece710976addb58a86a55cb5a5f19ae`, timestamp `0x66cfbae3` = **2024-08-29T00:03:47Z**, basefee `0x401acf09`). Dossier fork at this block.
  - Live block **26682321** (`0xfe24644939aa54509bc70218e9d8e5c9ada95addb50dd50df2c828074f27e1e5`, timestamp `0x6b29c2cb` = **2026-12-22T00:22:35Z**, basefee `0x3b20e8b` = 62,000,779 wei).
- **Deployed code hashes (identical at blocks 20630545 and 26682321, `evidence/code_hashes.json`):**
  - Legacy factory: 4,254 B, `0x185819a2e5cfdd826090876baffd3c8d30a13a9f0fd0752813f646876e8dfd68` (verified `ICHIVaultFactory`, solc `0.7.6`, optimizer on).
  - Vault `0x2e39...`: 19,975 B, `0x6274606cfed703261cad926d44d733877e34e7fa97e8209d54b3f70e28aafd3d` (verified `ICHIVault`, solc `0.7.6`; source `evidence/ICHIVault_verified_source.sol`, 136,069 B).
  - AUSD: `0x4d91c4f4b6c82a4802d641b9f0698ff096beb3d4c4028a3b25b0d92aab2fc51e`; USDT: `0xb44fb4e949d0f78f87f79ee46428f23a2a5713ce6fc6e0beb3dda78c2ac1ea55`; pool `0xe56f...`: `0x5cb1fa405f109117e454dba7ab03128059a9e927853bd22534242f7adc9d0c4a`.
- **Exact bug path in deployed source (`ICHIVault_verified_source.sol`):**
  - `deposit(deposit0, deposit1, to)` computes `price = _fetchSpot(...)`, `twap = _fetchTwap(...)`, `deposit0PricedInToken1 = deposit0 * min(price,twap)/PRECISION`, `shares = deposit1 + deposit0PricedInToken1`, then `if (totalSupply() != 0) shares = shares * totalSupply() / (pool0PricedInToken1 + pool1)`. There is **no minimum shares / dead-shares / virtual offset**; `_mint(to, shares)` accepts `shares == 0` (no `require(shares > 0)`).
  - `withdraw(shares, to)` burns `_liquidityForShares(...) = position * shares / totalSupply()` and transfers `balanceOf(token0) * shares / totalSupply` plus proportional burned LP; no `MIN_SHARES`/zero guard on recipient.
  - Path: attacker first/dust depositor at `totalSupply=0` → deposit small amount mints 1 share; direct `token0.transfer(vault, D)` donation raises assets/share; victim deposit V mints `floor(V * S / (assets+D)) = 0` shares while V is transferred in; attacker withdraws 1 share and receives D + dust + V.
- **Historical fork re-derivation (block 20630545, `evidence/fork_historical_poc_20630545.log`):** raw state `totalSupply=0`, `getTotalAmounts=(0,0)`, pool `0xe56f...`; test `IchiInflationPoC.test_firstDepositorInflation_stealsVictimDeposit` PASS: attacker deposit(1,0) → 1 share; donation 20e6 AUSD; victim deposit(5e6,0) → **0 shares**; attacker withdraw(1) → `25,000,001` raw AUSD; attacker profit **5,000,000 raw AUSD = 5 AUSD**. Fuzz test 256/1000 runs PASS (bounded victim deposit 1e6–5e6).
- **Live state read (block 26682321, `evidence/live_state_26682321.json`):**
  - `totalSupply()=10012507202` (vs 0 at historical pin); `decimals()=18`; `allowToken0()=true`, `allowToken1()=false`; `token0=AUSD`, `token1=USDT`, `pool=0xe56f...`, `ichiVaultFactory=0x5a40...`, `owner=0xfF7B5E...`.
  - `getTotalAmounts()=(1773970130, 8229910863)` raw 6-dec units = **1,773.970130 AUSD + 8,229.910863 USDT ≈ $10,003.88**; `AUSD.balanceOf(vault)=0`, `USDT.balanceOf(vault)=0`.
  - `getBasePosition()` liquidity `19992996499720`, amounts `(1,773,970,130 AUSD, 8,222,910,476 USDT)`; `getLimitPosition()` liquidity `14,011,980,401`, amounts `(0, 7,000,387 USDT)`; `currentTick()=8`; `twapPeriod()=3600`; `hysteresis()=5e15`; `deposit0Max()=1e13`; `maxTotalSupply()=0`.
  - Factory live: `owner=0xfF7B5E167c9877f2b9f65D19d9c8c9aa651Fe19F`, `baseFee=2e17` (20%), `baseFeeSplit=9e16` (9%), `feeRecipient=0x7d65930A46f578E9251a0719E0a771A8A6E7108C`, `allVaults(104)=0x75961e4a66EdC8Dd6F3F725530E8AbDc188F8Cd8` (last of 105 legacy vaults; first creation block 13,673,136, last block 23,082,077).
  - First deposit event at block 20630546 (tx `0xf190580929a39304bf4429606dcf03ea6a9807b2aafe63de14a1ea35d1f7709e`) minted `0x7a378` = 500,600 raw shares to `0x4403b424ea406b9fbb8bf1169e8447f658cd776b` (first-deposit event log: `evidence/vault_first_deposit_logs.json`; vault creation/factory log set in `evidence/ethereum_legacy_factory_vaults.json`).
- **Live negative control (`evidence/fork_live_negative_26682321.log`):** at block 26682321, attacker (funded 30 AUSD) deposits 1e6 raw AUSD → **987,530 shares** (not 1); donates 20e6 raw; victim deposits 5e6 raw → **4,927,931 shares** (not 0); attacker withdraws 987,530 shares → `177,424` raw AUSD + `811,233` raw USDT, final attacker AUSD delta vs 30e6 initial = **-20,822,576 raw (-20.82 AUSD)** (donation lost to existing holders), victim spent 5,000,000 raw and received ~4.93 shares-value. The donation attack is neutralized at live supply: to zero a 5e6 raw victim deposit, total assets would need exceed `V*S ≈ 5.006e16 raw` (~50 billion AUSD-equivalent), impossible/uneconomic.
- **Direct zero-supply sweep check (new angle not in dossier):** across all **118 Ethereum legacy vaults** (105 from legacy factory + 5 from `0x8Dd5...` + 8 from `0xEAeC...`) at block 26682321, **9** have `totalSupply()==0`, **4** have nonzero `getTotalAmounts()`:
  - `0x4dfa8455658f4d6d2eeb91cbefb0ee94056bb3dc` (ICHI/BNT): 0.102811775 BNT (~$0.02);
  - `0x77f121590ca10bc3b781cd63e253c5ff6ff1c563` (MET/WETH): 27.88242566 MET + 0.004057413 WETH (~$14.40);
  - `0x9bfe5cd9c421f9fd0dea92ef84406eab2f19f51e` (mpDAO/WETH): 5,702.330771 mpDAO + 0.014971936 WETH (~$53.69 at reference prices);
  - `0x460d84b04f53d8e4021a514b08180d775714323d` (DEXTF/WETH): 14.45370895 DEXTF + 0.000334529 WETH (~$0.89).
  - These amounts are **uncollected `tokensOwed` fees only**, because both position liquidities are 0 in `getBasePosition()`/`getLimitPosition()`; `withdraw()` with `_liquidityForShares=0` transfers only `balanceOf(token)*shares/totalSupply` (new deposit), never `tokensOwed`; only owner `rebalance()` collects fees. Fork test `IchiZeroSupplySweepTest` at block 26682321 (`evidence/fork_zero_supply_fee_vaults_26682321.log`) deposited tiny tokens and withdrew all minted shares on all four: got back **only the deposited amount** (net 0 before gas; `out0/out1` were only the new deposit, pre-existing LP/fee amounts untouched), proving no unprivileged direct capture.
- **Difference table dossier vs live:**

| Item | Dossier claim / historical pin | Live observation @ 26682321 | Difference |
|---|---|---|---|
| Block / state | 20,630,545; `totalSupply=0`, balances 0 | 26,682,321; `totalSupply=10,012,507,202`, ~$10,003.88 in V3 positions | state changed at first deposit block 20,630,546 (2024-08-29) |
| Vault bytecode | deployed `0x2e39...` 19,975 B hash `6274606c...` | identical | code still vulnerable in theory |
| Factory code | `0x5a40...` 4,254 B | identical | unchanged; `createICHIVault` permissionless (only needs pool with observationCardinalityNext≥50) |
| Historical PoC | steals 5 AUSD from 5 AUSD victim deposit | PASS at block 20,630,545 | historical reproduces |
| Live sequence | dossier says conditional first/dust + victim | deposit(1,0) at live mints ~0 shares even without donation; 1 AUSD deposit + 20 AUSD donation + victim 5 AUSD → victim gets 4,927,931 shares; attacker loses ~20.8 AUSD | live vault no longer exploitable |
| Zero-supply siblings | dossier did not analyze direct capture | 4 Ethereum zero-supply vaults with fees (no active liquidity) → withdraw returns only deposit | no direct capture; stranded fees owner-only |
| Multichain siblings | dossier says 0.7.6 deployed on 20+ chains | scanned 311 legacy vaults on Arbitrum 66/Celo 111/Linea 24/Mantle 15/Polygon 95: zero-supply counts 0/0/1/0/5; Polygon 2 with fee-only amounts, no active liquidity; Base 59/BSC 1 enumeration partial, states UNVERIFIED (RPC 429 / API plan) | no live zero-supply active-liquidity sibling found in scanned chains |
| Dossier "requires victim" | conditional: victim deposit needed | true for new/fresh vault; additionally the PoC vault itself is now active and cannot be re-seeded | strengthens NO-GO |

## 2. Cross-chain funding and repatriation (ETH treasury)

- **Primary target: Ethereum mainnet = treasury chain (chain id 1).**
  - **ETH → chain:** none (native ETH; 0 fee, instant, no min, no bridge).
  - **Chain → ETH:** none (AUSD/USDT on Ethereum; swap via Uniswap V3 AUSD/USDT pool `0xe56f...` or USDC/USDT route, then WETH/ETH; fees ~0.01–0.05% + gas, instant; fallback CEX **UNVERIFIED**).
  - **Gas-token acquisition:** native ETH already treasury/gas; no acquisition cost/bridge.
- **Token acquisition (if a hypothetical zero-supply legacy vault existed on Ethereum):** attacker needs `EX12_DEPOSIT0` raw token0 (~1 raw AUSD) + donation `D` (~20 AUSD in PoC, minimum ~victim deposit V); all-in ~20.05 AUSD (~$20.05: 20 AUSD donation + 1 raw dust + ~$0.05 gas) at live basefee; buy AUSD on Uniswap V3 AUSD/USDT pool `0xe56f...` or mint/swap via stable route (AUSD ≈ $0.9988 at reference; fee 0.05%, instant, no min). Profit is in AUSD/USDT, swap to WETH then ETH; net after ~0.05–0.1% swap fee + gas. Live target: no victim/no zero-supply state, so no executable P&L.
- **Cross-chain siblings (if one were found):** would require ETH→chain and chain→ETH bridges; not budgeted because no live armed sibling found; base Ethereum package aborts on live target. For completeness, ETH→Arbitrum/Base/Polygon via canonical rollup bridge (~10 min, L1 gas ~$0.01–0.05) or Across/Stargate (fee ~0.05–0.2%, seconds); return via same; gas token ETH on L2s, MATIC/POL on Polygon. All marked **UNVERIFIED** for Base/BSC/other legacy states.
- **Net repatriated value (current live state):** **$0** (no victim, no zero/dust vault with active liquidity; live vault totalSupply 10,012,507,202; zero-supply fee vaults have $0 extractable).

## 3. Private mempool / front-running

- **Ethereum mainnet:** use **Flashbots Protect** `REDACTED` (preferred), **MEV Blocker** `https://rpc.mevblocker.io`, or an `eth_sendBundle` bundle to `https://relay.flashbots.net`; exact command `RPC_URL=REDACTED CONFIRM_BROADCAST=YES_BROADCAST_EX12 ./run.sh --broadcast --stage seed` (then `--stage sweep`). Package `run.sh` uses whatever `RPC_URL` you export.
- **Copycat / front-run analysis:** first-depositor donation is a race. A public seed tx (`deposit` + direct transfer donation) is visible; a searcher can front-run with its own 1-share deposit or a victim sees inflated share price and avoids depositing. The victim deposit is external orderflow and **cannot be forced or manufactured** permissionlessly; private mempool hides the seed but does not create a victim. If a victim tx is observed, a private bundle containing seed+donation before victim tx and sweep after could capture it, but bundle success requires victim's tx to be included in the same block and not revert; no live victim orderflow observed. Copycat risk is high relative to dust profit.

## 4. Flashloan feasibility

- **Atomic flashloan of donation/deposit asset (AUSD):** **impossible** for the historical path because the attacker's donation and 1 share must remain in the vault until a separate **victim deposit transaction** occurs; a flashloan must be repaid in the same transaction, and victim orderflow cannot be embedded/called by attacker. Even if a Flashbots bundle puts seed, victim, sweep in one block, each is a separate tx; a flashloan inside the seed tx cannot survive to sweep, and inside a combined tx no victim call exists.
- **Acquisition-only flashloan:** **unnecessary** (capital is dust ~25 AUSD + gas; fits $500 comfortably) and still non-atomic with respect to victim tx.
- **LP/receipt token flashloan:** n/a/impossible: ICHI vault shares are not a flashloan market; borrowing/receipt tokens cannot create a victim or span the wait.
- **Collateralized loop / non-atomic variant:** collapse; a collateralized loop needs an external borrow market for vault shares (none verified) and cannot remove victim requirement. Best non-atomic funding is own ~25 AUSD (or ~V+1 for victim deposit V) held in vault until victim arrives; if no victim, donation is lost to existing holders.
- **Exact fee math:** if one nonetheless tried Aave V3 0.05% flashloan of 20 AUSD, fee = 0.01 AUSD, but repayment in same tx is impossible because victim deposit occurs later; Balancer V2 0 fee same lock; Uni V3 pool flash same. **Verdict: impossible (victim-dependent temporal lock); capital dust if it were live.** `flashloan_feasible=false`, `flashloan_fee_usd=0`.

## 5. Minimum capital and loopability

- **Historical PoC path (conditional on zero-supply vault + victim):** attacker principal = deposit dust (1 raw AUSD) + donation D + gas. With share supply S=1 and victim deposit V, victim gets 0 shares iff `floor(V*S / (A+D)) < 1` → for S=1/A≈1 raw, need **D ≥ V** (PoC: V=5e6 raw = 5 AUSD, D=20e6 = 20 AUSD, safe). Minimum all-in capital for a 5 AUSD victim: ~5–20 AUSD + gas (~$0.05 at 0.062 gwei, ~300k gas) = **~$5–20.1, fits $500**; for larger V, capital ≈ V + gas and profit ≈ V (ROI ~100% on donation if victim appears) minus gas. **But no live zero-supply vault with active liquidity and no victim**, so executable capital is **$0**; live vault requires donation >50B AUSD to zero a 5 AUSD deposit (uneconomic).
- **Fits $500?** Yes (hypothetical ~$25), but irrelevant because of victim gate/live state. No shortfall; instead missing trigger.
- **Loopability:** **not loopable** — each successful run consumes a fresh zero/dust-supply legacy vault (factory has finite 105 Ethereum legacy vaults; new vault creation is permissionless but each needs a new victim deposit); no repeated extraction from an active vault; stop condition = victim deposit absent or supply no longer dust. `loopable=false, loops=0`.
- **Live target:** vault totalSupply 10,012,507,202 at block 26682321; no dust-seed path; minimum capital to victim-gate via donation would be ~50B AUSD, effectively impossible; loss of any donation to existing holders.

## 6. Maximum profit and siblings

- **Optimized max profit now:** **$0** (no live trigger, no zero-supply active-liquidity vault in scanned set). Historical conditional max was victim loss V = 5 AUSD ($4.99) in PoC; maximum theoretical = any victim deposit V (attacker capital D≈V, profit V) but **victim-dependent and not present**, so max current expected value $0. No live DEX exit needed (no profit asset).
- **Sibling scan table (legacy 0.7.6 families; live state at pinned blocks):**

| Chain | Block | Legacy factories scanned | Vaults enumerated | Zero-supply vaults | Zero-supply with assets | Extractable now | Status / evidence |
|---|---:|---:|---:|---:|---|---:|---|
| Ethereum | 26682321 | 3 (`0x5a40`, `0x8Dd5`, `0xEAeC`) | 118 | 9 | 4 (all tokensOwed fees; liquidity 0): `0x4dfa...` ~$0.02 BNT, `0x77f1...` ~$14.40 MET/WETH, `0x9bfe...` ~$53.69 mpDAO/WETH, `0x460d...` ~$0.89 DEXTF/WETH | **$0** (owner-only fee collection; fork-proven withdraw returns only deposit) | `ethereum_all_legacy_vaults_state_26682321.json`, `fork_zero_supply_fee_vaults_26682321.log` |
| Arbitrum | 535514941 | 4 | 66 | 0 | 0 | $0 | Etherscan V2 logs + public RPC state |
| Celo | 85998978 | 2 | 111 | 0 | 0 | $0 | Etherscan V2 logs + public RPC state |
| Linea | 32957172 | 4 | 24 | 1 | 0 | $0 | Etherscan V2 logs + public RPC state |
| Mantle | 104884716 | 2 | 15 | 0 | 0 | $0 | Etherscan V2 logs + public RPC state |
| Polygon | 99462815 | 2 | 95 | 5 | 2 (tokensOwed fees only, liquidity 0): `0xf3feb1...` ~$10.80 USDC/CASH, `0xd4e96e...` ~$0.27 LINK/WETH | **$0** (owner-only fees; same code path; no active liquidity) | Etherscan V2 logs + public RPC state, base/limit liquidity 0 |
| Base | 73547143 (RPC sampled) | 3 legacy | 59 from `allVaults` getter (partial/continuous) | UNVERIFIED | UNVERIFIED | **UNVERIFIED** | RPC eth_call/eth_getLogs rate-limited HTTP 429; Etherscan V2 free API not supported for Base; exact blocker in `sibling_scan.json` |
| BSC | 140737985 (RPC sampled) | 2 legacy | 1 from `allVaults` getter | UNVERIFIED | UNVERIFIED | **UNVERIFIED** | BSC public RPC range/limit exceeded + API plan; exact blocker in `sibling_scan.json` |
| Blast, Fantom, Flare, Fuse, Hedera, Kava, Mode, opBNB, Polygon zkEVM, Nibiru, RSK, Scroll, Sonic, Taiko, Zircuit, Hemi, zkSync Era, Evmos, EON, Skale Europa | — | legacy 0.7.6 factories listed in `addresses/ichi.json` | not fully enumerated | UNVERIFIED | UNVERIFIED | **UNVERIFIED** | Etherscan V2 free API chain unsupported/missing chainid or dead RPC; no evidence of live armed vault, but not proven clean |
| Newer Algebra Integral 0.8.20 families | — | 16 factories per adapter config | not re-enumerated | n/a | n/a | **not affected by this bug** (dossier source verification: `MIN_SHARES=1000` and minimum remaining shares; not re-fetched this pass) | Dossier claim; not relied on for verdict |
| Dossier vault `0x2e39...` | 26682321 | 1 | 1 | 0 (supply 10,012,507,202) | active ~$10,003.88 | **$0** | live negative control |

- **Caps:** victim requirement (no permissionless trigger); live vault active; zero-supply fee amounts are owner-only `tokensOwed`; multichain scan incomplete for Base/BSC and long-tail chains due RPC/API limits (UNVERIFIED, exact blockers above). No bridge/legal cap relevant at $0.
- **Overlap check:** grep found no other EX dossier covering ICHI/ICHIVault (only incidental substring match in EX-27); nearest first-depositor dossiers are EX-07 Chamber (Optimism), EX-29 Infinite Trading (Base), EX-52 Bunni v1 (multi-chain), EX-74 Firebird (Polygon) — distinct protocols, no duplicate. Dossier's secondary BailSec Issue_07 (spot/TWAP divergence in legacy 0.7.6) was **not** fork-tested here; remains an unverified follow-up, not used for this verdict.

## 7. Timing, locks and maturity

- **Gate:** (1) attacker must be first depositor or act while `totalSupply()` is dust/very small; (2) a **victim** must deposit before attacker withdraws. No live vault satisfies (1) with active liquidity; historical vault first deposit happened at block **20630546** (2024-08-29T00:03:47Z) so its gate is permanently gone; future legacy vaults can be created permissionlessly via factory `createICHIVault` (needs an existing Uniswap V3 pool with observationCardinalityNext ≥50) but (2) remains external victim orderflow — cannot be manufactured or forced.
- **Locks >24h:** none for the attack itself (deposit/donation/withdraw can be in successive blocks; no cooldown in legacy ICHIVault). Donation D is locked in the vault until sweep; if no victim ever deposits, attacker can withdraw own shares only if supply=1 and recover own D (net gas loss) — actually if attacker is sole shareholder, withdraw returns D+deposit (recovers own capital minus gas); if victim did deposit, sweep captures D+V. No maturity date; **maturity_days=0**, `maturity_date=""`.
- **Dated calendar:** live state **2026-12-22T00:22:35Z**: no armed gate; cannot schedule victim. If a fresh zero-supply legacy vault existed: **T0** seed deposit+donation; **T1 unknown** victim deposit; **T1 + next block** sweep withdraw (same block/next block, private bundle if watching victim mempool); **T1 + minutes** swap AUSD/USDT→WETH→ETH on Ethereum (no bridge). No future dated event can be relied upon.

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract: legacy vault code lacks MIN_SHARES (bug real) but live vault state changed; factory-created new vault may be different/paused? | H (bug existence) / L (live exploit) | M | Check `totalSupply()`/liquidity live before any seed; package preflight aborts if supply >1 raw; fork tests | No live target; new vault needs victim; donation recovery gas loss |
| Smart contract: owner-only `rebalance`/fees; victim deposit rounding/zero-shares check; token behavior (AUSD/USDT 6-dec, non-standard USDT) | M | M | One-sided token0 only; exact deployed code checks; test on fork; USDT not accepted on target vault | If victim uses different token/allow list, no capture; USDT transfer semantics if other vaults |
| Market: AUSD/USDT depeg, stablecoin fee/liquidity, exit swap | L | L–M | Post-sweep immediate stable swap; AUSD ≈ $0.9988, USDT par; small size | Depeg could reduce $5 victim value; negligible at current $0 |
| Execution: gas/RPC/revert, first-deposit race lost, nonce/key | M | M | Private mempool, dry-run default, guarded run.sh, chain-id key env only | Front-run/SEV; donation lost if victim never deposits; gas loss |
| MEV/front-running: copycat front-runs seed or victim avoids inflated price | H | H (relative to dust profit) | Private Flashbots/MEV Blocker; bundle if monitoring victim mempool | Cannot force victim; private does not create demand; high race risk |
| Bridge: none on Ethereum; cross-chain siblings would need bridge | L | L | Primary target Ethereum; no bridge in package | Other-chain unverified states; bridge risk not priced |
| Regulatory/legal: stablecoin/vault token jurisdiction, sanctions | L | L–M | Public DEX, no KYC; small size; user confirms jurisdiction | Not legal advice; stablecoin issuer freeze/blacklist could affect AUSD/USDT |
| Counterparty: vault factory/owner `0xfF7B...`, Uniswap V3 pool dependency, off-chain victim behavior | M | H (victim never acts) | Public code; permissionless deposit/withdraw; no off-chain keeper needed for historical path | **Victim will not act** — decisive NO-GO blocker; owner can rebalance/collect fees, but cannot enable attack |
- **Worst-case loss:** live target: none if preflight aborts (gas/read only $0). Hypothetical seed: donation D (~5–20 AUSD) + deposit dust + gas; if no victim, attacker is sole shareholder and can withdraw own D+deposit back (gas ~$0.05 loss); if holding shares alongside other holders or victim doesn't deposit before others, donation can accrue to existing holders (loss up to full D + gas). No leverage/bridge loss.

## 9. Execution package

- **Files:** `broadcast/README.md`, `broadcast/run.sh`, `broadcast/submit.sh`, `broadcast/script/Ex12Ichi.s.sol`, `broadcast/test/Ex12Fork.t.sol`, `broadcast/foundry.toml`, `broadcast/unsigned_tx.json`, vendored `broadcast/lib/forge-std/` (not in verdict files).
- **Commands (env names only):**
  - Live dry-run/preflight (expected abort): `cd broadcast && export RPC_URL="https://ethereum-rpc.publicnode.com" && ./run.sh --dry-run --stage seed` → exits 1 with `ABORT: vault totalSupply=10012507202 > EX12_MAX_SEED_SUPPLY=1; first-depositor/dust condition is absent (live vault is NO-GO)`.
  - Fork sim (historical + guard, archive RPC needed): `./run.sh --fork-sim` (runs `FORK_URL=$RPC_URL forge test --match-contract Ex12ForkTest -vv`; both tests PASS).
  - Broadcast (only if genuine zero-supply vault): `export RPC_URL=REDACTED; export PRIVATE_KEY=...; export CONFIRM_BROADCAST=YES_BROADCAST_EX12; export EX12_VAULT=0x...; ./run.sh --broadcast --stage seed` then after victim deposit `./run.sh --broadcast --stage sweep`.
  - `./submit.sh --stage seed|sweep` requires `CONFIRM_BROADCAST=YES_BROADCAST_EX12`.
- **Env vars:** `RPC_URL`, `PRIVATE_KEY`, `CONFIRM_BROADCAST`, `EX12_STAGE` (`seed|sweep`), `EX12_VAULT`, `EX12_DEPOSIT0` (default 1 raw), `EX12_DONATION` (default 20,000,000 raw), `EX12_MAX_SEED_SUPPLY` (default 1 raw), `FORK_URL` (test only). No keys/secrets in files.
- **Preflight checks:** chain-id 1; seed stage `totalSupply() <= EX12_MAX_SEED_SUPPLY` (default 1 raw); `allowToken0()==true`; nonzero tokens; deposit0>0 and <deposit0Max; zero-share guard in script; sweep requires sender shares>0 and withdraw succeeds; broadcast requires sender token0 balance ≥ deposit0+donation (seed) or nonzero shares (sweep). **Abort conditions** in README: live vault fails seed guard; any nonzero supply vault fails; no victim deposit means donation is not recoverable as profit (abort/sweep only own share).
- **Expected output:** live dry-run prints preflight then abort line above (exit 1); fork sim prints `EX12 historical victim shares 0`, `EX12 historical attacker profit raw AUSD 5000000`, `EX12 live totalSupply 10012507202` and PASS; broadcast forge dry-run would log seed shares/donation or sweep out0/out1 (no tx without gate).
- **Simulation/fork evidence:** `evidence/broadcast_dryrun_preflight.log`, `evidence/broadcast_forksim.log`, `evidence/fork_historical_poc_20630545.log`, `evidence/fork_live_negative_26682321.log`, `evidence/fork_zero_supply_fee_vaults_26682321.log`.
- **Private-mempool submission:** `RPC_URL=REDACTED CONFIRM_BROADCAST=YES_BROADCAST_EX12 PRIVATE_KEY=... ./run.sh --broadcast --stage seed` (alt `https://rpc.mevblocker.io`; bundle via `eth_sendBundle` to `https://relay.flashbots.net` if racing a victim).
- **Rollback/exit plan:** if seed lands and no victim: withdraw own 1 share (recovers own donation+deposit if sole holder; net gas loss) or hold; if donation landed without shares, cannot recover except by acquiring/owning remaining shares (none if supply still 0? donation sits in vault; a later first deposit would capture it—do not send donation without successful deposit); if victim deposits after seed, sweep immediately privately; if sweep fails, shares remain and can be withdrawn later; if using fresh vault that gets other deposits, any donation may be diluted/accrue to prior holders. Live default vault: no tx possible; preflight abort.

## 10. Verdict and reasoning

- **NO-GO · category `no_go` · confidence HIGH.**
- **Decisive numbers:** historical PoC PASS at block 20630545 (0 victim shares, attacker +5,000,000 raw = 5 AUSD); live block 26682321 `totalSupply=10,012,507,202`, ~$10,003.88 active positions; live sequence gives victim 4,927,931 shares and attacker -20.82 AUSD; 4 Ethereum + 2 Polygon zero-supply vaults with assets are fee-only (`tokensOwed`) with zero active liquidity and unprivileged withdraw returns only new deposit (net 0 before gas); 311 legacy vaults scanned across Arbitrum/Celo/Linea/Mantle/Polygon have no zero-supply active-liquidity target; Base/BSC/other chains state scan UNVERIFIED but no trigger found; expected profit now **$0**.
- **Single blocking fact:** the exploit requires being first/dust depositor of an empty legacy vault **and** a subsequent victim deposit; the dossier vault is now active (first deposit 2024-08-29), and no live zero-supply legacy vault with active liquidity exists in the fully scanned set — the victim will not act, and the first-depositor condition is absent/unmanufacturable without a victim.
- **What would change the verdict:** a legacy 0.7.6 `ICHIVault` on Ethereum or another chain with `totalSupply()==0` (or dust) **and** nonzero active LP/token assets (direct capture via first deposit+withdraw — would be `executable_within_budget` after fork proof); or a fresh/dust legacy vault with observed victim deposit orderflow where attacker can win the first-deposit race in the same bundle (still conditional/victim-gated; would need live victim); or owner accidentally donating/emptying supply while leaving liquidity. Base/BSC/other-chain state scan completion could reveal such a vault, but none claimed here.
- **Residual caveats for parent:** (a) `sibling_scan` is UNVERIFIED for Base (59 enumerated), BSC (1 enumerated), and long-tail chains (Blast/Fantom/etc.) due RPC 429/API plan limits; (b) newer Algebra 0.8.20 MIN_SHARES protection is taken from dossier source check, not re-fetched; (c) dossier secondary BailSec Issue_07 (spot/TWAP divergence) was not fork-tested; (d) zero-supply fee amounts on Ethereum (~$53.69 mpDAO/WETH max at reference prices) are real but owner-only (would require `rebalance` onlyOwner), not unprivileged extractable; (e) test contract address used in our local fork tests had pre-existing WETH on mainnet, accounted for in EX-11 fork test; EX-12 tests use test funding only (`vm.prank` pool) with no real balance delta relied on beyond assertions.

## 11. Evidence index

- `evidence/block_20630545.json`, `evidence/block_26682321.json` — raw block headers (historical/live pins).
- `evidence/live_state_26682321.json`, `evidence/historical_state_20630545.json` — raw `eth_call` vault/factory/token reads.
- `evidence/code_hashes.json` — code sizes/keccak at both blocks; `evidence/ICHIVault_verified_source.sol`, `evidence/ICHIVaultFactory_verified_source.sol`, `evidence/source_meta_*.json` — verified sources/meta; `evidence/vault_first_deposit_logs.json` — first-deposit tx/event at block 20630546.
- `evidence/fork_historical_poc_20630545.log` — historical 3-test PoC PASS; `evidence/fork_live_negative_26682321.log` — live donation/victim negative control; `evidence/fork_zero_supply_fee_vaults_26682321.log` — four zero-supply fee vaults sweep negative control (only deposit returned).
- `evidence/ethereum_legacy_factory_vaults.json`, `evidence/ethereum_all_legacy_vaults_state_26682321.json`, `evidence/sibling_scan.json` — Ethereum 118-vault state + multichain scan summary/blockers.
- `evidence/broadcast_dryrun_preflight.log`, `evidence/broadcast_forksim.log` — package guard/fork verification logs.
- **UNVERIFIED:** Base/BSC/long-tail legacy vault state scan (exact blockers: RPC HTTP 429 / block-log range limit, Etherscan V2 free API plan restriction); newer Algebra 0.8.20 source protection (dossier claim not re-fetched); BailSec Issue_07 spot/TWAP secondary path (no fork PoC run); owner rebalance/upgrade status beyond public owner address.
