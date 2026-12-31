# Titan Exchange — SponsorTipPayment over-credits the 5,000-lamport fee refund on every call, allowing batched tip-pairs to mint lamports from the sponsor vault

**Protocol:** Titan Exchange (Solana DEX aggregator / meta-aggregator) · **Chain:** Solana mainnet-beta · **Target:** wave 33 agent 6, `titan-exchange` (queue rank 1610) · **Class:** U-04/U-07/U-08 sponsor fee/rebate accounting; AGG-05/AGG-07 fee-buffer accounting
**Component:** `sponsorKDrY6B1TXJQ5GKUdvGNSbSKRsW8UxGp82Q5Q` — `SponsorTipPayment` instruction (data `[3]`)
**Pinned state:** Solana slot **486787242** · **Verdict:** EXTRACTABLE / **MEDIUM** · **Status:** LIVE on-chain (exact deployed ELF `sha256 c64da9a3edf8ce073e33cb707a6fcab3e436a92dc3b550c55998c2a21f6871a5`, program code length 56,616 bytes; sponsor vault `8,462,107,847` lamports)

## 1. Summary

Titan Exchange's sponsor program reimburses a wallet's priority/Jito tip and network fee. For each `SponsorTipPayment` call it transfers a fixed **1,005,000 lamports** from the sponsor vault to the user — **1,000,000 lamports** to cover the tip plus **5,000 lamports** to cover the Solana transaction fee — after checking that the next top-level instruction is a `SystemProgram.transfer` of at least 1,000,000 lamports from the user to an allow-listed tip account.

The 5,000-lamport Solana network fee is paid **once per transaction**, not once per instruction. A transaction containing **N** `(SponsorTipPayment + 1,000,000-lamport tip transfer)` pairs pays the 5,000-lamport fee once but receives **N × 1,005,000 lamports** of reimbursement. Each pair is therefore net **+5,000 lamports** before the single transaction fee, and the signer's net is:

```
attacker_net = 1,005,000*N − 1,000,000*N − 5,000 = +5,000*(N − 1) lamports
sponsor_vault_delta = −1,005,000*N lamports
```

With the canonical live tracker quota of 25, a single 991-byte transaction (`25` pairs) yields **+120,000 lamports** and drains **25,125,000 lamports** from the sponsor vault into the allow-listed tip account (25,000,000 lamports) plus the attacker (120,000 lamports net of the 5,000 fee). With the maximum live tracker quota of 128, six transactions (`25,25,25,25,25,3`) yield **+610,000 lamports**.

This is a real but **small and quota-bounded** positive-net bug. It requires an already-onboarded wallet whose `SponsorshipTracker` PDA has nonzero quota; creating or modifying a tracker requires the sponsor authority `46Nb3c42CC6C6zdRYw2hSsbsbBBz51qSPPM1mqqwzwwj` signature.

## 2. Addresses and live state

| Role | Address / value |
|---|---|
| Sponsor program | `sponsorKDrY6B1TXJQ5GKUdvGNSbSKRsW8UxGp82Q5Q` |
| ProgramData | `F4MwDEvy1zHnedFeDDDfQ6wcrAWf5WqYGTeM9iQzdHWB` (upgrade authority `H92mY1R6CYDPpHjisrE3C7xqfgp7751f2R13aRoT4SbB`, Squads v4 vault; last ProgramData slot 363856808) |
| Sponsor vault PDA | `HSNvdhAEvXtNfMjE5h6qyVSQmqQ1weEhg8LFi8Z11vMn` — **8,462,107,847 lamports** (8.462107847 SOL), data `00fe` |
| SponsorshipTracker PDAs | 12,052 live accounts (36 bytes; seeds `["sponsorship_tracker", user]`; user pubkey bytes 0–31, quota `u16` at offset 32, bump byte 34); total rent 13,755,299,100 lamports. Quotas: 9,966 @25, 712 @10, 202 @0, 190 @24, 150 @23, … max **128** |
| Sponsor authority | `46Nb3c42CC6C6zdRYw2hSsbsbBBz51qSPPM1mqqwzwwj` (system account, 154,150,365 lamports); required signer for `InitializeSponsorshipTracker` / `ModifySponsorTracker` |
| Allow-listed tip account used in PoC | `TJzUUoKA3ngRDkgf6g42r2tv4uUNnf2S2mngawi61fi` (also observed Jito `96gYZGLnJYVFmbjzopPSU6QiEV5fGqZNyN9nmNhvrZU5`); arbitrary/self/non-allowlisted destinations rejected with Custom 1 |
| Parent DEX router | `T1TANpTeScyeqVzzgNViGDNrkQ6qHz9KrSBS4aNXvGT` (Squads v4 vault authority `H92m...`; Atlas PDA `D5YqVMoSxnqeZAKAUUE1Dm3bmjtdxQ5DCF356ozqN9cM` owns 182,558 token accounts / 359.795 SOL rent) |
| Limit orders program | `TitanLozLMhczcwrioEguG2aAmiATAPXdYpBg3DbeKK` (vault manager `4TCQqem7...`, 36 token vaults / 632.2218 wSOL + 50,741.54 USDC etc.; 148 orders reconcile to vaults with no deficit) |
| ALT extender | `ALTMANw3yee5L7ZhweJamz71p9Ps6aUbfWApEs4oyrJr` (no value) |

