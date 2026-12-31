# EX-169 — Factor V1 VaultGenesis user-supplied OpenOcean valuation / repeated atomic share-inflation loop — Arbitrum One

**Verdict:** GO · **Category:** executable_within_budget
**Confidence:** HIGH · **State checked at:** 2026-12-24T21:22:22Z / pinned block **536398887** (hash `0x5b6042c5a68652f257b5704d9cd7f7aa5df7328d18aab5f87819c3714fdbecaa`)
**Dossier:** `extractables/executable_now/EX-169-factor-v1-vaultgenesis-swap-valuation.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

- **Bug live and unchanged:** `VaultGenesis.deposit()` values each pre-existing vault asset using the attacker-supplied OpenOcean swap output (`underlyingAssetPrice = swapAmount * 10^dec / amountOut`) and never validates `flags`/`srcReceiver`. With `flags=2`, OpenOcean `_claim` returns the attacker's USDC.e deposit to the attacker while the attacker's `makeCalls` injects cap tokens into the vault; the denominator collapses and the deposit mints nearly all shares. `withdraw()` uses the same unchecked `flags=2`/`srcReceiver` path to pull the vault's assets directly to the attacker.
- **Re-derived live state at fresh pin 536398887** (and 536386975): ARDI vault `0xe5cD…78b4`, `totalSupply = 2,184.905050771079651372`, pre-existing assets exactly `[1.036699294848924444 GMX, 41.947753274872697043 DPX, 37.336525957532661520 VELA, 1.107837571750582263 GNS]` (order GMX, DPX, VELA, GNS; 25% ratios each), `started=true`, `paused=false`, `whitelist=false`, depositFee 0, withdrawFee 30 bps. Proxy/impl/OpenOcean codehashes match the dossier; no state change since dossier pin 536111000.
- **Loopability discovered (dossier missed it):** repeating the deposit/withdraw with re-sized caps across **3 atomic rounds inside one flashloan** extracts **0.003746724329053629 ETH ($5.7526 gross on Arbitrum; fork-tested end-to-end, including all flashloan fees and DEX swaps)**. The dossier's single-round caps at live VELA price actually realize only ~$3.83 because VELA is $0.000742/VELA, not ~$0.
- **All-in economics:** minus Arbitrum gas (~$0.166), Across funding fee ($0.0069), Across return fee ($0.0307), and Ethereum L1 deposit gas (~$0.0204), **expected net now = $5.5282**. Minimum starting capital from the Ethereum treasury = **0.0005 ETH funding + ~$0.020 L1 gas = $0.79**, inside the $500 budget. No role, victim action, lock, or maturity gate.
- **Flashloan proof:** fully fork-executed at pin 536398887 with live lenders: Balancer V2 Vault (0 fee) for GMX 36.0876, DPX 260,000, USDC.e 10,001, WETH 0.005; Uniswap V3 GNS/WETH pool `0xc91b…` for 240.928 GNS (0.3% = 0.722784 GNS); Uniswap V3 VELA/WETH pool `0x0ce5…` for 20,704 VELA (0.3% = 62.112 VELA); total flash fee **$0.16361**. Locked-pool constraints respected (pre-buy GNS/Vela buffers before pool flash locks; deficits bought on Camelot V2/Sushi pairs).

## 1. Dossier re-derivation against live state

- **Contract / code (independent live reads in `evidence/live_state_raw.json`, `evidence/live_state_fresh_latest_arb1.json`, `evidence/providers_live_pin.json`):**
  - ARDI proxy `0xe5cD0D83AFDdF3e3696861dF9DeBBb417C7378b4`: runtime 2112 B, keccak `0x6bec2bf64f7e824109f6ed55f77dd7665801d6195e461666ad6a5342a9f6daf5`; EIP-1967 impl slot `0x3608…2bbc` = `0x707457F90a8582E0A9C15C4557cBB399aD3A993B` (16316 B, keccak `0x4939bcd13d1625f44478b7b6bdf64220945c7f9be20a3b9044ccb18bbf41a685`). OpenOcean proxy `0x6352…4e64` keccak `0xa297a4542b496fa39192ac67b678743a1a2fd816c1a4d89c014cefe1a119fb05`, impl `0x94E8…67Eb` 14472 B.
  - Verified source fetched from Etherscan for impl `0x707457…` (`evidence/VaultGenesis_707457.sol`, raw `evidence/etherscan_impl_707457.json`); `deposit` lines 160-221 and `_swapOpenOcean` lines 368-416 confirm the exact unchecked fields.
- **Bug path in deployed code:** `deposit` transfers `amount` USDC.e from caller, fees 0, loops 4 assets; `swapAmount = amount * 2500 / 10000`; calls `_swapOpenOcean(USDC.e, asset_i, swapAmount, data[i])`; `_swapOpenOcean` checks only `tokenIn == desc.srcToken`, `tokenOut == desc.dstToken`, `amount == desc.amount`, `address(this) == desc.dstReceiver`, and does **not** check `desc.flags` or `desc.srcReceiver`. With `flags=2 (_SHOULD_CLAIM)` OpenOcean `_claim` transfers `swapAmount` of USDC.e from the vault to arbitrary `srcReceiver`; attacker's `makeCalls` transfers cap tokens into the vault. `amountOut = cap_i`; `underlyingAssetPrice = swapAmount * 10^18 / cap_i`; denominator `T = Σ floor(B_i * price / 10^18)` collapses; `outShares = netAmount * totalSupply / T`. `withdraw` repeats `_swapOpenOcean(asset_i, USDC.e, swapAmount_i, data[i])`; with `flags=2`, `srcReceiver=attacker`, OpenOcean `_claim` transfers the vault's proportional asset balance directly to the attacker, while attacker sends 1 wei USDC.e per leg (`netAmount=4 wei`, withdraw fee rounds to 0).
- **Live vault state (pin 536398887):** `vaultStarted()=true`, `paused()=false`, `whitelistEnabled()=false`, `depositFee()=0`, `withdrawFee()=30`, `totalSupply()=2184905050771079651372`, `underlyingAssetsBalance()=[1036699294848924444, 41947753274872697043, 37336525957532661520, 1107837571750582263]` (raw call in evidence). Denominations: GMX/GNS/DPX/VELA 18 decimals; denominator USDC.e 6 decimals. Live validation range checked 536386975 and 536398887: identical; no events changed state between dossier pin 536111000 and fresh pin (block headers/logs in `evidence/`; state logs absent).
- **Live prices / values:** GMX $6.8172 (DefiLlama) / effective exit $6.782/GMX (UniV3 native USDC quote); GNS $0.1564 DefiLlama / DEX $0.1626; DPX $2.747e-6 (Sushi pool); VELA $0.000742 (Camelot V2 pool; UniV3 quote lower due thin depth); ETH $1535.35878 (WETH→native USDC quotes); USDC.e≈$1. ARDI total live value **$7.23885** = GMX $7.0300 + GNS $0.1801 + VELA $0.0277 + DPX $0.000115.
- **Dossier differences (all reconciled):**

| Item | Dossier (pin 536111000) | Live observation (pin 536398887) | Difference / assessment |
|---|---:|---:|---|
| Pin block | 536111000 | 536386975 / 536398887 | +275,887 blocks; state identical (supply + 4 balances exact) |
| Code hashes/impl | `0x6bec…`, impl `0x707457…` | exact same | unchanged, no upgrade/pause |
| ARDI supply / assets | 2184.905050771079651372 / GMX 1.036699294848924444, DPX 41.947753274872697043, VELA 37.336525957532661520, GNS 1.107837571750582263 | identical raw | unchanged |
| VELA valuation | ~$0.00000003 (37 VELA ~$0) | $0.000742/VELA; 37.34 VELA = $0.0277; cap 18,670 VELA = $13.85 | dossier mispriced VELA ~25,000×; its PoC cap costs ~$13.85 |
| Dossier single-round PoC net | gross $4.52 / net ~$4.3–4.4 | exact fork with dossier caps at live prices: GMX +$4.652, GNS −$0.158, VELA −$0.664, DPX −$0.001 = **$3.829 gross** (~$3.75 net) | dossier overstated single-round by ~$0.7; missed loopability |
| Other live vaults | dust <$0.2 total | 0x4dfa holds 677.17 RDNT ($0.1897)+121.57 LODE ($0.0059)+92.93 TND ($0.0021)= $0.1977; others ~$0.016; total $0.213 | dossier slightly understated (still dust, net-negative) |
| Flashloan fee | ~$0.024 on ~$48 caps | 3-round hybrid: Balancer fee 0; UniV3 GNS fee 0.722784 GNS + VELA 62.112 VELA = **$0.16361** | dossier understated |
| Gas | 2,875,553 @ 0.02 gwei = ~$0.087 | deploy estimate 2,442,343 gas + attack ~2,850,746 gas + Arb bridge deposit ~120k; ~5.41M gas @ ~20.02M wei = **~0.000108 ETH (~$0.166)** | realistic package includes deploy+attack+bridge |
| Strategy | single deposit/withdraw | **3 repeated rounds inside one atomic flashloan** net $5.5282 after all costs | GO; loopability and live-price re-derivation change verdict |

- **State reachability:** `started=true`, `paused=false`, `whitelist=false`; all 4 assets present, OpenOcean router live; deposit/withdraw can be called by any unprivileged address. No role/admin action needed. Owner/manager is EOA `0x504cFDb57231b29AA4f4f823B8849d975873aa36` (can pause/upgrade/fix; preflight checks state/codehash before broadcast).

## 2. Cross-chain funding and repatriation (ETH treasury)

- **ETH → Arbitrum gas funding:** **Across V3 SpokePool** `0x5c7BCd6E7De5423a257D81B442095A1a6ced35C5` (Ethereum) deposits native ETH, relayed to destination SpokePool `0xe35e9842fceaCA96570B734083f4a58e8F7C5f2A` (Arbitrum). Live quote (`evidence/bridge_quotes_across_final.json`, 2026-12-24): send **0.0005 ETH** → **0.000495505526715790 ETH** on Arbitrum; total relay fee `4,494,473,284,210 wei` = **$0.00690**; estimated fill **2 s**; `minDeposit 0.000323859367308340 ETH`; `isAmountTooLow=false`. Deposit contract on Ethereum: `0x5c7BCd6E7De5423a257D81B442095A1a6ced35C5`; destination contract on Arbitrum: `0xe35e9842fceaCA96570B734083f4a58e8F7C5f2A`; asset native ETH (0x0).
- **Fallback funding:** Relay quote `0x4cd00e387622c35bddb9b4c962c136462338bc31` (Ethereum) for 0.005 ETH → 0.0049839972 ETH, fee $0.024745 (~0.32%), estimated ~2 s; canonical Arbitrum Delayed Inbox `0x4Dbd4fc535Ac27206064B68FfCf827b0A60BAb3f` (~10 min, gas only on L1); CEX (Binance ETH Arbitrum withdrawal).
- **Arbitrum → ETH repatriation:** The exploit contract unwraps all WETH profit to native ETH and sends ETH to caller. Across V3 SpokePool `0xe35e9842fceaCA96570B734083f4a58e8F7C5f2A` (Arbitrum) → `0x5c7BCd6E7De5423a257D81B442095A1a6ced35C5` (Ethereum). Live quote for ~0.00413 ETH: fee `20,010,621,741,660 wei` = **$0.03073**, estimated fill **6 s**, `minDeposit 0.000323859367308340 ETH`, output **0.004113849192247759 ETH**. Fallback: Relay (fee ~$0.0296, ~4 s), keep WETH/ETH on Arbitrum, CEX ETH withdrawal, canonical 7-day Outbox.
- **Gas-token acquisition:** Arbitrum native gas token is ETH; both funding and profit are native ETH, so no swap needed for gas. WETH profit unwrapped to ETH in `FactorLoop.attack()` via `IWETH.withdraw`.
- **Net repatriated value after all costs:** gross fork ETH profit 0.003746724329053629 ETH = **$5.75257**; Arbitrum gas 5,412,? gas × ~20.02M wei = ~0.00010837 ETH = **$0.16638**; Ethereum L1 funding tx gas estimate 180k × 73,708,539 wei = 0.0000132675 ETH = **$0.02037**; Across forward fee $0.00690; Across return fee $0.03073. **Net gain to Ethereum treasury = 0.0036057344 ETH = $5.52820** (all inputs in `evidence/calculations.json`). Minimum starting capital = 0.0005 ETH ($0.7677) + L1 funding gas ($0.0204) = **$0.7881**, far below $500.

## 3. Private mempool / front-running

- **Arbitrum One has no public mempool.** Transactions are submitted to the centralized FIFO Arbitrum sequencer; they are not gossip-broadcast to a public mempool prior to inclusion. Flashbots Protect and MEV Blocker do not serve Arbitrum One. Private options: your own/private Arbitrum RPC, bloXroute Protect for Arbitrum if subscribed (`PRIVATE_RPC_URL`), or the direct sequencer raw-tx endpoint `https://arb1-sequencer.arbitrum.io/rpc` (tested: accepts raw-tx methods only, `eth_chainId` unavailable; use `cast publish --rpc-url … <signed_raw_tx>` after local signing). Standard `RPC_URL` submission already goes to the sequencer, not a public mempool.
- **Submission command (guarded):** `./run.sh --dry-run 536398887`; broadcast: `CONFIRM_BROADCAST=YES PRIVATE_KEY=... PRIVATE_RPC_URL=... ./run.sh --broadcast` (key only from env). Foundry script deploys `FactorLoop` then calls `attack()` from the same owner; transaction order is deploy then attack.
- **Copycat/front-run analysis:** `FactorLoop.attack()` is `require(msg.sender == owner)`, so no third party can call our deployed contract's `attack()` and steal output. A sophisticated copycat seeing the deployment could copy bytecode and deploy its own exploit (hardcoded caps are visible in bytecode), but with no public Arbitrum mempool it only sees the deployment after inclusion; racing the following `attack()` requires observing the chain and landing a competing deployment + attack first. Mitigations: owner-only, deploy and attack back-to-back through a private RPC/sequencer, low absolute extraction (~$5.5), preflight exact state. Residual copycat risk is low but nonzero; worst-case loss is gas/funding, not principal.

