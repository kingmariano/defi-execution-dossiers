# EX-25 — Atrium Diffusion stale-rate JIT reward capture — guarded broadcast package (Cardano mainnet)

**Verdict:** GO · `capital_gated` (minimum viable capital > $500; at $500 net is negative **−$0.083/epoch**; breakeven after fees ≈ **$816**; net ≥ $5/epoch needs ≈ **$22,039**; at 1.5M ADA ≈ $189,098 net ≈ **$24.87/epoch** gross of opportunity cost, **$22.07** after 5% opportunity cost on the observed 2h35m lock; asymptotic cap ≈ **$50.46/epoch**). Full derivation in `../REPORT.md`.

Safe by default: without `--broadcast`, `atrium_jit.py` only reads public Koios state, verifies deployed script hashes/state, computes exact-integer economics, and prints the exact `cardano-cli` command. Nothing is signed or submitted. No keys or secrets are stored here — env var names only.

## Files

- `atrium_jit.py` — chain-native Cardano client: live Koios preflight (tip, BasketState UTxO/datum, 50 StakePool UTxOs/counters, lock state, address network id=1 check, local script hash check), exact-integer model, unsigned `cardano-cli transaction build` command generator, guarded `sign`/`submit` path.
- `run.sh` — guarded wrapper: default dry-run; `--broadcast` requires `CONFIRM_BROADCAST=YES`, `CARDANO_SIGNING_KEY_FILE`, `CARDANO_NODE_SOCKET_PATH`, `cardano-cli`.
- `scripts/basket_validator.plutus` — deployed PlutusV2 basket validator (CBOR-wrapped, hash `6d50ac9bbaa793fa5192a58ff40a5e2899b0cdc184618d0a1f024bd6`, verified by script).
- `scripts/basketTokenMP.plutus` — deployed DIFFUSION minting policy (CBOR-wrapped, hash `5ff54dd03373636ecc9930a87dfe100edbba4d5a81b789aad54315ef`, verified by script).

## Environment variables (names only)

| Variable | Required for | Purpose |
|---|---|---|
| `CARDANO_ADDRESS` | all | Your Shelley mainnet bech32 address (`addr1...`; network id must be 1) |
| `CARDANO_SIGNING_KEY_FILE` | `--broadcast` only | Path to your local `.skey` payment signing key file (outside repo); never paste key contents |
| `CARDANO_NODE_SOCKET_PATH` | `--broadcast` only | Local `cardano-node` socket path for `cardano-cli` tip/build/submit |
| `CONFIRM_BROADCAST` | `--broadcast` only | Must be exactly `YES` |
| `CARDANO_COLLATERAL_TX_IN` | optional | Explicit pure-ADA collateral UTxO `<txhash>#<index>` |
| `CARDANO_CLI_BIN` | optional | Path to `cardano-cli` (default `cardano-cli`; v10+ recommended) |
| `KOIOS_URL` | optional | Public Koios base URL (default `https://api.koios.rest/api/v1`, keyless) |
| `ATRIUM_WORKDIR` | optional | Scratch dir for pparams/unsigned/signed tx files (default `/tmp/atrium_ex25`) |

Prerequisites for broadcast: `cardano-cli`/`cardano-node` (not installed in this workspace; unsigned build/sign/submit was therefore **UNVERIFIED** here — preflight/model and exact plan were verified live) and Python 3.8+. Dry-run needs no Cardano tooling.

## Target constants (live at pinned tip, 2026-12-22)

