# EX-330 — b402 (Solana shielded pool + Kamino per-user adapter) — Solana

**Verdict:** GO · **Category:** executable_within_budget
**Confidence:** MEDIUM · **State checked at:** 2026-12-30T04:23:51Z / slot **487,659,672** (finalized blockhash `2CPXgSqDwy7QXTM9Sgc7T7RoCs4TnPGz3xjzzC6UgWeS`; live dry-run recheck at slot 487,664,900 all checks OK)
**Dossier:** `extractables/executable_now/EX-330-b402-kamino-stateful-voucher-mint.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

The deployed b402 Solana pool (`42a3hs…rt2y`, body sha256 `c82db2b3…9f530c`, unchanged) skips the `out_vault` delta check in `adapt_execute` whenever the hard-coded Kamino adapter is used and `delta < expected_out_value` (`stateful_voucher_mint`, `adapt_execute.rs:904-915`), while the adapt circuit constrains only `inSum = publicAmountIn + fee` and `outSum = expectedOutValue` with no relation between them. Output commitments are appended without binding slot-1 ownership to the public `outSpendingPub[0]`, and raw adapter instruction bytes are not bound to `args.action_payload`. The dossier only counted the pool's canonical vaults (dust at its snapshot) and did **not** enumerate live per-user Kamino obligations. Fresh live state at slot 487,659,672 has **two open obligations** owned by PDAs derived from the public `spending_pub_le` exposed in prior `commit_inputs` transactions: (`F1SBD…`) **5.155435 USDC** and (`BFHk…`) **0.1029986 SOL** redeemable. Max realizable gross is **$11.2506** (including `$0.000460` canonical-vault dust); net after sunk 0.05 USDC input deposit, Solana fees, ATA rents and CCTP gas is **$10.68** (max **$11.15** if ATA rents recovered), with **$1.60 minimum capital**. Attack A alone (mint unbacked notes) drains only `$0.000460`, which is why the GO rests on Attack B plus the fake-kUSDC note from Attack A. Proof/tx generation is local and public (repo commit `b29f3f6` includes both zkeys); no end-to-end validator run was performed, so confidence is MEDIUM, not HIGH.

## 1. Dossier re-derivation against live state

- **Chain / programs (frozen program body hashes at fresh slot 487,659,672):**
  - `b402_pool` `42a3hsCXtQLWonyxWZosaaCJCweYYKMrvNd25p1Jrt2y`: programdata `AocFhi1LbXNnG5sqQuj4wU1MxnDdahCPAPRqkneSUZBt`, body 604,584 B, sha256 `c82db2b38246dcf7a2cb5ca749744ed235854aa9b148d5b430f200a6439f530c`, upgrade authority `FTDXQvQggstE7ryNKYtxKsTyAJVmCJv1wbeU1cbHHgqx` (unchanged).
  - `b402_kamino_adapter` `2enwFgcGKJDqruHpCtvmhtxe3DYcV3k72VTvoGcdt2rX`: body 276,880 B, sha256 `21765c93ba425881de9efc0c6e22ae5e166eda5070813011c16ed2556b12f171`.
  - verifier adapt `3Y2tyhNSaUiW5AcZcmFGRyTMdnroxHxc5GqFQPcMTZae` sha256 `4f5f5171…87a5f2`; verifier transact `Afjbnv2…r6ZrK` sha256 `686503af…5ff853a`; nullifier `2AnRZwW…3rT7` sha256 `1a02fc0e…8b393f2`; Jupiter adapter `3RHRcbin…3yx7` sha256 `84ee2cc0…dec996a9`.
- **Live pool state (raw in `evidence/fresh_pin_summary.json`, `evidence/raw_solana_state.json`):**
  - `PoolConfig` `J7zYVJTk4E5R4XyPmgUWg2jm2RhZxdzYsvM7eQibGrc8`: version 1, admin multisig `4ym542u1DuC2i9hVxnr2EAdss8fHp4Rf4RFnyfqfy82t`, threshold 1, `paused_shields=false`, `paused_transacts=false`, `paused_adapts=false`, `upgrade_authority_revoked=false`, `deployed_slot=416321104`, verifier pointers match above.
  - `TreeState` `61EugCWjQAH1VpNsZRxXypj7wc8kSCevUPSW7GsNBGPF`: `leaf_count=693`, `ring_head=53` (unchanged from dossier).
  - `AdapterRegistry` `5hNn1xaKbHt7ibUKZ6gpocA6xftrwMYLMK382oGpfe2`: 3 entries; Kamino `2enw…` enabled, allowed disc `82ddf29a0dc1bd1d`; Jupiter enabled; Jupiter-perps enabled but undeployed.
- **Canonical vaults:** 127 token accounts owned by PoolConfig (60 SPL + 67 Token-2022), matching 127 token configs. Only 15 are nonzero: `GC7YL5…pump` 317.228319 (new since dossier, worth $0.000460 at Jupiter `$0.0000014486`), `Gwfg5dt…` 0.746076 (no Jupiter price), and 13 dust amounts of 1–4 raw units (total `$0.0004601`). USDC/WSOL/kUSDC vaults are 0. **Dossier said 9 nonzero vaults; live has 15** because 5 Token-2022 dust vaults and the GC7 vault now hold units. This is immaterial ($0.00046) but confirms the snapshot moved.
- **Bug path confirmed in deployed code + repo commit `b29f3f6`:**
  - `adapt_execute.rs`: `is_stateful_adapter()` hard-codes only `2enw…` (`:1097-1102`); `stateful_voucher_mint = is_stateful_adapter && delta < expected_out_value` (`:904-906`); if true, `require!(delta >= expected_out_value)` is skipped (`:910-915`). Output loop appends every non-dummy commitment without checking its spending pub (`:936-962`); dummy slot requires only `commitment == [0;32]`. `out_mint` can be any enabled token config (`token_config_out.enabled`), no `out_mint == kUSDC` check. Pool prepends `pi.out_spending_pub` to raw adapter ix data (`:851-857`) but hashes only `args.action_payload` (`:477-495`), never comparing it to the raw action bytes.
  - `circuits/adapt.circom`: `inSum === publicAmountIn + relayerFee`, `outSum === expectedOutValue`, `commitmentOut[k] === (1-outIsDummy[k]) * Poseidon(...)`, `outSpendingPubA === outSpendingPub[0]`; no rate/exchange relation and no constraint tying `outSpendingPub[1]` to slot 0.
  - `programs/b402-kamino-adapter/src/lib.rs`: per-user owner PDA seeds `[b402/v1, adapter-owner, viewing_pub_hash, liquidity_mint]`; withdraw route (`handle_withdraw_per_user`) checks forwarded `owner_pda == derive_owner_pda(viewing_pub_hash, reserve_liquidity_mint)`, signs Kamino withdraw via that PDA, credits `owner_usdc_ata`, sweeps it to `adapter_out_ta`, and pool post-CPI sweep moves `adapter_out_ta` delta to `out_vault`.
- **Live vulnerable obligations and public preimage:** `commit_inputs` instructions expose `spending_pub_le` in plaintext and as public input #23. The tx immediately before the two unmatched deposits shows:
  - USDC deposit tx `5jVkd…RyoA3` slot 418,690,083 (`pnl: Deposit reserve liquidity 4999999 and obligation collateral 4235140`); commit tx `3uBDGu…oTVP` slot 418,689,101 has `spending_pub_le = 2f60ea414fef4868b573d6777bc8c03513c405c67b9fcf0fa2bd64216feba229`, public input #23 identical, PendingInputs PDA `GLpRFdRS1F3v2A4RMtLCUoRQeuPZjCu2uryGhtcByfG`; derived owner PDA for USDC = `2gMNhnxmxPuuN4LiyFfvTTDDQ2JerYgXLmK8uJsexM7f`, exactly `F1SBD…` obligation owner.
  - SOL deposit tx `4gvqU…7XM1d` slot 418,061,907 (`pnl: Deposit reserve liquidity 99680060 and obligation collateral 88366966`); commit tx `3BUqrb…re7F` slot 418,061,891 has the **same** spending_pub_le; derived owner PDA for WSOL = `GJSpSCZ64n8knXxokX7XEyKpK6K4GX6o23BY65wHiBzi`, exactly `BFHk…` obligation owner.
  - Reconciling all 44 adapter-referencing signatures (29 successful): 12 deposits and 10 withdrawals; every deposit except those two has a matching withdrawal with same amounts (`adapter_txs_summary.json`). The two open obligations have **no debt**; live `deposited_collateral_amount` fields are still 4,235,140 kUSDC and 88,366,966 kSOL. Reserve exchange rates at pin (USDC total liquidity 70,817,933,690,540.6 / collateral supply 58,176,237,524,620 = 1.21730; SOL total liquidity 2,642,371,513,762,121 / 2,267,005,101,123,574 = 1.165578) give redeemable **5,155,435 raw USDC ($5.15397 at $0.999717)** and **102,998,600 lamports SOL (0.1029986 SOL; Jupiter quote 6.096212 USDC)**.
- **Dossier difference table:**

| Item | Dossier (slot 486,988,503) | Fresh live (slot 487,659,672) | Assessment |
|---|---:|---:|---|
| Pool body hash / size | `c82db2b3…` / 604,584 | identical | unchanged |
| Pool paused flags | all false | all false | unchanged |
| Tree leaf_count / ring_head | 693 / 53 | 693 / 53 | unchanged |
| Nonzero canonical vaults | 9 (largest 746,076 units Gwfg) | 15 (new GC7 317.228319 = $0.00046; 13 dust) | dossier missed Token-2022 dust + later GC7 deposit; total <$0.001 |
| USDC / WSOL / kUSDC vault | 0 / 0 / 0 | 0 / 0 / 0 | unchanged |
| Live per-user Kamino obligations | not enumerated; dossier said pool TVL dust | **2 open: 5.155435 USDC + 0.1029986 SOL = $11.25 gross** | **dossier understated extractable value**; obligations existed well before dossier pin |
| Dossier headline profit | only dust vaults | **$10.68 net now** via Attack B draining live obligations | corrected upward |
| Claim "no privileged role" | yes | confirmed: public spending_pub_le, permissionless commit_inputs overwrite, Kamino adapter enabled | confirmed |
| Claim "Kamino authority has 0.6639 SOL" | yes | 663,925,521 lamports | confirmed |
| Adapter ATAs | not stated | USDC/WSOL/kUSDC/kSOL ATAs already exist at 0 balance | lowers setup work |

## 2. Cross-chain funding and repatriation (ETH treasury)

- **ETH → Solana:** Circle CCTP v2 standard USDC transfer, domain 0 → 5. Ethereum `TokenMessengerV2` `0x28b5a0e9C621a5BadaA536219b3a228C8168cf5d`, `MessageTransmitterV2` `0x81D40F21F12A8F0E3252Bccb954D722d4c464B64`; Solana `MessageTransmitterV2` `CCTPV2Sm4AdWt5296sk4P66VBZ7bEhcARwFaaS9YPbeC`, `TokenMessengerMinterV2` `CCTPV2vPZJS2u2BBsUoscuikbYjnpFmbFsvvuJdgUMQe` (Circle docs, fetched 2026-12-30). Standard protocol fee $0; ETA ~15–19 min (fast ~8–20 s with small bps fee, not fetched); Ethereum gas live 0.086 gwei × ETH $1537 ≈ $0.026 for approve+burn. Fund ~1 USDC; swap 0.5 USDC → 0.008477 SOL on Jupiter (live quote 2 USDC → 0.033887713 SOL, ~0% price impact) for ~0.0061 SOL ATA rent + ~0.001 SOL fees. Fallback: Wormhole/deBridge or CEX SOL/USDC withdrawal.
- **Gas token:** SOL acquired by Jupiter USDC→SOL swap; no wrapped SOL needed until unshield WSOL, which can be unwrapped/closed to native SOL.
- **Solana → ETH repatriation:** live Jupiter quote for the exact 102,998,600 lamports SOL → **6,096,212 raw USDC** (route BisonFi, price impact 0.00%, 100 bps slippage tolerance). Combine with 5,155,435 raw USDC; Circle CCTP v2 standard transfer domain 5 → 0 to Ethereum USDC (0 protocol fee, ~15–19 min, Ethereum mint gas ~$0.03). Fallback CEX deposit or Wormhole/deBridge.
- **Net repatriated value:** gross `$11.2506` − `$0.05` sunk attack-A USDC deposit − `$0.059` Solana priority fees (0.001 SOL) − `$0.362` worst-case 3 ATA rents (0.00611784 SOL, recoverable on close but conservatively counted) − `$0.10` CCTP round-trip ETH gas/buffer = **$10.68**. Maximum `$11.15` if ATA rents recovered and deposit minimized. All funding/exit fixed costs are tiny relative to gross, so repatriation is economic.

## 3. Private mempool / front-running

- **Solana has no EVM-style public mempool**, but RPC `sendTransaction` forwards to the current leader/TPU and public observers can copy/sandwich. Use a private sender: **Jito Block Engine** `sendBundle` (`https://mainnet.block-engine.jito.wtf/api/v1/bundles`, add tip) or private `sendTransaction` via Jito/Helius Sender/Triton with priority fee.
- **Atomicity/ordering constraint:** each tx is atomic, but the exploit requires sequential transactions: `shield` (creates input note and leaf 693) → `commit_inputs` + `adapt_execute_v2` for Attack A (fake kUSDC leaf) → `commit_inputs` (victim spending pub) + `adapt_execute_v2` for Attack B USDC/SOL → `unshield` proofs. The adapt proof + 24×32 B public inputs exceed Solana's 1232-byte v0 tx cap, which is why the program itself splits `commit_inputs` (812 B) from `adapt_execute_v2`. A single private bundle cannot cover the whole sequence.
- **Copycat/front-run analysis:** `commit_inputs` has no authority check on `spending_pub_le`; any observer who sees your victim-hash commit can overwrite victim PendingInputs PDA `GLpRF…` before your adapt execute, causing your tx to fail (griefing, not stealing your output note because the adapt proof commits to your private `outSpendingPub[1]` and only your key can unshield the new note). Landing each `commit_inputs`+`adapt_execute_v2` pair back-to-back via private sender/bundle minimizes the window. The victim/owner can also withdraw the obligations at any time. Worst-case griefing loss is tx fees + 0.05 USDC (~$0.6).

