# EX-259 ZKSynth siblings and duplicate/overlap check

Duplicate check 2026-12-30 against `pocs/INDEX.csv` (416 dossiers) and all `execution-campaign/reports/EX-01..EX-223/REPORT.md`:
- `grep -iE "zksynth|synthex" pocs/INDEX.csv` -> EX-259 (ZKSynth) and EX-176 (SynthEx Escrowed claim-unlock). Different contracts/asset/mechanism; no duplicate.
- Only EX-176 report references SyntheX: its target is EscrowedSYX/BaseTokenRedeemer unlock on Arbitrum block 536119075; our target is legacy SyntheX PoolC/PoolF collateral (Pool proxy `0x8d6E...` / `0x0546...`, shared impl `0x2199...`), zero-fee ERC20X flashloan inflation, not the SYX escrow request path. No shared exploit path.
- No other ZKSynth report in EX-01..EX-223.
- Deployer lineage sweep in dossier: 153 live deployer-created contracts; 117 legacy Arbitrum v1.1.0 contracts (2 pools: C/F), 36 Scroll v0.6.0 contracts. Scroll pools have zero collateral/token balances (dossier state `scroll_code_at_37292592.json`; current Scroll read not required for the NO-GO because Arbitrum cap is decisive; marked UNVERIFIED in report? verified at dossier pin 37292592 only).

## Sibling table

| Target | Chain | Address | TVL/liquidity | Estimated extractable | Status | Evidence |
|---|---|---|---|---|---|---|
| Pool C legacy v1.1.0 | Arbitrum | `0x8d6E834277E4f513BacF83B0A87524c913eF8691` (impl `0x2199...`) | holds WETH 0.001599546559386971, ARB 2.403069329567493473, WBTC 2 sats, USDC 1.570943, lUSDC 66,328.44879546 | accessible fresh-price borrowers: WETH 0.000220254909400487 + ARB 0.01 + USDC 0.001 + WBTC 2 sats = $0.34269; lUSDC $1,682.10 blocked; 0xc98f USDC 0.022208 blocked by zero-balance lUSDC membership | LIVE; flashloan path fork-proven | `evidence/arb_final_pin_raw.json`; `evidence/ZKSynthForkTest.t.sol` |
| Pool F legacy v1.1.0 | Arbitrum | `0x0546458d110Dff9D394C0F4621423Bc8f009A779` | holds WETH 0.0025, USDC 0.110444, USDT0 0.1 | accessible 0x92ff WETH 0.001 + 0x90f8 USDC 0.1 = $1.64396 | LIVE; fork-proven | `evidence/arb_final_pin_raw.json` |
| Off-contract residual / ACTIVE accounts | Arbitrum | 142 accounts from logs audited | 11 accounts have shares>0 and collateral>0; 4 lUSDC-balance accounts + 0xc98f (zero lUSDC balance but lUSDC membership) blocked; 4 accessible victims; 2 zero-collateral debt accounts | included above; no other value | LIVE audit at 537930991 | `evidence/arb_account_audit.json` |
| lUSDC collateral (Lodestar) | Arbitrum | lUSDC `0x7b57...970e`; 4 PoolC accounts | 66,328.44879546 lUSDC -> redeemable 1,682.100044 USDC (market cash 2,104.088353) | $1,682.10 if oracle fixed | LIVE but BLOCKED: PoolC getAssetPrice(lUSDC) and getAccountLiquidity(lUSDC holders) revert "Price not fresh"; Lodestar oracle requires startedAt==updatedAt; Chainlink rounds never equal | `evidence/oracle_lusdc_evidence.json`; `evidence/lusdc_chainlink_rounds.json` |
| Scroll SyntheX v0.6.0 pools | Scroll | deployments 534352 (Pool A etc) | 0 collateral/0 token custody at dossier pin 37292592 | 0 | no value found in dossier sweep | `research/.../wave_34/work/zksynth/evidence/scroll_code_at_37292592.json` |
| SynthEx EscrowedSYX claim (EX-176) | Arbitrum | EscrowedSYX `0xd4b3...` / BaseTokenRedeemer | 10,000 SYX claim; no SYX DEX liquidity ($0 realization in EX-176 NO-GO) | 0 | separate path/asset; not duplicate | `execution-campaign/reports/EX-176-synthex-escrowed-claim-unlock/REPORT.md` |
