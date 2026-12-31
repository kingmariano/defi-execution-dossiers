# EX-320 PancakeSwap Lottery V1 `multiClaim` duplicate-ticket — guarded broadcast package

**Verdict: NO-GO (`no_go`) — do not broadcast blindly.**

The bug is live at BSC block 142,280,124, but `multiClaim(uint256[])` requires
`msg.sender == lotteryNFT.ownerOf(_tickets[i])` for every array entry. All six unclaimed
winning V1 tickets (issue 499) are held by four EOAs, `getApproved == 0` for all six,
`isApprovedForAll == 0` for common marketplaces on all four owners, and there is no ticket
DEX, lending market, or NFT flashloan. A fresh attacker cannot execute this path. This
package exists so the path is auditable and executable **only if you already own one of
the six tickets** (or the owner transfers one to you). If you are not the ticket owner,
`submit.sh` aborts before simulation/broadcast.

## Pinned state (BSC chain id 56, block 142,280,124)

- Block hash `0xdd62bb298a0248ee53d05bcad23509d9b48de289329f8352a73494e427916d64`,
  timestamp `1798594252` = 2026-12-30T01:30:52Z.
- V1 proxy `0x3C3f2049cc17C136a604bE23cF7E42745edf3b91`; EIP-1967 implementation slot
  `0x360894a13ba1a3210667c828492db98dca3e2076cc3735a920a3ca505d382bbc` =
  `0x1698E1C459c64bcf8f44D9116260080d15d79E09`.
- LotteryNFT `0x5e74094Cd416f55179DBd0E45b1a8ED030e396A1` (owner = V1 proxy).
- CAKE `0x0E09FaBB73Bd3Ade0a17ECC321fD13a19e81cE82`; V1 CAKE balance
  `817465310335513216964` wei = 817.465310335513216964 CAKE.
- Issue 499 unclaimed winners (each reward 9,623,165,759,637,802,000 wei = 9.623165759637802 CAKE):
  `2164676`, `2168392`, `2171178`, `2176941`, `2176951`, `2176967`.
- Default demo ticket `2176941` owner `0x5baf7bea3f252f9aa1ed70c2e506e72e49b4a3f9` (code size 0).

## Env vars (names only; never commit values or paste keys into commands)

| Env | Purpose |
|---|---|
| `PRIVATE_KEY` | 0x-prefixed key of the **current ticket owner** (read by Forge `vm.envUint`; never printed) |
| `RPC_URL` | BSC mainnet RPC (chain id must be 56) |
| `TICKET_ID` | Unclaimed winning ticket id; default `2176941` |
| `COPIES` | Duplicate array length; default `84` (max drain for a 9.623165759637802 CAKE ticket; 85 reverts) |
| `PRIVATE_RPC_URL` | BSC private submission RPC (e.g. bloXroute BSC Protect / 48Club validator private RPC); required for `--broadcast` |
| `CONFIRM_BROADCAST` | Must be exactly `YES` for `./submit.sh --broadcast` |

## Exact commands

```bash
cd execution-campaign/reports/EX-320-pancakeswap-lottery-v1-multiclaim-duplicate/broadcast

# Load secrets from the gitignored workspace .env or export in your shell (never paste into commands):
set -a; . ../../../../.env; set +a
export RPC_URL="https://bsc-rpc.publicnode.com"   # or your BSC mainnet RPC
export PRIVATE_KEY="${PRIVATE_KEY:?ticket-owner key in env only}"
export TICKET_ID=2176941
export COPIES=84

# 1) DRY-RUN (default; simulation only, never broadcasts)
./submit.sh --dry-run

# 2) Broadcast only after reviewing dry-run and confirming you own the ticket:
export PRIVATE_RPC_URL="<your BSC private RPC / bloXroute Protect endpoint>"
export CONFIRM_BROADCAST=YES
./submit.sh --broadcast
```

Direct Forge equivalent (guards live in `submit.sh`; no key in command line history is
better — use env with `--private-key` omitted is not supported by Forge; let `submit.sh`
call Forge, which reads nothing from disk secrets):

