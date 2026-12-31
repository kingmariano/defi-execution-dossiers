# EX-19 — SHPRD LUSD oracle-premium arb (Arbitrum One) — guarded broadcast package

> **VERDICT: NO-GO (`no_go`), confidence HIGH.** The path works on a fork at live state
> (150 USDC -> +1.131132 USDC gross; 4 loops -> +1.854132 USDC gross max), but after gas,
> L1 fee, bridge/swap round-trip and bridge minimums the net is **~$0.92 single / ~$1.39 max**
> — far below the $5 campaign floor and not a trivial loop (> $5). Local cheap LUSD depth is
> only ~$215 (Camelot v3 158.83 LUSD + Uniswap v3 56.28 LUSD); Ethereum LUSD is priced
> ~$1.0276, so bridging LUSD from mainnet destroys the edge. This package is complete and
> guarded because the deliverable is required even for NO-GO. Do not broadcast without
> accepting that expected net is < $2.

## Addresses (Arbitrum One, chain id 42161)

| Role | Address |
|---|---|
| SHPRD vault `SVT-ADPI` (proxy, 849 bytes, hash `0x78db4f68…`) | `0x963DB1F54b9C2a72B9441d188BdB9A6A20764117` |
| Share token (45-byte minimal proxy) | `0xdb89a5c7bCfa867e3a3F28E8E34226F7B9da3A0D` |
| LUSD (Arbitrum canonical; `l1Address` = mainnet LUSD) | `0x93b346b6BC2548dA6A1E7d98E9a421B42541425b` |
| LUSD/USD Chainlink feed used by vault | `0x0411D28c94d85A36bC72Cb0f875dfA8371D8fFfF` |
| Camelot v3 router | `0x1F721E2E82F6676FCE4eA07A5958cF098D339e18` |
| Camelot v3 LUSD/USDC pool | `0x3d7412e255c04239285cad57f82220d07d6874b0` |
| Uniswap v3 router (fee 500/3000) | `0xE592427A0AEce92De3Edee1F18E0157C05861564` |
| USDC (native Arbitrum) | `0xaf88d065e77c8cC2239327C5EDb3A432268e5831` |
| WETH / UNI / CRV (basket) | `0x82aF49447D8a07e3bd95BD0d56f35241523fBab1` / `0xFa7F8980b0f1E64A2062791cc3b0871572f1F7f0` / `0x11cDb42B0EB46D95f990BeDD4695A6e3fA034978` |
| Executor deployed by script | emitted as `EXECUTOR_ADDRESS` |
| SHPRD factory / vault impl | `0xF0EE0b31aAE29f0bEa8Ff806c101377Fc92e4FFA` / `0x89241E8f00B431E7C6201240BcCB147F80242F03` |

Pinned live block used for evidence: **535512713** (2026-12-21T23:56:55Z,
hash `0x53ff2a1e6b240d9c3fa8dd31747dee194657780d0b2ab96a25a604a02c32b8f6`).
Dossier pin: 535340873 (2026-12-21T11:06:16Z).

## Environment variables (names only — never write secrets into files)

- `RPC_URL` (required) — Arbitrum One RPC; chain id must be 42161. Use a direct
  sequencer/private RPC (e.g. your Arbitrum One endpoint).
- `PRIVATE_KEY` (broadcast only) — funded Arbitrum EOA private key; read by the Foundry
  script from env; never passed as a CLI literal.
- `CONFIRM_BROADCAST=YES_EX19_ARBITRUM` (broadcast only) — explicit gate.
- `AMOUNT_USDC` (optional, raw 6-dec units; default `150000000` = 150 USDC; optimum
  single-cycle is 175 USDC = `175000000`).
- `MIN_FINAL_USDC_RAW` (optional; default equals `AMOUNT_USDC`; exit reverts atomically if
  final USDC is below this).
- `EXECUTOR_ADDRESS` (exit only; or auto-saved in `/tmp/opencode_ex19_executor.txt` by
  `run.sh enter`).
- `ENTER_TIMESTAMP` (optional; exit checks block.timestamp > it).
- `FORK_BLOCK` (optional; dry-run pins the fork block, e.g. `535512713`).
- `SENDER_ADDRESS` (optional dry-run only; default `0x…bEEF`).

