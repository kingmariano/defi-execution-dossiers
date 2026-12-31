# EX-34 Delta V4 M-01 ghost-position record — guarded broadcast package (NO-GO)

**Verdict:** NO-GO · **Category:** `no_go` · **Chain:** BSC (primary; also Arc, Robinhood Chain, Base, Elysium reviewed)

This package is complete for the live-broadcastable archive, **but the finding is NO-GO**: the only value path requires a victim to accept the attacker's ghost ERC-721 V4 position, add their own liquidity, and then move/approve that NFT to the manager. Nothing protocol-held can be swept permissionlessly. The script below only reproduces/creates the ghost beneficiary record on BSC.

## Addresses (pinned BSC block 140736546, 2026-12-22T00:26:00Z)

| Role | Address |
|---|---|
| DeltaLadderManagerV4 (vulnerable, unpaused, BSC) | `0xc774edbEaf3e190b8fE9B9EBC753b58408949430` |
| Uniswap v4 PositionManager | `0x7A4a5c919aE2541AeD11041A1AEeE68f1287f95b` |
| Uniswap v4 PoolManager | `0x28e2Ea090877bF75740558f6BFB36A5ffeE9e9dF` |
| Permit2 | `0x000000000022D473030F116dDEE9F6B43aC78BA3` |
| WBNB | `0xbb4CdB9CBd36B01bD1cBaEBF2De08d9173bc095c` |
| Explorer | https://bscscan.com/address/0xc774edbEaf3e190b8fE9B9EBC753b58408949430 |

Sibling deployments: Arc `0xc6F0E707574Fce5Da8B125edD9529DbAF985e62A` (unpaused; code 23,687 B), Robinhood v1–v9 (`0x6468…FeD4` etc.; all unpaused), Base old `0xc774…9430` (paused), Base new `0x40415b…0199` (fixed), Elysium V4 proxy `0xb82F…40Da` (fixed impl `0x897a…d053`).

## Env vars (names only; never commit secrets)

- `RPC_URL` — BSC mainnet RPC (default `https://bsc-rpc.publicnode.com`; chain id must be 56).
- `PRIVATE_KEY` — only needed for `--broadcast`; read by the Foundry script via `vm.envUint("PRIVATE_KEY")`, never passed on the CLI.
- `ATTACKER_ADDRESS` — dry-run simulated sender (default `0x000000000000000000000000000000000000a11c`).
- `FORK_BLOCK` — dry-run fork block (default `140736546`).
- `CONFIRM_BROADCAST` — must be `YES` for `./run.sh --broadcast`.
- `DRY_RUN` — set to `1` by default; `0` only in broadcast branch.
- `GHOST_COUNT` (default `3`), `RUNG_LIQUIDITY` (default `1e9`), `FUND_WEI` (default `10000000000000`, 0.00001 BNB).

## Exact commands

```bash
# 1. Dry-run / fork simulation (default; NO broadcast, no key required):
cd execution-campaign/reports/EX-34-delta-v4-ghost-position/broadcast
RPC_URL=https://bsc-rpc.publicnode.com \
FORK_BLOCK=140736546 \
ATTACKER_ADDRESS=0x000000000000000000000000000000000000a11c \
./run.sh
# equivalently:
forge script script/DeltaGhostSetup.s.sol:DeltaGhostSetup \
  --rpc-url "$RPC_URL" --fork-block-number 140736546 \
  --sender 0x000000000000000000000000000000000000a11c -vvvv

# 2. Guarded broadcast (NOT RECOMMENDED — NO-GO; creates ghost record only, zero return without victim):
#    only after reading REPORT.md and accepting the gas loss:
CONFIRM_BROADCAST=YES PRIVATE_KEY="$PRIVATE_KEY" \
RPC_URL=https://bsc-rpc.publicnode.com \
./run.sh --broadcast
```

## Expected output (dry-run at BSC block 140736546)

