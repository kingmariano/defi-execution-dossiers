# EX-85 Atrofarm — guarded broadcast package (PulseChain, chain id 369)

**Verdict: NO-GO (`no_go`).** `NFTStaking` `0x3C2A21C970c44d3BA00A368d29E914C97a019b98` (codehash `0x047154ef570b30f1c110eb9b26fe4e16235b0288d6ac0114fcc8d6ab627d9592`) has an ungated `onERC721Received` that lets any caller spoof `stakedTokens[tokenId]` and call `withdraw`, stealing all **429** staked Mega Society Pass (`PASS`) NFTs while `locked` slot 2 = 0 at pinned PulseChain block **28391367** (2026-12-24T19:51:05Z). **But there is ZERO observable exit liquidity**: PulseMarket on-chain has 0 active listings/offers/auctions, Mintra reports 0 active marketplace events/external listings across all 888 tokens and 0 tokens for sale; last sale was 2025-10-20 at 500,000 PLS (~$2.50) and has no buyer now. Realizable USD = **$0**; executing loses ~$0.34 funding/gas.

**Block gas limit warning:** the naive all-429 loop takes 102.9M gas and cannot fit PulseChain's 45M block gas limit. This package uses an owner-only helper with two atomic batch transactions of 215 and 214 IDs (~19.6M and ~19.4M execution gas; Forge tx gasLimits ~21.6M and ~21.4M) plus helper deployment (~524k gas).

## Addresses (live at block 28391367)

| Role | Address | Explorer |
|---|---|---|
| NFTStaking (target) | `0x3C2A21C970c44d3BA00A368d29E914C97a019b98` | https://scan.pulsechain.com/address/0x3C2A21C970c44d3BA00A368d29E914C97a019b98 |
| Mega Society Pass ERC-721 | `0x797070501C4DFd22962a426346E9Ad95d91B216f` | https://scan.pulsechain.com/address/0x797070501C4DFd22962a426346E9Ad95d91B216f |
| PASS minimal-proxy implementation | `0xd7fa7a779ea8c969f3976384d347e434826b8c90` | https://scan.pulsechain.com/address/0xd7fa7a779ea8c969f3976384d347e434826b8c90 |
| Staking owner (EOA deployer) | `0x39f42B4ED9099f71683DbCC1069a455Fb97b41da` | https://scan.pulsechain.com/address/0x39f42B4ED9099f71683DbCC1069a455Fb97b41da |

## Files

- `src/PassBatchStealer.sol` — owner-only helper: checks each id is owned by NFTStaking, calls `NFTStaking.onERC721Received(0, address(this), id, "")` for each id, then `NFTStaking.withdraw(ids)`; receives all NFTs in the helper. Includes `sweep(ids,to)` for later transfer (optional; not needed for min capital).
- `script/Execute.s.sol` — Foundry script with the exact 429 staked IDs at pin; verifies chain 369 and `PASS.balanceOf(NFTStaking)==429`; deploys helper and calls `steal` with batch1 (215 ids) then batch2 (214 ids). Reads `PRIVATE_KEY`/optional `SENDER` from env.
- `run.sh` — default DRY-RUN. Preflight verifies chain 369, staking codehash, `nft()==PASS`, lock slot 2 == 0, staked PASS == 429, and sane gas cost. Broadcast requires `--broadcast` AND `CONFIRM_BROADCAST=YES_BROADCAST_EX85` AND `PRIVATE_KEY`.
- `submit.sh` — explicit wrapper requiring `CONFIRM_BROADCAST=YES_BROADCAST_EX85`.
- `unsigned_txs.json` — unsigned template (no keys/nonces/signatures): helper deploy + two `steal` calldata batches + optional sweep.
- `foundry.toml` — solc 0.8.28, cancun.

## Environment variables (names only)

- `RPC_URL` — PulseChain RPC (chain id must be 369; e.g. public `https://rpc.pulsechain.com`)
- `PRIVATE_KEY` — only for broadcast; never write into files or share output.
- `SENDER` — optional placeholder sender for keyless dry-run (default `0x...a11c`).
- `FORK_BLOCK` — optional block pin for dry-run (use `28391367`).
- `PRIVATE_RPC_URL` — optional alternate submission RPC for broadcast (no private relay exists; see below).
- `CONFIRM_BROADCAST` — must equal `YES_BROADCAST_EX85` for `--broadcast`.