## Exact commands (run from this `broadcast/` directory)

Dry-run is the **default**; no key is needed and no transaction can be signed or broadcast.

```bash
# 1) Default dry-run at pinned live state (simulates deploy + enter + warp 1s + exit)
RPC_URL="$ARB_RPC_URL" FORK_BLOCK=535512713 ./run.sh

# 2) Trigger the explicit confirmation gate test (must abort without broadcast)
RPC_URL="$ARB_RPC_URL" ./run.sh sim --broadcast
# -> ABORT: real broadcast requires CONFIRM_BROADCAST=YES_EX19_ARBITRUM

# 3) Real broadcast: only after reading REPORT.md and accepting NO-GO economics
export RPC_URL="<your Arbitrum One RPC>"
export PRIVATE_KEY="<your funded Arbitrum EOA key>"
export CONFIRM_BROADCAST=YES_EX19_ARBITRUM
export AMOUNT_USDC=150000000          # optional; 175000000 for max single cycle

# Either staged:
./run.sh enter --broadcast            # deploys ShprdExecutor, approves USDC, enters; prints EXECUTOR_ADDRESS
./run.sh exit  --broadcast            # waits for block.timestamp > enter timestamp, redeems + sells + sweeps
# Or one guarded command (enter -> wait next timestamp -> exit):
./submit.sh full                      # requires CONFIRM_BROADCAST above
```

`submit.sh` is the guarded wrapper; it refuses to run unless `CONFIRM_BROADCAST` matches
`YES_EX19_ARBITRUM` and calls `run.sh <action> --broadcast`.

### Expected output at pinned live block 535512713 (dry-run)

```
SIM_AMOUNT_USDC_RAW 150000000
SIM_LUSD_OUT 149736673314772934453
SIM_SHARES 29930925660
SIM_FINAL_USDC_RAW 151131132
SIM_PROFIT_USDC_RAW 1131132          # +1.131132 USDC gross at 150 USDC
```

Size sweep (live pin, USDC raw profit): 50 -> 418,898; 100 -> 794,741; 125 -> 967,658;
150 -> 1,131,132; **175 -> 1,165,049 (single-cycle max)**; 200 -> 1,152,495;
250 -> 1,127,427; 300 -> 1,102,378; 400 -> 1,052,323.
4-loop cumulative at 150 USDC = 1,854,132 raw gross; 5th loop is negative (-16,992).
Independent negative controls: fair-oracle mock 150 USDC = -1,115,444 raw; pure Camelot
round-trip = -149,909 raw; direct Uniswap-v3 120 USDC = -80,740 raw.

## Preflight and abort conditions

`run.sh` performs all of these before any broadcast; any failure aborts:
1. `RPC_URL` set and `cast chain-id` equals **42161**.
2. Vault bytecode hash equals
   `0x78db4f684b5afc7a7ed13ba65060ffaa49944072e309ef7fe55bfcd32204d50f`.
3. Vault `getLatestPrice(LUSD_FEED)` > `100500000` (8-dec; confirms LUSD premium still
   exists; live = `102983260`).
4. `getVaultStatus()` succeeds.
5. Broadcast only: `CONFIRM_BROADCAST=YES_EX19_ARBITRUM`; `PRIVATE_KEY` present;
   sender USDC balance >= `AMOUNT_USDC`; sender ETH balance > 0.
6. Broadcast only: full dry-run simulation must pass and return >= principal (`exit`
   has an on-chain `require(finalUsdc >= minFinalUsdc)`).
7. Exit only: `EXECUTOR_ADDRESS` has contract code, holds > 0 SHARE, and
   `block.timestamp > ENTER_TIMESTAMP` (vault rejects same-timestamp redeem; wait next
   timestamp). If the timestamp does not advance within 60 s, run.sh aborts.

On-chain script guards: `onlyOwner` on enter/exit/rescue; `enter` requires balance/allowance
and nonzero shares; `exit` requires `block.timestamp > depositTime` and reverts atomically
if final USDC < `minFinalUsdc` (leaves shares/tokens in executor).

## Rollback / failure handling

- If `enter` reverts, no state change (except approvals/gas); retry after checking
  `AMOUNT_USDC`, quote, and gas.
