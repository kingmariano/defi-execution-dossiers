# DevFridge — 2% claim buyback fee bypass via attacker-controlled Jupiter route

**Campaign:** remaining-defi-categories · **Wave 47 / Agent 6** · **Queue rank 2309** · **Target:** `devfridge` (DevFridge, Token Locker, prediction-launchpad track)
**Verdict:** `EXTRACTABLE` · **Confidence:** MEDIUM · **Pin:** Solana mainnet slot **487,039,375** (2026-12-28 15:04:06 UTC)
**Deployed program:** `9RY54dNPYTzDyh3TfFqDdt2b2KMM56KW1tw9erRTGQo6` (BPFLoaderUpgradeable; ProgramData `EaQ6fQFEabtVYMYvbnToKVpUxaZHbQvaTDyewLKALPzo`, last deploy slot 465,269,564 = 2026-11-04 10:32:39 UTC; verified commit `7f5bc49b6fbcd9ef66f8444facb7f80e1385b6ae`)
**PoC:** `research/campaigns/remaining-defi-categories/waves/wave_47/work/devfridge/harness/tests/fridge.rs` → `test_fee_bypass_via_attacker_controlled_route`
**CI proof:** GitHub Actions run **52332707955** (job `poc2`, success; all 8 tests pass); logs `work/devfridge/ci-artifacts/run-52332707955/audit-ci-w47-devfridge-poc2/ci-output/fridge_tests.log`.

## 1. What was found

DevFridge charges a **2% redemption fee** on every `claim`: `fee = floor(vault_amount * 200 / 10_000)` (`REDEMPTION_FEE_BPS=200`). For `$PASTA` locks the fee is burned directly from the vault. For **any non-PASTA Token-2022 mint**, `claim` transfers `fee` from the lock vault to the burn PDA's fee ATA, then calls **Jupiter v6** with a **caller-supplied route** (`swap_data` + `remaining_accounts`) and burns the PASTA received. The on-chain constraints are only:

- route account header pins source = burn PDA fee ATA, destination = burn PDA PASTA ATA, PASTA mint, event authority, Jupiter program (`validate_jupiter_route`);
- source must be fully spent and destination must *increase by at least `min_pasta_out`*, where caller supplies `min_pasta_out` but must satisfy `min_pasta_out >= MIN_CLAIM_PASTA_OUT = 1_000_000` atoms (**1 PASTA**, 6 decimals);
- other burn-controlled token accounts are rejected (`scan_burn_controlled`).

There is **no fair-value / oracle / slippage check** that the 2% fee actually buys PASTA worth ~2% of the locked token. A depositor can pass a route through an AMM pool they create and own (permissionless DEX pool for their Token-2022 mint / PASTA), causing the entire 2% fee to be swapped into their own LP position while delivering only the 1-PASTA floor to the burn ATA. They recover essentially 100% of the locked token (instead of 98%) at the cost of ~1 PASTA burned plus pool setup/gas.

This is an unprivileged fee-revenue bypass on the protocol's own claim fee mechanism, for any non-PASTA Token-2022 lock, and is immediately repeatable (create lock with short unlock, claim, repeat).

## 2. Deployment and pinned state (slot 487,039,375)

