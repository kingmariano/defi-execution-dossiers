# Step Finance — staking `unstake` accepts permissionless SPL burns from incinerator-owned xSTEP, letting anyone redeem 7,273.527 xSTEP for 11,693.577 STEP from the vault

**Detection:** verified by read-only mainnet `simulateTransaction` at Solana slot **487,520,833** (`https://api.mainnet-beta.solana.com`; snapshot 2026-12-29) against the live deployed program and bank state. No transaction was broadcast.
**Protocol:** Step Finance (DefiLlama `Portfolio Tracker`, `services-tools` track; queue/audit rank 3154; Solana; DefiLlama `deadFrom` 2026-02-23 after wind-down following the 2026-01-31 treasury hack)
**Primary chain:** Solana mainnet-beta

## Primary addresses / programs

- **Staking program:** `Stk5NCWomVN3itaFjLu382u9ibb5jMSHEsh6CuhaGjB` — executable BPFLoaderUpgradeable program; ProgramData `CGAkmhCDXyzfAmfG7Jy3Hs6WgnH4ZXfJUM1UPS26LMBn` (deploy slot 230,276,693; ELF 763,792 B; sha256 `a081524f08025b46c69ebd26e09f6917ae779e3012b3e8316a8b0d606691dd84`); upgrade authority `29ZTqmxmo7FaFjeJKcGdRSZSkB87sHxFr17pKo8DcsiG` (set via setAuthority at slot 230,175,937). Source: `step-finance/step-staking` (`programs/step-staking/src/lib.rs`, Anchor 0.21-era code; deployed instruction set is the original `Initialize / WithdrawNested / ReclaimMintAuthority / Stake / Unstake / EmitPrice`, args `(nonce u8, amount u64)`).
- **STEP mint:** `StepAscQoEioFxxWGnh2sLBDFp9d8rvKz2Yp39iDpyT` — SPL Mint, decimals 9, supply `329,980,118.185590931`, mint authority `null`.
- **xSTEP mint:** `xStpgUCss9piqeFUk2iLVcvJEGhAdJxJQuwLkXP555G` — SPL Mint, decimals 9, supply `27,902,161.535422722`, mint authority `ANYxxG365hutGYaTdtUQG8u2hC4dFX9mFHKuzy9ABQJi`.
- **Staking vault / xSTEP authority PDA:** `ANYxxG365hutGYaTdtUQG8u2hC4dFX9mFHKuzy9ABQJi` — derives from `[STEP mint]` under the staking program (bump 253); is both the SPL token account holding STEP (owner field = itself, mint = STEP) and the xSTEP mint authority. Vault balance at snapshot: **44,858,027.233438673 STEP** (`44,858,027,233,438,673` base units).
- **Permissionless-burn sink account exploited:** `5ZUfV4HWzCBHWDqNBCaqcsEFwZoY1k1quniAXpLY7hZj` — SPL xSTEP token account whose owner field is the Solana incinerator `1nc1nerator11111111111111111111111111111111`; balance **7,273.527487618 xSTEP** (`7,273,527,487,618` base units), `2,039,280` lamports rent.
- **SPL Token program:** `TokenkegQfeZyiNwAJbNbGKPFXCWuBvf9Ss623VQ5DA` (legacy SPL Token; `process_burn` allows permissionless burns when source account owner is system program or incinerator).
- **Fee wallet (off-chain custody):** `5Cebzty8iwgAUx9jyfZVAT2iMvXBECLwEVgT6T8KYmvS` — system account, 20,877,057 lamports + 419 token accounts mostly dust/spam; not program-controlled.
- **Legacy/associated programs from lineage sweep:** `ScMpNpEQatFrV1JBQySx6h1cdMHhuvBBPNLDhHojtno` (`step-compounder`, ProgramData `6wMaXu…`, authority `29ZT…`, 0 program accounts, no value), `SRwd1XTVscKXu9nMU8f6MfEf9cAzGPmbMe69CFmHvAH` (`reward-pool`, ProgramData `DVqy…` missing → non-runnable dead program), `CChTq6PthWU82YZkbveA3WDf7s97BWhBK4Vx9bmsT743` (`token-vesting`, ProgramData `C6Wy…`, shared authority `5vmML…`, 37,793 accounts, **0** with STEP mint), `TSTRWEbxZThF6gVguT9vjieShpJsC1Ln9PBARCnGzxv` (`call-option-rewards`, absent on mainnet).