## 4. Flashloan feasibility

All hypotheses were tested against live state and the selected route was fork-executed end-to-end at pin 536398887 (`evidence/fork_realistic_loop_final.log`, source `evidence/FactorLoopReal.t.sol`):

| Hypothesis | Provider / asset / amount | Live liquidity / fee | Result / proof |
|---|---|---|---|
| **1. Atomic flashloan of required assets** | **Chosen:** Balancer V2 Vault `0xBA12…f2C8` (GMX 36.0876, DPX 260,000, USDC.e 10,001, WETH 0.005; fee **0**) + UniV3 GNS/WETH pool `0xc91b…` (240.928 GNS; 0.3% fee = 0.722784 GNS) + UniV3 VELA/WETH pool `0x0ce5…` (20,704 VELA; 0.3% fee = 62.112 VELA). Total fee **$0.16361**. | Balancer balances at pin: GMX 411.0045, DPX 260,807.78, USDC.e 122,321.88, WETH 107.2448; GNS pool 102,036.02 GNS; VELA pool 26,339.52 VELA. All ≥ borrowed amounts (DPX uses 99.69% of Vault balance; VELA uses 78.6% of pool). | **Feasible (fork-tested).** `FactorLoop.attack()` borrows/repays all tokens atomically in one transaction, executes 3 vault rounds, buys deficits, swaps leftovers, repays all lenders; `eth_profit=3746724329053629 wei`, zero residual token balances; owner-only negative control passes. |
| **2. Acquisition-only flashloan** | Balancer Vault USDC.e 122,321.88 available fee 0; could borrow ~$300 cap value × 3 rounds and buy GMX/GNS/VELA/DPX on DEX, sell outputs, repay USDC.e. | Deep GMX/GNS pools, VELA Camelot $506, DPX Sushi $147; buy+sell round trip incurs 0.3–1.3% DEX fees + price impact (~$1+ on round-0 $300 caps). | **Feasible but not optimal**; direct multi-token flashloan avoids ~$0.5 DEX round-trip cost. Not used. |
| **3. LP / receipt / PT token flashloan** | VaultGenesis ARDI share token is minted/burned inside deposit/withdraw; no external ERC20 market or lending/PT wrapper exists for ARDI/other vault shares; no flash lender for the share token. | No verified lender/market for ARDI shares or vault position tokens. | **Not applicable / infeasible**; the attack mints its own shares in the same tx; no share flashloan needed or possible. |
| **4. Flashloan + collateralized loop** | No debt/collateral loop required. Atomic cap flashloan + 3 repeated deposit/withdraw rounds is the loop; no recursive lending market. | Round caps: $300 notional r0, ~$40 r1, ~$10 r2; all repaid same tx. | **Feasible and used** (3 recorded rounds; cumulative gross token value ~$5.91 → $5.75 realized WETH/ETH after flash fees/DEX swaps). |
| **5. Cross-chain / non-atomic variant** | Not needed; exploit is a single Arbitrum transaction. ETH→Arbitrum funding only supplies ~$0.16 gas; profit is bridged back after execution. | Across funding ~2 s, return ~6 s. | **Atomic route chosen**; cross-chain only for treasury funding/repatriation. |