## Exact commands

```sh
cd execution-campaign/reports/EX-85-atrofarm-nft-staking-theft/broadcast
export RPC_URL=https://rpc.pulsechain.com

# 1) DRY-RUN at pinned block (no keys, no broadcast)
FORK_BLOCK=28391367 ./run.sh

# 2) Negative control: broadcast guard abort (no CONFIRM_BROADCAST)
./run.sh --broadcast

# 3) Live broadcast (NOT RECOMMENDED: NO-GO / $0 realizable exit)
export PRIVATE_KEY=<your funded PulseChain key from a secret manager>
CONFIRM_BROADCAST=YES_BROADCAST_EX85 ./run.sh --broadcast
```

## Preflight / abort conditions

- `RPC_URL` chain id != 369 -> abort.
- NFTStaking codehash != `0x047154ef570b30f1c110eb9b26fe4e16235b0288d6ac0114fcc8d6ab627d9592` -> abort.
- `nft()` != PASS -> abort.
- Storage slot 2 (`locked`) != 0 -> abort.
- `PASS.balanceOf(NFTStaking)` != 429 -> abort.
- Gas-price cost guard (`40M gas * gp * $5e-6/1e18 <= $5`) -> abort if absurd gas spike.
- Script reverts if chain id != 369, staked count != 429, any id is no longer owned by staking, or final helper balance != 429 / staking balance != 0.

## Expected output (dry-run at 28391367)

- `Preflight OK: chain=369 codehash=0x047154... nft=0x7970... lockedSlot2=0 stakedPASS=429 gasPrice=<live>`
- `emit Result(stolen: 429, helper: PassBatchStealer: [0xe8A9...], sender: 0x...a11c)`
- Forge tx estimates: deploy 524,405 gas; batch1 gasLimit 21,614,915; batch2 gasLimit 21,411,392; total script gas 43,550,712 (~26,754 PLS = $0.134 at pinned gas price; ~33,350 PLS = $0.167 at 20:xx latest gas price). Full log: `../evidence/broadcast_dryrun.log`.

## Funding / repatriation & private mempool

- ETH -> PulseChain: Ethereum ETH -> wrap WETH -> Uniswap V3 WETH/WPLS fee-10000 pool `0x8cd6c8c449918d92d2ad4658c32f2e2ff1e7096d` exactOutput 50,000 WPLS costs 0.0001662747 WETH (~$0.2569) -> approve WPLS to Ethereum PLS mediator `0xe20E337DB2a00b1C37139c873B92a0AAd3F468bF` -> relay -> PulseChain mediator `0x0e18d0d556b652794EF12Bf68B2dC857EF5f3996` mints native PLS. Forward fee 0%, min 50,000 WPLS, 65 Ethereum blocks (~13 min) + 5/8 validators (~16-19 min typical). Fallback: bridge WETH/ETH-from-Ethereum token then swap to PLS on PulseX; or USDC-from-Ethereum. No PLS Binance spot pair verified.
- PulseChain -> ETH (hypothetical only): native PLS -> PulseChain PLS mediator `0x0e18d0...` 0.30% fee -> 65 PulseChain blocks (~12 min) + signatures + Ethereum claim tx (ETH gas) -> WPLS on Ethereum -> Uniswap V3 fee-10000 WPLS/WETH pool. 214.5M PLS last-sale paper mark would quote 0.685571776 WETH (~$1,059) before claim gas, but there is **no buyer/bid** so realizable now is $0.
- **Private mempool: none verified on PulseChain** (no Flashbots Protect/MEV Blocker/bloXroute/Merkle/Titan endpoint for chain 369). Public RPC exposes pending txs; use a direct/own node if possible and broadcast two batch txs back-to-back. A searcher can copy `onERC721Received`+`withdraw` from the mempool and steal remaining tokens first; worst-case loss is gas/funding (~$0.34). There is no reliable atomic single-tx path because the all-429 tx exceeds the 45M block gas limit.
- Rollback/exit: if helper deploy succeeds but batch 1 reverts, no NFTs moved (atomic per batch), only deployment gas lost. If batch 1 lands and batch 2 fails (e.g. owner locks slot 2 or copycat drains remaining), helper retains 215 NFTs; do not retry blindly — check `PASS.ownerOf`. Extract from helper via `sweep(ids,to)` in separate <45M-gas txs if desired. There is no profitable exit market.
