# EX-49 funding, gas-token and repatriation routes (Ethereum mainnet)

Treasury chain is Ethereum mainnet (chain ID 1). The exploit target is also on
Ethereum mainnet, so **no cross-chain bridge is required** in either direction.

## ETH / gas-token acquisition

- The attacker needs only ETH on Ethereum mainnet for gas. It is the treasury asset.
- Sources: existing ETH treasury balance, a CEX withdrawal to Ethereum mainnet, or an
  on-chain DEX purchase. No wrapped gas token or bridge is needed.
- Gas budget at pinned block 26682350 (`baseFeePerGas = 66,569,555 wei = 0.0666 gwei`):
  - Drain both pools in two direct transactions: `eth_estimateGas` 73,734 (RP0) +
    73,722 (RP1) = 147,456 gas = 0.000009816 ETH ≈ **$0.0146** at ETH/USD $1,486.8244
    (Chainlink feed `0x5f4eC3Df9cbd43714FE2740f5E3616155c5b8419` at pinned block).
  - Full exit to ETH (7 separate transactions, measured on fork plus 21,000 intrinsic
    each): 893,948 gas = 0.000059510 ETH ≈ **$0.0885** at pinned base fee (no priority
    fee included; a priority fee increases cost modestly).

## Profit asset exit: USDM → ETH (real liquidity checked on fork)

Profit asset after drain is USDM `0x59D9356E565Ab3A36dD77763Fc0d87fEaf85508C`
(18 decimals, Mountain Protocol USD; $0.999526 at DefiLlama snapshot timestamp
1797895274).

### Primary route (fork-verified at block 26682350)

1. **Curve stable-ng USDM/sDAI pool** `0x425BfB93370F14fF525aDb6EaEAcfE1f4e3b5802`
   (coins(0)=sDAI `0x83F20F44975D03b1b09e64809B757c47f942BEeA`,
   coins(1)=USDM; balances at pin: 12,379.72 sDAI / 26,545.76 USDM).
   - `get_dy(1 -> 0, 119,110,218,394,820,870)` = **100,502,212,398,495,150 sDAI**.
   - Fork `exchange(1,0,amount,0)` returned **100,502,212,398,495,149 sDAI**.
   - Fee/slippage for this dust size: ≤0.06% vs USDM face; min amount ~0.
2. **sDAI ERC-4626 redeem** `0x83F20F...redeem(shares, attacker, attacker)`:
   - Fork returned **119,043,051,172,943,528 DAI**.
   - Conversion at pin: 1 sDAI = 1.184481986370324833 DAI.
3. **Uniswap V3 DAI/WETH 0.05% pool** `0x60594a405d53811d3BC4766596EFD80fd545A270`
   via SwapRouter02 `0x68b3465833fb72A70ecDF485E0e4C7bD8665Fc45`
   `exactInputSingle(DAI→WETH, fee=500)`:
   - Quoter at pin: 0.000080039502014028 WETH for 0.119043 DAI.
   - Fork execution returned **0.000080147738488365 WETH**.
4. **Unwrap WETH** to ETH (native Ethereum treasury asset).

Final fork output: **0.000080147738488365 ETH ≈ $0.119166** at pinned ETH/USD.
Expected time: <1 minute / 4-5 blocks. Minimum amount: pool accepts dust; the
$1-class minimum is not binding at 0.119 USDM.

### Slippage / safety parameter

- For real execution, query `get_dy(1,0,amount)` immediately before the swap and set
  `min_dy = quote * 99 / 100` (1% max slippage). At this size the pool depth
  ($41k TVL, 26.5k USDM) makes 1% effectively impossible except total pool drain.

### Fallbacks

1. **Curve USDM/crvUSD pool** `0x30cE6E5A75586F0E83bCAc77C9135E980e6bc7A8`:
   `get_dy(1→0, 0.119110 USDM)` = 0.119016 crvUSD; pool is tiny (~13.5 USDM /
   34.6 crvUSD) but the quote covers the size; then swap crvUSD→WETH/USDC via
   deep Curve/Uniswap pools (extra gas).
2. **Curve USDM/3CRV pool** `0xC83b79C07ECE44b8b99fFa0E235C00aDd9124f9E`:
   has only ~0.6046 USDM / ~1.43 3CRV (~$2 TVL) — unusable, listed as rejected.
3. **Hold USDM**: transferable USDM has DefiLlama price $0.999526; it is not ETH but
   is a transferable stablecoin. For a treasury requiring ETH, route 1 is used.
4. **Mountain Protocol direct redemption**: KYC/whitelist and minimum size unknown —
   not relied on (UNVERIFIED, see UNVERIFIED.md).

## Net repatriated value

- Gross USDM gained: 0.11911021839482087 USDM = $0.119054 at $0.999526.
- Drain-only in-kind net after gas: **$0.104459** (2 txs).
- Full ETH repatriation net after all exit gas at pinned base fee:
  **$0.030685** (conservative 893,948 gas) to **$0.033570** (if drain gas uses
  `eth_estimateGas` 73,734/73,722; 864,806 gas).
- Bridge cost: **$0** (Ethereum→Ethereum).
- Profit is far below the $5 campaign materiality threshold and is one-shot (no loop).
