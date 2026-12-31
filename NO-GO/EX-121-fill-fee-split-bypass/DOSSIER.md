# Fill — Platform fee-share bypass via `pro_cpi` launch-PDA quote swap

**Verdict:** EXTRACTABLE (fee-revenue leakage / fee-split avoidance, conditional on future trading fees)
**Confidence:** MEDIUM
**Campaign:** remaining-defi-categories, Wave 20, agent 21 (queue rank 992)
**Chain:** Solana (finalized pinned slot **485059489**)
**Primary program:** Fill `E9LYviVWVu5wk7FedgVU4bEphgXYnDf1Q5FXWx1ER7HX`
**Dossier path:** `extractables/fill-fee-split-bypass.md`

> No EX number assigned here; the parent assigns campaign EX numbers from EX-01.

## Protocol / addresses

Fill is a Solana launchpad that lets a creator launch a token and seeds a Meteora DLMM Pro pool/position owned by the launch PDA. Deployed program and accounts (all verified on Solana RPC at slot 485059489 unless noted; full list in `addresses/fill.json`):

- Fill program: `E9LYviVWVu5wk7FedgVU4bEphgXYnDf1Q5FXWx1ER7HX` — ProgramData `AKGVtGewKqPMtUrRQtJnJbozN2c5XKPUSd6Ts4zNvcVY`, upgrade authority / platform / config authority `85ceP6DpgCvYaQjKHUtLcxtkxhXo88p3d1613du8W9M5`, deploy slot 476409299, ELF sha256 `e677050909481b1d40982eddfa0ed993372988ba3d981f4cc8d216527fe7b0c5`.
- On-chain Anchor IDL account `Hy7t3kvtjocapckaBnKxJju7FfqQVNcoeDYuV7VAAXFm` (recovered and decoded to `work/fill/evidence/fill_idl.json`). Instructions: `initialize`, `init_quote_list`, `add_quotes`, `remove_quote`, `create_launch`, `create_metadata`, `set_pool_keys`, `pro_cpi`, `claim_fees`, `refund_prepay`. Errors include `Unauthorized=6000`, `BadStatus=6005`, `ForbiddenProIx=6006`, `NotLaunchOwned=6008`, `FeeVaultMismatch=6009`.
- PadConfig `2a647xB3RRRdmCaSGgs7YMhRJHwxwhd7SELs5u1Gmpfw`; QuoteAllowlist `4tx3anUTjQf8HaHVCXxWiLScWDAgDxY9KLEVorFkk8tr` (123 allowed quote mints, capacity 256, includes WSOL `So11111111111111111111111111111111111111112`).
- **7 Launch PDAs** (`status 2` locked/live except FILL `status 0`):
  - `GoME5QFh3mndC27XWKpUMg4sQQocH8bknkx6Tg61Up7s` — symbol ENTRY, creator `FZwzs4vHx6WFHaNEoDZqEWuLbmkG4Dc3y5dmWzMPXu2D`, pool `F4FVoANJcYksNbwJ7VxNagvvn8cLXSbMAwR83xmubLcG`, position `4GPcHdMW24iyjQukRhCuktRGLFVMgN4GkkN8GxsAXq89`, launch quote ATA `3ZsmF4zHJpz6MPHfnUi4Wu1yYDbC26e9ttLPDUnkdeo8`, `platform_fee_bps=50`, `creator_fee_bps=50`, `pool_fee_bps=200`, `tick_spacing=100`.
  - Other launches: `22QC3s7K...` PEEPEE, `25cefCHU...` FILLTEST, `66eDGfKP...` TINGLE, `8E9xx37d...` CA, `HHynVZk...` FILL (status 0), `J6Qqtv2Q...` FAIRCOIN (full decoded fields in `addresses/fill.json` / `work/fill/evidence/launches_decoded.json`).
- **8 FeeVault accounts** owned by Fill (`4S7yyf6...`, `GkZTNUgJ...`, `4Bbi1PTj...`, `F4pc3mLg...`, `AZtwvrsd...`, `Ee6HHzPN...`, `9QpbdSgx...`, plus `GsXXw2GB...`); 18 Fill-owned accounts total via `getProgramAccounts`.
- External dependency: **Meteora DLMM Pro** `dPro1D5wiqnGMH8vMDG23jh35btTHoWdyqXjqkqxe8n` — ProgramData `2DWGYwAUkcKYKNiHcoH17ZA3VcYDrwUHd6LYeDXdTcNz`, authority `JADaUV8kvDpDbJr55wxXJHVaBS3VCj8thZZHjfeuCVLd`, upgrade slot 482848103, ELF sha256 `f5772ba1320cb9aa633c2f73081d7650656443d1f3773b5ac0e7125e97153a95`; 43-instruction IDL from npm `@meteora-ag/dlmm-pro`.
- **All 7 launch quote ATAs had raw quote-token balance 0 at the pinned slot** (`work/fill/evidence/state_snapshot.json`), so there are no accrued launch fees sitting on-chain at the pin.

## Bug