**Final determination:** **feasible** — provider set above, exact fee **$0.16361**, atomic repayment proven on fork; `flashloan_feasible=true`.

## 5. Minimum capital and loopability

- **All-in minimum capital:** Principal = **$0** (all cap tokens, USDC.e D=10,000 and WETH buffers are flashloaned; zero Balancer fee). Working capital needed only for gas + bridge: fund 0.0005 ETH via Across ($0.7677) + Ethereum L1 funding gas ~$0.0204 = **$0.7881** starting capital; Arbitrum gas (~$0.166) comes out of the funded ETH; leftover ETH plus profit returns via Across. **Fits $500 budget** (~$499.21 headroom).
- **At $500 budget:** sizing is not capital-constrained; binding constraints are live flash liquidity: VELA UniV3 pool holds 26,339 VELA (borrow 20,704 in round 0; 78.6%), Balancer DPX holds 260,807.78 (borrow 260,000 = 99.69%; round 1/2 caps 240k/220k use the same borrowed balance), GNS pool 102,036 GNS (borrow 240.928), GMX Vault 411.004 GMX (borrow 36.0876).
- **Loopability:** **yes**, 3 rounds in one atomic transaction (same flashloan, same vault):
  - Round 0 gross token-value delta ~**$4.552**; Round 1 ~**$1.040**; Round 2 ~**$0.322** (exact token deltas in `evidence/calculations.json` / integer simulation; realized net after flash fees/DEX swaps $5.7526 gross ETH).
  - Profit per loop decays because each round leaves residual vault value (`totalSupply` stays 2,184.905050771079651372): after 3 rounds residual vault value ≈ **$1.3245** (GMX 0.09217, DPX 26,335, VELA 366.25, GNS 2.185; exact raw in evidence), vs starting $7.2389.
  - Binding constraint: residual dilution + gas/fees; a 4th round has gross marginal value ~$0.05–0.09, which is below gas + flash fee (~$0.09), so the stop condition is **stop after 3 rounds**. Total theoretical infinite-round ceiling before fees/gas ≈ $5.998; realized optimal 3-round net after all costs **$5.5282**.

