# EX-101 — BNBMiner Finance perpetual miner drain — BSC broadcast package

**Status: GO / maturity_gated (60-day first profitable exit). Default mode is DRY-RUN.**
Never place a private key in any file or shell history; this package reads `PRIVATE_KEY`
from the environment only. The author did not sign or broadcast anything.

## Contract / chain

- Chain: BSC mainnet, chain id **56**
- Target: **BNBMiner** `0xce93F9827813761665CE348e33768Cb1875a9704` (verified solc 0.4.26, runtime 2,495 B, keccak `0x49537a3b…8722fda`)
- Sibling (dust, excluded from GO economics): GooseFarmFinance `0x3f542935598ca932A4a7279e30d797aca1e110b1` (balance 0.0015849 BNB = $0.72 max; <$5)
- Functions: `buyEggs(address ref)` payable (selector `0xdb663865`, ref = `0x0`), `sellEggs()` (selector `0x3955f0fe`)
- Explorer: https://bscscan.com/address/0xce93F9827813761665CE348e33768Cb1875a9704

## What the package does

1. `buy` — calls `buyEggs(0x0)` once with `BUY_AMOUNT_WEI` (default `0.329 BNB` = live-state optimal 2-cycle size; 0.679 BNB is optimal 5-cycle, 0.763 BNB optimal 12-cycle). This hatches your eggs into `hatcheryMiners[signer]`.
2. Wait at least **30 days** (`2,592,000 s`) after the buy tx timestamp (`lastHatch[signer]`).
3. `sell` — calls `sellEggs()`: transfers 95% of curve value to signer, 5% to `ceoAddress`/`ceoAddress2`, resets `lastHatch` while **leaving `hatcheryMiners` unchanged**.
4. Wait another 30 days and repeat. After 2 sells (60 days) the cumulative payout exceeds the buy principal (live fork: 0.329 BNB -> +0.098589821469643494 BNB net after 2 sells). Each later sell decays because `marketEggs` grows; initial 2-cycle strategy is the shortest profitable maturity. Do not call `sellEggs` immediately: `getMyEggs()` is 0 and the call reverts (division by zero).

## Files

- `run.sh` — guarded runner: default `status` read-only; `buy`/`sell` dry-run via `forge script` simulation; `--broadcast` only with `CONFIRM_BROADCAST=YES` and `PRIVATE_RPC_URL`; chain-id 56 checks; balance/state preflight; no key printing.
- `submit.sh` — thin wrapper to `run.sh`.
- `foundry.toml` — standalone Foundry config (no vendored libs).
- `script/Buy.s.sol` — broadcasts `buyEggs{value: BUY_AMOUNT_WEI}(0x0)` from `PRIVATE_KEY` env.
- `script/Sell.s.sol` — broadcasts `sellEggs()` from `PRIVATE_KEY` env.
- `unsigned_txs.json` — unsigned calldata templates for buy + two 30-day sells (no key/signature).

## Environment variables (names only)

| Variable | Required | Meaning |
|---|---|---|
| `RPC_URL` | yes | BSC archive/read RPC (chain id 56). May be public; use env only, no key in files. |
| `PRIVATE_KEY` | buy/sell | Signer private key (0x-prefixed hex). Must be the same account that called `buy` for `sell`. Read by Foundry cheatcode, never echoed. |
| `BUY_AMOUNT_WEI` | buy | Buy value in wei; default `329000000000000000` (0.329 BNB). |
| `CONFIRM_BROADCAST` | only `--broadcast` | Must equal `YES`. |
| `PRIVATE_RPC_URL` | only `--broadcast` | Private/sequencer submission RPC (chain id 56). See private-mempool section. |

## Exact commands

```sh
cd execution-campaign/reports/EX-101-bnbminer-finance-perpetual-miner-drain/broadcast
export RPC_URL=<BSC_RPC_URL>                       # env name only; do not put key-bearing URL in files
./run.sh status                                    # read-only live preflight, no key required
export PRIVATE_KEY=<YOUR_0x_KEY>                   # read from environment; never write to a file
export BUY_AMOUNT_WEI=329000000000000000           # optional; default is this
./run.sh buy                                       # DRY-RUN simulation only (forge script, no broadcast)
# after funding the signer with >= ~0.33 BNB + gas (see bridge route) and confirming state:
export CONFIRM_BROADCAST=YES
export PRIVATE_RPC_URL=<PRIVATE_BSC_RPC_ENV_VALUE> # private/sequencer route; chain id 56 checked
./run.sh buy --broadcast                           # ONLY real broadcast command; signs + sends buyEggs
# Wait >= 30 days (2592000 s) after the buy tx timestamp; verify block timestamp/lastHatch.
./run.sh sell                                      # DRY-RUN simulation only
./run.sh sell --broadcast                          # sends cycle-1 sellEggs
# Wait >= 30 days again; repeat cycle-2 sell:
./run.sh sell --broadcast
```

No command accepts or embeds a key in URL/file. For dry-run `forge script` reads `PRIVATE_KEY` from env; simulation never broadcasts.