Fill's dedicated `claim_fees` instruction splits a launch's quote fees 50/50 using the launch's `platform_fee_bps` / `creator_fee_bps` (both 50 bps of the 100 bps total in all 7 launches): for 1,001 raw units, 500 went to the platform quote vault and 501 to the creator quote vault (`work/fill/fuzz/fill_claim_tests.py`). That split is only enforced on the `claim_fees` path.

The generic `pro_cpi` instruction takes `data: bytes` containing an arbitrary DLMM Pro instruction and forwards it as a CPI signed by the launch PDA. The deployed program enforces:

1. `caller == launch.creator` (`pro_cpi.rs:66`, `Unauthorized` 6000) — the creator role is assigned at `create_launch`; the on-chain IDL for `create_launch` has **only `creator` as a signer** (plus mutable `mint`/`launch`/vault accounts) and no admin/platform signer gate. `create_launch` is permissionless for any allowlisted quote mint (123 quotes include WSOL). So a malicious launch creator obtains the role for its own launch.
2. A selector allowlist of **13/43** DLMM Pro instructions includes BOTH `claim_fee` and `swap`; 30 selectors are rejected `ForbiddenProIx=6006`, including `remove_liquidity`, `remove_liquidity_by_bps`, `remove_position`, `close_position`, `withdraw_ineligible_rewards`, `claim_partner_fee`, `swap_partial_fill`, `update_position_delegate_permission`, and all config/admin selectors (`work/fill/fuzz/fill_procpi_tests.py` + `fill_fuzz_summary.json` 30 forbidden selectors × 3 templates × tests, 0 forbidden successes).
3. For `claim_fee`, destination token accounts must be owned by the launch PDA (`pro_cpi.rs:147-148`, `FeeVaultMismatch=6009`); attacker-owned destinations are rejected. This harvests DLMM LP fees into launch-PDA-owned token accounts, not attacker accounts.
4. For `swap`, the guard checks the output destination is owned by `caller` (`pro_cpi.rs:95`, `Unauthorized` when `user_token_out.owner != caller`) and the input account is owned by the launch PDA. That is **sufficient to let the creator spend launch-PDA-owned quote tokens** (normally the launch's fee vault / launch quote ATA) by naming its own token account as `user_token_out`.

Combining the allowed `claim_fee` and `swap` DLMM Pro selectors lets a creator: harvest LP fees into launch-PDA-owned quote accounts via `pro_cpi(claim_fee)`, then swap the launch PDA's quote tokens to `user_token_out = attacker-owned token ATA` via `pro_cpi(swap)`. The 50% platform share is never sent to the platform; it is delivered to the creator's swap output. The `swap` CPI is signed by the launch PDA because Fill invokes DLMM with PDA signer seeds; no platform signature is required.

## Path

1. Attacker calls `create_launch` with `creator = attacker` (permissionless; only creator is a signer; quote mint e.g. WSOL is in the 123-entry QuoteAllowlist). Launch PDA has `creator = attacker`; the creator creates/initializes the DLMM pool/position via the allowed lifecycle selectors.
2. Third-party trading on the launch's DLMM pool accrues LP fees on the launch-owned position. (For an attacker-created launch, the attacker can also trade to bootstrap, but the extraction is the platform share of third-party trading fees.)
3. Attacker calls Fill `pro_cpi` with inner selector `claim_fee` (allowed; whitelisted) using launch-PDA-owned token accounts for `user_token_x/y`. DLMM/claim fee transfers quote fees to the launch-PDA account(s); attacker gets no tokens yet.
4. Attacker calls Fill `pro_cpi` with inner selector `swap` (allowed) with `user_token_in = launch-PDA-owned WSOL ATA` and `user_token_out = attacker-owned base-token ATA`. Fill signs as launch PDA and DLMM swaps the launch's quote fees to the attacker's account.
5. Attacker sells/routes the received base tokens (or holds them) to realize SOL. Platform receives 0 instead of its 50% share.

## Before / after state and pinned proof

Evidence: `work/fill/evidence/fill_fee_bypass_poc.json`; PoC script `work/fill/fuzz/fill_fee_bypass_poc.py`; deployed ELF at finalized slot **485059489**.

| item | before | after |
|---|---:|---:|
| Launch `GoME5QFh...` (ENTRY) quote token ATA `3ZsmF4...` (WSOL raw amount) | `100,000,000` (model-funded accrued launch fees) | `0` |
| Attacker base-token ATA `H2Lob...` (mint `4EXa...`, raw units) | `0` | `511,205,627,602` |
| Control (caller attacker, real launch creator `FZwzs...` unchanged) | — | fails `InstructionError(2, Custom(6000))` at `pro_cpi.rs:66` (`Left 6QJg... Right FZwzs...`); launch quote stays 100,000,000; attacker ATA stays 0 |

Model changes explicitly recorded in the PoC JSON:
- `launch.creator` bytes `[40:72]` patched to the attacker signer (`6QJgFVu...`) because the live ENTRY creator is `FZwzs...`; on the deployed program the creator is set at permissionless `create_launch` (only creator signs), so an attacker creating its own launch has this state without patching.
- `3ZsmF4...` launch-PDA WSOL ATA model-funded with `100,000,000` lamports/raw WSOL to represent accrued launch quote fees; live balance at pin was `0`.
- `user_token_out` replaced with attacker-owned base-token ATA.

Deployed code and IDL were executed directly (ELF sha256 `e677050909...`; DLMM Pro ELF sha256 `f5772ba...`); no hand-written model was used for the code path. The only modifications are the model-state inputs above, which is why confidence is **MEDIUM** rather than HIGH.

## Economics

- In the modeled case, `platform_fee_bps=50` and `creator_fee_bps=50` (of 100 bps total launch fee) split quote fees **floor(amount/2) to platform, remainder to creator**. On `100,000,000` raw WSOL fees, the platform's expected share is **50,000,000 lamports (0.05 SOL)**.
- Via the bypass, the creator swaps the full `100,000,000` raw WSOL out of the launch PDA into its own base-token ATA (output `511,205,627,602` raw base tokens). Assuming normal DLMM pricing with the launch pool, the output is worth approximately the input less pool swap fee/slippage, so the creator captures the platform's ~`0.05 SOL` share per `0.1 SOL` of accrued fees (and can repeat for every fee accrual/launch).
- No flash loan, admin key, or existing user principal is needed. The role is permissionlessly obtainable by creating a launch; the value comes from future third-party trading fees on that launch. Live state at the pin has **0** accrued fees in all seven launch quote ATAs, so there is no existing accrued fee pool to drain at this block; this is a fee-revenue leakage/avoidance bug analogous to a protocol-fee bypass, not theft of third-party principal.
- The attacker recovers ~100% of fees instead of 50%, so net gain relative to the intended split is +50,000,000 lamports per 100,000,000 fees (gas is a few thousand lamports).

## PoC / reproduction

From `research/campaigns/remaining-defi-categories/waves/wave_20/work`:

```bash
python3 fill/fuzz/fill_fee_bypass_poc.py
```

Outputs `fill/evidence/fill_fee_bypass_poc.json` (control `ok=false Custom(6000)` vs patched `ok=true`; launch WSOL `100000000 → 0`; attacker ATA `0 → 511205627602`).

Supporting harness (LiteSVM deployed code):
- `fill/fuzz/fill_tests1.py` — snapshot loader and `run_case` (`/tmp/svm_runner_build/target/release/svm_runner`).
- `fill/fuzz/fill_procpi_tests.py` — 43-selector allowlist/guard probe, including `procpi_swap_attacker_out` and claim_fee guard cases.
- `fill/fuzz/fill_fuzz.py` — 2,145 randomized deployed-code calls at slot 485059489; summary `fill/evidence/fill_fuzz_summary.json`.
- State snapshot: `fill/evidence/state_snapshot.json` (slot 485059489); IDL `fill/evidence/fill_idl.json`; launches `fill/evidence/launches_decoded.json`.

## Risks / caveats

- Requires being the launch creator. `create_launch` has no platform/admin signer in its on-chain IDL accounts, so the role is permissionlessly obtainable for a new launch, but it cannot be used on existing launches whose creators are other parties.
- Requires future accrued trading fees. All 7 live launch quote ATAs hold 0 at the pinned slot; the PoC models accrued fees with 100,000,000 raw WSOL. Without third-party trading volume the exploit yields no value.
- The creator cannot remove LP principal through this path because `remove_liquidity`/`remove_position`/`close_position` are forbidden by the pro_cpi allowlist (verified 30/43 forbidden; 0 forbidden successes in fuzz).
- Platform/upgrade authority `85ceP6...` can upgrade the program or pause/disable operations, and the quote allowlist is admin-managed; this is an admin trust boundary but does not remove the deployed bug at the pinned slot.
- Confidence is MEDIUM (not HIGH) because the pinned proof uses a model-change creator patch and model-funded fees rather than an end-to-end new launch + live fee accrual. The access-control/allowlist behavior itself was executed against the deployed ELF.

## Skills lens record

- **feynman-auditor:** asked why `claim_fees` enforces the 50/50 split while `pro_cpi` independently forwards allowed DLMM selectors under only `caller == launch.creator`; why swap checks only `user_token_out.owner == caller` and launch-PDA input ownership; and whether the creator role is permissionless (`create_launch` only has creator as signer). Found the claim_fee + swap composition.
- **state-inconsistency-auditor:** mapped coupled state `launch.creator ↔ pro_cpi caller gate ↔ selector allowlist ↔ launch-PDA-owned quote/fee vaults ↔ platform/creator fee entitlements`. `claim_fees` enforces the entitlement split, while `pro_cpi` mutates the same launch vault value without updating/platform receiving the platform entitlement: state-path mismatch.
- **nemesis-auditor:** looped Feynman/State across fee paths (`claim_fees`, `pro_cpi claim_fee`, `pro_cpi swap`, `set_pool_keys`, `refund_prepay`), proving the split bypass on the deployed ELF, ruling out LP-principal removal via forbidden selectors, and checking that live quote fee balances are zero. Led to this EXTRACTABLE(MEDIUM) finding and the accompanying negative evidence for all other classes.
