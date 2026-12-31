# b402 — Solana pool `adapt_execute` stateful-voucher bypass mints arbitrary unbacked output notes and lets a caller drain Kamino per-user obligations

**Target:** `b402` (queue rank 2170, wave 44, agent 11; Payments / `payments-fintech`)
**Chains in scope:** Base (8453), BNB (56), Arbitrum (42161), Solana mainnet-beta
**Severity:** Critical (unprivileged, no admin/keeper key required)
**Dossier ID:** b402-kamino-stateful-voucher-mint (parent assigns EX ID)

---

## 1. Summary

The b402 Solana shielded pool (`b402_pool`, program `42a3hsCXtQLWonyxWZosaaCJCweYYKMrvNd25p1Jrt2y`) trusts the Kamino stateful adapter with a **slippage-check bypass** in `adapt_execute`:

```rust
let stateful_voucher_mint = {
    #[cfg(feature = "phase_9_dual_note")]
    { is_stateful_adapter(&adapter_program_key) && delta < pi.expected_out_value }
    ...
};
if !stateful_voucher_mint {
    require!(delta >= pi.expected_out_value, PoolError::AdapterReturnedLessThanMin);
}
```

(`programs/b402-pool/src/instructions/adapt_execute.rs:904-915`, `feat/token-2022` branch at `mmchougule/b402-solana`; deployed pool program data length `604584`.)

`is_stateful_adapter()` is a hard-coded allowlist containing only the Kamino adapter (`2enwFgcGKJDqruHpCtvmhtxe3DYcV3k72VTvoGcdt2rX`). When the Kamino adapter is selected and `delta < expected_out_value`, the only on-chain check that the requested output actually arrived in `out_vault` is removed. The code then appends `pi.commitment_out` commitments to the Merkle tree without any further value verification.

The adapt circuit (`circuits/adapt.circom:245-255`) constrains only:

```
inSum  === publicAmountIn + relayerFee
outSum === expectedOutValue
```

There is **no relation** between `outSum`/`expectedOutValue` and `inSum`, nor between the output mint and the input mint. `expectedOutValue` is an arbitrary 64-bit public input chosen by the prover. The pool also never checks that:
- `out_mint` is the synthetic voucher mint (`kUSDC`), or
- the adapter action is `KaminoAction::Deposit`, or
- the `raw_adapter_ix_data` action payload / `in_amount` / `min_out` match the proof-bound `args.action_payload` or `public_amount_in` (the pool computes `action_hash` over `args.action_payload` but forwards `raw_adapter_ix_data` verbatim after prepending `pi.out_spending_pub`).

Consequently an unprivileged attacker holding any valid adapt proof (from their own shielded note) can choose any enabled `token_config_out` and any `expected_out_value` (up to `u64::MAX`), cause the Kamino adapter to perform a harmless successful action whose `out_vault` delta is smaller than `expected_out_value`, and get an **arbitrary-value output commitment appended to the pool tree**. The attacker then `unshield`s that note and drains the selected token vault.

A second, independent binding failure in the same function lets the attacker steal other users' per-user Kamino obligations: the public input `out_spending_pub` (`outSpendingPubA = outSpendingPub[0]`) is used by the pool as the adapter's `viewing_pub_hash`, while a non-dummy output commitment in slot 1 can use the *private* `outSpendingPub[1]`. `out_dummy_mask` allows slot 0 to be dummy and slot 1 to be the real attacker-owned note. The attacker sets public `outSpendingPub[0]` to the victim's public `viewing_pub_hash` (exposed in prior `pending_inputs`/`PendingInputs` PDA and proof public inputs), causing the Kamino adapter to derive and sign for the victim's `owner_pda` and withdraw the victim's Kamino collateral; the resulting USDC is reshielded to the attacker's `outSpendingPub[1]` note and then unshielded.

Both paths require no privileged role. The attacker only needs normal shield/adapt/unshield transactions and a valid adapt proof generated with the public circuits/prover.

---

## 2. Affected deployed addresses / state

### Solana mainnet-beta (observed slot 486,988,503)

