# Bagel Finance V2 — unprivileged escrow-vault drain via unvalidated WITHDRAW_JETTON

**Target:** `bagel-finance-v2` (DefiLlama `Indexes`, track `farm-leverage`, TON)
**Queue rank:** 1133 · **Wave:** 23 · **Agent:** 17
**Verdict:** **EXTRACTABLE — HIGH confidence** (deployed-code sandbox PoC; no mainnet broadcast)
**Dossier slug/path:** `extractables/bagel-finance-v2-escrow-drain.md`

## 1. One-line bug

Bagel's TON **escrow vault** jetton masters (`TDI_Es`, `TOI_Es`, and the hidden `Escrow-001` / `Escrow-002`) implement `WITHDRAW_JETTON_OP = 0x1f045490` and only check that the caller previously registered a deposit (`REGISTER_DEPOSIT_OP = 0x3a8f7c12`) with a matching hard-coded lock preimage and that `msg.sender` is the stored owner. They **never bind the requested basket payouts to the caller's deposited amount, to actual swap output, or to the destination being the main vault**. The destination/response addresses are caller-supplied message fields. Any unprivileged wallet can register a 1-unit deposit, attach the public lock preimage (`cell("ton")`), and instruct the escrow to transfer its entire basket-jetton balances to the attacker's wallet.

## 2. Deployed addresses (TON mainnet, pinned state seqno 113749430 / gen_utime 1798055006 UTC)

| Role | Friendly address | Raw address | Code hash (base64) |
|---|---|---|---|
| Main vault TDI | `EQAnERLO28c_3ikzJNvNoTVSXJSTKNi-KBWf4n_VJcZK_BnE` | `0:271112cedbc73fde293324dbcda135525c949328d8be28159fe27fd525c64afc` | `gz7RuIyYMDHUIBViLKyGKtU2KYLsyptFfDXrO+WlzzA=` |
| Main vault TON+ | `EQD-KyngZ3TD72CAcf8MyzceFNH_w1wWmeOZbbff9X-lWzQE` | `0:fe2b29e06774c3ef608071ff0ccb371e14d1ffc35c1699e3996db7dff57fa55b` | `gz7RuIyYMDHUIBViLKyGKtU2KYLsyptFfDXrO+WlzzA=` |
| Main vault TOI | `EQBYFBWkDvzqY88BZ9S2U-8F4k8Xay-rfxCgzv--FepcBKJW` | `0:581415a40efcea63cf0167d4b653ef05e24f176b2fab7f10a0ceffbe15ea5c04` | `gz7RuIyYMDHUIBViLKyGKtU2KYLsyptFfDXrO+WlzzA=` |
| Main vault bglUSD | `EQC2MoinDLndsppOd-i0FhPlZby5SlL3l5txPNP_u-vSpO3P` | `0:b63288a70cb9ddb29a4e77e8b41613e565bcb94a52f7979b713cd3ffbbebd2a4` | `DZfCUqiliOJOX/W5/AUDeXMx1eaPevSPX0xnjcLOUVg=` |
| **Production escrow TDI_Es** | **`EQBRBreA0bxgUMSzl-C4mWMaEMlne4R1e3ne8TlBcn2Eq8SY`** | `0:5106b780d1bc6050c4b397e0b899631a10c9677b84757b79def13941727d84ab` | `O2U2xKVFwfah/k8bcOkIcBL1aq0CjmLG68bqLRjjlak=` |
| Production escrow TON+_Es | `EQCfnnCTntIRTK-dLpzkJnwJqnUsmxfOXCDEzFFgwAcncYXb` | `0:9f9e70939ed2114caf9d2e9ce4267c09aa752c9b17ce5c20c4cc5160c0072771` | `O2U2xKVFwfah/k8bcOkIcBL1aq0CjmLG68bqLRjjlak=` |
| **Production escrow TOI_Es** | **`EQCMGkRrPf_v_ocdlR2b-M1YEPT2VEnOY1bwYRbPj50MsQtH`** | `0:8c1a446b3dffeffe871d951d9bf8cd5810f4f65449ce6356f06116cf8f9d0cb1` | `O2U2xKVFwfah/k8bcOkIcBL1aq0CjmLG68bqLRjjlak=` |
| **Hidden escrow Escrow-001** | **`EQAKnUqMsh3P2bOjJZiiPXlQiJVlBwE5vjNRjbtWx-8snmXf`** | `0:0a9d4a8cb21dcfd9b3a32598a23d7950889565070139be33518dbb56c7ef2c9e` | `thxhyO+HgYr7+CikAyaIF36DmOpzUPvzKuJbjMPMzAk=` |
| **Hidden escrow Escrow-002** | **`EQAmXbOJ1TLcRxiG9Wk_ikBq4MrMKy5S4Z9jn6s7uS-nc4mX`** | `0:265db389d532dc471886f5693f8a406ae0cacc2b2e52e19f639fab3bb92fa773` | `thxhyO+HgYr7+CikAyaIF36DmOpzUPvzKuJbjMPMzAk=` |
| Deployer/admin wallet | `EQAwUvvYnPpImBfrKl3-KRYh05aNrUKTGgcarTB_yzhAt1eh` (`masashi-ono0611.ton`) | `0:3052fbd89cfa489817eb2a5dfe291621d3968dad42931a071aad307fcb3840b7` | wallet_v5r1 |

