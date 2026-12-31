# EX-241 — Titan Exchange — Solana mainnet-beta

**Verdict:** NO-GO · **Category:** no_go
**Confidence:** HIGH (exact deployed ELF + fresh live slot + mainnet `simulateTransaction` proof + whole-vault economic ceiling <$5) · **State checked at:** 2026-12-30T01:20:40Z (Solana slot 487,608,878; fresh reads also at slots 487,627,651–487,629,625)
**Dossier:** `extractables/conditional/EX-241-titan-exchange-sponsor-reimb.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

- The `SponsorTipPayment` fee over-credit is **real and live**: `SponsorTipPayment` reimburses **1,005,000 lamports** per call (1,000,000 promised tip + 5,000 tx-fee) while one Solana transaction pays the 5,000-lamport fee once. Packing N direct `(SponsorTipPayment + 1,000,000-lamport tip transfer)` pairs yields `+5,000*(N-1)` lamports to the signer.
- Fresh live verification at slot **487,608,878** (block time `1798593640` = 2026-12-30T01:20:40Z): deployed ELF **56,616 bytes**, SHA-256 `c64da9a3edf8ce073e33cb707a6fcab3e436a92dc3b550c55998c2a21f6871a5` (matches dossier), upgrade authority `H92mY1R6CYDPpHjisrE3C7xqfgp7751f2R13aRoT4SbB`, sponsor vault `HSNvdhAdv…` holds **8,462,107,847 lamports (8.462107847 SOL, ~$502.65)**, and 12,052 live `SponsorshipTracker` PDAs (9,966 quota 25; max quota 128).
- **Mainnet `simulateTransaction` proves the bug directly on live accounts**: 2 pairs on a quota-25 tracker -> signer **+5,000** lamports, vault **−2,010,000**; 25 pairs -> signer **+120,000**, vault **−25,125,000**, tip **+25,000,000** (951 bytes, 107,700 CU); 32 pairs on the quota-128 tracker -> signer **+155,000**, vault **−32,160,000** (1,126 bytes, 137,856 CU). 26 pairs on quota 25 fails `InvalidAccountData` at ix 50.
- **Economics:** typical quota-25 onboarded wallet nets **120,000 lamports = 0.00012 SOL = $0.007128** at live SOL $59.40; the single live quota-128 tracker (owned by Titan deployer `dpycD9RwY5PQw375YvkrmPU7neAM4JTbwtMMWeXBcKL`) nets **620,000 lamports = $0.036828** across four optimized 32-pair txs. Even if quota were unlimited and the entire 8.462 SOL vault leaked at 0.5%, net after per-tx fees is only **~$2.42** — still below **$5**.
- **Precondition:** fresh wallets have no tracker and fail `UninitializedAccount` (live simulation on funded wallet `46Nb3…`); `SponsorshipTracker` creation/recharge requires sponsor authority `46Nb3c42…` signature. Only 2 of 12,052 trackers have quota >25 (128 = deployer, 50 = one other).
- **NO-GO:** sub-$5 value (typical $0.007, max live $0.0368, whole-vault ceiling $2.42), onboarded-wallet/authority gate, and cross-chain fixed bridging cost (~$0.138) ~3.75x max profit. Plus dossier under-optimized batching and overstated minimum capital (no 0.025 SOL tip float needed).

## 1. Dossier re-derivation against live state

- **Fresh live reads (`evidence/live_accounts.json`, `evidence/trackers.json`, `evidence/mainnet_simulations.json`):**
  - Sponsor program `sponsorKDrY6B1TXJQ5GKUdvGNSbSKRsW8UxGp82Q5Q` executable, BPFLoaderUpgradeab1e; ProgramData `F4MwDEvy1zHnedFeDDDfQ6wcrAWf5WqYGTeM9iQzdHWB`, ELF len 56,616, SHA-256 `c64da9a3…f6871a5`, upgrade authority `H92m…4SbB`, last deploy slot 363,856,808.
  - Vault `HSNvdhAEvXtNfMjE5h6qyVSQmqQ1weEhg8LFi8Z11vMn`: lamports **8,462,107,847**, owner sponsor program, data `00fe` (matches dossier exactly).
  - Authority `46Nb3c42CC6C6zdRYw2hSsbsbBBz51qSPPM1mqqwzwwj`: system account, 154,150,365 lamports.
  - Trackers: **12,052** live accounts; exact quota distribution: 9,966@25, 712@10, 202@0, 190@24, 150@23, max **128**. Only 2 trackers >25: quota 128 tracker `HdrPTFuACSV3f3i5bhaxMvRyhdQ65cUiBzAvwgnYwxu4` (user = deployer `dpycD9RwY5PQw375YvkrmPU7neAM4JTbwtMMWeXBcKL`), quota 50 tracker `AuNUAJbHXW6XGQ46bT5GyMBVHT7bqjMp3EqbA7soyPGr`.
  - Program contains anchor paths `initialize_sponsor_tracker.rs`, `initialize_sponsor_vault.rs`, `modify_sponsor_tracker.rs`, `sponsor_tip_payment.rs` (strings in ELF). Instruction data `[3]` = SponsorTipPayment.
  - Known typical tracker `17Ywv5GbjZdWkWe46CFcSzNU6H999xBUSq4X13Rj4e4` has user `2EcAJDVXutKmRN8HJrU3rkNkvucVLsCwARLeSqwKNGgi`, quota 25.
- **Deployed code path re-verified live via mainnet simulation**: multiple top-level pairs in one tx succeed; each decrements quota by 1 and transfers 1,005,000 from vault to signer; the paired System transfer to allow-listed `TJz…` is 1,000,000; tx fee 5,000 paid once. `TJz…` has no account pre-tx but 1,000,000-lamport transfer creates it (simulation post 25,000,000). Self-tip and non-allowlisted tip both fail Custom 1 (`evidence/negative_controls.json`).
- **Gate:** funded wallet with no tracker (`46Nb3…`) simulation fails `InstructionError [1, "UninitializedAccount"]`; fresh wallet `2iXt…` also has no tracker. `InitializeSponsorshipTracker`/`ModifySponsorTracker` require authority signature per dossier LiteSVM probes (`probes/summary.json`) and program strings; exact init account layout not independently re-run (UNVERIFIED layout, but live absence + PDA binding + authority account confirmed; no permissionless creation path found).
- **Difference table:**

| Item | Dossier claim | Fresh live observation | Difference / reconciliation |
|---|---|---|---|
| Pin | slot 486,787,242 | fresh pin 487,608,878 (2026-12-30T01:20:40Z); sims at 487,627,651+ | State unchanged (vault, ELF, authority, tracker count identical) |
| ELF / vault | 56,616 B sha256 c64da9a3…; vault 8,462,107,847 | exact match | none |
| Trackers | 12,052, max 128, 9,966@25 | exact match; plus owner of quota128 = Titan deployer dpycD9R…; only 2 >25 | added ownership detail; makes max inaccessible to fresh attacker |
| Max batching/quota128 | "max single tx ~25 pairs (991 B)", 6 txs (25×5+3) = +610,000 lamports | 32 pairs without compute budget (64 ix, 1126 B) succeeds; 4 txs (32×4) = **+620,000**; 25 pairs = 951 B | Dossier under-optimized; +10,000 lamports; still <$5 |
| Required capital | 25,000,000 lamports (0.025 SOL, $1.49) tip float | Per-pair SponsorTipPayment credits 1,005,000 BEFORE paired 1,000,000 transfer; LiteSVM 25-pair tx succeeds from **770,879 lamports**, ends 890,879; 100,000 fails `InsufficientFundsForRent`; standard rent floor 890,880 | Dossier overstates min capital ~28–32x; incremental capital $0 for a funded onboarded wallet |
| Profit | $0.0071 typical / $0.0363 max at SOL $59.54 | $0.007128 typical / $0.036828 max at SOL $59.40 | matches within rounding; batching correction +$0.00059 |
| Tip account | `TJz…` allow-listed; also Jito `96gY…` | `TJz…` currently absent account, 1M transfer creates it; self/nonallowed custom1 | no error, clarified |
| Gate | onboarded wallet required; init/modify authority-gated | confirmed fresh wallet fails `UninitializedAccount`; no tracker for fresh/authority; only 2 trackers >25 | none |

## 2. Cross-chain funding and repatriation (ETH treasury)

- **ETH → Solana:** live LI.FI quote (`evidence/bridge_routes.json`) for 0.01 ETH (~$15.4) -> **0.256665 SOL** via `relaydepository`, ~1 s, total fees **$0.138** (LIFI fixed $0.0385 + relayer gas $0.0549 + relayer service $0.0446). Fallbacks: Wormhole Portal, deBridge DLN, Relay/Jumper, or CEX ETH sell -> SOL withdraw (KYC + withdrawal fee/min). Gas token SOL arrives in the same route; the 0.01 ETH ticket yields plenty of SOL vs the ~0.000891 SOL rent floor, but fixed $0.138 is ~3.75x the max profit ($0.0368) and ~19x typical ($0.0071).
- **Solana → ETH:** live LI.FI reverse quote was rate-limited (`HTTP 429, retry in 47 minutes`); an earlier 0.001 SOL quote returned 422 Unprocessable Entity (below minimum). Routes: LI.FI/Relay/Jumper, Wormhole Portal, deBridge DLN, or CEX SOL deposit -> sell -> ETH withdraw. Reverse fixed fees are same order or higher (~$0.14+), dwarfing the 0.00062 SOL ($0.0368) max profit. UNVERIFIED exact live reverse quote due rate limit; does not affect NO-GO because gross max is already <$0.04.
- **Net repatriated value:** ~**$0 or negative**; only ~$0.007–$0.037 remains on Solana if held. Funding/repatriation costs alone exceed profit.

## 3. Private mempool / front-running

- Solana has **no private mempool**; transactions propagate to TPU/validators. Private-ish options: Jito bundle / Jito block engine (tip to Jito accounts), direct staked TPU/own validator connection, or priority fee (ComputeBudget SetComputeUnitPrice) with fast confirmation. No Ethereum-style Flashbots Protect equivalent.
- **Copycat analysis:** the signer must equal the wallet owning the `SponsorshipTracker` PDA and must sign; a searcher cannot spend another user's quota or change the destination of the reimbursement (always `user`). A rival with their own onboarded tracker can drain the shared vault concurrently, but there is no way to steal this tx's 5,000×N over-credit; worst case for the sender is a failed/expired tx losing only the 5,000-lamport fee. Max value tiny; race risk negligible. If broadcasting, use sequential batches with fresh blockhash and confirmation; Jito bundle optional.

## 4. Flashloan feasibility

1. **Atomic flashloan of required asset:** **not applicable / unnecessary — no token or SOL principal is borrowed.** Each pair credits the signer 1,005,000 lamports from the vault **before** the paired 1,000,000-lamport tip transfer, so the only SOL requirement is the ~rent-exempt wallet floor (~890,880 lamports; observed working from 770,879 lamports for 25 pairs) plus the 5,000 base fee. There is no EVM-style atomic flashloan needed; borrowing SOL would add fee/repayment with no benefit. On Solana, flash-loan style CPI funds cannot manufacture an onboarded `SponsorshipTracker` PDA (PDA owner/quota is program state).
2. **Acquisition-only flashloan:** not applicable; the scarce asset is an onboarded wallet's quota, a non-transferable PDA, not a token. No DEX/market sells tracker quota.
3. **LP/receipt/PT token flashloan:** not applicable; none used.
4. **Flashloan + collateralized loop:** not applicable; no collateral/debt; no loop across time, quota only decreases.
5. **Cross-chain / non-atomic variant:** no cross-chain substitute for tracker ownership; cross-chain is only funding SOL/ETH and costs > profit.
6. **Final determination:** **impossible to bypass the onboarded-tracker gate with a flashloan; flashloan unnecessary for execution (zero principal)**. `flashloan_feasible=false`, fee $0. Numbers: gas/fee 5,000 lamports/tx; wallet floor ~890,880 lamports (~$0.0529); net per 25 pairs +120,000.

## 5. Minimum capital and loopability

- **All-in minimum capital:** only a funded onboarded wallet is needed. On each pair, SponsorTipPayment executes before the tip transfer, so the dossier's **25,000,000-lamport (0.025 SOL, $1.49) tip float is not required**. LiteSVM `min_cap_test.js` at fresh vault state: starting **770,879 lamports** succeeds with 25 pairs, ending 890,879 (+120,000); starting 100,000 fails `InsufficientFundsForRent`; 890,880 succeeds for 1 pair and 25 pairs; 1,000,000 typical. Standard 0-byte rent-exempt floor ~**890,880 lamports = 0.00089088 SOL ≈ $0.0529**. Incremental capital for any already-funded onboarded wallet ≈ **$0**. Fits $500 easily. The real barrier is the **onboarded tracker**, not capital.
- **Loopability:** **false, loops=1, maturity=0.** Quota is a finite `u16` decremented per call; no epoch/time accrual, no renewal; after quota 0, calls fail `InvalidAccountData` (live sim for 26th call on quota 25). Batching within one tx is the only “loop” (up to 32 pairs); across trackers profit requires controlling more onboarded wallets (not permissionless). Cumulative curve is a single step of +5,000×N minus 5,000/tx; no maturity date.

## 6. Maximum profit and siblings

- **Optimized live max:** batch size capped by 64 instructions/tx and 1232 bytes: **32 pairs/tx** (64 instructions, 1126 B without compute budget; default 200k CU enough: 137,856 CU simulated), **31 pairs** with compute-budget priority-fee instructions (64 ix). For quota Q, net = `5,000*(Q - ceil(Q/32))` lamports (typical Q=25: 120,000 = $0.007128; Q=50: 240,000 = $0.014256; max live Q=128: 620,000 = $0.036828 over 4 txs). The quota-128 wallet is Titan deployer `dpycD9R…`, not an ordinary user; typical quota is 25. Whole-vault unbounded ceiling: `floor(8,462,107,847/1,005,000)=8,420` calls; min 264 txs at 32 pairs → net `8,420×5,000 − 264×5,000 = 40,780,000` lamports = 0.04078 SOL = **$2.422 < $5**. This makes NO-GO decisive regardless of unverified authority path.
- **Sibling table (live checks in `evidence/siblings_overlap.json`):**

| Target | Chain | Address | TVL / liquidity | Est. extractable | Status / evidence |
|---|---|---|---|---|---|
| SponsorTipPayment over-credit | Solana | `sponsorKDrY6…` / vault `HSNvdh…` | 8,462,107,847 lamports (~$502.65); 12,052 trackers | Typical $0.0071; max live $0.0368; whole-vault ceiling $2.42 | LIVE; mainnet sim 25/32 pairs; fresh tracker gate; all <$5 |
| T1TAN swap router | Solana | `T1TANpTeS…` | shared H92m auth; last deploy 485,563,596; ELF 3.55 MB | $0 unprivileged found | Atlas ATA substitution fails OwnerMismatch 0x4; ledger close 6012/6014; probes summary |
| TitanLoz limit orders | Solana | `TitanLozLM…` | 36 token vaults (dossier 632.22 wSOL + 50,741 USDC); last deploy 437,690,506 | $0 unprivileged found | Fake feeReceiver/taker custom5; wrong maker cancel custom2; fake full close panic; withdraw layout not solved (residual risk) |
| Titan ALTMAN extender | Solana | `ALTMANw3y…` | last deploy 363,432,556; 13,685 B | $0 | no value/authority; H92m |
| Titan perps / predict / claim / volume-check | Solana | `HvKBt…` / `TitanPMK…` / `c1aim…` / `check…` | separate upgrade authority `dpycD9R…` | $0 | not on aggregator swap/sponsor flow; live program table fetched |
| Other trackers | Solana | 12,052 PDAs | 9,966@25, 712@10, 202@0; only 2 >25 | $0 unless attacker owns keys | PDA-bound to each user; cannot transfer/create without authority |
| Duplicate/overlap | 416 dossiers + EX-01..223 | `pocs/INDEX.csv` | — | — | only EX-241 for Titan Exchange; no overlap with EX-240; known EX-400/401 vs EX-51 and EX-371 vs EX-150 unrelated |

## 7. Timing, locks and maturity

- **Gate:** onboarded wallet with `SponsorshipTracker` quota >1; no oracle/epoch/keeper/victim trigger. Cannot be manufactured permissionlessly (authority signature required to initialize/modify tracker). Existing trackers have quotas; typical 25, max 128 (deployer).
- **Locks/maturity:** none; transactions are atomic per batch, settle immediately, no time lock. `maturity_days=0`, `maturity_date=""`. No dated calendar gate; execution is immediate if you already control an onboarded wallet. Loop stops at quota 0 permanently.

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract: sponsor program upgraded/paused, vault layout/discriminator changed, program bug fixed | L | H | Preflight ProgramData ELF sha256/len, upgrade authority H92m, vault owner/data 00fe, live simulation before any broadcast | If changed abort; gas only |
| Market/liquidity: SOL price volatility; 0.00062 SOL value | M | L | Value already <$0.04; SOL $59.4 live; no swap inside exploit | Negligible dollar impact |
| Execution: tx too large/compute limit/quota exhausted; wrong cluster; rate limit | M | L | 32 pairs max (64 ix, 1126 B, 137,856 CU<200k); batch splitting; mainnet genesis check; sequential confirm; fresh blockhash | Lose ~5,000 lamports/tx |
| MEV/front-run: rival onboarded tracker drains shared vault; copycat | L | L | Tracker PDA bound to signer; self/nonallowlisted tip rejected; Jito/private TPU optional; tiny value | Cannot steal this wallet's reimbursement |
| Bridge/funding: fixed bridge/CEX fee > profit; rate limits; wrapped assets | H | M | Live ETH→Solana quote $0.138 shows 3.75x max profit; do not bridge for $0.037; CEX fallback costs more | Net to ETH treasury <=$0 |
| Regulatory/legal: exploiting sponsor subsidy; disclosure/tax | L | L | Authorized research only, no broadcast; disclose; tiny amount | Minimal |
| Counterparty/admin: Squads v4 upgrade authority can upgrade/withdraw vault; sponsor authority can zero trackers; deployer owns quota128 wallet | H | H | No dependency on owning deployer wallet; verify program/vault live; abort on change | Cannot control deployer tracker; admin can kill path anytime |
| Token behavior: SOL lamports, allow-listed tip account creation/rent | L | L | Simulation confirms TJz creation and post balances; allowlist Custom1 tested; no SPL token risk | Revert -> base fee only |

- **Worst-case loss:** 5,000 lamports base fee per attempted tx (~$0.0003), or up to ~$0.0529 if funding a fresh wallet (still useless without onboarded tracker); bridging 0.01 ETH costs ~$0.138 and would be lost/uneconomic. No principal, debt, or lock.

## 9. Execution package

- Files: `broadcast/titan_sponsor_execute.py` (chain-native Solana Python builder/executor using solders; preflight genesis/ELF/authority/vault/tracker/quota; dry-run default `simulateTransaction` sigVerify=false; `--broadcast` requires `CONFIRM_BROADCAST=YES` + key env, signed pre-simulation, sequential send+confirm, no key logging), `broadcast/run.sh` (mainnet genesis check, dry-run default, confirmation/key gate), `broadcast/unsigned_txs.json` (instruction layout, account metas, size/batch limits), `broadcast/README.md`.
- Commands: `export SOLANA_RPC_URL=<mainnet RPC>; export SOLANA_USER_PUBKEY=<onboarded pubkey>; cd broadcast; ./run.sh` (dry-run); broadcast only with `CONFIRM_BROADCAST=YES` and `SOLANA_KEYPAIR_PATH` (env only) `./run.sh --broadcast`.
- Expected output: preflight slot/ELF/vault; tracker/quota; batches (`[25]` typical or `[32,32,32,32]` quota128); first-batch simulation `err=null`; post deltas; expected_net_lamports 120,000 (typical) / 620,000 (max); USD $0.007128 / $0.036828. Dry-run logs `evidence/broadcast_dryrun.log` and `evidence/broadcast_dryrun_quota128.log` (exit 0).
- Abort conditions: wrong genesis; ELF hash/len/authority/vault mismatch; no tracker, quota<=1, quota changes; >64 instructions/sanitize failure; simulation error; wallet below rent floor; missing env confirmation/key; RPC failure.
- Rollback/exit: no approvals/custody; a failed tx costs base fee only; quota decrements only on success; stop at quota 0 (do not resend, fails InvalidAccountData); retain SOL or CEX sell (uneconomic at $0.007–$0.037).

## 10. Verdict and reasoning

- **NO-GO (`no_go`), confidence HIGH.** Decisive blockers: (1) value ceiling: typical onboarded quota-25 wallet nets **$0.007128**, live max quota-128 deployer tracker **$0.036828**, even unlimited-quota whole-vault leak **$2.42** after per-tx fees — all below **$5**; (2) precondition: fresh/ordinary wallet has no SponsorshipTracker (live `UninitializedAccount`), creation/modification requires sponsor authority `46Nb3c42…`; only 2 of 12,052 trackers >25 and quota128 belongs to deployer `dpycD9R…`; (3) cross-chain fixed fees ($0.138 ETH→Solana live quote; reverse routes same order) exceed max profit 3.75x, net repatriation ≤$0; (4) no time/epoch accrual, one-shot quota; no loop.
- What would flip: sponsor authority becomes permissionless or compromised; vault scales >~200x or subsidy per call >~67,000 lamports net; attacker gains control of hundreds of onboarded trackers (702 typical for $5) or deployer wallet; fixed bridge/withdrawal cost drops below $0.03. None is true live. Residual caveats: exact Initialize/Modify account layouts not independently solved (authority gate from dossier probes + live absence); reverse Solana→ETH live quote rate-limited (immaterial to <$5 gross).

## 11. Evidence index

- `evidence/live_accounts.json` — raw getAccountInfo at pin slot 487,608,878: sponsor program/ProgramData (ELF len/hash/upgrade authority), vault (8,462,107,847 lamports), authority, tip accounts, T1TAN.
- `evidence/trackers.json` — getProgramAccounts at pin: 12,052 trackers with quota distribution (max 128).
- `evidence/mainnet_simulations.json` — live `simulateTransaction` proofs at slots 487,627,651+: 2-pair, 25-pair quota25, 32-pair quota128, 31-pair with compute budget, negative 26-pair InvalidAccountData, sanitize failures, block time, sibling program table.
- `evidence/negative_controls.json` — live simulations: self-tip Custom1, non-allowlisted tip Custom1, funded wallet without tracker UninitializedAccount.
- `evidence/min_cap_test.js`, `evidence/min_cap_test.json` — LiteSVM test proving 25-pair tx succeeds from 770,879 lamports and 100k fails InsufficientFundsForRent; standard rent floor 890,880.
- `evidence/poc_sponsor_reimb.js`, `evidence/sponsor_program.elf`, `evidence/sponsor_vault_state.json`, `evidence/poc_fresh_out.json`, `evidence/poc_fresh.log` — fresh-state rerun of exact deployed ELF PoC (N=1 0, N=2 +5,000, N=20 +95,000, N=25 +120,000, quota128 +610,000 at 25-pair batches) and hash-verified ELF.
- `evidence/calculations.json` — all arithmetic, per-quota table, unbounded vault ceiling $2.42, threshold for $5 (702 typical trackers / 136 max trackers), min capital correction, dossier reconciliation, bridge cost math.
- `evidence/siblings_overlap.json` — live sibling program metadata and table, tracker analysis, duplicate/overlap check vs 416 dossiers + prior reports.
- `evidence/bridge_routes.json` — live ETH→Solana LI.FI quote ($0.138 fees) and reverse route status/UNVERIFIED note.
- `evidence/broadcast_dryrun.log`, `evidence/broadcast_dryrun_quota128.log` — `run.sh` dry-run outputs (exit 0; no broadcast).
- **UNVERIFIED:** live Solana→ETH reverse quote (LI.FI 429); exact InitializeSponsorshipTracker/ModifySponsorTracker account-account layout not re-run (authority requirement from dossier probes and live fresh-wallet failure; whole-vault ceiling makes verdict robust). No broadcasts/signatures sent.