| Role | Program / PDA | Evidence |
|---|---|---|
| `b402_pool` | `42a3hsCXtQLWonyxWZosaaCJCweYYKMrvNd25p1Jrt2y` | executable, data len 604584, SHA-256 `c82db2b3…9f530c`, last deployed slot 420259462, upgrade authority `FTDXQvQggstE7ryNKYtxKsTyAJVmCJv1wbeU1cbHHgqx` |
| `b402_kamino_adapter` | `2enwFgcGKJDqruHpCtvmhtxe3DYcV3k72VTvoGcdt2rX` | executable, 276880 bytes, last deployed slot 418061728; binary contains `execute may only be invoked via CPI (cpi-only build)`, `owner_pda forwarded … does not match the viewing-pub-hash-derived PDA`, per-user withdraw/deposit paths |
| `b402_verifier_adapt` | `3Y2tyhNSaUiW5AcZcmFGRyTMdnroxHxc5GqFQPcMTZae` | 24 public inputs (`phase_9_dual_note`), 202568 bytes, slot 417782771 |
| `b402_verifier_transact` | `Afjbnv2Ekxa98jjRw33xPPhZabevek2uZxoE75kr6ZrK` | 18 public inputs, 188776 bytes, slot 416320780 |
| `b402_nullifier` | `2AnRZwWu6CTurZs1yQpqrcJWo4yRYL1xpeV78b2siweq` | 236336 bytes, slot 416711221 |
| `b402_jupiter_adapter` | `3RHRcbinCmcj8JPBfVxb9FW76oh4r8y21aSx4JFy3yx7` | 248600 bytes, slot 420213283 |
| PoolConfig PDA | `J7zYVJTk4E5R4XyPmgUWg2jm2RhZxdzYsvM7eQibGrc8` | admin `4ym542u1…y82t`, threshold 1, `paused_shields=false`, `paused_transacts=false`, `paused_adapts=false`, deployed slot 416321104, verifier pointers above |
| TreeState PDA | `61EugCWjQAH1VpNsZRxXypj7wc8kSCevUPSW7GsNBGPF` | `leaf_count=693`, `ring_head=53` |
| AdapterRegistry PDA | `5hNn1xaKbHt7ibUKZ6gpocA6xftrwMYLMK382oGpfe2` | 3 entries: Jupiter, **Kamino (enabled, allowed disc `82ddf29a0dc1bd1d`)**, Jupiter-perps (enabled but program account missing) |
| Kamino adapter authority PDA | `J19LAUv7QvipsGqj2Z6VnEjL8p2Gs4er958Tkhd1okKT` | 0.663925521 SOL; can pay lazy Kamino UserMetadata/Obligation rent for first deposits |

Token configs (PDA `["b402/v1","token",mint]`): **127 enabled token configs** exist, including:

- USDC `EPjFWdd5AufqSSqeM2qN1xzybapC8G4wEGGkZwyTDt1v` (dec 6, vault `7h86u5Vs…8wbak`, max_tvl 100,000,000,000 = 100k USDC)
- WSOL `So11111111111111111111111111111111111111112` (dec 9, vault `GWT76yRW…PgVrn`, max_tvl 300,000,000,000 = 300 SOL)
- kUSDC `B8V6WVjPxW1UGwVDfxH2d2r8SyT4cqn7dQRK6XneVa7D` (dec 6, vault `9HuTo266…axKq7`, max_tvl `u64::MAX`)

The synthetic voucher mint recognized by the pool (`is_synthetic_voucher_mint`) is exactly `kUSDC = B8V6WVjPxW1UGwVDfxH2d2r8SyT4cqn7dQRK6XneVa7D`.

Current canonical vault balances observed: USDC 0, WSOL 0, kUSDC 0, and 9 of 127 other canonical vaults hold tiny nonzero dust (largest `Gwfg5dt1x1qHtWetygYk3TAzhfw5WsniKGNwo3XAziWm` vault `P53hY3…6qM5` = 746,076 units; others 1–4 units). The pool is a low-TVLP mainnet playground **at this snapshot**, but the bug is in the live deployed code and applies to every enabled token vault up to its max_tvl cap, and to every live per-user Kamino obligation.