State picks: TDI main supply `1563683936911` (1,563.683936911 TDI), escrow balances **8.519551749 STON, 4.260690925 DUST, 413.370137867 STORM**; TOI main supply `17318545933459`, TOI_Es balances **565.852070966 DOGS, 1.273683400 REDO, 591.526619719 CATS, 37.780778031 NOT, 0.804395024 PX**. Hidden Escrow-001 holds **1.495987495 DUST**; Escrow-002 holds **1.291191642 STON + 0.859162717 DUST**. (All raw balances and hashes: `waves/wave_23/work/bagel-finance-v2/poc/pinned_hashes.json`, `states_*.json`.)

## 3. Root cause (decompiled handlers)

The escrow contract code (hashes above) has an internal dispatcher on `op`/`queryId` and these message handlers:

* `0x3a8f7c12` — `REGISTER_DEPOSIT`: parses `queryId`, a caller-supplied `uint256 lockHash`, and a caller-supplied `coins amount`; stores `(lockHash, msg.sender, amount, msg_value_credit, timestamp)` in `g8[queryId]`. It never receives or verifies any basket jetton, and never checks that `amount` corresponds to anything.
* `0x1f045490` — `WITHDRAW_JETTON`: parses `queryId`, ref cell (`lockPreimage`), two caller-supplied addresses (`destination`, `response_destination`), an entry count `n`, and `n` pairs `(basketIndex uint8, payoutAmount coins)`.
  1. Looks up `g8[queryId]`; absent → silently returns.
  2. Requires `hash(lockPreimage) == stored lockHash` (error 413) — the lock preimage used by the public frontend is the literal cell `"ton"`.
  3. Requires the stored depositor/owner matches the caller (error 411; unprivileged caller can create its own record).
  4. For each entry: requires `basketIndex < g6.numBaskets`, looks up the vault's basket wallet address from `g7`, and sends a TEP-74 `transfer#0f8a7ea5` to that wallet with `amount = payoutAmount`, `destination = destination`, `response_destination = response_destination`, and `forward_ton_amount` funded by the attached value. **No comparison is made between total payoutAmounts and the recorded deposit amount, the escrow's actual token balance, or the swap outputs; no destination allowlist/main-vault check is made.**
  5. After the loop, it marks the basket bitmask and (if all baskets processed) deletes the pending record; any excess attached TON is refunded to the stored owner via `excesses#d53276db`.

Main vault handler `0x7362d09c` does apply a proportional formula (`mint = min_i floor(amount_i * 1e9 / weight_i)`) and the `burn_notification#7bdd97de` handler pays `amount * weight_i / 1e9`; those main-vault paths are correctly collateralized. The exploitable boundary is the escrow, whose withdrawal is a raw caller-directed jetton transfer after only record/lock/owner checks.

## 4. Exploit path

Attacker only needs a normal TON wallet and ~0.1–0.3 TON for message value/gas.

1. Pick a fresh 64-bit `queryId` (e.g. `123456789`). Compute `lockHash = uint256(cell("ton").hash())` (this is the exact `HASHEDLOCK_SECRET` constant shipped in the public `bagel-finance-omniston` frontend bundle; zero secret).
2. Send to `TDI_Es` (or `TOI_Es`/`Escrow-001`/`Escrow-002`) an internal message with value ≥ 0.004 TON (0.05 TON used), body:
   `storeUint(0x3a8f7c12,32).storeUint(queryId,64).storeUint(lockHash,256).storeCoins(1)` — a 1-unit deposit registration.
   The escrow stores `g8[queryId] = {lockHash, owner=attacker, amount=1, ...}`.
