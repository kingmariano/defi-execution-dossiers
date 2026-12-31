# OGX (Organix) — `transferstle` bypasses the OGX collateral lock, enabling repeated unbacked OUSD issuance

- **Campaign / wave:** remaining-defi-categories, Wave 34, Agent 05 (target A)
- **Slug / queue rank:** `ogx` / 1657
- **Category / track:** Synthetics / `basis-options`
- **Chains:** EOS mainnet (`aca376f2…e906`) — primary; BSC OGX ERC20 is a separate token family (not affected by this path)
- **Verdict:** **EXTRACTABLE** — confidence **MEDIUM** (exact-WASM local reproduction; mainnet oracle rates are stale, gating issuance until refreshed)
- **Dossier status:** unassigned EX number (parent assigns from EX-01)

## 1. Protocol and addresses

OGX (Organix) is an EOS Antelope synthetic-asset issuance protocol. The `core.ogx` contract mints synths (`OUSD`, `OBTC`, `OEOS`, …) against OGX collateral, with the issuer's OGX intended to be locked while debt is outstanding. Verified mainnet code accounts (EOS `get_code_hash`; wasm SHA-256 equals code hash; state pinned at EOS head block **538,208,029**, 2026-12-28T01:20:26Z):

| Account | Role | code_hash (sha256) |
|---|---|---|
| `core.ogx` | synthetic engine / token contract | `8056c9df22aad6e91cd65caa78281cd22983e9b022387d8e1e6ffbb9dabda0c7` |
| `log.ogx` | event log | `0dfaa58e494cbfa40b06be5e8c06f18655a1380bc4c1075ab53fc6e7e4029bd6` |
| `pools.ogx` | liquidity / escrow | `9a2026181fd8b863f580b8cd4c2dae5470c545b85097bc86a1652e7c3b902220` |
| `organixtoken` | legacy token | `f6a2939074d69fc194d4b7b5a4d2c24e2766046ddeaa58b63ddfd579a0193623` |
| `switch.ogx` | old→new OGX switch | `3ecf74ec4ec73854930aa13246192013d9c3fb8aeb6c092ac4695511e673c375` |

Value-holding EOS accounts at the pin: `synth.ogx` 23,626,391.03701771 OGX; `reward.ogx` 20,226,760.35696347 OGX; `pools.ogx` 5,823,070.80622297 OGX; `switch.ogx` 456,377.81352716 OGX; `admin.ogx` 12,590,671.20857113 OGX; `fee.ogx` 50,949.22971106 OUSD; `organixtoken` 4.4444 OUSD. Synth supplies: OGX 213,905,593.80134227; OUSD 1,293,762.75962781; OBTC 2.30920625; OEOS 171,664.55399769. Authorities: `core.ogx` active = threshold-1 key `EOS5FvkeUWSrJ1nj8AqNkpcUrKJtpnTG7RRnfh9jNAqLWec32wi1G` + `core.ogx@eosio.code` + `pools.ogx@eosio.code`; `organixtoken`/`ogxmarketing` key `EOS77f1D5xApr9RaE7vS6ZDqWb9HteXhakoHgU6GZV6RzFu4tzTSR`; accounts `synth/reward/fee/dist/burn/log` delegate `core.ogx@eosio.code`.

BSC family (separate, no bridge to core.ogx observed): OGX ERC20 `0xe74D730C3DDeadA91Eadd74E0EF49dC6F9b56603` (name “Organix Network Token”, symbol OGX, 18 decimals, totalSupply 168,255,702.114086, owner `0x0d86508cb516f48396039757f9f4a6265684e35b`, 3,715 bytes) and PancakeSwap V2 pair `0x28E11051fCfA33722B7f6514cAbBf1494f6E08B7` (factory `0xcA143Ce32Fe78f1f7019d7d551a6402fC5350c73`, WBNB/OGX, reserves 12.06082598 WBNB / 12,201,979.41751586 OGX at BSC block 141,896,066). There is no EVM issuance/lock logic; the bug lives in EOS `core.ogx`.

