# Helio — Caller-controlled `baseFee` allows 100% fee bypass on Solana Program 1 payment withdrawals and cancels

**Protocol:** Helio Pay / Helio Protocol (Solana; acquired by MoonPay Jan 2025, rebranded MoonPay Commerce)
**Track:** `payments-fintech` (Payments; queue rank 2200)
**Verdict:** **EXTRACTABLE — HIGH**
**Wave / agent:** 45 / 1
**No EX number assigned** (parent assigns campaign EX IDs)
**Primary pinned state:** Solana mainnet slot **487020956** (simulateTransaction proof; no transaction broadcast)

## Program family and addresses

| Role | Address | Evidence / state at proof slot |
|---|---|---|
| Helio Program 1 (P1) | `ENicYBBNZQ91toN7ggmTxnDGZW14uv9UkumN7XBGeYJ4` | On-chain Anchor program (`BPFLoaderUpgradeab1e11111111111111111111111`); ProgramData `Hzfe2FnvTqSDbGDaVco4xETgSsjxD5EeUCn3e7hss8Tk`; upgrade authority `4tgC8LDoaFydDjA8WYxgufF5xdJAcgnAgbVyX3HY8JxQ`; last deployed slot **272937680**; ELF sha256 `702a610fd556c87e1815ac8c7147e26ecff65581448d18a6a806b952903d3863`; on-chain IDL account `5hVtMoA23K3Fw94Mu9sxb8WE2vR1edEPcK9CSWLnDHNx` (v1.0.1). Holds **7,157** program-owned accounts (5,791 payment accounts size 226, 1,365 SOL payment accounts size 113, 1 IDL size 3,266). |
| Helio Program 2 (P2) | `3KPRuKWxV6PtneZXbokMBwdF4T9brCFx7FcmKJ2tPqqt` | ProgramData `CKnnaxYJkzKYErdicN4vVgVSfDwrkEHkZUsRWXHK8P5v`; upgrade authority `GFWcBy8Uv6jt9bC3vzd69r2euMXw1T1WyA4k5pAnbWeV`; last deployed slot **166643546**; ELF sha256 `6ce54c61343457b60da6922b1970777e84850ac0ca8b4a240593d868202a5857`. **Hard-codes 35 bps** (see control below). |
| Helio NFT escrow | `Gfz4VD7NmjyxeQexzLtwqpxUVkXHGQ61BTD6XUB5j55x` | Separate NFT escrow program (139 size-178 escrow accounts; no excess SOL). Not part of this fee path. |
| Helio fee wallet | `FudPMePeNqmnjMX19zEKDfGXpbp6HAdW6ZGprB5gYRTZ` | Hard-coded recipient in program validation; USDC ATA `4QRgo3t3RSYJzRLUS8wkXdCb586HRxLGRuu2wZiTSXsN` (`InvalidFeeAccount` 6011 if substituted). |
| DAO fee wallet | `JBGUGPmKUEHCpxGGoMowQxoV4c7HyqxEnyrznVPxftqk` | Hard-coded recipient; USDC ATA `FifJQ3ZjZBKh9h4ugUdza1rtmYwGZCDFoZJbL2cEzTX5`. |

P1 escrow value at the evidence snapshot: **57,832.132166 USDC** (`57,832,132,166` raw, mint `EPjFWdd5AufqSSqeM2qN1xzybapC8G4wEGGkZwyTDt1v`) plus other SPL balances (BONK 84,138,001; MPLX 4,762; others) and **16.438436913 SOL** excess over rent in SOL payment accounts (unclaimed amount field `16,438,400,000` lamports across 143 pending accounts). Full account/token snapshot is in `research/campaigns/remaining-defi-categories/waves/wave_45/work/helio/evidence/state_summary.json`.

Address lineage and the full EVM/Solana deployment set are in `research/campaigns/remaining-defi-categories/addresses/helio.json`.

## Bug

On **Helio Program 1** (`ENic…`), the platform/DAO fee is not fixed by the program. The payment lifecycle instructions take a caller-supplied `baseFee` argument (basis points, `u64`) and compute the fee from it:

- `withdraw(baseFee: u64)` accounts: `signer`, `recipient`, `recipientTokenAccount`, `paymentAccount`, `paymentTokenAccount`, `helioFeeTokenAccount`, `daoFeeTokenAccount`, `helioFeeAccount`, `daoFeeAccount`, `pdaSigner`, `mint`, `tokenProgram`, `systemProgram`.
- `cancelPayment(baseFee: u64)`, `cancelSolPayment(baseFee: u64)`, `withdrawSol(baseFee: u64)`, and `singlePayment(amount, baseFee, remainingAmounts)` / `singleSolPayment(amount, baseFee, remainingAmounts)` carry the same caller-supplied `baseFee`.