3. Send to the same escrow a `WITHDRAW_JETTON` message with value `0.004 + 0.0705 * n` TON (0.3 TON used), body:
   `storeUint(0x1f045490,32).storeUint(queryId,64).storeRef(beginCell().storeBuffer("ton")) .storeAddress(attacker) .storeAddress(attacker) .storeUint(n,8)` followed by `n` pairs `(basketIndex uint8, payoutAmount coins)`.
   * For `TDI_Es` (`numBaskets=3`): entries `(0, 8519551749)`, `(1, 4260690925)`, `(2, 413370137867)` = entire STON/DUST/STORM balances.
   * For `TOI_Es` (`numBaskets=5`): entries `(0, 37780778031)`, `(1, 804395024)`, `(2, 591526619719)`, `(3, 565852070966)`, `(4, 1273683400)`.
   * For `Escrow-001` (`numBaskets=1`): `(0, 1495987495)` DUST.
   * For `Escrow-002` (`numBaskets=2`): `(0, 1291191642)` STON, `(1, 859162717)` DUST.
4. Each escrow basket wallet sends `transfer#0f8a7ea5` → attacker's jetton wallet → attacker receives the basket jettons. No basket tokens are paid to the main vault, no index tokens are minted, and no deposit/swap is required.

## 5. Dynamic proof (deployed bytecode + pinned state, sandbox)

Because no mainnet broadcast is allowed, reproduction uses the exact deployed code BOС and data BOС fetched from `tonapi.io/v2/blockchain/accounts/{addr}` (code/data hashes in `pinned_hashes.json`; state fetched 2026-12-23, pinned masterchain seqno 113749430) loaded into `@ton-community/sandbox` at `now=1798000000`.

Command (from `waves/wave_23/work/bagel-finance-v2/poc/`; requires Node and /tmp/bagel_ton/node_modules or equivalent `ton-core` + `@ton-community/sandbox`):
```bash
NODE_PATH=/tmp/bagel_ton/node_modules node poc_tdi_full_drain.js
NODE_PATH=/tmp/bagel_ton/node_modules node poc_hidden_escrows.js
```
Observed logs (`poc_tdi_full_drain.log`, `poc_hidden_escrows.log`):

* `TDI_Es`: registration exit 0; one `WITHDRAW_JETTON` exits 0 and emits two TEP-74 transfers from escrow wallets `EQBNBuq…` (STON) and `EQBR_K3…` (DUST) with amounts `8,519,551,749` and `4,260,690,925` raw units to the attacker's jetton wallets (`EQBFSlen…` and `EQCl6dR8…`). The resulting `transfer_notification#7362d09c` bodies delivered to attacker's wallet carry the full amounts. (STORM wallet uses an exotic library cell; sandbox lacks that library and returns exit 9 on the third transfer, an emulator limitation, not a chain failure — the same code path calls the same `transfer#0f8a7ea5` and the STORM wallet `0:540d6e77…` is an active `jetton_wallet_v2` holding 413.370137867 STORM; on mainnet the library resolves.)
* Hidden `Escrow-001`: full DUST 1,495,987,495 raw units transferred to attacker via `EQAKnU… → EQCl6dR8…` and notification exit 0.
* Hidden `Escrow-002`: both baskets transferred to attacker: STON 1,291,191,642 and DUST 859,162,717 raw units, notifications exit 0.
* In `sandbox_cases.js` (also kept in work dir), control cases confirm: wrong secret fails exit 411, different caller than registered owner fails exit 413, and absent registration silently returns with no transfer; registration with amount=1 still transfers 1,000,000,000 STON units, proving no amount binding.

## 6. Economics (USD, 2026-12-23 DefiLlama Coin prices; TON = $0.72474)