## 4. Flashloan feasibility

1. **Atomic flashloan of required asset:** **not atomic; not applicable.** Required assets are dust: 0.05 USDC (shielded input/deposit), ~0.0085 SOL (ATA rent + tx fees), ~0.001 SOL priority fees. Capital is already under $2 and under the $500 budget. More importantly, an atomic flashloan cannot repay in one transaction: shield appends a leaf, adapt needs a proof over the new Merkle root (commit_inputs + adapt_execute_v2 are separate txs because proof+inputs exceed the 1232 B tx cap), and unshield needs the adapt output leaf/root. Even if a Solana flashloan wrapper (Kamino/Solend-style callback) existed, the multi-block/sequential Merkle state prevents same-tx borrow-repay. Live Kamino liquidity for reference: USDC reserve available 7,275,784.88 USDC, SOL reserve available 353,795.56 SOL; neither helps this sequencing.
2. **Acquisition-only flashloan:** unnecessary and impossible atomically; 0.05 USDC + ~0.01 SOL are dust and acquired via CCTP/Jupiter from ETH treasury.
3. **LP/receipt/PT token flashloan:** no b402 LP/receipt token exists (notes are Poseidon commitments, not transferable SPL tokens); kUSDC is Kamino collateral mint but cannot be borrowed from a lending market without an existing obligation, and attacker uses a fake kUSDC *note* instead. Not applicable.
4. **Flashloan + collateralized loop:** no need; no loop — value is finite obligations (`$11.25` total). No collateral/leverage available in b402 pool.
5. **Cross-chain/non-atomic substitute:** best (and actual) funding is non-atomic ETH → Solana via CCTP USDC (~15–19 min) + Jupiter swap to SOL; capital $1.60 min.
6. **Final determination:** **unnecessary (capital is dust)**; atomic flashloan **impossible** due multi-transaction Merkle sequencing and tx size cap. `flashloan_feasible=false`, provider none, fee $0.

