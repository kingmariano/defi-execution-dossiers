# EX-170 Musical Chairs — stale `stakeAmount` over-refund (Arbitrum One, chain id 42161)

**Verdict: NO-GO · Category: `no_go` · Expected net now (user wallet): $0 · Max theoretical ($2.26) if the registered depositor key is controlled**

This is a complete, guarded, audit-reproducible broadcast package for a **NO-GO** finding. Do **not** sign or broadcast unless you are the registered depositor `0xFb08b0319953ECD7Ab209476F0222fcd34F3AFca` (game 115) and you explicitly acknowledge the NO-GO verdict.

## What the package does

`requestRefund(115)` on the Musical Chairs proxy pays the current global `stakeAmount` (`0.0022 ETH`) to the caller, while the depositor historically paid `0.0007 ETH` (game 115). Over-refund = `0.0015 ETH` (~$2.32 gross, ~$2.26 net after bridge/gas at fresh state). The call is **actor-gated**: `requestRefund` requires `depositedPlayers[msg.sender] == true`; any address other than the registered depositor reverts with `NoDepositFoundForRefund()` (`0xbb8a5fa2`). The depositor's live balance at fresh pin is only `304,773,000,000 wei`; conservative forge max-fee gas estimate is `4,691,646,187,866 wei` (115,866 gas at 0.040492001 gwei), so even that address needs ~`4.387e12 wei` top-up (send ≥`0.000006 ETH`) before it can broadcast.

## Files

| File | Purpose |
|---|---|
| `script/RequestRefund.s.sol` | Foundry script; preflight reads + sender gate; simulation uses local `vm.deal` only; broadcast reads `PRIVATE_KEY` from env. |
| `run.sh` | Default `--dry-run` (simulation, drops `PRIVATE_KEY`); `--broadcast` requires explicit env confirmations. |
| `submit.sh` | Guarded broadcast wrapper (`CONFIRM_BROADCAST=YES`, `ALLOW_NOGO_BROADCAST=YES`, `PRIVATE_KEY` from env). |
| `unsigned_tx_template.json` | Unsigned tx template for `requestRefund(115)` (fill nonce/fees from live RPC). |
| `foundry.toml` | Foundry config (solc 0.8.24, via_ir, vendored `lib/forge-std`). |

## Addresses (Arbitrum One, 42161)

- Proxy: `0xEDA164585a5FF8c53c48907bD102A1B593bd17eF`
- Implementation (EIP-1967 slot): `0xf19893332d51481733de86363b0e9e9070a2a55b` (`MusicalChairsGameV5`)
- Registered depositor: `0xFb08b0319953ECD7Ab209476F0222fcd34F3AFca`
- Game id: `115` (state Cancelled=2, depositCount 1, endedAt 1776025191)
- Expected payout: `2200000000000000 wei` (0.0022 ETH); historical deposit `700000000000000 wei` (0.0007 ETH)
- Contract balance at fresh pin: `5379833333333336 wei` (0.005379833333333336 ETH)
- Explorer: `https://arbiscan.io/address/0xEDA164585a5FF8c53c48907bD102A1B593bd17eF`

## Environment variables (names only; never put key values in files)

- `RPC_URL` — Arbitrum One RPC endpoint (required). Use an env name/endpoint without embedding an API key in files.
- `PRIVATE_KEY` — only for `--broadcast`; must be the depositor key (`vm.addr(PRIVATE_KEY) == 0xFb08...`). Keep it in the environment only; never echo it or put it on disk.
- `CONFIRM_BROADCAST=YES` and `ALLOW_NOGO_BROADCAST=YES` — both required for broadcast because this is a NO-GO package.
- `SENDER` — optional dry-run impersonation address (defaults to the depositor); dry-run explicitly unsets `PRIVATE_KEY`.

## Commands

### 1. Dry-run simulation (default; safe; no signing)

```bash
cd broadcast
RPC_URL="<arbitrum-one-rpc-endpoint>" ./run.sh --dry-run
```

Expected output (state at fresh pin; state was unchanged at pin 536405237):

```
chainid 42161
sender 0xFb08b0319953ECD7Ab209476F0222fcd34F3AFca
sender live balance (wei) 304773000000
stakeAmount (wei) 2200000000000000
game state 2
depositCount 1
contract balance (wei) 5379833333333336
over-refund gross (wei) 1500000000000000
requestRefund(115) simulated/broadcast complete
expected refund (wei) 2200000000000000
net over-refund above 0.0007 ETH deposit (wei) 1500000000000000
```