## 2. Bug

`core.ogx::transfer(from,to,quantity,memo)` correctly enforces the collateral lock: an account with outstanding synth debt cannot move the OGX that backs that debt. The sibling legacy entry point **`core.ogx::transferstle(from,to,quantity,memo)`** (same argument shape, requires `auth(from)`) calls the generic transfer helper **without the staked/escrowed OGX lock check** (decompiled handler `f_ef`→`f_hl` settles/forwards to the generic transfer `f_gl`; `transfer` goes through `f_uh`→`f_gl` which rejects with `cannot transfer staked or escrowed OGX`). It has no extra authority requirement and is callable by any account holding OGX.

**Coupled state broken:** `accounts[account].OGX` (collateral) ↔ `issuancedata` / account synth debt and `debtledger` (obligation) ↔ `transfer` lock guard. `transferstle` mutates the OGX balance (reduces sender) without updating the debt obligation or preserving the lock constraint; the recipient can immediately issue synths against the received OGX, so the same OGX collateral is reused to back multiple debts.

## 3. Path and reproduction

Standalone local PoC: `research/campaigns/remaining-defi-categories/waves/wave_34/work/ogx/fuzz/poc_transferstle.sh` (run locally; starts a fresh Leap v5.0.3 `nodeos`, deploys the exact mainnet WASM and verifies all five code hashes, initializes `core.ogx` with mainnet parameters/fresh oracle rates, issues 100,000 OGX to a treasury model `attacker`, executes the attack, stops nodeos). Evidence: `work/ogx/evidence/poc_transferstle.log` and `poc_result.json`.

1. `issurmsynths(attacker)` on 100,000 OGX (rate $0.00149168, issuance ratio 12.5%) mints **18.64600000 OUSD** to attacker.
2. Normal `transfer(attacker, user1, 90000 OGX)` **reverts**: `cannot transfer staked or escrowed OGX, 0.00000000 OGX`.
3. `transferstle(attacker, user1, 90000 OGX)` **succeeds**: attacker keeps 10,000 OGX + 18.646 OUSD, user1 receives 90,000 OGX.
4. `issurmsynths(user1)` mints **16.78140000 OUSD** against the same 90,000 OGX; `transferstle` passes 90,000 OGX to `user2`, leaving user1 with **0 OGX + 16.7814 OUSD** (undercollateralized); user2 mints another **16.78140000 OUSD**; the same collateral passes to `user3`, who mints another **16.78140000 OUSD**.
5. `issuesynths(attacker, 1 OUSD)` now reverts `Amount too large` — attacker is left with 10,000 OGX against 18.646 OUSD (required collateral ~100,000 OGX at 12.5%), proving the undercollateralization on the same state.

Final local state: OUSD supply 68.99020000 (from 0), OGX 200,000; attacker 10,000 OGX/18.646 OUSD, user1 0/16.7814, user2 0/16.7814, user3 90,000/16.7814. Each additional fresh account receiving the same 90,000 OGX can mint another 16.7814 OUSD, so issuance is unbounded in the number of accounts (limited only by OGX supply held by attacker, DEX liquidity and transaction costs).

Mainnet state snapshot and code hashes: `work/ogx/evidence/mainnet_state.json` (EOS head 538,208,029). Mainnet `currrundrate` is stale: OGX rate `149168` timestamp 1,705,494,099 (2024-01-17), OUSD `100000000` timestamp 1,606,288,382 (2020-11-25), latest list update 1,722,129,992 (2024-07-28), rate_stale_period 604,800 s — so `issurmsynths`/`issuesynths`/`exchange` currently revert `A synth or OGX rate is stale`. `transferstle` does not read rates and remains live today. **Gate/trigger:** one oracle refresh (the admin/`core.ogx` authority updating rates, or an already-fresh state before 2024-07-28 / at a fork where rates were refreshed) re-enables the full exploit; no other precondition is required. This is the reason confidence is **MEDIUM** rather than HIGH for immediate mainnet realization.

