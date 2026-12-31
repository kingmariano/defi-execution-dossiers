# Deployed malicious implementation `0x188a662557EA07A528efa483658D74e59103D4B6`

- Runtime size: 1,058 bytes; keccak256 `0xa82d8747d53ae8afb85c95f3a569895b9043bd7b273d942f4ba6e6cc39c913356`.
- Deployed by `0xc8c569b4fa78ee1e5dc485ba415ca68a70eea2cd` at Arbitrum block 499,497,398 and installed on factory proxy `0x247b33...` by `0xf39F...` at block 499,499,432 via `upgradeToAndCall(0x188a6625..., 0x4641257d)`.
- Bytecode constants observed: LendingPoolV3 `0x65fe5785de94c1a87903c1739b1173c10d9b8f33`, USDC.e `0xff970a61a04b1ca14834a43f5de4533ebddb5cc8`, receiver `0xc8c569b4fa78ee1e5dc485ba415ca68a70eea2cd`.
- Behavior (selector `0x4641257d`, `harvest()`): calls `getCash()` on pool `0x65fe...`, reverts if zero ("nothing to harvest"), calls `borrow(cash)`, reads USDC.e balance of address(this), reverts if zero ("harvest empty"), transfers to `0xc8c569...`.
- Live `eth_call` to factory with selector `0x4641257d` reverts now because pool `0x65fe...` cash = 0 (confirmed in fork test `test_negative_existing_harvest_nothing`).
