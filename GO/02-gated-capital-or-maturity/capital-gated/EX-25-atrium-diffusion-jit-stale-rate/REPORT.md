# EX-25 — Atrium (Diffusion staking basket) — Cardano mainnet

**Verdict:** GO · **Category:** capital_gated
**Confidence:** MEDIUM · **State checked at:** 2026-12-22T01:07:49Z / Cardano block **14360173** (epoch 675)
**Dossier:** `extractables/conditional/EX-25-atrium-diffusion-jit-stale-rate.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

- Atrium's single Cardano basket **Diffusion** still prices deposits/withdrawals from the stored `BasketState.exRate`, while the admin bot's periodic `Donate` + `UpdateExRate` socialises an entire epoch's staking reward across all DIFFUSION holders. A user who deposits while unlocked before the admin lock captures a pro-rata share of the next epoch's donated rewards at the old rate and withdraws after unlock.
- Live pinned state (block **14360173**, 2026-12-22T01:07:49Z): BasketState UTxO `bd60cb…793c#0` is **Unlocked** (`unlockedAt 1797806662000`), `exRate = 1517073346066 / 1485294850871`, 50 stake-pool UTxOs sum to **1,517,073.346066 ADA** and counters sum to **1,485,294,850,871** — both match the state datum exactly. Basket and DIFFUSION script hashes verified against live bytes.
- Next epoch-676 donation is **not yet on-chain**; using the observed epoch-675 donation `R = 400.289022 ADA` as the base estimate, a 1,500,000 ADA deposit yields gross **+199.011911 ADA** (~$25.09), **$24.87** after ~1.7 ADA tx fees, **$22.07** after 5% opportunity cost on the observed 2h35m lock. At the **$500 budget** (3,966.19 ADA) gross is only $0.132 and net after fees is **−$0.083** — not viable.
- Minimum viable capital: **$815.69** to break even after 1.7 ADA fees; **$22,039.27** to clear the $5 net/epoch threshold; asymptotic cap = the donated reward (~400 ADA = **$50.46/epoch**), requiring unbounded capital. Loopable once per 5-day epoch (~73/yr) only while the admin bot keeps locking, donating, updating and unlocking. Capital_gated, not executable within $500.
- Dossier is directionally correct but its `$25.97` figure used the pre-donation state/old ADA price; live post-update state and ADA $0.1260656 give $25.09 gross at 1.5M ADA. No state change since dossier pin; state UTxO still the same tx from block 14355438.

## 1. Dossier re-derivation against live state

**Protocol / chain / addresses (all verified live at Koios tip block 14360173):**

| Role | Identifier | Live verification |
|---|---|---|
| Basket validator | `6d50ac9bbaa793fa5192a58ff40a5e2899b0cdc184618d0a1f024bd6` | `script_info` PlutusV2; local `scripts/basket_validator.plutus` CBOR 14,011 bytes; `blake2b-224(0x02 || bytes)` = `6d50…bd6` (matches live). Plaintext source `DepositWithdraw.hs` in wave-7 artifacts confirms logic. |
| BasketState one-shot policy | `829737f206c685c4387985124d4c16c6598764ac459dc4b1c350ed83` | Live state UTxO carries 1 `BasketState` token (`4261736b65745374617465`), address `addr1w9k4ptymh2ne87j3j2jclaq2tc5fnvxdcxzxrrg2rupyh4s28yzay`. |
| BasketState UTxO | `bd60cb669b772fd1332718b9d837c4d601353a5613d184bc0d0e1a77887c793c#0` | Unspent at live tip; 2,000,000 lovelace + 1 BasketState; datum hash `d77fd029…a21d2b`; last written block **14355438** (2026-12-20 22:36:32 UTC). |
| State datum | `d77fd0295630b6c625b6a648f69d94db0904b6b78f802884b07f9bc404a21d2b` | `exRate [1517073346066, 1485294850871]`, `numOfStakePoolUTxOs 50`, `lock = Unlocked(1797806662000)` (constructor 1), `pledgeLock = Unlocked(0)` (constructor 1), admin pkh `c976…889e`. |
| DIFFUSION policy | `5ff54dd03373636ecc9930a87dfe100edbba4d5a81b789aad54315ef`, asset `446966667573696f6e` | `asset_info`: total_supply **1,485,194,850,871** base units (1,485,194.850871 DIFFUSION), mint_cnt 815, burn_cnt 409. Local `scripts/basketTokenMP.plutus` hash matches. |
| 50 StakePool UTxOs | payment credential `6d50…bd6`, token policy `f91c399a…8518`, name `5374616b65506f6f6c` | `credential_utxos` returned 53 UTxOs: 1 BasketState + 50 StakePool UTxOs + 2 admin/fee-related; 50 SP UTxOs sum **1,517,073,346,066 lovelace** and inline-datum counters sum **1,485,294,850,871** = state exRate numerator/denominator exactly. |
| Reference-script UTxO | `addr1w8up3w57xpcv35pwvd0n33d2n0qkusz0rumh56yhh9886egyksecc` (`e6b619…#1`) | Dossier evidence; not needed by our package (we attach the script file directly). |