## 5. Minimum capital and loopability

- **All-in minimum capital:** 0.05 USDC input deposit ($0.05) + ~0.00612 SOL ATA rents ($0.362) + 0.001 SOL tx/priority fees ($0.059) + ~$0.10 CCTP round-trip gas/buffer + ~0.5 USDC swapped to SOL for rent (~$0.50 capital not cost) ≈ **$1.60** all-in working capital. Fits $500 budget with ~$498 headroom. Minimum ETH treasury funding: ~1 USDC bridged via CCTP + ~$0.05 Ethereum gas.
- **Loopability:** **not loopable.** There are exactly two live victim obligations (USDC and SOL) owned by the same victim spending pub; after withdrawing both, remaining canonical vaults are $0.00046 dust and all other 10 deposits were already withdrawn. `loopable=false`, loops=0. Stop condition: both obligations' collateral zeroed.
- **Binding constraint:** victim withdrawal / finite obligation balances, not capital.

## 6. Maximum profit and siblings

- **Size optimization:** vault-dust sweep (Attack A) max = sum of all canonical vaults = **$0.000460**. Attack B max = full redeemable of both obligations = **$5.153970 (USDC) + $6.096212 (SOL→USDC Jupiter quote) = $11.250182**; adding vault dust gives **$11.250642 gross**, **$10.68 net now**, **$11.15 max**.
- **Arithmetic:**
  - USDC: `4,235,140` raw kUSDC × `70,817,933,690,540.6 / 58,176,237,524,620` (1.2172999957) = `5,155,435` raw USDC = 5.155435 USDC × $0.999717 = **$5.153970**.
  - SOL: `88,366,966` raw kSOL × `2,642,371,513,762,121 / 2,267,005,101,123,574` (1.1655781) = `102,998,600` lamports = 0.1029986 SOL; Jupiter quote → `6,096,212` raw USDC = **$6.096212**.
  - Total gross `$11.250642`; costs `$0.571108`; net `$10.6795 → $10.68`.
