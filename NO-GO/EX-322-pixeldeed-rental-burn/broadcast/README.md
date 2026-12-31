# EX-322 — PixelDeed rental burn — Robinhood Chain (4663)

**Verdict: NO-GO / no_go (victim-dependent; no protocol funds).** The missing rental guard in
`PixeldeedNFT.burnForMerge` is real and fork-reproduced, but the only "gain" is rent voluntarily
paid upfront by a third-party renter (`rent()`), and no renter exists (0 `Rented` events ever at
pin). All four PixelDeed contracts hold **0 ETH**; there is no protocol pool to drain. Self-rental
is a net loss (2.5% fee). This package is provided for audit reproducibility only — **do not
broadcast**.

## Addresses (Robinhood Chain, chain id 4663, pinned block 149470150)
| Role | Address | Runtime codehash |
|---|---|---|
| PixeldeedNFT | `0x36211456E0bAbB51D4Fb5359d0ad71fC79F9C810` | `0x96a216e532f86ef6abdcfb324cc205fcbefe5f7e29f68185c08d49d6c8930571` |
| Marketplace | `0xfCb0Db509dBBF995F692f7B84Ab8423542270DeF` | `0x323bc2bfbddf7bcaaadd99d25f2449b7a95c7d60e1ce7591c3bd791ae92c607e` |
| MergeController | `0xDa22790487177788F2e221618415bb91fCcA69c3` | `0x6fdccf88a8ef7b706d554f422b858b5e16690737b4a2ced388ab43dbc4467b9e` |
| RentalManager | `0xF26Be69a711953bD2bee19B95Fd24aEA0C5603f7` | `0xcfd788fd4b255653a89e4ca4b2f9c06e7b1f7f75ec6a09d8f00584db98b766db` |

All four addresses hold 0 ETH at pin; `currentPhase=4` (PublicPhase), `nextTokenId=1631`,
grid 10,000/10,000 cells occupied. 0 `Rented` events across blocks 48,028,163–149,470,150;
10 distinct active rental listings (all `rentalOf=(0,0)`); 37 distinct active marketplace
listings (cheapest buyable token 530/784 at 0.001 ETH = $1.54).

## Script behaviour
`script/PixelDeedRentalBurn.s.sol` verifies chain id 4663 and both codehashes, reads token
owner/listing/live renter, and:
- default dry-run uses dummy key `1`; if the dummy signer is not the token owner it prints the
  decisive `NO-GO BLOCKER` and returns without broadcasting;
- broadcast requires `CONFIRM_BROADCAST=YES` and `PRIVATE_KEY` in env;
- `ACTION=list` (owner) calls `RentalManager.listForRent(tokenId, pricePerDay, minDays, maxDays)`;
- `ACTION=burn` **refuses unless `userOf(tokenId) != address(0)`** (i.e., a third-party victim has
  already paid rent). It then calls `PixeldeedNFT.burnForMerge(tokenId)`.

Re-minting the freed rectangle (`mintPublic`) must come from a **fresh address**
(`publicClaimed == false`); see `unsigned_txs.json` step 4. It is not performed by this script.

## Commands (never commit keys; keys only from env)
```bash
cd execution-campaign/reports/EX-322-pixeldeed-rental-burn/broadcast
export RPC_URL="https://rpc.mainnet.chain.robinhood.com"   # public chain 4663 RPC
./run.sh                          # dry-run: no PRIVATE_KEY; prints NO-GO blocker
# NOT RECOMMENDED (NO-GO):
# CONFIRM_BROADCAST=YES PRIVATE_KEY="$PRIVATE_KEY" ACTION=list TOKEN_ID=1 ./submit.sh --broadcast
# CONFIRM_BROADCAST=YES PRIVATE_KEY="$PRIVATE_KEY" ACTION=burn TOKEN_ID=1 ./submit.sh --broadcast
```
Dry-run expected output (`../evidence/broadcast_dryrun.log`):
```
chainid 4663
ownerOf 0x3E661ac2A3010ED70b50057345e2BD89AF4aF90d
userOf (active renter) 0x0000000000000000000000000000000000000000
NO-GO BLOCKER: sender is not token owner. Cannot force a victim to rent; no protocol funds.
```

## Preflight / abort conditions (script + submit.sh)
- chain id must be 4663.
- NFT codehash `0x96a216…0571` and RentalManager codehash `0xcfd788…66db` must match.
- sender must own `TOKEN_ID`; abort otherwise.
- `ACTION=burn` aborts unless `RentalManager.userOf(TOKEN_ID) != 0` (active paid rental).
- `ACTION=list` requires positive price and `1 <= minDays <= maxDays`.
- No owner/admin role, no approvals, no victim fabrication path exists.

## Explorer links
- https://robinhoodchain.blockscout.com/address/0x36211456E0bAbB51D4Fb5359d0ad71fC79F9C810
- https://robinhoodchain.blockscout.com/address/0xF26Be69a711953bD2bee19B95Fd24aEA0C5603f7
- https://robinhoodchain.blockscout.com/address/0xfCb0Db509dBBF995F692f7B84Ab8423542270DeF
- https://robinhoodchain.blockscout.com/address/0xDa22790487177788F2e221618415bb91fCcA69c3

## Private mempool / ordering
Robinhood Chain is an Arbitrum Nitro chain with a centralized sequencer and no documented
public pending-transaction mempool; no Flashbots/builder private relay was verified for this
chain. Submit directly to the official RPC `https://rpc.mainnet.chain.robinhood.com`. Mitigation
for the theoretical copy risk: one atomic tx per step, direct official endpoint, no protocol
value at stake; only the token owner can burn, and the renter's rent is paid to the owner in the
same `rent()` tx, so there is nothing profitable for a third-party copycat.

## Funding / exit (if a victim existed)
- ETH → Robinhood Chain: Across V4 1→4663 native ETH, 0.01 ETH quote fee
  `5,294,872,664,491 wei` (~$0.0082), fill ~2s, min deposit 0.000325 ETH; L2 spoke pool
  `0xD29C85F15DF544bA632C9E25829fd29d767d7978`. Fallback: Arbitrum canonical bridge on Ethereum
  (Delayed Inbox `0x1A07cc4BD17E0118BdB54D70990D2158AbAD7a2D`, Bridge
  `0xDf8755334ce7A73cCF6b581C02eA649AE3E864b3`; deposit ~10 min; withdrawal 7-day challenge via
  Outbox `0xf0ce991ea4A0d2400A4AB49b20ae333f6Dce3DE9` + L1 claim gas), or Relay/LiFi/CEX.
- Robinhood Chain → Ethereum: Across V4 4663→1 native ETH, 0.01 ETH quote fee
  `21,570,147,742,325 wei` (~$0.0333), fill ~6s; fallback canonical 7-day withdrawal.
- Gas token is ETH. Gas at pin `20,006,000 wei` base fee (~$0.00003 per 100k gas).
- Rollback: after burn the NFT is gone; freed cells can be re-minted free by a fresh address;
  the renter's rental record is orphaned and RentalManager holds 0 ETH (no refund path). **NO-GO:
  do not execute; no approvals exist to revoke.**