- If `enter` lands but `exit` reverts: shares stay in `ShprdExecutor`; wait at least one
  timestamp and retry `./run.sh exit --broadcast`. Owner can call
  `rescue(token, owner)` on the executor for any USDC/LUSD/WETH/UNI/CRV/SHARE stranded.
- If any swap inside `exit` fails, the whole `exit` transaction reverts atomically; no
  partial sale risk.

## Explorer links

- https://arbiscan.io/address/0x963DB1F54b9C2a72B9441d188BdB9A6A20764117
- https://arbiscan.io/address/0xdb89a5c7bCfa867e3a3F28E8E34226F7B9da3A0D
- https://arbiscan.io/address/0x93b346b6BC2548dA6A1E7d98E9a421B42541425b
- https://arbiscan.io/address/0x3d7412e255c04239285cad57f82220d07d6874b0
- https://arbiscan.io/address/0x0411D28c94d85A36bC72Cb0f875dfA8371D8fFfF

## Cross-chain funding / repatriation (ETH treasury)

Quotes captured live 2026-12-22 via Across API (`evidence/bridge_quotes.json`); exact
quoted fields:
- **ETH -> Arbitrum (capital + gas token):** Across `ETH (Ethereum) -> ETH (Arbitrum)`,
  0.13 ETH quote: output `0.129983265685184722 ETH`; relay fee
  `0.000016734 ETH` (~$0.025 at $1,485.76/ETH) + L1 source gas (~$0.02); ETA **2 s**;
  `isAmountTooLow=false`. Then swap ~0.118 ETH -> ~175 USDC on Arbitrum Uniswap v3
  ETH/USDC 5 bp pool (fee ~5 bp + gas ~$0.02). 0.01 ETH quote output
  `0.009994563909792191 ETH`, ETA 2 s, still `isAmountTooLow=false`.
  Fallbacks: canonical Arbitrum Bridge (ETH deposit ~10 min, ~$0.04 gas), Stargate V2,
  or CEX (Binance) ETH withdrawal to Arbitrum One.
- **Arbitrum -> Ethereum (profit repatriation):** Across
  `USDC (Arbitrum) -> USDC (Ethereum)`: 176 USDC quote output `175.968012 USDC` (fee
  `0.031988 USDC` = 18.18 bp; ETA 7 s; `isAmountTooLow=false`); 100 USDC output
  `99.975249 USDC` (fee `0.024751 USDC`). Then swap USDC -> ETH on Ethereum Uniswap v3
  (~5 bp + gas ~$0.02) if ETH is required. Fallback: canonical Arbitrum withdrawal
  (7-day challenge period, ~$0.10-0.30), deBridge DLN, or CEX.
- **Gas token:** Arbitrum's gas token is ETH; acquired simultaneously by the Across
  ETH->Arbitrum route above (keep ~0.001 ETH, ~$1.49; actual gas spend ~$0.08/cycle).
- **Net after all costs:** 150 USDC cycle gross +$1.131132; gas 2.59M gas × 20.092M wei
  = 0.00005212 ETH = $0.0774; L1 data <$0.01; bridge in + out + swaps ~$0.12; net
  **~$0.92** single cycle. Max 4 loops: gross +$1.854132 − gas ~$0.35 − bridges/swap
  ~$0.12 = **~$1.39** net. Both < $5.

## Private mempool / front-running

Arbitrum One has **no public mempool**: transactions go to the centralized sequencer and
are ordered FIFO (Timeboost, if enabled, is the only express-lane auction). Submit directly
to the Arbitrum sequencer/your direct Arbitrum RPC (`RPC_URL`); do **not** submit to an
Ethereum public relay or public mempool. Flashbots Protect/MEV Blocker are Ethereum-only.
`ShprdExecutor.enter()` and `.exit()` each bundle the phase atomically in **one**
transaction (only the 1-second timestamp gap between them is exposed). Optional: use the
Arbitrum Timeboost express lane if your provider offers it; the `exit` min-final guard
prevents loss. A copycat watching the enter tx has ~1 second and can at best replicate the
same small arb (there is no victim-orderflow steal; profit is capped by LUSD pool depth),
so front-run loss is bounded to the shared ~$1-2 spread.