- `openPaused()` returns `false`.
- `GhostSetup(attacker, callbackToken, firstGhost, idsLength: 4, ghostCount: 3)` event.
- `openV4` returns 4 ids: `[realId, firstGhost, firstGhost+1, firstGhost+2]` (fresh callback token address ⇒ fresh pool; current example trace `firstGhost: 1902487`, `idsLength: 4`).
- Only the real id is held by the manager; ghost ids are owned by the attacker and recorded as `v4Beneficiary[ghost] = attacker` because the BSC manager reads `nextTokenId()` after `_disarmPermit2`.
- Dry-run script spent `~2.86M` gas equivalent on fork; working WBNB is ~`2e12` wei (`~$0.001`) plus dust callback token. No profit unless a victim later funds a ghost.

## Abort conditions enforced

1. `cast chain-id` must be `56`; otherwise exit 1.
2. Manager must have code and `openPaused() == false`; otherwise exit 1.
3. `./run.sh --broadcast` aborts unless `CONFIRM_BROADCAST=YES` and `PRIVATE_KEY` is set.
4. Script aborts if `block.chainid != 56`, manager paused, or pool initialization collides (use a fresh attacker deployment per attempt; callback token nonce makes a new token/pool).
5. Broadcast script only opens a position; it does **not** attempt theft, transfer victim funds, or call any victim address.

## Private mempool / front-running

- BSC public mempool exposes `openV4`; use a private route: **bloXroute BSC Protect** `https://bsc.rpc.blxrbdn.com` (chain 56) or **48 Club privacy RPC** `https://privacy.bsc-rpc.com` / personal `https://{prefix}.rpc.48.club` or 48 Club private method `eth_sendPrivateTransaction` to `https://puissant-builder.48.club/`; fallback `https://bscrpc.pancakeswap.finance` (PancakeSwap MEV Guard). Set `RPC_URL` to the private RPC for broadcast.
- On Robinhood Chain there is no public mempool (single sequencer, first-come-first-served; `https://sequencer.mainnet.chain.robinhood.com`; feed `wss://feed.mainnet.chain.robinhood.com`). Arc similarly has no public mempool. Base: Flashbots Protect `REDACTED` / MEV Blocker `https://rpc.mevblocker.io`.
- Copycat analysis: the openV4 callback token is attacker-deployed; stealing the ghost record is not possible for a copier, and the eventual `closeV4Batch` is beneficiary-gated to the attacker. MEV risk is limited to the victim's liquidity add / sandwiching, not the setup; nevertheless the unresolved victim gate dominates.

## Cross-chain funding / repatriation (ETH treasury)

- ETH → BSC: LiFi quote at 2026-12-22T00:39Z for `0.01 ETH` ($14.83): Layerswap route `~$14.81` output, fees `$0.0371` LiFi fixed + `$0.0072` LayerSwap, source gas `$0.018`, duration ~21s. Smaller transfers carry the same ~$0.037 fixed fee; for a ~$0.07–0.10 all-in setup, use a CEX: send ETH on Ethereum to Binance (ETH deposit min 0.001 ETH, network fee 0.00015 ETH), trade ETH→BNB, withdraw BNB on BSC (Binance BSC BNB fee `0.00001` BNB, min `0.0001` BNB) — time minutes, KYC required. Fallback: Relay quote BSC→ETH for `0.01 BNB` ($4.41) → `$4.344` ETH, fees `$0.0110 + $0.0046 + $0.0292`, gas `$0.0029`, ~5s.
- BSC → ETH (reverse): LiFi `relaydepository` quote; or Binance BSC deposit → sell BNB → withdraw ETH to Ethereum (`0.00015 ETH` fee, minimum `0.001 ETH`). With $0 profit now, no repatriation is possible; setup gas is a loss.
- Gas token acquisition: BSC gas token is BNB; LiFi Layerswap outputs native BNB directly, or CEX withdrawal to BSC BNB. At 0.05 gwei gas and ~2.86M gas, setup cost is ~0.000143 BNB (~$0.063); plus ~$0.001 WBNB dust. Min all-in from ETH ~$0.10–0.15 (fees dominate because amount is dust).

## Safety / secrets

No keys are stored in this folder. `PRIVATE_KEY` is read only from env in broadcast mode. Never pass a key in shell history; prefer `read -s`/env injection. Stop here: **NO-GO**.
