# EX-252 broadcast package — OGX / Organix `core.ogx::transferstle` collateral-lock bypass (EOS mainnet)

**Verdict:** **NO-GO** — category `no_go`.
**Confidence:** HIGH on the live blockers (live EOS state + exact-WASM local reproduction + stale control).

## Why this package is NO-GO

1. **Deployed code is vulnerable, unchanged, and path is real.** EOS mainnet at pinned head
   `538558395` (`2026-12-30T02:00:09Z`, LIB block `538558393`, id
   `2019bfb94915df70029fd8f7d7bdb45885ea066ce9b88cd5022ef6edf533ca6f`):
   `core.ogx` code hash `8056c9df...` (same as dossier), `transferstle` still in ABI, requires
   only `auth(from)`. Local exact-mainnet-WASM Leap v5.0.3 reproduction (bundled `wasm/`, run via
   `./local_poc.sh`) matches the dossier: normal `transfer` of 90,000 OGX from an indebted account
   reverts `cannot transfer staked or escrowed OGX, 0.00000000 OGX`; `transferstle` succeeds;
   100,000 OGX mints 18.646 OUSD; 3 reuse hops mint 68.9902 OUSD; post-bypass `issuesynths` reverts
   `Amount too large`.
2. **Decisive blocker — admin-only stale oracle gate.** Live `core.ogx.currrundrate` at pin is
   identical to the dossier: OGX timestamp `1705494099` (2024-01-17), OUSD `1606288382`
   (2020-11-25), latest row `1722129992` (2024-07-28); `rate_stale_period = 604800` s.
   At head time `2026-12-30T02:00:09Z` latest rate age is **76,467,647 s** (~126.4 stale periods at the 02:27Z recheck; ~76.4M s).
   Local exact-WASM control with these stale timestamps reverts `issurmsynths` with
   **`A synth or OGX rate is stale`** (`../evidence/local_exact_wasm_stale_rate_control.log`).
   `issurmsynths`/`issuesynths`/`exchange` read rates and revert; only `setrate`/`uptratelist`
   (core.ogx authority action) can refresh. `core.ogx@active` is threshold-1 key
   `EOS5FvkeUWSrJ1nj8AqNkpcUrKJtpnTG7RRnfh9jNAqLWec32wi1G` + `core.ogx@eosio.code` +
   `pools.ogx@eosio.code`; no public permission, no permissionless rate action. This is a
   privileged-admin gate we cannot manufacture. Live expected value now = **$0**.
3. **Secondary blocker — even after a rate refresh, economics are net negative, not $42.03.**
   Live DEX reserves (pinned EOS state):
   - Defiswap market 637 (USDT/OUSD): `42.0324 USDT / 128,155.443 OUSD` → spot OUSD ≈ **$0.000328**
     (not $1). Input 1,000 OUSD → 0.3245 USDT; 10,000 OUSD → 3.03 USDT; asymptotic max 42.03 USDT
     requires ~infinite OUSD.
   - Defiswap market 663 (OGX/OUSD): `258,900.839 OGX / 19,645.233 OUSD`; OGX/EOS pools Defiswap
     636 `3,440.8962 EOS / 1,715,562.356 OGX` and Defibox 878 `4,150.8529 EOS / 2,070,691.944 OGX`.
     OUSD → OGX → EOS route (0.3% AMM fee assumed): 16.7814 OUSD → 220.3 OGX → 0.4404 EOS
     (**$0.02325**); 1,000 OUSD → 24.92 EOS (**$1.315**); 4,000 OUSD → 86.34 EOS (**$4.558**).
   - Each collateral-reuse hop requires a **fresh EOS account** (debt persists on prior accounts):
     live RAM price `0.00033979 EOS/byte`, simple account RAM usage `2,996` bytes (e.g.
     `organixadmin`) → **1.018 EOS (~$0.0537) per fresh account**, while one 90,000-OGX hop mints
     16.7814 OUSD worth only **0.4404 EOS (~$0.0232)** on the best exit route. Every hop loses
     ~0.578 EOS (~$0.0305) before CPU/NET, and the USDT route is worse. Even the first issuance
     (18.646 OUSD for 100,000 OGX, value ~$0.0258) is smaller than a buy/sell OGX round-trip loss
     (100,000 OGX costs 206.57 EOS ≈ $10.91, sells back for 205.36 EOS ≈ $10.84, loss $0.0636)
     before tx CPU/NET. So the dossier's `net_usd = 42.03` (the whole USDT reserve) is not
     reachable; realizable net is **≤ $0 now** and negative even conditioned on fresh rates.
   - Loopability: not economically loopable; `loops=0` profitable loops; cumulative curve starts
     negative at hop 1 and worsens linearly in account RAM cost while DEX price impact reduces
     marginal value further (4,000 OUSD / ~238 hops: gross exit $4.56 vs RAM cost $12.81).