## 6. Maximum profit and siblings

- **Live total vault value:** GMX 1.036699294848924444 × $6.782 = $7.0309; GNS 1.107837571750582263 × $0.1626 = $0.1801; VELA 37.336525957532661520 × $0.000742 = $0.0277; DPX 41.947753274872697043 × $2.747e-6 = $0.000115; **V = $7.23885**.
- **Optimized max:** single-round max = V − K² where K = Σ sqrt(r_i V_i) = 1.62656, K² = $2.6457 → $4.593 (matches first-round ~$4.55 after P/DEX rounding); repeated rounds with caps and finite liquidity realize **$5.7526 gross ETH**, **$5.5282 net USD** after gas/bridge. `max_profit_usd = 5.5282` (theoretical infinite loop ceiling ~$5.998 gross before fees/gas; extra rounds are not economical after costs). Cap-token acquisition cost is not deducted separately because caps are flashloaned and repaid; DEX shortfall buys and leftover sells are inside the fork profit.
- **Sibling/duplicate table** (`evidence/prices_and_siblings.json`, all 14 proxies read live at pin):

| Target | Chain | Address | TVL / live value | Est. extractable (net) | Status / evidence |
|---|---|---|---:|---:|---|
| ARDI (target) | Arbitrum | `0xe5cD0D83AFDdF3e3696861dF9DeBBb417C7378b4` | $7.23885 (GMX/GNS/VELA/DPX) | **$5.5282** realized after all costs | live, bug active; fork-tested 3-round loop |
| ARBLX 0x4dfa | Arbitrum | `0x4dfac5dfe92b79cd56614743d29be17f0824f5a6` | $0.1977 (677.17 RDNT, 121.57 LODE, 92.93 TND) | single-round ceiling $0.061; net negative after gas; LODE/TND pools <$10 | live dust; not a separate actionable target |
| ARBDX 0x69d2 | Arbitrum | `0x69d2ead28210ef7ed10c43a8aa86e0e756f06a27` | $0.01246 (mostly 0.00177 GMX) | <$0.01 | live dust |
| RNDTX 0x95c | Arbitrum | `0x95c34a4effc5eef480c65e2865c63ee28f2f9c7e` | $0.00365 | <$0.003 | live dust |
| ARBLX 0xb4d | Arbitrum | `0xb4d19ce1e6c0bfb2c36091531a577794c9ebf4f5` | <$0.000001 | $0 | live dust |
| ARBLX 0xfdf / ARBDX 0x388 | Arbitrum | `0xfdf3…` / `0x388f…` | ~$0.00004 each | <$0.0001 | live dust |
| 7 unstarted proxies (RNDTX/ARDI/ARBLX/ARBDX) | Arbitrum | `0x510b…`, `0x894b…`, `0x065a…`, `0x0882…`, `0x69e1…`, `0x5f8e…`, `0x0928…` | $0 (paused, supply 0) | $0 | unstarted/paused |
| Other chains | — | — | DefiLlama protocol factor-v1 chains = ["Arbitrum"] only | $0 | no cross-chain VaultGenesis deployment found |

