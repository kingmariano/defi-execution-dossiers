# EX-108 — Chest Finance — Solana

**Verdict:** NO-GO · **Category:** no_go
**Confidence:** HIGH · **State checked at:** 2026-12-24T19:54:09Z (slot 485,521,275; block height 463,522,000)
**Dossier:** `extractables/conditional/EX-108-chest-finance-cross-market-exercise.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

The cross-market `exercise_chest` bug is **real and still live** on Solana program
`E9vP6o8Cn77GZqnbhQjagXjFChda9f4KtDsa9TrsB37t` at fresh slot 485,521,275 (ELF sha256
unchanged, chest `6euP…` still Resolved, vaults still funded). Fresh read-only mainnet
simulation still burns `387,211,457,188` FRgVZW contracts from public holder `2HCaf…` and
pays `387,211,457,155` raw CASH (`err: null`, 36,215 CU), and burns `2,316,543,788` to pay
`2,316,543,787` raw FIDA.

**It is NO-GO because the required asset cannot be obtained by an unprivileged actor.**
The resolved-chest contract mint `FRgVZW…` has only **2 holders** (external wallets
`2HCaf…` and `7b48D8…`), no DEX/OTC/lending market (Jupiter `TOKEN_NOT_TRADABLE`,
DexScreener `pairs: null`), and both live Funding-state chests revert
`ExceededMaxContracts` to `fund_chest` at fresh state (`EXJEr…` minted
952,143,127,053 = full; `4W1AY…` minted 51,187,641,683 = full). The dossier's claimed
permissionless acquisition path is therefore exhausted.

The dossier's economics are also wrong. Live realizable exit for the CASH vault is **$0**
(no market; Jupiter says not tradable), not ~$842.9; soETH is **not** ~$0 — the full
3.26925 soETH vault quotes **$379.425118 USDC** through Jupiter; FIDA only quotes ~$0.10
for 10 FIDA and returns `NO_ROUTES_FOUND` at 100 FIDA (theoretical direct Raydium pool
exit ~$24.55, UNVERIFIED). **Expected net now = $0. Maximum realizable now = $0**
(conditional gross exit if the holder gate were somehow satisfied ≈ $379 verified with
soETH, ~$404 including theoretical FIDA direct pool; CASH $0). Min capital if tokens were
already controlled ≈ **$0.12** (ATA rent + tx fee), but the gate blocks execution.

## 1. Dossier re-derivation against live state

Pinned fresh slot **485,521,275** (finalized), block height **463,522,000**, blockTime
`1798142049` = 2026-12-24T19:54:09Z; programdata ELF sha256 recomputed from
`getAccountInfo` at fresh pin:
`c0c8767d0f8fa119cf0335b2b298a40d3087c60ed96eb47b01e7dd0639176106` (matches dossier).
Program owner `BPFLoaderUpgradeab1e…`, upgrade authority `HrKUX…` (10.313442680 SOL).
State `4Temug…` owner = program, manager `3Sr6Q9rwKEVYdt7shYTHF9dsgSWSbrPf4iHJBkkLJXn`,
markets `616X…` = State.chestMarkets. Raw reads saved in `evidence/live_chain_state.json`.

The planted proof is the resolved Chest `6euP7UwiBgyBBXzQxNHLhpWFXHcB5NdX1k6YbAv6p27t`
(state byte 4 = Resolved, `contractMint = FRgVZW…`, `mintedContracts = 8,373,450,000,000`,
`maxPayout = 8,373,449,999,297`, `yieldIndex = 18,435,995,121,802,552,693`). At fresh pin
the seven market vaults are: CASH `5Q4h5…` **387,211,457,155** raw; FIDA `Jz2wQ…`
**2,316,543,787** raw; soETH `DWstpc…` **3,269,250** raw; soBTC `6C2Je…` **6,426,961**
raw; mSOL `HMxCC…` **0**; USDC `46WZ…` **0**; SOL placeholder `2HYk…` **0** (stateSigner
holds 0 lamports). Extra USDC account `A5d3G…` holds 3,680,405 raw but is not a
`Markets[i].vault` and is rejected `InvalidChestMarket` (custom 301).

Bug path re-verified in the deployed program from the rejection/acceptance behaviour:
`exercise_chest` burns the passed `contractMint`/`contractTokenAcc` and pays
`floor(amount * chest.maxPayout / chest.mintedContracts)` from the caller-supplied
`vault`, checking only that `vault` is one of the seven registered market vaults (wrong
mint rejected custom 321 = `InvalidMint`; wrong non-market vault rejected 301; wrong
authority rejected SPL Token error 4 owner mismatch). It never checks that the chest's
market/chain equals the vault's market index.

### Dossier vs live difference table

| Dossier claim (pin 484,988,064) | Fresh live observation (slot 485,521,275) | Difference / assessment |
|---|---|---|
| Program ELF sha `c0c876…` | same sha `c0c876…` | unchanged |
| Vaults CASH 387,211,457,155; FIDA 2,316,543,787; soETH 3,269,250; soBTC 6,426,961; mSOL/USDC 0 | identical | unchanged |
| FRgVZW supply 4,157,890,223,917; 2 holders 3,644,440,223,917 + 513,450,000,000 | identical; holder count 2; sum equals supply | unchanged; gate is external key control |
| "Only Funding-state chest is EXJEr… fully funded" | **Two** Funding-state chests: `EXJEr…` (market 1 chain, minted 952,143,127,053) and `4W1AY…` (market 4 chain, minted 51,187,641,683); both revert ExceededMaxContracts (custom 308) to `fund_chest`; 268 Resolved, 7 Depositing, 1 Active (`8jE1…`), 2 Funding | dossier missed second Funding chest; conclusion (minting exhausted) is reinforced |
| "historically obtainable permissionlessly via fund_chest on a Funding chest" | fresh simulations of `fund_chest` on both Funding chests: any contracts amount with non-zero purchase price → `ExceededMaxContracts`; tiny 1 contract → `InvalidArgument` (price 0). No mint possible | **dossier gate is not currently manufacturable** |
| CASH valued ~$842.9 implied by DefiLlama TVL | CASH has no DEX pairs on DexScreener and Jupiter returns `TOKEN_NOT_TRADABLE` | **wrong valuation**: realizable value $0 |
| FIDA ~$24.48 at $0.010568 | Jupiter 1 FIDA → $0.010728; 10 FIDA → $0.09917; ≥100 FIDA → `NO_ROUTES_FOUND`; DexScreener shows ~$3.3k main Raydium pool; direct-pool theoretical exit for 2,316.54 FIDA ≈ $24.55 (UNVERIFIED) | aggregator exit ≤ ~$0.10; direct-pool value theoretical only |
| soETH ~$0 (legacy Sollet, illiquid) | Jupiter full-vault quote (3,269,250 raw) → **379,425,118 raw USDC = $379.425118**; top soETH pool ~$285k liquidity, price ~$116.57–117 | **dossier wrong**: soETH is the only verified substantial exit |
| soBTC ~$0 | DexScreener mark $75.79–76.62 across ~10 small pools (~$10k total), but Jupiter `NO_ROUTES_FOUND` even for 1 soBTC | mark ~$492 but exit UNVERIFIED; not counted |
| Net extractable ≈ $867 | verified conditional exit ≈ $379 (soETH) + theoretical FIDA ~$24.55; CASH $0; soBTC unverified; **realizable now $0** because holder tokens unobtainable | dossier overstates and misallocates values |

## 2. Cross-chain funding and repatriation (ETH treasury)

Ethereum is the treasury chain. Required routing for any attempt:

- **ETH → Solana:** deBridge DLN (flat 0.001 ETH + 0.04%, native SOL output, ~<30 s)
  or Mayan Swift (~1 min, quote includes solver fee, no fixed protocol fee) or Wormhole
  Portal (0% protocol fee, 5–20 min, delivers wrapped ETH/asset then swap); fallback:
  CEX withdrawal (KYC, Coinbase/Binance ETH→SOL). Gas-token acquisition: deliver native
  SOL via deBridge/Mayan; only ~0.0021 SOL (~$0.12) is needed for ATA rent + fees.
- **Solana → ETH:** deBridge DLN (0.015 SOL flat + 0.04%, native ETH/asset), Mayan Swift,
  Wormhole Portal, or Circle CCTP for USDC (standard ~15–19 min, fast 0–0.13%); fallback
  CEX deposit. Exit assets first on Solana: CASH has **no route**; FIDA Jupiter/DexScreener
  route only for tiny size (direct Raydium FIDA/RAY pool exists); soETH Jupiter full quote
  $379.43 USDC then CCTP/deBridge USDC→Ethereum; soBTC no Jupiter route.
- **Net repatriated value:** with no accessible tokens, $0. If tokens were held and soETH
  sold, ~$379.43 minus Jupiter swap fee/slippage already in quote and bridge fee
  (~$0.5–1.5) ≈ **$378–379** net to Ethereum treasury; FIDA adds at most ~$20 if direct
  pool works; CASH adds $0. Fixed bridge/CEX costs do not flip the NO-GO gate.

## 3. Private mempool / front-running

Solana has **no private mempool**; transactions are forwarded to the leader via RPC.
Mitigation: single atomic instruction (burn + transfer reverts together on failure),
direct stake-weighted RPC, optional Jito bundle with tip for landing reliability.
Copycat analysis: a searcher observing a live `exercise_chest` transaction can only copy
it if it controls FRgVZW tokens. There are only 2 FRgVZW holders and no market to buy
from; a copycat cannot fabricate the required token account balance. If a holder ever
submitted such a tx, another holder could race via higher priority fee to empty the same
vault, sharing the limited vault value; the two holders are the only parties with the
asset. Worst-case loss to a fresh actor is only the ~5,000 lamport tx fee (~$0.0003).

## 4. Flashloan feasibility

All hypotheses tested against live state; **the required asset is the resolved-chest
contract token FRgVZW, not SOL/USDC**:

1. **Atomic flashloan of required asset (FRgVZW):** impossible. FRgVZW has 2 holders
   (external wallets, not lending pools), no Jupiter route (`TOKEN_NOT_TRADABLE`), no
   DexScreener pairs, no AMM pool or lending market to borrow from. There is no Aave/
   Solend/MarginFi/Kamino/Morpho market for this 0-decimal legacy contract token. Exact
   live supply 4,157,890,223,917 held entirely in `9g4Wk…` (3,644,440,223,917) and
   `DynNoi…` (513,450,000,000) — no protocol-owned liquidity.
2. **Acquisition-only flashloan (borrow SOL to buy FRgVZW):** impossible; there is no
   DEX/order book to buy FRgVZW at any price. Flash-borrowing CASH/FIDA/soETH cannot be
   burned by `exercise_chest` because contractMint must equal the chest's contractMint
   (fresh test burning 79BUf tokens with chest 6euP reverted custom 321 `InvalidMint`).
3. **LP/receipt/PT token flashloan:** not applicable — Chest v1 has no LP/receipt or
   principal-token; the claim tokens are per-chest 0-decimal SPL mints. No PT/LP market
   exists for FRgVZW.
4. **Flashloan + collateralized loop:** not applicable — no lending venue accepts FRgVZW
   or the vault assets as collateral on Solana for this legacy protocol; no loop.
5. **Cross-chain/non-atomic variant:** FRgVZW exists only on Solana mainnet;
   `fund_chest` is the only permissionless mint path and both Funding chests are full
   (`ExceededMaxContracts` confirmed by simulation at fresh slot); activating a new
   chest requires manager `3Sr6Q…` signature. The only non-atomic acquisition is a
   bilateral transfer/purchase from the 2 holders, which is not permissionless and no
   price/market exists.
6. **Final determination:** **impossible** due to no obtainable contract-token asset
   (not flashloan-fee limited). If a holder already held FRgVZW, no flashloan would be
   needed (capital is dust: ~0.002044 SOL = **$0.123**), but that precondition cannot be
   met by a fresh actor.

## 5. Minimum capital and loopability

- Fresh actor executable minimum: **not executable** (gate blocked). If it controlled
  FRgVZW tokens: one destination ATA rent 0.00203928 SOL (refundable on close) + tx fee
  ~0.000005 SOL = **0.00204428 SOL ≈ $0.1226** at SOL $59.9516; far below $500.
- No lock/maturity and no flashloan fee needed (`flashloan_fee_usd = 0`).
- Loopability: **not loopable** by a fresh actor. For a holder, each vault is drained
  once (vault reaches 0); the 2 holder balances total 4,157,890,223,917 FRgVZW, enough to
  empty all four funded vaults in one or two transactions; after vaults are empty there
  is no further value. Binding constraint is the 2 external holder signatures, not
  capital. No compounding loops exist.

## 6. Maximum profit and siblings

Live vault optimization (conditional on holder tokens; exit checked live):

| Market/vault | Chain asset | Live raw balance | Verified live exit USD | Status |
|---|---|---:|---:|---|
| 5 `5Q4h5…` | CASH (6 dec) | 387,211,457,155 | **$0** (Jupiter not tradable; no DexScreener pairs) | drainable in simulation; no realizable exit |
| 6 `Jz2wQ…` | FIDA (6 dec) | 2,316,543,787 | ~$0.10 aggregator (≥100 FIDA no route); ~$24.55 direct Raydium theoretical UNVERIFIED | drainable; liquidity too thin for full size |
| 2 `DWstpc…` | soETH (6 dec) | 3,269,250 | **$379.425118** (Jupiter full-vault quote) | drainable; deep pool (~$285k) |
| 3 `6C2Je…` | soBTC (6 dec) | 6,426,961 | mark ~$492 (6.427 × $76.62) but Jupiter no route; DexScreener ~$10k across 10 small pools | exit UNVERIFIED |
| 1 `HMxCC…` | mSOL | 0 | $0 | already drained 2026-09-23 |
| 4 `46WZ…` | USDC | 0 | $0 | already drained 2026-09-23 |
| extra `A5d3G…` | USDC | 3,680,405 | $0 via this path | rejected `InvalidChestMarket` (not a market vault) |

Arithmetic: CASH 387,211.457155 × $0 = $0; soETH quote output 379,425,118 raw USDC =
$379.425118; FIDA direct pool: 1,324.5403 RAY quote side × 2,316.543787 / (154,273 +
2,316.543787) ≈ 19.6 RAY ≈ $24.55 before 0.25% fee (UNVERIFIED); soBTC 6.426961 ×
$76.6246 = $492.44 mark (UNVERIFIED exit). **Maximum extractable right now = $0**
(gate not obtainable). Conditional verified exit upper bound ≈ **$379** (soETH), or
~$404 if the FIDA direct Raydium pool actually fills full size.

Sibling/duplicate check: Chest Finance is a single Solana program; no other chain
deployment was found in the dossier or on-chain. Sibling markets 0–6 are the same
`Markets` PDA `616X…`; markets 1 and 4 are already empty. `pocs/INDEX.csv` contains only
EX-108 for Chest Finance; no `execution-campaign/reports/EX-01…EX-83` report covers this
protocol. No duplicate overlap.

## 7. Timing, locks and maturity

No lock or maturity: chest `6euP…` is already Resolved (state 4), expiry stored at
~1,790,878,342 (past), so exercise is callable immediately. The gate is not a date but
the holder-token precondition; next Funding chest activation is manager-only and
unscheduled. Execution calendar: T0 = holder signs (not controllable) → same transaction
burn + vault payout (~36k CU) → immediate Jupiter swap of soETH/FIDA → bridge to Ethereum
(deBridge/Mayan/CCTP, seconds–minutes). Since T0 cannot be manufactured, no profitable
dated calendar exists. `maturity_days = 0`, `maturity_date = ""`.

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract: exercise rejects wrong mint/authority/state | M | H | Verified deployed ELF hash; simulations succeed only with matching FRgVZW mint and owner authority; preflight aborts on state/hash change | Protocol upgrade by `HrKUX…` could pause/fix; no notification guarantee |
| Market/exit: CASH has no DEX route; FIDA liquidity thin | H | H | Do not count CASH; quote soETH/FIDA live before any action; CASH realizable $0 | Slippage/no-fill; soBTC route absent |
| Execution: RPC congestion / priority fee / tx failure | M | L | Atomic simulate; direct RPC or Jito; 5,000 lamport base fee; retry with fresh blockhash | Failed tx costs fee only |
| MEV/front-running: copycat holder races same vault | L | M | Single atomic tx; Jito bundle; both holders are the only parties able to copy | One holder can preempt another; fresh actor cannot |
| Bridge: deBridge/Mayan/Wormhole/CCTP contract or counterparty delay | L | M | Small size ($<400); use multiple bridges; CEX fallback; canonical/ported USDC CCTP | Bridge fee/slippage; delayed or wrapped asset |
| Regulatory/legal: sanctions/CEX KYC; legacy Sollet assets | M | M | Non-custodial Jupiter/DEX; avoid CEX if restricted; OFAC screening | Token delisting/geo restrictions |
| Counterparty/admin: upgrade authority `HrKUX…` and manager `3Sr6Q…` | M | H | Read-only monitoring; no admin path used; script checks ELF hash and chest state | Upgrade/fix could disable path at any time |
| Token behavior: FRgVZW is non-tradable, 0 decimals, only 2 holders; `fund_chest` exhausted | H | H | Decisive NO-GO blocker; preflight aborts if wallet lacks FRgVZW | Bilateral holder transfer only; not permissionless |

Worst-case loss for a fresh actor attempting the path: only preflight/simulation/tx fee
(~$0.0003–$0.12 if creating an ATA); **do not buy OTC FRgVZW** without title/signature
verification or you risk losing the entire purchase price (no liquidation market). No
bridge loss unless funds are moved to Solana unnecessarily (~$0.5–$1 round-trip fee).

## 9. Execution package

`broadcast/` contains `exploit_chest.py` (chain-native Solana builder/preflight/simulate/
guarded-send), `run.sh` (default demo read-only simulation), `submit.sh` (guarded send),
`unsigned_tx.json` (demo zero-signature tx layout — do not broadcast), `requirements.txt`
and `README.md`. Exact commands are in `broadcast/README.md`.

- Safe dry-run: `bash run.sh --vault cash` or `bash run.sh --vault fida` (no key, uses
  `simulateTransaction` with sigVerify=false against public holder `2HCaf…`).
- Expected output at fresh slot: `err: null`, units 36215 (CASH) / 36228 (FIDA),
  `payout_per_contract 0.999999999916042`, `total_payout 387211457155` / `2316543787`,
  vault post-balance 0.
- Preflight checks: program ELF sha256, state/markets owners, chest state=4, contract
  mint, live vault balance, contract token account mint/owner/balance ≥ amount, payout
  ≤ vault; abort on any mismatch or if wallet lacks FRgVZW.
- Private-mempool route: no public mempool on Solana; Jito bundle optional, direct RPC
  default.
- Rollback: atomic instruction; failed burn/transfer reverts whole tx; no partial state.
- Sim/fork evidence: `evidence/sim_full_and_negative.json`, `sim_mismatch_test.json`,
  `sim_fund_capacity.json`, `sim_fund_test.json`, `market_exit_quotes_full.json`.

## 10. Verdict and reasoning

**NO-GO** (`no_go`, confidence HIGH). Decisive verified blocker: the resolved-chest
contract tokens needed for `exercise_chest` (mint FRgVZW, supply 4,157,890,223,917) are
held entirely by two external wallets (`2HCaf…` 3,644,440,223,917 and `7b48D8…`
513,450,000,000); there is no market (Jupiter not tradable, no DexScreener pairs) and no
permissionless mint: both live Funding chests (`EXJEr…`, `4W1AY…`) revert
`ExceededMaxContracts` to `fund_chest` at fresh slot 485,521,275, while chest creation/
activation requires manager `3Sr6Q…`. Fresh simulations confirm the bug still executes
only with holder-owned tokens; wrong mint reverts 321 and wrong authority reverts SPL
owner mismatch. Additionally CASH has zero exit liquidity, so the dossier's ~$867 net
is not realizable even conditionally (verified exit is soETH $379.43; FIDA ≤$0.10
aggregator/theoretical $24.55; CASH $0; soBTC unverified).

What would flip the verdict: a permissionless way to mint a resolved chest's contracts
(e.g., a Funding chest with remaining capacity plus manager activation before expiry,
or a new manager permissionless path), or an observable liquid market/transfer for
FRgVZW from the existing holders at a price below verified exit value, or a new Chest
market with an open Funding chest that can be resolved permissionlessly. None exists at
fresh pin. Expected net now **$0**, max realizable now **$0**, min capital if gate
satisfied **$0.12**, not loopable, no maturity.

## 11. Evidence index

- `evidence/live_chain_state.json` — fresh slot 485,521,275 raw RPC: program/programdata
  ELF sha, state/markets/chest accounts, vault balances, token holders, 278 Chests
  (state bytes: 268 Resolved, 7 Depositing, 1 Active, 2 Funding), 71 stateSigner token
  accounts, all raw account data.
- `evidence/solana_block_and_historical.json` — blockTime 1798142049, historical exploit
  tx `3CV49nGv…` (err null) and largest-account attempt (rate-limited; holder balances
  independently verified via getTokenAccountBalance in live_chain_state).
- `evidence/sim_full_and_negative.json` — fresh full CASH/FIDA drain simulations
  (err null, 36215/36228 CU) and wrong-authority negative control (Token error 4 owner
  mismatch).
- `evidence/sim_mismatch_test.json` — matching-mint control succeeds; mismatched mint
  79BUf reverts custom 321 `InvalidMint`.
- `evidence/sim_fund_test.json`, `sim_fund_capacity.json` — `fund_chest` on both live
  Funding chests: any non-zero-price amount reverts 308 `ExceededMaxContracts`; tiny
  amount reverts 323 `InvalidArgument` (price 0).
- `evidence/market_exit_quotes_full.json`, `jupiter_quotes.json`, `market_exit_quotes.json`
  — Jupiter/DexScreener exit checks: CASH not tradable; FRgVZW not tradable; FIDA quotes/
  no-route; soETH full quote 379,425,118 USDC; soBTC no route with mark data.
- `evidence/calculations.json` — USD arithmetic (SOL $59.9516, min capital, conditional
  exits, soBTC mark, soETH/FIDA).
- `evidence/chest_*.py` — read-only reproduction scripts (fresh reads, simulations,
  fund checks, full/negative controls); `external_prices.json` — SOL/ETH price snapshots.
- `broadcast/README.md`, `exploit_chest.py`, `run.sh`, `submit.sh`, `unsigned_tx.json`,
  `requirements.txt` — guarded package.
- `UNVERIFIED`: direct Raydium full-size FIDA exit (~$24.55 theoretical; Jupiter only
  routes 10 FIDA / refuses ≥100); direct pool exit for soBTC mark (~$492; Jupiter returns
  NO_ROUTES; DexScreener pools tiny/unrouted); exact getTokenLargestAccounts call was
  429-rate-limited (holder balances confirmed directly from live token accounts and
  supply sum). None affects the decisive NO-GO gate.