All four primary programs share Squads v4 upgrade authority `H92mY1R6CYDPpHjisrE3C7xqfgp7751f2R13aRoT4SbB`; upgrades such as T1TAN slot 485563596 execute `SQDS4ep65T869zMMBKyuUq6aD6EgTu8psMjkvj52pCf` `VaultTransactionExecute`. Four sibling Titan products share the initial deployer `dpycD9RwY5PQw375YvkrmPU7neAM4JTbwtMMWeXBcKL` but have separate upgrade authority `dpycD9R...` and are outside the aggregator swap path: `titan-perps` `HvKBtW5UL1wyZ8EPJzWCfzAiW4efw3dQpdcACThiBaNS`, prediction market `TitanPMKPXnrJc3ZmwUVZQcs4X1wmbQNq1chnyDibjk`, token-claim `c1aimAiUfMU2RfJGJopT3FouDcjePWv2uitNHxGheSy`, volume-check `checkvoG4jQeFsSQ4pG1HihE88H9eCgZ4T4x4vHidh5`.

## 3. Bug and path

`SponsorTipPayment` accounts (from disassembly/LiteSVM behavior):

```
0. user              (signer, writable)
1. sponsor_vault     (writable; PDA seeds ["sponsor_vault", bump], data 00 fe)
2. sponsorship_tracker (writable; PDA seeds ["sponsorship_tracker", user])
3. instructions_sysvar (Sysvar1nstructions1111111111111111111111111)
```

Instruction data: `[3]`. The program:

1. checks the tracker is the user's `sponsorship_tracker` PDA and has quota > 0 (quota is read from offset 32, decremented by 1, and written back; quota 0 / extra calls revert `InvalidAccountData`);
2. inspects the next top-level instruction (via the instructions sysvar): it must be a `SystemProgram.transfer` whose source is the same user, whose destination is an allow-listed tip account, and whose amount is at least 1,000,000 lamports;
3. transfers a fixed **1,005,000 lamports** from the sponsor vault to the user.

`SponsorTipPayment` is accepted only as a **direct top-level** instruction pair: invoking it through an attacker program via CPI fails with Custom 0. It does not, however, require that it be the only sponsor/tip pair in the transaction. Allowing multiple pairs is the bug: each call re-adds the 5,000-lamport network fee even though the transaction pays that fee only once.

The harness builds a legacy transaction with a compute-budget limit and N repetitions of:

```
[ SponsorTipPayment([user, sponsor_vault, tracker, instructions_sysvar], data=[3]),
  SystemProgram.transfer(user -> TJzUUo..., 1,000,000 lamports) ]
```

The signer pays one 5,000-lamport fee. Every pair reimburses 1,000,000 tip + 5,000 fee, hence a net +5,000 per pair beyond the first.

## 4. Verified before/after state (exact deployed ELF, LiteSVM)

PoC: `waves/wave_33/work/titan-exchange/poc/poc_sponsor_reimb.js` loads the exact deployed sponsor ELF (asserts SHA-256 against `evidence/sponsor_vault_state.json`) and the pinned live sponsor vault account lamports/data into LiteSVM 1.6.5. No mainnet broadcast is performed.

| Scenario | Pairs / txs | Attacker Δ (lamports) | Sponsor vault Δ (lamports) | Tip account Δ (lamports) | Tracker quota after |
|---|---:|---:|---:|---:|---:|
| N=1 control | 1 pair, 1 tx (391 B) | 0 | −1,005,000 | +1,000,000 | 24 |
| N=2 | 2 pairs, 1 tx (416 B) | **+5,000** | −2,010,000 | +2,000,000 | 23 |
| N=20 | 20 pairs, 1 tx (866 B) | **+95,000** | −20,100,000 | +20,000,000 | 5 |
| Quota 25 max single tx | 25 pairs, 1 tx (991 B) | **+120,000** | −25,125,000 | +25,000,000 | 0 |
| Follow-up after quota 0 | 1 pair, 1 tx | −5,000 (fee; tx fails `InstructionError [1] InvalidAccountData`) | 0 | 0 | 0 |
| Live max quota 128 across 6 txs | 25,25,25,25,25,3 | **+610,000** | −128,640,000 | +128,000,000 | 0 |

For quota 25 at pin: vault before `8,462,107,847` → after `8,436,982,847` lamports. For quota 128 across 6 txs: after `8,333,467,847` lamports. Each pair's tx includes a 5,000-lamport fee; the attacker's `attacker_delta` values above are post-fee balance changes.

Mainnet read-only controls (simulateTransaction / account reads, no broadcasts):
- underlying program behavior confirmed on exact deployed bytecode; the live vault account held `8,462,107,847` lamports at slot 486787242 and still held the same amount at slot 486791598.
- Atlas custody WSOL ATA substitution in T1TAN `swap_route_v3` fails `Tokenkeg ... OwnerMismatch (0x4)` because transfers use the user's authority; `close_token_ledger` wrong token/authority fails 6012/6014; TitanLoz fake `feeReceiver`/`takerOutput` fails Custom 5, wrong maker cancel Custom 2, fake full-close `makerOutput` panics/reverts; SponsorTipPayment via CPI fails Custom 0; arbitrary/self/non-allowlisted tip destinations fail Custom 1.

