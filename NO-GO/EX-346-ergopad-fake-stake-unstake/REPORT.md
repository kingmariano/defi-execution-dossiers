# EX-346 — ErgoPad — Ergo mainnet

**Verdict:** NO-GO · **Category:** no_go
**Confidence:** HIGH · **State checked at:** 2026-12-30T04:29:36Z / Ergo mainnet height **1949265** (block id `21e698211f1c89a3fd1a36f213a79afa06cf95b3a10de2181fb25e637795b37c`)
**Dossier:** `extractables/executable_now/EX-346-ergopad-fake-stake-unstake.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

The immutable ErgoScript bug is real and still live at fresh height **1,949,265**: `stakeState.es` fails to authenticate `INPUTS(1)` as a stake box or `INPUTS(2)` as the genuine stake-key box, so a forged partial unstake rewrites `totalStaked` from `24,514,691,332` to `1,000`; public `emit` then moves all **18,086,070 base ERGOPAD (180,860.70 ERGOPAD)** from stakePool+emission into the emission box, and public `compound` pays **18,086,070** to the attacker's 1,000-unit stake box. Fresh `ergo-lib 0.28` validation against the exact live ErgoTrees passes all 5 steps; a chain-native EIP-3 signer also builds, signs and validates all **7 real transactions** including the two helper-token mints PoC placeholder IDs cannot provide.

**But this is a decisive NO-GO.** Immediate unstake (25% penalty) yields **13,565,303 base = 135,653.03 ERGOPAD**, which sells into the only deep ERGOPAD/ERG pool for **4.176991 ERG = $0.6368 gross → $0.633 net** after ~0.025 ERG fees/rent; waiting 56 days (maturity **2027-02-24**) removes the penalty and yields 180,870.70 ERGOPAD → **5.541047 ERG = $0.8447 gross → $0.841 net**. Both are far below the **$5** floor. Repatriation is even more decisive: **Rosen Bridge min fee is the greater of $10 or 0.5%** (practical minimum transfer ~64.16 ERG ≈ $9.78) > the entire $0.84 gross; CEX minimums/fees also exceed it. The drain is one-shot (all remaining emission; protocol dead) and not loopable. Min capital on-chain is dust (~$0.0039), but all-in from the ETH treasury is ~$10 (Rosen min fee) / ~$20 practical, with zero recoverable upside.

## 1. Dossier re-derivation against live state

- **Chain / pin:** Ergo mainnet (non-EVM eUTXO; no chain id). Fresh pin height **1,949,265**, block id `21e69821...95b37c`, block timestamp `1798604976459` = `2026-12-30T04:29:36Z` (explorer and node agree; node `/info` currentHeight 1949265). Live preflight re-check at 05:15Z height 1,949,284 shows same boxes unchanged.
- **Live boxes (raw in `evidence/live_state_raw.json`):**
  - `stakeState` box `fd1a5bcebdae25b307e372b820b216fab517bf5989fe4ff06663e672c40201cc`: value 1,000,000 nanoERG; tokens stakeStateNFT 1, stakeToken **999,998,226**; R4 `[24514691332,1095,1774,1740595860900,86400000]`; creationHeight 1,941,068.
  - `stakePool` box `6ee441934310eb07d9123619bfda18607f6a4b75aeba010a965cb94a9136adab`: 1,000,000; stakePoolNFT 1, **ERGOPAD 18,084,994**; R4 `[29300000]`.
  - `emission` box `fe57dcbb79faff6d83e2093c5dabc0b555ae6a460a9cfdf27cec8f8efce57993`: 1,000,000; emissionNFT 1, **ERGOPAD 1,076**; R4 `[26204054477,1094,0,29300000]`.
  - Stake P2S address `3eiC8ca...` (428-byte ErgoTree); blake2b256 `25b7486b1a78647ad7d50a287e5e958b4e452a4bc86938c94218d706bc377ff0` computed from node `/script/addressToTree` and found embedded in the live stakeState box ergoTree. Token metadata: ERGOPAD `d71693c4...e413`, **decimals 2**, emissionAmount 40,000,000,000 base = 400M tokens.
- **Bug path in deployed scripts (`evidence/source` in dossier / contracts in `research/.../poc-data/contracts`):** In `stakeState.es` unstake branch: `INPUTS(1)` only needs `R4[0] == SELF.R4[1]` and `R4[1]` arbitrary; its script/token provenance is never checked; `INPUTS(2)` only needs a token whose id equals `INPUTS(1).R5`; `tokensInInputs/tokensInOutputs` count only ERGOPAD; `unstaked = SELF.R4[0] - OUTPUTS(0).R4[0]` attacker-chosen; partial output `OUTPUTS(2)` script is unconstrained. `emission.es` compound trusts `emission.R4[0]` as denominator and pays `stakeBox.tokens(1)._2 * emission.R4[3] / emission.R4[0]`, with no stake-box provenance beyond `tokens(0)==stakeTokenID` and `R4[0]==emission.R4[1]`.
- **Live validation proof:** `evidence/poc_run.log` (fresh at height 1,949,265): `STEP 0_stake VALID`, `STEP 1_fake_unstake_lower_total VALID` (total=1000, unstaked=24,514,691,332, fake_remaining=5,485,308,668), `STEP 2_emit_drain_pool VALID` (18,086,070), `STEP 3_compound_drain_emission VALID` (reward=18,086,070), `STEP 4_unstake_withdraw VALID` → **13,565,303 units (135,653.03 ERGOPAD)**, penalty 4,521,767, state total 11,212,854. `evidence/signer_selftest.log`: chain-native signer builds/signs/**validates with proofs** all 7 real txs (M1/M2 helper token mints + 5 exploit txs) against exact deployed trees.
- **No upgrade/pause/role gate:** Ergo UTXO contracts immutable; no admin, no oracle, no signature beyond attacker's own boxes. Path still reachable.
- **Difference table dossier vs live:**

| Item | Dossier at 1,948,227 | Live at 1,949,265 | Difference / impact |
|---|---|---|---|
| stakeState/pool/emission box ids & balances | `fd1a5bce...`, `6ee44193...`, `fe57dcbb...`; 24514691332 / 18084994 / 1076 | identical | unchanged |
| Deep ERGOPAD/ERG pool | box `3dcccfdb...` 272.872579254 ERG / 8,690,765.94 ERGOPAD | box `075dd21b...fcbf1` 272.729188165 ERG / 8,695,398.97 ERGOPAD; shallow `9f9d786a...` 0.155905 ERG / 5,003.19 ERGOPAD | Dossier pool box id stale (pool advanced); reserves slightly changed; output nearly same |
| Immediate economics | economics text says selling 180,870.70 ERGOPAD ≈ 5.6 ERG ≈ $0.85, mixing in the 25%-penalty immediate step | immediate 135,653.03 ERGOPAD → **4.176991 ERG = $0.6368 gross / $0.633 net**; 8-week 180,870.70 ERGOPAD → **5.541047 ERG = $0.8447 gross / $0.841 net** | Dossier conflates immediate vs 8-week; immediate is $0.637 |
| Transaction count / PoC inputs | 5 txs; fakeBox uses synthetic token IDs `0x…01`/`0x…02` | Real chain cannot have those placeholder UTXOs; attacker must mint two helper tokens (30B units each) first → **7 txs**; signer selftest validates this real path | +2 txs, +0.0022 ERG fees; bug unchanged |
| ERG price | ~$0.1525 (2026-12-28) | $0.152451 CoinGecko at capture ($0.154596 at 05:15Z; DefiLlama $0.152172) | ~same |
| Verdict | executable_now (~$0.84 positive) | **NO-GO** max $0.841 < $5; Rosen min $10 > gross; one-shot | economic blocker, not code |

## 2. Cross-chain funding and repatriation (ETH treasury)

- **ETH → Ergo (ERG gas + 10 ERGOPAD stake):** Primary route **Rosen Bridge** (Ergo-centric bridge with documented Ergo↔Ethereum support; `docs.ergoplatform.com/eco/rosen`, `app.rosen.tech`). Fee per FAQ: **greater of $10 or 0.5% of transfer value, plus network fees**; third-party tracker lists practical minimum transfer **~64.16 ERG (~$9.78)**, typical settlement ~2h; Guard set is a federated multisig with RSN/ERG collateral and no listed audits. **Exact live ETH→ERG quote UNVERIFIED** (app quote not queried). Fallback: CEX supporting ERG on Ergo (Gate/KuCoin/MEXC etc — listings/withdrawal min/fees **UNVERIFIED**; KYC; withdrawal minimum > 5.54 ERG output). All-in min capital from ETH treasury ≈ **$10.01** (Rosen min) to ~$20 practical. On-chain-only min capital if already holding ERG ≈ **0.0253 ERG = $0.0039** (1001 base ERGOPAD ~$0.00005 + 0.025 ERG fees/rent).
- **Ergo → ETH (repatriate ERG):** sell ERGOPAD into deep pool `075dd21b...` → 4.177 ERG immediate or 5.541 ERG after 8 weeks; then Rosen ERG→ETH (min $10 fee, practical min ~64.16 ERG > 5.54 ERG) or CEX ERG deposit → trade ERG/USDT → ETH withdrawal (min/fees exceed output). **Gross $0.637/$0.845 cannot cover any bridge/CEX minimum; realizable value after funding/repatriation ≤ $0 (net before bridge $0.633/$0.841).**
- **Bridge/asset risk:** Rosen guards are a federated multisig; no audits listed. No canonical Ethereum↔Ergo trustless bridge found.

## 3. Private mempool / front-running

- **No private mempool exists on Ergo.** There is no Flashbots/MEV Blocker/builder/private relay; transactions propagate over public P2P node mempools/peer gossip (own node preferred). Mitigation: run your own Ergo node/peer, submit each tx directly to connected peers immediately, and monitor UTXO/mempool; wait only if choosing 8-week penalty-free route.
- **Copycat/front-run:** the 5-step exploit and its ledger state changes are visible once submitted; a competing bot could copy the sequence and capture the 18,086,070 base emission (tiny ~$0.64–$0.84). No private inclusion guarantee. Because profit is <$1, economic incentive for a copycat is low; partial execution (e.g., S1 forged unstake lands but emit/compound does not) corrupts totalStaked to 1000 and leaves the emission sitting for the next person to call emit+compound — **do not partially execute**; sign/broadcast sequentially and re-verify each state. Wait-56-day option adds state-change risk (anyone can stake/unstake/emit/compound; boxes must be re-fetched and recomputed).

## 4. Flashloan feasibility

Ergo is a non-EVM eUTXO chain with **no atomic flashloan market** (no Aave/Balancer/Euler/etc.; there is no transaction-level revertable multi-call borrowing primitive). Tested hypotheses with numbers:

1. **Atomic flashloan of required asset:** no provider exists on Ergo; required assets are 10 ERGOPAD (1000 base) stake + ~0.025 ERG fees/rent. Even if borrowed, the exploit is a **5-step sequential UTXO chain across separate txs** (each tx consumes outputs of the previous, and emit/compound/state checkpoints depend on landed boxes), so it cannot be repaid atomically in one tx. No lender to name; `flashloan_feasible=false`.
2. **Acquisition-only flashloan:** not applicable; no lender on Ergo. Required acquisition is 10.01 ERGOPAD (1001 base ≈ **$0.000048**) + 0.025 ERG (**$0.0038**) = **$0.0039** total — capital is dust, flashloan unnecessary.
3. **LP/receipt/PT token flashloan:** no such token exists for ERGOPAD; the DEX pools are constant-product UTXO boxes, no receipt tokens; not applicable.
4. **Flashloan + collateralized loop:** no lending/borrowing market or collateral position; not applicable (attacker capital dust, no debt).
5. **Cross-chain / non-atomic variant:** non-atomic by construction (5–7 sequential UTXO txs over minutes/blocks); best funding is self-funded ERG dust (if already on Ergo) or Rosen/CEX (min $10, uneconomic).
- **Final determination: impossible to flashloan atomically (no Ergo lender + multi-tx UTXO state dependency); unnecessary for capital (required capital $0.0039 on-chain). Capital is not the blocker — realized value and bridge cost are.**

## 5. Minimum capital and loopability

- **All-in minimum capital:** on-chain dust **$0.0039** (1001 base ERGOPAD + 0.025 ERG conservative fees/rent for 7 txs); from ETH treasury **~$10.01** (Rosen min fee $10; practical ~$20 because ~64.16 ERG practical minimum). Fits $500; capital not binding.
- **Loopability:** **not loopable, one-shot.** The exploit drains all remaining protocol emission (18,084,994 in stakePool + 1,076 in emission = 18,086,070 base = 180,860.70 ERGOPAD) in one sequence; after S2/S3 pool/emission hold 0 ERGOPAD and state is corrupted. Protocol is dead (DefiLlama deadFrom 2026-03-01, API DNS dead) with no new inflow. `loops=0`.
- **Cumulative / time curve:** immediate S4: net **$0.633**; wait 56 days for 0 penalty: net **$0.841** (increase +$0.208). If other actors advance stake/emit boxes, signer must recompute against current state; no way to accrue more than 18,086,070 base protocol emission. Break-even vs $5 requires ≥~32.8 ERG output (≈5.9× the 5.54 ERG cap) or ERG price ~$0.90+ (5.9×) AND a bridge <$1; neither exists.

## 6. Maximum profit and siblings

- **Optimized exit:** only two ERGOPAD/ERG pools found via Spectrum/ErgoDEX v1 template (286 live pools); deep pool reserves 272.728188165 ERG / 869,539,897 base ERGOPAD. Constant-product with 0.3% fee: immediate 135,653.03 ERGOPAD → **4.176979 ERG** deep-only, **4.176991 ERG** optimal split (4,514.9 base to shallow) = **$0.6368 gross**. 8-week 180,870.70 ERGOPAD → **5.541047 ERG** optimal = **$0.8447 gross**. Shallow pool (0.155 ERG) adds ≤0.000014 ERG.
- **Costs:** 7 txs × 0.0011 ERG fee = 0.0077 ERG; 0.01 ERG box-rent buffer → **0.025 ERG = $0.00381**. Net now **$0.6330**; max **$0.8409**. Capped by shallow exit depth, not extraction ability.
- **Sibling table:**

| Target | Chain / address | TVL / liquidity | Est. extractable now | Status / evidence |
|---|---|---|---:|---|
| Primary stakeState/stakePool/emission | Ergo / `fd1a5bce...`, `6ee44193...`, `fe57dcbb...` | 18,086,070 base ERGOPAD emission; exit ≤5.541 ERG | $0.633 immediate / $0.841 8w | live bug validated; NO-GO economics |
| 1,774 user stake boxes | Ergo / P2S `3eiC8ca...` | ~245M ERGOPAD staked | $0 | not spendable without each user's key-box token (unique token IDs in user P2PK wallets); PoC leaves untouched |
| ERGOPAD/ERG DEX pools | Ergo / `075dd21b...` (272.73 ERG / 8.695M ERGOPAD), `9f9d786a...` (0.155 ERG / 5,003 ERGOPAD) | ~$41.6 total ERG | $0 | exit cap only; not a target |
| Native ERG in three singleton boxes | Ergo | 0.001 ERG ×3 = $0.00046 | $0 | state selfReplication fixes output value; pool/emission min value; negligible |
| stakeToken (999,998,226 in state) | Ergo / `1028de73...` | no market/pool | $0 | accounting token conserved; not extractable |
| Other ErgoPad chains/deployments | — | — | $0 | none found; repo commit `97886c2`, DefiLlama dead; no sibling factory |
| Duplicate check | 416 `pocs/INDEX.csv` + prior reports | — | — | only EX-73 (Phoenix Ergo, different contracts) shares chain Ergo; no overlap with EX-400/401 vs EX-51, EX-371 vs EX-150, or EX-347 |

## 7. Timing, locks and maturity

- **Gate:** none for the first 4 steps (all permissionless cranks/script paths, executable now). Only timing element is `stakeState.es` unstake penalty schedule based on stake box `R4[1]` (stakeTime): immediate (timeInWeeks 0) penalty = **25%**; 2–4 weeks 20%; 4–6 weeks 12.5%; 6–8 weeks 5%; ≥8 weeks **0%**.
- **Maturity:** stakeTime is set in the stake tx (~2026-12-30); 8 weeks = **56 days → 2027-02-24**. Profit at maturity: gross 5.541047 ERG ($0.8447), net $0.8409. Immediate profit: gross 4.176991 ERG ($0.6368), net $0.6330. Waiting 56 days risks state advancement/race and does not change the <$5 conclusion. No way to shorten penalty schedule except wait (stake branch enforces `R4[1] >= blockTime - 30min`, cannot backdate 8 weeks); smaller partial unstake bears same penalty on unstaked amount; no secondary market for stake boxes (ownership key token in wallet).
- **Dated calendar:** T0 today 2026-12-30: acquire 1001 base ERGOPAD + 0.025 ERG (~$0.004 if already on Ergo, or $10+ via Rosen) → mint 2 helper tokens → stake 1000 base (stakeTime T0) → forged unstake total 1000 → emit (checkpoint 1096) → compound → immediate unstake (25% penalty) same day, or wait until **2027-02-24** for 0 penalty → sell ERGOPAD to ERG in deep pool → Rosen/CEX ERG→ETH (fee ≥$10 > gross; not economic).

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract: immutable ErgoScripts; live trees validated; no upgrade/pause/role; helper token mint path works | L | L | Fresh `ergo-lib` validation of 5 unsigned + 7 signed txs against exact trees; preflight checks box ids/hash | Low |
| Market/liquidity: only 2 shallow pools; 180,870 ERGOPAD moves price to 5.54 ERG; ERG price ~$0.15 | H | H | Size against pool reserves; exact arithmetic; NO-GO | High; caps value <$1 |
| Execution / non-atomic race: 5–7 sequential txs; someone may advance state/emit/compound; partial S1 leaves corrupted state and emission for next actor | M | H | Signer validates each tx and re-fetches state; do not partially execute; low copycat incentive (<$1) | Medium high |
| MEV/front-run: public P2P mempool, no private relay; copycat can mirror sequence | M | M | Own node, immediate sequential submission, monitor; profit <$1 | Medium |
| Bridge/custody: Rosen federated guard multisig, $10 min + network fees, ~2h, no audits listed | H | H | Do not bridge; if used, small test/fallback CEX; UNVERIFIED live quote | High cost dominates |
| Regulatory/legal: CEX KYC/sanctions, exploit of abandoned token | L | M | NO-GO; no funds move | Low |
| Counterparty/admin: no admin in contracts; ErgoPad off-chain dead; no privileged dependency | L | L | Immutable protocol boxes only | Low |
| Token behavior: ERGOPAD 2 decimals; helper token IDs must sort fake0<fake1; state amounts dynamic; stakeToken no market | M | M | Signer mints two tokens and sorts; live state checks; abort if state total ≥30B fake amount | Low |
| Wait/opportunity (8w): state may change or other actors act; $0.84 still <$5; 0.025 ERG locked/dust | M | M | Prefer immediate if ever executing (lower race); recompute at execution; NO-GO | Medium |

**Worst-case loss:** on Ergo-only play, ~0.025 ERG ($0.0039) transaction fees/rent + helper-token box dust (~0.002–0.003 ERG) ≈ **≤$0.01**; if using Rosen/CEX to fund, **$10+ fee** is unrecoverable and dominates the $0.84 gross (net loss ~$9+). No user principal or approvals at risk; no lock beyond chosen 56-day wait.

## 9. Execution package

- `broadcast/README.md` — addresses, live boxes, exact commands, expected output, abort conditions, explorer links, private-mempool route, cross-chain routes, rollback.
- `broadcast/run.sh` — guarded wrapper: default `--dry-run` runs read-only `preflight_live.py`; `--simulate` runs offline exact-tree validator (`cargo run --bin ergopad-poc`); `--sign-dry-run` builds/signs/validates 7 live txs without sending; `--broadcast` requires `CONFIRM_BROADCAST=YES_EX346` + `ALLOW_NOGO_EX346=YES` + `ATTACKER_MNEMONIC` + `ERGO_NODE_URL`.
- `broadcast/submit.sh` — explicit double-confirmation entrypoint.
- `broadcast/preflight_live.py` — stdlib live state verification + economics; prints NO-GO.
- `broadcast/tx_plan.json` — full 7-step tx/register/token/fee plan and prerequisites.
- `broadcast/ergo_poc/` — Rust `ergo-lib 0.28`: `src/main.rs` (5-tx PoC validator), `src/bin/signer.rs` (EIP-3 key from env at `m/44'/429'/0'/0/0`, live fetch from node/explorer, mint helper tokens, build/sign/validate 7 txs, sequential node submit with output-box wait only in `--broadcast`, never prints key), `Cargo.toml`, `Cargo.lock`; `poc-data/` pinned fixture.
- Exact commands:
  ```bash
  cd execution-campaign/reports/EX-346-ergopad-fake-stake-unstake/broadcast
  ./run.sh --dry-run          # live read-only preflight, no key/tx; prints NO-GO
  ./run.sh --simulate         # offline 5-tx exact-XErgoTree validation (cargo)
  # signed/live paths require env only (never files):
  # export ATTACKER_MNEMONIC=... ERGO_NODE_URL=... ERGO_API_URL=... [ERGO_NODE_API_KEY=...]
  # ./run.sh --sign-dry-run
  # export CONFIRM_BROADCAST=YES_EX346 ALLOW_NOGO_EX346=YES
  # ./submit.sh --broadcast   # NOT RECOMMENDED: NO-GO
  ```
