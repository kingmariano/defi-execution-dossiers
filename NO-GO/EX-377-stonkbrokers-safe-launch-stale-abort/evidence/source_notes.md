# EX-377 — code and state anchors

- Pin 149550708, block hash 0x2c5ca92a652e0aa3566e8eac83e0f084c624da9f1a277635289eca7a34882e65,
  timestamp 1798605376 (2026-12-30T04:36:16Z), gasPrice 20,046,000 wei.
- Code families verified fresh in `rpc_state.json`:
  - v2orig 24,257 B (8 pads): 0x8f67 codehash 0xd668fca053f7a82cfeb38a9afd2a57829c90236ba42e470fe1be87fc66437133 (launchCount 145, quote STONKBROKER 0xe934..., launchFee 0);
    0x0c3b 0x9d5be52846764d437e991d78d881c00186524c9d476b8282d77096aa31f59281 (29 launches, quote 0x4a0e...);
    0x4b9d... (50), 0xb045... (15), 0xd4f2... (47), 0xdb3c... (6), 0xee96 0x742a8791f25ca25df3211e502b8fdf414d8f4ac4b53b7dcea9036216e98d1fb8 (23, quote 0xd060..., strays AVNT/NVDA), 0xfcd6... (428).
  - v1quoted 24,486 B (8 pads): 0x77103b codehash 0xc882dad9fed3441fac7f87394780f86a78ffb92443b85a17039d3cdcd1dc49f4 (82 launches, launchFee 0.00025 ETH), plus 0x2e51..., 0xa70a..., 0xabea..., 0xbab1..., 0xccfe..., 0xd312..., 0xfdeb...; input fee 2.5e14 wei.
  - v1eth 24,456 B: 0xeca5726dae1e53365c37ffc02369d947a91d71f9, codehash 0xea44430fca3e9fe18dd54972bcf0a843e3582a6a740027b7fa49e5631809175d, launchFeeWei 1e24 wei (1,000,000 ETH), 601 launches, huge CLOCKIN strays unreachable.
  - Patched siblings spot-checked live: r2 0x5bce... 24,307 B (6 launches), late 0x0144... 24,394 B (0), Arbitrum 0x9540... 24,394 B (20 launches).
- Source anchors (wave_51 recon, read in full): `src/v2orig/contracts__launcher__v2__StonkSafeLaunchpadV2.sol` lines 543-692 createLaunch/arm/abort; `src/r2`, `src/v2_bs`, `src/arb_v3` patched with l.aborted + launchIdOfToken==id + loadedSupply cap; `src/quoted`, `src/v1_bs`.
- Fresh fork proofs: evidence/StonkSafeLaunchPoC.t.sol copied from wave_51; PASS with synthetic victim. evidence/StraySweepCheck.t.sol proves live PEPONS 11e18 on 0x0c3b (id 30) and NVDA 25e18 on 0xee96 swept by createLaunch+abort; logs/results saved.
