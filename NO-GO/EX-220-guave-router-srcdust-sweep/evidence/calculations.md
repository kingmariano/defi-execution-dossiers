# EX-220 Guave — live economics (detailed arithmetic)

Prices (Coingecko, captured with state at 2026-12-24): ETH = $1541.21, POL = $0.056257, USDC = $0.99975. Fresh state pins: Polygon 99626327, Base 74773568; finance/bridge pins Polygon 99627652, Base 74783509.

## Per-token live sweep economics

| Chain | Token | Router amount | Price USD | Liq USD | Exit value USD | Gas cost USD | Tier0 fee USD | Swap fee+slippage USD | Net if swept USD | Optimal? |
|---|---|---:|---:|---:|---:|---:|---:|---:|---:|---|
| polygon | EVAA `0xfB106B267d23A037893509E361275DCea6f55266` | 100 | 0.00008991 | 71929.63 | 0.008991 | 0.001857 | 0.000000 | 0.00002698 | 0.007107 | YES |
| polygon | BEAT `0x3504C1Bb5D78aC46C2FeFD3F70703a57c0D14Bc0` | 50 | 0.0001879 | 150384.91 | 0.009395 | 0.001857 | 0.000000 | 0.00002819 | 0.007510 | YES |
| polygon | GENESIS1 `0x1Dd051CDb0e60e28ddc47EA2278285E43F4Df681` | 50050 | 1.8E-7 | 144010.12 | 0.009009 | 0.001857 | 0.000000 | 0.00002703 | 0.007125 | YES |
| polygon | SANTA_P `0xEB7aC98e4FfF85FaBA8EcAa10d0DED182b3294af` | 50000 | 2.095E-8 | 167688.0 | 0.001048 | 0.001857 | 0.000000 | 0.00000314 | -0.000813 | no |
| polygon | AI `0xC098fF539Aa6354860D3D26753c673217B258D68` | 20 | 0.0004525 | 362009.7 | 0.009050 | 0.001857 | 0.000000 | 0.00002715 | 0.007166 | YES |
| polygon | SUT `0x000E82652A3c0eA435E2fC67B436afB33E60F000` | 50 | 0.00007323 | 58588.32 | 0.003661 | 0.001856 | 0.000000 | 0.00001098 | 0.001794 | YES |
| base | SANTA `0xBE5f0E1de25b5031f6a8Ba2b3eD94A1079954CA3` | 50 | 0.0002123 | 169889.95 | 0.010615 | 0.001115 | 0.009401 | 0.00003185 | 0.000066 | YES |
| base | MAGA `0x51b92122fe58883601fbA4e99Fc6F7f98ce0D1e0` | 32 | 0.0002903 | 0.0 | 0.000000 | 0.001115 | 0.009401 | 0.00000000 | -0.010517 | no |
| base | CLAUDE `0xA8DEF24B9e5cF402E14D6f94e2e460499377d3aa` | 2 | 0.0009451 | 897022.29 | 0.001890 | 0.001091 | 0.009401 | 0.00000567 | -0.008608 | no |
| base | ESSE `0x158609Cc4E5E1Eb12d8D03329860E597d8048358` | 27 | None | 0 | 0.000000 | 0.001149 | 0.009401 | 0.00000000 | -0.010551 | no |
| base | THE BUILDERS `0xa530054B71c1Aeb63B2B4C7BF42773e2D6167323` | 25 | None | 0 | 0.000000 | 0.001093 | 0.009401 | 0.00000000 | -0.010494 | no |
| base | ZORRA `0xbA42a3f0b0dBaDEeaa974C1D30dd46aBc7845468` | 21 | None | 0 | 0.000000 | 0.001105 | 0.009401 | 0.00000000 | -0.010506 | no |
| base | NEIRO `0xA00302D7Ff6748f279058a20E92D18f38BF7df46` | 20 | None | 0 | 0.000000 | 0.001291 | 0.009401 | 0.00000000 | -0.010693 | no |
| base | LFI `0x8BAE29C22c2738a50B711a274B2fD99bDC7934A1` | 15 | None | 0 | 0.000000 | 0.001291 | 0.009401 | 0.00000000 | -0.010693 | no |
| base | BITPE `0x3c9d20389406Bc2F478A5c594bE9dD76C10c2FC4` | 15 | 0.0003851 | 288859.16 | 0.005777 | 0.001291 | 0.009401 | 0.00001733 | -0.004934 | no |
| base | XST `0x3D8e5BAa1f7c566cE0085C194Fe783c702e9e3a2` | 10 | 0.0002138 | 171049.55 | 0.002138 | 0.001291 | 0.009401 | 0.00000641 | -0.008561 | no |
| base | NVIDIA `0x7500cBc8efC0B9ef54E44fDfE816683c1de3C185` | 8 | 0.000395 | 296304.29 | 0.003160 | 0.001291 | 0.009401 | 0.00000948 | -0.007542 | no |
| base | AXIS `0x96BE7F2970d6cC83bFF94A51027955214C3fD397` | 6 | None | 0 | 0.000000 | 0.001291 | 0.009401 | 0.00000000 | -0.010693 | no |
| base | UDOF `0x3f2EB20393e5f35e1cF4C024D90f8741A5e80454` | 2.02 | 0.0004942 | 395377.74 | 0.000998 | 0.001090 | 0.009401 | 0.00000299 | -0.009497 | no |

