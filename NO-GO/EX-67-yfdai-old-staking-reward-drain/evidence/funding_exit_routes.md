# EX-67 — ETH treasury funding and repatriation routes (Ethereum mainnet, chain ID 1)

## Funding: ETH → target chain

- **Treasury chain = target chain = Ethereum mainnet (chain ID 1).** No cross-chain bridge is needed.
- **Asset:** native ETH (also the gas token). **Fee:** $0 bridge / 0 gas-token swap. **Time:** instant. **Minimum:** none (any wei; practical minimum is the 61 YFDAI route: `0.051779227907062900 ETH` buy cost + gas).
- **Gas-token acquisition:** native ETH is already the treasury asset; no swap/bridge. At pinned block 26,682,540 baseFee = `0.082329129 gwei`; gas cost for the measured 765,106-gas call sequence = `0.00006299 ETH` = `$0.0932`; conservative 912,106 gas including 7×21,000 intrinsic = `0.00007509 ETH` = `$0.1111`.
- **Fallback if capital starts on another chain:** bridge to Ethereum via a native rollup bridge, Across, or Stargate (not needed here; adds bridge fee/time/contract risk and is not priced into the $2.31 net). CEX withdrawal to Ethereum is an alternative but unverified here.

## Repatriation: target chain → ETH

- **Route (primary, measured in fork at block 26,682,540):** YFDAI → WETH via Uniswap V2 Router `0x7a250d5630B4cF539739dF2C5dAcb4c659F2488D` `swapExactTokensForETH(amountIn, minOut, [YFDAI,WETH], recipient, deadline)` → native ETH sent directly by the Router (no unwrap needed). Pair `0x84E34df6F8F85f15D24Ec8e347D32F1184089a14` reserves at pin: `3.416418866354742324 WETH / 4097.920695941869335874 YFDAI`.
- **Fee / slippage / time:** 0.3% V2 fee + constant-product price impact included in fork output. At 30-day 61 YFDAI cycle, selling `63.340290068493150684 YFDAI` returned `0.053418012797282002 WETH` (vs `0.051779227907062900 WETH` buy cost = `+0.001638784890219102 ETH`); time <1 minute/1 block; minimum any.
- **Net repatriated value (30d cycle):** final ETH `0.053418012797282002` = **$79.03** at ETH $1,479.4314; buy cost $76.60; gross profit **$2.4245**; minus conservative gas $0.1111 = **$2.3134 net**. No bridge fee. `0.00163878 ETH` is already native ETH.
- **Fallbacks (checked at block 26,682,540):**
  - Uniswap V3 YFDAI/WETH 0.3% pool `0xe3df1cf82757aa29664289992e9ec7e50ec48d13`: liquidity `129,247,894,988,068,459`, balances only `0.031298444639749328 YFDAI / 0.000115660913411274 WETH` (dust, not viable for 63 YFDAI).
  - Uniswap V3 YFDAI/WETH 1% pool `0x00ef3b7e122853ba088a1833f7bd3b5ad3dd0d32`: liquidity 0, balances 23 wei YFDAI / 20 wei WETH.
  - Sushi V2 factory `getPair(YFDAI,WETH)` = `0x000...000` (no pool).
  - Hold YFDAI or sell via any external CEX/OTC: **UNVERIFIED** liquidity/price; not relied on.
- **Bridge risk:** none in base path. Worst-case bridge fallback risk is contract/delay/wrapped-asset risk if capital must originate off Ethereum.

## Value ceiling check

The entire legacy pool balance is `3.606510658501163750 YFDAI`; at the V2 marginal price `0.000833695700782592 ETH/YFDAI` and ETH $1,479.4314, the absolute gross value ceiling is **$4.4483** before fees/gas — below the $5 bar. No funding/exit route can make the pool worth more than its 3.6065 YFDAI balance without new deposits/ETH price/YFDAI price changes.