- Expected preflight (`evidence/preflight_live.log`): height/block, box ids/R4/tokens, ERGOPAD total 180,860.70, pools, `NO-GO: max net ... $0.85 < $5; Rosen min $10 > gross; one-shot`. Expected simulate (`evidence/poc_run.log`): 5×VALID + `EXPLOIT COMPLETE ... 13565303 units`. Expected signer selftest (`evidence/signer_selftest.log`): 7×`SIGNED_VALID`, `SELFTEST_OK`. Abort conditions: box id/register/hash mismatch, unfunded attacker (verified in `signer_live_fetch_abort.log`), insufficient ERG funding, validation failure, missing env confirmations.
- **Rollback/exit:** no state change from dry-run/simulate. If M1/M2 land only, abort loses dust; if S1 lands without S2/S3, state total is 1000 and emission remains in pool/emission for anyone to emit+compound — do not stop midway; if S4 lands, attacker has 13,565,303 base ERGOPAD (~$0.64) in wallet; sell via deep pool → 4.177 ERG; no approvals to revoke.

## 10. Verdict and reasoning

**NO-GO / `no_go`.** The ErgoScript exploit is genuine, permissionless and live at height 1,949,265 (validated unsigned 5-tx and signed 7-tx against exact deployed ErgoTrees), and on-chain capital is dust (~$0.0039). But the **single blocking fact is economic:** all remaining extractable protocol value is 180,860.70 ERGOPAD, which at live prices and thin exit liquidity (deep pool 272.73 ERG / 8.695M ERGOPAD) realizes only **4.176991 ERG = $0.6368 gross / $0.633 net immediate** (25% penalty) or **5.541047 ERG = $0.8447 gross / $0.841 net after 56 days (maturity 2027-02-24)** — both far below the **$5** GO floor. Repatriation is worse: **Rosen Bridge min fee $10 (or 0.5%) and practical minimum ~64.16 ERG > the entire $0.84 gross**; CEX minimums also dominate. The drain is one-shot (protocol emission exhausted; ErgoPad dead) and not loopable; flashloan is impossible (no Ergo lender + multi-tx UTXO dependency) and unnecessary (dust capital). Dossier errors corrected: stale pool box id `3dcccfdb...`; immediate vs 8-week quantities conflated (immediate is 135,653.03 ERGOPAD → 4.177 ERG/$0.637, not 5.6 ERG/$0.85); real chain needs 2 helper-token mints (7 txs vs 5) because PoC synthetic token IDs `0x…01/0x…02` cannot exist directly. What would change the verdict: exit depth/price ≥~5.9× (so gross ≥$5) together with a bridge/CEX route costing <$1, or a much larger ERGOPAD emission/liquidity balance; a cheaper bridge alone ($0.84 gross still <$5) would not suffice.

