# Arithmetic (EX-32, pinned Avalanche block 103755248)

## Prices / fees at pin
- AVAX = **$5.707** (DefiLlama `coins.llama.fi/prices/current/coingecko:avalanche-2`, ts 1797899810; a later check at 01:03Z showed $5.6899 / ETH $1479.43, <0.4% move, does not change the verdict).
- ETH ≈ $1487.37 in the LI.FI quote context (quote timestamp ~00:26Z).
- Victim balance = 0.81 AVAX = **$4.62267** at $5.707.
- Legacy fees (live storage): protocol 4%, subject 5%, referral 1% (10% on each leg).
- Buy: `getBuyPrice(attacker,1) = 0.15 AVAX`; total buy payment = 0.15 × 1.10 = **0.165 AVAX**.
  Subject 5% and referral 1% can be routed back to attacker-controlled addresses; protocol 4% is lost.

## Optimized attack (live-state fork, pinned block 103755248)
- Weight `W = 1,624,337,000` (all four weights): sell price drains the victim to
  `173,149,993,200 wei` (0.0000001731499932 AVAX); `1,624,338,000` reverts because sell price exceeds
  available balance. Grid scan in `fork_grid_optimized.log`.
- Single-transaction `ArenaRunner` measured on anvil fork (`evidence/anvil_fork_receipt.json`):
  - deployed with value `0.165 AVAX`
  - `gasUsed = 644,754`; `effectiveGasPrice = 7,589,992,188 wei`
  - gas cost = `644,754 × 7,589,992,188 = 4,893,677,823,181,752 wei = 0.004893677823181752 AVAX` (**$0.02793**)
  - deployer balance delta = **+0.760706155952824776 AVAX** = **$4.34135** net after gas
  - gross extracted before gas = net + gas = **0.7655998337760065 AVAX** ($4.36928)
  - victim loss = 0.8099998268500068 AVAX; victim remaining = 173,149,993,200 wei
- Separate-sink Grid2 test (same weight) recorded attack-contract profit 0.754499835507506460 AVAX and
  referral sink 0.010999982685000068 AVAX; the 0.0001000155835 AVAX difference versus the single-tx
  EOA receipt is a minor fee-sink/rounding-path delta between the test harness and Runner path. The
  single-tx balance-delta receipt is authoritative for `expected_profit_now_usd` and `max_profit_usd`.
- **Absolute ceiling:** 0.81 AVAX × $5.707 = **$4.62267** even with zero fees and zero gas. The $5
  threshold cannot be reached at the live AVAX price; 0.81 AVAX would need AVAX > $6.1728 to reach $5 gross.
- Minimum attack capital on Avalanche: 0.165 AVAX + 0.004894 AVAX gas = **0.1698937 AVAX = $0.9696**
  (plus headroom). Dossier said ~1 AVAX working capital; live exact minimum is ~0.17 AVAX because the
  0.165 AVAX buy payment returns inside the sell proceeds and no 1 AVAX over-send is required
  (`test_min_value`: exact_165_ok=1).

## Cross-chain round trip (ETH treasury; LI.FI quotes ~00:26Z, full summaries in `prices_and_quotes.json`)
- Inbound ETH→AVAX:
  - 0.0008 ETH ($1.1883) via LayerSwap → **0.20420074 AVAX** ($1.1660), 17s; fees $0.02219, source gas
    $0.0637; total cost incl. source gas ≈ **$0.0859** over value.
  - 0.0007 ETH ($1.0398) via MayanFastMCTP → **0.17352274 AVAX** ($0.9908), 35s; fees $0.0445, source gas
    $0.0997; enough for the 0.1699 AVAX minimum.
  - Canonical Avalanche Bridge: 0.025% min **$3** in, 96 ETH confirmations ~20 min, delivers WETH.e not
    AVAX and needs separate AVAX gas; not economic for ~$1 capital.
- Outbound AVAX→ETH:
  - 0.760706155952824776 AVAX ($4.3436) via LayerSwap → 0.00283529 ETH ($4.2116), 25s; fees $0.130088 +
    source gas $0.0224.
  - 0.930706155952824776 AVAX ($5.3143) via Near Intents → 0.00351962 ETH ($5.2281), 44s; fees $0.0716 +
    source gas $0.0224.
  - Canonical Avalanche Bridge: 0.1% min **$12** out, ~20 min; destroys small-ticket economics.
- All-in ETH round trip:
  - 0.0007 ETH Mayan inbound (0.173522 AVAX) + attack (+0.760706 AVAX) → final ≈0.934229 AVAX;
    Near outbound quote for ~0.9307 AVAX = $5.2281 less $0.0224 outbound source gas; starting cost
    $1.0398 + $0.0997 source gas = $1.1395 → **net ≈ $4.066**.
  - 0.0008 ETH LayerSwap inbound (0.204201 AVAX) + attack → final ≈0.964907 AVAX; outbound at the
    0.9307 AVAX quote rate ($5.625/AVAX) ≈$5.43 less $0.0224 gas; starting cost $1.1883 + $0.0637 gas
    = $1.2520 → **net ≈ $4.15**.
  - Even ignoring bridge costs, on-chain net is **$4.3414**; all-in ETH net is **≈$4.07–$4.15 < $5**.
- Minimum capital vs $500: $0.97 on Avalanche; $1.14–$1.25 all-in from Ethereum (0.0007–0.0008 ETH quote).
  Far below $500; not capital-gated.
- Loopability: one-shot; victim left 173,149,993,200 wei (~0.000000173 AVAX); no repeat. Legacy siblings
  not vulnerable; loops = 0.