The dry-run locally calls `vm.deal(sender, 0.01 ether)` **only because** the live depositor balance (`304,773,000,000 wei`) is below the ~`1.79e12 wei` gas estimate; that simulation funding never touches chain state.

### 2. Guard abort check

```bash
RPC_URL="<arbitrum-one-rpc-endpoint>" ./run.sh --broadcast
# ABORT: VERDICT IS NO-GO ... ; ABORT: broadcast requires CONFIRM_BROADCAST=YES
```

### 3. Guarded broadcast (only if you are the depositor and accept NO-GO)

```bash
cd broadcast
export CONFIRM_BROADCAST=YES
export ALLOW_NOGO_BROADCAST=YES
# keep PRIVATE_KEY only in the environment; do not echo it
RPC_URL="<private-arbitrum-rpc-or-sequencer>" PRIVATE_KEY="<from-env-only>" ./run.sh --broadcast
# or:
RPC_URL="<private-arbitrum-rpc-or-sequencer>" PRIVATE_KEY="<from-env-only>" ./submit.sh
```

Expected on-chain effect: `requestRefund(115)` transfers `2,200,000,000,000,000 wei` from the proxy to `0xFb08...`; `getPlayerDepositStatus(115, 0xFb08...)` becomes false, `refundClaimed(115, 0xFb08...)` becomes true, `game.depositCount` becomes 0; contract balance decreases by `0.0022 ETH`.

## Preflight / abort conditions

- `block.chainid == 42161` required.
- Sender must equal `0xFb08b0319953ECD7Ab209476F0222fcd34F3AFca`; any other sender aborts.
- Broadcast also requires `sender.balance >= 0.000006 ether`; the live depositor balance is `304,773,000,000 wei` (~`0.000000305 ETH`), so send at least ~`0.000006 ETH` (covers the conservative 115,780 gas × 0.040316001 gwei max-fee estimate `4.692e12 wei` with buffer). Without top-up the broadcast will fail network balance checks.
- `stakeAmount()` must equal `0.0022 ETH`; game 115 must be Cancelled/Failed, `depositCount == 1`, deposited=true, refundClaimed=false, and proxy balance ≥ `0.0022 ETH`. Any change aborts.
- If another claimant or owner action drains the proxy first (proxy balance is already below nominal unclaimed liabilities; see evidence), the call reverts `ETHRefundFailed()` and no state changes.

## Private mempool / ordering route

Arbitrum One has **no public mempool**; transactions are ordered by the centralized Arb1 sequencer (FIFO). No Flashbots/MEV Blocker relay exists for Arbitrum. Options:

- Submit through a private/own Arbitrum RPC or bloXroute Protect (if subscribed) by pointing `RPC_URL` at the private endpoint (`forge script ... --rpc-url "$RPC_URL" --broadcast`).
- Or locally sign the raw tx (from `unsigned_tx_template.json` filled with live nonce/fees) and publish directly to the sequencer endpoint:
  ```bash
  cast publish --rpc-url https://arb1-sequencer.arbitrum.io/rpc "$SIGNED_TX"
  ```
  (raw tx signed locally by the depositor key; never paste the private key into a file).
- Standard Arb1 RPC submission also goes to the sequencer, not a public mempool. Because the call is actor-gated to a single depositor address, MEV/ordering competition is not an issue; only the depositor can execute it.

## Rollback / exit plan

Single transaction; no approvals, no contract deployment, no token swaps. If it reverts, the only loss is gas (~$0.0078) and any gas top-up; no state change. If successful, the refund is native ETH in the depositor's wallet; to repatriate to Ethereum use Across V3 SpokePool `0xe35e9842fceaCA96570B734083f4a58e8F7C5f2A` → Ethereum SpokePool `0x5c7BCd6E7De5423a257D81B442095A1a6ced35C5` (fresh quote: 0.0022 ETH → ~0.002186 ETH after ~0.0000143 ETH fee, ~6 s), or keep ETH on Arbitrum. There is no partial-success state: either the refund + accounting update succeeds atomically or the tx reverts.

## Evidence

See `../REPORT.md` and `../evidence/` (live state pin 536405237, fork test, flashloan evidence, bridge quotes, calculations, dossier reconciliation).