### EVM side (audited and mapped; not the exploited path)

- Base: RelayerV3 proxy `0xfD2e671e3Bc60f1a9765F8B8C0c8f0CF8f8f0D64` → impl `0x74d4bb3f9bbf9983fa56b07cb675d462213d2ec8`; owner `0xE91b564EB8DFF305Ff8efA332f84c487b9da5171`; whitelisted USDC/USDT; privacy pool proxy `0x26111e2379E5fC0A7Cd8728fe52c7b84CA4fbE85` (impl `0x92Ab00D5DCBcf3bC2af010c6eA94fe57a9A3331D` RailgunSmartWallet), Delegator `0xa5F50a2670dfc3b41616DEC18Db7335B8235404D`, ProxyAdmin `0x3BD317f5032a2Ae809a4640F3CEC7868b04d759A`, Treasury proxy `0x56F75ed712d7e26602Db9cD3664Da3CA75d4Ad26` (impl `0x22eb6c6f31fCaDD62eF4C6E64fCC6Fe39F699F51`), RelayAdapt `0xB0BC6d50098519c2a030661338F82a8792b85404`, PoseidonT3 `0xB407837aD487EF6DD1044CcEEF13f111A334503A`, PoseidonT4 `0x9dB0eDC77C9047a06Fd6dE82c892630DAa5eF601`, Nexus factory/bootstrap/EntryPoint/K1 validator/paymaster.
- BNB: RelayerV3 proxy `0xE1Af7DaEa624bA3B5073f24A6Ea5531434D82d88` → impl `0x9751a8f9b04d02657988dfb0dd7c883b5d763bbf`; old RelayerV2 `0xE1C2830d5DDd6B49E9c46EbE03a98Cb44CD8eA5a` (owner `0x26e824C0…`); privacy pool proxy `0x9dB0eDC77C9047a06Fd6dE82c892630DAa5eF601` → impl `0xa5F50a2670dfc3b41616DEC18Db7335B8235404D`; Treasury proxy `0xB407837aD487EF6DD1044CcEEF13f111A334503A`; ProxyAdmin `0xaae2c45c…`; Delegator `0x2C22614ECA8965AD5b2626B31f2ab928d2c49088`.
- Arbitrum: privacy pool proxy `0x9dB0eDC77C9047a06Fd6dE82c892630DAa5eF601` → impl `0xa5F50a2670dfc3b41616DEC18Db7335B8235404D`; RelayAdapt `0x1fC2C36Ef9385147B140601cebb76C08de1aF9Cc`; Treasury proxy `0xB407837aD487EF6DD1044CcEEF13f111A334503A`; ProxyAdmin `0xaae2c45c…`; Delegator `0x2C22614E…`.
- EVM audited sources are verified on Basescan/BscScan; the privacy pool is the standard Railgun `RailgunSmartWallet` with fees 0; no unprivileged path found in the EVM components (details in result JSON).

---

## 3. Bug path (exact code references)

`programs/b402-pool/src/instructions/adapt_execute.rs` (branch `feat/token-2022`, commit `b29f3f6` tree; deployed pool binary includes Token-2022 + phase 9 + PRD-35 markers):

