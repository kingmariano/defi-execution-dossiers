# Daejin — first LP captures all orphan CLOB LP fees (Solana)

**Slug:** `daejin` · **Track:** `prediction-launchpad` · **Verdict:** EXTRACTABLE · **Confidence:** HIGH

## One-line summary

Daejin's live Solana CLOB market #883 has **0 LP shares** and **880.57 USDC of accrued `lp_fees`**. `add_liquidity` folds 100% of that pre-existing fee balance into `acc_fee_per_share` after the first deposit (50 USDC current `min_liquidity`), so any unprivileged wallet can deposit, call the permissionless `claim_lp_fees`, and `withdraw` **880.57 USDC** from the market vault. Immediate net profit after locking the 50 USDC LP principal is **+830.57 USDC**.

## Deployment and addresses

- **Chain:** Solana mainnet-beta; on-chain snapshot slot **487058414** (2026-12-28), queried via `api.mainnet-beta.solana.com`.
- **CLOB program (production):** `EJMhw3BibsxMj8az8DsE1D8qUpUDyPSssX2tKpWQ3jeM`
  - ProgramData: `65f4qmrFv56i2S4rmq7MBUu7P5RJkRVFsGmDRcW1gEox`, upgrade authority `BshXA5sWV3RhYKLMy2swFbonBGC49EExwm6zAG4UhckS`.
  - Deployed ELF size 802,896 bytes, sha256 `61a2bda80eeab7d281f37799051be30984b56630ff0e23fcfd82e86bfb3ff0ba`.
  - Program ID is embedded in the production frontend config as `SOLANA_MAINNET_PROGRAM_ID`; the live program is newer than the public repo `clob_settlement` source (the deployed `add_liquidity` adds `config`/`gate`/`allowed` accounts), so the PoC uses the deployed ELF and frontend IDL / on-chain account layout.
- **Global config PDA (`clob_config`):** `3WRCybjfyHCWjt3i8biXUaPrz9VfqGxHRN4iReh7Jt58`
  - `ClobConfig { authority: BshXA5... (program upgrade authority), min_liquidity: 50_000_000 raw (50 USDC), bump: 255 }`.
  - `gate` PDA for market 883 (`clob_gate` seed) and attacker `allowed` PDA are uninitialized, so the permissionless path is open.
- **Vulnerable market #883:** `BVQYgySANQ6TVhx1vhkfdtvAYKbXCigkafRAvUTkt4Uk` (`ClobMarket.market_id = 883`)
  - **Vault:** `7244SWpLKd9VvinAtSEqtKbWNvjeM7RQRbZFEANs8JFT` (USDC mint `EPjFWdd5AufqSSqeM2qN1xzybapC8G4wEGGkZwyTDt1v`; vault authority `7u4twrtr2rDuGz3a6vHxbbroPdSjRyFAZep24H4cHf48`).
  - **AMM pool position:** `AyWwV2BBnWMDTiD7nv4MF3vWHpB3MJNL2wDnSFxKH8Me`.
  - Market is **active**: `resolved = false`, `voided = false`, `paused = false`, `fee_bps = 0`; `lp_shares = 0`, `acc_fee_per_share = 0`.

### Pinned before-state (slot 487058414)

| Field | Raw value | USDC |
|---|---:|---:|
| `market.lp_shares` | 0 | 0 |
| `market.lp_fees` (orphan LP fees) | 880,571,499 | 880.571499 |
| `market.acc_fee_per_share` | 0 | — |
| `market.clob_collateral` | 482,300,000 | 482.300000 |
| `market.platform_fees` | 293,772,804 | 293.772804 |
| `market.creator_fees` | 293,523,833 | 293.523833 |
| Vault USDC balance | 2,120,000,059 | 2,120.000059 |
| Config `min_liquidity` | 50,000,000 | 50.000000 |

The remaining vault backing (`2,120,000,059 - 482,300,000 - 293,772,804 - 293,523,833 - 880,571,499 = 169,831,923` raw) is open `ClobPosition` balances plus AMM inventory. The orphan LP fee balance is a real claim on the vault: every trade while `lp_shares == 0` credited `lp_fees` without any LP shares existing to own it.

