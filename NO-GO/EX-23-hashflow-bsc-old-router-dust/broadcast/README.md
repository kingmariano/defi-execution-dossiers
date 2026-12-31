# EX-23 broadcast package — Hashflow deprecated V0 router residual dust (BSC)

**Verdict: NO-GO** (`no_go`). The path is live and works, but on-chain net is only
~$0.085 and the ETH→BSC→ETH route costs ~$0.49+ round-trip; do not broadcast from the
Ethereum treasury. The package is complete and guarded so the user can still execute
dust if they explicitly acknowledge the NO-GO.

## What this package does

1. Deploys `BscDrainer` (helper whose `fallback()` returns `uint256(1)` for the old
   router's `tradeLz` callback).
2. Calls the deprecated Hashflow V0 router `0x375E05F6e12028e933ce598Ad1BEd7f1194aB071`
   with selector `0x0031b016` for each of the three still-funded BUSD/USDT approvals.
3. Sweeps drained BUSD and USDT from the helper to the attacker EOA.

No owner role, signature, whitelist, capital or flash loan is required — only BNB gas.

## Addresses (BSC, chain id 56)

| Role | Address |
|---|---|
| Deprecated V0 router (12,580 bytes) | `0x375E05F6e12028e933ce598Ad1BEd7f1194aB071` |
| Router runtime code hash | `0xd9d407ddf87ae49e0d15c57a670819c37c08ecfa9f6e50607fcf0cfed088d9a6` |
| BUSD (BSC) | `0xe9e7CEA3DedcA5984780Bafc599bD69ADd087D56` |
| USDT (BSC) | `0x55d398326f99059fF775485246999027B3197955` |
| Victim 1 (BUSD) | `0xCaA6FC52ef7B8Ad621823c4188c676974AfeC5CB` |
| Victim 2 (USDT) | `0xC670D73B27537F2aa8Ad823D413A7BA7E8015C38` |
| Victim 3 (BUSD) | `0x061F7BFeA41bF6c4Db938f090Be9354901C704FD` |
| Callback selector returned by helper | `0x2068dd30` (`tradeLz`) — handled by `fallback()` |
| Router selector | `0x0031b016` |

Explorer: `https://bscscan.com/address/0x375E05F6e12028e933ce598Ad1BEd7f1194aB071`

## Files

- `script/Drain.s.sol` — Foundry script (`vm.startBroadcast` in broadcast mode, prank +
  fork simulation in dry-run mode).
- `submit.sh` — preflight + dry-run default + chain-id check + confirmation gates.
- `unsigned_tx.json` — unsigned deployment bytecode and ABI/call templates (no keys).
- `foundry.toml` — Foundry config. `lib/forge-std` is vendored (not an authored file).
- `../evidence/` — raw pinned RPC reads, fork logs, negative control, economics,
  bridge quotes and sibling-chain code hashes.

## Env vars (names only; never put keys in commands or files)

| Variable | Required | Purpose |
|---|---|---|
| `RPC_URL` | yes | BSC RPC URL, chain id **56**. If sourced from repo `.env` and it points to mainnet, the chain-id check aborts. |
| `PRIVATE_KEY` | broadcast only | Attacker EOA private key, read inside Foundry via `vm.envUint`. Not needed for dry-run. |
| `ATTACKER_ADDRESS` | dry-run only | Optional simulated sender; default `0xC0FFEE`. |
| `PRIVATE_RPC_URL` | recommended for broadcast | bloXroute BSC protected/private RPC endpoint. If unset, the script warns and uses `RPC_URL` (public mempool). |
| `CONFIRM_BROADCAST` | broadcast only | Must be `YES`. |
| `ACKNOWLEDGE_DUST_NO_GO` | broadcast only | Must be `YES`; explicit acknowledgement of the NO-GO verdict and sub-$5 dust. |

## Exact commands

Dry-run (default, **no transaction is sent**):

```bash
cd execution-campaign/reports/EX-23-hashflow-bsc-old-router-dust/broadcast
RPC_URL="<BSC_RPC_URL>" ./submit.sh
```

Optionally pin a fork block by adding `--fork-block-number <BLOCK>` to the `forge script`
line in `submit.sh` (evidence used `140739112`).

Broadcast (only after reading the NO-GO report; sends real BSC transactions):

```bash
cd execution-campaign/reports/EX-23-hashflow-bsc-old-router-dust/broadcast
RPC_URL="<BSC_RPC_URL>" \
PRIVATE_KEY="${PRIVATE_KEY}" \
CONFIRM_BROADCAST=YES \
ACKNOWLEDGE_DUST_NO_GO=YES \
./submit.sh --broadcast
```

Private-mempool/private submission on BSC:

```bash
# Same command with a private RPC endpoint set (bloXroute BSC Protect or a BSC
# validator/48Club private endpoint). Foundry submits through that endpoint only.
PRIVATE_RPC_URL="<BSC_PRIVATE_RPC_URL>" \
RPC_URL="<BSC_RPC_URL>" PRIVATE_KEY="${PRIVATE_KEY}" \
CONFIRM_BROADCAST=YES ACKNOWLEDGE_DUST_NO_GO=YES \
./submit.sh --broadcast
```

BSC has a public mempool. Recommended private routes are **bloXroute BSC private
transactions / Protect** and the **48Club** BSC validator private transaction endpoint;
put the provider URL in `PRIVATE_RPC_URL` (no key-bearing URL is written into this repo).
If no private route is available, the transaction is a copycat target: a searcher seeing
the pending `0x0031b016` payload can substitute their own helper recipient and pay higher
gas. At ~$0.09 gross the expected MEV loss is negligible, but the private route is still
the correct submission path.

## Expected output

Preflight prints chain id, block, gas price, gross raw amounts and either aborts or
prints:

```
PREFLIGHT OK chain=56 block=<n> gasPrice=<wei>
gross_raw BUSD=78559730484853209 USDT=21812066293846564
DRY-RUN mode (no --broadcast). Simulating on fork; no tx will be sent.
```

The fork simulation ends with:

```
helper 0x<deployed helper>
expected BUSD wei 78559730484853209
received BUSD wei 78559730484853209
expected USDT wei 21812066293846564
received USDT wei 21812066293846564
```

Expected on-chain result at pinned state: +78,559,730,484,853,209 wei BUSD
(0.078559730484853209 BUSD) and +21,812,066,293,846,564 wei USDT
(0.021812066293846564 USDT), gross $0.100274; gas ~674,778–753,436 gas at
0.05 gwei = $0.0148–$0.0166; on-chain net ~$0.0837–$0.0854. All-in from the Ethereum
treasury is negative (~-$0.45; bridge quote round-trip alone ~$0.49) and the BSC→ETH
deBridge quote for 0.1 USDT/BUSD rejects the amount as too small to cover taker costs.

## Abort conditions (all enforced)

- `RPC_URL` unset or chain id ≠ 56.
- Router code hash ≠ `0xd9d407…d9a6` or code length ≠ 12,580.
- Any of the three victim balances is zero or allowance < balance (state changed /
  already drained / revoked).
- Gas price > 250,000,000 wei (0.25 gwei) — measured net turns uneconomic around
  0.3 gwei; the guard leaves margin.
- `--broadcast` without `CONFIRM_BROADCAST=YES` or without `ACKNOWLEDGE_DUST_NO_GO=YES`.
- `PRIVATE_KEY` unset in broadcast mode.
- Script assertions: router returns false, or received amounts differ from expected.

## Rollback / failure handling

- Dry-run and preflight are read-only.
- Each drain/sweep is independently simulated; if a drain reverts, no tokens move.
- If deployment succeeds but a later call fails, the helper holds only the tokens
  already drained; rerun only the remaining `drain`/`sweep` calls for that helper address
  (no assets are lost, only gas; helper has no owner restriction, so anyone could sweep
  if left funded — sweep immediately in the same script run).
- Never leave drained tokens in the helper.

## Funding / repatriation (summary; details in REPORT.md §2)

- **ETH → BSC gas token:** bridge native/USDC via deBridge DLN (BSC chain id 56) or
  swap to BNB on BSC; live deBridge quote: 1 USDC ETH→BSC yields 0.717391 USDC
  (~$0.283 fee, ~3 s), 1 USDC BSC→ETH yields 0.793850 USDC (~$0.206 fee, ~12 s).
  Fallbacks: CEX withdrawal (KYC; withdrawal fee/min usually >$0.10), Stargate/cBridge
  (BSC) if liquidity available.
- **Profit → ETH:** BUSD/USDT are not the optimal bridge asset at $0.10; swap to USDC
  on PancakeSwap (adds BSC gas ~$0.02–0.05) then bridge via deBridge DLN. At 0.1
  USDT/BUSD the deBridge quote rejects as below taker operating cost; accumulating
  >~$0.2–$0.5 is required, which exceeds the entire $0.10 gross.
- No flash loan, no private key in any file, read-only verification only.
