# Bucket Farm (Sui) — permissionless PointCenter AdminCap → Pond `deposit_to_center` → `buck::output` drains BucketProtocol V1 collateral

- **Protocol / target:** Bucket Farm (`bucket-farm`, DefiLlama category Farm; queue rank 1828), parent Bucket Protocol (`bucket-protocol`)
- **Chain:** Sui mainnet
- **Status:** **REALIZED ON-CHAIN 2026-10-14** (15,000 vSUI drained from the BucketProtocol V1 `Bucket<vSUI>` collateral vault through the Bucket Farm point/pool + Pond contracts). At the audit checkpoint 360734618 (2026-12-28) the exact path is **gated** by BucketProtocol `version = 8` (bumped 2026-11-18 with buck package v28, `package_version 8`) because existing Pond packages link to buck v22/v24 whose `package_version` is 7: `buck::assert_valid_package_version` aborts code 99. The Pond code (latest v15 SCALLOP / v23 NAVI, published before the gate) still contains the root flaw; republishing a Pond package linked to buck v28 (or lowering `BucketProtocol.version` / setting a `test_version` of 7) immediately re-arms the drain. Amount reachable on re-arm includes the remaining `Bucket<vSUI>.collateral_vault` (1,295.780874831 vSUI) and every other `Bucket<T>` collateral vault with an admin-created `Pipe<T, PondType>`.
- **Confidence:** HIGH (proven by successful mainnet transactions; current gate reproduced by simulation)

## Addresses (Sui mainnet, pinned checkpoint 360734618, 2026-12-28T03:46:55Z)

| Role | Address |
|---|---|
| Bucket Farm package (original / latest v7) | `0x0db143afbc91b84a37c4bad1b9da19ca7a7b4afd0c594d618e1cb9b4bcf49a23` / `0xf62488082fb7ad62c92d66c26b587728e987f160413b6b8aafe169d0c423098c` |
| DROP points token package | `0x1d627cecd34128bd6fe5a067a3a590d0f62fa514fe19d2a20a31205e3d51ea55` (`::drop::DROP`) |
| Shared PointCenter<DROP> (holds TreasuryCap<DROP>, 33 DegenPools, 13,718 profiles) | `0xc60fb4131a47aa52ac27fe5b6f9613ffe27832c5f52d27755511039d53908217` (version 1144736035) |
| AdminCap<DROP> (owner `0x19f528cf4b5d0d8bcbc33c66405d149ea726a4dc1bc773537dc65364d4e58be4`) | `0x8b9a436268e71d35b7613c9eba09ab4776bb065134eae8cea0451af526bc340f` |
| Bucket framework package (latest v4) | `0xd2b2de20b6744388545eec928259eeed351cd6b347963ad569c68a7272a04b35` (original `0xa90218c8…`) |
| Pond package (SCALLOP pond, latest v15; vulnerable code) | `0x94f42ba0cea3c5fd80dd997a9a2be86c3d7afffb9a3641587738b33a61a4391c` (family `0x7b2720e5…`) |
| BucketProtocol V1 shared object | `0x9e3dab13212b27f5434416939db5dec6a319d15b89a84fd074d03ece6350d3df` (`version` field 8 now; 7 on 2026-10-14) |
| Bucket<vSUI> (vSUI collateral bucket; `collateral_vault` 16,295.780874831 → 1,295.780874831 vSUI) | `0xf8cdc2b3f4a7129f784c280f1025fd874764380d81b6a6f3709dfb63e84d9d90` |
| Pipe<vSUI, SCALLOP_POND> (dynamic object field of BucketProtocol; `output_volume` 1,879,777,000,000,001 → 1,894,777,000,000,001) | `0xa68124b518290f430f2133bcb679c519e51c99045e622cd6bcb00374c97f6d9d` |
| Attacker-created PointCenter<ATTACK> used in exploit | `0xaa365d40dfb00c8ade49f6d1cbcc2e67782f95d072c528c3045a9707795af37d` |
| Attacker-created DegenPool<ATTACK, vSUI> | `0xe34bac954642ef1d3317e3cf979404da030453ceba6c882182002edf8ba3b6ca` |
| Attacker-created CenterPond<ATTACK> (Pond v15) | `0xb98fcc70fe176cd4a8c99558eae38ef44820019a811f682af994c56352df19f0` |
| Attacker-published package (`attack::extract`, ATTACK, SINK, DebtVault) | `0x6da1a0c69bb1427b6d09cf27a5fd3129645c23677111da038cb7cd1ee85fc144` |
| Attacker account | `0x6044c3719654bb7fc685ea2d21413bf0a7575bb90509b10ef6d6e334c331959b` |

