# EX-57 funding / exit routes (ETH treasury -> Sonic -> ETH)

Treasury chain: Ethereum mainnet (chain id 1). Target: Sonic mainnet (chain id 146, native gas S).

## ETH -> Sonic (primary verified: Relay cross-chain quote, 2026-12-22T01:39Z)
- Route: Relay API quote `originChainId=1 -> destinationChainId=146`, ETH -> native S on Sonic;
  on-chain deposit tx to Relay relayer contract `0x4cd00e387622c35bddb9b4c962c136462338bc31`
  (from quote; regenerate with API at execution time).
- Amount quoted: `0.0002 ETH` (input USD 0.295311) -> `11.426620636201101313 S` (output USD 0.272696).
- Fees: total impact -$0.022615 (-7.66%); itemized gas 0.0000034 ETH ($0.0050), relayer 0.0000147 ETH
  ($0.0217), relayerGas ($0.00085), relayerService ($0.0208) [quote fields overlap/total impact is
  authoritative]. Time estimate ~1 s (Relay); route supports native S destination.
- Minimum: 0.0002 ETH quote accepted; enough for 0.002 S executor value + ~0.159 S gas and leaves
  11.4 S working/exit balance. Failure modes: quote expiry, relayer contract pause, ETH gas spike,
  destination S price/slippage. Fallback: Sonic Gateway native bridge (Ethereum deposit ~15 min
  finalization; heartbeat ~10 min ETH->Sonic; Fast Lane fee for immediate heartbeat; exact fee and
  minimum not published -> UNVERIFIED) or LayerHop/LI.FI aggregator.
- Gas-token acquisition: the native S output itself is the gas token; no separate swap needed.

## Sonic -> ETH (primary verified: Relay cross-chain quote, 2026-12-22T01:39Z)
- Route: Relay `originChainId=146 -> destinationChainId=1`, native S -> native ETH; deposit from
  Sonic account to Relay deposit address returned by live quote (regenerate at execution).
- Amount quoted: `51.79 S` (input USD 1.235968) -> `0.000816314587945554 ETH` (output USD 1.205332).
- Fees: total impact -$0.030636 (-2.48%); itemized S gas 0.02964 S ($0.000707), relayer/relayerGas/
  relayerService in USDC totaling ~$0.0269/$0.0039/$0.0230 (quote total impact authoritative).
  Time estimate ~4.5 s.
- Net from ETH treasury: initial 0.295311 USD -> exploit outputs 40.539496829573174773 S + funding
  11.426620636201101313 S - gas 0.15884745 S = 51.80727001577428 S; pro-rata Relay output USD
  $1.205734; **net +$0.910423**. Gross on-chain profit = $0.968322; gas $0.003794.
- Failure modes: Relay quote expiry/relayer pause, S depeg, destination ETH gas; fallbacks: Sonic
  Gateway native bridge (Sonic->Ethereum heartbeat ~1 hour; Fast Lane fee optional), LayerHop,
  or swap S->USDC on Sonic Shadow/Defive then bridge USDC via Relay/CCTP (Sonic Gateway uses CCTP V2
  for USDC). If profit asset cannot be bridged economically, hold S (native gas) / sell on Sonic;
  but at <$1 gross, bridge fixed fees already ~$0.06 round trip.
- Note: if user already holds S on Sonic, no funding bridge is needed; in-kind net after gas is
  $0.964527; after Relay exit-only ~$0.940620. Minimum all-in from ETH is $0.295311 (fits $500).
