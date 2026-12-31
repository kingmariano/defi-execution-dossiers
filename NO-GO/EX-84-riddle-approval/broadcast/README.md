# EX-84 Riddle — guarded broadcast package (XRPL EVM, chain id 1440000)

**Verdict: NO-GO (`no_go`).** The permissionless `approval(address,address,uint256)` selector `0x5c52a5f2` on launchpad proxy `0x3A217FDE60234894b2A1Bfb689CCc0Db775C78BF` (implementation `0xEE830BEfC8D607E73c58B0A56c7EF3b825C86B06`, codehash `0xff624533d829c9f2ae8d1d29dcdadc7bc102842e482560c19e8008dca369c44e`) is real and live at pinned block **9207743** (2026-12-24T19:51:18Z). A single helper transaction drains the launchpad's full inventory: 68 tokens × 200,000,000e18 = 13,600,000,000e18 base units. **But there is ZERO observable exit liquidity**: all 69 Riddle curve pairs hold 0 token and 0 XRP (68 have stale nonzero `getReserves()`), Dexscreener returns 0 pairs for all 68 tokens, and no holder contract is an AMM/pair. Realizable value is **$0**. Executing costs ~$0.56 modeled cross-chain funding/gas, so expected net is negative; do not broadcast on mainnet except for deliberate testing.

## Addresses (live at block 9207743)

| Role | Address | Explorer |
|---|---|---|
| Launchpad proxy (target) | `0x3A217FDE60234894b2A1Bfb689CCc0Db775C78BF` | https://explorer.xrplevm.org/address/0x3A217FDE60234894b2A1Bfb689CCc0Db775C78BF |
| Implementation | `0xEE830BEfC8D607E73c58B0A56c7EF3b825C86B06` | https://explorer.xrplevm.org/address/0xEE830BEfC8D607E73c58B0A56c7EF3b825C86B06 |
| Proxy owner (EOA) | `0x6f05Ff96FD6ec581229f8574de07b588b9829d69` | https://explorer.xrplevm.org/address/0x6f05Ff96FD6ec581229f8574de07b588b9829d69 |
| Example launched token (rddl) | `0x75832363D5bA0d8EbE0DBC58a1d6448B615a9B7d` | https://explorer.xrplevm.org/address/0x75832363D5bA0d8EbE0DBC58a1d6448B615a9B7d |
| Factory | `0x4e127808535795C58045e546c4b1554ae4aeF3cD` | https://explorer.xrplevm.org/address/0x4e127808535795C58045e546c4b1554ae4aeF3cD |

## Files

- `src/RiddleDrainer.sol` — owner-only helper: for each of 68 tokens, calls `launchpad.call(0x5c52a5f2 + abi.encode(address(this), token, max))`, then `token.transferFrom(launchpad, recipient, balance)`. All 68 in one atomic tx (~4.89M gas; under 21M block gas limit).
- `script/Execute.s.sol` — Foundry script; checks chain id 1440000 and non-zero probe balance; deploys helper and calls `drainAll`; reads `PRIVATE_KEY` and optional `SENDER`/`RECIPIENT` from env; no key literals.
- `run.sh` — default DRY-RUN (no `--broadcast`). Preflight checks chain id, EIP-1967 impl slot, impl codehash, and rddl launchpad balance. Broadcast requires `--broadcast` AND `CONFIRM_BROADCAST=YES_BROADCAST_EX84` AND `PRIVATE_KEY`.
- `submit.sh` — explicit wrapper requiring `CONFIRM_BROADCAST=YES_BROADCAST_EX84`.
- `unsigned_txs.json` — unsigned template (no keys/nonces/signatures): deploy helper + `drainAll` calldata with placeholder recipient.
- `foundry.toml` — solc 0.8.20, cancun.

## Environment variables (names only)