## Root cause (the bug)

1. **`point::default<Ty0>(TreasuryCap<Ty0>, bool, &mut TxContext)` is permissionless** (target package, module `point`, entry). Anyone holding any `TreasuryCap<Ty0>` (e.g., for their own published coin) can call it and receive `AdminCap<Ty0>` for a new shared `PointCenter<Ty0>` plus `point::create_pool<Ty0,Ty1>(center, AdminCap<Ty0>, clock, …)` can create a `DegenPool<Ty0,Ty1>` for any coin `T1`. The `AdminCap<Ty0>` is the only authorisation the Pond layer checks.
2. **Pond `deposit_to_center<Ty0,Ty1>`** (`0x94f42ba0::pond`) takes `&mut CenterPond<Ty0>`, **`&AdminCap<Ty0>`** (self-minted), `&mut BucketProtocol`, `&mut PointCenter<Ty0>`, `&mut DegenPool<Ty0,Ty1>`, `Clock`, amount. It calls `buck::output<Ty1, SCALLOP_POND>(&mut BucketProtocol, amount)` → `bucket::output<Ty1>` (splits collateral from the global `Bucket<Ty1>.collateral_vault`) → `pipe::output<Ty1,SCALLOP_POND>(&mut Pipe, Balance)` (only checks `output_volume + amount <= output_cap`, an admin-set numeric cap with no caller authentication) → returns `OutputCarrier`; then `pipe::destroy_output_carrier` (needs the `SCALLOP_POND` witness, which only the Pond module can create, and the Pond module performs this inside `deposit_to_center`) gives `Balance<Ty1>`, which is wrapped into a Coin and staked into the attacker's DegenPool via `pool::request_stake` + `wrapper::wrap_stake_request` + `wrapper::fulfill_stake` + `point::fulfill_stake` (succeeds on the attacker's own center, whose policy list is empty).
3. **`pool::loan_by_admin<Ty0,Ty1,Ty2>`** (target package, module `pool`) accepts `&AdminCap<Ty0>`; with the same self-minted `AdminCap<ATTACK>` the attacker splits the pool balance into a `Loan<DEGEN_POOL<ATTACK>, SINK, Ty1>` and their own `attack::extract` entrypoint wraps a local `Sheet<SINK, Ty1>`, adds creditor `DEGEN_POOL<ATTACK>`, calls `sheet::receive` and transfers the resulting `Coin<Ty1>` to the sender.
4. Neither the PointCenter policy (`stake_policy` is empty for the attacker-created center) nor the Pond layer binds the `AdminCap<Ty0>` to a protocol-authorised point type (e.g., DROP) or a protocol-authorised CenterPond. The buck `Pipe` output cap is just a numeric limit, not an access-control list.

## Exploit path (actual mainnet transactions, 2026-10-14)

