# EX-344 — EclipseFi staking `Unlock {}` repeat — broadcast package (GUARDED)

Chain: **Neutron (`neutron-1`)**. Target: `neutron19q93n64nyet24ynvw04qjqmejffkmyxakdvl08sf3n3yeyr92lrs2makhx`
(`eclipsefi:stakingv2`, code_id **3076**, wasm sha256
`F9039F712F211439876069BF486622E5207DD2C1E410B9F8303D7AF3960D3B25`, paused **false**).
Pinned state: block **62813546** (2026-12-30T03:39:55Z); ECLIP balance `31,579,372.864377`.

**Verdict: GO / maturity_gated** — expected net **$13.90** at a 1-day accrual calendar
(min capital **$5.75**, under $500). See `../REPORT.md` and `../evidence/calculations.json`.
This package is complete and guarded; it never broadcasts by default and keys are read only
from env (`MNEMONIC` or `PRIVATE_KEY`) and never printed.

## Files
- `neutron_attack.py` — chain-native Python helper. Modes: `check`, `status`, `buy`,
  `stake-lock`, `bond`, `unlock`, `exit-info`. Dry-run builds a dummy-signature tx and calls
  public REST `/cosmos/tx/v1beta1/simulate` only; broadcast mode uses cosmpy to sign and REST
  `/cosmos/tx/v1beta1/txs` only when BOTH `--broadcast` and `CONFIRM_BROADCAST=YES` are set.
- `run.sh` — guarded wrapper (default dry-run; refuses `--broadcast` unless
  `CONFIRM_BROADCAST=YES`).
- `submit.sh` — explicit broadcast wrapper requiring `CONFIRM_BROADCAST=YES` and key in env.
- `requirements.txt` — `cosmpy`, `requests`.

## Env vars (names only — never commit or echo values)
- `NEUTRON_LCD_URL` (optional; default `https://neutron-api.polkachu.com`).
- `SENDER` — your `neutron1...` address for **dry-run** (no key required for simulation).
- `MNEMONIC` or `PRIVATE_KEY` — only needed for the final broadcast on your machine.
- `CONFIRM_BROADCAST` — must be exactly `YES` for broadcast; absent means dry-run.

## Exact addresses and constants
- Staking contract: `neutron19q93n64nyet24ynvw04qjqmejffkmyxakdvl08sf3n3yeyr92lrs2makhx` (code 3076)
- ECLIP: `factory/neutron10sr06r3qkhn7xzpw3339wuj77hu06mzna6uht0/eclip` (6 decimals)
- ECLIP/ATOM Astroport concentrated pool: `neutron1vxfnhwxdpr8gq3e5vkkcq5hsdhagk289458z8m77hgrx3tha252s25j6p4`
  (373.633578 ATOM / 3,177,147.067015 ECLIP at pin; `price_scale=0.000160569671002489`)
- Astroport Router 2.0: `neutron1xuh7nqt486gkvkxdwt773fzs5uptxy0ylzehm3spq7rx8r2kaspqzu0hv6`
- ATOM on Neutron: `ibc/C4CFF46FD6DE35CA4CF4CE031E643C8FDC9BA4B99AE598E9B0ED98FE3A2319F9`
- Explorer: `https://www.mintscan.io/neutron/address/<address>` and
  `https://neutron.celat.one/neutron-1/contracts/<address>`

## Plan (conservative live numbers)
- Buy **50,000 ECLIP** with **6.060689 ATOM** (pin quote); fund with **5.60 USDC** bridged
  from Ethereum and swapped to ATOM on Osmosis, plus 0.012 ATOM swapped to ~209 NTRN for
  Neutron gas.
- `stake` 50,000 ECLIP → `lock` tier 4 → `bond` (get beclip, abandon it).
- Wait **24 hours** from the bond block (maturity = T0 + 24h; e.g. pin-time T0
  `2026-12-30T05:42:31Z` → `2026-12-31T05:42:31Z`). Conservative per-`Unlock {}` payout floor
  after the 56-step stale-epoch decay is **4.641806 ECLIP** (`eps=31,087` base/s).
- Send **43,087 `Unlock {}` messages** in batches of 200 per tx (about 216 txs, ~30–35B gas,
  ~12 min of block space; gas cost ~195 NTRN ≈ $0.01). Stop when sender ECLIP balance
  increases by **200,000 ECLIP**.
- Sell 200,000 ECLIP → **22.220526 ATOM** (pin simulation; post-buy pool is deeper, so this
  is a conservative lower bound) → Osmosis ATOM→USDC live SQS quote **20.251913 USDC** →
  IBC/CCTP to Ethereum USDC → optionally Uniswap USDC→ETH.
- Net: `20.251913 − 5.60 funding − 0.75 bridge/exit/gas buffer` = **$13.90**.