- **Sibling table:**

| Target / sibling | Chain | Address | TVL / liquidity | Est. extractable | Status | Evidence |
|---|---|---|---:|---:|---|---|
| b402 pool + Kamino adapter (target) | Solana | `42a3hs…rt2y`, `2enw…t2rX` | vaults $0.00046; 2 obligations $11.25 | **$10.68 net / $11.15 max** | VULNERABLE, GO | fresh_pin_summary.json, kamino_obligations_live.json |
| b402 EVM privacy pool Base | Base | `0x26111e…bE85` | USDC 79.095 USDC, USDT 8.818 USDC, WETH 0.0547 (raw balances in dossier) | $0 | Standard Railgun; no unprivileged path found; not stateful adapter | dossier EVM audit |
| b402 EVM privacy pool BNB | BNB | `0x9dB0eDC…F601` | USDT 62.47, USDC 0.264, USD1 5.13 (approx from dossier raw) | $0 | Standard Railgun; no bug | dossier EVM audit |
| b402 EVM privacy pool Arbitrum | Arbitrum | `0x9dB0eDC…F601` | USDC 0.65875 | $0 | Standard Railgun; no bug | dossier EVM audit |
| Jupiter adapter path | Solana | `3RHRcbin…3yx7` | — | $0 | Stateless; standard delta check enforced; JP-perps not deployed | registry + source |
| Other Kamino per-user obligations | Solana | — | 0 open (10 withdrawn, 2 open above) | $0 | 44 adapter sigs reconciled | adapter_txs_summary.json |
| b402 token vaults (127 configs) | Solana | vault PDAs | $0.000460 total dust | $0.000460 | drained by Attack A | vault_balances_and_prices.json |