| Step | Tx digest | Time UTC | Result |
|---|---|---|---|
| Publish attack package #1 (ATTACK, SINK, DebtVault, `attack::extract`) | `9Huf7aBFcrzdvwwKfaKjvAPRZGPJoYJzYNbw5cFKPF7M` | 09:00:00 | SUCCESS (`0x587bd93c…`) |
| `point::default<ATTACK>` → PointCenter + AdminCap<ATTACK> | `2XiHsEvfvrsR7aQbtrUSTk9wSki8U3obV6tE1UVoibFu` | 09:00:02 | SUCCESS |
| Publish attack package #2 | `Gtr6fCwordiQnxwPbsNrzaUxB8or4HdoujSZXUNqVwoa` | 09:00:38 | SUCCESS |
| `point::default<ATTACK>` #2 | `6ggGwwiaTmicKY7f9R94bknBf8mbiosnRzXAykWSMnYA` | 09:00:41 | SUCCESS |
| Publish attack package #3 (`0x6da1a0…`) | `8q44VmMLPkCVX3sKbfvwWTZMytLvxCBYVNoTjkEzmktt` | 09:02:16 | SUCCESS |
| `point::default<ATTACK>` #3 → Center 0xaa365d… | `WXqmY5tPp9VpYVu46LkfaTmW73Hb1U32PxeC9yGzaNb` | 09:02:18 | SUCCESS |
| `point::create_pool<ATTACK, vSUI>` → DegenPool 0xe34bac… | `Cm8ZepRpyu3ogFrRQd55zp1JTtdMYNYhE9uYuPcxU9x` | 09:02:21 | SUCCESS |
| `pond::create_center_pond<ATTACK>` → CenterPond 0xb98fcc… | `2zm9prGCrSmZw88crENQhypWsKFB9AJwkKi3FZUuj4A3` | 09:02:23 | SUCCESS |
| `pond::add_bucket_position<ATTACK,vSUI>` | `5hR13WPUXMKDF7X398jY9mVTzraaqeoQLJsVuqiUexue` | 09:02:31 | SUCCESS |
| `pond::deposit_to_center<ATTACK,vSUI>(…, 15_000_000_000_000)` — **pulls 15,000 vSUI from Bucket<vSUI>.collateral_vault into DegenPool** | `FSEazakmbPqBMK8uZb7LvQAr6RWnbYp327xLdqfmFHSP` | 09:02:35 | SUCCESS |
| `attack::extract<vSUI>` → `pool::loan_by_admin<ATTACK,vSUI,SINK>` → Coin<vSUI> 15,000e9 to attacker | `Gq59kUsAfFCqdAtsBAwP9XCNf53Lp7uZvZaZzgbZyWj1` | 09:02:37 | SUCCESS |
| `0x68d22cf8::stake_pool::unstake_entry` on the Coin<vSUI> | `8kmQhxsRRG3RaHk7r79XQv3ftgto37X89EKCRmNqR1nN` | 09:02:41 | SUCCESS |
| Admin freezes real DROP farm: adds `0x2::sui::SUI` to stake+unstake policy, `toggle_claimable` false | `5PbmQvMjLz27YrGe8zRygAefvPc11jq67tmmExyxHBvz` | 15:17:28 | SUCCESS (mitigation of farm UI/claim, not the pond root cause) |
| Admin upgrades buck package to v28 (`0xeb1e424a…`) + BucketProtocol.version 7→8 | `AaHuCXoXKFZN…` (2026-11-18) and earlier v28 publish | 2026-11-18 | SUCCESS (version gate breaks old Pond calls) |

Historical transaction evidence is saved at `research/campaigns/remaining-defi-categories/waves/wave_37/work/bucket-farm/evidence/state.json` (full transactionJson + effectsJson for the attack/freeze txs, plus Bucket<vSUI> / Pipe object versions before and after).

### Before / after state (raw units)

- `Bucket<vSUI>` 0xf8cdc2b3… `collateral_vault`: **16,295,780,874,831 → 1,295,780,874,831** (Δ = **−15,000,000,000,000** raw = −15,000 vSUI, 9 decimals)
- `Pipe<vSUI,SCALLOP_POND>` 0xa68124b5… `output_volume`: **1,879,777,000,000,001 → 1,894,777,000,000,001** (Δ = +15,000,000,000,000)
- `DegenPool<ATTACK,vSUI>` 0xe34bac95…: balance 0 → 15,000,000,000,000 vSUI, then 0 after `loan_by_admin`; `sheet.credits[SINK]` = 15,000,000,000,000
- Attacker received Coin<vSUI> object `0x944db349f53a98272a6d700c8a825805f829c78146e66ca0692875cf2cd5e964` with 15,000,000,000,000 raw vSUI (created in Gq59k…)
- Attacker `0x6044c371…` holds AdminCap<ATTACK> `0x26d4390b…`; DebtVault<vSUI> `0x9a1c6499…` shared with sheet debt to `DEGEN_POOL<ATTACK>` 15,000,000,000,000.

### Current status at checkpoint 360734618 (2026-12-28)

- `BucketProtocol.version` field = **8**; latest buck package v28 `0xeb1e424a6a8caa786e2db568f9089876657b6a71f5318f0cfc3dd711225b3e42` (package_version 8, 2026-11-18); all existing Pond packages link buck v22/v24 (package_version 7): SCALLOP v15 `0x94f42ba0…` linkage `{originalId 0xce7ff77a…, upgradedId 0x0b6ba988…, version 22}`; NAVI v23 `0x305dff5d…` linkage v24.
- Simulation of `pond::deposit_to_center<ATTACK,vSUI>(…, 1,295,780,874,831)` by the same attacker objects at current state **aborts 99** in `0x0b6ba988…::buck::assert_valid_package_version` (script `waves/wave_37/work/bucket-farm/fuzz/gated_exploit_sim.mjs`, output `evidence/gated_and_control_sim.json`). Same simulation of `attack::extract<vSUI>` on the attacker's own center succeeds (positive control).
- The real DROP farm is frozen: PointCenter<DROP> `claimable=false`; `stake_policy`/`unstake_policy` = [wrapper::WrapperRule, `0x2::sui::SUI`] (type name `000…0002::sui::SUI`). No module on Sui can construct a `sui::SUI` struct value (module `0x2::sui` only has private `new` and public entry `transfer`; struct has drop but no public constructor), so `point::fulfill_stake`/`fulfill_unstake` always abort `err_stake_policy_not_fulfilled` (5) / `err_unstake_policy_not_fulfilled` (6); `point::claim` aborts `err_points_not_claimable` (2). 100-run randomized simulation fuzz at checkpoint state: all 100 PTBs failed (`claim` abort 2 ×20, `stake` abort 5 ×20, `unstake` abort 6 ×4 or pool balance abort 1 ×16, pond gate abort 99 ×20, view control success ×20).
- **Re-arm condition (exact gate):** publish a Pond package linked to buck v28 (e.g., Pond v16 / NAVI v24 linked to 0xeb1e424a…, package_version 8) or set BucketProtocol.version (or a test_version dynamic field) back to 7. Since the Pond code path (`buck::output` → `pipe::destroy_output_carrier` → stake → `loan_by_admin`) contains no protocol-allowlist check for the point type or CenterPond, any such deployment re-enables the same permissionless drain for every collateral with a live Pipe (`Bucket<T>` collateral vaults) until a code-level fix binds Pond/CenterPond to an authorised PointCenter) is published.