1. `AdaptPublicInputs` carries `expected_out_value` and `out_spending_pub`; `raw_adapter_ix_data` is attacker-supplied (`:111-115`).
2. `action_hash` is computed only over `args.action_payload` (`:483`) and `out_mint`; `raw_adapter_ix_data` is never compared to `args.action_payload` and its embedded `in_amount` / `min_out` are not compared with `pi.public_amount_in` or `pi.expected_out_value`.
3. `out_mint` and `in_mint` come from caller-supplied (but seed-validated) `token_config_*`; both can be any of the 127 enabled mints. There is no `out_mint == kUSDC` check in the handler.
4. `stateful_voucher_mint` (`:904-906`) is true whenever `adapter_program_key == KAMINO_ADAPTER` (`is_stateful_adapter`, `:1097`) and `delta < pi.expected_out_value`. The `require!(delta >= expected_out_value)` is skipped (`:910-915`).
5. Output commitments from `pi.commitment_out` are appended unconditionally for every non-dummy slot (`:942-980`); no check that the commitment's owner is `pi.out_spending_pub` or that slot ordering matches; `out_dummy_mask` can mark slot 0 dummy and slot 1 real.
6. For the stateful adapter, the pool prepends `pi.out_spending_pub` as a 32-byte viewing hash to `raw_adapter_ix_data` (`:851-857`, `prepend_viewing_pub_hash_to_action_payload` `:1146`). The Kamino adapter decodes that prefix (`kamino-adapter/src/lib.rs:382`, `decode_per_user_payload:1928`) and derives `owner_pda = find_program_address(["b402/v1","adapter-owner", viewing_pub_hash, mint], adapter_id)` (`:441,470,1899`).
7. `circuits/adapt.circom:252-255` enforces `inSum == publicAmountIn + fee` and `outSum == expectedOutValue`; `outValue[0/1]` can sum to any `expectedOutValue` up to 2^64-1; no exchange-rate relation to input value. `:297` constrains only `outSpendingPubA === outSpendingPub[0]`; `outSpendingPub[1]` is free.

### Attack A — unbacked output note mint / vault drain

1. Attacker funds/shields a tiny amount of an allowed mint (e.g. 1 micro-USDC or 0.1 USDC) to obtain a valid input note + nullifier; or uses any existing small note.
2. Build an adapt proof for:
   - `publicTokenMint = USDC`, `publicAmountIn = input note value` (≤ note value), `relayerFee = 0`;
   - `expectedOutValue = targetAmount` (e.g. target token vault balance or any u64), `expectedOutMint = out_mint` (any enabled token config, e.g. Gwfg token or USDC);
   - output commitment `commitmentOut[0] = Poseidon(TAG_COMMIT, outMintFr, targetAmount, random, outSpendingPub)`; `outSpendingPub` = attacker's spending pub;
   - `actionHash` for an attacker-chosen `action_payload` (any bytes).
3. Call `adapt_execute` (or `adapt_execute_v2` via `commit_inputs`); pass:
   - `adapter_program = 2enwFgcGKJDqruHpCtvmhtxe3DYcV3k72VTvoGcdt2rX` (registered, enabled, allowed disc `82ddf29a0dc1bd1d`);
   - `token_config_in = USDC`, `token_config_out = target mint token config`;
   - `raw_adapter_ix_data = [execute disc 82ddf29a0dc1bd1d][u64 in_amount = small][u64 min_out = 0][u32 len][Borsh KaminoAction::Deposit{ reserve = Kamino USDC reserve, in_amount = small, min_kt_out = 0 }]`. The pool prepends `out_spending_pub` to the payload; the Kamino adapter executes a valid per-user deposit of the small USDC into attacker's Kamino obligation (or any successful Kamino action).
   - remaining accounts: standard Kamino per-user deposit accounts (`reserve`, `lending_market`, liquidity/collateral mint & supply accounts, oracles, farms sentinel, `user_metadata`, `obligation`, `owner_pda = derive(attacker out_spending_pub, USDC)`, `owner_usdc_ata`, etc.) plus b402 nullifier CPI accounts.
4. Pool verifies proof, burns input nullifier, transfers `public_amount_in` USDC to `adapter_in_ta`, invokes Kamino adapter. The adapter deposits into Kamino and sends **0** to `out_vault` (target token), so `delta = 0`. `stateful_voucher_mint = true && 0 < targetAmount` → delta check skipped. Pool appends attacker's commitment of value `targetAmount` for `out_mint`.
5. Attacker builds a normal transact/unshield proof for that output note and calls `unshield` to send `targetAmount` of the target mint from the pool vault to attacker's recipient ATA. Vault balance is drained. Repeat for every enabled mint vault; if target is USDC, any USDC held in the pool vault is drainable.

### Attack B — stealing other users' Kamino obligations