- `RPC_URL` — XRPL EVM RPC (chain id must be 1440000; e.g. public `https://rpc.xrplevm.org`)
- `PRIVATE_KEY` — only for broadcast; never write into files or share output.
- `RECIPIENT` — optional destination for drained tokens (defaults to sender).
- `SENDER` — optional placeholder sender for keyless dry-run (default `0x...a11c`).
- `FORK_BLOCK` — optional block pin for dry-run (use `9207743`).
- `PRIVATE_RPC_URL` — optional alternate submission RPC for broadcast (no private relay exists; see below).
- `CONFIRM_BROADCAST` — must equal `YES_BROADCAST_EX84` for `--broadcast`.

## Exact commands

```sh
cd execution-campaign/reports/EX-84-riddle-approval/broadcast
export RPC_URL=https://rpc.xrplevm.org

# 1) DRY-RUN at pinned block (no keys, no broadcast)
FORK_BLOCK=9207743 ./run.sh

# 2) Negative control: broadcast guard abort (no CONFIRM_BROADCAST)
./run.sh --broadcast

# 3) Live broadcast (NOT RECOMMENDED: NO-GO / $0 realizable exit)
export PRIVATE_KEY=<your funded XRPL EVM key from a secret manager>
CONFIRM_BROADCAST=YES_BROADCAST_EX84 ./run.sh --broadcast
```

## Preflight / abort conditions

- `RPC_URL` chain id != 1440000 -> abort.
- EIP-1967 implementation slot at `0x360894a13ba1a3210667c828492db98dca3e2076cc3735a920a3ca505d382bbc` no longer equals `0xEE830BEfC8D607E73c58B0A56c7EF3b825C86B06` -> abort.
- Implementation codehash != `0xff624533d829c9f2ae8d1d29dcdadc7bc102842e482560c19e8008dca369c44e` -> abort.
- Launchpad rddl balance == 0 (already drained) -> abort.
- Script reverts if chain id != 1440000, probe token balance is 0, `totalDrained() != 68`, or any approval/transferFrom fails.

## Expected output (dry-run at 9207743)

- `Preflight OK: chain=1440000 proxyImpl=0xEE83... implCodehash=0xff62... launchpadRddl=200000000000000000000000000`
- `emit Result(tokensDrained: 68, helper: RiddleDrainer: [0xe8A9...], recipient: 0x...a11c)`
- Forge estimate: 6,325,118 gas (deploy 483k + drain 5,842k); simulation complete. Full log: `../evidence/broadcast_dryrun.log`.

## Funding / repatriation & private mempool

- ETH -> XRPL EVM: wrap ETH to WETH; Axelar ITS/Squid to XRPL EVM WETH (`0x50498dC52bCd3dAeB54B7225A7d2FA8D536F313E`), then swap a small part to native XRP on XRPL EVM DEX for gas. Live Squid quote is UNVERIFIED (API returns 401 Integrator ID required); modeled all-in funding/gas ~$0.56. Fallback: Binance ETH->XRP on XRP Ledger -> Squid/Axelar XRPL->XRPL EVM (<1 XRP, ~3 min) or Wormhole Portal to XRPL EVM then DEX swap to XRP.
- Return: stolen Riddle tokens have no market/DEX/buyer; proceeds $0. Residual 0.007 XRP is dust.
- **Private mempool: none verified on XRPL EVM** (no Flashbots/MEV Blocker/bloXroute/Merkle/Titan endpoint for chain 1440000). Public RPC exposes pending tx to searchers/copycats. Use a private owner-controlled RPC/own node if possible, keep exploit atomic, and accept that a copycat can front-run the same `approval`+`transferFrom` and take the tokens. Worst-case loss is gas/funding (~$0.56).
- Rollback/exit: helper does not custody tokens; if helper deployment succeeds but `drainAll` reverts, tokens remain in launchpad and only deployment gas is spent. Re-run `drainAll` with a new helper if state still vulnerable. If broadcast partially lands (should be atomic), no partial token state.