## 11. Evidence index

- `evidence/live_state_raw.json` — raw explorer/node reads at height 1,949,265: node info, 10 headers, boxes by NFT responses, ERGOPAD pool boxes via pool template, token metadata, CoinGecko/DefiLlama ERG & ETH prices.
- `evidence/calculations.json` / `calculations.md` — exact reserves, pool math, immediate vs 8-week outputs, fees/rent, min capital, maturity date, economics.
- `evidence/poc_run.log` — fresh 5-step exact-ErgoTree validation at height 1,949,265.
- `evidence/signer_selftest.log` — 7 signed+validated txs (helper mints + 5 exploit) against exact trees using test mnemonic env; no secret in file.
- `evidence/signer_live_fetch_abort.log` — live node/explorer fetch and clean abort on unfunded attacker address (negative control).
- `evidence/preflight_live.log` — live preflight at 05:15Z (height 1,949,284; same boxes; updated ERG price; NO-GO).
- `evidence/dossier_reconciliation.md` — item-by-item dossier vs live differences.
- `evidence/pools` data embedded in `live_state_raw.json`: deep `075dd21b...` / shallow `9f9d786a...`.
- `evidence/bridge_routes.json` / `bridge_routes.md` — ETH↔Ergo Rosen/CEX routes, fee/minimum evidence, UNVERIFIED exact live quote.
- `evidence/siblings.json`, `duplicate_check.json`, `negative_controls.md`, `unverified.md`.
- Broadcast fixtures: `broadcast/poc-data/{stakeState,stakePool,emission,headers_node,info_node}.json`, `stakeTree.hex`, `broadcast/tx_plan.json`.