1. Victim's `viewing_pub_hash` is public: it equals `outSpendingPub[0]` in prior adapt calls and is stored in their `pending_inputs` PDA (`derivePendingInputsPda(spending_pub_le)`), which is also the public input in `PendingInputs`.
2. Attacker needs a valid `kUSDC` input note (can create a fake arbitrary-value kUSDC voucher note with Attack A using tiny USDC input; or use any dust kUSDC note). `in_mint = kUSDC` triggers `skip_input_transfer = is_stateful_adapter && is_synthetic_voucher_mint` (`adapt_execute.rs:742-743`), so the pool does not require or transfer kUSDC from the vault.
3. Build adapt proof with:
   - `outSpendingPub[0] = victim viewing_pub_hash` (public input `out_spending_pub`), and `outSpendingPub[1] = attacker spendingPub` (private); `outIsDummy[0] = 1`, `outIsDummy[1] = 0`;
   - `out_mint = USDC`, `expected_out_value = victim obligation redeemable USDC` (or any value ≤ target);
   - input `kUSDC` note value ≥ `publicAmountIn`; `publicAmountIn` can be huge/fake but raw adapter `in_amount` is independent.
4. Raw Kamino action: `KaminoAction::Withdraw{ reserve = USDC reserve, kt_in = victim kUSDC collateral amount, min_underlying_out = 0 }`, with `in_amount` = `kt_in` (raw arg) and `min_out = 0`. Pool prepends `victim viewing_pub_hash`, adapter derives `owner_pda` for victim, validates the provided `owner_pda` account, signs Kamino withdraw via `owner_seeds` (`kamino-adapter/src/lib.rs:1442-1617`), credits victim's owner_usdc_ata, sweeps its entire balance to `adapter_out_ta`, then pool's post-CPI check sees USDC delta; `stateful_voucher_mint` skips if expected > delta (or normal delta check passes if expected == delta). Pool appends output commitment slot 1 built with attacker's private `outSpendingPub[1]` (the slot 0 is dummy, so commitmentOut[0]=0 is permitted; pool never enforces non-dummy owner == public out_spending_pub).
5. Attacker unshields the USDC note; victim's Kamino obligation is drained, attacker receives the underlying USDC.

---

## 4. Before/after state and economics

| Item | Before exploit | After Attack A | After Attack B |
|---|---|---|---|
| Pool `out_vault[target]` | `V` tokens | 0 after unshield (attacker receives `V`) | victim USDC swept through pool to attacker |
| Pool tree `leaf_count` | 693 observed | +1 attacker-owned note (value arbitrary `E`) | +1 attacker-owned output note |
| Attacker net | 0 | `+V - gas - tiny input note` | `+victimUSDC - gas - small setup` |
| Victim / LPs | claim `V` | unbacked liability > reserve (insolvent) | Kamino obligation collateral lost |
| Keeper/admin keys | not used | not used | not used |