**Deployed bug path (source + TEAL/script evidence):**
- `DepositWithdraw.hs::depositExchangeAssert` computes `maxExpectedBasketTokens = plovelaceToBasketTokens(exRate of input BasketState, lovelace)` and requires minted DIFFUSION to equal it; `withdrawExchangeAssert` computes `pbasketTokensToLovelace(exRate, burned)`. `ExRate.hs` uses `ptruncate` with the stored rational; there is **no time weighting, deposit cooldown, or balance snapshot**.
- `UpdateExRate.hs::pvalidateUpdateExRate` folds all 50 StakePool UTxOs (`numOfStakePoolUTxOs` must match), computes `expectedExRate = totalDepositedLovelace / totalBasketTokens` including the attacker's deposited lovelace and newly minted counter, requires `prevExRate < currentExRate`, admin signature, and updates the BasketState datum. The deposited ADA necessarily shares in the donated epoch reward because the fund total is recomputed over all UTxOs.
- `DepositWithdraw.hs::pvalidateWith` requires BasketState **unlocked** and one reference input from basket address with BasketState token; StakePool UTxO counter is incremented/decremented by minted/burned tokens; only lovelace delta allowed in the propagated StakePool UTxO.
- No admin/voter/keeper role is needed to deposit or withdraw; only `MkPDeposit` (constructor 0, redeemer CBOR `d87980`) and `MkPWithdraw` (constructor 1, CBOR `d87a80`).

**What changed since the dossier?** Nothing material. The dossier pinned block 14357452 (epoch 675); live block 14360173 is still epoch 675 (~1.7 days later). The BasketState UTxO is still the same `bd60cb…#0` from block 14355438; DIFFUSION supply, 50 SP UTxOs, V and N are unchanged. The dossier's epoch-675 counterfactual used the pre-donation state `oldExRate = 1519470149011/1488034074252` and `Vpre = 1,516,673.057044`; live state is post-`UpdateExRate`, so the correct live model for the **next** epoch starts from the current state datum and current V/N (we recomputed; see §6). No new lock/upgrade/pause: validator immutable, lock currently `Unlocked`.

**Difference table**

| Claim in dossier | Live observation (pin block 14360173 unless noted) | Difference / assessment |
|---|---|---|
| Pin block 14357452, state UTxO `bd60cb…#0` block 14355438 | Still same state UTxO, same datum hash `d77fd029…`, block 14355438; tip 14360173 | Same epoch 675, no state change. |
| V=1,516,673.057 pre-donation; post state exRate `1517073346066/1485294850871` | Live V sum over 50 SP UTxOs = `1,517,073,346,066` lovelace; N = `1,485,294,850,871`; datum matches exactly | Dossier's pre-donation V was derived as post-V − R; live post state confirmed bit-exact. |
| Profit for L=1.5M ADA = +199.038319 ADA (~$25.97 @ $0.1305) | Next-epoch exact model from live post state with R_est=400,289,022: **+199.011911 ADA** gross; ADA live price **$0.1260656** → **$25.0886 gross**, **$24.8742 after 1.7 ADA fees**, **$22.0746 after 2.6h/5% opp cost** | Dossier used pre-donation state rounding and older ADA price; live delta −0.0264 ADA (−$0.88 at old price). Mechanism unchanged. |
| Lock 1h36m before epoch start, duration 9,338 s; unlock ~59m after boundary | Tx times: lock tx block 14354947 **2026-12-20T20:01:12Z** (datum lockedAt 20:08:44Z), epoch 675 start **21:44:51Z** (−1h43m39s tx / −1h36m07s datum); Donate txs 22:17:10Z/22:18:26Z; Update 22:25:49Z; Unlock tx 22:36:32Z, datum unlockedAt 22:44:22Z; datum lock interval 9,338 s = 2h35m38s | Matches. Next epoch 676 boundary **2026-12-25T21:44:51Z** (Koios `epoch_info`); schedule is admin/off-chain and UNVERIFIED for epoch 676. |
| R=400,289,022 lovelace epoch-675 donation (240,113,295 + 160,175,727) | Live tx_info confirms two Donate txs (blocks 14355373/14355380), outputs 76,073,766,147 / 75,993,828,579 lovelace; state V includes R; **R_next not yet on-chain** | Epoch-675 R confirmed; next donation amount is UNVERIFIED, estimated equal to observed R for economics. |
| Fees ~1.5–2 ADA for two txs | Observed epoch-674/675 script tx fees: 0.810480, 0.809671, 0.848806, 0.858464, 0.848890, 0.848806 ADA; budget 1.7 ADA | Consistent; using 1.7 ADA conservative. |
| Capital $195,700 at $0.1305 for 1.5M ADA | **$189,098.40** at live ADA $0.1260656 | Price changed −3.4%. |
| Dossier model 1000/1000 positive scenarios | Independent negative control with R=0 (no donation/update) gives profit **−1 lovelace** for tested L (rounding loss); 1.5M ADA profit is linear in R | Not a false positive; confirms dependence on admin donation/update. |
| No local Plutus VM run | We also have no `cardano-cli`/Plutus VM on box; script hashes, source, and live state verified; unsigned CLI build not executed | **UNVERIFIED** exact Cardano CLI build/sign/submit; blocker documented in §11. |

**Is the bug still present / reachable?** Yes: validator immutable (`6d50…`), state Unlocked, `MkPDeposit`/`MkPWithdraw` public, next admin epoch-676 workflow expected per observed schedule. Not fixed; no new guard.

## 2. Cross-chain funding and repatriation (ETH treasury)

Live prices at 2026-12-22 ~01:00 UTC: ETH **$1,486.09**, ADA **$0.1260656** (DefiLlama coins API). Exchange fees are account-tier/network dependent; figures below are the live public fee schedules checked today and should be re-quoted in the wallet before sending. No API keys are embedded.