- **Duplicate/overlap check:** `pocs/INDEX.csv` contains EX-169 only for Factor V1; no prior EX-01…EX-83 report matches Factor V1/VaultGenesis; grep of reports found no duplicate. All 14 proxies belong to Factor V1 Arbitrum; no sibling raises total net above target.
- **What caps total:** ARDI residual ~$1.32 after 3 rounds, flash-loan liquidity (especially VELA pool 26,339 tokens and Balancer DPX 99.69% utilization), and gas/bridge fixed costs.

## 7. Timing, locks and maturity

- **No gate / no lock:** exploit is fully permissionless and atomic at current state; no oracle print, epoch, reward, keeper, liquidation, victim, or admin action is required. `vaultStarted=true`, not paused, whitelist disabled; all 4 assets already in the vault.
- **Maturity:** 0 days; `maturity_date=""`; no lockup >24 h.
- **Execution calendar (all same day/now):** T0: fund Arbitrum gas (Across ETH→Arbitrum ~2 s, 0.0005 ETH). T0+1–2 min: dry-run preflight at current state; deploy `FactorLoop` and call `attack()` back-to-back from owner wallet (one flashloan tx, 3 internal vault rounds). T0+2 min: ETH profit arrives in owner wallet after contract unwraps WETH; bridge ETH back via Across (~6 s). Total wall time minutes, no wait.

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual risk |
|---|---|---|---|---|
| Smart contract: VaultGenesis/OpenOcean paused, upgraded, or state/drained before tx; hidden guard; reentrancy | L | H | Exact preflight of proxy/impl/OpenOcean codehashes, EIP-1967 impl slot, vault flags, supply and all four balances; atomic tx; fork tests | Owner EOA can pause/upgrade/fix before landing; preflight catches changes and aborts |
| Smart contract: rounding/precision loss or unexpected DEX/pair behavior | L | M | D=10,000 USDC.e chosen to eliminate integer price-floor loss; exact fork execution at pin; dynamic reserve reads in contract | Different live pool state changes exact profit; preflight + dry-run verify |
| Market/exit: GMX/GNS/VELA/DPX prices or DEX depth move; VELA 0.5% token0 fee; DPX Sushi thin pool | M | M | Live quotes/DEX swap inside tx; 5.75 gross vs 5.54 net has ~$0.54 margin; dynamic reserve-based swap math; can abort/recalibrate if pool state changes | Price move between quote and tx can reduce net; still >$5 unless substantial move |
| Execution: gas spike, wrong chain, nonce conflict, RPC failure, key handling | L | L | Chain id 42161 require; `eth_estimateGas` deploy = 2,442,343; internal attack gas 2,829,646; dry-run at pin; env-only key, no key in files; explicit confirm gates | Gas spike erodes ~$0.16 buffer; funding 0.0005 ETH covers ~4× expected gas |
| MEV/front-run/copycat: competing exploit/owner-only; sequencer ordering | M | H | `attack()` owner-only; no public Arbitrum mempool; private RPC/sequencer submission; deploy+attack promptly; preflight exact state | Copycat could copy bytecode if it observes deploy; bounded ~$5.5 value and no principal loss beyond gas/funding |
| Flashloan/liquidity: Balancer DPX balance 260,807.78 vs borrow 260,000 (99.69%), VELA pool borrow 78.6%; lender balance shrinks | L | H | Exact lender balance preflight; atomic revert if insufficient; Balancer fee 0; UniV3 GNS/Vela fees known; alternative cap sizes possible | If another actor moves Vault DPX/VELA liquidity before tx, tx reverts (loss gas only) |
| Bridge: Across quote expiry/fill failure, L1 gas spike, minDeposit, relayer risk | L | M | Refresh live Across quote immediately; 0.0005 ETH > minDeposit 0.00032386; fallback Relay/canonical bridge/keep ETH on Arbitrum | Fill delay or bridge failure leaves ETH safely on Arbitrum; small fixed fee risk |
| Regulatory/legal: exploiting live protocol valuation bug; sanctions/KYC; disclosure | L | M | Authorized security research; operate in permitted jurisdiction; coordinate disclosure with Factor team; do not broadcast without authorization | Legal/ethical risk remains; low absolute value |
| Counterparty/admin: owner/manager EOA `0x504c…` pauses/upgrades/changes fees; OpenOcean implementation changes | L | H | Preflight codehash/impl/flags; single-tx execution; no reliance on admin cooperation | Admin intervention before tx blocks exploit; preflight aborts |
| Token behavior: VELA Camelot fee 0.5%/0.3%, DPX Sushi 0.3%; possible fee-on-transfer/nonstandard token behavior | M | L | Fork-tested exact swaps; contract reads reserves/fees dynamically; small buffers; no assumption of 18dp not verified (all 18 checked live) | Thin VELA/DPX pools add small slippage; accounted in fork profit |

