# Deployed source verification (EX-93)

- `LaunchpadCurve` proxy `0xb65b67e986d7B097652920d72202F2c78319BC2C` (141-byte ERC1967Proxy,
  keccak `0x71131682db44515d01a428f2cab13c0e7a03b9ed31a77eebb3e134e28c6376f3`) → EIP-1967
  slot `0x3608...` = implementation `0xbd0b76c22cb7e918a826d59a80faf366552b0a2c`
  (24,144 B, keccak `0x390f270a27bca54bd8c81633a36a7dcba960a8849ab035423f85a81e965249f8`).
  Both runtime hashes are identical at dossier block 26692000 and fresh block 26702554.
- Etherscan V2 verified source (`LaunchpadCurve`, solc 0.8.26, one of 50 standard-json files)
  confirms:
  - `graduate(address)` is permissionless: only checks `c.status == Status.Frozen`, then calls
    `_graduate(token,c)` which runs `MotoFloorMath.graduationSplit`, `_motoFloor(motoLegWeth)`,
    sets status `Graduated`, zeros curve reserves, and delegatecalls `GraduationSeeder.seed`.
  - `_motoFloor` takes `(cumulative-refCum)/elapsed` = 3-minute TWAP Q112; reconstructs reserves
    at current `k`; computes `expectedOut` net of live `feeRouter.protocolFeeBps()` (70) and
    `motoFactory.swapFeeBps()` (30); `minMotoOut = expectedOut * (10000 - maxTwapDeviationBps)/10000`
    with `maxTwapDeviationBps = 400` at pin. `_buyMoto` enforces `motoOut >= minMotoOut`.
  - `GraduationSeeder.seed` wraps `wethAmt`, calls `FeeRouter.swapExactTokensForTokens`
    `[WETH,MOTO]` for `motoLegWeth = wethAmt/2`, then bonds token and seeds both pools.
  - `pokePriceCheckpoint()` is permissionless and rate-limits only when last checkpoint is fresh
    (`< MIN_TWAP_WINDOW=180s`); at pin curve checkpoint timestamps are stale (1795494347/1795494083
    vs block 1798143359), so one poke re-anchors and a second after 181s creates a valid window.
  - `buy` freezes the curve at `tokenReserve - floorSupply` (maxOut) and sets `status=Frozen`,
    `frozenAt=block.timestamp`; `frozenAt` is 0 for all 70 Trading tokens at pin.
- MOTO/WETH pair `0x302C53B6176F750e5547D775645dc8778524fCc1`: identical reserves at dossier block
  26692000 and fresh block 26702554 (`MOTO 125,575,251.700622499582398916`,
  `WETH 1.864879247473568532`, `blockTimestampLast=1798010999` (raw `0x6b2b7877`)), totalSupply
  `15,164,529.346103733686918`; factory swapFeeBps=30; feeRouter protocolFeeBps=70.