| Role | Value |
|---|---|
| Basket validator (payment script) | `6d50ac9bbaa793fa5192a58ff40a5e2899b0cdc184618d0a1f024bd6` (PlutusV2, 14,011 CBOR bytes; local hash verified) |
| BasketState UTxO | `bd60cb669b772fd1332718b9d837c4d601353a5613d184bc0d0e1a77887c793c#0` at `addr1w9k4ptymh2ne87j3j2jclaq2tc5fnvxdcxzxrrg2rupyh4s28yzay` (2 ADA + 1 BasketState token) |
| State datum | `d77fd0295630b6c625b6a648f69d94db0904b6b78f802884b07f9bc404a21d2b`: `exRate [1517073346066, 1485294850871]`, `numOfStakePoolUTxOs 50`, `lock = Unlocked(1797806662000)`, `pledgeLock = Unlocked(0)`, `adminPkh c976...889e` |
| DIFFUSION token | policy `5ff54dd03373636ecc9930a87dfe100edbba4d5a81b789aad54315ef`, asset name hex `446966667573696f6e` ("Diffusion"), 6 dp, supply 1,485,194,850,871 base units |
| StakePool token | policy `f91c399aa9d544edc8059d4856acdbd8331f462cdcbd56733d6a8518`, asset name hex `5374616b65506f6f6c`, supply 50 (one per stake-pool UTxO) |
| State one-shot policy | `829737f206c685c4387985124d4c16c6598764ac459dc4b1c350ed83`, asset `4261736b65745374617465` |
| 50 stake-pool UTxOs | payment credential `6d50ac...bd6`, total `1,517,073,346,066` lovelace (1,517,073.346066 ADA); counter sum `1,485,294,850,871` |

