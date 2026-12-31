# EX-130 calculations (pin 536397272, ts 1798146848 = 2026-12-24T21:14:08Z)

## Gross drain (fork-proven, production contract, buffers=10 units)
- V1 USDT vault: loanA 5,169,826; profit 5,169,816 units = 5.169816 USDT
- V2 USDT vault: loanA 958; profit 948 units = 0.000948 USDT
- V2 WETH vault: loanA 160,397,315,547,310 wei; profit 160,397,315,547,300 wei = 0.0001603973155473 WETH
- V2 WBTC vault: loanA 799 sat; profit 789 sat = 0.00000789 WBTC
- Frozen at pin: USDC, DAI, FRAX Aave reserves (cannot supply -> cannot drain)
- Production `IthilDrainer.attackAll()` returns 0.037721419247113260 ETH for 0.034 ETH input:
  gross net = 0.003721419247113260 ETH = $5.75294 at WETH $1545.90 (Aave oracle at pin).
  (Fork trace includes exact Uniswap V3 fee-500 acquisition of 20 USDT and 40,000 sat WBTC and exits of 25.170764 USDT / 40,789 sat to WETH.)

## Costs (live at pin / live L1 gas)
- L2 gas: deploy 4,288,240 + attack 7,368,060 = 11,656,300 gas * 20,016,000 wei = 0.0002333125008 ETH = $0.36068
- L1 calldata fee (Arbitrum): 19,574-byte creation code * 16 L1 gas/byte = 313,248 L1 gas * 0.081767819 gwei mainnet basefee = 0.0000256136 ETH = $0.03960
- ETH->Arbitrum Across fee on 0.0343 ETH: 0.0000078255 ETH = $0.01209 (output 0.0342921745; 2s)
- Arbitrum->Ethereum Across fee on final 0.037721419 ETH: pct 0.0008009785 => 0.0000302140 ETH = $0.04671 (6s)
- L1 deposit tx gas (150k gas est at 0.0818 gwei): 0.000012265 ETH = $0.01896
- Total all-in cost = $0.47803

## Net and capital
- Expected net now = $5.75294 - $0.47803 = **$5.27491**
- Minimum all-in capital: initial L1 ETH = bridge input 0.03426674 + L1 gas 0.00001227 = 0.03427901 ETH = **$52.99** (working capital 0.034 ETH + 0.0002589 ETH L2/L1 gas on Arbitrum)
- Budget $500: headroom ~$447. No loop: manager exposure reaches 80% cap after one drain per vault; residual vault liquidity < 20% / dust; any further attempt reverts InvestmentCapExceeded or yields <$0.001.
- Flashloan: Aave V3 Pool 0x794a... USDT flashloan 20 USDT tested on fork at pin: premium 5 bps = 10,000 units (0.01 USDT), repayment 20,010,000; feasible but unnecessary because own capital $53 < $500 and attack is fully atomic.
