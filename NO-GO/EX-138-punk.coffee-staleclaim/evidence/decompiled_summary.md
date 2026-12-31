# EX-138 decompiled / live behavior verification

- Market proxy `0xbF47883c111f42E5709651aFA1c027503Ec0B237` is a 332-byte BeaconProxy
  (`0x608060405236...` runtime codehash `0x5ea3c07f5822c9d71f71f5207db2ba98b87ed3dac461e3c0c771671c04cc8ce2`).
- Beacon `0x0d5D1685c82E933fF0cB50454B2E10b32e40a157` returns implementation
  `0xc33CF3279620564a01dEFE195E27916707C67216` at archive block 71685204 and
  `0x5164352870eAb3076e92afCcce7F3526a2a14A5e` at current blocks (upgrade at block 71685205).
- Current implementation runtime: 23873 bytes, keccak
  `0xb5c739203c785be9773ced018e87be40d451818786b85f954ec569be5f0e92a9`; no verified source on
  Etherscan V2. Heimdall decompile was produced locally and selectors were matched:
  `claimWinnings()=0xb401faf1`, `claimRefund()=0xb5545a3c`, `claimWinningsFor(address)=0xdbfcd29c`,
  `claimRefundFor(address)=0xa5beb4e5`, `safeTransferFrom(...)=0xf242432a`,
  `hasUserClaimed(address)=0xa195b69c`, `getClaimableWinnings(address)=0x3736f4e1`.
- Decompiled `claimWinnings()` path checks resolved/not aborted/not disputed/public notice,
  requires winning-share balance > 0, burns `msg.sender`'s winning shares, and transfers
  `winningPool * balance / totalSharesByOutcome` collateral to `msg.sender`. It does not call
  `hasUserClaimed`; `hasUserClaimed` is set for bookkeeping only. Therefore:
  - a pre-upgrade claimer still holding unburned shares can call `claimWinnings()` directly
    again, or transfer shares to a fresh address which then claims;
  - an attacker without shares cannot claim (`test_negative_fresh_address_cannot_claim_without_shares` PASS);
  - `claimWinningsFor(address)` is gated by ACLManager (`0x40298ed7` getter returned
    `0xb1a04194d627116203041f05cb599f9902601f4e`, aclManager revert when called by attacker);
  - `safeTransferFrom(STALE -> attacker)` from attacker reverts standard ERC1155 ownership check.
- Fork tests at BSC block 141283298 (also fresh state 141283748):
  - `test_stale_claim_reproduces` PASS: STALE -> fresh 5e18 shares; fresh claims
    `5,575,880,281,690,140,845` USDT; market USDT drops from `18,247,816,901,408,450,705` to
    `12,671,936,619,718,309,860`; fresh shares burned; second claim reverts.
  - `test_stale_direct_claim_succeeds_without_transfer` PASS: STALE directly claims another
    `5,575,880,281,690,140,845` USDT, shares burn to 0.
  - Negative controls PASS: attacker cannot move stale shares, cannot claim with no shares,
    cannot call `claimWinningsFor(STALE)`.
- Market 845 was checked at archive blocks: code `0x` at 71685205, 332-byte BeaconProxy at
  80,000,000 -> created after the legacy upgrade; its 2000 USDT balance is not legacy-stale
  duplicate exposure.