**Worst-case loss:** if attack reverts after deploy, no principal is borrowed persistently; loss is Arbitrum gas (~$0.166) + Ethereum L1 funding gas (~$0.020) + Across forward fee (~$0.007), with remaining funded ETH ~0.0004 ETH recoverable on Arbitrum/returned; worst-case unrecoverable ~$0.20. If bridge back fails after success, ETH/WETH profit (~$5.75) stays on Arbitrum wallet and can be retried/held. There is no capital lock or collateral exposure.

## 9. Execution package

- **Files (`broadcast/`):** `src/FactorLoop.sol`, `script/Execute.s.sol`, `run.sh`, `submit.sh`, `unsigned_txs.json`, `foundry.toml`, `README.md` (+ vendored `lib/forge-std/`, unlisted).
- **Exact commands:**
  ```bash
  export RPC_URL=https://arb1.arbitrum.io/rpc   # or full/archive RPC; no keys in files
  ./run.sh --dry-run 536398887
  # expected: Preflight OK ... ; DRYRUN_FACTORLOOP <addr> ; DRYRUN_ETH_PROFIT_WEI 3746724329053629
  export PRIVATE_RPC_URL=...   # broadcast RPC / private relay / own node
  export CONFIRM_BROADCAST=YES
  export PRIVATE_KEY=...       # env only; must have >=0.0002 ETH on Arbitrum
  ./run.sh --broadcast
  ```