- **What caps total:** finite live obligations ($11.25) + vault dust; victim can withdraw; no other open obligations; EVM deployments are unrelated standard Railgun with no bug.

## 7. Timing, locks and maturity

- **Gate:** none external; Attack B executes immediately against live obligations. Blockers are operational: generate proofs locally and obtain an input USDC note (shield 0.05 USDC) plus a fake kUSDC note (Attack A). No epoch/oracle/keeper/victim action is required; victim inaction is only an opportunity-window risk (obligations have been open since slots 417–418M, ~7 months).
- **Locks:** none >24h; maturity_days=0, maturity_date="".
- **Calendar:** T0 preflight (`./run.sh --dry-run`) → T0+15–19 min CCTP USDC to Solana + Jupiter swap for SOL (or use existing wallet) → T0+~10 min local proof generation for shield, Attack A, Attack B×2, unshield×2 → submit sequential txs via private sender → T0+~30 min swap SOL→USDC, CCTP back to Ethereum → T0+~15–19 min receive USDC. Entire flow <2 h; no capital lock. Be first: victim can withdraw; use private submission for the adapt/unshield txs.

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract: deployed pool/adapter changes, pause, or verifier upgrade before execution | L | H | Fresh dry-run verifies all six program hashes, pause flags false, Kamino enabled; abort on mismatch | Upgrade authority `FTDX…` is live and could upgrade; monitored at preflight |
| Smart contract: ZK proof / circuit path fails at runtime or verifier VK mismatch | M | H | Public repo zkeys present; test on cloned local validator first; abort on simulation failure | E2E proof not run in campaign; confidence MEDIUM |
| Market/exit: SOL/USDC price moves or Jupiter route changes | L | L | Live quotes at 0.00% price impact on ~$11; 100 bps slippage tolerance; could also accept USDC + SOL separately | Small price exposure (<$0.2 on $11) |
| Execution: Solana tx size / compute / ATA rent / nonce | M | M | Split commit_inputs + adapt_execute_v2 as required; build ATAs first; preflight balances; priority fee via private sender | Missing an ATA or exceeding 1232 B fails tx (fees only) |
| MEV/front-run: copycat overwrites victim PendingInputs or copies adapt tx | M | M | Private Jito/Helius submission; commit_inputs + adapt_execute back-to-back; only attacker private `outSpendingPub[1]` can spend output note | Griefing can waste fees; victim withdrawal risk |
| Victim/counterparty: owner withdraws obligations before your tx | M | H | Execute immediately; preflight checks collateral; abort if zero | $0.6 setup at risk if victim exits first |
| Bridge: CCTP delay/relay outage, wrapped USDC on Solana | L | M | Fallback Wormhole/deBridge or CEX; keep amounts small ($1–2 in, $11 out); USDC canonical on both chains | Standard CCTP ~15–19 min; no protocol fee |
| Regulatory/legal: token/market classification, sanctions, jurisdiction | L | M | Use lawful jurisdiction, no KYC bypass, small size | Not legal advice |
| Token behavior: victim obligation collateral is kUSDC/kSOL with exchange-rate accrual | L | L | Decode live reserve exchange rates/floor; expected values already include accrued yield | Reserve processed-fee changes alter value by <$0.01 |
| Worst-case loss | M | M | Max capital at risk ~$1.60–$2 (plus $0.05 deposit and ATA rents); failed Attack B costs <$0.6; no leverage/flashloan | Worst-case theft of funds from keys or malicious local build script; keep keys env-only and inspect generated tx bundle |

