# EX-119 deployed/source evidence excerpts

Verified source: `JamfrensKeysV1.sol` (Etherscan verified, matching deployed runtime keccak `0xd0aaa2287ff7222552f3244aa054285e4cae6705a55e343851ab377181680031`), read from `research/campaigns/remaining-defi-categories/waves/wave_20/work/jamfrens/src/JamfrensKeysV1_0x3dbea3/JamfrensKeysV1.sol`.

`buyShares` (lines 128–168): reads `supply = sharesSupply[creatorId]`; computes `afterSupply = supply + amount`; performs payment check; then calls:

```solidity
uint256[] memory tokenIds = jamfrensLensKey.mint(
    msg.sender,
    amount,
    creatorId
);
sharesSupply[creatorId] = afterSupply;
```

The state write occurs **after** the external call to `jamfrensLensKey.mint` (ERC721A `_safeMint` calls `onERC721Received` on a contract buyer). No `nonReentrant` modifier exists on `buyShares`, `sellShare`, or `sellShares` in v1.

`_sell` (lines 227–255): reads `supply = sharesSupply[creatorId]`, requires `supply > amount`, computes price from `_getPrice(supply - amount, amount)`, debits 1% protocol + 1% creator fee, sets `sharesSupply[creatorId] = afterSupply`, sends 98% to `msg.sender`, sends 1% protocol fee, credits 1% creatorFee to `userClaimable[creator]`.

During the `onERC721Received` callback of the second `buyShares`, the attacker calls `sellShares` on 4 keys. `_sell` sees supply 6, sets state supply to 2 and pays 13.23 POL. On returning to the outer `buyShares`, line 152 overwrites state with stale `afterSupply = 1 + 5 + 1 = 7`, restoring the high curve band. The final `sellShares` of 2 keys then prices at supply 7 (`_getPrice(5,2)=15.25 POL`, 14.945 POL net).

`onERC721Received` implementation in the fresh fork test (`broadcast/test/Ex119Fork.t.sol`) replicates the PoC and asserts:
- v1 balance 7.48 → 1.7675 POL (loss 5.7125 incl protocol fee),
- attacker profit exactly 5.425 POL pre-gas,
- final `sharesSupply(29009)=5`,
- attacker key balance 0,
- creator fee liability 0.2875 POL.

Fresh fork execution log: `evidence/fork_test.log` (PASS both tests at fresh block 99,629,073 using `https://polygon.drpc.org`).
