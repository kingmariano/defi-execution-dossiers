# EX-99 source / selector notes

- `OddzLiquidityPoolManager` (verified source, Avalanche `0x6a165bA195D9d331b2A1C9648328d409aA599465`,
  codehash `0xa38322684faef03a78afa290e1deb1573bc95aec7c4c3f1721c9926e5424c0b3`, 22,036 B):
  `premiumLockupDuration = 14 days` (1209600 s); `addLiquidity` is `validCaller(_provider)`
  (msg.sender == provider or strategyManager), requires `poolExposure>0`, mints oUSD 1:1 and
  transferFrom USDC.e; `removeLiquidity` calls `pool.collectPremium(_provider, premiumLockupDuration)`
  then `pool.removeLiquidity(...)` and burns oUSD; `unlockLiquidity(_id)` onlyManager (called by
  OptionManager) calls each pool `unlockPremium(_id, premium*share/amount)`.
- `OddzOptionManager` (`0xcc57e143deE113B2d22f4b520BDFd2710E2B5C7E`, codehash
  `0x6645a39a829ed8ee0e78c81b5f2e46b9447bd0681912fef1323d5ca5ba3ced40`, 22,265 B):
  `unlock(_optionId,_referenceId)` permissionless, checks `expiration < block.timestamp`,
  `state == Active`, computes historical profit (all 3 OTM -> 0), sets state Expired, calls
  `pool.unlockLiquidity(_optionId)`. Also `unlockAll`.
- `OddzOptionManagerStorage` (`0xF33ab37aeE56250756795e96ea1BaaCD693f824c`, codehash
  `0x72d053c0fcff15070491daa9a0ef6ed12a03f078357e175596ed8daa966ab396`, 4,614 B):
  `getOptionsCount()` = 1128; 1125/1126/1127 state=0 Active, premiums 9,607,206 / 9,091,710 /
  22,229,756 micro-USDC, expirations 1723744751 / 1723622406 / 1739570377.
- Pools (unverified source, codehash per evidence): Pool1 0x968c... (`daysActiveLiquidity` latest =
  20,388,688; latestLiquidityEvent 1,702,425,600), Pool2 0x173c... (24,693,700,565 / 1,702,425,600),
  Pool3 0x24e2... (107,007,802 / 1,782,864,000), Pool4 0xb6Ff... (403,138,076 / 1,702,425,600).
  Premium-day attribution: `unlockPremium` adds to `premiumDayPool[getPresentDayTimestamp()]._collected`;
  `getDaysActiveLiquidity` backfills every day from `latestLiquidityEvent` to requested date; a fresh
  day-0 LP deposit is eligible for day-0 premium after the 14-day lockup.
- IV oracle feed `0x19c066d7c9e487caad15a97e05ea36d45f69a3cf`: `lastUpdatedAt()` = 1,782,865,896,
  `delayInSeconds()` = 604,800; at pin ts 1,798,142,852 age = 15,276,956 s (176.8 days stale) —
  new option purchases blocked (`Oddz IV: out of sync` per dossier fork and decomp/ivoracle).
- Fork proof: `OddzFork.t.sol` compiled with solc 0.8.3; 8 tests passed at block 104003727
  (`fork_proof_final.log`): original 100 USDC Pool1 profit 13,222,571 exact; recommended 496.3 USDC
  split (291.520624 Pool1 + 204.779376 Pool3) profit 16,868,385 exact == LP loss; same-day withdraw
  profit 0; repeat unlock reverts.