## 9. Execution package

- **Files:** `broadcast/b402_execute.py` (preflight/plan/guarded submitter; no secrets; reads RPC/key from env), `broadcast/run.sh` (default `--dry-run`; `--broadcast` requires `CONFIRM_BROADCAST=YES` + `CONFIRM_RISK_ACK=YES`), `broadcast/README.md` (full build/proof/address/abort/rollback instructions).
- **Commands:** `./run.sh --dry-run` (no key), `./run.sh --plan`, then with env `SOLANA_RPC_URL`, `SOLANA_PRIVATE_KEY` (or `SOLANA_KEYPAIR_PATH`), `B402_TX_BUNDLE`, `CONFIRM_BROADCAST=YES`, `CONFIRM_RISK_ACK=YES`: `./run.sh --broadcast`.
- **Preflight checks:** program hashes match; pool unpaused; verifier pointer matches; Kamino registry entry enabled with disc `82ddf29a0dc1bd1d`; obligation owners equal PDAs derived from public `2f60ea41…a229`; collateral equals 4,235,140 / 88,366,966; redeemable computed from live reserves; vaults listed.
- **Expected output:** dry-run JSON `all_checks_ok=true`, `expected_gross_usd_at_pin=11.25`, `expected_net_usd_at_pin=10.68`; exits non-zero on any mismatch.
- **Simulation/fork evidence:** no local validator bundle executed; deployment/source/circuit verification in `evidence/source_verification.json`; prior successful on-chain adapt deposits/withdrawals in `evidence/adapter_txs_summary.json`; dry-run log in `evidence/broadcast_dryrun.log`.
- **Private submission command:** Jito bundle endpoint or private `sendTransaction` via Jito/Helius Sender; each bundle entry built from the local proof/tx pipeline described in README.
- **Rollback/exit:** per-tx atomic; failed adapt/unshield changes no commitments; if Attack A succeeds but B fails, lose ~$0.6; output notes are spendable only by your spending key; close ATAs to recover ~0.004 SOL rent after exit; never reuse keys.