## Bug and path

1. Fees accrue in `ClobMarket.lp_fees` whenever a taker pays the LP fee. The market currently has **zero LP shares**, so all **880,571,499 raw USDC** of historical LP fees are unowned but sit in the vault.
2. `add_liquidity(amount)` requires only `!resolved && !voided && !paused`, moves `amount` USDC into the vault, mints `amount` LP shares (1 share = 1 raw USDC unit), then executes:
   ```rust
   market.lp_shares += new_shares;
   if market.lp_fees > 0 {
       let inc = (market.lp_fees as u128) * 1e12 / market.lp_shares as u128;
       market.acc_fee_per_share += inc;
       market.lp_fees = 0;
   }
   ```
   The entire pre-existing `lp_fees` balance is divided by the **new** total shares. The first LP therefore receives 100% of fees that accrued while no LP existed. The current `ClobConfig.min_liquidity` floor is 50 USDC (`50_000_000` raw); depositing exactly that amount is sufficient.
3. `claim_lp_fees` is permissionless and computes the first LP's pending fees: `50000000 * (880571499 * 1e12 / 50000000) / 1e12 = 880571499` raw. It credits that amount to the attacker's `ClobPosition` (`clob_position` PDA) without reducing any other user's balance.
4. `withdraw(880571499)` transfers the credited balance from the vault to the attacker's USDC token account. No role, signature other than the attacker's own, gate approval, or existing LP position is required.

### PoC result (deployed ELF + pinned mainnet accounts, LiteSVM)

Executed against the actual deployed program ELF and mainnet account snapshot in LiteSVM (`litesvm@1.6.5`):

- **Transaction 1 — `add_liquidity(50_000_000)`:** success. `lp_shares = 50,000,000`, `lp_fees` folded to `0`, `acc_fee_per_share` becomes `17,611,429,980,000`. Vault rises from `2,120,000,059` to `2,170,000,059`.
- **Transaction 2 — `claim_lp_fees()`:** success. Attacker `ClobPosition` credited **`880,571,499` raw USDC**; attacker `reward_debt` set to full accrued amount.
- **Transaction 3 — `withdraw(880,571,499)`:** success. Vault falls to **`1,289,428,560`** raw; attacker USDC rises from `100,000,000` fixture to **`930,571,499`** raw.

| Balance | Before | After | Delta |
|---|---:|---:|---:|
| Attacker USDC | 100,000,000 | 930,571,499 | +830,571,499 raw (+830.571499 USDC) |
| Market vault | 2,120,000,059 | 1,289,428,560 | -830,571,499 raw (net of 50 USDC deposit and 880.571499 withdrawal) |
| `market.lp_fees` | 880,571,499 | 0 | -880,571,499 |
| `market.lp_shares` | 0 | 50,000,000 | +50,000,000 |

## Economics

- **Immediate liquid profit:** 880.571499 USDC claimed − 50 USDC LP deposit = **+830.571499 USDC** (net of the deposit still held as LP shares).
- **Upside:** the attacker is the sole LP with 50,000,000 shares; after market resolution and AMM settlement, `remove_liquidity` can burn those shares and pay the attacker's pro-rata share of `amm.balance`, recovering the 50 USDC principal (total possible gain 880.571499 USDC). `remove_liquidity` reverts while `!market.resolved` or while the AMM has unclaimed outcome shares, so the 50 USDC is the only capital locked, with resolution timing risk.
- **Capital required:** 50 USDC + Solana transaction fees (<0.01 USDC equivalent at current fees). No flash loan or privileged access is required.
- **Race condition / competition:** because `add_liquidity` is permissionless, the first LP to transact captures all fees. The opportunity remains live as long as `lp_shares == 0` and the market is active; at snapshot slot 487058414 the balance was still 880.57 USDC and rising with trading fees. Any attacker must beat keepers/other LPs to the transaction; once one LP deposits, `lp_fees` becomes 0 and the window closes for others.
- **Why this is unprivileged:** `add_liquidity`, `claim_lp_fees`, and `withdraw` have no authority/signature constraint beyond the caller's own signer; the market gate and wallet-allowlist PDAs are uninitialized, `paused == false`, and the global `ClobConfig` only enforces the 50 USDC minimum.