The program accepts **`baseFee = 0`** with no floor. Its only bound observed is an upper-bound rejection at `baseFee >= 10_000` (`InvalidFee` / error 6014, i.e. 10,000 bps = 100%). At `baseFee = 35` the fee is 0.35%; at `baseFee = 0` the fee transfers to the hard-coded Helio and DAO fee token accounts are **0**, and the full payment (or full accrued interval amount) is sent to the recipient.

P1 accounts are ordinary program PDAs derived from the creator; the withdraw instruction requires the signer to be the stored recipient (`UnauthorizedSigner` 6015 for another signer), so the fee bypass is executed by the payee on their own stream — it is not third-party theft. It is still an unprivileged extraction path because the payee can call the deployed program directly and keep the fee that the protocol intended to charge (same class as the accepted fee-bypass dossiers in this campaign).

### Why the fee can be zero

- The on-chain IDL (`5hVt…`, v1.0.1) shows `baseFee` as an instruction argument on every withdraw/cancel/single-payment path; there is no immutables/min-fee account or signed quote in those instructions.
- The deployed program computes `fee = amount * baseFee / 10_000` and with `baseFee=0` logs `fee 0` and transfers the full amount (proved by simulation below).
- The Helio/DAO fee wallets are raw-constrained (`ConstraintRaw` if substituted), so an attacker cannot redirect the fee; the only degree of freedom is the fee **rate** itself, which the caller sets.

## Proof / reproduction (read-only mainnet `simulateTransaction`)

Script: `research/campaigns/remaining-defi-categories/waves/wave_45/work/helio/evidence/simulate_fee_bypass.py`
Output: `research/campaigns/remaining-defi-categories/waves/wave_45/work/helio/evidence/simulation_outputs.json`

```bash
cd [local-workspace]/research/campaigns/remaining-defi-categories/waves/wave_45/work/helio/evidence
python3 simulate_fee_bypass.py
```

The script builds the `withdraw` instruction with the on-chain Anchor discriminator (`sha256("global:withdraw")[:8]`) and serializes the caller-supplied `baseFee: u64`, uses `simulateTransaction` with `sigVerify=false` and `replaceRecentBlockhash=true` against Solana mainnet (RPC `https://solana-rpc.publicnode.com`), and never signs or broadcasts. It targets the existing, fully funded, expired USDC payment account:

- Payment account: `EwHKf84aPb7xQzgLPq4ZXyZG8JjmBgup6yJ1MzQ5ocB3`
- State: `amount = 4,500,000,000` raw USDC (4,500 USDC), `withdrawal = 0`, `startAt = 1710348015`, `endAt = 1733676015`, `interval = 2592000`; sender `5EMr9jqZ4f7v4o3ekv2F7HLRxKSaqyimkKULQdxj1dtt`; recipient `DyhwMPB6pi1br7XAoio5xJS56DPLXG5BfE8G8n3aw6w5`; payment token account `3bZXLCV6myUW6hxWrXuSWmkERnEEnzr8XyheKyxQe9tB`; PDA signer `ATUaZqAFTXFS2swcW7RbXcpWg2Aq3RpBmNTrpxHF3gUR`; mint USDC `EPjFWdd5AufqSSqeM2qN1xzybapC8G4wEGGkZwyTDt1v`.
- Token account balance equals 4,500 USDC at the proof slot.

Observed simulation results at slot **487020956/487020957** (`err = null`):

| Call | Program log | Fee raw | Recipient raw | Result |
|---|---|---:|---:|---|
| `withdraw(baseFee=0)` | `Amount to withdraw 4500000000, fee 0, total: 4500000000` | **0** | **4,500,000,000** (4,500.00 USDC) | success, fee bypassed |
| `withdraw(baseFee=35)` | `Amount to withdraw 4484250000, fee 15750000, total: 4500000000` | 15,750,000 (15.75 USDC) | 4,484,250,000 (4,484.25 USDC) | success, standard 0.35% fee |

Additional read-only probes during recon at the same program confirmed:

