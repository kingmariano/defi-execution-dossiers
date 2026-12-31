# EX-78 broadcast package — MMO Finance Glasses stale-accrual / zero-min-offer liquidation (Ethereum)

> **Verdict: NO-GO (`no_go`) at live pin block 26,682,625.** The bug is live and fork-proven:
> permissionless `accrueInterest` raises debt 0.5156596605 → 1.9421877536 ETH, shortfall
> 1.1421877536 ETH, `liquidateERC721Allowed` 3→0; 10,000-block grace + legacy 0.01 ETH
> `addOfferETH` + `liquidateToPaymentToken` + `redeem` acquires Glasses NFT #4. But the
> acquired asset has **no observable exit market**: MMO Glasses `TestNFT` `0xe1A6...` has only
> 9 minted tokens, 0 secondary sales, two external holder EOAs + mNFT, OpenSea
> DelistedCollection/DelistedItem, CoinGecko 404, Blur 404. Realizable exit = **$0**; expected
> net = **−$15.08** (0.01 ETH bid $14.79 + ~$0.30 gas) versus dossier's +$1,459.6 assumption.
> **Do not broadcast for economics.** Complete guarded package retained for reproducibility
> and in case a verifiable exit market appears.

## Addresses (Ethereum mainnet, chain ID 1)

| Role | Address |
|---|---|
| Glasses Mtroller | `0xB960a46A104bA43d20007a2A63C327F58AFbCa40` |
| Glasses mEther (ETH market proxy) | `0xDdf26F3529CA4dC30f484b4F9d3A7ce0b7BD1562` |
| Glasses mNFT (collateral wrapper proxy) | `0x628edd22D7064f8983674cc10b667288E4a3C968` |
| Glasses legacy TokenAuction proxy | `0xEAAd05Ad0D315f4c9D01D523Ded8bc5a84117396` |
| Underlying Glasses NFT (Etherscan `TestNFT`, name Glasses/GLSS) | `0xe1A6c315Ea52cC5A80AC312096fEAf490E80a410` |
| mNFT token ID / underlying token ID | `0x2000000000000000003628EDd22D7064F8983674cc10b667288e4a3c968` / **4** |
| Borrower / collateral owner | `0x8d481496C355f5D4318618A8365aB1D51D440a2C` |
| Glasses oracle | `0x3bfD3dC23d7764F969D4dB3230a5cC03666bB519` |
| Dossier-listed impls | Mtroller `0x9a4eedBb5B929DA4f2c4D2a0a624E0F6D3898E47`; mEther `0xADED364eC6432B20c46a3C8aaa63f4cb01202e39`; mNFT `0x3ca04c78aE5259b1C2D4C189F178Ed2882d73E33` |

Explorers: `https://etherscan.io/address/<ADDRESS>`; NFT #4:
`https://etherscan.io/token/0xe1A6c315Ea52cC5A80AC312096fEAf490E80a410?a=4` (OpenSea returns
DelistedItem). **Cross-chain route:** none needed — target is Ethereum mainnet treasury chain;
gas/bid are native ETH; profit NFT has no bridge/repatriation route because it has no market.

## Files

- `script/Ex78Executor.sol` — owner-only helper; `stage1()` atomic accrueInterest +
  startGracePeriod + legacy `addOfferETH{value: 0.01 ether}`; `stage2()` atomic
  liquidateToPaymentToken + redeem + transfer NFT #4 to owner; `onERC721Received`.
- `script/Ex78Liquidation.s.sol` — guarded Foundry script (`EX78_STAGE=1|2`, `DRY_RUN=1`
  default); env-only `PRIVATE_KEY`; checks chain 1, 5 proxy + 3 impl hashes, grace=10000,
  minOffer=0, underlying=4, owner/grace/offers/bidder/grace-expiry guards; read-only dry-run
  simulates stage 1 using a test ETH balance; broadcast uses `vm.startBroadcast`.
- `run.sh` — preflight + chain-id 1 + codehash checks + dry-run default + confirm gates +
  Flashbots Protect default broadcast RPC.
- `submit.sh` — broadcast-only wrapper requiring confirm/no-exit acknowledgement gates.
- `unsigned_tx.json` — unsigned deploy bytecode for `Ex78Executor(owner)` (placeholder owner
  `0x000...a11ce`), `stage1()` calldata `0xcff3d4d8` value 0.01 ETH, `stage2()` calldata
  `0xa1fcc3bc`.
- `test/Ex78Fork.t.sol` — live exploit + negative controls + Sandbox sibling; `foundry.toml`.

## Environment variables (names only)

```
RPC_URL               # required Ethereum mainnet read RPC (chain id 1); no key-bearing URL in files
FORK_RPC_URL          # only for `forge test` fork tests (default to RPC_URL)
LIVE_BLOCK            # only for `forge test` (use 26682625)
PRIVATE_KEY           # broadcast only; never store in files/logs
CONFIRM_BROADCAST     # must equal YES_BROADCAST_EX78 for --broadcast
ACKNOWLEDGE_NO_GO     # must equal YES_I_UNDERSTAND_NO_EXIT_EX78 (verdict NO-GO)
BROADCAST_RPC_URL     # optional, default REDACTED (private route)
EX78_STAGE            # 1 start (default) or 2 liquidate
EX78_EXECUTOR         # required for broadcast stage 2 (deployed Ex78Executor address)
ATTACKER_ADDRESS      # optional dry-run simulation address
```

## Exact commands

From this `broadcast/` directory:

