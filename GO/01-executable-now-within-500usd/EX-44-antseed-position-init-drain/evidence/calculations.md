# EX-44 calculations (pinned Base mainnet block 73545247, timestamp 2026-12-22T00:30:25Z)

## Live state
- AntseedPositionInit 0xB68AD13b681319fcEB6b0A640c2fd96C0138CBc8: ANTS balance 51,000,000,000,000,000,000
  = 51 ANTS; remainingInits() = 51; initAmount() = 1e18; initEndEpoch() = 126.
- AntseedSellerPools 0x8Bf4...: currentEpoch() = 36; maxSlashBps() = 5000; stakeActivationDelay() = 1.
- AntseedStaking 0x3652...: slashing() = 0x0; MIN_SELLER_STAKE = 10,000,000 (10 USDC); USDC balance
  2,946.50 USDC. SellerRegistry: minSellerPoolStake = 0, legacyStakeEligibilityEnabled = true.
- EmissionsGate: currentEpoch = 36, epochDuration = 604,800s (7 days), genesis = 1,775,728,461
  (2026-04-09T09:54:21Z). Epoch 36 start 2026-12-17T09:54:21Z. Epoch 126 starts at
  `1,775,728,461 + 126*604,800 = 1,851,933,261` = 2028-09-07T09:54:21Z (625.39 days after pin).
- ANTS/USDC Uniswap V3 1% pool 0xA9B0343031208A5f32cabE1353B9E42bC2a7532e: token0 USDC, token1 ANTS,
  liquidity 4,759,623.905294608583, tick 288,267, balances 1,559,122.305619 USDC + 4,236,974.06294579 ANTS,
  pool TVL ≈ $2.86M. Implied ~$0.30/ANTS; DefiLlama ANTS $0.305699 (confidence 0.99).

## Fork proof (test_FullDrain51_AndExitSwap PASS at block 73545247, gas 56,138,844)
- 51 iterations in 3 batches of 17: each iteration registers a fresh ERC-8004 agentId, stakes 10 USDC,
  calls PositionInit.initPosition() -> 1e18 locked position, unstake() recovers 10 USDC (slashing == 0),
  withdrawStake() before epoch 126 slashes 50% -> 0.5 ANTS liquid + 0.5 ANTS to 0xdEaD.
- Pot delta: 51 ANTS -> 0. Attacker liquid ANTS: 25.5 ANTS. DEAD burn: +25.5 ANTS.
- USDC working capital: start 10,000,000; after every loop back to 10,000,000; end before sale 10,000,000.
- Exit swap 25.5 ANTS via Uniswap V3 SwapRouter02 exactInputSingle fee 10000 -> **7,647,343 USDC
  base units = 7.647343 USDC** (implies $0.299896/ANTS after 1% pool fee). No remaining ANTS.

## Net profit arithmetic
- Gross liquid exit (swap proceeds): 7.647343 USDC.
- Base execution gas: 56,138,844 test gas (≈57,000,000 including extra transfer/withdraw/overhead)
  at eth_gasPrice 6,000,000 wei (0.006 gwei) = 0.000342 ETH * $1,484.12 = **$0.5076**.
- Base L1 data fee: getL1Fee(0 bytes) 670,523,446 wei; 5-6 txs ~0.000004-0.000005 ETH ≈ **$0.006**.
- Across Base USDC -> Ethereum USDC (live quote, 7.7 USDC): output 7.687262 USDC, total fee
  12,738 units = 0.012738 USDC (0.1654%), fill ~7s, min 0.500145 USDC, max 525,170.088305 USDC.
  At 7.647343: fee ≈ 0.01273 USDC -> 7.63461 USDC output.
- Mainnet USDC -> ETH: Uniswap V3 0.05% fee ≈ 0.00382 USDC; L1 gas at 0.0583 gwei (~150k gas) ≈ **$0.013**.
- Bridge-in working capital (10 USDC ETH->Base Across quote): fee 3,555 units = 0.003555 USDC + L1 gas
  ≈ $0.009 = **$0.012** one-time.
- Net repatriated USD = 7.647343 - 0.5076 - 0.006 - 0.01273 - 0.00382 - 0.013 - 0.012 = **$7.098 ≈ $7.10**
  (schema uses 7.10). Dry-run tx gas limits total 77,412,132 (worst-case gas at 0.006 gwei = $0.69 ->
  net ~$6.41, still >$5).
- If held to epoch 126 (2028-09-07, 625.4 days): full 51 ANTS ≈ $15.59 gross at oracle / ~$15.3 after
  1% swap; not chosen because immediate 25.5 ANTS nets ~$7.09 > $5 threshold.

## Min capital
- Working capital 10 USDC (recovered each iteration and at end) + Base gas/withdrawal ~0.52 USD
  + bridge-in ~0.01 USD = **~$10.53** all-in. Well under $500. Capital at risk = gas ~$0.52 (if all
  batches revert); 10 USDC is recoverable via helper `withdrawAll` / `Recover.s.sol`.

## Binding constraint & breaks
- Binding constraint: 51-ANTS pot (one-shot; remainingInits -> 0). Race/permissionless: anyone can
  repeat. Break-even Base gas price: 7.647343/56.5M gas ≈ 1.35e-7 USD/gas -> at ETH $1484, ~0.091 gwei
  (vs current 0.006 gwei, ~15x headroom). ANTS price floor for >$5 net ≈ $0.225/ANTS.
