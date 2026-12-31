# EX-159 — Nexter / Bhavish — Polygon — NO-GO broadcast package

> **Verdict: NO-GO (category `no_go`).** Bug is live at pinned Polygon block **99624300**
> (2026-12-24T19:53:03Z): `BhavishBalancerVault 0x8BA5…E161`, codehash
> `0x42ddc99ca952606af7e494b0f2fe1033b15fb219f855f2a44bb126321046a23e` (13,555 B), A =
> 109.815303118527421585 POL, D = 3.258822708961150279 POL, shares
> 25,336,084.807757960464619840e18. Optimized one-shot extraction (deposit
> `floor(D^2/(A-2D)) = 102,808,966,677,844,410` wei = 0.102809 POL, then next-block withdraw)
> yields **3,258,496,826,690,254,143 wei = 3.258496826690254143 POL** net of the 0.01%
> performance fee = **$0.1825 gross** at POL $0.056021. On-chain net after gas + swap is
> **~$0.1761**, far below the $5 threshold; ETH-treasury repatriation fixed minimums exceed
> the whole profit. **Do not broadcast unless you intentionally accept the sub-$5 NO-GO.**

## Addresses (Polygon PoS, chain ID 137)

| Role | Address |
|---|---|
| BhavishBalancerVault (target) | `0x8BA54959441124C315843057cA415DA0C815E161` |
| bhavishAdmin | `0x9728f7772f95a7346c22C831Ff6bAC565662d8dA` |
| bhavishSDK | `0x4e60a426ea122cb35c35fbda9f5f732995b9e226` |
| protector | `0x15da7ded81cbffefb27af4098bbedae65afc3201` |
| native gas token | POL (18 decimals) |

Explorer: https://polygonscan.com/address/0x8BA54959441124C315843057cA415DA0C815E161

## Files

- `script/EX159Attack.s.sol` — Foundry script; `OPERATION=deposit|withdraw`; reads
  `PRIVATE_KEY` only from env; `DRY_RUN=1` default emits `Plan` and returns without broadcast.
- `run.sh` — preflight (chain 137, codehash, A>2D, paused=false, lockPeriod=0, lossyWrapper=0),
  dry-run default, broadcast gates (`CONFIRM_BROADCAST`, `ACKNOWLEDGE_NO_GO`, key, balance).
- `submit.sh` — wrapper delegating to `run.sh --broadcast`.
- `foundry.toml`, `unsigned_txs.json`, `calldata.txt`.

## Environment variables (names only)

```
RPC_URL                  # Polygon mainnet RPC (chain id 137)
BROADCAST_RPC_URL        # optional; private/own node preferred; defaults to RPC_URL
PRIVATE_KEY              # broadcast only; never dry-run; never commit/paste
OPERATION                # deposit | withdraw (default deposit)
DEPOSIT_WEI              # default 102808966677844410 (optimized max)
CONFIRM_BROADCAST        # must equal YES_I_UNDERSTAND_EX159_NO_GO
ACKNOWLEDGE_NO_GO        # must equal YES_I_UNDERSTAND_SUB5_USD_SHARE_DESYNC
```

## Exact commands

```bash
# Dry-run (default; no broadcast; no key required)
export RPC_URL="https://polygon.drpc.org"
./run.sh --dry-run

# Broadcast — NOT RECOMMENDED / NO-GO. Requires both acknowledgement variables:
export PRIVATE_KEY="<key-from-env>"
export CONFIRM_BROADCAST="YES_I_UNDERSTAND_EX159_NO_GO"
export ACKNOWLEDGE_NO_GO="YES_I_UNDERSTAND_SUB5_USD_SHARE_DESYNC"
OPERATION=deposit ./run.sh --broadcast
# wait >= 1 block (timestamp strictly greater), then:
OPERATION=withdraw ./run.sh --broadcast
```

Expected dry-run output: deterministic values above, codehash match, A>2D true,
`DRY_RUN complete` / `DRY-RUN complete. No transaction broadcast.`

## Preflight / abort conditions

1. `RPC_URL` missing or chain id ≠ 137.
2. Vault codehash ≠ `0x42ddc9…6a23e` (upgraded/changed).
3. `A <= 2D`, `D == 0`, paused, `lockPeriod != 0`, or `lossyWrapper != 0`.
4. Broadcast: missing `PRIVATE_KEY`, wrong `CONFIRM_BROADCAST`/`ACKNOWLEDGE_NO_GO`,
   deposit sender balance < `DEPOSIT_WEI + 0.01 POL`, or withdraw sender shares == 0.
5. Withdraw same block as deposit reverts: `userLastDepositTime + 0 < block.timestamp`
   requires a strictly later timestamp; wait at least one block.

## Private mempool / ordering

Polygon PoS (Bor/Heimdall EVM) has a public validator mempool; no canonical private
mempool/Flashbots equivalent. Submit via a private relay/own node if available; keep
deposit and withdraw in separate blocks; copycats cannot withdraw your shares because
`withdraw` enforces `msg.sender == _user` for EOAs (contracts rejected because
`lossyWrapper == address(0)`). Worst-case competitor races only the short-window share
price after your deposit? Your shares are tracked to your EOA, so no direct theft; the
only race is an admin calling `performClaim`/changing D, which preflight detects.

## Rollback / exit plan

After deposit, if withdraw reverts wait one block; if admin changes `paused`/`lockPeriod`/
`totalDeposit`, recompute `X = floor(D^2/(A-2D))` before any further action. Shares are
non-transferable internal balances; exiting requires `withdraw` from the same EOA after
the timestamp gate. No protocol-level rollback. Post-extraction, swapPOL→USDC on the
deep Uniswap V3 WPOL/USDC pool (~$932.6k liquidity) or QuickSwap; repatriation to Ethereum
via Across Polygon SpokePool `0x9295ee1d8C5b022Be115A2AD3c30C72E34e7F096` has fixed minimums
that exceed this profit.