Explorer: `https://cardanoscan.io/transaction/bd60cb669b772fd1332718b9d837c4d601353a5613d184bc0d0e1a77887c793c`, `https://cardanoscan.io/address/addr1w9k4ptymh2ne87j3j2jclaq2tc5fnvxdcxzxrrg2rupyh4s28yzay`, `https://adastat.net/transactions/bd60cb669b772fd1332718b9d837c4d601353a5613d184bc0d0e1a77887c793c`. Bridge/funding routes: see report §2 (primary Kraken ETH→ADA withdrawal fee 1 ADA min 5 ADA; WanBridge Cardano routes live since 2026-11-17; see https://bridge.wanchain.org).

## Exact commands

```bash
cd execution-campaign/reports/EX-25-atrium-diffusion-jit-stale-rate/broadcast

# 1) Read-only live preflight (no key, no tx build)
CARDANO_ADDRESS=<your-addr1-mainnet-address> ./run.sh preflight

# 2) Dry-run deposit plan + economics + exact cardano-cli command (default, no signing)
CARDANO_ADDRESS=<your-addr1-mainnet-address> ./run.sh deposit --dry-run --deposit-ada 1500000

# 2b) If cardano-cli is installed locally, attempt an UNSIGNED build (no signing/submit):
CARDANO_ADDRESS=<your-addr1-mainnet-address> ./run.sh deposit --dry-run --deposit-ada 1500000 --build-unsigned

# 3) Broadcast deposit (only after reviewing dry-run; key path via env, never stored)
CARDANO_ADDRESS=<your-addr1-mainnet-address> \
CARDANO_NODE_SOCKET_PATH=/path/to/node.socket \
CARDANO_SIGNING_KEY_FILE=/path/to/payment.skey \
CONFIRM_BROADCAST=YES ./run.sh deposit --broadcast --deposit-ada 1500000

# 4) After admin UpdateExRate + Unlock (~2h35m after lock; observed epoch-675 schedule):
CARDANO_ADDRESS=<your-addr1-mainnet-address> ./run.sh withdraw --dry-run
CARDANO_ADDRESS=<your-addr1-mainnet-address> \
CARDANO_NODE_SOCKET_PATH=/path/to/node.socket \
CARDANO_SIGNING_KEY_FILE=/path/to/payment.skey \
CONFIRM_BROADCAST=YES ./run.sh withdraw --broadcast
```

`--deposit-ada` is the ADA amount to deposit (e.g. `1500000` = 1.5M ADA; at $500 budget only `3966.19` ADA fits, which loses money after fees). `--burn-tokens` optionally burns a partial DIFFUSION balance on withdraw.

## Expected output (dry-run at pinned state)

`preflight` prints pinned tip block/hash/slot/epoch/time, `CHAIN CHECK OK: Cardano mainnet network id=1; basket script ... hash verified; state UTxO ... datum ...`, decoded exRate/lock/pledge, live sum V/counters, and `PREFLIGHT OK: basket Unlocked; script hashes match deployed hashes; no transaction built.`

`deposit --dry-run --deposit-ada 1500000` prints exact plan:
- `minted_diffusion_base = floor(L * den / num)` = **1,468,579,144,234** base units (1,468,579.144234 DIFFUSION) for L=1,500,000 ADA;
- `new_V = 1,517,073,346,066 + L + 400,289,022`, `new_N = 1,485,294,850,871 + T`;
- expected `withdraw_lovelace = 1,500,199,011,911` (1,500,199.011911 ADA), gross **+199.011911 ADA**; net after ~1.7 ADA fees and 5% opportunity cost on 2h35m lock ≈ **+175.104 ADA** (≈$22.07; gross-of-opportunity USDC value $25.09; see report).
- exact unsigned `cardano-cli transaction build --mainnet ...` command; writes `pparams.json`, datum/redeemer CBOR files to workdir; **no signing/submission**.

For $500 budget (`--deposit-ada 3966.19`): minted 3,883,108,421 base units; gross profit 1.043773 ADA ($0.132); net after 1.7 ADA fees **−$0.0827** (negative).

## Abort conditions (script hard-stops)

- `CARDANO_ADDRESS` not bech32 / checksum invalid / network id != 1 (mainnet chain-id check); `cardano-cli` always invoked with `--mainnet`.
- Basket state UTxO count != 1, mismatch between stake-pool UTxO count and `numOfStakePoolUTxOs`, local `.plutus` script hash mismatch against deployed `6d50...` / `5ff54...`.
- Basket currently `Locked` (MkPLocked constructor 0) before `lockedAt + maxLockDuration (24h)`; or pledge lock locked. Note: after maxLockDuration anyone can submit `SwitchBasketLock` unlock; this package does not build that admin/permissionless unlock tx and aborts with exact timestamp.
- Insufficient funding/collateral pure-ADA UTxO; deposit amount <= 0; withdraw with no DIFFUSION tokens; selected stake-pool UTxO cannot pay withdrawal and retain min ADA.
- `--broadcast` without `CONFIRM_BROADCAST=YES`, `CARDANO_SIGNING_KEY_FILE`, `CARDANO_NODE_SOCKET_PATH`, `cardano-cli`, or protocol params; `cardano-cli query tip --mainnet` failure.
- Cardano dry-run/build requires `cardano-cli` v10+; flag names (`--tx-in-datum-cbor-file`, `--tx-out-inline-datum-cbor-file`, `--tx-in-reference`, `--mint-redeemer-cbor-file`) should be checked against your installed version. **UNVERIFIED** in this workspace because `cardano-cli`/`cardano-node` is not installed; preflight/model is live-verified.

## Private-mempool / ordering route

Cardano has **no global public mempool and no Flashbots-style private RPC**: each block-producing node keeps a local mempool; submitted transactions gossip to peers, and a stake-pool slot leader picks transactions from its local mempool (arrival-order FIFO default; CIP-0183 conflict-based fee priority proposed 2026). There is no builder private endpoint. Mitigation: submit via your own relay / direct to a reliable stake-pool node (or Blockfrost submit API / Koios `submittx` at `https://koios.cardano-tools.io/api/v1/submittx` / `https://submit.cardano-tools.io/api/submit/tx`), submit close to the observed pre-lock window with validity bounds within `maxTxValidityDuration=600 s`, and keep the deposit simple. A mempool observer/stake-pool operator could theoretically front-run with their own deposit before the admin lock; the admin lock tx is privileged and cannot be manufactured by the attacker. Copycat risk is bounded by the short pre-lock window and the tiny profit per capital. Full analysis in `../REPORT.md` §3.

## Wallet / key safety

- Key file path (not contents) only via `CARDANO_SIGNING_KEY_FILE`; never copy `.skey` into the repo or report.
- Dry-run needs no key. All chain reads are public keyless Koios; no key-bearing RPC URL is embedded.
