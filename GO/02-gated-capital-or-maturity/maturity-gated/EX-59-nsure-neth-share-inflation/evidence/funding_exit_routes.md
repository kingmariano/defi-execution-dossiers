# EX-59 — Funding, gas token and profit exit routes (Ethereum mainnet)

Treasury chain and target chain are both **Ethereum mainnet (chain id 1)**.

## ETH → target chain
- **None required.** Native ETH on Ethereum is both treasury capital and gas token.
- If capital starts on another chain, bridge to Ethereum via any canonical bridge/CEX; not needed or priced here.

## Gas-token acquisition
- Native ETH on Ethereum. No wrapped token, swap, faucet, or bridge.
- Pinned base fee at block 26682521: `83,626,233 wei` (0.083626 gwei); latest gas price during check ~0.060 gwei.
- Measured fork gas (conservative, includes 21,000 intrinsic per tx):
  - setup: `convert` 97,028 + `approve` 49,209 + `deposit` 157,646 + 3×21,000 = **366,883 gas** ≈ 0.00003068 ETH ≈ **$0.0454** at Chainlink ETH/USD $1,479.4314.
  - 1-year `claim`: 126,080 + 21,000 = **147,080 gas** ≈ $0.0182.
  - `approve NSURE` + Uniswap V2 swap: 49,209 + 151,252 + 2×21,000 = **242,461 gas** ≈ $0.0300.
  - Total setup+claim+sell gas = **756,424 gas**, `63,257,? wei` (see `calculations.json`), **$0.09358**.

## Profit asset exit: NSURE → WETH/ETH (live fork-verified)
- Profit token: NSURE `0x20945cA1df56D237fD40036d47E866C7DcCD2114` (18 dec).
- Only on-chain DEX pool found at pin: **Uniswap V2 NSURE/WETH pair** `0xed196f5f01e8c99eF4c6d77B83CCaF629032A8f2`.
  - Live reserves at pinned block 26682521: `20,533,069.456389636375159512 NSURE` / `5.183073899312929793 WETH` (WETH side ≈ **$7,664.7** at ETH $1,479.4314; spot NSURE ≈ `$0.0003732`).
  - Uniswap V2 factory `getPair`: above; Sushi V2 WETH/USDC pairs and Uniswap V3 WETH 500/3000/10000 pools all returned zero address (no alternative DEX liquidity).
- Route: `NSURE.approve(Uniswap V2 Router02 0x7a250d5630B4cF539739dF2C5dAcb4c659F2488D)` → `swapExactTokensForETH(amount, minOut, [NSURE,WETH], receiver, deadline)` → native ETH (router unwraps WETH).
  - Exact fork simulation, 1-year claim amount `32,291.710925361440244861 NSURE`: output **0.008114080651647591 ETH** = **$12.0042** at pinned Chainlink ETH/USD; includes 0.3% LP fee and constant-product price impact (~0.157%).
  - Max cumulative until NSURE max supply cap (176,356.28 NSURE): constant-product output **0.044006468886437260 ETH** = **$65.1046** gross; 0.3% fee + price impact included.
  - Time: next block (instant), no bridge, no minimum. Script default slippage 1% (`SLIPPAGE_BPS=100`).
- Fallbacks: NSURE has no Sushi/Uniswap-V3 pools; CEX/OTC liquidity not verified (likely delisted). If the V2 pool fails/changes, hold NSURE or source an OTC buyer (unverified). At max cumulative size 176k NSURE is 0.86% of the pair's NSURE reserve, so exit cap is not binding at $65 scale; multi-million NSURE would face deep price impact.

## Net repatriated value
| Horizon | NSURE claimed | ETH out (after V2 fee/impact) | Gross USD | Gas USD | Net USD |
|---|---:|---:|---:|---:|---:|
| 1 year (2,628,000 blocks) | 32,291.710925361444 | 0.008114080651647591 ETH | $12.0042 | $0.0936 | **$11.9106** |
| Full remaining emission cap (~5.46 yr) | 176,356.27764242067 | 0.044006468886437260 ETH | $65.1046 | $0.1846 (conservative 6 claims) | **$64.9200** |

Immediate claim at same block = 0 NSURE (gas-only loss); net crosses zero after **2.85 days** and $5 after **154.9 days** (2027-05-25T22:03Z), assuming live NSURE price and gas; 1-year maturity date 2027-12-22T01:02:47Z.