4. **Protocol-owned OGX not reachable:** `transferstle` requires `auth(from)`, so `synth.ogx`
   23,626,391.04 OGX, `reward.ogx` 20,226,760.36 OGX, `pools.ogx` 5,823,070.81 OGX, `admin.ogx`
   12,590,671.21 OGX, `switch.ogx` 456,377.81 OGX cannot be moved by an unprivileged attacker.
   Only the attacker's own OGX collateral can hop.

## Files

- `run.sh` — guarded wrapper. Default `--dry-run` does read-only live EOS preflight (code hashes,
  stale-rate check, authority/exit economics summary); exits 0 and prints staleness. `--broadcast`
  requires `EOS_PRIVATE_KEY`, `ATTACKER_ACCOUNT`, `CONFIRM_BROADCAST=YES`,
  `CONFIRM_NO_GO_OVERRIDE=YES`, and still aborts on live stale rates. No keys in file.
- `ogx_attack.sh` — chain-native `cleos` signed-action script reading `EOS_PRIVATE_KEY` and
  `ATTACKER_ACCOUNT` from env only; preflight aborts on stale rates; if rates ever become fresh,
  performs `issurmsynths` then `transferstle` to `RECIPIENT_ACCOUNT` (recipient still needs its own
  key to mint; full loop requires separate recipient keys).
- `local_poc.sh` — exact-mainnet-WASM local Leap v5.0.3 exploit reproduction with fresh rates
  (bundled `wasm/`); requires `nodeos`/`cleos` on PATH; output ends `=== POC COMPLETE ===`.
- `local_stale_control.sh` — exact-WASM negative control using the live stale timestamps; exits
  with `A synth or OGX rate is stale` at step 1.
- `unsigned_actions.json` — unsigned action skeleton with placeholder accounts; no keys.
- `wasm/` — vendored exact mainnet WASM/ABI for the five OGX contracts (`core.ogx`, `log.ogx`,
  `pools.ogx`, `organixtoken`, `switch.ogx`), hashes verified against live mainnet.
- `../evidence/` — fresh EOS reads, code hashes, ABI, authorities, DEX liquidity, RAM/price data,
  exit-economics calculations, local PoC and stale-control logs, BSC family check.

## Addresses (EOS mainnet; Antelope account names)

| Account | Role | Live code hash |
|---|---|---|
| `core.ogx` | synthetic engine / token, `transferstle` bug | `8056c9df22aad6e91cd65caa78281cd22983e9b022387d8e1e6ffbb9dabda0c7` |
| `log.ogx` | event log | `0dfaa58e494cbfa40b06be5e8c06f18655a1380bc4c1075ab53fc6e7e4029bd6` |
| `pools.ogx` | liquidity/escrow | `9a2026181fd8b863f580b8cd4c2dae5470c545b85097bc86a1652e7c3b902220` |
| `organixtoken` | legacy token | `f6a2939074d69fc194d4b7b5a4d2c24e2766046ddeaa58b63ddfd579a0193623` |
| `switch.ogx` | old→new switch | `3ecf74ec4ec73854930aa13246192013d9c3fb8aeb6c092ac4695511e673c375` |
| `synth.ogx` | holds 23,626,391.03701771 OGX | — |
| `reward.ogx` | holds 20,226,760.35696347 OGX | — |
| `pools.ogx` | holds 5,823,070.80622297 OGX | — |
| `admin.ogx` | holds 12,590,671.20857113 OGX | — |
| `switch.ogx` | holds 456,377.81352716 OGX | — |
| `fee.ogx` | holds 50,949.22971106 OUSD | — |

Defibox pair 878 / Defiswap markets 636/637/663 are on EOS mainnet; explorer:
https://bloks.io/account/core.ogx

## Env variables (names only; never write values into files)

| Name | Required | Purpose |
|---|---|---|
| `EOS_RPC_URL` | optional | EOS HTTP API (default `https://eos.greymass.com`) |
| `EOS_PRIVATE_KEY` | broadcast only | Attacker active key; env only, imported into temp wallet |
| `ATTACKER_ACCOUNT` | broadcast only | EOS account holding OGX |
| `RECIPIENT_ACCOUNT` | broadcast only | Fresh recipient account for `transferstle` |
| `OGX_AMOUNT` | optional | OGX quantity for transferstle, default `90000.00000000 OGX` |
| `CONFIRM_BROADCAST` | broadcast only | Must equal `YES` |
| `CONFIRM_NO_GO_OVERRIDE` | broadcast only | Must equal `YES` (script still aborts on stale rates) |

