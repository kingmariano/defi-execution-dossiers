# EX-40 calculations (2026-12-22, pinned block 103755700)

## Live inputs
- AVAX/USD on-chain DEX spot at pin (Trader Joe V1 WAVAX/USDC pair `0xf400...8adb`, reserves `29,186.05 WAVAX / 166,876.60 USDC`): **`$5.717682645554437`**; CoinGecko cross-check `$5.71`.
- ArtMarketplace `0x6481...` balance `D = 87,540,000,000,000,000 wei = 0.08754 AVAX` = **`$0.500526`**.
- Pool floor `0.143 AVAX`; `floorPriceIncreasePercentage=3000` (30%) -> `allowableMaxPrice = 0.1859 AVAX`; commission `1000` bps (10%); royalty `royaltyInfo` = 5% to `0xAe9c...3258`; VeArt gets 100% of commission (`veARTPercentage=10000`) -> new seller with 0 veArt share receives 85%.
- Avalanche baseFee/gasPrice at pin: `7.5 nAVAX` (`7,500,000,150 wei`).
- Dry-run estimated gas for atomic executor deployment + seller child deploy + 2 buys + 2 deposits + buyNFTs + transfers: `1,893,444` gas -> `0.01420083 AVAX` = **`$0.081196`**.

## Capital
- Principal: 2 NFTs at `0.143 AVAX` = `0.286 AVAX` + buyer `msg.value` `P=0.08754 AVAX` = **`0.37354 AVAX`** = `$2.135783`.
- Gas: `0.01420083 AVAX` = `$0.081196`.
- All-in minimum on Avalanche: `0.38774083 AVAX` = **`$2.216979`**; fits `$500` (`shortfall=$0`).
- Cross-chain funding ETH→AVAX quote for `$4.46` capital: Li.Fi/Layerswap `0.003 ETH -> 0.77494972 AVAX`, fee costs `0.00002074 ETH` + send gas `0.0000364 ETH` (~`$0.085`), ~16s. Fixed costs must be added; still fits budget but destroys tiny profit.

## Profit arithmetic (k=2)
- Contract balance before: `D = 0.08754 AVAX`.
- Buyer B sends `msg.value = P = 0.08754 AVAX` once. AM balance becomes `D + P = 2P`.
- `buyNFTs([pool,pool],[70,184])` calls `buyNFT` twice. Each checks `msg.value >= P` against the same `msg.value=P`, then pays `P` from AM balance via PaymentManager.
- Total out = `2P`; AM ends at **`0`**. Contract loss = `P = 0.08754 AVAX` (`$0.500526`).
- Seller A receives `2 * 0.85P = 1.7P = 0.148818 AVAX`.
- B paid `P = 0.08754 AVAX` as msg.value.
- A+B combined cash surplus before gas = `1.7P - P = 0.7P = 0.061278 AVAX` = **`$0.350368`**.
- Cash after gas = `0.061278 - 0.01420083 = 0.04707717 AVAX` = **`$0.269172`**.
- Cash-on-cash if the two acquired NFTs are not resold: `-0.224722 AVAX` (`-$1.2849`) plus two ChunkMunkz NFTs in hand. Realizing the `+0.061278 AVAX` surplus requires reselling the two NFTs at ~cost.

## Optimization over k purchased/self-listed NFTs (P = D/(k-1), feasibility (k-1)P <= D)
| k | P (AVAX) | Attacker net before gas (AVAX) | USD before gas |
|---|---|---|---|
| 2 | 0.08754 | 0.061278 | $0.350368 |
| 3 | 0.04377 | 0.0678435 | $0.387908 |
| 4 | 0.02918 | 0.070032 | $0.400421 |
| 5 | 0.021885 | 0.07112625 | $0.406677 |
| 10 | 0.00972667 | 0.072950 | $0.417105 |
| 50 | 0.00178653 | 0.074141 | $0.423915 |
| ∞ | →0 | 0.85D = 0.074409 | **$0.425447** (theoretical max before gas) |

The theoretical upper bound before gas is `0.85D = $0.4254`; even ignoring gas and cross-chain fees, it is **< $5**. k=2 is practically optimal because acquiring more NFTs costs inventory/capital for <$0.08 extra gross.

## Cross-chain repatriation (AVAX -> ETH)
Li.Fi quote at ~00:42 UTC for `0.061278 AVAX` -> Layerswap -> `0.00018358 ETH` (`$0.27295` at ETH `$1486.57`), min `0.00018175 ETH`; fee costs `0.000153195 AVAX` + `0.01365785 AVAX`, send gas `0.00493 AVAX`; 25s. Even with this best quote the value falls from `$0.350` gross to ~`$0.273` before destination gas; on-chain net after gas `$0.269` becomes ~`$0.21` or less after bridge. **Net after cross-chain repatriation is < $5 at every route and is wiped out by fixed fees.** Full raw quote in `lifi_quotes_raw.json`.

## Loopability
- `loopable=false`, `loops=1`; one-shot drain to `D=0`.
- Binding constraint: `(k-1)P <= D`; after drain no balance remains. Future extraction only if new AVAX accidents/overpayments/donations accumulate at ArtMarketplace. Stop condition after first `buyNFTs`: AM balance `0`.

## Flashloans
- Unnecessary (capital `$2.22` dust). Hypotheses:
  - Atomic P-only flashloan if attacker already owns 2 eligible NFTs: Aave V3 Avalanche WAVAX flashloan of `P=0.08754 AVAX`, fee 0.05% = `0.00004377 AVAX` (`$0.00025`); seller payout `1.7P` sweeps to buyer, repay `P+fee`, net `0.7P - fee - gas`. Feasible technically, no capital benefit vs $2.22 own capital; does not solve NFT acquisition.
  - Acquisition-only flashloan of `0.37354 AVAX`: cannot repay in same tx without selling NFTs; non-atomic repayment requires owning capital or NFT resale. Unnecessary.
  - LP/receipt token flashloan: no LP/receipt position involved; irrelevant.
  - Collateralized loop: borrowing against collateral costs > gas; no leverage benefit on one-shot dust.
  - Non-atomic: two EOA sequence (seller EOA + buyer EOA) needs two keys/addresses; executor contract gives atomic single tx.