## Root cause and invariants broken

- `market.lp_fees > 0` with `market.lp_shares == 0` is an unowned accounting balance. `add_liquidity` does not sweep/reserve orphan fees for the protocol/treasury, nor track a pre-deposit fee index; it computes `inc = lp_fees / total new shares` after adding shares, so a single first depositor captures all historical fees.
- Breaks share/fee conservation (`INV-PRD-02`/`INV-PRD-05` class): accrued fees are allocated to a party that did not provide the liquidity during the accrual period. The protocol/creator fee shares were already separately accounted, but the LP fee share was never assigned to any LP; the first depositor now receives it.
- Related class: `U-02` custody/solvency and `U-07` fee/reward accounting — an unowned vault residual is claimable by an arbitrary later entrant.

## PoC and reproduction

All files are under `research/campaigns/remaining-defi-categories/waves/wave_47/work/daejin/poc/`:

- `poc_883_fee_capture.js` — LiteSVM harness (parse pinned accounts, load deployed ELF, derive attacker PDAs, execute `add_liquidity` → `claim_lp_fees` → `withdraw`, assert preconditions, print state deltas).
- `poc_883_accounts.json` — pinned mainnet account snapshot (market, vault, AMM, USDC mint, config) at slot `487058414`; each account's base64 data and owner are recorded.
- `clob_settlement_deployed.so` — exact deployed program ELF (sha256 `61a2bda80eeab7d281f37799051be30984b56630ff0e23fcfd82e86bfb3ff0ba`).
- `package.json` / `package-lock.json` — `litesvm@1.6.5`, `@solana/web3.js`, `@solana/kit`.
- `poc_run.log` — captured successful run output.

Reproduce from the workspace:

```bash
cd research/campaigns/remaining-defi-categories/waves/wave_47/work/daejin/poc
npm ci   # node_modules is not committed
node poc_883_fee_capture.js
```

A separate live check at slot `487055939` showed the same market still had `lp_shares = 0` and `lp_fees = 880,342,683` raw, confirming the state is live and moving; the pinned snapshot at slot `487058414` has `lp_fees = 880,571,499`. A `getProgramAccounts` scan of all 55 `ClobMarket` accounts (dataSize 364) found only market 883 with `lp_shares == 0 && lp_fees > 1 USDC` (total 880.426959 USDC across all markets at scan time). The exact value continues to grow as trading fees accrue.

## Risks, limitations, and notes

- **Not broadcast:** read-only audit; no mainnet transaction was sent. The PoC executes in LiteSVM against the deployed ELF and a pinned mainnet account snapshot, so it does not prove current validator ordering/rent state beyond the snapshot, but all instruction accounts and program logic are from the deployed binary and current chain state.
- **Deployed program differs from repo:** the public `clob_settlement` repo source has the same fee-fold bug but not the newer `config`/`gate`/`allowed` accounts; the PoC uses the deployed program (ProgramData ELF) and the frontend IDL plus on-chain `ClobConfig` layout (`min_liquidity = 50_000_000`). Passing uninitialized `gate`/`allowed` PDAs succeeds because no gate/allowlist is enabled for this market.
- **Capital lockup:** the 50 USDC LP principal cannot be withdrawn until `market.resolved` and AMM share settlement; if the market is voided without resolution or resolution is delayed, principal recovery may be delayed/uncertain. Even writing off the full 50 USDC, the attack is +830.57 USDC.
- **Fee source:** `lp_fees` was accumulated from real taker fees on market 883 while `lp_shares == 0`; the vault balance is real USDC. No user position is debited by `claim_lp_fees` beyond the already-accounted fee pool, so the attacker extracts protocol-designated LP fees rather than other users' principal.
- **Other markets:** at the scan slot no other market had `lp_shares == 0 && lp_fees > 1 USDC`; markets 397 and 423 had nonzero `lp_shares` (10,650,000 and 1,000,000 shares) and `lp_fees = 0`. So the live exploit surface at this pin is market 883 only.