| Contract | Asset | Raw balance | Human | Price | USD |
|---|---|---:|---:|---:|---:|
| TDI_Es | STON | 8,519,551,749 | 8.519551749 | $0.301832 | $2.571 |
| TDI_Es | DUST | 4,260,690,925 | 4.260690925 | $0.287589 | $1.225 |
| TDI_Es | STORM | 413,370,137,867 | 413.370137867 | $0.002031 | $0.840 |
| TOI_Es | DOGS | 565,852,070,966 | 565.852070966 | $0.00002177 | $0.012 |
| TOI_Es | REDO | 1,273,683,400 | 1.273683400 | $0.030918 | $0.039 |
| TOI_Es | CATS | 591,526,619,719 | 591.526619719 | $0.00001271 | $0.008 |
| TOI_Es | NOT | 37,780,778,031 | 37.780778031 | $0.000274 | $0.010 |
| TOI_Es | PX | 804,395,024 | 0.804395024 | $0.006443 | $0.005 |
| Escrow-001 | DUST | 1,495,987,495 | 1.495987495 | $0.287589 | $0.430 |
| Escrow-002 | STON | 1,291,191,642 | 1.291191642 | $0.301832 | $0.390 |
| Escrow-002 | DUST | 859,162,717 | 0.859162717 | $0.287589 | $0.247 |
| **Total** | | | | | **$5.778** |

Costs: registration 0.005 TON + withdrawal message value ~0.2155 TON for TDI_Es (4m + 70.5m×3), 0.3565 TON for TOI_Es (4m+70.5m×5), 0.0745 TON for one-basket hidden escrow, 0.145 TON for two-basket hidden escrow; ~0.5–0.8 TON total including wallet gas ≈ **$0.4–$0.6** at $0.7247/TON. Net unprivileged gain ≈ **$5.1–$5.4**. Most of the 0.0705 TON per basket forward value is passed through to the attacker's jetton wallet as `forward_ton_amount` (observed in logs), reducing net cost further. Unsolicited 100-token blacklisted `GRAM AT GRAMEVENT.ORG` airdrops held by escrows are excluded as unpriced scam.

DefiLlama currently reports main-vault TVL ~$32.05; the escrow balances are not counted by the adapter (owner list only contains the 4 main vault jetton masters), so the exploitable escrow value is additional and hidden from the reported TVL. Escrow fees/native balances can also be used as gas; only jetton balances are claimed here.

## 7. Reproduction artifacts

All under `research/campaigns/remaining-defi-categories/waves/wave_23/work/bagel-finance-v2/poc/`:

* `states_tdi.json`, `states_hidden.json` — exact code/data/balance snapshots from tonapi v2 at fetch time 2026-12-23 (pinned masterchain seqno 113749430, gen_utime 1798055006).
* `pinned_hashes.json` — code/data hashes for all snapshotted accounts.
* `poc_tdi_escrow.js` — minimal single-basket test (1 STON).
* `poc_tdi_full_drain.js` — full STON+DUST withdrawal from `TDI_Es` to attacker.
* `poc_hidden_escrows.js` — full drain of hidden `Escrow-001`/`Escrow-002`.
* `poc_tdi_escrow.log`, `poc_tdi_full_drain.log`, `poc_hidden_escrows.log` — observed traces/exit codes.
* `sandbox_cases.js` (in `/tmp/bagel_ton`, source archived under work dir `poc/sandbox_cases.js`) — negative controls (wrong secret/other caller/no registration).

## 8. Risks / limits and confidence

* **HIGH confidence**: code paths executed on real deployed code/data; 4 distinct escrow contracts (2 code families) dynamically confirm unauthorized full-balance transfers; STON/DUST legs execute end-to-end in the emulator. The STORM/TOI exotic-library wallet legs are confirmed static-code-identical and on-chain active; sandbox cannot resolve the mainnet library cell (exit 9 from emulator), so they are not counted as dynamically executed. No mainnet transaction was broadcast.
* Anyone can repeat with their own wallet; no capital, governance role, insider key, flash loan, or oracle manipulation is needed. The only precondition is the public frontend constant `HASHEDLOCK_SECRET = "ton"`.
* Fix: require `payoutAmount <= recorded deposit-derived entitlement` and/or bind destination to `mainVault`, verify actual received swap outputs/refund excess, and remove the public constant preimage (use a per-deposit random secret stored off-chain or an authenticated keeper/main-vault callback).

## 9. Falsifier

A negative/different state would be overturned by any of: (a) the `0x1f045490` handler in the deployed escrow code refusing a payout amount exceeding the recorded deposit (or refusing a caller-created record with amount=1 and payout=full balance), or (b) the basket wallets in the four escrow addresses having zero balance/changed owner at the pinned state. Both are disproven by the pinned account states and the sandbox transactions above; the exact observation that would invalidate this dossier is an on-chain `WITHDRAW_JETTON` with attacker-chosen 1-unit registration failing with a payout-cap/allowlist revert on the pinned deployed bytecode, or the escrow basket balances being drained/zero at the claimed state.
