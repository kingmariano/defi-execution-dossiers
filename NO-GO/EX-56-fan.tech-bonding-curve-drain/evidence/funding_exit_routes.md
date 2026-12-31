# EX-56 — cross-chain funding, gas token, and repatriation (Ethereum treasury)

**Treasury = Ethereum mainnet (chain 1). Target = Mantle (chain 5000). Gas token = MNT.**

## ETH → Mantle (gas token acquisition + working capital)
- **Primary route (live quote, Relay):**
  - Origin contract on Ethereum: `0x4cd00e387622c35bddb9b4c962c136462338bc31` (Relay entry; payable call with quote calldata selector `0x49290c1c`). API quote source: `https://api.relay.link/quote` (saved raw in `evidence/bridge_quotes.json`).
  - `0.001 ETH` → `7.516094127817013584 MNT` (~$1.4472), total impact `-2.21%`, quoted time `4` (Relay `timeEstimate`), route deposits to relayer which swaps to MNT on Mantle (destination router `nordstern`).
  - `0.01 ETH` → `76.501937972409701235 MNT` (~$14.7303), total impact `-0.47%`, quoted time `4`.
  - Working capital needed = `9.02 MNT` + gas `0.0479003 MNT` = `9.0679003 MNT`. At the 0.001 ETH quote rate (~7.516 MNT per 0.001 ETH), that requires ~`0.0012065 ETH` (~$1.79); if the frontend enforces a 0.001 ETH minimum input, use `0.002 ETH` (deposit more, leave ~6 MNT leftover and repatriate it with the profit). Minimum quote shown was the input itself (`0.001 ETH` anchor).
- **Fallback canonical Mantle bridge (OP-stack canonical):**
  - Ethereum `L1StandardBridgeProxy` `0x95fC37A27a2f68e3A647CDc081F0A89bb47c3012` (depositETH sends ETH to Mantle; depositMNT after acquiring L1 MNT `0x3c3a81e81dc49a522a592e7622a7e711c06bf354`), L1 `OptimismPortalProxy` `0xc54cb22944F2bE476E02dECfCD7e3E7d3e15A8Fb`.
  - Mantle `L2StandardBridge` `0x4200000000000000000000000000000000000010`, `L2CrossDomainMessenger` `0x4200000000000000000000000000000000000007`, WMNT `0x78c1b0C915c4FAA5FffA6CAbf0219DA63d7f4cb8`.
  - Canonical deposit finalizes in ~minutes (L1→L2), can be slower than Relay; withdrawal via L2StandardBridge requires the 7-day challenge period through OptimismPortal. Use as fallback only.
- **Other fallback:** CEX purchase/withdraw MNT directly on Mantle; or buy MNT on an Ethereum DEX and bridge via canonical `depositMNT`.
- **Capital:** minimum all-in ≈ `9.068 MNT` = **$1.7356** if already in MNT; **$1.79** if acquired from ETH via Relay at the 0.001 ETH quote rate. Far below $500.

## Mantle → ETH (profit repatriation)
- Profit is earned in **native MNT** (`1.805405537960697912 MNT` gross; `1.757505237960697912 MNT` net after 0.0479003 MNT gas).
- **Primary route (live quotes, Relay):**
  - Origin contract on Mantle: `0x6328ea02d28131e58b28e55c6258258a30d90e05` (payable call with quote calldata selector `0xcd6e13f7`), destination native ETH on Ethereum.
  - `1.805405537960697912 MNT` → `0.000216367212789946 ETH` (~$0.320213 at Relay pricing), total impact `-0.027415 USD` (`-7.89%`), quoted time `5`.
  - `2 MNT` → `0.000241571866951186 ETH` (~$0.357514), impact `-7.16%`.
  - Exact quote for the post-gas `1.757505237960697912 MNT` was rate-limited (HTTP 429) at collection; linear interpolation between the two quoted anchors gives `0.00021016297407180712 ETH` ≈ **$0.311797** at pinned ETH $1483.598444. (Label: estimate from live anchor quotes; exact amount **UNVERIFIED** due Relay 429.)
- **Fallback:** swap MNT→USDC on Mantle DEX (Nordstern/Agni/Merchant Moe) then bridge USDC via Relay or canonical bridge; canonical withdrawal has 7-day challenge; CEX MNT deposit/withdraw (high minimum/withdrawal friction).
- **Net repatriated value after gas + swap/bridge:** **≈$0.3118**; in-kind net holding MNT = **$0.33638**. Both far below the $5 NO-GO threshold. Route exists economically for this size but consumes ~8% and remains dust.
