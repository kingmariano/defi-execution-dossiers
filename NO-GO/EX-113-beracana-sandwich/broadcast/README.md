# EX-113 Beracana — guarded broadcast package (Berachain, chain id 80094)

**Verdict: NO-GO (`no_go`).** The permissionless `reinvest()` zero-slippage bug is live and fork-reproducible, but the maximum extractable value now is tiny: per-cycle optimized back-run ≈ **0.03660 WBERA gross ($0.00247)**, 34-round cumulative gross **1.236188 WBERA = $0.0834**, net after gas ≈ **1.171076 WBERA ≈ $0.0790** at 2 gwei. Even the impossible 100% capture of all 33.036536 iBGT in this path is **$2.284 < $5**; standalone ETH repatriation fixed fees exceed the profit. Package is complete for audit/reproduction; do not broadcast expecting profit.

## Contracts (Berachain mainnet, chain id 80094; fresh pin 30,564,265)

| Role | Address | Explorer |
|---|---|---|
| Vault vCANA-V1 (target) | `0x9a6125b077f1bAf6F7F4936DEDC5C2765393b867` | https://beratrail.io/address/0x9a6125b077f1bAf6F7F4936DEDC5C2765393b867 |
| V1 strategy (getReward) | `0x78beda3a06443f51718d746aDe95b5fAc094633E` | https://beratrail.io/address/0x78beda3a06443f51718d746aDe95b5fAc094633E |
| Shallow pool iBGT/WBERA fee 20000 | `0x03Ea726B2fcF01C9819A9ECAACc81f3Aa1cBd89B` | https://beratrail.io/address/0x03Ea726B2fcF01C9819A9ECAACc81f3Aa1cBd89B |
| Deep pool iBGT/WBERA fee 3000 | `0x12bf773F18cEC56F14e7cb91d82984eF5A3148EE` | https://beratrail.io/address/0x12bf773F18cEC56F14e7cb91d82984eF5A3148EE |
| iBGT | `0xAC03CABA51E17C86C921E1F6CBFBDC91F8BB2E6B` | https://beratrail.io/address/0xAC03CABA51E17C86C921E1F6CBFBDC91F8BB2E6B |
| WBERA | `0x6969696969696969696969696969696969696969` | https://beratrail.io/address/0x6969696969696969696969696969696969696969 |
| SwapRouter (exactInputSingle 0x414bf389) | `0xEd158C4b336A6FCb5B193A5570e3a571f6cbe690` | https://beratrail.io/address/0xEd158C4b336A6FCb5B193A5570e3a571f6cbe690 |
| Vault owner / 8% fee recipient | `0x041eC512BfCd393A670F3Bc3931417b943194523` | https://beratrail.io/address/0x041eC512BfCd393A670F3Bc3931417b943194523 |

## Files

- `src/BeracanaBackrunExploit.sol` — beneficiary-only helper. `runRounds(y,rounds,minProfitForCall)` payable: wraps msg.value to WBERA, then per round calls permissionless `vault.reinvest()`, buys iBGT on shallow fee-20000 with `y`, sells on deep fee-3000, stops if vault retained iBGT is 0 or round has zero profit, reverts on any round loss or if net profit < min; unwraps and sends all BERA to beneficiary.
- `script/Execute.s.sol` — Foundry script (`vm.startBroadcast(pk)`), reads `PRIVATE_KEY` only from env; checks chain 80094, vault/strategy/pool code hashes, pool fee/token orientation, baseline reserves/strategy rewards, sender balance ≥0.2 BERA; deploys helper and calls `runRounds(0.13e18, 20, 0)` twice; requires p1+p2 ≥1.0 WBERA.
- `run.sh` — guarded launcher: dry-run default; `--broadcast` requires `CONFIRM_BROADCAST=YES` and `PRIVATE_RPC_URL`; checks chain id, vault codehash, sender BERA balance.
- `submit.sh` — alias wrapper.
- `unsigned_txs.json` — unsigned dry-run templates (deploy + two `runRounds` calls) with deploy bytecode; no signatures/keys.

## Environment variables (names only; never store/echo values)

- `RPC_URL` — Berachain read/simulation RPC (chain id 80094).
- `PRIVATE_KEY` — executor key; keep local; never commit.
- `PRIVATE_RPC_URL` — broadcast only: own/trusted Berachain RPC (no verified public private relay/builder endpoint).
- `CONFIRM_BROADCAST` — must be `YES` for `--broadcast`.
- `MIN_BALANCE_WEI` — optional preflight override (default `200000000000000000` = 0.2 BERA).

## Exact commands

```sh
cd execution-campaign/reports/EX-113-beracana-sandwich/broadcast
# export RPC_URL=... ; export PRIVATE_KEY=...
./run.sh --dry-run
CONFIRM_BROADCAST=YES PRIVATE_RPC_URL="$OWN_BERACHAIN_RPC" ./run.sh --broadcast
```