**ETH → Cardano (ADA and gas token are the same asset):**
1. **Primary — CEX Kraken (or Gate.io/OKX fallback).** Send ETH on Ethereum to Kraken (ERC-20 deposit, typically ~20 min, Ethereum gas); sell ETH→ADA (Kraken spot fee tier ~0.16%–0.26%; one-way cost on $22,039 ≈ **$35–$57**, on $189,098 ≈ **$302–$492**); withdraw ADA on **Cardano** network: **fee 1 ADA, minimum 5 ADA**, arrival typically minutes (Kraken ADA row on yieldo.me/fees/ada checked 2026-12-21 23:07 UTC). Fallbacks: Gate.io ADA **0.384 ADA, min 10 ADA**; OKX **1.2 ADA, min 2 ADA**; Binance **1.5 ADA, min 5 ADA**. Time: ~30–90 min; minimum: 5 ADA at Kraken; failure modes: CEX outage/deposit confirmation delay, ADA price drift, KYC/jurisdiction restriction. Acquire 5–10 ADA extra for UTxO min-ADA (1 UTxO + collateral + fees).
2. **On-chain bridge fallback — WanBridge (live again for Cardano since 2026-11-17 per Wanchain X posts; routes Cardano↔Ethereum/Arbitrum/BNB).** Live API `https://bridge-api.wanchain.org/api/tokenPairs` lists Cardano ADA pair **#523** (`Cardano ADA -> Ethereum 0x474999877e40db4a7e3211b0889b76131e35ea04`) and ETH→Cardano native Cardano tokens. Live `quotaAndFee`:
   - ETH→Cardano ADA (#523 reverse): `networkFee 0.00072 ETH` (~$1.07) + `operationFee 0.2%` min 0.51 ADA / max 250 ADA; `minQuota 2,000,000` units, `maxQuota 69,507,877` units (scale UNVERIFIED; if 6-dp base units this is only ~69.5 ADA and cannot carry $22k+ capital — re-check quote before relying on it). 
   - ETH→Cardano USDC (#510): `networkFee 0.00072 ETH` + `0.2% USDC` (min 0.2 / max 100 USDC), min 0.4 USDC, max 286,024.71 USDC; lands a Cardano native **Wanchain-wrapped USDC** (policy `25c5de…f935`), which must be swapped to ADA on a Cardano DEX (Minswap/Sundae; ~0.3% pool fee + slippage; $22k+ depth UNVERIFIED) and exposes bridge relayer/sMPC + wrapper risk. Time ~10–30 min. 
   - **Fallback assessment:** bridge is not better than CEX for this finding for $189k due 0.2% + DEX swap (~0.5% one-way) and wrapped-asset/relayer risk; use only if CEX unavailable. For sizes near $500 it is irrelevant because finding is capital-gated.
3. **Gas-token acquisition:** ADA is native gas on Cardano and is acquired in the same CEX withdrawal or bridge transfer; no separate gas token purchase. Keep ≥5 ADA un-deposited in the wallet for fees/collateral/min-ADA.

**Cardano → ETH (repatriation of ADA profit):**
1. **Primary — CEX Kraken.** Send ADA to Kraken Cardano deposit (minutes; confirmations); sell ADA→USDC/ETH (spot fee ~0.16%–0.26%); withdraw ETH on Ethereum (network-side withdrawal fee + ERC-20 gas; dynamic) or USDC ERC-20 (Kraken USDC Ethereum withdrawal fee ~$0.42 + gas). Time ~1–2 h; round-trip conversion cost (ETH→ADA→ETH) ≈ **0.32%–0.52% of capital + fixed CEX/network fees** ≈ **$70–$115 on $22k**, **$600–$985 on $189k**.
2. **Fallback — WanBridge Cardano ADA→Ethereum (#523):** live `networkFee 10 ADA` (~$1.26) + `operationFee 0.2%` (min 0.51 ADA, max 250 ADA); minQuota 2 ADA, maxQuota 2,246,116.10 ADA; lands wrapped ADA at ETH `0x4749…ea04`, then DEX swap to ETH/USDC (liquidity/price impact on Ethereum **UNVERIFIED**; thin wrapped-ADA market may add slippage). Time ~10–30 min. Fixed 10 ADA fee alone exceeds one epoch profit at the $22k minimum scale, and the 0.2% variable fee is ~250 ADA at $189k.
3. **Net repatriated value:** At L=1.5M ADA ($189,098 capital), one epoch gross $25.09, fees $0.21, 5% opportunity cost on 2.6h lock $2.80 → **$22.07**; but a one-time CEX round trip costs ~$600–$985 (or WanBridge ~$760+) = **~28–45 epochs (~4–6 months) just to amortise FX**, while yearly exploit yield is ~$1,611 (0.85% on $189k) and ADA price risk is on the full $189k. At the $22k minimum-for-$5 scale, FX round trip is ~$70–$115 = 14–23 epochs. **If the treasury holds only ETH, the finding is economically weak after cross-chain costs; it is only attractive if ADA is already held and can be kept on Cardano between epochs.** This is a heavy discount/risk flag and the main reason confidence is MEDIUM and category is capital_gated (not executable_within_budget).

## 3. Private mempool / front-running

- **Cardano has no global public mempool and no Flashbots/MEV-Blocker/builder private RPC.** Each block-producing node keeps its own local mempool (Blockfrost docs; Cardano glossary; CIP-0183 notes MEV protection is dApp-level, not mempool-level). Transactions are gossiped to peers; the slot leader picks from its local mempool (default FIFO arrival order; CIP-0183 proposes conflict-based fee priority in 2026).
- **Submission route:** run your own `cardano-node` relay/Block Producer connection and submit via local socket, or use direct submit endpoints: Blockfrost submit (`/tx/submit` with your project id in env, not stored), Koios `https://koios.cardano-tools.io/api/v1/submittx`, or Cardano Tools `https://submit.cardano-tools.io/api/submit/tx` (cardano-submit-api). Exact commands are in `broadcast/README.md`; our script uses `cardano-cli` against the user's node socket.
- **Copycat/front-run analysis:** an observer of the pending deposit transaction (or a stake-pool operator with its own mempool) could in theory submit a competing deposit before the admin lock to capture the same epoch's donated rewards; profit splits pro-rata across all pre-lock deposits (`L/(V+L)`), zeroing the specific attacker's edge only if the copycat commits comparable capital. Because the admin lock cannot be manufactured by us, the attacker is racing the bot's lock inclusion, not a public searcher; the observed pre-lock window is ~1h43m, so submit early in that window (or hours before with higher opportunity cost). No atomic MEV bundle/private builder exists; mitigate with own-node direct submission, validity window ≤600 s, and monitoring of the admin lock tx. The transaction is not "atomic profit stealable" in the EVM sense: a copycat must lock its own ADA and wait for the same admin workflow.

## 4. Flashloan feasibility

| Hypothesis | Provider / interface | Asset / amount / fee | Result |
|---|---|---|---|
| Atomic flashloan of ADA | None applicable on Cardano (no Aave V3/Balancer/Uniswap-V3 style atomic flashloan market live in this basket stack; lending protocols such as Liqwid/Lenfi use over-collateralised loans, not atomic flashloans) | L ADA; even if a flashloan existed, repayment would be due in the same tx | **Impossible**: deposit locks ADA in the stake-pool UTxO until the admin `UpdateExRate` + `SwitchBasketLock` unlock hours/days later; cannot repay atomically. Not a provider/fee question. |
| Acquisition-only flashloan | Borrow ADA to deposit | L ADA + interest/collateral | **Infeasible/uneconomic**: must hold borrowed ADA across the epoch workflow; non-atomic loan needs over-collateralisation and interest > the ~$5–$25/epoch edge on $22k–$189k; liquidation risk. Own capital is simpler. |
| LP / receipt / PT-token flashloan | No DIFFUSION lending/LP receipt market in evidence; DIFFUSION itself is the claim on the basket and is minted only by depositing ADA at the stale rate | — | **No market / unnecessary**; cannot get DIFFUSION without already depositing ADA. |
| Flashloan + collateralised loop | Borrow against deposited/receipt position | — | **Not available**; no verified lending market accepts the script-position/DIFFUSION as collateral; loop would add liquidation risk and fees. |
| Non-atomic substitute | Own ADA wallet balance (or pre-funded Cardano treasury) | Minimum economic L ≈ 6,470 ADA ($816) breakeven; $22,039 for $5 net/epoch | **Best/only path**; flashloan unnecessary and impossible. |

Proof/math: `T = floor(L * den / num)`, `newV = V + L + R`, `newN = N + T`, `out = floor(T * newV / newN)`. Our exact model with R=400,289,022 and live V/N gives the table in §6; `R=0` negative control gives −1 lovelace. No Cardano local VM run (UNVERIFIED tx execution; source + deployed hash verified).

## 5. Minimum capital and loopability

**All-in minimum capital** (principal + gas + collateral/min-UTxO + bridge/CEX if treasury is ETH):

| Size | L (ADA) | Capital USD @ $0.1260656 | Gross profit / epoch | Net after 1.7 ADA fee | Net after 2h35m 5% opp cost |
|---|---:|---:|---:|---:|---:|
| **$500 wallet budget** | 3,966.19 | $500.00 | +1.043773 ADA ($0.1316) | **−0.0827 USD** (fees exceed gross) | worse |
| Break-even after fees | 6,470.39 | **$815.69** | 1.700000 ADA ($0.214) | ~$0.00 | negative (opp ≈ $0.10) |
| ≥ $5 net/epoch | 174,823.85 | **$22,039.27** | 41.61 ADA ($5.25) | **$5.00** | ~$4.92 |
| Dossier scale | 1,500,000 | $189,098.40 | 199.011911 ADA ($25.09) | **$24.87** | **$22.07** |
| 5,000,000 | 5,000,000 | $630,327.98 | 307.107961 ADA ($38.72) | $38.50 | $33.6 (opp $4.9) |
| 10,000,000 | 10,000,000 | $1,260,655.97 | 347.561407 ADA ($43.82) | $43.60 | $35.8 (opp $7.8) |
| Asymptotic cap | ∞ | ∞ | R_est = 400.289022 ADA (**$50.46**) | $50.25 | — |

- **Fits $500?** No. At $500 budget (3,966.19 ADA) expected net is **−$0.0827** after ~1.7 ADA fees; exact shortfall to break-even is **$315.69** more capital; to reach $5 net/epoch shortfall is **$21,539.27**. Smaller sizes all lose more in fixed tx fees (1.7 ADA ≈ $0.214). The fixed collateral/min-ADA requirement (~5 ADA ≈ $0.63 locked, refundable/change) is also part of all-in working capital.
- **Loopability:** Yes across epochs, one loop per Cardano epoch (~5 days; epoch 675 ends 2026-12-25T21:44:51Z; ~73 loops/yr), provided the admin keeps running lock/donate/update/unlock. **Binding constraint:** capital L versus epoch reward cap R_next; marginal profit `≈ R·L/(V+L) - fee - opportunity cost`; ROI falls as L grows (at $22k, $5/epoch ≈ 8.3% per year on active days if repeated; at $189k, $25/epoch ≈ 0.97%/yr gross). Decay/stop conditions: stop if admin does not unlock before ~12h (at 24h on $189k, 5% opp cost ≈ $25.9 ≈ entire gross profit), if R_next falls below fee break-even (`R < 1.7 ADA * V / L`), if another depositor crowds the same epoch (profit split pro-rata), or if a swap/FX round-trip has already been paid (needs 14–45 epochs to amortise). Cumulative at 1.5M ADA: ~$1,611/yr net after fees/opp before FX, minus ~$600–$985 one-time FX round trip. Principal remains recoverable after admin unlock, or permissionlessly after `maxLockDuration = 86,400,000 ms` (24h) from `lockedAt` + admin vote upgrade path unchanged.

## 6. Maximum profit and siblings

**Optimized size against live state:** All 50 stake-pool UTxOs are the same basket and share one reward pool; there is no external liquidity cap other than the epoch reward injection R_next (donation = 85% of ~470 ADA withdrawn rewards after 15% fee; observed R_675=400.289022 ADA). Profit vs L using exact integers (R=R_675, live V/N):

| L (ADA) | Minted DIFFUSION base | Withdraw ADA | Gross profit ADA | Gross USD | Net after 1.7 ADA fee USD |
|---:|---:|---:|---:|---:|---:|
| 100,000 | 97,905,276,282 | 100,024,753,918 | +24.753918 | $3.1206 | $2.9063 |
| 500,000 | 489,526,381,411 | 500,099,225,202 | +99.225202 | $12.5089 | $12.2946 |
| 1,500,000 | 1,468,579,144,234 | 1,500,199,011,911 | +199.011911 | $25.0886 | $24.8742 |
| 3,000,000 | 2,937,158,288,468 | 3,000,265,850,689 | +265.850689 | $33.5146 | $33.3003 |
| 5,000,000 | 4,895,263,814,114 | 5,000,307,107,961 | +307.107961 | $38.7157 | $38.5014 |
| Asymptote | — | — | → 400.289022 | → $50.4627 | → $50.248 |

Arithmetic: `T = floor(L*N/V)`, `out = floor(T*(V+L+R)/(N+T))`, profit `out - L`; USD at $0.126065597/ADA; 1.7 ADA fee = $0.2143. **Live-liquidity-capped max per epoch = R_next ≈ 400.29 ADA = $50.46** (requires unbounded capital); at finite $189k capital net $25.09 gross / $24.87 after fees / $22.07 after 2.6h opp.

**Sibling / duplicate table**

| Target | Chain | Address / identifier | TVL / liquidity | Est. extractable | Status | Evidence |
|---|---|---|---|---|---|---|
| Atrium **Diffusion** basket (primary) | Cardano mainnet | Basket validator `6d50ac…bd6`; State UTxO `bd60cb…#0`; DIFFUSION policy `5ff54d…15ef` | **1,517,073.35 ADA** ($191,251) in 50 SP UTxOs; DIFFUSION supply 1.485M | Per epoch R_next ≈ 400.29 ADA ($50.46 cap); $25.09 gross at 1.5M ADA ($189k capital) | Live vulnerable, Unlocked | `evidence/final_live_pin.json`, `live_credential_utxos_basket.json`, `live_datum_info_state.json`, `live_script_info_basket.json` |
| Other Atrium baskets | Cardano / any | Atrium API `/chain/get_all_baskets` returned exactly one basket (Diffusion); no factory, validator parameterised, one-shot state NFT, StakePool token policy supply 50 | none | 0 | No sibling basket | dossier `atrium_all_baskets.json`, `addresses/atrium.json`, live state exRate/num=50 |
| Same vulnerable pattern other protocols | other chains | Campaign EX-42 Arrowfarm, EX-47 Flock Manager, EX-77 Chisino, EX-76 Vimen (JIT reward capture) | — | separate findings | Different protocols/chains, not duplicates of EX-25 | `extractables/README.md`, other EX dossiers; no Atrium/Cardano overlap found by grep across all EX dossiers and pocs/INDEX.csv |

Cross-chain siblings: Atrium is Cardano Plutus-only; no EVM deployment/factory found (dossier lineage admin wallet, no factory). Other native Cardano tokens using same validator? The parameterised validator hash `6d50…` and state NFT one-shot are unique; no other basket. Total cap is the single basket's epoch reward; attacker cannot drain principal beyond the reward R because withdrawals follow the stored exRate and `UpdateExRate` is exact V/N with monotonicity check.

## 7. Timing, locks and maturity

- **Gate:** admin bot's recurring epoch workflow: `SwitchBasketLock` lock (admin) → `Donate` reward withdrawals/ADA into StakePool UTxOs → `UpdateExRate` (admin) → `SwitchBasketLock` unlock (admin). Deposit must be included while state is Unlocked **before the lock tx**; withdrawal after unlock. No permissionless way to manufacture Donate/UpdateExRate/unlock before 24h `maxLockDuration`.
- **Observed epoch-675 schedule (live tx_info):** lock tx block 14354947 time **2026-12-20T20:01:12Z** (datum lockedAt 20:08:44Z; 1h36m07s–1h43m39s before epoch start 21:44:51Z); Donate txs 22:17:10Z / 22:18:26Z; UpdateExRate 22:25:49Z; unlock tx 22:36:32Z / datum unlockedAt 22:44:22Z; datum lock duration 9,338 s = 2h35m38s. Current state Unlocked since 22:44:22Z, no lock since.
- **Next gate:** Cardano epoch 676 starts **2026-12-25T21:44:51Z** (`epoch_info` epoch 675 end_time 1798235091). If the bot repeats the same offsets: expected lock ≈ **2026-12-25T20:01Z**, Donate/Update ≈ **22:17–22:26Z**, unlock ≈ **22:36Z** (datum unlockAt ~22:44Z). **UNVERIFIED**: exact epoch-676 admin times and donation amount R_next are off-chain/admin-dependent. If admin never donates/updates, deposit earns no profit (withdraw returns ~L minus fees after unlock). If admin extends lock toward 24h (permissionless unlock after lockedAt+24h), 5% opportunity cost on $189k over 24h ≈ $25.9, erasing the $25 gross edge; at $22k 24h opp cost ≈ $3.0 vs $5 net, still marginal.
- **Dated execution calendar (UTC):**

| When (UTC) | Event | Action |
|---|---|---|
| Now 2026-12-22 01:07Z | Epoch 675, basket Unlocked | Fund wallet with ADA (+ gas); prepare separate pure-ADA collateral UTxO; monitor epoch boundary/admin txs. Optionally deposit early (locks capital ~3.9 days, opp cost ~$101 on $189k — avoid). |
| 2026-12-25 ~19:30–20:00Z | Pre-lock window (~1.7h before expected lock; exact UNVERIFIED) | Submit deposit tx with validity ≤600 s; or earlier in the day for inclusion margin. Re-run preflight immediately before signing; abort if Locked/state changed. |
| 2026-12-25 ~20:01Z | Expected admin `SwitchBasketLock` Lock | Deposit must already be included; if after lock, tx fails and costs only fee. |
| 2026-12-25 ~22:17–22:26Z | Expected Donate txs + `UpdateExRate` | No action; rate rises including deposited ADA and reward R_next. |
| 2026-12-25 ~22:36Z (datum 22:44Z) | Expected admin unlock | Wait for state datum `lock = Unlocked` (constructor 1). If not unlocked, keep monitoring; permissionless unlock only after lockedAt+24h (~2026-12-26 ~20:01Z). |
| After unlock | Withdrawal | Submit `MkPWithdraw` burning all T DIFFUSION; receive ADA at new rate. |
| T+0–2h | Repatriation | CEX Kraken ADA→ETH/USDC (or WanBridge fallback); re-quote fees; net after FX/opp as §2/§6. |

- **Locks >24h:** None forced; permissionless `SwitchBasketLock` unlock is allowed when `lockedAt + maxLockDuration (86,400,000 ms=24h) < switchAt` (SwitchLock.hs). Our optimal deposit is in the pre-lock window so actual lock is ~2.6h; a deposit made now would be locked ~3.9 days waiting for epoch 676 workflow (not recommended due opportunity cost). Ways to shorten: deposit just before lock; use a smaller slice; no secondary market/early-exit for the script UTxO (withdraw only when Unlocked, or after 24h forced unlock). Admin can unlock earlier at own discretion.

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| **Smart contract** — deployed validator has no time-weighting/cooldown; upgrade could change | L (immutable script hash verified) | H (mechanism invalid if fixed/redeployed; but current script immutable) | Re-run preflight script hash + state check before signing; monitor state UTxO/datum | Script parameter/admin setter could still change admin but not validator hash; low |
| **Contract** — state becomes Locked before deposit inclusion | M-H (admin schedule off-chain) | L (tx reverts; loses only fee ~0.85 ADA) | Submit early in pre-lock window; preflight lock check; validity window short; abort if Locked | Fee loss only |
| **Contract** — admin delays/unlocks late or stops donating/updating | M | M (no reward; capital locked extra time; at 24h opp cost erases edge) | Monitor unlock; at 24h use permissionless unlock; stop deploying if bot cadence changes; small slice | Principal recoverable after unlock/24h; opportunity-cost loss |
| **Market** — ADA/USD price change while holding ADA capital/profit | H if treasury ETH-only; L for ADA-native treasury | M (profit $25 is tiny vs $189k ADA exposure) | Only deploy ADA already held; repatriate/hedge promptly; size at min viable $22k not $189k; FX amortisation analysis | Price risk dominates USD profit if converting from ETH |
| **Market** — reward amount R_next lower than epoch-675 R | M | M (profit scales linearly; may fall below fees at small L) | Use min break-even L $816; prefer L≥$22k; re-check actual donation before next epoch; stop if R < fee hurdle | UNVERIFIED R_next |
| **Execution** — UTxO/collateral selection, fee underestimation, tx build/CLI errors | M | L-M (tx rejects; fee/collateral returned) | Use guarded script preflight/min pure-ADA collateral; dry-run unsigned build; verify on cardano-cli; keep ≥5 ADA extra | Script CLI build UNVERIFIED live |
| **Execution/MEV** — mempool observer/stake-pool copycat deposits before lock | L-M (permissionless; no private mempool) | L (profit split, not principal loss) | Own node/relay, short validity, submit in pre-lock window; avoid public chatter | Pro-rata dilution |
| **Bridge/CEX** — WanBridge relayer/sMPC/wrapped-ADA liquidity; CEX KYC/insolvency/deposit delay | M (WanBridge live but recent re-enable; wrapped ADA DEX depth UNVERIFIED) | M-H if large capital stuck/bridge exploit | Primary CEX Kraken; split amount; use direct CEX if possible; round-trip cost priced in; fallback Gate.io/OKX/Binance; don't use bridge if mixed with $189k without quote | Counterparty/bridge risk on conversion; not on script principal if ADA already on Cardano |
| **Regulatory/legal** — Cardano staking reward dilution; CEX KYC/sanctions; ADA securities classification | L-M | L-M | Use compliant self-custody wallet/CEX account; no KYC bypass; consult counsel for size/jurisdiction | Jurisdiction-dependent; no on-chain allowlist |
| **Counterparty** — admin bot, 4 voters (3-of-4) can change admin; pool operator rewards | M (operation dependency) | L-M | Script immutable; admin can't change exRate arbitrarily (validator computes V/N + monotonic growth); don't rely on admin beyond normal reward workflow | Off-chain liveness dependence |

**Worst-case loss (including gas/bridge):** If deposit lands and admin never updates/donates, principal returns at same stored rate minus ~1.7 ADA tx fees and any rounding (−1 lovelace), plus opportunity cost until unlock (24h permissionless unlock max; at $189k 5% ≈ $25.9; at $22k ≈ $3.0). If tx reverts, only failed tx fee (~0.85 ADA ≈ $0.11). If treasury is ETH and must be swapped/bridged, holding/bridge exposure and CEX/bridge failure could expose the full converted capital $22k–$189k; FX round-trip cost $70–$985 is a real loss vs $5–$25/epoch profit. Worst-case for full-size ETH-treasury execution is the conversion/counterparty/price risk, not on-chain theft.

## 9. Execution package

**Files:** `broadcast/README.md` (exact commands, env names, addresses, expected output, abort conditions, explorer/bridge/mempool route); `broadcast/atrium_jit.py` (chain-native Python/Koios preflight + exact-integer model + unsigned `cardano-cli transaction build` generator + guarded sign/submit; reads key path from env only); `broadcast/run.sh` (preflight/dry-run default, chain-id/address-network check, `CONFIRM_BROADCAST=YES` gate, env key/node checks); `broadcast/scripts/basket_validator.plutus` (CBOR-wrapped 14,011 bytes, hash `6d50…bd6`); `broadcast/scripts/basketTokenMP.plutus` (CBOR-wrapped 396 bytes, hash `5ff54d…15ef`).

**Commands:** see `broadcast/README.md` §Exact commands. Dry-run tested live:
- `CARDANO_ADDRESS=<addr1…> ./run.sh preflight` → pinned tip 14360173, hash/state/lock checks, `PREFLIGHT OK`.
- `CARDANO_ADDRESS=<addr1…> ./run.sh deposit --dry-run --deposit-ada 100` → plan with `sp_txin`, `state_txin`, `collateral_txin`, `minted_diffusion_base`, updated datum CBOR, `cardano-cli` build command; fetched Koios `cli_protocol_params`; no signing/submission (`evidence/live_script_dryrun_deposit_100ada.log`). 1.5M ADA exact model in `evidence/calculations_final.json`.
- Broadcast path requires `CONFIRM_BROADCAST=YES`, `CARDANO_SIGNING_KEY_FILE` (local `.skey` path, never stored), `CARDANO_NODE_SOCKET_PATH`, `cardano-cli` on PATH or `CARDANO_CLI_BIN`, mainnet address network id=1; calls `cardano-cli query tip --mainnet` recheck, build, sign, submit.

**Preflight checks:** mainnet bech32 network id=1 and checksum; tip read; state UTxO exactly one BasketState token; state exRate/num/lock/pledge/admin; 50 stake-pool UTxOs count matches `numOfStakePoolUTxOs`; V/N sums; local script hashes match deployed; basket Unlocked and pledgeLock Unlocked; funding/collateral pure-ADA UTxOs; deposit amount >0; enough ADA. **Abort conditions:** address network !=1/checksum bad; state UTxO count !=1; UTxO count mismatch; script hash mismatch; basket Locked (before maxLockDuration) or pledge locked; insufficient funding/collateral; missing key/node/`cardano-cli`/`CONFIRM_BROADCAST` for broadcast; any build/sign/submit failure.

**Simulation/fork evidence:** no Cardano Plutus VM/cardano-cli installed here; live state/model verified, exact-integer `jit` model and negative control in `evidence/calculations_final.json`; dossier model `jit_model.py` agrees qualitatively. **UNVERIFIED** exact CLI build/sign/submit and on-node Plutus script evaluation (blocker: no `cardano-cli`/cardano-node/Cardano VM in workspace; script flags depend on installed cardano-cli version).

**Private-mempool submission:** no private relay; use own node / direct submit endpoint / Koios submittx; see §3 and `broadcast/README.md`.

**Rollback/exit plan:** Cardano tx is atomic: if deposit tx fails validation, no state change, only fee/collateral returned. If deposit succeeds but admin locks schedules change or you decide to exit: wait for admin unlock or permissionless `SwitchBasketLock` after `lockedAt + 24h`; withdraw all DIFFUSION at stored/updated rate (principal returned minus fees/rounding; no profit if UpdateExRate never happened). No partial fill. If crypto address was funded via CEX, can leave ADA on Cardano until next epoch instead of paying round-trip FX; otherwise repatriate via Kraken/WanBridge per §2.

## 10. Verdict and reasoning

**GO — category `capital_gated`.** The bug is live, unprivileged, reproducible from deployed script logic and pinned state; there is a positive expected net after on-chain fees and realistic 2.6h opportunity cost at large capital. **But it is decisively blocked for the $500 wallet budget:** at $500 (3,966.19 ADA) expected net is **−$0.0827/epoch**; exact shortfall to break-even is **$315.69** (breakeven capital $815.69), and to reach the $5 net/epoch threshold needs **$22,039.27** (shortfall **$21,539.27**). At 1.5M ADA ($189,098) net is **$25.09 gross / $24.87 after fees / $22.07 after 5% 2.6h opportunity cost per epoch**, with asymptotic cap $50.46/epoch; loopable ~73 epochs/yr while admin bot runs. Expected ROI at minimum viable $22k is ~$5/epoch ≈ 1.6%/yr gross of FX/risk; at $189k ~0.85%/yr. If the ETH treasury must convert ETH→ADA→ETH, round-trip CEX/bridge cost (~$70–$115 at $22k, ~$600–$985 at $189k) requires 14–45 epochs to amortise and ADA price risk dominates; this is a heavy discount, not a blocker if ADA is already held.

- **Decisive blocker:** $500 capital budget; minimum viable capital $22,039 for $5 net/epoch (or $816 just to avoid losing money on fees), plus off-chain admin workflow and next-epoch R_next unverified.
- **What would flip to NO-GO:** if like-for-like live check immediately before execution shows basket Locked/pledge locked or state/validator changed; if next epoch donation R_next falls below fee hurdle at chosen L; if admin schedule stops/extends lock enough that 5% opportunity cost exceeds gross; if treasury is ETH-only and you include one-time FX round-trip (~$70–$985) and ADA price risk (the risk-adjusted return becomes negative vs 5% risk-free); if regulatory constraints prohibit CEX/Cardano staking-reward capture.
- **Residual caveats for parent:** cardano-cli/content not installed here → exact CLIVM execution UNVERIFIED (source + deployed script hash + state verified); next R_next and admin epoch-676 times UNVERIFIED; aggregate bridge/CEX fees are dynamic/account-tier; Dossier's 199.038 ADA figure is pre-update-model, live exact next-epoch is 199.011911 ADA.

## 11. Evidence index

- `evidence/final_live_pin.json` — final pinned Cardano block 14360173 (hash `8a565a…e4e9`, block_time 1797901669 = 2026-12-22T01:07:49Z, epoch 675), state UTxO, datum hash/fields, 50 SP count, V/N sums, exRate match true.
- `evidence/live_tip.json` — earlier raw Koios tip (block 14360082). `evidence/live_epoch_info_675.json` — epoch 675 start/end (`1797803091`/`1798235091`).
- `evidence/live_address_utxos_basket_state.json`, `evidence/live_credential_utxos_basket.json` (53 UTxOs, 50 stakes/counters), `evidence/live_datum_info_state.json` (datum `d77fd029…`), `evidence/live_state_summary.json`.
- `evidence/live_asset_info_diffusion.json` (supply 1,485,194,850,871), `evidence/live_script_info_basket.json` (validator/hash/bytes), `evidence/live_tx_info_history.json` (lock/donate/update/unlock txs, fees, timestamps).
- `evidence/live_account_info_stake_validators.json` (51 stake accounts, lifetime rewards/withdrawals; available rewards 31.85 ADA residual; next reward amount not yet distributed).
- `evidence/calculations_final.json` — exact-integer live model, $500 budget, breakeven, min $5/$25, 1.5M ADA gross/fees/opp, R=0 negative control; `evidence/live_script_dryrun_preflight.log`, `...deposit_100ada.log` (preflight/model/build command; no cardano-cli/Plutus VM run).
- `evidence/live_wanbridge_eth_cardano_pairs.json`, `live_wanbridge_fee_ADA_eth_to_cardano.json`, `live_wanbridge_fee_ADA_cardano_to_eth.json`, `live_wanbridge_fee_USDC_eth_to_cardano.json`, `live_wanbridge_fee_USDT_eth_to_cardano.json`, `live_wanbridge_fee_ETH_eth_to_cardano.json` — live WanBridge pairs/quotes.
- **UNVERIFIED:** (1) exact epoch-676 admin lock/donate/update/unlock times and R_next — blocker: off-chain admin bot has not acted yet; R_next estimated from epoch-675 on-chain donation 400.289022 ADA; (2) Cardano CLI unsigned build/sign/submit and on-node Plutus evaluation — blocker: `cardano-cli`/`cardano-node` not installed in workspace and no local Plutus VM run; state/script hash/source verified instead; exact `cardano-cli` flag names depend on installed version; (3) WanBridge ETH→Cardano ADA maxQuota scale/wrapped-asset route and CEX dynamic fee tiers — blocker: live quote units / account tier; primary CEX route fees quoted from public tables checked 2026-12-21/22; (4) next-epoch DIFFUSION holder competition and admin unlock behavior — off-chain/mempool; monitor before broadcast.