## 10. Verdict and reasoning

**GO — `executable_within_budget`.** Decisive live facts: (1) deployed pool/adapter bytecode hashes match and are unpaused; (2) Kamino adapter is enabled and the pool's stateful-voucher bypass in `adapt_execute.rs:904-915` + dummy-slot output ownership gap in the circuit/pool allow draining Kamino obligations; (3) two live obligations are open with redeemable **5.155435 USDC + 0.1029986 SOL = $11.25 gross**, and their owner PDAs match a public `spending_pub_le` recoverable from prior `commit_inputs` txs; (4) all-in capital is **$1.60** and net after all costs is **$10.68** (max $11.15), well above $5 and under $500. Category `executable_within_budget`, no lock, maturity 0. Caveats: confidence MEDIUM because the full proof/tx bundle was not run end-to-end locally (no mainnet broadcast allowed in campaign); victim may withdraw; requirement to generate Groth16 proofs from public repo/zkeys and reconstruct Merkle paths is material. What would flip verdict: obligations withdrawn (collateral 0) or program paused/upgraded, or proof pipeline proven broken on local validator.

## 11. Evidence index

- `evidence/fresh_pin_summary.json` — pinned slot 487,659,672 / block hash / program hashes / parsed PoolConfig, TreeState, AdapterRegistry / obligations / reserves / valuation.
- `evidence/raw_solana_state.json` — raw base64 accounts (PoolConfig, TreeState, AdapterRegistry, obligations, reserves, programs metadata).
- `evidence/kamino_obligations_live.json` — obligation fields, reserve liquidity/exchange rates, redeemable amounts, Jupiter valuation.
- `evidence/commit_inputs_public_inputs.json` — decoded commit_inputs txs exposing victim spending_pub_le; PDA derivations matching obligation owners; deposit/withdrawal reconciliation.
- `evidence/adapter_txs_summary.json` — all 29 successful adapter txs (12 deposits / 10 withdrawals plus deployment); exactly two open obligations.
- `evidence/vault_balances_and_prices.json` — all 127 vault count, 15 nonzero balances, Jupiter prices, vault total $0.000460.
- `evidence/exit_liquidity_and_costs.json` — Jupiter SOL quote, CCTP v2 addresses, ETH gas/gas price, cost assumptions.
- `evidence/calculations.json` — exact cash-flow arithmetic ($11.250642 gross, $0.571108 costs, $10.68 net, $11.15 max, $1.60 min capital).
- `evidence/source_verification.json` — repo commit/structure, circuit constraints, zkey SHA-256s, deployed hashes.
- `evidence/broadcast_dryrun.log`, `evidence/plan.json` — reproducible preflight and plan output.
- `evidence/unverified.json` — UNVERIFIED blockers: no E2E local-validator proof run, no zkey↔deployed-VK byte comparison, victim withdrawal timing, exact CCTP fast-fee quote, Merkle path reconstruction not executed.
