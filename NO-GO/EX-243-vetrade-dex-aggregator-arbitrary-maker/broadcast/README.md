# EX-243 — VeTrade DEX Aggregator (VeChain) — NO-GO guarded broadcast package

> **Verdict: NO-GO (`no_go`).** The bugs are real in deployed code, but fresh at
> VeChainThor block **26806432** there is **no live funded approval pair** (1,554
> approval-derived pairs checked; 25 live allowances all have zero holder balance; 0
> pairs with both allowance > 0 and balance > 0). The only live permissionless path is
> the `actionType=2` native-VET sweep of `0xD747`'s own balance: **0.03 VET** wraps to
> **0.02988 BVET** = **$0.0001212 gross**, while gas is **113,190 gas × 1e13 wei/gas =
> 1.1319 VTHO = $0.0004140**, i.e. **net −$0.0002927** before any BVET unwrap/exit or
> bridge. **Do not broadcast unless you explicitly accept a guaranteed loss.**

## Files

- `script/vetrade_execute.py` — read-only preflight + simulation (default `--dry-run`).
  Broadcast path dynamically imports `thor-devkit`, signs with `VECHAIN_PRIVATE_KEY`
  from env only, and POSTs to `/transactions`; guarded by explicit confirmations.
- `run.sh` — dry-run default; broadcast requires `VECHAIN_PRIVATE_KEY`,
  `CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX243`,
  `ACKNOWLEDGE_NO_GO=YES_I_ACCEPT_NEGATIVE_NET`.
- `submit.sh` — wrapper calling `run.sh --broadcast`.
- `unsigned_tx.json` — unsigned VeChainThor clause skeleton (chainTag 74, blockRef from
  pin 26806432, gas 300,000, actionType=2 calldata with recipient placeholder 0x1111…).
- `../evidence/broadcast_dryrun.log` — tested dry-run output.

## Live addresses (pinned block 26806432, hash 0x019908a0e3e32814a786152d7994caa22a53e84de5cb912808cff7aee42de53d)

- VeAggregate2 proxy (vulnerable): `0xd747aa9ba03dd778f1452e45d0fbe3a682b644cd`
  (runtime 855 B, EIP-1967 implementation
  `0x1dd94c27177ebc829607f737648c9708104519a0`, impl code 24,550 B, unverified).
- Fee recipient: `0x036f14da4caab7de1b55548abacfa162a231dfb7`.
- BVET (output wrapper): `0xf9b02b47694fd635a413f16dc7b38af06cc16fe5`.
- Token symbols referenced in dossier: VVET `0x45429a2255e7248e57fce99e7239aed3f84b7a53`,
  B3TR `0x5ef79995fe8a89e0812330e4378eb2660cede699`.
- Explorer: https://explore.vechain.org/accounts/0xd747aa9ba03dd778f1452e45d0fbe3a682b644cd

## Environment variables (names only; never commit values)

```
RECIPIENT              # required receiving address
VECHAIN_RPC_URL        # optional; default https://mainnet.vechain.org (public, no key)
VECHAIN_PRIVATE_KEY    # broadcast only; read from env by script; never printed
CONFIRM_BROADCAST      # must be YES_I_UNDERSTAND_EX243
ACKNOWLEDGE_NO_GO      # must be YES_I_ACCEPT_NEGATIVE_NET
THOR_DEVKIT_PATH       # optional; default /tmp/opencode/pylib after `pip install --target`
```

## Exact commands (from this `broadcast/` directory)

```bash
# Dry-run (no key, no signing, no broadcast)
RECIPIENT="0xYourAddress" ./run.sh --dry-run

# Optional dependency only for broadcast (never run for a NO-GO)
pip install --target /tmp/opencode/pylib thor-devkit

# Broadcast (NOT RECOMMENDED: guaranteed negative net)
export VECHAIN_PRIVATE_KEY="<your-key>"
export CONFIRM_BROADCAST="YES_I_UNDERSTAND_EX243"
export ACKNOWLEDGE_NO_GO="YES_I_ACCEPT_NEGATIVE_NET"
RECIPIENT="0xYourAddress" ./submit.sh
```

Expected dry-run output:
`EX-243 preflight revision=... contract=0xd747... impl=0x1dd94c... d747_vet_wei=30000000000000000 ...`
`simulation reverted=false gasUsed=113190 attacker_bvet_out_wei=29880000000000000 ...`
`DRY-RUN complete; no transaction signed or broadcast.`

## Preflight / abort conditions

1. `RECIPIENT` missing or invalid -> abort.
2. EIP-1967 implementation slot != `0x1dd94c...` -> abort.
3. Native balance of `0xD747` == 0 (already swept) -> abort.
4. Simulation `reverted=true` -> abort.
5. Broadcast requires all three env confirmations and a 32-byte hex private key; any
   failure aborts before signing. Key is never printed or persisted.
6. Any revert loses only gas (~1.13 VTHO / $0.000414). Do not retry blindly.

## Private mempool / ordering

VeChainThor has no public pending-transaction mempool like Ethereum; transactions are
routed to block producers/validators and included deterministically by block. There is
no Flashbots Protect/MEV Blocker endpoint for VeChain. Mitigation: single atomic clause,
pre-simulate against `/accounts/*`, submit directly to a trusted validator/RPC, do not
publicize calldata. Copycat risk is low due no public mempool, but the actionType=2 call
is visible on-chain once included; residual balance is 0.03 VET only (worst loss gas).

## Rollback / exit plan

The call either wraps the current 0.03 VET into 0.02988 BVET paid to `RECIPIENT` or
reverts leaving state unchanged. To realize value: unwrap BVET to VET (or swap on
VeTrade) and bridge/sell; all fixed costs and destination gas exceed the $0.000121
gross several times over. If spread across multiple clauses, keep it one clause only.
