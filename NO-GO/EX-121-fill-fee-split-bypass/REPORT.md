# EX-121 — Fill — Solana (mainnet-beta)

**Verdict:** NO-GO · **Category:** `no_go`
**Confidence:** HIGH · **State checked at:** 2026-12-24T21:07:08Z (blocktime) / Solana finalized slot **485541508**
**Dossier:** `extractables/conditional/EX-121-fill-fee-split-bypass.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

The Fill `pro_cpi` issue is **real and unchanged** on the deployed program: at fresh slot **485541508**, Fill ProgramData ELF sha256 is still `e677050909481b1d40982eddfa0ed993372988ba3d981f4cc8d216527fe7b0c5` (identical to dossier), `pro_cpi` still gates on `caller == launch.creator` (fresh unpatched control -> `Custom(6000) Unauthorized`), its 13/43 DLMM allowlist includes `claim_fee` and `swap`, and a fresh claim split control confirms 1001 raw quote units -> 500 platform / 501 creator. A creator can route launch-PDA quote fees to its own base-token ATA via `pro_cpi(claim_fee)` + `pro_cpi(swap)` instead of the 50/50 `claim_fees` split (fresh patched model: 100,000,000 raw WSOL modeled fees -> attacker ATA gets 511,205,627,602 base units). **But live extractable value is $0 now:** all **7 live launches** exist with creators matching the dossier, and **all 7 launch quote ATAs hold 0 raw quote tokens** at slot 485541508. Only future third-party trading on an attacker-created permissionless launch (`create_launch` has only `creator` + `mint` signers; WSOL allowlisted) could accrue fees; the bypass captures only the platform's 50% share. Even a modeled 0.1 SOL fee accrual yields at most **0.05 SOL = $3.01** (at SOL $60.27), below the $5 GO floor, and self-trading to manufacture fees is net negative (pays 100 bps + DLMM fees for at most recycling own fees). Min launch rent/fees ~0.03–0.05 SOL (~$2.1) is dust, loops=0, no dated maturity, no flashloan helps. **NO-GO (`no_go`)**, `expected_profit_now_usd=0`, `max_profit_usd=0`.

## 1. Dossier re-derivation against live state

- **Chain / pin:** Solana mainnet-beta; fresh finalized slot **485541508** (blocktime 1798146428 = **2026-12-24T21:07:08Z**; fetched via public RPC `getMultipleAccounts` context slot 485541508, 99 accounts; fresh PoC executed at fresh snapshot slot **485541508**). Dossier pin **485059489**; delta **+482,019 slots** (~2.0 days). Epoch at first sample 1123.
- **Programs / hashes (fresh vs dossier):**
  - Fill program `E9LYviVWVu5wk7FedgVU4bEphgXYnDf1Q5FXWx1ER7HX`; ProgramData `AKGVtGewKqPMtUrRQtJnJbozN2c5XKPUSd6Ts4zNvcVY`; upgrade authority **`85ceP6DpgCvYaQjKHUtLcxtkxhXo88p3d1613du8W9M5`**; upgrade slot **476409299**; ELF 476,080 bytes sha256 **`e677050909481b1d40982eddfa0ed993372988ba3d981f4cc8d216527fe7b0c5`** — identical to dossier.
  - DLMM Pro `dPro1D5wiqnGMH8vMDG23jh35btTHoWdyqXjqkqxe8n`, ProgramData `2DWGYwAUkcKYKNiHcoH17ZA3VcYDrwUHd6LYeDXdTcNz`, authority `JADaUV8kvDpDbJr55wxXJHVaBS3VCj8thZZHjfeuCVLd`, upgrade slot 482848103, ELF sha256 **`f5772ba1320cb9aa633c2f73081d7650656443d1f3773b5ac0e7125e97153a95`** — identical to dossier.
  - PadConfig `2a647xB3RRRdmCaSGgs7YMhRJHwxwhd7SELs5u1Gmpfw` and QuoteAllowlist `4tx3anUTjQf8HaHVCXxWiLScWDAgDxY9KLEVorFkk8tr` account data identical to dossier snapshot (sha256 allowlist `f3a73a57...146f5d`, includes WSOL; 123 quotes previously decoded). On-chain IDL `Hy7t3kvtjocapckaBnKxJju7FfqQVNcoeDYuV7VAAXFm` unchanged.
- **Exact bug path (deployed ELF + fresh IDL):** `pro_cpi` (Anchor instruction with `caller` signer, `launch` writable, `dlmm_pro`) checks `caller == launch.creator` (pro_cpi.rs:66, `Unauthorized=6000`) and forwards an arbitrary DLMM Pro instruction signed by the launch PDA after a selector allowlist. Allowlist contains `claim_fee` and `swap`; `claim_fee` enforces destination token accounts owned by the launch PDA (`FeeVaultMismatch=6009`), while `swap` checks only that `user_token_out.owner == caller` and input owned by launch PDA. A creator can therefore claim DLMM LP fees into launch-PDA quote account via `pro_cpi(claim_fee)`, then swap that launch-PDA quote balance via `pro_cpi(swap)` to an attacker-owned base-token ATA — bypassing `claim_fees`'s 50/50 split (fresh claim 1001 -> 500 platform / 501 creator). `remove_liquidity`/`remove_position` remain forbidden by allowlist; no LP principal removal.
- **Live launch state at slot 485541508 (`evidence/raw_state_fresh.json`):**

| Launch | Symbol | Launch PDA | Creator [40:72] live = dossier | Launch quote ATA | Raw quote balance | Status |
|---|---|---|---|---|---:|---|
| `22QC3s7K...MkWSJ` | PEEPEE | `22QC3s7K1b67sV9L8yAokvesr8fXNw4nz1bCxWxMkWSJ` | `FZwzs4vHx...MPXu2D` ✓ | `ESyZSRUr...Zkmzu` | **0** | live, status 2 (exist, data identical) |
| `25cefCHU...xfpXr`? | FILLTEST | `25cefCHUuG6kSrwWAyp8fa7JCrpS2PjxWVe9CRxfoXpr` | `2xLxmztK...hidj` ✓ | `3BYY34bX...pymQJ` | **0** | live, data identical |
| `66eDGfKP...dPsgcX` | TINGLE | `66eDGfKPREZVmx2e7BZkVA79uLkdVUcmKqq6dh7PsgcX` | `BCLz9fej...0LDNG` ✓ | `CNUxdLSY...giH6p` | **0** | live, creator matches |
| `8E9xx37d...q1xfU` | CA | `8E9xx37dod6fpzj6Yjei9Jn8kawdHhngErRULDSq1xfU` | `BCLz9fej...0LDNG` ✓ | `D2b2Uhxk...yH6x` | **0** | live, creator matches |
| `GoME5QFh...G61Up7s` | ENTRY | `GoME5QFh3mndC27XWKpUMg4sQQocH8bknkx6Tg61Up7s` | `FZwzs4vHx...MPXu2D` ✓ | `3ZsmF4zH...nkeo8` | **0** | live, data identical |
| `HHynVZkJ...J32jD` | FILL | `HHynVZkJVq6A8ZWKtVn4dQgSBFketn5ePhnBUnjK32jD` | `GKmCyLpS...eUJS` ✓ | `FnkUGyGz...M22b` | **0** | live, status 0/locked |
| `J6Qqtv2Q...eG696` | FAIRCOIN | `J6Qqtv2QtGbVbqdirDzr3tc9ejUMoYh7k1dk7ZreG696` | `84sMyVQt...hE5Z` ✓ | `5dpxBQKc...LcUy` | **0** | live, data identical |

  All launch quote accounts are 165-byte SPL token accounts owned by Tokenkeg, balance 0 raw. Only old-snapshot account changed vs dossier was USDC mint `EPjF...` (unrelated supply state). **No accrued launch quote fees exist at the fresh pin.**
- **Fresh deployed-ELF proof (`evidence/fill_fee_bypass_poc_fresh.log` / `.json`):** LiteSVM run with fresh slot 485541508 snapshot and deployed ELF sha256 `e677...`: control with real creator (`FZwzs...`) fails `InstructionError(2, Custom(6000))` Unauthorized at `pro_cpi.rs:66` (`Left 6QJg... Right FZwzs...`), launch quote stays 100,000,000 model raw, attacker ATA stays 0. Patched model with `launch.creator` bytes [40:72]=attacker signer, model-funded `3ZsmF4...` launch quote 100,000,000 raw WSOL, `user_token_out`=attacker base-token ATA: succeeds; launch quote 100,000,000 -> 0; attacker ATA 0 -> **511,205,627,602 raw base units**.
- **Fresh claim split control (`evidence/fill_claim_control_fresh.log`):** `claim_fees(1001)` -> platform_quote 500, creator_quote 501; attempting attacker-owned platform/creator quote, wrong platform/creator address, or fee vault mismatch fails (`6009 FeeVaultMismatch`, `2012 ConstraintAddress`, `2015 ConstraintTokenOwner`).
- **Difference table:**

| Claim | Dossier (slot 485059489) | Live (slot 485541508) | Difference |
|---|---|---|---|
| Fill ProgramData ELF sha256 | e677050909...b0c5 | e677050909...b0c5 | identical; not fixed/upgraded |
| DLMM Pro ProgramData ELF sha256 | f5772ba132...a95 | f5772ba132...a95 | identical |
| Upgrade authority / slot (Fill) | 85ceP6... / 476409299 | 85ceP6... / 476409299 | unchanged |
| Launch count | 7 (launches_decoded) | 7 live launches, all creator byte matches; all quote ATAs exist | unchanged (TINGLE/CA also live now verified) |
| Launch quote fee balances | all 0 raw | all 0 raw | unchanged; zero current value |
| Claim split / caller gate | 50/50; caller==creator | fresh 1001 ->500/501; fresh control Custom(6000) | confirmed on deployed ELF |
| PoC model result | 100M modeled WSOL -> 511,205,627,602 base | fresh slot 485541508: identical output; unpatched control fails 6000 | reproduced fresh |
| SOL price | $57.598 (dossier circa) | **$60.2684** (DefiLlama 2026-12-24) | +4.6%; still modeled platform share 0.05 SOL = $3.01 < $5 |
| Dossier verdict / confidence | EXTRACTABLE conditional, MEDIUM | NO-GO: no live fees; future fees conditional/no trigger | economic blocker arises from live zero balances |

## 2. Cross-chain funding and repatriation (ETH treasury)

- **ETH → Solana:** reference live route from prior EX-46 capture (2026-12-22; stored `evidence/bridge_quotes.json`): LiFi diamond `0x1231DEB6f5749EF6cE6943a275A1D3E7486F4EaE` tool Relay/NearIntents: **0.002 ETH ($2.972) -> 0.050573563 SOL**, fee ~$0.0309 + L1 gas $0.0135 = $0.0444, ~1 s; 0.0012 ETH ($1.783) -> 0.030289434 SOL. Fallback: Wormhole Portal, deBridge, CEX (Binance/Coinbase/Kraken -> SOL, KYC). **Fresh LiFi quote at 2026-12-24 returned HTTP 429 (`retry in 51 minutes`) — UNVERIFIED fresh; prior quote still usable only as reference.** Native SOL is gas token; no separate gas acquisition.
- **Solana → ETH:** reference route GasZip via LiFi: **0.06 SOL -> 0.002298337388 ETH** (~$3.42 at prior ETH $1486), fee $0.0087 + gas $0.0031, ~9 s; 0.012 SOL -> 0.000459578 ETH; 0.04 SOL -> 0.001536111 ETH; <~0.001 SOL returned 404. Fallback Wormhole/deBridge/CEX. Current live extractable value is **$0**, so bridge cost cannot be recouped from existing fees; any non-zero roundtrip cost (~$0.04–0.01+ plus rent) only worsens NO-GO. Net repatriated value now: **$0**.
- **Gas token / launch funding:** if a future launch were profitable, needs ~0.03–0.05 SOL (~$1.8–3.0) rent/tx dust: observed launch-linked account rent for ENTRY = 0.021725 SOL (launch 1,815,375 + launch_quote 754,475 + pool 2,327,800 + position 15,532,400 + fee vault 754,475 + mint 540,750 lamports), plus metadata/tx fees ~0.005–0.01 SOL. Below $500 by orders; not the blocker.

## 3. Private mempool / front-running

- **Non-EVM (Solana):** **no general private mempool / Flashbots-style relay**; transactions propagate via TPU/gossip to the scheduled leader (Jito bundles are an optional private relay but endpoint/tip accounts must be verified live and are not hardcoded here). Mitigation if this ever becomes live: put `pro_cpi(claim_fee)` + `pro_cpi(swap)` into a **single atomic transaction** so accrued fees cannot be sniped between steps; submit through own/direct RPC or TPU; optional Jito bundle + tip; set priority fee (e.g., `ComputeBudget` priority + CU limit); monitor leader schedule; never split claim/swap txs.
- **Copycat/front-run analysis:** current live quote fee balances are 0; existing launches belong to other creators and only their creators pass `pro_cpi` caller gate (fresh control fails Custom(6000)), so no third party can claim/swap another launch's fees. On an attacker-created launch, only attacker is creator; a copycat cannot call `pro_cpi` for that launch. Copycat surface is only general launch/volume sniping (none now). Transaction atomicity ensures a reverting competitor loses only fees.

## 4. Flashloan feasibility

| Hypothesis | Exact evidence / math | Determination |
|---|---|---|
| **1. Atomic flashloan of required asset** | Required upfront token to extract existing fees: **none** — all launch quote ATAs have **0 raw** at slot 485541508; no accrued asset exists to borrow/steal. Existing launches' creator gate (Custom 6000 fresh control) excludes attacker. Attacker-created launch starts at 0 fees; future fees require third-party trading over time and cannot be borrowed/created atomically. There is no profit in the same tx to repay any flashloan; SOL rent dust ~0.03–0.05 SOL. | **Impossible / unnecessary** (0 live extractable balance; no atomic source of value). |
| **2. Acquisition-only flashloan** | Borrowing quote asset to buy base or seed a pool cannot create positive extraction: self-trading 100M raw WSOL to accrue 100M raw fees pays 100 bps launch/pool fees + DLMM swap fee/slippage + position protocol take; bypass recovers only the platform 50% share that remains inside launch-PDA quote account, not the LP/other fees; net ≤0 even before ~0.3% flash fee. Modeled 100M raw fees -> extra captured at most 50M raw = **0.05 SOL = $3.01** (for own fees paid in, still net negative). | **Not viable** (self-trade loses fees; no external fee payer). |
| **3. LP / receipt / PT token flashloan** | Launch DLMM position NFT/pool is owned by launch PDA; allowlist forbids `remove_liquidity`, `remove_position`, `close_position`, `withdraw_ineligible_rewards`, `claim_partner_fee`, etc. (dossier fuzz 30/43 forbidden; fresh ELF same); no lending market or receipt/PT token for launch positions/future fees. | **Not possible** (no transferable receipt/lender; principal not removable). |
| **4. Flashloan + collateralized loop** | Future launch fees are not a tokenized receivable/collateral; no protocol lends against them; launch PDA signs only allowlisted DLMM instructions, not transfer/collateral calls; leverage cannot manufacture third-party volume; modeled extra share of 0.1 SOL fees is only $3.01 < $5 and no volume exists. | **Not possible / not viable.** |
| **5. Cross-chain / non-atomic substitute** | Only non-atomic path: create a new launch (permissionless, WSOL allowlisted), seed DLMM pool/position, wait for third-party trading fees, then claim_fee+swap via pro_cpi. No permissionless trigger can force third-party volume; self-trading loses; existing launches have 0 fees. Not a realizable opportunity now. | **Non-atomic but no trigger/value; NO-GO.** |
| **6. Final determination** | **Impossible / unnecessary:** existing fee balances = 0 raw; modeled bypass value even at 0.1 SOL accrued fees = 0.05 SOL = **$3.01 < $5**; launch rent dust ~$2.1 < $500; no flashloan provider/asset helps. `flashloan_feasible=false`, `flashloan_provider=""`, `flashloan_fee_usd=0`. | **NO-GO.** |

## 5. Minimum capital and loopability

- **All-in minimum capital:** if one attempted the permissionless new-launch route: observed launch-linked account rent **0.021725 SOL = $1.31** (launch 1,815,375; launch_quote 754,475; pool 2,327,800; position 15,532,400; fee vault 754,475; mint 540,750 lamports) plus metadata account (~0.005–0.01 SOL) + tx fees (~0.00001 SOL) ≈ **0.03–0.05 SOL ≈ $1.8–3.0**, far below $500 with no shortfall; excludes optional pool liquidity seeding (reserve accounts in live launches hold large quote balances seeded separately, e.g. ENTRY reserve 810,202,422 lamports ~0.81 SOL). Existing launches require $0 attacker capital but have 0 fees. **No money is at risk now because no tx is broadcast.**
- **Loopability:** **not loopable (`loopable=false`, `loops=0`)** — no current extraction opportunity; each fee accrual would require fresh third-party trading volume, cannot be manufactured profitably (self-trade pays more fees than the 50% share captured), and no existing live accrued fees exist. Binding constraint: `launch quote fee balance == 0` across all 7 launches and no victim/volume trigger. Stop condition: quote balance = 0 or net captured <= tx+rent+flash fee. Cumulative max now: **$0**.

## 6. Maximum profit and siblings

- **Live-liquidity-capped max now:** **$0** (all launch quote accounts 0 raw). Conditioned on future third-party fees on an attacker-owned launch, bypass captures **50% of accrued launch fees** (opposite 50% would have gone to platform): for 100,000,000 raw WSOL (~0.1 SOL) modeled fees, platform share = **50,000,000 raw = 0.05 SOL = $3.0134** at SOL $60.2684 (dossier's $0.05 SOL at older SOL price; still <$5). To clear $5 net requires >~0.166 SOL fees accrued *and* still requires third-party traders; no such volume exists now; exit/sell of base token also requires DLMM/aggregator liquidity/slippage (not modeled as guaranteed). Arithmetic: `platform_share = floor(fees * 50 / 100)` (50 bps of 100 bps total); 100,000,000 raw * 50/100 = 50,000,000 raw = 0.05 SOL * $60.2683861 = **$3.0134**.
- **Sibling / component table:**

| Target | Chain | Address / program | TVL / live balance | Est. extractable now | Status / evidence |
|---|---|---|---:|---:|---|
| Fill program + 7 launches (primary) | Solana | `E9LYviVWVu5wk7FedgVU4bEphgXYnDf1Q5FXWx1ER7HX`; launches PEEPEE/FILLTEST/TINGLE/CA/ENTRY/FILL/FAIRCOIN | all 7 launch quote ATAs = **0 raw**; program ELF unchanged | **$0** | fresh slot 485541508; fresh PoC model only with 100M funded; no live fees |
| Existing launch creators | Solana | PEEPEE/ENTRY `FZwzs...`; FILLTEST `2xLxm...`; TINGLE/CA `BCLz9...`; FILL `GKmCy...`; FAIRCOIN `84sMy...` | not attacker; pro_cpi caller gate fails | $0 to attacker | fresh control Custom(6000); cannot use pro_cpi on others |
| Fill `create_launch` permissionless path | Solana | same program; WSOL in 123-quote allowlist; IDL only creator+mint signer | new launch starts 0 fees; rent ~0.03–0.05 SOL | $0 now; future conditional | fresh IDL/allowlist unchanged; requires third-party volume |
| Fill allowlisted DLMM selectors | Solana | DLMM Pro `dPro1D...` ELF unchanged; 13/43 allowed incl claim_fee/swap; 30/43 forbidden incl remove_liquidity/remove_position | LP principal cannot be removed via pro_cpi | $0 | dossier fuzz + fresh ELF hash unchanged |
| Other Fill program instances / code forks | Solana / other | no other Fill program ID / same-code siblings found in queue/repos; DLMM Pro standard infra not Fill fee logic | n/a | $0 | pocs/INDEX.csv + extractables search only EX-121 Fill |
| Duplicate / overlap check | all | `pocs/INDEX.csv` + `extractables/` + prior EX-01..EX-83 reports | n/a | $0 | only EX-121 matches Fill/pro_cpi; no duplicate |

- **What caps total:** zero accrued fees live (`launch quote raw = 0` across 7 launches), caller==creator gate, future third-party trading volume requirement, and self-trading negative economics. Exit/repayment to ETH adds bridge cost (~$0.04+) on any future tiny gain.

## 7. Timing, locks and maturity

- **Gate:** existing launch fees can only be claimed/swapped by each launch's `creator` (fresh control fails Custom(6000)); all live launch quote balances are 0. For a new launch, the gate is **future third-party trading volume** accruing fees on the launch's DLMM pool — no permissionless action can force third-party traders; self-trading loses fees. No oracle print/epoch/keeper/victim date; no dated maturity.
- **Locks >24h:** none (no live position/lock). New launch rent is locked in account rents (recoverable only if account closed/refunded; not a profit lock). Maturity **N/A / 0 days**.
- **Dated calendar:** T0 2026-12-24T21:07Z state check -> no actionable gate; nothing to wait for except unguaranteed future third-party trading on a new launch (indefinite, no date). If a future creator-owned launch accrues quote fees >0, execute claim_fee+swap atomically then sell base token/bridge SOL->ETH; still requires fees >~0.166 SOL for >$5 gross.

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract: Fill program upgrade/authority 85ceP... fixes/removes pro_cpi or allowlist | M | H | pin ProgramData ELF sha256 e677... before any action; run.sh/fill_guard aborts on hash mismatch | authority can upgrade anytime; program is upgradeable |
| Smart contract: DLMM Pro upgrade/allowlist behavior changes; selector forbidden | L | M | pin DLMM ProgramData sha256/ELF f577...; fresh deployed-ELF tests; selectors fixed in code | external dependency upgrade risk |
| Market: no third-party trading volume → no fees accrue | H (current: 0 fees) | H | NO-GO; don't spend rent on new launch; monitor future volume/quote balances | fee accrual unguaranteed; cannot manufacture profitably |
| Market: base token illiquidity/slippage when selling output | M | M | if future path, quote/simulate sell output; no live balance now | launch tokens may have no exit liquidity |
| Execution: RPC failure, tx size/CU, key handling, wrong cluster | M | L | guarded dry-run default; env-only key never printed; preflight ELF/state; single atomic tx; priority fee env | Solana congestion/leader drop; tx fee loss only |
| MEV/front-running: copycat/leader ordering | L | L | no live prize; for future: single atomic claim_fee+swap, direct/own RPC, optional Jito bundle, priority fee; only creator passes gate | no private mempool on Solana; leader ordering |
| Bridge: ETH<->SOL route failure/fees | L | L | reference Relay/GasZip routes + Wormhole/deBridge/CEX fallbacks; no bridge needed now ($0 extraction) | bridge counterparty/quote; fresh quote UNVERIFIED (429) |
| Regulatory/legal: launchpad fee-bypass/legal characterization, sanctions/KYC | L | M | permissionless on-chain code; tiny dust; no KYC path; document intended fee split | legal/regulatory status jurisdiction-dependent |
| Counterparty/admin: Fill/DLMM upgrade authority or platform configuration | M | H | pin hashes; execute quickly if later live; monitor config/allowlist changes | admin can pause/upgrade/change fee split; future path can vanish |
| Model/evidence risk: PoC uses model patched creator + modeled fees, not live launch + traders | M | M | fresh deployed-ELF control proves gate; fresh live state proves 0 fees; label UNVERIFIED end-to-end launch+fee accrual | no live accrued fees; modeled output only |
| Token behavior: base token transfer/fee/blacklist; ATA rent/creation | L | L | standard SPL/Token-2022 tested in harness; check token program; pre-create ATA (754,475 lamports) | token-specific restrictions unknown |

- **Worst-case loss:** if someone follows the future route and creates a new launch before fees accrue: ~0.03–0.05 SOL (~$1.8–3.0) rent + tx/priority fees (~5,000–50,000 lamports) = **worst-case ~$2–3**; if seeding DLMM pool with quote liquidity, reserve seed could be ~0.1–0.8 SOL or more (observed ENTRY reserve 0.81 SOL) and is at market/contract risk. In this NO-GO package no transaction is signed/broadcast, so **actual loss $0**.

## 9. Execution package

- **Files:** `broadcast/README.md`, `broadcast/run.sh`, `broadcast/submit.sh`, `broadcast/fill_guard.py`, `broadcast/tx_template.json`. Evidence in `evidence/` (see §11).
- **Exact commands (from `broadcast/`):**
  `export SOLANA_RPC_URL="https://api.mainnet-beta.solana.com"; ./run.sh --dry-run` (tested: exits 0, prints JSON preflight, `DRY_RUN_OK_NO_BROADCAST`, all quote balances 0). Broadcast attempt: `export CONFIRM_BROADCAST="YES_I_UNDERSTAND"; export SOLANA_SECRET_KEY="<your-key-from-env>"; ./run.sh --broadcast` -> guarded abort `ABORT: NO-GO - 0 accrued quote fees on attacker-owned launches; nothing to claim/swap. No transaction signed or broadcast.`
- **Env vars (names only):** `SOLANA_RPC_URL`, `CONFIRM_BROADCAST`, `SOLANA_SECRET_KEY` or `PAYER_KEYPAIR` (broadcast only; never set in dry-run; never printed), `DRY_RUN` (optional; default 1). No keys/secrets in files.
- **Preflight checks / abort conditions:** RPC reachable; Fill ProgramData ELF sha256 must equal `e677050909...`; all launches parsed; attacker-owned launch must have quote balance >0; dry-run rejects any secret env; broadcast requires explicit RPC + confirmation + key env. Current state fails attacker-owned balance >0 -> refuses broadcast.
- **Expected output:** dry-run JSON shows `slot_finalized`, `program_elf_sha256=e677...`, `program_elf_matches_dossier=true`, `launches` with 7 symbols each `quote_raw_amount=0`, `total_live_quote_fees_raw=0`, `attacker_owned_accrued_raw=0`, then `DRY_RUN_OK_NO_BROADCAST ... verdict NO-GO while 0`.
- **Simulation/fork evidence:** `evidence/fill_fee_bypass_poc_fresh.log/.json` (LiteSVM deployed ELF at fresh slot 485541508; control Custom(6000), patched model success 100M->0 / ATA 511,205,627,602); `evidence/fill_claim_control_fresh.log` (50/50 split + guard controls); `evidence/raw_state_fresh.json` (99 accounts at single finalized slot 485541508); `evidence/broadcast_dry_run.log`.
- **Private-mempool route:** Solana has no general private mempool; mitigation = single atomic `pro_cpi(claim_fee)+pro_cpi(swap)` tx, direct/own RPC or TPU, optional Jito bundle (verify endpoint/tip accounts live), priority fee, leader schedule monitoring; no split txs. See §3/README.
- **Rollback/exit plan:** not applicable now (no tx broadcast; loss $0). If extended in future: atomic claim_fee+swap; if tx reverts loss only tx/priority fee (~5,000–50,000 lamports); if swap succeeds, sell base token to SOL on a live pool/aggregator, then bridge SOL->ETH via GasZip/fallback; if bridge or sale fails, hold base token/SOL or retry; no principal borrowed/flashloaned.

## 10. Verdict and reasoning

- **NO-GO · `no_go`**, confidence HIGH. Decisive verified blockers: (1) fresh slot **485541508** shows Fill ELF `e677...` unchanged and all **7 live launch quote accounts hold 0 raw quote tokens** — **no accrued fee pool exists to capture now**; (2) existing launches belong to other creators and `pro_cpi` caller gate rejects attacker (fresh control Custom(6000)); (3) only permissionless route is creating a new launch (WSOL allowlisted) and waiting for future third-party trading fees, which cannot be manufactured profitably (self-trading loses fees) and has no permissionless trigger; (4) even modeled 100,000,000 raw WSOL (~0.1 SOL) future fees yields platform share 0.05 SOL = **$3.01 < $5** GO floor, while needing >0.166 SOL future fees and additional exit/bridge costs; (5) capital dust (~0.03–0.05 SOL ≈ $2.1 < $500) is not the blocker, value is absent; (6) no flashloan (atomic or acquisition-only) can create or repay value atomically; no LP/receipt/collateral path. `expected_profit_now_usd=0`, `max_profit_usd=0`, `loopable=false`, `loops=0`, `maturity_days=0`.
- **Dossier reconciliation:** dossier verdict "EXTRACTABLE (conditional on future trading fees), MEDIUM" and its numbers are technically re-derived (fresh PoC identical model output; fresh claim split 500/501; ELF unchanged), but we classify **NO-GO** because there is no live accrued fee value, future fees cannot be triggered by attacker, and even the dossier's modeled 0.1 SOL fee event yields only ~$3.01 platform share (<$5) at current SOL price. Dossier's claim "7 Launch PDAs (all verified)" is confirmed live (all 7 exist; creators match; all quote ATAs 0). Dossier's "all 7 launch quote ATAs 0" confirmed fresh. No factual dossier errors apart from economic/verdict classification under campaign GO rules; model caveats remain (creator patch + model-funded 100M WSOL).
- **What would flip to GO (or at least closer):** attacker owns a launch (or has creator key) with **already accrued** launch quote fees >~0.166 SOL (~$10) so platform-share capture net of rent/tx/exit/bridge is >$5, and live base-token exit liquidity exists; or program/UI change that makes `pro_cpi` callable by non-creator / opens a live fee-bearing launch; or existing launch creator is attacker. Also if 50/50 split changes to make platform share >50%? would increase capture but still no live fees now. Under current live state, NO-GO stands.
- **Residual caveats for parent:** fresh LiFi bridge quote UNVERIFIED due 429 (not decisive); end-to-end new launch + third-party fee accrual not simulated (prohibited broadcast/prohibited victim action; UNVERIFIED as documented); model PoC relies on creator patch + model-funded fees as dossier did; platform FeeVault balances beyond launch quote ATAs not exhaustively enumerated; confidence in zero live launch-fee value is HIGH from fresh launch quote ATA balances. No broadcast/sign/transfer performed; no keys in files; `/tmp` scratch cleaned.

## 11. Evidence index
- `evidence/raw_state_fresh.json` — 99 fresh accounts at finalized slot 485541508: Fill/ProgramData ELF hash/authority, DLMM Pro ProgramData ELF hash/authority, all 7 launches + creators + quote ATA balances (all 0), PadConfig/QuoteAllowlist hashes, old-pin comparison.
- `evidence/fill_state_snapshot_fresh.json` — fresh LiteSVM-compatible account snapshot used for fresh deployed-ELF PoC.
- `evidence/fill_fee_bypass_poc_fresh.log` + `evidence/fill_fee_bypass_poc_fresh.json` — deployed Fill ELF at slot 485541508: unpatched control Custom(6000); patched creator + modeled 100M WSOL success; launch 100M -> 0, attacker ATA 511,205,627,602.
- `evidence/fill_claim_control_fresh.log` — fresh `claim_fees` split 1001 -> 500/501 and fee-vault/owner/platform/creator constraint failures.
- `evidence/calculations.json` — fresh slot/launch balances, modeled fee math $3.0134 for 0.1 SOL fees, min rent ~0.03–0.05 SOL, fee params.
- `evidence/flashloan_analysis.json` — five flashloan hypotheses and final impossible/unnecessary determination.
- `evidence/bridge_quotes.json` — prior EX-46 live ETH<->Solana route quotes (2026-12-22) + fresh LiFi HTTP 429 status.
- `evidence/negative_controls.json` — fresh unpatched control, zero quote balances, claim split, ELF unchanged, modeled profit <$5.
- `evidence/broadcast_dry_run.log` — output of `broadcast/fill_guard.py --dry-run` at fresh state.
- `evidence/UNVERIFIED.md` — fresh bridge quote 429, end-to-end launch/fee accrual not broadcast, launch rent estimate, platform fee vault history, DLMM authority.
- `broadcast/` — guarded README, run.sh, submit.sh, fill_guard.py, tx_template.json.
