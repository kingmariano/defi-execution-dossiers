# EX-312 Lympo — calculations (pinned Polygon block 99,925,600, 2026-12-30T01:25:36Z)

- Claim contract `0xD3d45c8cD27eBD7c7A6dFf85D49b448593EafE9a`, code 2,731 bytes,
  keccak `0x2d217d329311ab165416e23c9394589597f4722731913d48e663ed89fdccda0e` (matches dossier).
- SPORT balance at pin = **213,548.461256456 SPORT** (unchanged from dossier pin 99,829,900).
- Top historical voucher: caller `0x611909...`, 7,890 SPORT, deadline 1,442,397,427,550, signature usedSig=true.
  - `verify(token,7890e18,deadline,baseSig)` from caller = **true**; from attacker `0x...bEEF` = **false**.
  - `verify(..., baseSig || uint256(1))` from caller = **true**; `usedSig(base)` = true, `usedSig(base||1)` = false.
  - 27 trailing-byte replays (fork, block 99,925,600) pay 27 × 7,890 = **213,030 SPORT**, leaving
    **518.461256456 SPORT**. Fork gas for the 27-claim loop = **1,995,581**.
- Malformed-sig bug also real: 68 SPORT voucher's already-used low-s sig reverts, its high-s/flipped-v twin
  (`s' = n - s`) passes and pays 68 SPORT to the original caller only.
- 386 unique historical claimants; 378 are plain EOAs, 8 are 23-byte EIP-7702 delegation accounts
  (5 → MetaMask `EIP7702StatelessDeleGator` signature-gated, 2 → `Forwarder` receive-only, 1 → fixed-recipient
  sweeper). No plain contract claimant and no permissionless call path. All require the claimant's key.
- Gas at pin: gas price 28 gwei → 1,995,581 × 28 gwei = **0.05588 POL** × $0.05418 = **$0.00303**.
- Hypothetical exit **only if a claimant key were controlled** (not reachable):
  - Sell 213,030 SPORT into QuickSwap V2 SPORT/WPOL (2,528.765 WPOL / 6,361,430 SPORT): 81.7009 WPOL = **$4.4265**
  - SPORT/TOWER (613,199.88 TOWER / 2,229,160.7 SPORT): 53,342.34 TOWER = **$4.2579**
  - SPORT/REVV (300,112.92 REVV / 894,315.77 SPORT): 57,595.44 REVV = **$3.6987**
  - Gross **$12.3832**; gas $0.0030; bridge out 30 POL quote impact −$0.0248 / 300 POL quote ~0.9% → net ~$12.2–12.3.
  - Pools' 24h volume: $1.33 / $1.48 / $0.13 (DexScreener live) — thin.
- Funding gas from ETH treasury: Relay 0.001 ETH → 27.906 POL (impact −$0.0361, 2.33% fixed-cost dominated);
  0.01 ETH → 284.881 POL (−$0.0753). Minimum capital ≈ $1.54 (0.001 ETH) if no POL exists; gas-only $0.003.
- Flashloan: required principal $0; gas cannot be flashloaned; Aave V3 Polygon Pool holds 0 SPORT, Balancer V2
  Vault holds 0 SPORT, Uniswap V3 has no SPORT pool. Acquisition-only / LP-receipt / collateral loop impossible
  or pointless (no capital needed; claim pays SPORT to bound msg.sender).
- Max attacker-accessible profit now: **$0** (gate: no claimant key). Not loopable (voucher replay drains once
  per claimant set; no accrual/time path; no gate to manufacture).
