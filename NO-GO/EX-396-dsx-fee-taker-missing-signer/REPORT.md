# EX-396 — DSX DSXFeeTaker missing signer check — Solana

**Verdict:** NO-GO · **Category:** no_go
**Confidence:** MEDIUM · **State checked at:** 2026-12-30T05:18:21Z / Solana finalized slot 487,674,818
**Dossier:** `extractables/conditional/EX-396-dsx-fee-taker-missing-signer.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

The authorization bug is real and still live: the deployed Solana program `c7RDNLE2ptRygabJHdP8nsyKFBoYEGksrcqrtccCdsx` accepts an unsigned `setFeeAddress` and `setFee` because it compares account1's key bytes with the hardcoded admin pubkey but never checks the `is_signer` flag (fresh local validator against the live ELF and live-cloned data PDA: both unsigned setters succeed; wrong admin key fails `Custom(0)` / `Unauthorized`). However, at fresh pin slot **487,674,818** the program owns **only one account** — its 96-byte data PDA `2cdywn9izhfv5osqdWmggQadMSFN1AeExoeb1UBmURFD` holding **1,559,040 lamports** of rent — owns **0 SPL token accounts**, and the old fee wallet `3TJTfpUCHSfTX1yqk7pcCg2UrkLT9KkeuyVEm2u6p5JA` is closed (`null`). `charge()` requires the user account to sign; an attacker cannot move victim lamports without a victim signature (local validator negative control fails `PrivilegeEscalation`). The DSX fee flow is dormant: DefiLlama `24h=7d=30d=$0`, last nonzero day 2025-12-24, and the latest successful data-PDA transaction is slot 388,790,927 / 2025-12-24T06:22:42Z. **Expected net now is $0, max extractable now is $0.** NO-GO: no current on-chain value and the only future path requires an active off-chain DSX client and a victim-signed charge; setup dust costs are ~$0.0006.

## 1. Dossier re-derivation against live state

- **Chain / fresh pin:** Solana mainnet-beta. Fresh finalized reads at slot **487,674,818** (`blockhash 6gHYGi25p1y6e7W9NhkDtu5a8ZWTVpronJ5n7UEUDHpo`, block time **2026-12-30T05:18:21Z**); two endpoints checked (`solana-rpc.publicnode.com` and `api.mainnet-beta.solana.com`, raw in `evidence/fresh_rpc_reads.json`). Dossier pin was slots 487,337,266 / 487,337,270; difference is +337,548 slots and the on-chain program/data state is unchanged.
- **Deployed code:** Program `c7RDNLE2ptRygabJHdP8nsyKFBoYEGksrcqrtccCdsx` (BPFLoaderUpgradeable, executable, 36 B account data). ProgramData `GxThCQgaJvnRhrm47wazqy9Svw37UowKKWnM5KN6LWDK` is 135,325 B; ELF begins at offset 45, is **135,280 B**, sha256 **`f8e38dafb834f623726087fec62ffd9f5fe325cc99ea061a753c50fbf9fd802b`** — identical to dossier. Upgrade-authority option = 1, authority = `EA6dbkbb9VdNYWkEUPga7Vg2hGtoS7VPHQyNisn15yyL` (same key as hardcoded admin), deploy slot 356,803,816.
- **Data PDA live state:** owner = program, 96 bytes, lamports **1,559,040**. Decoded exactly per dossier layout: `fee` at 0x10 = **100** (1% of positive SOL delta), `feeAddress` at 0x18..0x37 = `2474377d...1114db` = base58 **`3TJTfpUCHSfTX1yqk7pcCg2UrkLT9KkeuyVEm2u6p5JA`**, `lastSnapshot` = 0, `lastSnapshotAddress` = zero. Old fee wallet account info returns `null` (closed).
- **Bug path in deployed code:** Anchor-style 8-byte discriminators (`setFeeAddress` `474eadf740f316ac`, `setFee` `129a1812edd61350`, `snapshot` `90ec0685e9a0155e`, `charge` `1a37c5d15d4df20f`) match the ELF. Both admin setters compare account1's 32 key bytes with `EA6d...` and write state, but do not read `is_signer`. `charge` computes `fee = delta * state.fee / 10000` for positive SOL delta and invokes System Program transfer from account1 (user signer) to account2 (`state.feeAddress`).
- **Fresh fork/local-validator proof (`evidence/local_validator_poc.json`):** using the fresh live ELF and live-cloned data/admin accounts on a fresh ephemeral validator:
  - initial state fee=100, feeAddress=`3TJT...`, lastSnapshot=0 (matches mainnet);
  - `simulateTransaction` unsigned `setFeeAddress(attacker)` = **success**; unsigned `setFee(50000)` = **success**; random wrong admin key = **Custom(0)** with log `Unauthorized revert ... DSXFeeTaker.sol:95:13-35`;
  - confirmed local unsigned `setFeeAddress` slot 2 and `setFee` slot 3 changed state to attacker feeAddress + fee=50000;
  - negative control: unsigned snapshot of victim then `charge` with victim as **non-signer** fails `InstructionError::PrivilegeEscalation` (victim remains 11,000,000,000 lamports, attacker fee unchanged 1,000,000,000) — victim signature is mandatory;
  - positive control: same charge with victim signer succeeds: victim 11,000,000,000 -> 6,000,000,000 (fee = 500% of the 1 SOL positive delta = 5 SOL), attacker fee account 1,000,000,000 -> 6,000,000,000.
- **Value scan at fresh pin:** `getProgramAccounts(program)` returns **only** data PDA `2cdywn9izhfv5osqdWmggQadMSFN1AeExoeb1UBmURFD` (1,559,040 lamports); `getTokenAccountsByOwner(program)` returns **0** token accounts; admin EOA holds 3,076,955,343 lamports (not program-owned, not extractable); old fee wallet `null`.

| Dossier claim | Live at slot 487,674,818 | Difference |
|---|---|---|
| Program ELF sha256 `f8e38daf...802b` | same sha256, ProgramData 135,325 B, deploy slot 356,803,816 | unchanged |
| Data PDA fee=100, feeAddress=`3TJT...`, lastSnapshot=0 | same | unchanged |
| Program owns only data PDA 1,559,040 lamports, no token accounts | confirmed (1 program acct, 0 token accts) | unchanged |
| Old fee wallet `3TJT...` swept/closed | confirmed `getAccountInfo` = null | unchanged |
| Fee flow dormant since 2025-12-24, DefiLlama 24h/7d/30d = 0 | confirmed: 0/0/0, all-time $7,467, last nonzero day 2025-12-24; latest successful data-PDA tx 2025-12-24T06:22:42Z | unchanged |
| Immediate extractable $0 | confirmed | unchanged |
| Setup gas ~10,000 lamports (~$0.002) | 2 signatures = 10,000 lamports = 0.00001 SOL; at live SOL $59.96 = **$0.0006**; data-PDA rent 0.00155904 SOL = $0.09348 (not withdrawable) | price/rounding only |
| Victim fixture fee=50000 steals 4 SOL principal from 1 SOL delta | fresh local test: 500% of 1 SOL delta = 5 SOL fee (victim signed; non-signer fails) | fixture arithmetic clarified: fee = 5×delta, victim loses 5 SOL after the 1 SOL transfer; no signer bypass on charge |

**Dossier claims found wrong / refined:** the dossier's phrase "immediate on-chain extractable USD = $0" is correct, but its "setup gas ~10,000 lamports (~$0.002)" is stale at SOL $59.96 — it is 10,000 lamports × $59.96/1e9 = **$0.0006**. Also the dossier's victim fixture math (4.00001 SOL loss) reflects a specific transfer/snapshot ordering; exact live local-validator positive control with fee=50000 and 1 SOL delta charges **5 SOL** (500% of delta) and requires the victim's signature. The bug itself is confirmed; no blocker false positive.

## 2. Cross-chain funding and repatriation (ETH treasury)

- **ETH -> Solana:** treasury can use a cross-chain aggregator (e.g. Relay or deBridge) or a CEX (Binance/Coinbase) withdrawing SOL and/or USDC to the Solana address. Asset acquired: native SOL for gas (and rent/fees). Fee/time: typical aggregator cost ~$0.20–1.00 fixed + small slippage, seconds to minutes; minimum tiny; failure modes: route outage, relayer delay, Solana congestion. Fallback: CEX SOL withdrawal then internal Solana transfer. Not needed for $0 extraction, but if ever attempted the setup needs only **~0.001 SOL ($0.06)** for a fresh wallet plus 10,000 lamports fees ($0.0006), well inside the $500 budget.
- **Solana -> ETH:** profit asset would be native SOL; exit via Relay/deBridge/Wormhole SOL->ETH (or SOL->USDC then bridge), or CEX deposit SOL -> withdraw ETH/USDT. Fee ~$0.20–1 fixed + slippage; time seconds–minutes; fallback CEX. **Not applicable at live state: profit is $0, so net repatriated value = $0.**
- **Gas-token acquisition:** SOL is the native gas token; acquired from ETH as above. Current data-PDA value (0.00155904 SOL ≈ $0.0935) is program rent and cannot be withdrawn by any instruction; not profit. No token exit/slippage calculation applies because there is no token position.

## 3. Private mempool / front-running

- **Solana has no public EVM-style mempool/Flashbots.** Transactions are forwarded to the current/next leader over TPU/QUIC; local nodes and RPC providers expose forwarding. Mitigation/private route: submit as a **Jito bundle** (`sendBundle` to a Jito block-engine endpoint) or direct low-latency RPC/TPU with priority fee. There is no guaranteed private ordering on Solana.
- **Copycat/front-run analysis:** anyone can replay the two unsigned setter instructions (they only need the real admin pubkey as a read-only non-signer). A copycat seeing the transaction could overwrite `feeAddress`/`fee` first. At live pin there is **no value to steal** (`charge` requires victim signer; fee flow dormant). If DSX clients later resume using on-chain `feeAddress`, a copycat or the real admin could reset the state at will, so exclusivity is weak. No front-running can extract data-PDA rent because there is no withdraw instruction.

## 4. Flashloan feasibility

Index `evidence/calculations.json` and `local_validator_poc.json`. The bug requires **zero principal** — only transaction fees for two state-change instructions — and there is no victim-withdraw path without a victim signature.

1. **Atomic flashloan of required asset:** required borrowed asset = none. Setup cost is 2 × 5,000 lamports = 10,000 lamports = 0.00001 SOL = **$0.0006**. Solana has no verified Aave V3/Balancer V2/Uniswap V3/Morpho general flashloan venue for SOL; even if an ad-hoc SOL flash loan existed, borrowing 0.00001 SOL adds a fee and cannot create repayment: the state PDA holds only 1,559,040 lamports (not withdrawable), and `charge` with a non-signer victim fails `PrivilegeEscalation` (proven in local validator). So an atomic flashloan is **unnecessary and cannot produce profit**.
2. **Acquisition-only flashloan:** no token acquisition is required; attacker only needs a payer wallet with ~0.00001 SOL. Borrowing the dust is strictly worse after fee. **Not applicable.**
3. **LP/receipt/PT token flashloan:** DSXFeeTaker has no LP shares, receipt tokens, or PT tokens; the program owns 0 token accounts (`evidence/fresh_rpc_reads.json`). **Not applicable.**
4. **Flashloan + collateralized loop:** no collateralized lending loop or oracle exists in this program; `snapshot`/`charge` only read SOL lamports and transfer to state.feeAddress, and every charge requires the user's signer. No loop exists. **Not applicable.**
5. **Cross-chain / non-atomic variant:** extraction would be non-atomic across blocks — attacker sets feeAddress now, then waits for an external DSX client/victim to sign a later `charge` with a positive SOL delta. That is a **speculative future stream** contingent on unverified off-chain client behavior and victim trades; no atomic substitute. Best funding if attempting the state takeover is self-funded ~0.001 SOL ($0.06) from the ETH treasury; bridge fixed cost ~$0.20–1 exceeds the dust setup.
6. **Final determination:** **not needed for state takeover; impossible to profit atomically** — no withdraw instruction, no active fee flow, and victim signature gate proven. `flashloan_feasible=false`, provider=`none (no borrow asset needed; Solana no relevant flashloan; charge victim-signer gate)`, fee=$0.

## 5. Minimum capital and loopability

- **All-in minimum (on-chain):** 2 setter transactions × 5,000 lamports = **10,000 lamports = 0.00001 SOL = $0.0006** (SOL $59.96); practical fresh wallet funding 0.001 SOL = **$0.06**; data PDA rent already exists and is not withdrawn. Total fits $500 by >3 orders of magnitude. No principal/escrow is required. Bridge funding if starting from ETH adds ~$0.20–1 fixed, still trivial but pointless for $0 return.
- **Loopability:** **not loopable now.** Binding constraints: (i) zero active fee flow / zero value in program; (ii) each `charge` requires a distinct victim user signature and a positive SOL delta in that user's account; (iii) `setFeeAddress`/`setFee` are global state overwrites, so any actor/admin can reset them; (iv) no autonomous instruction moves victim funds. Therefore `loops=0`, no cumulative profit curve, no break-even time, no maturity date. A hypothetical future fee stream (if DSX clients resume using on-chain `feeAddress`) is permissionless to hijack but still depends on external users choosing to sign charge transactions; not a live repeatable stream at this pin.

## 6. Maximum profit and siblings

- **Optimized size / max now:** **$0**. The program's only asset is the 1,559,040-lamport data-PDA rent (0.00155904 SOL ≈ **$0.0935** at SOL $59.96) and no instruction can withdraw it. The program owns no token accounts; the old fee wallet is closed (`null`). The state takeover itself costs $0.0006 and yields **-$0.0006** net if attempted (no income).
- **Fee flow evidence:** DefiLlama `total24h=0`, `total7d=0`, `total30d=0`, `totalAllTime=$7,467`; last nonzero day **2025-12-24** (value $1) and chart zeros through 2026-12-30 (`evidence/defillama_dsx_chart_tail.json`). On-chain data-PDA latest successful tx `3wmxFpQ5mNWvFmViUQFGgmD8Y8krxXSgA896xpb9NthbDBv7pTYznXasRt581xPZ5qqQFEh4bHJoH6RaaYLgXPHN` at slot 388,790,927 (2025-12-24T06:22:42Z). Program-address recent signatures in 2026-07 are unrelated failed calls from another program mentioning the ID (`ProgramFailedToComplete`), not DSX instructions; data PDA had no activity after 2025-12-24.
- **Sibling table:**

| Target | Chain | Address | Live value / liquidity | Est. extractable | Status / evidence |
|---|---|---|---:|---:|---|
| DSX DSXFeeTaker program | Solana | `c7RDNLE2ptRygabJHdP8nsyKFBoYEGksrcqrtccCdsx` | 1 program account: data PDA 1,559,040 lamports ($0.0935); 0 token accounts; fee wallet `3TJT...` null | **$0** | NO-GO; rent not withdrawable; fee flow dormant |
| DSX program siblings | Solana | `getProgramAccounts(c7RDN...)` | only data PDA `2cdywn...` | $0 | no other program-owned accounts |
| DSX off-chain bot/Terminal | off-chain | `t.me/DSXTrade`, `dsx.ag` | not inspectable; DefiLlama fees 0 | $0 now | UNVERIFIED future client behavior; requires victim charge signature |
| Other DSX deployments | other chains | DefiLlama DSX chains=[Solana] only | n/a | n/a | no cross-chain sibling found (`defillama_protocol_dsx.json`) |

- **Overlap check:** `pocs/INDEX.csv` (417 data rows at check) has only EX-396 for DSX; no prior `EX-01..EX-395` report references DSX/DSXFeeTaker (340 reports at check time); `evidence/overlap_check.json`. No duplicate GO.
- **What caps total:** no withdraw path for PDA rent, no active fee volume, no victim signer, and single-key upgrade authority can patch/revert.

## 7. Timing, locks and maturity

- **Gate:** there is no permissionless time/oracle gate for the state takeover (both setters are immediately callable), but **profit is gated by an external victim/user signing `charge`** after a positive SOL delta, and by the off-chain DSX client reading on-chain `feeAddress`. There are no live charge calls at pin. The gate cannot be manufactured by the attacker (proven: non-signer charge fails `PrivilegeEscalation`; `snapshot` alone only records lamports).
- **Locks / maturity:** state takeover requires no lock and no maturity; cost ~$0.0006 one-time. No funds are locked. `maturity_days=0`, `maturity_date=""`. No dated execution calendar reaches profit because expected net is $0; a speculative calendar would be T0: setFeeAddress/setFee → wait for unspecified future DSX client/user charge (not scheduled, dormant since 2025-12-24) → exit SOL via bridge/CEX if it ever occurs. Waiting is uneconomic/unspecified.

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract: no value/withdraw instruction; PDA rent 1,559,040 lamports cannot be withdrawn; fee flow dormant | H | H | Do not execute; preflight confirms program-owned accounts=1 (data PDA), token accounts=0, fee wallet null | $0 upside; no exploit |
| Smart contract: `charge` requires victim signer; non-signer fails `PrivilegeEscalation` | H | H | Proven in `local_validator_poc.json`; do not attempt non-signer charge | No permissionless drain |
| Smart contract: admin single-key upgrade authority `EA6d...` can upgrade/fix/reset state at will | H | M | No reliance on exclusivity; no capital at risk if not executing | State takeover non-exclusive |
| Off-chain client behavior: DSX Telegram bot/Terminal may hardcode old feeAddress or ignore on-chain state; unverified/dormant | M | H | Cannot verify off-chain source; expect $0; only consider if on-chain charge flow resumes | Future stream unverified |
| Market/competition: any actor can replicate unsigned setters; copycats/real admin can overwrite fee state | H | L | No value to protect at pin; if ever active, private Jito bundle only partial mitigation | No exclusivity |
| Execution: Solana blockhash/RPC/priority failure for two dust txs | L | L | Dry-run only; if ever attempted use fresh blockhash and skipPreflight simulation | ~$0.0006 cost |
| MEV/ordering: no private mempool on Solana; leader/TPU visibility of setter tx | M | L | Jito bundle/direct TPU; moot at $0 | Tx visible; no value |
| Bridge/funding: ETH->Solana fixed fee ~$0.2–1 exceeds dust setup/zero profit; SOL price variance | H | L | Do not fund; if ever needed use Relay/deBridge or CEX fallback | Avoidable loss |
| Regulatory/legal: intercepting future user fees or setting 500% charge could be unauthorized interference depending on jurisdiction | M | M | Read-only analysis; no broadcast, no funds moved; do not deploy against users | Execution/legal risk if broadcast |
| Counterparty: `feeAddress` now old closed wallet; DSX team may migrate to a new program | M | M | On-chain check of ProgramData/ELF and fee state each time; no capital at risk in NO-GO | Program could be replaced |

- **Worst-case loss:** $0 if the NO-GO is respected. If someone sends the two setter txs, worst-case on-chain loss is ~10,000 lamports **$0.0006** plus any funding/bridge fixed cost (~$0.20–1 if from ETH); no principal is locked. If a user later signs a malicious charge with fee=50000, that victim can lose up to 5× positive SOL delta (local positive control: 5 SOL for 1 SOL delta), but attacker cannot force it. No flashloan liquidation risk.

## 9. Execution package

- **Files:** `broadcast/README.md` (commands, addresses, abort conditions, private route, rollback), `broadcast/run.sh` (default read-only dry-run), `broadcast/submit.sh` (guarded broadcast requiring explicit env confirmation + key from env), `broadcast/dsx_takeover.py` (live preflight, instruction builder, dry-run; broadcast path checks ELF/owner, simulates, sends only with confirmation), `broadcast/tx_template.json` (instruction/account template, public only). Evidence includes fresh RPC reads, local validator proof, DefiLlama/market data, calculations, overlap check, dry-run output.
- **Exact commands:**
  ```bash
  cd execution-campaign/reports/EX-396-dsx-fee-taker-missing-signer/broadcast
  ./run.sh
  # output saved in ../evidence/dry_run_output.txt
  ```
  Dry-run expected: `PREFLIGHT {... "elfMatchesExpected":true, "oldFeeWallet3TJTExists":false, "state":{"fee":100,"feeAddressHex":"2474...","lastSnapshot":0} ...}`, `NO-BROADCAST REASON: ... Expected net now $0`, `DRY-RUN: no key read...`. No key is needed/read.
- **Broadcast (not recommended):** `export CONFIRM_BROADCAST=I_UNDERSTAND_BROADCAST_STATE_TAKEOVER_NO_PROFIT` and `export SOLANA_PRIVATE_KEY='...'` (in env only; never in files/history), then `./submit.sh`. Script requires `SOLANA_PRIVATE_KEY` from env, reads live program ELF (must equal `f8e38daf...802b`) and data owner, builds unsigned `setFeeAddress(attacker)` + `setFee(50000)`, simulates with `sigVerify:false`, aborts on simulation error, and sends only after confirmation. It never prints the key.
- **Preflight/abort conditions:** program/data/ELF mismatch → exit 2; missing confirmation/key on broadcast → refuse exit 3; simulation error → abort 4; dry-run never signs.
- **Simulation/fork evidence:** `evidence/local_validator_poc.json` (fresh local validator with live ELF + cloned data/admin; unsigned setters succeed, wrong key `Custom(0)`, non-signer charge fails `PrivilegeEscalation`, signer charge transfers 5 SOL for 1 SOL delta); `evidence/dry_run_output.txt` (live dry-run at slot 487,677,719 from the script).
- **Private-mempool submission:** no EVM-style private mempool; use Jito bundle `sendBundle` or direct TPU/low-latency RPC with priority fee. `run.sh` is read-only; `submit.sh` uses standard RPC `sendTransaction` with simulation. Copycats can duplicate state takeover.
- **Rollback/exit:** no attacker rollback; anyone (including real admin) can overwrite `feeAddress`/`fee`, and upgrade authority can upgrade program. If a future state takeover ever had value, exit is native SOL via Relay/deBridge/Wormhole or CEX; here $0. Worst case loss only dust fees.

## 10. Verdict and reasoning

**NO-GO — `no_go`.** Decisive verified blockers at fresh pin slot 487,674,818: (1) program holds only data-PDA rent **1,559,040 lamports** (no withdraw instruction) and **0 token accounts**; old fee wallet `3TJT...` is closed; (2) fee flow dormant — DefiLlama 24h/7d/30d = **0** and last successful data-PDA tx is **2025-12-24T06:22:42Z**; (3) local-validator proof shows unsigned setters work but `charge` with a non-signer victim fails `PrivilegeEscalation` — attacker cannot move user lamports; (4) only a speculative future off-chain DSX client/victim charge could generate a stream, and that behavior is unverified/dormant. Expected net now **$0**, max extractable now **$0**, min capital **$0.0006** (dust), no loop, no maturity. **What would flip the verdict:** (a) evidence that DSX clients have resumed and read on-chain `feeAddress`, with live successful `charge` transactions generating positive SOL deltas and a victim-signed flow permitting >$5 net after fees; or (b) discovery of a permissionless instruction in a new/fixed deployment that transfers user lamports/PDA rent to attacker without the user's signature. Neither exists at this pin. Residual caveats for parent: off-chain DSX bot/Terminal behavior is UNVERIFIED; the authorization bypass itself is HIGH-certainty on exact ELF but economic NO-GO is driven by zero live value + victim signer gate.

## 11. Evidence index

- `evidence/fresh_rpc_reads.json` — raw finalized Solana RPC responses (both endpoints) at slot 487,674,818 incl. program, programdata, data PDA, admin, old fee wallet, program accounts scan, token accounts (0), signatures, latest data-PDA transactions; parsed ELF sha256 and state.
- `evidence/local_validator_poc.json` + `evidence/local_validator_poc.py` — fresh local `solana-test-validator` run using exact live ELF and cloned live data/admin accounts with ephemeral in-memory keys; results described in §1/§4.
- `evidence/defillama_dsx_fees_summary.json`, `evidence/defillama_dsx_chart_tail.json`, `evidence/defillama_protocol_dsx.json` — live fee flow and protocol metadata.
- `evidence/market_prices_and_dex_liquidity.json` — live SOL/DUSK prices, DUSK DEX liquidity.
- `evidence/calculations.json` — all arithmetic: rent value $0.0935, setup cost $0.0006, expected/max $0, hypothetical fee math, loopability.
- `evidence/overlap_check.json` — 417-index and prior-report duplicate check.
- `evidence/dry_run_output.txt` — captured dry-run output of `broadcast/run.sh` (live slot 487,677,719).
- `evidence/fetch_live_solana.py` — read-only collection script (public URLs only).
- **Pinned blocks/slots:** fresh Solana finalized slot **487,674,818** (blockhash `6gHYGi25p1y6e7W9NhkDtu5a8ZWTVpronJ5n7UEUDHpo`, 2026-12-30T05:18:21Z); local-validator fresh source slot 487,674,818; historical data-PDA last tx slot 388,790,927.
- **UNVERIFIED:** off-chain DSX Telegram bot / Terminal (`t.me/DSXTrade`, `dsx.ag`) source and whether it reads on-chain `feeAddress`; whether/when fee flow resumes; exact live bridge quote not captured (irrelevant to $0). No broadcast, signing, approval or transfer was performed.