- Source verified against **OtterSec verified build**: `on_chain_hash = executable_hash = c061dcad27c23f341c4c784d37c2e41f7533e0f2edf1d8ddbed7f1994b0e4e5a` = `sha256(ELF.rstrip(0))` of the 381,504-byte ELF extracted from ProgramData at slot 487,039,375; matches `verify.osec.io/status/9RY54...` (commit `7f5bc49...`, `last_verified_at 2026-11-04T10:39:45Z`, `is_frozen:false`, `is_closed:false`). Repository `programs/fridge/src/lib.rs`, `buyback.rs`, `idl.json` at master are byte-identical (SHA-256 `731b1a7f...`, `710937dd...`, `4b25ff51...`) to pinned commit `7f5bc49...`.
- Upgrade authority: `7rXYtcws1sHW5Hhgx79AeMQYGfTtREzyvWq63FVpSyUY` (single key; privileged, not part of this finding).
- On-chain state at pin: **122 Lock accounts** across 23 Token-2022 pump mints, 122 vault ATAs, **0 lock.amount/vault.amount mismatches**, 22 active locks (all depositor `GxPoKNX26GCisuH8Sdr8rtfZY98L5t5eegKtDzSA9P6W`, the CRANK_AUTHORITY/treasury) and 100 expired locks (85 treasury + 15 others). Total locked PASTA = 139,794,053,719,146 raw (139,794,053.719146 PASTA, 14.53% of 961,904,773.066651 supply); active PASTA = 106,348,477,197,654 raw; active non-PASTA: `CvjW...` 100,000,156,028, `Dv1pr...` 2,000,000,000,000, `EAkU...` 3,000,000,000,000 raw; remaining 16 mints expired. 5 Boost accounts; boost vault `AXomB2bpJ7F3EFVPQwrwBV4yVE7bazshZaVa64KhGCfE` = 6,890,880 lamports; burn PDA `6PQhfXQNnqrau7EKjFxrH6xwX3uv97RMsx62LmKBmT9m` = 8,155,600 lamports; burn PASTA ATA `B695YZAxGf49UQv7SBtmFa6u6QKG3EA7kA7zNFhqu9cF` amount 0. All mints are Token-2022 with only MetadataPointer(18)/TokenMetadata(19) extensions; mint/freeze authorities revoked; no transfer fee/hook/permanent delegate on existing locks.

## 3. Root cause (deployed source, exact code)

`programs/fridge/src/lib.rs`:

```rust
pub const REDEMPTION_FEE_BPS: u64 = 200;
pub const MIN_CLAIM_PASTA_OUT: u64 = 1_000_000; // 1 PASTA (6 decimals)

pub fn claim<'info>(ctx: Context<'_, '_, 'info, 'info, Claim<'info>>,
                    swap_data: Vec<u8>, min_pasta_out: u64) -> Result<()> {
    ...
    let vault_amount = ctx.accounts.vault.amount;
    let fee = redemption_fee(vault_amount)?;        // 2%, floor
    let remainder = vault_amount.checked_sub(fee)?;
    if remainder > 0 { transfer_checked(vault -> depositor_ata, remainder) }
    if fee > 0 {
        if is_pasta { token_2022::burn(fee from vault) }
        else { buyback_and_burn_pasta(&ctx, fee, &swap_data, min_pasta_out)?; }
    }
    close_account(vault -> depositor)
}

fn buyback_and_burn_pasta(...) -> Result<()> {
    require!(!swap_data.is_empty(), MissingSwapRoute);
    assert_caller_min(min_pasta_out, MIN_CLAIM_PASTA_OUT)?; // only floor 1 PASTA
    validate_jupiter_route(swap_data, &route, &SwapExpectation {
        burn: burn_key,
        source: ctx.accounts.fee_ata.key(),
        source_mint: ctx.accounts.mint.key(),
        destination: ctx.accounts.pasta_ata.key(),
        input_amount: fee,
    }, &[vault, depositor_ata])?;
    transfer_checked(vault -> fee_ata, fee);
    invoke_signed(Jupiter v6 route with caller swap_data/accounts, burn PDA signer);
    assert_swap_deltas(fee_escrowed, fee_after, fee, pasta_before, pasta_after, min_pasta_out)?;
    burn all PASTA in pasta_ata;
}
```

`validate_jupiter_route` accepts plain Jupiter `ROUTE` discriminator `[229,23,203,151,122,227,173,42]` (and `ROUTE_V2`, `SHARED_ACCOUNTS_ROUTE`, `SHARED_ACCOUNTS_ROUTE_V2`) and checks only the fixed header accounts, `input_amount == fee` for v2, and that writable burn-controlled token accounts are only source/destination. It does **not** constrain the route's swap venues, price, or minimum PASTA output relative to the input fee. `min_pasta_out` is caller-chosen subject only to `>=1 PASTA`.

## 4. PoC and observed result

`test_fee_bypass_via_attacker_controlled_route` in `work/devfridge/harness/tests/fridge.rs` loads the **exact on-chain fridge ELF** (`fridge_deployed.elf`, the 381,504-byte ProgramData dump) into LiteSVM 0.18.4 (built-in real SPL Token-2022 11.0.0 + Associated Token 1.1.1 programs) and executes the deployed Anchor instructions:

1. Installs the full mainnet PASTA mint account layout (414 bytes incl. AccountType=1 + metadata TLV, from `pasta_mint.bin`) and a second extended Token-2022 fee mint at a distinct address; mints 1,000,000,000 raw (1,000 tokens, 6 decimals) to the depositor.
2. `create_lock` on the fee mint with amount 1,000,000,000, unlock_at future, lock_id 9001 (succeeds on deployed ELF).
3. Creates the burn PDA fee ATA and burn PDA PASTA ATA; creates an attacker-controlled pool: fee-token ATA owned by attacker helper `pool_owner` and PASTA ATA owned by attacker pool PDA `[b"pool"]` of Jupiter, funded with 2 PASTA.
4. Advances clock past unlock; calls `claim` with `swap_data = ROUTE tag + pool_bump`, `min_pasta_out = 1_000_000`, route accounts:
   `[Token2022, burn, fee_ata, pasta_ata, Jupiter, PASTA_mint, Jupiter, event_authority, Jupiter, pool_fee_dest, pool_pasta_ata, fee_mint, pool_authority]`.
5. Deployed fridge program accepts the route, invokes the Jupiter address; the local mock-Jupiter program (loaded at `JUP6...` only in this LiteSVM model) performs the two swaps an attacker-owned pool would: TransferChecked the full `fee_ata` balance (20,000,000 raw fee) to `pool_fee_dest`, and TransferChecked 1,000,000 raw PASTA from the attacker pool PASTA ATA to the burn PASTA ATA (signed by pool PDA).
6. Deployed fridge program checks deltas, burns the 1 PASTA, closes vault and lock. **PASS** with:

```
FEE_BYPASS_OK locked=1000000000 honest_fee=20000000 remainder_to_depositor=980000000
              pool_fee_captured=20000000 total_attacker_recovered=1000000000
              pasta_burned=1000000
```

- Locked amount: 1,000,000,000 raw; honest 2% fee = 20,000,000 raw; honest remainder = 980,000,000 raw.
- Bypass result: remainder 980,000,000 to depositor + 20,000,000 fee captured by attacker pool ATA = **1,000,000,000 raw recovered (100%)**, only **1,000,000 raw PASTA (1 PASTA)** burned; pool PASTA reserve 2,000,000 -> 1,000,000; fridge lock and vault accounts closed.
- Control/other tests in the same CI run all pass: `test_known_positive_mock_vuln_control` (deliberately vulnerable mock detects 100 SOL vault drain); `test_attacker_cannot_claim_victim_lock`; `test_roundtrip_pasta_lock_and_claim`; `test_fee_rounding_and_overflow_lockup`; `test_create_lock_rejects_zero_and_past_unlock`; `test_non_pasta_dust_and_boost_and_crank`; `test_fuzz_unauthorized_access_no_gain` (1,000 randomized txs, 996 rejected/4 attacker self creates, 0 victim vault drops, 0 attacker gains).

### Honest model limitation

The mainnet Jupiter v6 program and a live mainnet DEX pool cannot be created or invoked with a new pool in a read-only audit, so the LiteSVM PoC places a purpose-built **mock Jupiter ELF at the real `JUP6...` address** that implements the route's two token transfers (attacker pool receives fee tokens; 1 PASTA reserve sent to burn ATA). The deployed fridge ELF, real SPL Token-2022/ATA programs, real account layout, and all fridge validation/accounting are exact. Real-world execution additionally needs an attacker-owned pool on any permissionless DEX that Jupiter v6 routes (e.g., Raydium CPMM/PumpSwap/Meteora) and a real route account list for that pool; this is why confidence is **MEDIUM** rather than HIGH. No mainnet broadcast was made.

## 5. Economics / gate