## Expected output

- Preflight: `Preflight OK: chain=80094 vault_hash=0x24e447292174c762dc674a65358eae443d5d14039bf980c879710b83fb4936e0 sender=<addr> bera_balance=<wei> required=200000000000000000`.
- Simulation: 3 transactions — CREATE helper (gas limit ≈785k), `runRounds(130000000000000000,20,0)` (≈13.59M), `runRounds(130000000000000000,20,0)` (≈10.03M). At fresh pin 30,564,265: 34 profitable rounds, gross cumulative **1.236188492886946817 WBERA**; gas measured in independent forge tests 32,556,099 → 0.065112 BERA; net ≈ **1.171076 WBERA ≈ $0.07905** at BERA $0.0675.
- Dry-run evidence: `../evidence/broadcast_dryrun_summary.log` (preflight, tx summaries, first trace lines); gate abort log `../evidence/broadcast_gate_abort.log` (exit 2 without confirmation).

## Abort conditions (any one → stop; do not force-broadcast)

- `RPC_URL`/`PRIVATE_RPC_URL` chain id ≠ 80094.
- Vault codehash ≠ `0x24e447292174c762dc674a65358eae443d5d14039bf980c879710b83fb4936e0`; strategy/pool codehash changed.
- Shallow pool fee ≠ 20000, deep fee ≠ 3000, or token0/token1 not WBERA/iBGT.
- Shallow WBERA < 35e18, shallow iBGT < 40e18, or strategy iBGT < 890e18 (state changed / rewards already harvested).
- Sender BERA balance < `MIN_BALANCE_WEI` (default 0.2 BERA).
- Any round produces a WBERA loss (`ROUND_LOSS`), or p1+p2 < 1.0 WBERA (`PROFIT_BELOW_FLOOR`), or helper returns `PROFIT_BELOW_MIN`/`NOT_BENEFICIARY`.
- `CONFIRM_BROADCAST != YES` or `PRIVATE_RPC_URL` unset in broadcast mode.

## Private mempool / front-running route

- **No verified public private-mempool/builder relay exists for Berachain** (no Flashbots Protect/MEV Blocker/bloXroute/Merkle/Titan Berachain endpoint verified as of 2026-12-24). Use `PRIVATE_RPC_URL` pointing to your own/trusted Berachain RPC/validator; if unavailable, do not broadcast from a public mempool.
- Copycat analysis: `reinvest()` is permissionless and must be called inside the same tx as the back-run for atomicity; a searcher seeing the tx can either (a) call `reinvest()` first (consuming the shallow-pool dislocation; our helper's back-run then loses and reverts `ROUND_LOSS`, only gas lost), or (b) copy the back-run in its own tx. Both are bounded by gas (~0.0005 BERA per attempt) and tiny value (~$0.002/cycle); no inventory can be stolen from the beneficiary-only helper. Each 20-round call is a single atomic tx; re-run only after a fresh fork simulation.

## Cross-chain funding / repatriation (ETH treasury)

- **ETH → BERA gas token:** Relay supports Berachain deposits (`depositEnabled: true`, depository `0x4cd00e387622c35bddb9b4c962c136462338bc31`); native BERA `supportsBridging:false`, but WETH `0x2f6f07cdcf3588944bf4c42ac74ff24bf56e7590` and USDC `0x549943e04f40284185054145c6e4e9568c1d3241` are bridgeable; swap WETH/USDC→BERA on Berachain DEX. Live Relay quote could not be obtained (rate-limited without API key; UNVERIFIED); LayerHop fee index (2026-11-21) shows Ethereum→Berachain median $0.30/$100 (30.5 bps, lowest Relay 18 bps/$0.18), ~1s. Fallback: CEX BERA withdrawal (OKX 0.00011–0.00013 BERA, Bybit 0.000001, Binance 0.001 BERA/min 0.1) after USDT/ETH deposit/trade; account/KYC required.
- **BERA → ETH profit:** max gross 1.236 WBERA ($0.0834). Relay BERA→Ethereum fee index median $0.81/$100 (81.4 bps; lowest 69 bps/$0.69) plus source gas; CEX route requires BERA deposit, sell, then ETH withdrawal fee 0.00015 ETH = $0.232 (Binance snapshot). Both fixed costs exceed the profit. **Standalone net to ETH treasury ≈ $0.** Keep BERA on Berachain / combine with larger treasury transfer if desired.

## Rollback / exit plan

- Each `runRounds` call is atomic: `ROUND_LOSS` or profit below minimum reverts the entire call, leaving principal untouched (only gas spent). Principal + profit are unwrapped and returned to beneficiary at the end of every call, so after call 1 failure of call 2 leaves call 1 profit already with the owner. No external approvals beyond router max approvals held by the helper; helper holds zero balance between calls. If state changes, stop and re-run a fresh fork simulation; do not force retries.
