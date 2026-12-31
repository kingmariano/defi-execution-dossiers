# EX-92 — ZoomSwap Lottery `multiClaim` duplicate-ticket drain — guarded broadcast package

**Verdict: NO-GO (`no_go`) — do not broadcast blindly.**

The duplicate-claim bug is live at the pinned block, but it is **not permissionless**: every
`multiClaim` entry requires `msg.sender == lotteryNFT.ownerOf(ticketId)`. At fresh pin
block **55811633** (2026-12-24T20:35:57Z) the 119 unclaimed winning tickets are held by
**39 EOAs** (0 contracts); no winning ticket is approved (`getApproved == 0` for all 119);
`drawed()==1` / `issueIndex()==113` makes `buy`/`multiBuy` revert for everyone; and
`multiClaim`/`claimReward` from any other address revert `not from owner`. This package is
provided so the path is auditable and can be executed **only if you are already one of those
ticket owners** (or a holder transfers a winning ticket to you). It is not a public exploit.

The live value is also much smaller than the dossier: DEX exit for the whole lottery ZM
balance (17,670.029868639837521 ZM) is 5,080.8881 WIOTX (0.30% ZoomSwap ZM/WIOTX pair),
≈ **$13.73** gross at IOTX $0.002702; after the conservative 500-IOTX ioTube outbound fee
($1.35), destination ETH gas (~$0.16) and claim gas (0.851 IOTX ≈ $0.0023), max net is
≈ **$12.20**. The dossier's $27.56 used a stale $0.0015635 ZM price (live $0.0007832).

## Pinned state / addresses (IoTeX mainnet, chain id 4689)

- Pinned block: **55811633** (`0x80dfe911aa9cadade5a55218a89167aaeb14d6bad2280a4d455a81631252299a`,
  timestamp 1798144557 / 2026-12-24T20:35:57Z). State re-read identical at 55810774, 55810915,
  55811596 and 55811671.
- Lottery proxy `0x743eAE3D00CA22d62276D245689f8a11257265a7` (2141 B,
  keccak `0xfc1ea81db44e2de921b958dc92da921a18968ff3f3465bd475fb86dd1af03986`)
- EIP-1967 implementation `0xa68d79fa5a3eb754e037cb70d39a082fdda080bc` (13545 B,
  keccak `0x4fa157161adf06c9369344d26d6144a02daa19d52b9b0d3a435c7eb727ee2712`)
- Ticket NFT `0x68F4a9DC347a4325f15de0827591490AdD811b9a` (totalSupply 3658)
- ZM reward token `0xf87aED04889a1dd0159d9C22B0D57b345Ab16dDD` (18 decimals)
- Lottery ZM balance: wei `17670029868639837598721` = **17,670.029868639837521 ZM**; `issueIndex=113`, `drawed=true`, `drawingPhase=false`.
- Example ticket 527: owner `0xe8D5cD1758dA2ee26FbD7b4806d03bF06e8837DE`, `claimInfo=false`,
  reward `440,708,333,331,570,500,000` wei = 440.7083333315705 ZM; `k=40` works,
  `k=41` reverts `ERC20: transfer amount exceeds balance`.

Explorer: https://iotexscan.io/address/0x743eAE3D00CA22d62276D245689f8a11257265a7

## Env vars (names only; never commit values or paste keys into commands)

| Env | Purpose |
|---|---|
| `PRIVATE_KEY` | 0x-prefixed 32-byte key of the **current ticket owner** (read by Forge `vm.envUint`) |
| `RPC_URL` | IoTeX mainnet RPC (chain id must be 4689), e.g. `https://babel-api.mainnet.iotex.io` |
| `TICKET_ID` | Winning ticket id; default `527` |
| `COPIES` | Array length / duplicate count; default `40` (drain for ticket 527); `1` = safe single claim |
| `PRIVATE_RPC_URL` | Optional private node/RPC for broadcast; no public IoTeX MEV relay is known |
| `IOTEX_NO_PRIVATE_RELAY_ACK` | Must be `YES` to broadcast via public `RPC_URL` when no `PRIVATE_RPC_URL` |
| `CONFIRM_BROADCAST` | Must be exactly `YES` for `./submit.sh --broadcast` |

## Exact commands