```bash
# simulation only:
forge script BroadcastMultiClaim.s.sol --rpc-url "$RPC_URL" -vvvv
# broadcast via private RPC:
CONFIRM_BROADCAST=YES forge script BroadcastMultiClaim.s.sol --rpc-url "$PRIVATE_RPC_URL" --broadcast -vvvv
```

`BroadcastMultiClaim.s.sol` calls `vm.envUint("PRIVATE_KEY")` and
`vm.startBroadcast(pk)`; it never writes or logs the key. Without `--broadcast`, Forge
only simulates locally against the RPC and sends no transaction.

## Preflight checks and abort conditions

1. `cast chain-id --rpc-url "$RPC_URL"` must equal 56.
2. `submit.sh` derives `SENDER` from `PRIVATE_KEY` and calls `LotteryNFT.ownerOf(TICKET_ID)`;
   if `owner != SENDER`, it aborts: `not from owner` would revert on-chain.
3. `getClaimStatus(TICKET_ID)` must be `false`; already claimed aborts.
4. Reward must be > 0 and `reward * COPIES <= CAKE.balanceOf(V1)`; otherwise lower `COPIES`.
5. Forge script repeats the implementation-slot check (`== 0x1698...`), issueIndex==499,
   owner check, unclaimed check and balance check; any mismatch reverts in simulation.
6. Expected output in dry-run when caller is the owner: `total CAKE out (wei): 808345923809575200000`,
   gas ~1.48M, V1 balance falls to `9119386525938016964` wei.
7. A non-owner run is expected to abort at preflight (captured in
   `../evidence/broadcast_abort_nonowner.log` with a dummy key).

## Private mempool / ordering

- BSC has no public Flashbots relay; use a BSC private transaction route: **bloXroute
  Protect BSC** (private RPC endpoint from your bloXroute subscription) or a **48Club
  validator private RPC**. Set `PRIVATE_RPC_URL` to that endpoint and send via
  `./submit.sh --broadcast`; never send this claim to a public BSC mempool if the ticket
  is valuable.
- Because `multiClaim` enforces `msg.sender == ownerOf(ticket)`, a copycat cannot call
  `multiClaim` for your ticket; the ordering risk is limited to sandwiching a subsequent
  CAKE->USDT swap if you exit on a DEX. Use private routing or split/limit the swap.

## Exit route / rollback

- Claim tx transfers CAKE directly to the ticket owner; no approval/contract interaction
  is needed before it. If the claim lands, you hold the CAKE regardless of later exit steps.
- Exit: sell CAKE on PancakeSwap V2 CAKE/USDT pair `0xa39af17ce4a8eb807e076805da1e2b8ea7d0755b`
  via router `0x10ED43C718714eb63d5aA57B78B54704E256024E` (0.25% fee; pinned output
  1,189.320142211173791735 USDT for 808.3459238095752 CAKE), then Relay
  `https://api.relay.link/quote` BSC USDT -> Ethereum ETH (quote in
  `../evidence/relay_quote_cake_exit.json`: 0.767213908924283434 ETH for 1,189.32 USDT,
  ~$1,184.14), or a CEX BSC USDT withdrawal as fallback.
- If you are not the ticket owner, do not send funds: there is no public path. Do not buy
  a ticket from an unverified third party without verifying `ownerOf`, `getClaimStatus`,
  and transferring the NFT to your own address first.

## Files

- `BroadcastMultiClaim.s.sol` — guarded Forge script (`vm.startBroadcast`, env key only).
- `submit.sh` / `run.sh` — dry-run default launcher with chain-id/owner/cap guards.
- `unsigned_txs.json` — unsigned calldata templates for claim + optional CAKE exit.
- `foundry.toml`, `remappings.txt`, vendored `lib/forge-std/` (not listed in verdict files).

## Evidence

`../evidence/bsc_pinned_state.json`, `../evidence/forge_live_verify.log`,
`../evidence/broadcast_abort_nonowner.log`, `../evidence/pancake_exit_calc.json`,
`../evidence/relay_quote_cake_exit.json`, `../evidence/calculations.json`.
