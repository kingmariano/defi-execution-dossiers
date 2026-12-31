# EX-325 Racoon.Bet predictable on-chain RNG — guarded package

**Status: NO-GO at live state (2026-12-30).** The live Reserve has only
**$2.185989** of realizable liquid value (100.086916 OSMO at $0.0218316/OSMO plus
~$0.00093 of dust IBC tokens); its 52,071,508.126532 GRAC has **zero observable exit**
(no Osmosis DEX pool, price-querier pool id 0, IBC origin Migaloo endpoints dead).
Any selective-revert drain is capped far below the $5 GO threshold, and cross-chain
funding/repatriation costs exceed the gross amount. Additionally, the dossier's
`poc_contract` is not functional as written: it queries `get_job` in the same-block
reply, which the deployed game wasm returns with `game_output: null` (see
`evidence/dossier_vm_harness_output.txt`), so `amount_won==0` and it always reverts.

## Addresses (Osmosis `osmosis-1`, live code IDs)

| Role | Address | Code ID |
|---|---|---|
| Router `rb-r` | `osmo1j5fk4rqda4476jsj0z3tcjrzjpcakk9j00jrtjqdv3cwwkclamaqeck7se` | 809 |
| Reserve `rb-r` | `osmo1gj90qp4yk75n45e4g86fvy3yfs9lwew6dvgx2mmfhsrkj7uyxv4qsveen3` | 802 |
| Snapshot `rb-ss` | `osmo1zcj8wvs4aw5r7khpnrjc7vw4wfysjrcatlgxy4fpl7cjdnsukzrswvxtqw` | 803 |
| Price querier `rb-pq` | `osmo1ar4tuancmkserdmv6a2mptjtge4zmqgpgwy2m733pfkyqm7m3pys2dhmxr` | 804 |
| Coin-flip game `rb-g` | `osmo1s6ktn5asdxevnysv9aax7m9hx5lkqj5qk8jgppgg65tyq78ppyfqqd0dn5` | 801 |

## Files

- `osmosis_guard.py` — read-only preflight (live reserve valuation), Osmosis REST tx
  simulator, and guarded broadcast path using `cosmpy`. Reads `OSMOSIS_MNEMONIC` only in
  broadcast mode from env; never prints it.
- `run.sh` — dry-run preflight + simulation (no key, no signing, no broadcast).
- `submit.sh` — broadcasts a direct `router.play` only if `CONFIRM_BROADCAST=YES`,
  `OSMOSIS_MNEMONIC` is set, and `ALLOW_NO_GO_OVERRIDE=YES`; otherwise aborts.
- `tx_play_unsigned_example.json` — unsigned Cosmos tx template for auditability.

## Exact dry-run commands

```bash
cd execution-campaign/reports/EX-325-racoon.bet-predictable-rng/broadcast
export OSMOSIS_LCD_URL="https://osmosis-rest.publicnode.com"
./run.sh
```

Expected output includes:
- `total_realizable_usd` ≈ `2.185989`, `shortfall_to_5_usd` ≈ `2.814011`
- `grac_realizable_usd`: `0.0`, `price_querier_grac_pool_id`: `0`
- `ECONOMIC_GUARD: realizable reserve $2.185989 < $5 (shortfall $2.814011); NO-GO.`
- Simulation of `router.play` succeeds (gas ~1.69M) and shows the call chain
  router → game → Snapshot → Reserve; simulation is read-only.

## Broadcast (NOT recommended; NO-GO)

The live economics guard requires an explicit override. Required env vars (names only):
`OSMOSIS_LCD_URL`, `OSMOSIS_MNEMONIC`, `CONFIRM_BROADCAST=YES`,
`ALLOW_NO_GO_OVERRIDE=YES`; optional `PLAY_FUNDS_UOSMO` (default 1000000 = 1 OSMO),
`OSMOSIS_CHAIN_ID` (default `osmosis-1`), `SIM_SENDER`.

```bash
export CONFIRM_BROADCAST=YES
export ALLOW_NO_GO_OVERRIDE=YES
export OSMOSIS_LCD_URL="https://osmosis-rest.publicnode.com"
export OSMOSIS_MNEMONIC="..."   # env only; never write to a file
./submit.sh
```

Note: this broadcasts only a direct `router.play` (no selective revert), which has
negative expected value. A selective-revert contract is not included because the
dossier's contract is broken and the corrected theoretical path is still < $5
realizable.

## Abort conditions

- Preflight realizable value < $5 → `submit.sh` aborts unless `ALLOW_NO_GO_OVERRIDE=YES`.
- `CONFIRM_BROADCAST != YES` → abort.
- Missing `OSMOSIS_MNEMONIC` → abort.
- `router_config.halted == true` or `game_config.halted == true` → do not proceed
  (script logs configs; check before override).
- Wrong chain id in client config (`OSMOSIS_CHAIN_ID` must be `osmosis-1`) → aborts/fails.
- Insufficient OSMO for `PLAY_FUNDS_UOSMO` + fee → tx fails.

## Private mempool / ordering route

- **Osmosis is Cosmos SDK / CometBFT:** there is **no private mempool/relay**.
  Transactions enter the validator mempool and are ordered by validators.
- Mitigation: send via your own/trusted RPC, keep the tx atomic (selective revert must
  happen inside one tx), use modest fees, avoid public broadcast of an unprofitable
  single attempt; no hidden key or secret is involved so there is no front-running
  secret to steal. In principle a copycat can observe the play tx once in the mempool
  and submit its own play in the same or next block; because the outcome depends on
  block time and snapshot state (reserve/prices) it cannot steal the same exact outcome
  without recomputing, and block inclusion changes time/snapshot.

## Cross-chain funding / repatriation (ETH treasury)

- **ETH → Osmosis:** Squid Router (Axelar) or IBC/Eureka route; send ETH/USDC from
  Ethereum to Osmosis, swap to OSMO for gas/funds. Axelar/relayer fees + source gas
  typically ≥ $0.50–$2, which alone exceeds the $2.19 realizable Reserve.
- **Osmosis → ETH:** swap OSMO → axlUSDC/USDC on Osmosis (pool 1464, small impact for
  ~$2) then Squid/Axelar to Ethereum; fixed relayer/gas fees exceed the gross $2.19.
  Fallback: CEX deposit/withdraw (KYC, withdrawal minimums) also exceeds amount.
- Gas token acquisition: OSMO purchased on Osmosis with bridged USDC/ETH; tiny gas
  (~0.006 OSMO for 1.7M gas at 0.0025 uosmo/gas ≈ $0.0001).

## Rollback / exit plan

All calls are atomic CosmWasm executions. A direct play either commits (stake sent to
Reserve, job stored) or reverts with fee consumed. There is no partial state to roll
back. For the theoretical selective-revert contract, a losing branch reverts the whole
tx; a winning branch still requires a later `reveal_job`/`claim` transaction. Since
this is a NO-GO package, do not broadcast.

## Explorer links

- Router: https://www.mintscan.io/osmosis/address/osmo1j5fk4rqda4476jsj0z3tcjrzjpcakk9j00jrtjqdv3cwwkclamaqeck7se
- Reserve: https://www.mintscan.io/osmosis/address/osmo1gj90qp4yk75n45e4g86fvy3yfs9lwew6dvgx2mmfhsrkj7uyxv4qsveen3
- Game: https://www.mintscan.io/osmosis/address/osmo1s6ktn5asdxevnysv9aax7m9hx5lkqj5qk8jgppgg65tyq78ppyfqqd0dn5
