# EX-318 source / deployed-bytecode reconciliation

- Legacy vulnerable `0x203B859Fc25E3b2A4E051B7524C7EC9733eA29E4`: runtime 7,656 bytes,
  codehash `0xa33926bf05d7b41df1e6039a90c0f48a5e53ad1ed34613d3abe42ae64ea37525`
  (matches dossier and unchanged at fresh block 142281351).
- Patched legacy `0x2239cd9e6487ce40A74d589647Ed395f5c2092a1`: 10,166 bytes, codehash
  `0xa6c9206739bdf3d252ff974ad8545e353ea4e2c0a88c30333fabfa510b90ad97`. The verified
  `NftMarketplace.sol` saved in the wave-42 work dir contains:
  ```solidity
  if (msg.sender != 0x4cb680a2589d742c30556e359a352f9C511EeF54) {
      require(msg.sender == seller, "Not Token Owner");
  }
  ```
  and therefore corresponds to the patched `0x2239`/later source, not legacy `0x203b`.
- Legacy `0x203b` behavior was re-derived directly from live state + deployed bytecode fork,
  not from the patched source: at block 142281351, `eth_call` from a random address to
  `0x203b.listItem(NFT, victim8, 8, 1)` succeeds (`0x`), while the same call to `0x2239`
  reverts `Not Token Owner`. A fresh Foundry fork at 142281351 (using deployed bytecode at the
  live addresses, no mocks) executes listItem+buyItem for token 8 and token 10, transfers both
  NFTs to the attacker EOA, and pays each victim 1 wei (`fork_test_fresh.log`).
- The dossier's Safe-warming requirement is reproduced: `masterCopy()` + `getThreshold()` on
  beneficiary Safe `0x9071...` before `buyItem`, so the legacy 2300-gas transfer to the Safe
  succeeds.
- Controls on the same fresh fork: patched `0x2239` rejects the spoof; unapproved token 1 owner
  is rejected by `0x203b`.
- Storage slots read at fresh pin (and NFT slots confirmed unchanged at latest block 142292771):
  legacy slot2 = `0x9071...00fa` (beneficiary `0x9071...`, fee 250), slot3 =
  `0x...01<admin>` (marketStatus=1, admin `0x2589...`); paused `0xfb8c` marketStatus=0.