```bash
# 1. Default dry-run stage 1 (preflight + local fork simulation; no key, no broadcast)
export RPC_URL="<ethereum-mainnet-read-rpc>"   # chain id 1
./run.sh --dry-run --stage 1

# 2. Stage 2 dry-run at live state (expected abort: grace not started/elapsed)
./run.sh --dry-run --stage 2

# 3. Full fork tests (3/3 PASS: exploit, negative controls, siblings; no key/broadcast)
FORK_RPC_URL="$RPC_URL" LIVE_BLOCK=26682625 forge test --match-path test/Ex78Fork.t.sol -vv

# 4. Broadcast — NO-GO / guarded. Only with explicit no-exit acknowledgement:
export PRIVATE_KEY="0x..."                     # local shell only
export CONFIRM_BROADCAST="YES_BROADCAST_EX78"
export ACKNOWLEDGE_NO_GO="YES_I_UNDERSTAND_NO_EXIT_EX78"
export BROADCAST_RPC_URL="REDACTED"   # or https://rpc.mevblocker.io
./run.sh --broadcast --stage 1                 # deploys Ex78Executor + stage1 (0.01 ETH bid)
export EX78_EXECUTOR="0x<deployed Ex78Executor>"
# wait until block.number > lastBlockGracePeriod (10,000 blocks ~33.3h), re-run preflight:
./run.sh --broadcast --stage 2                 # atomic liquidate + redeem + NFT #4 -> owner
```

Expected live dry-run output (`../evidence/broadcast_dryrun_stage1.log`):
```
EX-78 preflight
  chain_id=1 block=26682699 basefee_wei=53644468 stage=1
  accrualBlock=16204860 debt=515659660501559961 liquidateAllowed=3 price_oracle=1000000000000000000
  grace_end=0 offers=0 maxOffer=0 mNFT_owner=0x8d481496C355f5D4318618A8365aB1D51D440a2C nft4_owner=0x628edd22D7064f8983674cc10b667288E4a3C968
  NO-GO: MMO Glasses NFT #4 has no observable exit market (OpenSea DelistedCollection/Item; 9 minted; 0 secondary sales).
  Required capital ~0.01 ETH bid (~$14.79) + gas; grace period = 10,000 blocks (~33.3 h).
  mode=DRY_RUN (local fork simulation only; no signing, no broadcast)
Script ran successfully.
DRY-RUN complete. No transaction broadcast.
```
Stage 2 dry-run live aborts: `ABORT: stage 2 requires block > grace_end (0); currently block=26682699...`.

## Preflight checks and abort conditions

1. `RPC_URL` missing or `cast chain-id != 1`.
2. Any code hash mismatch: Mtroller `0x726e...4ab5`, mEther `0x562d...b896`, mNFT `0x46ce...a526`,
   TokenAuction `0x69bd...e424`, Glasses NFT `0x28cd...dcba`; plus impls `0x169f...f253`,
   `0xde96...e33c`, `0x6d9f...011b`.
3. `auctionGracePeriod != 10000`, `minimumOfferMantissa != 0`, `underlyingIDs != 4`.
4. Stage 1: `mNFT.ownerOf(mToken) != borrower`, `lastBlockGracePeriod != 0` (grace already started
   by someone else), `offerCount != 0` or `maxOffer != 0`.
5. Stage 2: `EX78_EXECUTOR` missing, executor owner mismatch, `block.number <= graceEnd`,
   `maxOffer != 0.01 ETH`, `maxOfferor != executor`, `liquidateERC721Allowed != 0`, mNFT owner
   changed.
6. Broadcast requires `CONFIRM_BROADCAST=YES_BROADCAST_EX78`, `PRIVATE_KEY`,
   `ACKNOWLEDGE_NO_GO=YES_I_UNDERSTAND_NO_EXIT_EX78`, and broadcast RPC chain id 1.

## Private mempool / MEV route (Ethereum mainnet)

- Preferred **Flashbots Protect** RPC `REDACTED` (default `BROADCAST_RPC_URL`;
  no API key); alternative **MEV Blocker** `https://rpc.mevblocker.io`; bundle via
  `eth_sendBundle` to `https://relay.flashbots.net`. Stage 1 and stage 2 are atomic helper calls
  but separated by 10,000 blocks (~33.3h), so **cannot be bundled together**; submit each
  privately. Do not use a public mempool: copycat can call `startGracePeriod` first (preferred
  liquidator + 500-block headstart) or outbid the 0.01 ETH offer via permissionless
  `addOfferETH`, risking your bid.
- Copycat timing: first caller of `startGracePeriod` after/before accrual is preferred; stage 2
  requires highest offeror == `Ex78Executor` and grace elapsed; monitor `maxOfferor`/`maxOffer`.

## Rollback / exit if stage 1 lands but stage 2 fails

Stage 1 and stage 2 are each single atomic transactions via `Ex78Executor`; a revert rolls back
that stage (gas only). If deploy succeeds but stage 1 reverts: no state change, retry after
preflight. If stage 1 lands and stage 2 fails (grace not yet elapsed, outbid, borrower/NFT
changed), the 0.01 ETH offer sits in legacy `TokenAuction`; there is no verified cancel function
— do not chase an outbid above economic value (live exit is $0); if the borrower repays or state
changes, the offer may remain until another liquidator clears or protocol behavior resolves it.
If stage 2 succeeds, Glasses NFT #4 is in the owner wallet; no profitable exit exists; private
OTC sale is UNVERIFIED. No keys/secrets/URLs stored in any file.
