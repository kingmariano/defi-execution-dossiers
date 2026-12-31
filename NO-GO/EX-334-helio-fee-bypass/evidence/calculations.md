# EX-334 calculations (all arithmetic)

Fresh Solana mainnet pin: slot **487659341**, block time 1798604559 (2026-12-30T04:22:39+00:00), epoch 1128. Read-only simulation only; no signing/broadcast.

## Live deployed code
- P1 `ENicYBBNZQ91toN7ggmTxnDGZW14uv9UkumN7XBGeYJ4`: ELF sha256 `702a610fd556c87e1815ac8c7147e26ecff65581448d18a6a806b952903d3863`, last deploy slot 272937680, upgrade authority `4tgC8LDoaFydDjA8WYxgufF5xdJAcgnAgbVyX3HY8JxQ` (matches dossier).
- P2 `3KPRuKWxV6PtneZXbokMBwdF4T9brCFx7FcmKJ2tPqqt`: ELF sha256 `6ce54c61343457b60da6922b1970777e84850ac0ca8b4a240593d868202a5857` (unchanged; hard-coded 35 bps control).
- Payment account `EwHKf84aPb7xQzgLPq4ZXyZG8JjmBgup6yJ1MzQ5ocB3`: amount `4500000000` raw = **4500.000000 USDC**, withdrawal `0`, endAt 1733676015 (2024-12-08T16:40:15+00:00) -> expired, token balance `4500000000` raw = **4500.000000 USDC**.
- Stored recipient `DyhwMPB6pi1br7XAoio5xJS56DPLXG5BfE8G8n3aw6w5` is a system-owned wallet (`owner=11111111111111111111111111111111`, lamports 999941668), not a PDA/attacker-controlled program.

## Fee bypass arithmetic (recipient-only)
- `withdraw(baseFee=0)` simulation with stored recipient signer: logs `['Program log: Amount to withdraw 4500000000, fee 0, total: 4500000000']` -> recipient gets **4,500.000000 USDC**, fee **0**.
- `withdraw(baseFee=35)` simulation: logs `['Program log: Amount to withdraw 4484250000, fee 15750000, total: 4500000000']` -> fee `15,750,000` raw = **15.750000 USDC**; recipient `4,484,250,000` raw = **4,484.250000 USDC**.
- Fee avoided by the recipient on this stream: **15.750000 USDC** (0.35% of 4,500). This accrues only to the stored recipient (`DyhwMP...`), not to an arbitrary caller.
- Dossier aggregate P1 USDC escrow 57,832.132166 USDC -> intended 35 bps fee = **202.412462 USDC** (illustrative; only recipients can claim it; not attacker-extractable). SOL excess 16.438436913 SOL -> intended fee 0.057534529 SOL.
- `withdraw(baseFee=10000)` control reverts `InvalidFee` 6014.
- Non-recipient signer negative control: simulation with signer `9xQeWv...` (fee payer = recipient so fee failure does not mask it) returns **`UnauthorizedSigner` 6015** at `withdraw.rs:15`. An arbitrary attacker cannot invoke withdraw successfully.
- Attacker extractable value at current state: **$0.00**. Maximum extractable: **$0.00**.
- Gas for a recipient withdrawal: Solana base fee 5,000 lamports = 0.000005 SOL (~$0.0003 at ~$59/SOL; implied from live Relay SOL quote); min capital for the recipient path is gas dust ~$0.01; for an attacker the path is unreachable.

## Flashloan / acquisition hypotheses
1. Atomic USDC flashloan: impossible to help. `withdraw` takes no caller funds and its account list is fixed (13 accounts, no lender); ed25519 signer must equal stored recipient. Even with unlimited borrowed USDC, attacker cannot satisfy signature; non-recipient sim returns 6015.
2. Acquisition-only flashloan: no acquisition market. PaymentAccount is a P1-owned PDA; IDL instructions are createPayment/createSolPayment/cancelPayment/cancelSolPayment/withdraw/withdrawSol/singlePayment/singleSolPayment/topup/topupSol with no transfer/assignment of recipient; stored recipient immutable.
3. LP/receipt/PT token flashloan: no receipt/PT token represents a payment account; `withdraw` does not accept one.
4. Flashloan + collateralized loop: no borrow/collateral path; withdraw pays stored recipient from payment token account.
5. Cross-chain/non-atomic: signature gate persists across all chains/transactions; no bridge or non-atomic flow changes stored recipient.

## Time / loopability
- Stream expired (`endAt` 1733676015 < block time 1798604559); no accrual remains. The 4,500 USDC is already fully vested to the recipient. No permissionless stream/loop reaches $5 because no non-recipient signer succeeds. Not `maturity_gated`; no dated maturity.