- **Preflight checks:** chain id 42161; vault proxy codehash `0x6bec…`, impl slot `0x707457…`, OpenOcean proxy codehash `0xa297…`; `started=true`, `paused=false`, `whitelist=false`; `totalSupply=2184905050771079651372`; `underlyingAssetsBalance` exact four values; Balancer GMX/DPX/USDC.e/WETH ≥ borrowed; GNS/Vela pools ≥ borrowed. Run.sh aborts non-zero on any mismatch; script reverts before signing/broadcast if state/lenders changed.
- **Expected output:** dry-run profit `3746724329053629 wei` ETH; broadcast emits `BROADCAST_SUBMITTED_FACTORLOOP <address>` then two txs (deploy + owner-only attack); user receives ETH profit 0.003746724329053629 ETH on Arbitrum (before gas; net after all costs $5.5282).
- **Simulation/fork evidence:** `evidence/fork_realistic_loop_final.log` (PASS at block 536398887, exact profit 3746724329053629 wei; vault residual + supply logged), `evidence/broadcast_dryrun.log` (run.sh dry-run PASS with profit), `evidence/negative_controls.log` (non-owner attack reverts `owner`), `evidence/swap_route_test.log` (Camelot V2/Sushi/UniV3 swap routes PASS), `evidence/fork_dossier_caps_fresh.log` (dossier caps reproduce).
- **Private-mempool submission:** no public Arbitrum mempool; use direct sequencer/private RPC as above; `cast publish --rpc-url https://arb1-sequencer.arbitrum.io/rpc <signed_raw_tx>` if submitting raw tx. Deploy and attack in immediate succession.
- **Rollback/exit:** deploy succeeds + attack reverts → contract idle, no funds locked, owner can retry only if preflight passes; deploy fails → no state change; success → ETH arrives at owner, unwrap already done in contract, bridge back via Across/Relay; if bridge fails, hold ETH/WETH on Arbitrum.

