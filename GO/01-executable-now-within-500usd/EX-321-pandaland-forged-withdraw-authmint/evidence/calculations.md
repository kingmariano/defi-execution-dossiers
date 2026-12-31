# EX-321 PandaLand calculations and dossier reconciliation

## Pinned SmartBCH state (block 24,664,615, hash 0x6a423cb62bd45d3ed50c87e83902e44a4f7231941b04adcfe5b83e876ffc2f12, 2026-12-30T01:47:10Z)
- Game `0x549031e9bf4D7815da3b308Bb0B6C47D57772ba4`, code 5,528 B, keccak `0x2fb7ef5f6bc27c9287ef5888750e343b97d57f0a792b773ea04911394df581cd`.
- Slot 5 seed = `180303` (`0x2c04f`); slot 6 fund = `0x852cedffd2c66c07e454c2baa184340e3b19c9b5`; slot 7 PDA = `0x288B6Ca2eFCF39C9B68052B0088A0cB3f3D3B5f2`; slot 8 last hash `0x3fa62fe8fddaf5013a3531cf7068521834f29391cec6f8d1eae36417692ffdd2`.
- PDA totalSupply = `16546847505879205539125960` = 16,546,847.505879205539125960; maxSupply = `50550000000000000000000000` = 50,550,000; paused = false; owner = 0x9da0e0f74a4517e4d306220a940bfc087dad4766.
- PDA `authAddress(game)` selector `0x530c6449` returns true (`0x...01`).
- PDA code 5,404 B keccak `0x7f10d3b0ac9cc54c3d674c0e52d164857cd4ab1a103b591f54b0abe904dc1c45`; pair `0xa993...` code 9,078 B keccak `0x845cc74020f35152bfb16af921d4db605601f304d2bf5355324814df164db4b5`; WBCH 3,124 B keccak `0x821ffd1398754f2d5da00fdd6e0ffb1148ceebcc4f838faebae2473d7f6a0a1c`; bridge_sb 3,587 B keccak `0x33afd51e18efa93fa8b1bdbcc4e53b63070598b796b79a66ab69ee69e1e3b4bc`.
- Capacity = 50,550,000 − 16,546,847.505879205539125960 = 34,003,152.494120794460874040 PDA.
- `eth_call withdraw(0x1111...,180304,30602837244708715014786636,0xddc45d... )` returns success; wrong hash reverts `checknum is invalid`; estimateGas = 165,683 (`0x28733`).

## Exploit arithmetic
- tokenId = seed + 1 = 180304; amount = floor(capacity × 9 / 10) = `30602837244708715014786636` wei = 30,602,837.244708715014786636 PDA.
- fund mint = floor(amount / 9) = `3400315249412079446087404` wei = 3,400,315.249412079446087404 PDA.
- eventHash = keccak256(abi.encode(180304, attacker, 180303, amount)) = `0xddc45d6553fe6916b52522e46615924151e8c9123ce9aeb1c79087a9b80ab5f2`.
- PDA totalSupply after = 50,550,000 exactly (maxSupply consumed).

## Exit path — fork-tested at block 24,664,615 (`evidence/forge_live_verify.log`)
1. MISTswap PDA/WBCH pair `0xa993...`: reserves PDA 12,369,724.119698593901564247 / WBCH 2.768912576796999368. Standard 0.3% formula:
   `out = 30602837244708715014786636 × 997 × 2768912576796999368 / (12369724119698593901564247×1000 + 30602837244708715014786636×997) = 1970169961334560179` wei = **1.970169961334560179 WBCH** (matches dossier).
2. BenSwap WBCH/bbUSDT pair `0x8909C0a4Dc8E6029F39590441CB0983A2f7C81d`: reserves WBCH 25.373869612149876626 / bbUSDT 652.284133886177932471. BenSwap router `0x0c1C...` swapExactTokensForTokens(WBCH -> bbUSDT) in fork returns **46.910597312302375508 bbUSDT** (0.2% BenSwap fee). Fork also confirms `approve(bridge)` + bridge `0x5c5b9f8f` burns the bbUSDT (attacker balance 0; bridge balance 0) and emits BridgeOut for BSC.
3. Only two PDA pairs exist in MISTswap factory (618 pairs scanned) and zero PDA pairs in BenSwap factory (470 pairs scanned). Second pair PDA/HOLY reserves 27,764.816 PDA / 2,284.358 HOLY; HOLY has no meaningful WBCH exit (largest HOLY/WBCH pair has only 0.000609 WBCH), so its verified realizable value is $0.
4. BenSwap bridge on BSC holds 10,607.754558721433185210 USDT (plenty for 46.91), 0.421085720918433208 BCH, 0.019121 BTCB, 0.080077 ETH, 664.787 BUSD. Docs say bridge is free and supports USDT/BCH; recent SmartBCH bridge logs show 39 outgoing and 2 incoming events in last 1M/100k blocks; multiple historical BSC recipients received exact bridge amounts (e.g. 0xf7b2... has 10.1 EBEN matching a 10.1 EBEN BridgeOut).

## Costs and net (USD)
- Gross verified exit: 46.910597312302375508 bbUSDT (burned on SmartBCH; to be claimed as USDT on BSC via BenSwap Manual Claim).
- Outbound Relay quote BSC USDT -> Ethereum ETH for 46.910597312302375508 USDT (`evidence/relay_quotes.json`): input value $46.863124, output 0.030286192236865049 ETH worth $46.680496, total impact $0.182628 (0.39%), ~4s.
- Inbound Relay quote Ethereum ETH -> BSC USDT for 0.002 ETH: input $3.082626, output 3.057662 USDT ($3.054568), loss $0.028058 (0.91%). Capital float stays with user; only fees are cost.
- BSC gas: ~5-6 tx at 0.05 gwei, ~$0.02 total (Relay quoted gas $0.0018 per deposit; claim/approvals/withdraw tiny).
- SmartBCH gas: full path fork gas 661,038 × 0.1 gwei = 6.61038e13 wei = 0.0000661038 native SBCH ≈ $0.0118 at BCH $178.65 (dossier uses negligible gas; even paying it in USDT via bbUSDT->WBCH costs < $0.02).
- Bridge fee: $0 per docs and event amount (46.910597 bbUSDT burned in full); manual BSC claim is a BSC tx gas cost included above.
- **Expected net now = 46.680496 − 0.028058 − 0.02 − 0.0118 = $46.62** (max $46.62).
- Min capital: $1.50 (1.00 USDT bridge float recoverable + ~$0.50 gas/slippage buffer). Fits $500 budget.

## Dossier reconciliation
| Item | Dossier (block 24,652,136) | Live (block 24,664,615) | Difference |
|---|---:|---:|---|
| PDA totalSupply | 16,546,847.505879205539125960 | 16,546,847.505879205539125960 | none |
| seed slot5 | 180303 | 180303 | none |
| pair reserves | 12,369,724.1197 PDA / 2.768912576797 WBCH | identical | none |
| WBCH out | 1.970169961334560179 | 1.970169961334560179 | none |
| valuation | 1.97017 × $181.12 = $356.84 | verified WBCH exit = 46.910597 bbUSDT; after Relay/fees **$46.62** | dossier assumed WBCH par to BCH; no verified WBCH->BCH par bridge exists (SmartBCH official 2023 notice: peg not fully backed; hop.cash out of service; BenSwap bridge has no WBCH mapping) |
| profit now | ~$356.8 | **$46.62 net** | dossier overstated ~7.6×, still GO |