## 4. Economics

- Linear scaling: at the pinned OGX rate ($0.00149168), 100,000 OGX = $149.168 collateral value → 12.5% issuance ratio = **$18.646 OUSD per hop**; 90,000 OGX = $134.2512 → $16.7814 OUSD per hop. The attacker only needs one OGX balance and fresh accounts (EOS account creation/RAM is cheap).
- Extractable external value is limited by exit liquidity for unbacked OUSD/synths. At snapshot: Defiswap `defisswapcnt` holds 147,801.60 OUSD; Defiswap OUSD/USDT market id 637 = **42.0324 USDT / 128,155 OUSD**; Defiswap OGX/OUSD id 663 = **258,900.839 OGX / 19,645.233 OUSD**; Defibox OGX/OUSD pair 887 is dust (1.73 OGX / 0.056 OUSD); Defibox USN/OUSD pair 885 is dust (0.0438 USN / 274.09 OUSD). OGX itself trades on Defiswap EOS/OGX id 636 (3,440.8962 EOS / 1,715,562 OGX) and Defibox pair 878 (4,150.8529 EOS / 2,070,691 OGX).
- Conservative immediate stable exit: **~42.03 USDT** from draining the OUSD/USDT pool (requires enough OUSD; 12.5% per hop means multiple hops or a larger OGX collateral base, or repeated hops to accumulate OUSD, and price impact), plus low-hundreds USD at most through OGX/EOS pools. `finding.net_usd` uses 42.03 direct USDT-side liquidity as the conservative measurable figure; not a protocol-treasury drain (the protocol's 47M+ OGX sit in accounts not transferable by `transferstle` because it requires `auth(from)`), but unbacked OUSD dilutes all OUSD holders and extracts DEX counterparties.
- There is no capital lockup beyond buying/holding one OGX balance (it can be reused across hops); EOS CPU/NET/RAM costs are negligible.

## 5. Risks / caveats

- Mainnet rates are stale (see Gate); no mainnet exploit is claimed without a rate refresh. `transferstle` today can already move locked OGX (state change with zero oracle dependency), which is itself the invariant break.
- Local PoC initializes `core.ogx` state via the local `core.ogx@active` key (model setup only on a local node); rate was set to the exact last mainnet value `149168`, amounts and issuance ratio match mainnet. No mainnet transactions were sent; all work is read-only off local nodeos.
- `transferstle` requires `auth(from)` so an attacker cannot move third-party locked OGX; the exploit uses attacker-owned accounts and is a self-contained unprivileged sequence.
- EOS legacy `switch.ogx`/`organixtoken` and BSC OGX token are separate code families and were checked; no bridge/bug path connects them to `core.ogx` lock accounting in evidence.

## 6. Suggested fix and falsifier

- **Fix:** make `transferstle` route through the same lock check as `transfer` (call `f_uh`/the guard used by `transfer` before `f_gl`), or deprecate `transferstle` by requiring core authority; add invariant test `OGX_balance(after_transfer(S, to)) >= collateral_required(debt_of_S)` for every OGX outbound path.
- **Falsifier:** an on-chain observation at/after EOS block 538,208,029 that `transferstle` contains the same locked-collateral check as `transfer` (e.g., mainnet `transferstle` reverts `cannot transfer staked or escrowed OGX` after a fresh-rate `issurmsynths`), or that a fresh-rate `transferstle`-then-`issurmsynths` sequence does not mint additional OUSD per fresh recipient, would overturn this EXTRACTABLE verdict.
- **Reproduce:** `bash research/campaigns/remaining-defi-categories/waves/wave_34/work/ogx/fuzz/poc_transferstle.sh` (needs `nodeos`/`cleos` on PATH; output ends with `=== POC COMPLETE ===`; code hashes printed for all five contracts). Evidence: `work/ogx/evidence/poc_transferstle.log`, `work/ogx/evidence/poc_result.json`, `work/ogx/evidence/mainnet_state.json`.