## Expected output

- `status`: `chain=56 contract=0xce93… initialized=true marketEggs=<uint> contractBalanceWei=<uint>`.
- `buy` simulation/broadcast logs: `chainid=56`, `buy_amount_wei=329000000000000000`, `marketEggs_before`, tx receipt with `buyEggs` call; signer `hatcheryMiners` increases by `floor(0.95 * eggsBought / 2592000)`.
- After 2 cycle sells at fork state (block 141277430): signer BNB +0.098589821469643494 BNB over the 0.329 BNB buy; contract balance 1.498067846649482489 -> 1.360523297734068286 BNB; measured gas: buy call 133,284, each sell call 72,448 (plus 21k base per tx).
- `sell` simulation before 30 days aborts locally (`getMyEggs()==0` -> `ABORT: getMyEggs()==0`) and would revert on-chain.

## Abort conditions

- `RPC_URL` / `PRIVATE_RPC_URL` chain id != 56.
- `initialized()==false` or `marketEggs()==0`.
- `PRIVATE_KEY` unset (or for broadcast, `CONFIRM_BROADCAST != YES` / `PRIVATE_RPC_URL` unset).
- Sender BNB balance <= `BUY_AMOUNT_WEI` (needs amount + gas buffer).
- `sell` when `getMyEggs()==0` (less than full 30-day accrual or wrong signer: `hatcheryMiners[signer]==0`).
- Forge simulation revert; any state change showing `initialized=false`/different contract codehash.
- Do not broadcast if contract balance is near zero or another miner drained it; re-run `status`.

## Cross-chain funding and repatriation (ETH treasury)

- **ETH -> BNB (gas + principal):** Relay (`relay.link`) live quote read at 2026-12-24T20:10Z: `0.15 ETH ($229.42) -> 0.499103776225697567 BNB ($227.84)`, total impact `-0.69%`, estimate `1 s`, deposit contract on Ethereum `0x4cd00e387622c35bddb9b4c962c136462338bc31`. Use a quote of ~0.10 ETH for 0.329 BNB principal + gas. Fallback: Stargate (LayerZero) ETH/BNB route, CEX (Binance) ETH→BNB withdrawal (KYC/minimum), or canonical bridges; exact fallback quotes not captured live (UNVERIFIED).
- **BNB -> ETH (repatriation of principal+profit):** Relay live quote `0.4 BNB ($182.60) -> 0.118853190826674959 ETH ($181.78)`, total impact `-0.45%`, estimate `4 s`, deposit contract on BSC `0x4cd00e387622c35bddb9b4c962c136462338bc31`. For the 2-cycle exit of 0.42757 BNB, expected output ~0.12705 ETH (~$194.41 at ETH $1530.24). Fallback: Stargate BSC→Ethereum, CEX BNB deposit + ETH withdrawal, or keep BNB on BSC.
- **Net economics:** 2-cycle optimized: gross profit 0.098589821 BNB = $45.05; entry bridge cost $0.98 + exit bridge cost $0.95 + gas $0.008 => **net ~$43.10 to ETH treasury**; min all-in capital ~$151.31 (fits $500). 5-cycle optimized net ~$227.49 (min capital ~$312.28); 12-cycle optimized net ~$401.19 (min capital ~$350.93).

## Private mempool / ordering route (mandatory)

- BSC has a public validator/mempool landscape; do **not** submit from a public RPC in a way that invites copycats. Use a private submission route and/or low-latency node: **bloXroute BSC Protect/BDN** (subscription; BSC endpoints), **48Club validator private/RPC route**, **NodeReal MegaNode private mempool**, or your own BSC full node; exact provider endpoint/auth depends on your account (env `PRIVATE_RPC_URL`; no URL/key in files).
- Command: `CONFIRM_BROADCAST=YES PRIVATE_RPC_URL=<private_bsc_rpc> ./run.sh buy --broadcast` (and same for `sell --broadcast`).
- **Copycat analysis:** The buy and sells are public state calls; no signature secret. Another bot can copy the exact buy after seeing it, but both compete on the same curve and the profit pool is only 1.498 BNB; the buys/sells are separated by 30 days so there is no atomic extraction to steal. The main race is other miners calling `sellEggs` before you after each 30-day accrual (and generally draining contract balance during the lock). Worst-case: your buy principal is locked as miners and you may recover less than 0.329 BNB if the pool is drained/decayed; no private mempool prevents 30-day pool competition. Worst-case loss = full principal 0.329 BNB (~$150.35) + gas/bridge (~$2), not only upside.

## Rollback / exit plan

- There is no admin/rollback function in BNBMiner; the only exit is `sellEggs()` after accrual (95% of curve value to signer, 5% ceo fee). If the first tx lands but a later sell fails: check `lastHatch`, block timestamp, and `getMyEggs`; retry after 30 days or accept residual miner position. If buy tx fails, only gas is lost. If bridge fails, funds remain on source chain (Relay refund) or destination BNB wallet; retry/fallback. Do not attempt an immediate sell after buy (reverts).
