# EX-221 Haiku — live economics (detailed arithmetic)

Prices (Coingecko): ETH = $1546.25, ARB = $0.106182, USDC = $0.999777. Fresh primary pins: Base 74778088, Arbitrum 536394467, Ethereum 26702723, Polygon 99626930, BSC 141284800, Sonic 84580922, Berachain 30565592, Optimism 161273563, Avalanche 104006308, Gnosis 49959385; LM pins Base 74782007, Arbitrum 536397015; finance pins Base 74783305, Arbitrum 536397846.

## Direct unconditional path (Finding A: approvalSigner -> agent logic)

- Base CoW approvalSigner Agent `0x07DE…`: 42 raw USDC = 0.000042 USDC = $0.000042990411 (checked fork balance). Base Across Agent `0x1b36…`: 1 raw USDC = 0.000001 USDC. Total gross = $0.000042990411 USDC (43 raw).
- Gas at fork: CoW path 112,334 gas, Across path 124,306 gas; Base gasPrice 6,000,000 wei; L1 fee sample 819,856,836 wei = $0.000001267703632665.
  - CoW path cost = $0.001043446388632665; net = -0.001001455754632665 USD.
  - Across path cost = $0.001154516618632665; net = -0.001153516841632665 USD.
- Arbitrum CoW signer Agent `0x07DE…`: 100 raw ACHIVX (6 decimals = 0.0001 ACHIVX) at block 536396771; DexScreener token-pairs returns [] (no market/exit) => realizable value $0. CoW router holds 1 raw ARB-ETH-C (no observable value) and everything else 0; all other chains signer/agents hold 0 known tokens and native 0.
- Base Router itself holds 1 wei WETH (rescue onlyOwner; not drainable via approvalSigner path). Berachain Router holds 19 spam airdrop tokens (no price/pairs; not drainable via approvalSigner; only owner rescue).
- **Current-state gross extractable = $0.00004299; net if executed = -$0.001001 (CoW path) / negative; optimal rational action = $0.**

## Conditional path (Finding B: legacy UniswapV3LiquidityManager zero slippage)

- Live positions at fresh LM pins: Arbitrum legacy 0x580a (24 positions, $18.2159), 0xfb00 (2, $0.3092), fixed 0x210b (3, $0.9976); Base legacy 0xfb00 (1, $0.7357), fixed 0x210b (8, $711.55). Legacy total = $19.2608 (positions valued from live pool slot0/liquidity + DexScreener prices; all 38 positions valued).
- Legacy removeLiquidity requires msg.sender == keyToOwner[uniqueKey]; addLiquidity pulls tokens from the caller. Attacker cannot manufacture a victim transaction; only a holder/user tx creates slippage. Negative fork control: attacker removeLiquidity(0) reverts. Conditional value is bounded by victim slippage on ≤$19.26 TVL (a 1% slippage = $0.19 max, before gas), far below $5 and requires a victim.

## Fee bypass (0.20% protocol fee avoided via executeWithApproval)

- Router feeRate = 20 bps on all chains. Bypassing saves 20 bps of the caller's own swap volume; it does not take protocol/victim funds.
- With flashloan: Aave 5 bps + minimum DEX fee 5 bps leaves ≤10 bps net; to net $5 requires ≥$5,000 volume; $500 budget yields ≤$1 gross fee saving and ≤$0.75 after 5 bps DEX fee; shortfall to $5 net = $4,500. With own capital, $500 yields $0.50–$0.75 gross saving, still <$5 and is a fee discount, not extraction. Round-trip/repeated loops pay DEX fee/slippage each time; no positive loop from protocol funds.

## Flashloanability proof (all hypotheses)

1. Atomic flashloan of required asset: For direct drain, required asset = gas only (0 principal); flashloan unnecessary (cannot fund gas anyway). For fee-bypass, exact provider/liquidity at fresh pins: Aave V3 Base Pool `0xA238…d1c5`, premium 5 bps, aToken WETH liquidity 18,706.55 WETH (~$28.9M), USDC 24,105,011.72 USDC; Balancer Vault 21.19 WETH / 52,255.24 USDC (fee 0). Arbitrum Aave Pool `0x794a…14aD`, premium 5 bps, aToken WETH 14,860.36 WETH (~$23M), USDC 19,411,890.3 USDC; Balancer 107.24 WETH / 7,037.16 USDC. Even full $5,000 flashloan is liquid but fee 5 bps = $2.50 + DEX fee ≥$2.50 leaves <$5 net; also fee bypass is self-trade discount, not extraction.
2. Acquisition-only flashloan: no token acquisition is needed to transfer existing Agent dust; for fee bypass, acquiring input via flashloan costs 5 bps and requires swapping, net ≤10 bps before slippage; $5,000 min volume > $500 budget.
3. LP/receipt/PT token flashloan: legacy LM mints Uniswap V3 ERC-721 NFTs held by the manager (not fungible/flashloanable; keyToOwner locks withdrawal). No LP/receipt/PT token exists for this path.
4. Flashloan + collateralized loop: no collateral/borrow loop; zero protocol balance to loop; not applicable.
5. Cross-chain/non-atomic variant: LM path is non-atomic (requires separate victim tx) and cannot be manufactured; sandwiching a $19 position would need swapping ≥ pool-depth fraction and flashloan fee 5 bps on large size; uneconomic. Cross-chain block sync not applicable. No victim => $0 current.
**Determination: unnecessary for dust drain (0 principal, gas only); flashloan feasible in liquidity but economically impossible to net $5 (fee-bypass min $5,000 > $500; LM requires victim).**
