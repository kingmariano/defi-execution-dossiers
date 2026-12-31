# EX-43 calculations (all at pinned Robinhood Chain block 143723357, timestamp 2026-12-22T00:34:57Z)

## Live fork result (own-capital re-derivation)
Source: `fork_test.log` (test `test_LiveFeeUnderchargeIsDiscountNotProfit`, PASS, gas 2,904,845)
- Attacker start after funding own 1,000 USDG (plus 0.5 USDG pre-existing dust): `1,000,500,000` base units = 1,000.5 USDG.
- Deposit V = 1,000,000,000 (1,000 USDG), `extAmount = +V`, `fee = 0`.
- Split withdrawal: `extAmount = -500,000,001` (amt), `fee = 499,999,999` to self, recipient self.
- Protocol fee paid = `floor(amt * 50 / 10000) = floor(500,000,001*50/10000) = 2,500,000` = 2.500000 USDG.
- Normal fee on full note V = `floor(1,000,000,000*50/10000) = 5,000,000` = 5.000000 USDG.
- Fee saving vs honest = 2,500,000 = 2.500000 USDG.
- Attacker end balance = 998,000,000 = 998.0 USDG (0.5 pre-existing + 997.5 payout).
- Absolute attacker delta = `998,000,000 - 1,000,500,000 = -2,500,000` = **-2.500000 USDG before gas**.
- Vault USDG conservation: after deposit vault +1,000 USDG; after withdrawal vault returns to pre-deposit
  balance (recipient 497.5 + feeRecipient 499.999999 + protocol 2.5 = 1,000 USDG). No third-party principal.
- Coworker control: fresh generated proof for another recipient (0x70997970...) at the same live block
  also PASS (`fork_test_generated_proof.log`) and pays the same 2.5 USDG / nets -2.5 USDG.
- Protocol fee recipient live USDG balance at pin: 77,100,000 = 77.1 USDG.
- Vault balances at pin: 14.259310155345351946 ETH, 21,695.544474 USDG, 62,417,884.6736... SHERWOOD,
  2.334939026669446473 WZEC, 0.03424632 cbBTC/CEC185. TVL ≈ $49.4k + WZEC (~$1.2k at $500/ZEC).
- Live gas: eth_gasPrice 0x131aa00 = 20,100,000 wei (0.0201 gwei); fork gas 2,904,845 -> 0.000058387 ETH
  ≈ $0.0867 at ETH $1,484.12. So execution net ≈ **-$2.59** before repatriation at the dossier scale.

## Scale formula
For note V in any quote asset (withdrawFeeBps = 50, split at ~V/2), absolute net from own capital:
`net = -(floor(amt*50/10000)) < 0` for all V above floor threshold; fee saving vs honest is
`~0.25% * V` (bounded by `V*50/20000`), but you still end below your starting balance by the fee paid.
At V = 100,000 USDG: pay ~250 USDG, end with ~99,750 USDG, net **-250 USDG** vs start.
No combination of extData.fee / recipient / feeRecipient creates value > input note value because
the circuit enforces `sumIns + publicAmount = sumOuts`, `publicAmount = extAmount - fee`, and the vault
pays `recipient (amt - pFee) + feeRecipient (fee) + protocol (pFee) = amt <= V`.

## Cross-chain repatriation economics at PoC scale (own 1,000 USDG)
- Withdraw: 997.5 USDG.
- Across Robinhood USDG -> Ethereum USDC (live quote, 1,000 USDG): output 999.282999 USDC, fee 0.717001
  USDG (0.0717%), fill ~8s, min 0.500152 USDG, max 525,088.60646 USDG. At 997.5 USDG: ≈996.785 USDC.
- Mainnet USDC -> ETH Uniswap V3 0.05% pool: fee ~0.0038, L1 gas ~$0.01 at 0.0583 gwei.
- Net vs 1,000 USDG starting capital: ≈ **-3.23 USD** (plus execution gas), never positive.
- Canonical fallback: Robinhood Outbox 0xf0ce991ea4A0d2400A4AB49b20ae333f6Dce3DE9 7-day challenge + L1 claim.

## Siblings (live reads at pins noted)
- Robinhood legacy vault 0xf5Ba...: 0.0001 ETH + 0.018668 USDG (dust); 0xe884...: 0.000375333 ETH;
  qVault 0x3f1C...: 0.001 ETH; RewardClaimer 0xF7f7...: 0 ETH, 0 USDG.
- Ethereum SherwoodVault 0xF5Ba889964FFC6a90797F1fdDA0c8df713281D23 at ETH block 26682440:
  **1.267727834513447933 ETH (~$1,881)** vs dossier claim 0.00023 ETH; 12 leaves in native-ETH tree,
  same withdrawFeeBps=50/swapFeeBps=50, immutable codehash 0xcb9ab3a6... (ETH reads in
  `ethereum_vault_reads.json`). This change is a major dossier discrepancy; it creates no fee-evasion
  profit (same own-note-only formula). Logs query for deposit history was rate/archive-blocked (UNVERIFIED).
- Solana zkcash program source unavailable; sol_pool PDA live balance claim from dossier not re-audited
  in depth (UNVERIFIED; no verified cross-chain path or Rust source).
