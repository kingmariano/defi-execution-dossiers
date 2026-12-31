# EX-17 bridge / mempool source notes (checked 2026-12-22)

- Soneium docs (Network Information): chain ID 1868, RPC https://rpc.soneium.org, parent Ethereum,
  native gas token ETH. https://docs.soneium.org/docs/builders/overview
- Soneium docs (Contracts): Soneium Mainnet L1StandardBridge
  `0xeb9bf100225c214Efc3E7C651ebbaDcF85177607`, OptimismPortal
  `0x88e529a6ccd302c948689cd5156c83d4614fae92`. L2StandardBridge predeploy verified on-chain
  `0x4200000000000000000000000000000000000010` codehash
  `0xfa8c9db6c6cab7108dea276f4cd09d575674eb0852c0fa3187e59e98ef977998`.
- Soneium docs (Bridge with Superbridge): native bridge ETH↔Soneium adds no extra fees
  (source gas only), deposits usually a few minutes, withdrawals ~7 days; third-party routes
  (Across/Relay) are faster and add provider fees.
  https://docs.soneium.org/docs/users/bridging/superbridge
- Soneium docs FAQ: "The mempool is private (only visible to the Sequencer), and transactions
  are executed in priority fee order (highest fee first)."
  https://docs.soneium.org/docs/builders/faq
- Relay API quote (live 2026-12-22): Soneium depository `0x4cD00E387622C35bDDB9b4c962C136462338BC31`;
  Soneium->Ethereum 0.003955781061693383 ETH -> 0.003931733196987193 ETH (fee $0.0357);
  small 0.00002 ETH -> 0.000002062839075391 ETH (89.7% fee-dominated).
- Across docs list Soneium SpokePool `0x3baD7AD0728f9917d1Bf08af5782dCbD516cDd96`;
  live `/suggested-fees` for Soneium->Ethereum native ETH returned ROUTE_NOT_ENABLED on
  2026-12-22 (use Relay/native bridge instead).
- Soneium DEX addresses: Sonex docs SwapRouter `0xDEf357D505690F1b0032a74C3b581163c23d1535`
  (factory `0x3E4ff8662820E3dec3DACDb66ef1FFad5Dc5Ab83`, QuoterV2 verified on-chain
  `0x715be426a0c8e0a14abc0130f08f06aa41b1f218`); Kyo docs SwapRouter
  `0x0dC73Fe1341365929Ed8a89Dd47097A9FAD254D0`, QuoterV2
  `0x60eb4B04932797374a291380349008dc8cc40426`, ASTR/WETH fee3000 pool
  `0x38c5ecB00b719E52beF611ed48Bb2507b2C26344`. Kyo/Sonex on-chain code hashes captured in
  rpc_reads.txt/siblings.txt.
