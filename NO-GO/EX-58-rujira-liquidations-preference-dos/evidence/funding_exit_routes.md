# EX-58 funding / exit routes (ETH treasury -> THORChain -> ETH)

Target chain: THORChain mainnet (`thorchain-1`), CosmWasm; native gas token RUNE (8 decimals,
1 RUNE = 100,000,000 rune). Treasury chain: Ethereum mainnet.

## ETH -> THORChain (to acquire native RUNE / collateral)
- Primary non-custodial route: THORChain native swap. Send ETH on Ethereum to THORChain ETH inbound
  router `0xD37BbE5744D730a1d98d8DC97c42F0Ca46aD7146` / inbound vault
  `0xefe6e355bb28a53668fd3a835f82a7b4ce3bc205` (live `/thorchain/inbound_addresses` at pinned height;
  halted=false, global_trading_paused=false, chain_trading_paused=false, observed_fee_rate=10,
  gas_rate=15 gwei, outbound_tx_size=100000, outbound_fee=16910) with memo
  `=:THOR.RUNE:<thor1destination>` (no affiliate). Swap output is native RUNE on THORChain.
- Fees/time/minimum: THORChain network `native_tx_fee_rune=2000000` (0.02 RUNE) and
  `native_outbound_fee_rune=2000000` (0.02 RUNE), outbound_fee_multiplier=100; Ethereum ETH pool
  `ETH.ETH` is Available; swap liquidity fee depends on live depth and is not quoted here
  (UNVERIFIED exact quote); Ethereum confirmation + THORChain swap typically ~20–40 min.
  Minimum swap is above dust threshold; exact minimum UNVERIFIED. Failure modes: inbound halted,
  Ethereum congestion/gas spike, chain halt, bad memo, pool slippage.
- Fallback: CEX (Binance/OKX) ETH -> RUNE, withdraw RUNE on THORChain network (KYC/region, network
  maintenance; withdrawal fee/min from exchange). Exact exchange fee/min not verified in this pass
  (UNVERIFIED).
- Gas-token acquisition: native RUNE is the gas token; the same swap/withdrawal delivers RUNE.
  Observed Cosmos wasm execute tx fee can be 0 rune (block 29200458 tx example gas_limit=100000,
  fee 0), but protocol native_tx_fee_rune is 0.02 RUNE per tx; allow ~0.02–0.1 RUNE for setup txs.

## THORChain -> ETH (only if any proceeds existed; none positive here)
- Route: send native RUNE via THORChain native MsgDeposit/swap with memo `=:ETH.ETH:<eth_address>`
  to the THORChain native vault/inbound (wallet/THORSwap); outbound ETH to Ethereum address.
  Cost: native_tx_fee_rune 0.02 RUNE + ETH outbound fee/gas (`gas_rate=15 gwei`, outbound_tx_size
  100000, outbound_fee=16910; exact final ETH fee UNVERIFIED) + pool liquidity fee; time ~20–60 min.
- Fallback: send RUNE to CEX, sell to ETH, withdraw ETH on Ethereum (KYC, withdrawal fee/min; e.g.
  Ethereum ETH withdrawal min/**fee** exchange-dependent, UNVERIFIED here).
- Net: **no positive extraction exists** (owner-only DoS; borrower loses collateral if abandoning),
  so these routes are provided for completeness only. Minimum capital from ETH for a dust test
  account is ~$1 collateral (e.g. 1 USDC) + ~0.08–0.1 RUNE gas (~$0.04–0.05) = ~$1.04–1.05; from
  an already-funded THORChain account, arming preference costs only gas (~0.02 RUNE ≈ $0.009).
  Worst-case loss = gas + collateral if default; no guaranteed gain.