## Exact commands

```bash
cd execution-campaign/reports/EX-252-ogx-transferstle-collateral-bypass/broadcast

# Default dry-run: read-only live EOS preflight (expected GATE: STALE / NO-GO, exit 0)
./run.sh --dry-run

# Exact-WASM local reproduction (starts/stops nodeos; needs nodeos + cleos)
./local_poc.sh
./local_stale_control.sh   # expected nonzero exit at step 1 with A synth or OGX rate is stale

# NO-GO: broadcast branch is guarded and aborts on live stale rates
export EOS_PRIVATE_KEY="<attacker key, env only>"
export ATTACKER_ACCOUNT="<your-eos-account>"
CONFIRM_BROADCAST=YES CONFIRM_NO_GO_OVERRIDE=YES ./run.sh --broadcast
```

## Preflight / abort conditions

- EOS chain id must equal `aca376f206b8fc25a6ed44dbdc66547c36c6c33e3a119ffbeaef943642f0e906`.
- Code hashes of `core.ogx`, `log.ogx`, `pools.ogx`, `organixtoken`, `switch.ogx` must match
  pinned hashes; otherwise abort.
- Latest `currrundrate` timestamp must be within `604800` s of head block time. On live state it is
  ~76.5M s old → abort `NO-GO: stale rates` (issuance would revert `A synth or OGX rate is stale`).
- Broadcast requires explicit `CONFIRM_BROADCAST=YES`, `CONFIRM_NO_GO_OVERRIDE=YES`, env key and
  accounts; script cleans temp wallet; never prints key.
- Script aborts if `transferstle` or `issurmsynths` fails or if `ATTACKER_ACCOUNT` lacks OGX.

## Private mempool / ordering

- **EOS has no private mempool/MEV relay** for ordinary actions. Mitigation: run against your own
  EOS node or trusted API, submit atomically/back-to-back in one block if time-critical, use low
  slippage/small size, avoid public mempool monitoring; EOS block producers order transactions, and
  there is no Flashbots-style private bundle. On this NO-GO path no transaction is submit-able at
  all because the stale-rate gate blocks issuance.
- Copycats: `transferstle` requires `auth(from)`, so a copycat cannot move your OGX; they could
  only run their own exploit if rates were fresh and they held OGX. The admin gate is the only gate.

## Funding / repatriation (ETH treasury → EOS → ETH)

- **EOS is a separate L1 with no verified native trustless bridge from Ethereum mainnet.** Primary
  route: swap ETH→USDT on Ethereum (Uniswap/Curve, ~$1-3 fee), send USDT to a CEX supporting EOS
  (Binance/OKX/Bybit), withdraw EOS to EOS account (CEX EOS withdrawal fee usually <$1, time
  10-60 min, min ~$10-20). Fallback: cross-chain DEX aggregator/bridge supporting EOS (quote live
  before use, fee/time variable) or buy EOS on a CEX directly from fiat/card. **Live CEX/bridge quote
  not verified in this campaign (UNVERIFIED);** no bridge/CEX transaction is needed for the NO-GO
  verdict because live expected value is $0.
- **EOS → ETH repatriation:** swap OUSD/OGX→EOS on Defiswap/Defibox, sell EOS on CEX for USDT,
  withdraw USDT to Ethereum, swap USDT→ETH (or direct EOS/USDT CEX pair). Fees ~$1-5 fixed + 0.3%
  AMM + CEX spread; fixed costs alone exceed any realistic gross on this finding.
- **Gas-token acquisition:** EOS is the gas/CPU/NET/RAM token; acquire via CEX withdrawal or DEX
  swap (e.g., ETH→USDT→EOS). EOS account also needs RAM/CPU/NET staked; live RAM cost
  1.018 EOS per ~3 KB new account.
- Net repatriated value at current state = **$0**; conditional on a fresh rate refresh the exit
  route gross is ≤$0.026 for a single 100k-OGX issuance and negative per additional hop.

## Rollback / exit plan

- Live state: nothing can be signed or broadcast; `run.sh --broadcast` aborts at stale-rate
  preflight, so no funds at risk.
- If rates were ever refreshed and a hop were attempted: attacker keeps 10,000 OGX + minted OUSD;
  `transferstle` moves 90,000 OGX to recipient. Abandon/burn OUSD or attempt `burnsynths` (loses
  value); original account retains debt and becomes liquidatable after `liquidation_delay=60s`.
  Worst-case loss = 90,000 OGX if recipient inaccessible + tx CPU/NET, plus locked 100,000 OGX
  until recovered; no bridge involved unless funding via CEX (then CEX counterparty risk).