## 10. Verdict and reasoning

- **GO (`executable_within_budget`).** Live bug reproduced at fresh pin 536398887; fork-executed atomic flashloan + 3-round exploit yields **$5.7526 gross / $5.5282 net after all gas/bridge/L1 costs**, above the $5 GO threshold; confidence HIGH.
- **Capital:** min starting capital **$0.788** (0.0005 ETH Across funding + Ethereum L1 gas), squarely within $500; principal borrowed fee-free/0.3% flash fees ($0.164) repaid atomically.
- **Loopability / maturity:** 3 atomic rounds realized in one transaction (`loopable=true`, `loops=3`), no hold/maturity (`maturity_days=0`), no role/victim gate; stop after 3 rounds because round 4 marginal value < gas+fees.
- **What could flip:** vault pause/upgrade or state change (preflight aborts); flash lender balance drop (tx reverts, gas only); substantial GMX/GNS/VELA price decline or thin-pool slippage reducing net below $5; bridge fee spike. Residual caveats: admin EOA can fix; copycat race if private submission misused; gas/bridge quotes live at check time; exact tx gas is estimate (dry-run/fork measured) and L1 gas varies.

## 11. Evidence index

- `evidence/live_state_raw.json` — raw live state at dossier pin 536111000 and fresh pin 536386975 for all 14 VaultGenesis proxies, code hashes/impl slots, balances, flags, fees; `evidence/live_state_fresh_latest_arb1.json` — fresh block 536398887 state + lender balances.
- `evidence/rpc_calls_raw.json` — batched raw JSON-RPC calls/responses (archive reads).
- `evidence/providers_live_pin.json` — Balancer fee/balances, Aave/Uni pool checks, pool addresses.
- `evidence/pool_discovery_pin.json` — all token pair pools, reserves, fees, balances at pin.
- `evidence/exit_quotes_pin.json`, `evidence/quotes_buy_pin.json` — Quoter quotes for GMX/GNS/VELA/DPX and WETH/USDC routes.
- `evidence/fork_dossier_caps_fresh.log`, `evidence/fork_realistic_loop_final.log` — fork PASS logs at pin; `evidence/swap_route_test.log` — swap interface tests; `evidence/negative_controls.log` — owner-only revert control.
- `evidence/broadcast_dryrun.log`, `evidence/broadcast_guard_abort.log` — run.sh dry-run PASS and broadcast confirmation abort proof.
- `evidence/calculations.json` — exact arithmetic/economics, caps, fees, bridge/L1 gas, sibling values; `evidence/prices_and_siblings.json` — token prices and all 14 vault values.
- `evidence/bridge_quotes_across.json` / `bridge_quotes_across_final.json` / `bridge_quotes_relay.json` — live Across/Relay quotes; `evidence/arb_recent_tx_receipt.json` — Arbitrum gas/receipt context.
- `evidence/VaultGenesis_707457.sol`, `evidence/etherscan_impl_707457.json` — verified implementation source; `evidence/FactorLoopReal.t.sol`, `evidence/FactorFresh.t.sol`, `evidence/SwapTests.t.sol` — harnesses.
- **UNVERIFIED:** exact gas used in an actual broadcast tx (estimated from `eth_estimateGas` deploy = 2,442,343 and fork internal attack = 2,829,646; dry-run PASS), exact Across fill time/relayer inclusion at execution time, and Ethereum L1 gas 180k estimate for funding tx; none are blockers — preflight/dry-run at execution time validates state and funding margin is >3× estimated cost.
