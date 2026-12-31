# EX-324 PumpBox cross-chain `buyback()` signature replay — guarded package

**Status: NO-GO at live state (2026-12-30).** This package is complete and auditable, but
the on-chain historical signature cannot execute (its `tokenId=36286` does not exist on
Robinhood Chain) and no profitable permissionless paired-token acquisition path is live.

## Addresses

| Chain | Contract | Address |
|---|---|---|
| Robinhood Chain (4663) | PumpBoxCheckout proxy | `0x641c14BB5DeBE0a5e22546f48292c388e42459db` |
| Robinhood Chain (4663) | PumpBoxNFT proxy | `0x43fC8ac2D05a116dcAD5D57Be98F8E06b3d7f882` |
| Robinhood Chain (4663) | Payment token (symbol **USDG**, *not* USDC) | `0x5fc5360D0400a0Fd4f2af552ADD042D716F1d168` |
| Robinhood Chain (4663) | Implementation | `0xe586c74bb2fc800ded48d875509e15c80582c62b` |
| Base (8453) | PumpBoxCheckout proxy | `0x64FEeB41A17Dd29b9BAF6d45Ca2d359aE55d8C68` |
| Base (8453) | PumpBoxNFT proxy | `0x7243922475050cb4Db84b0157d101D41eDd85E62` |
| Base (8453) | USDC | `0x833589fCD6eDb6E08f4C7C32D4f71b54bdA02913` |

Shared live `oracleSigner()` on both chains:
`0xEa81317c5138E21771e40d7E9fdC3dAe1eAcca55`.

Historical signed request (Base tx `0x80f7e18ba747fe11f08084bf28f19ffea380b13fce6622c6e3d608d78b795ec0`,
block 75,592,544, status 1):

```
BuybackRequest {
  authorizedSeller:   0x3dAFc6c6214B6eC116842a9146C334D85464cD9E
  tokenId:            36286
  buybackPrice:       1580000      // 1.58 units (6 decimals)
  expirationTimestamp:1798913683   // 2027-01-02T18:14:43Z
  nonce:              1798308883891184838
}
signature: 0x47ff4bb13cd0abc555a4d0b322f186463c41bacce23e58edc3d36e88948941ca5b50f64f4397c9ba0662b96827f61693c5413ca294c0e63db818108a221b921e1b
```

The digest verified by both Checkout implementations is
`keccak256(abi.encode(req)).toEthSignedMessageHash()` with no chainId/contract binding.
The historical signature recovers `0xEa81317c...` on both chains and is unexpired.

## Files

- `foundry.toml` — solc 0.8.28, cancun, `libs = ["lib"]`.
- `test/ReplayFreshFork.t.sol` — fresh-pin fork verification (4 tests):
  signature valid + same signer; without paired token reverts; wrong owner reverts;
  with modeled ownership pays and consumes nonce.
- `script/Replay.s.sol` — guarded script; reads `SELLER`, optional `REQ_TOKEN_ID`,
  `REQ_PRICE`, `REQ_EXP`, `REQ_NONCE`, `REQ_SIGNATURE`, and only reads `PRIVATE_KEY`
  when `CONFIRM_BROADCAST=YES`.
- `tx_historical_replay_rh_unsigned.json` — unsigned calldata transaction (historical
  request; will revert at `ownerOf(36286)`).
- `run.sh` — dry-run tests + script (no broadcast, no key needed).
- `submit.sh` — broadcast wrapper; requires `CONFIRM_BROADCAST=YES`, `PRIVATE_KEY`,
  `RH_RPC_URL`, `SELLER` from environment.

## Exact dry-run commands

```bash
cd execution-campaign/reports/EX-324-pumpbox-cross-chain-buyback-replay/broadcast
export RH_RPC_URL="https://rpc.mainnet.chain.robinhood.com"   # or any chainId 4663 RPC
export FORK_BLOCK=149515562
./run.sh
```

Expected dry-run output:
- 4/4 tests PASS on the RH fork at block `149515562`.
- `PREFLIGHT_FAILED: aborting without sending buyback()` with `tokenOwned false`,
  `token owner 0x0000...0000`, `buybackFundBalance 2575040002`, `nonce used false`,
  `expired false`.

## Broadcast (only after the preflight blocker is resolved)