- Gas measured in fork: Polygon 117,833–117,884 per call at 280 gwei = 0.0330064 POL = $0.0018569/call; Base 117,884–139,625 at 0.006 gwei = 0.0000007235 ETH = $0.001115/call plus L1 data fee sample ≈ $0.0000012.
- Tier-0 fee: 6,099,435,462,298 wei on both chains = 0.0000060994 native. On Polygon = $0.000000343/call (negligible); on Base = $0.0094005/call (dominant).
- Optimal local extraction: 5 Polygon tokens (skip SANTA_P because gas $0.0018569 > value $0.0010475; skip everything on Base except SANTA marginal +$0.000066; Base net is effectively $0 and risky).
- Optimal Polygon net = $0.0307007. Base marginal net = $0.0000664. **Total optimal local net = $0.0307671** (vs $0.041154 gross sweepable; dossier said ~$0.0412 net, omitting gas; dossier also mis-stated Polygon gas as 41.25e12 wei instead of 4.125e16 wei; corrected gas cost is ~$0.0018569/call, not $0.00000235).
- Legacy routers holding liquid tokens: Polygon legacy 0x297370… 50 SUT = $0.0036615; Base legacy three routers = $0.0254966; total legacy liquid $0.0291581 (not fork-tested, excluded from max).
- Fees/MEV: Atomic single-tx per token, no approval; flashloan fee 0 if self-funded; DEX 0.3% fee and price impact 2V/L included; impact < $0.000001.

## Cross-chain funding/repatriation (ETH treasury)

- ETH→Polygon: Across native route not enabled; Across USDC 1 USDC quote fee 5,076 micro-USDC ($0.005076) + gas, fill 1s. Official Polygon PoS Portal fallback has L1 gas deposit + checkpoint claim gas (not simulated; fixed cost > dust). Minimum operating POL needed for 5 optimal calls = 5 × 0.0330125 = 0.1650625 POL = $0.009285.
- Polygon→ETH: Across USDC quote for 1 USDC = fee 19,035 micro-USDC ($0.019035), fill 7s; quote for actual net $0.041154 USDC returns HTTP 400 AMOUNT_TOO_LOW. Official PoS exit requires Ethereum claim tx gas ≫ $0.04. Therefore ETH-treasury repatriation of the ~$0.031 local net is not economical; realizable USD on Polygon (local) ≈ $0.0307, ETH-treasury net ≈ $0 (bridge minimum/claim gas > value).
- ETH→Base: Across 0.001 ETH quote fee 1,967,432,567,555 wei = $0.00303, fill 2s; actual need 0.0000068 ETH returns AMOUNT_TOO_LOW. Base→ETH: 1 USDC quote fee 20,560 micro-USDC ($0.02056), fill 7s; actual $0.033 quote AMOUNT_TOO_LOW; Base official bridge L1 claim gas > value. Base net is ~$0 anyway.
- Fallbacks: CEX withdrawal/deposit fixed fees ($1+) > total gross; another bridge still fixed fee > $0.04; holding tokens on Polygon yields local value only.

## Flashloanability proof (all hypotheses)

1. Atomic flashloan of native gas/fee asset: required per call Polygon = 0.0330125 POL ($0.001857), total 0.16506 POL ($0.009285). Providers at fresh Polygon pin: Balancer V2 Vault holds 869,335.4 WPOL ($48,906); Aave V3 aToken holds 28,307,951.6 WPOL ($1.592M); Aave premium 5 bps (fee on 0.165 POL = 0.0000825 POL = $0.00000464), Balancer fee 0. Base per call = 0.000006823 ETH ($0.01052); Balancer Vault holds 21.19 WETH ($32,651), Aave aToken 18,706.55 WETH ($28.83M), Aave fee 5 bps = $0.00000526. Flashloan feasible in size but **unnecessary**: required capital is <$0.02; EIP-3156 loan cannot pay tx gas outside the loan anyway; wallet budget $500 is >50,000× larger.
2. Acquisition-only flashloan: not applicable — the target tokens already sit in GuaveRouter; attacker acquires no token and needs no principal beyond gas.
3. LP/receipt/PT token flashloan: no LP/receipt/PT token is involved in the sweep; not applicable.
4. Flashloan + collateralized loop: no repeatable yield; each token balance is a one-time pot; a loop cannot create additional router balance; not applicable.
5. Cross-chain/non-atomic variant: no cross-chain timing; one atomic call per token on the target chain; non-atomic substitute unnecessary.
**Determination: unnecessary (capital is dust: $0.0093 operating POL + ~$0.005 bridge fixed cost, far below $500).**