```bash
cd execution-campaign/reports/EX-92-zoomswap-lottery-multiclaim-duplicate/broadcast
set -a; . ../../../../.env; set +a
export RPC_URL="${IOTEX_RPC_URL:?set IoTeX mainnet RPC URL (chain id 4689)}"
export PRIVATE_KEY="${PRIVATE_KEY:?ticket owner key in env only}"
export TICKET_ID=527
export COPIES=40            # or 1 for a safe single claim

# 1) DRY-RUN (default; simulation only, never broadcasts)
./submit.sh --dry-run

# 2) Broadcast only after reviewing the dry run and confirming you own the ticket
export CONFIRM_BROADCAST=YES
export IOTEX_NO_PRIVATE_RELAY_ACK=YES   # or export PRIVATE_RPC_URL=<your private IoTeX RPC>
./submit.sh --broadcast
```

Direct Forge equivalent (guards live in `submit.sh`):

```bash
DRY_RUN=1 forge script BroadcastMultiClaim.s.sol --rpc-url "$RPC_URL" -vvvv
# broadcast (only through configured private/approved RPC):
CONFIRM_BROADCAST=YES forge script BroadcastMultiClaim.s.sol --rpc-url "$RPC_URL" --broadcast -vvvv
```

## Preflight checks and abort conditions

1. `cast chain-id --rpc-url "$RPC_URL"` must equal `4689`; wrong chain aborts.
2. `PRIVATE_KEY` and `RPC_URL` must be in env; script never prints keys.
3. EIP-1967 slot `0x3608...` must still point at `0xa68d79fa...`; any upgrade aborts.
4. `lotteryNFT.ownerOf(TICKET_ID)` must equal the signer; otherwise aborts
   (`not from owner` is the contract's own revert).
5. `lotteryNFT.claimInfo(TICKET_ID)` must be `false`; already-claimed tickets abort.
6. `getRewardView(TICKET_ID)` must be `> 0`; `COPIES` in 1..1000; `reward * COPIES` must be
   ≤ `ZM.balanceOf(lottery)`; otherwise abort (`ERC20: transfer amount exceeds balance`).
7. Shell preflight repeats owner/claim/reward/balance checks before invoking Forge.
8. At current state a normal wallet aborts at step 4. Expected dry-run output for a non-owner:
   `ABORT: caller 0x... is not owner 0xe8d5cd... of ticket 527 (multiClaim reverts 'not from owner')`
   (recorded in `../evidence/preflight_abort.log`). A real owner dry-run logs reward/total and
   simulates `multiClaim(ids)` successfully; `COPIES=1` performs only the normal single claim.

## Private mempool / ordering / copycats

IoTeX has no known Flashbots/MEV-Protect relay or builder bundle endpoint; it is Roll-DPoS with
~2.5 s blocks and a public transaction pool. The call is a single atomic transaction. A copycat
cannot steal the claim because `multiClaim` checks `msg.sender == ownerOf(ticket)` for every
entry; only the ticket owner can call. If you hold the ticket, front-running your claim is
impossible. Submit through your own/private RPC if available; otherwise `RPC_URL` with
`IOTEX_NO_PRIVATE_RELAY_ACK=YES` is required by `submit.sh`.

## Rollback / exit plan

- `multiClaim` is atomic: either all `k * reward` ZM transfers to the owner or the tx reverts
  with no state change (only gas lost). There is no approval/allowance to revoke and no
  intermediate state.
- If you intended `COPIES=1`, the ticket's `claimInfo` flips once and tickets cannot be
  re-claimed; if you want the duplicate payout you must set `COPIES>1` and fit within the
  lottery ZM balance (max 40 for ticket 527 at pin).
- After claiming: approve ZM to ZoomSwap Router `0x147cdae2bf7e809b9789ad0765899c06b361c5ce`
  and swap ZM → WIOTX on pair `0x3396d2ec0dd33e6a86bd201208aec8415b0b2991` (0.30% fee); unwrap
  WIOTX → native IOTX; bridge via ioTube (`bridge.iotex.io`) or a CEX to ETH. At the pinned
  17,670.03 ZM max, swap returns 5,080.8881 WIOTX; conservative bridge fee 500 IOTX + destination
  ETH gas leaves ~$12.20 net. Bridge risk is material (reported Feb-2026 ioTube Ethereum-side
  exploit); for such a small amount consider selling/bridging via a CEX or leaving on IoTeX.
- Never bridge the entire balance without leaving gas; destination ETH unlock costs ~422,525
  gas and the ioTube fee is dynamic.