## Bug

The deployed staking program is a single-token staking vault (`xSUSHI`-style): users `stake(amount)` STEP into the vault `ANYxx…` and receive xSTEP at `floor(amount * xSTEP_supply / vault_balance)`; `unstake(amount)` burns xSTEP from `x_token_from` with `x_token_from_authority` as a signer and transfers `floor(amount * vault_balance / xSTEP_supply)` STEP from the vault to `token_to`.

The `Unstake` account struct does **not** constrain `x_token_from` to an account owned by / delegated to `x_token_from_authority`:

```rust
pub struct Unstake<'info> {
    #[account(address = STEP_TOKEN_MINT)]
    pub token_mint: Box<Account<'info, Mint>>,
    #[account(mut, address = X_STEP_TOKEN_MINT)]
    pub x_token_mint: Box<Account<'info, Mint>>,
    #[account(mut)]
    pub x_token_from: Box<Account<'info, TokenAccount>>, // any xSTEP token account
    pub x_token_from_authority: Signer<'info>,           // any signer
    #[account(mut, seeds = [token_mint.key().as_ref()], bump = nonce)]
    pub token_vault: Box<Account<'info, TokenAccount>>,
    #[account(mut)]
    pub token_to: Box<Account<'info, TokenAccount>>,     // any STEP token account
    pub token_program: Program<'info, Token>,
}
```

`unstake` then calls:

```rust
token::burn(cpi_ctx /* mint=x_token_mint, from=x_token_from, authority=x_token_from_authority */, amount)?;
let what = (amount as u128) * (total_token as u128) / (total_x_token as u128);
token::transfer(/* from=token_vault, to=token_to, authority=token_vault PDA */, what)?;
```

Legacy SPL Token's `process_burn` skips owner/delegate validation when the source token account's `owner` field is the system program (`11111111111111111111111111111111`) **or the incinerator** (`1nc1nerator11111111111111111111111111111111`):

```rust
if !source_account.is_owned_by_system_program_or_incinerator() {
    // delegate / owner validation, allowance checks ...
}
```

Therefore an attacker can pass the incinerator-owned xSTEP account `5ZUfV4…` as `x_token_from` with **their own signer** as `x_token_from_authority`, burn the 7,273.527487618 xSTEP inside it without any authority over the incinerator account, and receive the vault's proportional STEP `what = 11,693.577707537 STEP` into an attacker-chosen `token_to` (their own STEP ATA). The staking program never checks `x_token_from.owner == x_token_from_authority.key()`, never rejects system-program/incinerator-owned source accounts, and never constrains `token_to` ownership (attacker directs it to their ATA). This is the exact issue the post-shutdown `step-finance-oss/step-staking` renewed reference adds a `token_authority()` check for (`owner != Pubkey::default() && owner != INCINERATOR`), while mainnet still runs the original binary.

## Attack path (unprivileged, single transaction)

1. Attacker generates a fresh keypair and (optionally) creates its own STEP associated token account `ATA(attacker, STEP)` via the Associated Token Program (or uses an existing STEP token account; `token_to` does not need to be signer-owned).
2. Attacker submits one transaction with Anchor instruction `unstake(nonce = 253, amount = 7_273_527_487_618)` (discriminator `sha256("global:unstake")[0..8]`) to `Stk5NCWom…`, accounts:
   - `STEP mint` (readonly), `xSTEP mint` (writable), `x_token_from = 5ZUfV4…` (writable, incinerator-owned), `x_token_from_authority = attacker` (signer, readonly), `token_vault = ANYxx…` (writable), `token_to = attacker STEP ATA` (writable), `Tokenkeg…` (readonly).