## 5. Economics

- Canonical tracker quota 25: per tracker **+0.00012 SOL ≈ $0.0071** (SOL $59.54 on 2026-12-28; CoinGecko $59.58 / Jupiter $59.536); sponsor vault pays 25.125M lamports to realize this.
- Max live quota 128: **+0.00061 SOL ≈ $0.0363** across six transactions (same 0.5% leakage rate against the 8.462 SOL vault).
- If quota were unbounded (it is not): `floor(8,462,107,847 / 1,005,000) * 5,000 = 42,100,000 lamports` (0.0421 SOL ≈ $2.51) — still only 0.5% of the vault, because each call is refunded 1,005,000 for a 1,000,000 tip.
- Required capital: 25,000,000 lamports (0.025 SOL) tip float for a 25-pair tx, returned to the allow-listed tip account in the same transaction; no capital lockup, no oracle/timing dependency. Tip recipient is protocol allow-listed (not attacker), so the attacker's gain is only the fee over-credit.

## 6. Gate, preconditions, and risks

- **Gate / precondition:** attacker must control an onboarded wallet for which a `SponsorshipTracker` PDA has already been initialized with quota > 0. `InitializeSponsorshipTracker` and `ModifySponsorTracker` require the sponsor authority `46Nb3c42CC6C6zdRYw2hSsbsbBBz51qSPPM1mqqwzwwj` signature (tested: `IncorrectAuthority` without it). There are 12,052 live trackers; a fresh attacker wallet cannot create one or top up quota. A mismatched/nonexistent tracker fails (`InvalidInstructionData` / `UninitializedAccount`).
- **Bounded impact:** quota u16, live max 128; per-tracker profit ≤ ~0.00064 SOL before tx fees. If many onboarded accounts are controlled, profit scales per tracker; vault exposure is 8.462 SOL in total. This is rated **MEDIUM** confidence / small materiality rather than HIGH.
- **Other paths:** larger custody pools (Atlas 359.8 SOL rent + tokens; TitanLoz 632.2 SOL + 50.7k USDC; sponsor vault 8.462 SOL) did not yield an unprivileged drain in tested paths. Withdraw instruction layout for TitanLoz was not fully solved (guessed layouts return Custom 3/NotEnoughAccountKeys; all 148 orders have `out_withdrawn=0`) — residual risk noted but unrelated to the verified sponsor finding.
- **Sibling programs:** titan-perps, prediction market, token-claim and volume-check share deployer `dpycD9R...` but not the Squads upgrade authority and are not reachable from the aggregator swap/limit/sponsor flows; inventoried in the address file for lineage only.

## 7. Reproduction

Inside the workspace (uses GitHub Actions CI helper, read-only mainnet RPC state is pinned in evidence):

```bash
cd [local-workspace]
bash ci/ci_heavy.sh --wave 33 --slug titan-exchange --job sponsor-poc2 --timeout 30 \
  --command 'set -o pipefail; mkdir -p ci-output; cd poc && npm install --no-audit --no-fund >/dev/null 2>&1 && TITAN_POC_OUT=../ci-output/sponsor_poc_out.json node poc_sponsor_reimb.js | tee ../ci-output/sponsor_poc.log'
```

- Successful run: **CI run 52191601085** (`conclusion=success`), artifacts at
  `waves/wave_33/work/titan-exchange/ci-artifacts/run-52191601085/audit-ci-w33-titan-exchange-sponsor-poc2/`
  (`ci-output/sponsor_poc_out.json`, `ci-output/sponsor_poc.log`, `evidence/sponsor_vault_state.json`).
- Local invocation (LiteSVM, node_modules removed after testing):
  `cd waves/wave_33/work/titan-exchange/poc && npm install --no-audit --no-fund && node poc_sponsor_reimb.js` — exits 0 and asserts `N=1 -> 0`, `N=2 -> 5000`, `N=20 -> 95000`, `N=25 -> 120000`, `quota128 -> 610000`.
- Evidence files: `evidence/sponsor_vault_state.json` (pinned slot 486787242, vault 8,462,107,847 lamports, ELF hash), `evidence/live_verify.json` (slot 486792400 tracker/limit/Atlas reconciliation), `evidence/program_table_verified.json`, `probes/summary.json`.
- First CI attempt (`52191422214`) failed before running because the PoC referenced a stale `.so` filename; the ELF was renamed to `sponsor_program.elf`, the PoC path fixed, and the rerun passed. No mainnet broadcasts were made.

## 8. Suggested fix

Reimburse the 5,000-lamport network fee at most once per transaction (or omit the per-call 5,000 and reimburse only the tip amount, 1,000,000 lamports), or reject more than one `SponsorTipPayment` in the same transaction. Also verify the transaction fee payer matches the reimbursed user if the intent is to cover a specific signer's fee.