## Exact commands (copy-paste; use env for secrets)
```bash
cd execution-campaign/reports/EX-344-eclipsefi-staking-unlock-repeat/broadcast
python3 -m pip install -r requirements.txt
python3 neutron_attack.py check
export SENDER=neutron1<your_address>
python3 neutron_attack.py status
# dry-run each step (no key needed, no signing, no broadcast):
python3 neutron_attack.py buy --qty 50000
python3 neutron_attack.py stake-lock --qty 50000
python3 neutron_attack.py bond
python3 neutron_attack.py unlock --sim-messages 5 --target-eclip 200000
# After the 24h maturity, set MNEMONIC or PRIVATE_KEY in env and broadcast step by step:
# (fund the account first with >=6.08 ATOM + ~209 NTRN; see bridge route below)
./submit.sh buy --qty 50000
./submit.sh stake-lock --qty 50000
./submit.sh bond
# record the bond tx block time, wait 86400s, then:
./submit.sh unlock --target-eclip 200000 --messages-per-tx 200
```
`submit.sh` refuses unless `CONFIRM_BROADCAST=YES`; `run.sh` refuses `--broadcast` unless
`CONFIRM_BROADCAST=YES`. Nothing in this package signs or broadcasts by default.

## Preflight / abort conditions (built into script)
- `check` reverts/aborts unless chain is `neutron-1`, code_id is 3076, wasm sha256 is
  `F9039F...D3B25`, pause is false, and contract ECLIP balance is present.
- `buy` aborts if ATOM balance < exact reverse-simulation quote or simulation fails.
- `stake-lock` aborts if ECLIP balance < qty; `bond` aborts if no tier-4 vault or already bonded;
  `unlock` aborts if no bonded vault exists (and stops if contract balance is exhausted).
- Re-run `check` immediately before broadcast; abort if codehash/pause/config/balance changed
  or if another tx has already drained the contract balance.

## Bridge / funding / exit
- **ETH → Neutron:** Ethereum native USDC (`0xA0b86991c6218b36c1d19d4a2e9eb0ce3606eb48`) →
  Circle CCTP `TokenMessenger` `0xBd3fa81B58Ba92a82136038B25aDEC7066af3155` `depositForBurn`
  to **Noble CCTP domain 4** → Noble USDC → IBC Noble `channel-18` ↔ Neutron `channel-30`
  (open at pin) → or Noble→Osmosis (`channel-1`↔`channel-750`) swap USDC→ATOM live SQS quote
  (5.5 USDC → 5.998292 ATOM) → IBC ATOM Osmosis `channel-0` ↔ Cosmos Hub `channel-141` ↔
  Neutron `channel-1`↔Hub `channel-569` (all STATE_OPEN at pin). Fund **5.60 USDC** (+ ~$0.10
  Ethereum/Noble/Osmosis gas); swap 0.012 ATOM→NTRN on Neutron for tx gas. Fallback: CEX ATOM
  withdrawal to Neutron (KYC/fee).
- **Neutron → ETH:** sell ECLIP→ATOM on the Astroport pool via Router; IBC ATOM Neutron
  `channel-1` → Cosmos Hub `channel-569` → Hub `channel-141` → Osmosis `channel-0`; swap
  ATOM→USDC on Osmosis SQS route (pools 3505/3497); IBC USDC Osmosis `channel-750` → Noble
  `channel-1`; CCTP Noble domain 4 → Ethereum domain 0; optionally Uniswap V3 USDC→ETH.
  Fallbacks: Neutron USDC.nbl IBC `channel-30` → Noble `channel-18` → CCTP; CEX ATOM.
- Exact fixed relayer/gas quotes beyond SQS are labeled UNVERIFIED; $0.75 buffer is modeled
  and is ~5.4% of the $13.90 net.

## Private mempool / ordering / rollback
- Neutron is CosmWasm/CometBFT: **no Flashbots/MEV Blocker/private relay**. Public mempool
  is visible to validators. Use your own node or a trusted validator/dedicated RPC, do not
  split `stake`/`lock` from `bond` unnecessarily, and preflight immediately before sending.
  `Unlock` can only spend `info.sender`'s own locker state, so a copycat cannot directly steal
  your vault's reward; but the top bonded account (`neutron15fhr...wh0j`) can drain
  `113,072 ECLIP` per call and can empty the contract if it acts, so speed matters.
- **Rollback / worst case:** all txs revert atomically; a failed tx costs only NTRN gas
  (~$0.001). If you abort after `bond`, the 50,000 ECLIP principal is locked in the bonded
  vault; you can `unbond` (burn beclip) and `withdraw` early with the 50% penalty (~loses
  25,000 ECLIP, ~$2.5 at live pool value) or wait 365 days for zero penalty. Worst-case cash
  loss is the full **$5.75** upfront capital plus negligible gas.