- **Gain:** the 2% claim fee on the attacker's own non-PASTA lock: `0.02 * locked_token_value` in tokens, recovered via the attacker-owned LP position, minus ~1 PASTA burned, AMM trading fee, pool creation/rent and Solana transaction fees.
- **Cost:** ~1 PASTA (1,000,000 atoms; PASTA is an illiquid pump.fun Token-2022 mint at pin — no DexScreener pairs; cost in USD near-zero/not priced) + permissionless pool creation (order 0.01–0.2 SOL depending DEX) + gas (< $0.01). Positive net for locks whose 2% fee exceeds ~1 PASTA + pool setup; repeatable per lock. This is a protocol fee-revenue leak, not theft of another user's principal; the actor is the depositor of their own tokens.
- **Gate:** requires a non-PASTA Token-2022 mint (PASTA locks burn fee directly and are immune) and an attacker-created PASTA-paired pool; any unprivileged wallet can do both. No role, signature, allowlist, victim, oracle, or timing gate beyond the chosen lock's unlock_at (can be now+1 second).
- Existing non-PASTA vault balances at pin are expired/claimable by their depositors (not attacker-owned); the fee bypass applies to any future non-PASTA lock by the attacker and to existing non-PASTA depositors who choose to use it on their own locks (including the 42.28M raw `CfWWPdn...` expired vault etc.).
- **Related rounding/overflow findings (not positive-net attacker extraction):** `fee = floor(amount/50)` makes any vault <50 raw units fee-free (dust-level; for a 0-decimal high-value token splitting could avoid fees but no such live token/value is shown); `redemption_fee` uses `checked_mul(200)` so any vault > `u64::MAX/200 = 92,233,720,368,547,758` raw units makes `claim` revert forever (permanent user fund lockup; demonstrated in `test_fee_rounding_and_overflow_lockup`; self-inflicted/DoS, no attacker profit). Transfer-fee/transfer-hook mints cannot claim because `assert_escrowed` requires exact fee receipt and claim fee transfer supplies no hook remaining accounts (user-chosen mint risk, not extraction).

## 6. Reproduction

```bash
# CI (default):
bash ci/ci_heavy.sh --wave 47 --slug devfridge --job poc2 --timeout 45 --command 'bash harness/run_ci.sh'
# local:
cd research/campaigns/remaining-defi-categories/waves/wave_47/work/devfridge/harness
cargo test -- --nocapture
# single PoC:
cargo test test_fee_bypass_via_attacker_controlled_route -- --nocapture
```

Harness files: `work/devfridge/harness/Cargo.toml`, `tests/fridge.rs`, `fridge_deployed.elf` (ProgramData dump, sha256 trimmed c061dcad..., raw a07cf0c3...), `pasta_mint.bin` (414-byte mainnet mint layout), `mock_jupiter/src/lib.rs` (source of local route stand-in), `mock_jupiter.elf`, `mock_vuln.elf` (positive control), `programs/mock_vuln.rs`. CI artifacts `work/devfridge/ci-artifacts/run-52332707955/`.

## 7. Suggested fix

- Do not accept an unbounded caller-selected swap route for a protocol fee. Require a verifiable floor on PASTA output derived from the fee value (e.g., allowlisted canonical route/pool set with sanity oracle, or charge the 2% fee in PASTA/quote value) or use a protocol-controlled swap contract with slippage bounds checked against an independent quote.
- Alternatively charge the 2% fee in the locked token and transfer it to a protocol treasury instead of converting via untrusted route, or enforce `min_pasta_out >= f(fee)` using a price oracle with staleness/decimals checks.
- Use `u128` intermediate for `amount * 200` and bound/refund amounts > u64max/200 (or reject at create_lock) to avoid permanent lockups; explicitly reject unsupported Token-2022 extensions (transfer fee/hook/permanent delegate) at lock creation.

## 8. Falsifier

A mainnet transaction calling the deployed program `9RY54...`'s `claim` for a non-PASTA Token-2022 lock in which (a) the burn PDA PASTA balance increases by less than fair value of the 2% fee while the fee tokens are recovered by an attacker-controlled account (this PoC's exact accounting: source consumed, destination +1 PASTA, attacker pool +fee tokens), proving the bypass; or conversely a deployed-code check that rejects all attacker-owned pool routes / enforces PASTA output value equal to the fee (would overturn the finding). At slot 487,039,375 the deployed ELF accepts the shown route and recovers 100% of the locked non-PASTA balance while burning only 1 PASTA.