3. SPL Token `burn` succeeds despite attacker not being owner/delegate because source account owner is `1nc1nerator…`; xSTEP supply drops by 7,273.527487618 xSTEP and the incinerator account becomes 0.
4. Staking program transfers `floor(7,273,527,487,618 * 44,858,027,233,438,673 / 27,902,161,535,422,722) = 11,693,577,707,537` base units = **11,693.577707537 STEP** from the vault `ANYxx…` to the attacker's STEP ATA. No role, ownership, whitelist, oracle, or extra signature is required.

The exploit is one-shot for this sink account: after burning, its xSTEP balance is 0. There are no system-program-owned xSTEP token accounts (0 returned by `getTokenAccountsByOwner(system program, mint=xSTEP)`), and no other incinerator-owned xSTEP account besides `5ZUfV4…` (1 returned). The nested ATA `Ce8eFHvL71r67iVBNNjkS46YxzmCBP3QhqQKgCAHKCPP` for the vault does not exist at snapshot, so the separate `withdraw_nested` rent-redirect is not currently realizable; if it is ever created, `withdraw_nested` would let any caller redirect its 2,039,280 lamports rent to an arbitrary `refundee` (secondary conditional issue).

## Before / after state (mainnet simulation at slot 487,520,833; account state slot 487,520,453)

| Account | Before | After exploit | Delta |
|---|---:|---:|---:|
| Staking vault `ANYxx…` STEP | `44,858,027,233,438,673` base units (44,858,027.233438673 STEP) | `44,846,333,655,731,136` base units (44,846,333.655731134 STEP) | **−11,693.577707537 STEP** |
| Incinerator xSTEP account `5ZUfV4…` | `7,273,527,487,618` base units (7,273.527487618 xSTEP) | `0` | −7,273.527487618 xSTEP |
| xSTEP mint supply | `27,902,161,535,422,722` base units (27,902,161.535422722 xSTEP) | `27,894,888,007,935,104` base units (27,894,888.007935104 xSTEP) | −7,273.527487618 xSTEP |
| Attacker STEP ATA | `0` | `11,693,577,707,537` base units (11,693.577707537 STEP) | **+11,693.577707537 STEP** |
| Simulation fee | — | `10,000` lamports (0.00001 SOL); units consumed 58,041 | — |

Exact exchange rate before: `44,858,027,233,438,673 / 27,902,161,535,422,722 = 1.607690041378691 STEP/xSTEP`; payout `floor(7,273,527,487,618 × 1.607690041378691) = 11,693,577,707,537` base units. Evidence: `research/campaigns/remaining-defi-categories/waves/wave_64/work/step-finance/evidence/{simulation-result.json,simulation-summary.json,onchain_state.json}`.

## Economics

- **Gross extraction:** 11,693.577707537 STEP × **$0.00008982192069290917/STEP** (DefiLlama coins `solana:StepAscQoEioFxxWGnh2sLBDFp9d8rvKz2Yp39iDpyT`, confidence 0.99, timestamp 1798560481) = **$1.050339609462759**.
- **Gas/fees:** simulated fee `10,000` lamports = `0.00001 SOL` × **$58.913/SOL** (DefiLlama coins `coingecko:solana`, timestamp 1798574406) = **$0.000589**. Creating the attacker STEP ATA costs 2,039,280 lamports rent (`$0.12014`) as temporary capital, recoverable by closing the ATA (~5,000 lamports `$0.000295` fee); total irrecoverable fee ~`15,000` lamports = `$0.000884`.
- **Net:** **+$1.04946** after tx+close fees (or **+$1.04975** before ATA close); strictly positive. No capital lockup, flash loan, oracle, whitelist, or privileged role is needed (only temporary ATA rent).
- **Supply/backing:** attacker burns 7,273.527487618 xSTEP from a sink account that had no owner able to redeem it normally, and redeems 11,693.577707537 STEP from the vault. Remaining vault 44,846,333.655731134 STEP still backs 27,894,888.007935104 xSTEP at the same exchange rate; the exploit is limited to the sink-held xSTEP balance and does not break remaining solvency.

