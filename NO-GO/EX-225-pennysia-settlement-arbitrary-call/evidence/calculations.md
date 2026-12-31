# EX-225 calculations (Ethereum pin 26740056, 2026-12-30T02:11:47Z)

- Deployed PennysiaSettlement `0x3Aad...795E`: size 18,818 B, codehash `0xfdfa6d9caa67893b522eb6ae94bb708ca63be742d565d11fd597e94eba9b130d` (unchanged vs dossier).
- Live flags at pin: `swapEnabled() = false`, `sodaxOpenEnabled() = false`; `owner() = 0xF2DBC9404e7e4dA11c3BaAAb876a77526e648E91` (Safe 1.4.1 proxy, threshold 3/3, 3 EOA owners with code size 0, modules empty, guard 0).
- `executeSwap` reverts `SwapDisabled()` = `0x0a4f9ef2` at call time (empty-route probe reverted before route parsing); `cancelAndRecoverSodax` from non-operator reverts `NotAuthorizer()` = `0x9e5c42e8`.
- No live approved+funded victim: USDC allowances to Settlement are 0 for funded holders `0xf2ff...` (106.401437 USDC), `0x56ebc...` (689.475978 USDC), `0x5a6ab...` (19 raw units), `0x6108...` (0); `0x022a41...` retains allowance `115792...110429` but has balance 0. wstETH allowance for `0x56ebc...` = 0 (balance 0.0173677); YUNO victim `0x40a8...` retains max-minus-101000 allowance but has balance 0. Settlement token balances are 0.
- Dossier typo: YUNO token is `0x4b4f5286e0f93e965292b922b9cd1677512f1222` (6,282 B code, YUNo.finance, 18 decimals); dossier address `0x04b4f5286e0f93e965292b922b9cd1677512f122` has no code.
- Historical exploit tx `0x2716c50e...` at block 26399314 succeeded: gasUsed 2,182,174 at 340,878,452 wei/gas = 0.000744 ETH gas; moved 5,006.133489 USDC + 0.05 wstETH + 101,000 YUNO from four victims. At current marks (~$1,539.49/ETH) this historical take was ~$5,096 (USDC $5,006.13 + 0.05 wstETH ≈ $90) plus illiquid YUNO; already realized and not repeatable now.
- Hypothetical gas-only capital if re-enabled: 2,182,174 × 50,112,411 wei = 0.000109 ETH ≈ $0.17 (dust << $500); no flashloan needed.
- **Expected net now = $0; max extractable now = $0; min capital = $0** because no current path exists: swapEnabled=false + no approved/funded victim + owner 3/3 Safe cannot be triggered permissionlessly.
- Worst-case loss if someone attempted: gas only ~$0.17 on a reverting tx (no state change); no principal at risk.
