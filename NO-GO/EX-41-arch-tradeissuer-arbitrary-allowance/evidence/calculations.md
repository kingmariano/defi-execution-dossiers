# EX-41 calculations (pinned Polygon 99463301, Ethereum 26682447)

## Full exit of all value tokens (fork-verified, `fork_exploit_and_controls.log`)
- WEB3 3,376,555,070,271,659,798 wei split 25% into fee-3000 pool + 75% into fee-10000 pool -> 283,636,946,630,994 + 835,390,585,319,698 wei WETH.
- CHAIN 310,096,743,616,457 wei -> fee-3000 WETH 1,371,446,968,406 wei.
- fxADDY 27,454,984,889,392 wei -> fee-500 USDC 299 raw units.
- fxAEDY 10,143,027,241,432,335 wei -> fee-500 WETH 53,368,976,025,694 wei.
- WBTC 34 wei -> fee-500 WETH 9,998,937,353,836 wei.
- USDC.e 1,000 raw -> fee-100 USDC 998 raw units.
- Stolen WETH kept: 3,041,586,392,208 wei.
- **Total WETH = 1186808478690836 wei = 0.001186808478690836 WETH**
- **Total USDC = 2521 raw = 0.002521 USDC**

## USD value (DefiLlama prices 2026-12-22: ETH $1487.50411915, USDC $0.99984403085, POL $0.05589)
- WETH: 0.001186808478690836 * 1487.50411915 = **$1.765383**
- USDC: 0.002521 * 0.99984403085 = **$0.002521**
- Gross exit value = **$1.767903**

## Costs
- Polygon gas: dry-run estimate 6,617,770 gas; live eth_gasPrice 275 gwei (base 250 gwei + priority); conservative 300 gwei = 1.985331 POL = **$0.11096**.
- Net while still on Polygon = $1.65694.
- Relay Polygon WETH -> Ethereum ETH quote (`relay_polygon_weth_to_eth.json`): input 1186808478690836 wei WETH -> output 0.001170405333161355 ETH ($1.74098 at DefiLlama ETH); quote total impact -$0.026302; fill ~4 s; origin gas 0.34726716636428234 POL ($0.01941); relayer fee 0.024415 USDC.
- **Net repatriated to Ethereum ≈ $1.61313** (plus 0.002521 USDC). Below $5 threshold by ~$3.39.

## Dossier difference
- Dossier claimed gas 5,118,818 * 275 gwei = 0.001407675 POL (~$0.00008), which is off by 1000x: it is 1.407675 POL (~$0.079). Fresh deploy+exploit+fork dry-run estimate 6,617,770 gas gives ~$0.10-0.12.
- Dossier's $1.4-1.9 gross range is consistent with our realized $1.77 gross; after all costs and repatriation net is **$1.61**, still below $5.