## PoC / reproduction

- Script: `research/campaigns/remaining-defi-categories/waves/wave_64/work/step-finance/poc/simulate_unstake.py` (read-only; no broadcast, no private key).
- Run: `python3 research/campaigns/remaining-defi-categories/waves/wave_64/work/step-finance/poc/simulate_unstake.py`
- Result at simulation slot **487,520,833**: `err: null`; logs show Associated Token create + `Program Stk5NCWom… invoke [1]` / `Program log: Instruction: Unstake` / two SPL Token CPIs (burn + transfer) / `Program Stk5NCWom… success`; `preTokenBalances`: `5ZUfV4…` xSTEP 7,273.527487618, vault STEP 44,858,027.233438673; `postTokenBalances`: `5ZUfV4…` xSTEP 0, attacker ATA STEP 11,693.577707537, vault STEP 44,846,333.655731134; `unitsConsumed: 58,041`, `fee: 10,000` lamports.
- Saved full response: `.../work/step-finance/evidence/simulation-result.json` (slot 487,519,070 run) and `simulation-summary.json` (slot 487,520,833 run).

## Risks, limitations and side notes

- **Limited to sink balance:** the exploit depends on the incinerator-owned xSTEP account `5ZUfV4…` still holding 7,273.527487618 xSTEP. If anyone burns or moves that balance (permissionless burn is possible for anyone), or the staking program is upgraded by authority `29ZTqm…`, the extraction disappears. No other sink-owned or system-program-owned xSTEP accounts exist at snapshot.
- **Privileged/admin paths excluded:** upgrade authority `29ZTqm…` and shared authority `5vmML…` are privileged and not counted; fee wallet `5Ceb…` is off-chain team custody (exec-device compromise in Jan 2026 drained ~$40M treasury; that was key/off-chain, not a smart-contract bug). Step's Feb 2026 wind-down and claims process are off-chain/claim-portal operations and are not audited as contracts.
- **Token-vesting / old programs:** `token-vesting` (`CChTq…`) has 37,793 accounts but **0** with STEP mint (`getProgramAccounts` memcmp offset 32 = STEP); its `unlock` pays only the stored destination account, and `change_destination` requires the current destination owner signer — no unprivileged STEP theft found. `reward-pool` old program `SRwd…` has missing ProgramData (dead/unrunnable). `step-compounder` `ScMp…` owns 0 program accounts and has no value. `call-option-rewards` `TSTR…` is not deployed on mainnet. The 7 other programs under shared authority `5vmML…` are Solana Name Service/Bonfida programs identified via GitHub code search and are out of this target's scope.
- **Secondary conditional issue:** `withdraw_nested` transfers the vault's associated-token-account STEP (if any) to the vault and closes the ATA sending its rent to caller-chosen `refundee` without a signer check. The vault ATA `Ce8eFHvL71r67iVBNNjkS46YxzmCBP3QhqQKgCAHKCPP` does not exist at snapshot, so this is not currently exploitable; if someone creates it, any caller can claim its ~0.00203928 SOL rent (the STEP, if any, goes to the vault).
- **Falsifier:** The EXTRACTABLE verdict is overturned if at Solana mainnet state the incinerator-owned account `5ZUfV4…` has xSTEP balance 0 / is closed, or `Stk5NCWom…` has been upgraded such that its `unstake` rejects `x_token_from` owner = incinerator (e.g., new binary with `token_authority` check), or a `simulateTransaction` with the exact instruction above returns an error or fails to credit `floor(7,273,527,487,618 × vault / xSTEP_supply)` STEP to the attacker's `token_to`, or the vault's STEP balance is zero.