## Economics

- Realized extraction 2026-10-14: **15,000 vSUI**. vSUI (`0x549e8b…::cert::CERT`, Volo Staked SUI, 9 decimals) price at 2026-12-28 03:46 UTC = **$0.59854383** (DefiLlama coins API, confidence 0.9) → **≈ $8,978.16**. Gas across the ~11 txs is negligible (< 0.1 SUI).
- Remaining in `Bucket<vSUI>.collateral_vault` at checkpoint: 1,295.780874831 vSUI ≈ **$775.48**.
- Wider exposure on re-arm: every `Bucket<T>` with a `Pipe<T, PondType>` created by the Bucket admin (vSUI, SUI, USDC, etc.; `buck::set_pipe_output_cap` limits per-pipe output but is an admin numeric cap, not access control) plus potentially the 33 farm DegenPools' staked balances if the attacker can create a CenterPond path through a live Pond package. Current farm pools still record large `total_stake` and Pond credits (see `evidence/state.json`).

## Reproduction

1. Historical (no longer runnable): replay txs `FSEazakmbPqBMK8uZb7LvQAr6RWnbYp327xLdqfmFHSP` (deposit_to_center) and `Gq59kUsAfFCqdAtsBAwP9XCNf53Lp7uZvZaZzgbZyWj1` (attack::extract) in their original state (BucketProtocol.version 7). Both are SUCCESS on mainnet; see `state.json`.
2. Current gate: run `node gated_exploit_sim.mjs` (needs `@mysten/sui`; GraphQL `simulateTransaction`) → `pond::deposit_to_center` aborts 99 at buck v22 `assert_valid_package_version`; `attack::extract` on the attacker's own center succeeds (control).
3. Current farm freeze: run `node sui_sim.mjs 100` → 100/100 unprivileged PTBs fail (`err_points_not_claimable` 2, `err_stake_policy_not_fulfilled` 5, `err_unstake_policy_not_fulfilled` 6 / pool balance abort 1, pond gate abort 99); only the harmless `point::claimable` view succeeds.
4. Full state snapshot: `waves/wave_37/work/bucket-farm/evidence/state.json` (checkpoint 360734618; PointCenter version 1144736035; all 33 DegenPool balances/credits; before/after objects; attack tx JSON).

## Risks / notes

- This is a real, on-chain theft from BucketProtocol V1's collateral vault (not a mock): 15,000 vSUI moved to an attacker EOA via a permissionless point type and the Bucket Farm point/pond contracts.
- The Nov 18, 2026 buck v28 protocol-version bump is an operational gate that also disables legitimate Pond operations on old Pond packages; it does **not** change the vulnerable Pond code or the permissionless `point::default` semantics. Any new Pond deployment linked to buck v28 (needed to restore Pond operations) re-opens the path unless the Pond layer is changed to require a protocol-authorised PointCenter/CenterPond or BucketProtocol acquires an explicit allowlist for `buck::output` callers.
- The 2026-10-14 admin freeze of the DROP PointCenter (SUI witness policy + claimable=false) locks ~all farm users' staked assets and DROP claims; that is an admin liveness action, separate from this extraction.
- Scope: Bucket Farm point/pool package `0x0db143af…`/`0xf6248808…` (target), Pond v15 `0x94f42ba0…` (farm yield layer), BucketProtocol V1 buck `0xce7ff77a…` lineage (0x0b6ba988 v22 / 0xeb1e424a v28).