- **Capital / flash:** no capital lockup beyond a tiny input note (micro-USDC can be shielded; if Kamino requires a minimum deposit, the adapter's `in_amount` can be small while `expected_out_value` is independent; the current Kamino authority has 0.6639 SOL to pay lazy account rent, and anyone can send SOL to the PDA if it runs out). Attack can be atomic/financed with flash/USDC or repeated across all 127 token vaults.
- **Gate:** needs a valid Groth16 proof for the adapt circuit (public circuit/zkey/SDK; no secret). The circuit's own constraints are satisfied because `outSum == expectedOutValue` and `inSum == publicAmountIn + fee` are independent; the on-chain skip is the only missing delivery check.
- **Current snapshot TVL:** pool canonical token vaults hold only dust at audit block (USDC/WSOL 0; 746,076 units of one pump mint plus 1–4-unit dust in 8 others). The code path applies to all enabled mints up to max_tvl (USDC 100k, WSOL 300 SOL, kUSDC unlimited) and to every user's per-user Kamino obligation; the finding is critical because it is an unprivileged arbitrary-mint/withdraw path in live code.

---

## 5. Reproduction / PoC

Work folder: `research/campaigns/remaining-defi-categories/waves/wave_44/work/b402/`

- `evidence/onchain_state.json` — all EVM + Solana state reads, PDAs, token configs, vault balances, program hashes/slots.
- `evidence/program_feature_markers.txt` — strings proving deployed pool has phase-9/Token-2022 build and deployed Kamino adapter has per-user + cpi-only release paths.
- `poc/exploit_plan.md` — exact transaction/instruction/account sequence, proof witness fields, and account derivations (SDK-level reproduction).
- `recon/sources.md` — full discovery sources (DefiLlama, docs, GitHub, explorers, RPCs, SDK/backend manifests).

Minimal reproduction in a local validator/fork (no mainnet broadcast):
1. Use `@b402ai/solana` / repo `packages/prover` with `circuits/build/ceremony/adapt_final.zkey` to generate an adapt proof with `expectedOutValue` independent of `inSum`, `expectedOutMint = target_mint`, and `commitmentOut[0]` owned by attacker.
2. Build `adapt_execute` (or `commit_inputs` + `adapt_execute_v2` if the pending-inputs path is used) with `adapter_program = Kamino adapter`, raw ix `execute(Deposit)` as in Attack A; ensure a shielded tiny USDC note is spent and the Kamino deposit succeeds (permissionless Kamino deposit is already proven on mainnet by b402's privateLend).
3. Observe `CommitmentAppended` with value `expectedOutValue` even though `out_vault` delta is 0; then call `unshield` with that note and observe target vault decrease by that value.
4. For Attack B, repeat with `outSpendingPub[0] = victim viewing_pub_hash`, `outDummy=[1,0]`, `outSpendingPub[1] = attacker`, raw Kamino `Withdraw` for a victim obligation; observe victim kUSDC collateral redeemed into USDC and attacker output note created.

---

## 6. Root causes / recommended fix

1. In `adapt_execute`, do not skip the slippage check for arbitrary tokens/actions. Require `stateful_voucher_mint` only when:
   - `out_mint == kUSDC` (or a registry-pinned synthetic voucher mint), AND
   - the verified adapter action is the exact Deposit/privateLend action (bind `raw_adapter_ix_data` bytes to a proof-bound `action_payload` / action type / `in_amount`), AND
   - the voucher amount is derived from the observed Kamino obligation state, not an arbitrary `expected_out_value`.
2. Bind the actual adapter instruction bytes to the proof: do not accept separate `args.action_payload` and `raw_adapter_ix_data`; either hash the full raw adapter ix data (including `in_amount`/`min_out`) as the proof's action_hash or require exact equality of embedded payload and args.
3. Constrain output note ownership: enforce every non-dummy `commitment_out[i]` spending pub equals `pi.out_spending_pub` (or publish both output spending pubs and bind the adapter viewing identity to the same owner); disallow `outDummyMask` patterns where a public adapter identity differs from the real output owner.
4. Add explicit tests/fuzz invariants asserting: for any accepted adapt_execute, the total output note value per mint is ≤ actual `out_vault` delta (except explicitly bound voucher path with verified Kamino obligation credit), and no adapter call can use a viewing hash different from the output note's spending pub.
5. Consider rotating/upgrading the pool program via the current upgrade authority, pausing adapts (`PoolConfig.paused_adapts`) and/or pausing the Kamino adapter until the fix lands.

---

## 7. Risks and limitations

- Requires constructing a valid Groth16 proof and Solana transactions; these are normal user capabilities and the circuits/SDK/zkey are public. No admin, keeper, upgrade, or oracle key is needed.
- The exact target vault balances are tiny at the observed snapshot; exploit impact is capped by current vault/Kamino balances until more TVL is deposited. The code flaw remains critical for any deposited value and all future Kamino obligations.
- We did not broadcast any mainnet transaction (read-only campaign rule). All evidence is from pinned-block reads, program dumps/strings, verified sources, and the deterministic code path.
- EVM side (Base/BNB/Arbitrum) was mapped and audited for completeness; the finding is in the Solana pool adapter accounting, not in the EVM Relayer/Railgun contracts.