Required env vars (never write values into files): `RH_RPC_URL`, `PRIVATE_KEY`,
`SELLER`, `CONFIRM_BROADCAST=YES`; optionally `REQ_TOKEN_ID`, `REQ_PRICE`, `REQ_EXP`,
`REQ_NONCE`, `REQ_SIGNATURE` for a fresh oracle quote whose `authorizedSeller` equals
`SELLER`.

```bash
export CONFIRM_BROADCAST=YES
export SELLER=0x...        # authorizedSeller in the signed request
export RH_RPC_URL="https://rpc.mainnet.chain.robinhood.com"
export PRIVATE_KEY=...     # env only; never echo
./submit.sh
```

## Abort conditions (enforced in `Replay.s.sol`)

1. `block.chainid != 4663`.
2. `req.authorizedSeller != seller` (broadcast sender).
3. `block.timestamp > req.expirationTimestamp` (historical expiry 2027-01-02T18:14:43Z).
4. `buybackUsedNonces(req.nonce) == true` on RH.
5. `buybackFundBalance() < req.buybackPrice` (live RH reserve 2,575.040002 USDG at block 149515562).
6. `PumpBoxNFT.ownerOf(req.tokenId) != seller` (or token does not exist).

Any failed check aborts without sending a transaction (and reverts in broadcast mode).

## Private-mempool / ordering route

- **Robinhood Chain:** no public mempool. It is an Arbitrum Nitro rollup with a single
  centralized Robinhood-operated sequencer that orders transactions on receipt/priority
  rules; the sequencer feed is the earliest public view (after ordering). Submit directly
  to the sequencer RPC (`https://rpc.mainnet.chain.robinhood.com`) or a low-latency RPC
  colocated with the sequencer. There is no Flashbots/MEV-Booster private relay on RH.
  Mitigation: single atomic tx, ownership gated to `msg.sender`, signature bound to
  `authorizedSeller`; a copycat cannot re-use the signature from another address.
- **Base (if ever replaying on Base):** Base has no public peer-to-peer mempool; Base
  nodes do not gossip pending transactions and forward to the sequencer, which orders by
  priority fee. Submit directly via a Base RPC / sequencer path. Flashbots Protect and
  MEV Blocker do not publish Base support; do not assume a private relay. The call is
  atomic and signature-bound to `authorizedSeller`.

## Cross-chain funding / repatriation

- **ETH → Base:** canonical Base bridge (OP Stack portal, deposit ~3 min) or Relay/Across
  (seconds); gas token ETH on Base.
- **ETH → Robinhood Chain:** canonical Arbitrum bridge via the L1 Delayed Inbox
  `0x1A07cc4BD17E0118BdB54D70990D2158AbAD7a2D` / portal.arbitrum.io (~10 min deposit)
  or documented fast routes Relay/Across/Stargate/Chainlink CCIP/LiFi (seconds to
  minutes; third-party/counterparty risk). Gas token is ETH.
- **Robinhood Chain → ETH:** canonical Arbitrum withdrawal waits the ~7-day challenge
  period then requires an L1 claim tx; fast routes (Relay/Across/Stargate/LiFi) can exit
  in seconds-minutes if they support USDG. Payment token on RH is **USDG** (Global
  Dollar, 6 decimals), not USDC; it must be swapped/bridged to ETH/USDC. Exact live
  quote/fee is UNVERIFIED in this package; for sub-$5 profits fixed bridge/relay fees
  consume the margin.

## Rollback / exit plan

`buyback()` is atomic: either `ownerOf`/nonce/expiry/fund/signature all pass and the
token is burned while `buybackPrice` USDG is transferred in the same tx, or the whole tx
reverts (only gas spent). There is no partial state, no approval, and no rollback needed.
If a fresh quote is ever used, verify `tokenId`, `buybackPrice`, `expirationTimestamp`,
`authorizedSeller`, `nonce`, and your ownership/approval state before broadcast; never
reuse a nonce used on the target chain.

## Explorer links

- RH Checkout: https://robinhoodchain.blockscout.com/address/0x641c14BB5DeBE0a5e22546f48292c388e42459db
- RH NFT: https://robinhoodchain.blockscout.com/address/0x43fC8ac2D05a116dcAD5D57Be98F8E06b3d7f882
- Base Checkout: https://basescan.org/address/0x64FEeB41A17Dd29b9BAF6d45Ca2d359aE55d8C68
- Historical Base tx: https://basescan.org/tx/0x80f7e18ba747fe11f08084bf28f19ffea380b13fce6622c6e3d608d78b795ec0