- `baseFee=0` → fee 0; `baseFee=1` → 0.01%; `baseFee=35` → 0.35%; `baseFee>=10000` → `InvalidFee` 6014.
- `withdraw` with a signer other than the stored recipient → `UnauthorizedSigner` 6015; recipient/token/fee accounts are raw-constrained (substituting accounts fails `ConstraintRaw`), so the bypass only sets the rate; it does not redirect funds.
- P2 control (`3KPR…`): `cancelSolPayment` on expired 0.8 SOL account `5veFLNki2B3JqUjJvkJkxvbBzn5k6UDFDuL1vshMyV5c` with caller `baseFee=0` still reports recipient **797,200,000** lamports and fee **2,800,000** lamports (`35 bps` of 800,000,000). P2 ignores the P1-style variable fee and is not affected. (P2 size-112/225 legacy accounts additionally fail deserialization in the current P2 binary; not claimed here.)

## Before / after state (per call)

For the 4,500 USDC payment account `EwHK…` at the proof slot:

| State | Before | After `withdraw(baseFee=0)` | After `withdraw(baseFee=35)` |
|---|---:|---:|---:|
| Payment token account `3bZX…` | 4,500,000,000 raw | 0 | 0 |
| Payment account `EwHK…` `withdrawal` | 0 | 4,500,000,000 | 4,500,000,000 |
| Recipient ATA delta | — | **+4,500,000,000** | +4,484,250,000 |
| Helio + DAO fee ATAs delta (combined) | — | **0** | +15,750,000 (split by program between the two fixed fee ATAs) |
| Fee avoided vs 0.35% schedule | — | **15,750,000 raw = 15.75 USDC** | — |

## Economics

- **Fee schedule bypassed:** 35 bps (0.35%) observed with `baseFee=35`; the caller can set 0 bps. On the single 4,500 USDC stream that is **15.75 USDC saved per claim**.
- **Live P1 value at stake:** 57,832.132166 USDC unclaimed in P1. If all P1 USDC were withdrawn at the 0.35% schedule, intended fees would be **≈202.41 USDC**; a recipient calling directly with `baseFee=0` keeps that amount. SOL payment accounts have 16.438436913 SOL excess over rent (16.4384 SOL unclaimed), intended fee ≈ **0.0575 SOL**.
- **Cost:** one Solana transaction per withdrawal/cancel; base fee 5,000 lamports plus optional priority fee, negligible versus 15.75 USDC on a single stream. No flash loan, no bridging, no capital lockup beyond the recipient’s own already-vested payment. The payee can build and send the instruction directly with any Solana wallet/SDK; no Helio frontend or API is required.
- **Gate:** none beyond already holding a P1 payment account as recipient (or being the sender/authorized party permitted to cancel/single-pay). The stream `EwHK…` is expired and withdrawable now; any active P1 stream’s accrued interval is similarly withdrawable with `baseFee=0`.

## Risks / caveats

- **Scope of gain:** fee avoidance on the caller’s own payment, not theft of other users’ principal. The program still enforces signer/recipient authority and hard-coded fee accounts; substituting a fake fee account or recipient fails `ConstraintRaw`/`UnauthorizedSigner`.
- **Variable-fee program only:** the issue is in P1 `ENic…`. P2 `3KPR…` hard-codes 35 bps and does not take a caller fee rate (control above); EVM Helio proxies (`0xbCe4…` on Ethereum/Base, `0x644c…` on Polygon) are non-custodial `payment()` routers that pull only from `msg.sender` and hold zero balances, so they are not part of this finding.
- **Upgradeable program:** P1 upgrade authority `4tgC8LDoaFydDjA8WYxgufF5xdJAcgnAgbVyX3HY8JxQ` could patch the program to a minimum fee (a privileged response, not a precondition of the current finding). As long as the current ELF sha256 `702a61…` is deployed, the bypass survives.
- **Adjacent non-claimed findings:** expired `cancelPayment` appears to accept an arbitrary signer while paying the stored parties (griefing/fee effects only, no attacker profit); P2 legacy size-112/225 accounts now fail deserialization after an upgrade (funds stuck, no attacker gain). Neither is required for this EXTRACTABLE verdict.

## Falsifier

A call to the **currently deployed** P1 program `ENicYBBNZQ91toN7ggmTxnDGZW14uv9UkumN7XBGeYJ4` (ELF sha256 `702a610f…`) for `withdraw`/`cancelPayment`/`singlePayment` with `baseFee=0` that either reverts with a fee-floor error or transfers a nonzero fee to `FudPMe…`/`JBGUG…` would overturn this finding. The proof simulation at slot 487020956 shows `withdraw(baseFee=0)` succeeds with log `Amount to withdraw 4500000000, fee 0, total: 4500000000`, whereas `baseFee=35` charges 15,750,000 raw USDC — so the fee is demonstrably caller-controlled and bypassable.
