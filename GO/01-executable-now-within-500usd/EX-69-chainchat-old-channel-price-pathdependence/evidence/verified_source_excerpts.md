# EX-69 deployed-code verification (Base chainId 8453, pin 73560201)

- Old `0x7b4bc828F63E7CA723c1365aF824d002049E5e74`: 5,411 B runtime, codehash `0xac0bb743e9260f74daf7621069554f8a29709a1b72ad2dbef40b372c662c1a95` — identical to dossier pin 73463097.
- Main `0xbC98176DC471CB67Dc19fA4558104f034D8965Fa`: 5,385 B, codehash `0xa88fc338c7d7b71bed56f8844f5e8b06af030430aaf3f3b75922019e89b88020`; verified source `ChannelSharesV1.sol` uses `getPrice(s,a) = ((sum_{i=s}^{s+a-1} i²)*1e18/32000) + channelCreationFee` (path-independent; `getPrice(1,2) = getPrice(1,1)+getPrice(2,1)`).
- Old3 `0x3B30976ce84D755d3CE689d63B6715612b33452f`: 4,702 B, codehash `0xae01ad4f497227c58aad74b52148425bdc9f2a266112a02d890f4e4b41633834`, balance `85,104,166,666,665 wei` < smallest gross sell `0.00025 ETH`; `sellShares(7,1)` reverts (negative control PASS).
- Old live reads at pin: `owner()=0x6b1553376f2d55cb9513197faf4805eac92b5d2d` (deployer EOA, nonce 13 unchanged), `protocolFeePercent=50,000,000,000,000,000` (5%), `channelFeePercent=50,000,000,000,000,000` (5%), `channelTotalSupply(1)=1`, `channelTotalSupply(2)=3`, `getPrice(1,1)=250,000,000,000,000`, `getPrice(2,1)=500,000,000,000,000`, `getPrice(1,2)=1,250,000,000,000,000`, `getBuyPriceAfterFee(1,1)=275,000,000,000,000`.
- Old decompiled ABI/selectors match the 29-function main ABI; no verified source on explorer, behavior measured by eth_call and executed directly against deployed bytecode on a fork (no source-equivalence assumption).
- Main is not extractable: `test_negative_mainRoundTrip` PnL `-0.004225 ETH`; `test_negative_singleBuyTwoThenSell` PnL `-0.00025 ETH`.

Raw reads: `evidence/live_state.json`; fork results: `evidence/fork_test.log`.
