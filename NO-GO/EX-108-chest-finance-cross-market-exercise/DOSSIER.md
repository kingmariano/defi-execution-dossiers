# Chest Finance — cross-market `exercise_chest` vault drain (Solana)

**Protocol:** Chest Finance (Treasure Island, prev. Chest) — Options Vault on Solana
**Chain:** Solana mainnet
**Program:** `E9vP6o8Cn77GZqnbhQjagXjFChda9f4KtDsa9TrsB37t` (upgradeable; ProgramData `9VbjQJKRHubCAGm8JrkGgv23RxE24p6PE4mDD5Z89JrG`; upgrade authority `HrKUXg8SQKZZeBvCaoL8J5xSyHbUetwG6Y9RR8XLfMLD`)
**Verdict:** EXTRACTABLE — confidence HIGH (live read-only mainnet simulation; same path already used on 2026-09-23 to drain ~$700k)
**Wave 18 / agent 8** · queue rank 865 · target `chest-finance.json`

## Core addresses (pinned slot 484,988,064; blockheight 462,989,357)

| Role | Address |
|---|---|
| State PDA (`state`) | `4Temug2WauKKZGGs93P4W37nQ9JUMCMYKemVnB7mwMhd` |
| StateSigner / vault authority PDA | `3SGP67y3XAxZivaz2peNTxS6E44cQXErnEMyBXaCeT2n` |
| Markets PDA | `616XMUJQM9qfseWYSouYa67AL4ubmmGCWG16j8kFMfvq` |
| Resolved Chest (market 0 chain) | `6euP7UwiBgyBBXzQxNHLhpWFXHcB5NdX1k6YbAv6p27t` |
| Contract / option mint of 6euP | `FRgVZWtKDwiCByTkGwzxyQjk7yL8acSMnrtKMwce7dNa` (0 decimals) |
| Contract holder A (unprivileged) | `9g4Wk1wBvjJDQnPZRKZ85XavRqLLJ6D1HYdFLMxpq987` owned by `2HCafVrE1G6HYg3DcBnHgQ6nVjxVv3RaVE57U5cb1HnW` — balance 3,644,440,223,917 FRgVZW |
| Contract holder B (unprivileged) | `DynNoi6HjeTQ3GR1prZ1ksRxfWCpx3f7mJmPk8ZETJNV` owned by `7b48D8Gg1tuA1mXs5nqxJHCpN2izS4SNBmx4HiRNapom` — balance 513,450,000,000 FRgVZW |
| Market 5 vault (CASH, 6 dec) | `5Q4h5MiwaXdqzzKGTJVtwUhKM5bKAEHqCyqvbaLb3m1M` — 387,211,457,155 raw CASH |
| Market 6 vault (FIDA, 6 dec) | `Jz2wQCLRS83rh28zckkJ5xNEynP8R9mUmpiurVimFzw` — 2,316,543,787 raw FIDA |
| Market 2 vault (soETH, 6 dec) | `DWstpcgQ1MzUDms9oBE2Re5NW9mMVaWgZgM9mohoWqQY` — 3,269,250 raw soETH |
| Market 3 vault (legacy soBTC, 6 dec) | `6C2Je5YqUzymSQx5zjatSnbcxhZAf8i4vmpgDoF2Fwgx` — 6,426,961 raw |
| Market 1 vault (mSOL) | `HMxCCyETQGQcjZBh3nbDsWXwGQnUgUjpi2uVt3iWsvyb` — 0 (drained 2026-09-23) |
| Market 4 vault (USDC) | `46WZrsJ2ofrhQieRmxDyKN1h9uc9BFUTScpmD2NekMPQ` — 0 (drained 2026-09-23) |
| Market 0 native SOL | held as lamports on `3SGP...` — 0 lamports at pin |
| Extra 3SGP USDC account | `A5d3GSm8KpoGB7RTKMR1W2VakB3mwCdv7EgBvQwRuLX` — 3,680,405 raw (NOT a market vault; rejected by `exercise_chest`, error 301 InvalidChestMarket) |

## Bug

`exercise_chest` pays a resolved chest's option payout from **any** vault that is registered in `Markets`, without checking that the passed `chest` belongs to the market/chain that owns that `vault`.

```
exercise_chest(
  state, stateSigner, authority, tokenAcc,
  markets, chest, vault, contractTokenAcc, contractMint,
  tokenProgram, systemProgram, amount
)
```

- The payout ratio (`payout_per_contract`, logged as `0.999999999916042`) is derived from the passed `chest` (`maxPayout / mintedContracts` of resolved Chest `6euP`, market 0/SOL chain).
- The transfer source is the caller-supplied `vault` (must equal some `markets[i].vault`), signed by the `stateSigner` PDA `3SGP...`.
- `chest` is never bound to that market: `6euP` is in market 0's 64-chest chain, yet calling `exercise_chest` with `vault = markets[5].vault` (CASH) or `markets[6].vault` (FIDA) succeeds and pays out in that vault's raw token units.
- The same numerical payout per contract (~1 raw unit) is applied to any asset's raw decimals, so one chest's contract tokens become a claim on every other market's vault.
- `fund_chest` is permissionless and historically let funders mint huge contract counts for a tiny premium (market 0's `totalLocked` was inflated to 2,569,432,444,601,755,399 raw lamports, so 6euP's 8,373,450,000,000 contracts cost only 6,518 lamports in total across CMM99, 2HCaf and 7b48D8). The remaining contract supply is held by unprivileged accounts above; the Sep 23, 2026 transactions show the same path was used to drain markets 4, 1 and 0 in one tx.

## Path / PoC (read-only mainnet simulation, no broadcast)

PoC script: `waves/wave_18/work/chest-finance/chest_poc.py`
Output: `waves/wave_18/work/chest-finance/chest_poc_output.txt`

The script builds the exact transaction and sends it to `simulateTransaction` with `sigVerify=false` (the unprivileged holder `2HCaf...` is used as instruction signer; no private key is required or used; nothing is broadcast). The simulation executes against the live deployed program and current mainnet state.

### Drain 1 — market 5 CASH vault

```
exercise_chest(
  authority           = 2HCafVrE1G6HYg3DcBnHgQ6nVjxVv3RaVE57U5cb1HnW (unprivileged contract holder, signer)
  tokenAcc            = 5nyuS2FzeT4pa8pVsrbnawohC5FXqkijRqUnBMFAvDBF (CASH destination)
  markets             = 616XMUJQM9qfseWYSouYa67AL4ubmmGCWG16j8kFMfvq
  chest               = 6euP7UwiBgyBBXzQxNHLhpWFXHcB5NdX1k6YbAv6p27t  (market 0 chain!)
  vault               = 5Q4h5MiwaXdqzzKGTJVtwUhKM5bKAEHqCyqvbaLb3m1M  (market 5 CASH vault)
  contractTokenAcc    = 9g4Wk1wBvjJDQnPZRKZ85XavRqLLJ6D1HYdFLMxpq987
  contractMint        = FRgVZWtKDwiCByTkGwzxyQjk7yL8acSMnrtKMwce7dNa
  amount              = 387211457188
)
```

Simulation result at slot ~484,988,064: `err: None`, `unitsConsumed: 36215`
- Log: `payout_per_contract 0.999999999916042`; `total_payout 387211457155`
- Vault `5Q4h5...` CASH: **387,211,457,155 → 0**
- Destination `5nyuS2...` CASH: 123,900 → **387,211,581,055** (+387,211,457,155)
- `9g4Wk...` FRgVZW contracts: 3,644,440,223,917 → **3,257,228,766,729** (−387,211,457,188 burned)

### Drain 2 — market 6 FIDA vault

```
chest            = 6euP... (same market 0 chest)
vault            = Jz2wQCLRS83rh28zckkJ5xNEynP8R9mUmpiurVimFzw (market 6 FIDA vault)
tokenAcc         = 9miTRpmrJwWgzyuTZpgCLMEEweQruYHEQV4C5Pv7Ndbb (FIDA destination)
amount           = 2316543788
```

Simulation result: `err: None`, `unitsConsumed: 36228`
- Log: `payout_per_contract 0.999999999916042`; `total_payout 2316543787`
- Vault `Jz2wQ...` FIDA: **2,316,543,787 → 0**
- Destination `9miTRpm...` FIDA: 62,700 → **2,316,606,487** (+2,316,543,787)
- `9g4Wk...` FRgVZW contracts: 3,644,440,223,917 → **3,642,123,680,129** (separate simulation from initial state)

Additional simulation: `exercise_chest` with `vault = DWstpcg...` (market 2 soETH, 3,269,250 raw) also succeeded and paid 3,269,250 raw soETH (`err: None`, 36,056 CU). `vault = A5d3G...` (extra USDC account not in markets) reverted with `Custom 301` (`InvalidChestMarket`, 0x12d), confirming the vault must be one of the seven `markets[i].vault` accounts but the chest does not need to belong to that market.

### Historical precedent (same bug, already exploited)

Transaction `3CV49nGvNWmVQ49fxHFsZvwsfonbGKhit9bgozwaN7ikPCMgeZdhdmfcDSxyf5mZwdFyd7KHNYUb5rWyEWjDbzkz` (slot 449,843,888, blockTime 1790203856 = 2026-09-23) executed three `exercise_chest` instructions with the **same chest 6euP / mint FRgVZW** but three different markets' vaults:
- vault `46WZ...` (market 4 USDC): paid **80,235.772732 USDC** (total_payout 80,235,772,732) for 80,235,772,739 contracts burned;
- vault `HMxCC...` (market 1 mSOL): paid **2,273.627429393 mSOL** (total_payout 2,273,627,429,393) for 2,273,627,429,584 contracts burned;
- vault `2HYk...` / native SOL (market 0): paid **1.696573759 SOL** (1,696,573,759 lamports) for 1,696,573,760 contracts burned.

DefiLlama Chest TVL fell from $729,162 (2026-09-23) to $1,290 (2026-09-24). The same 6euP contract-holder accounts still hold 4,157,890,223,917 FRgVZW tokens in total (2HCaf 3,644,440,223,917 + 7b48D8 513,450,000,000), so the residual vaults are still drainable.

## Economics

| Item | Amount | USD (2026-12-23) |
|---|---:|---:|
| CASH vault | 387,211.457155 CASH | ~$842.9 (implied by DefiLlama protocol TVL $848 incl. ~$3.68 USDC; CASH itself is unlisted on Jupiter) |
| FIDA vault | 2,316.543787 FIDA | 2,316.543787 × $0.010568 ≈ $24.48 (DefiLlama coins, ts 1798026614) |
| soETH vault | 3.26925 soETH | ~$0 (legacy Sollet asset, illiquid) |
| soBTC vault | 6.426961 legacy BTC | ~$0 (legacy Sollet asset, illiquid) |
| Extra USDC `A5d3G...` | 3.680405 USDC | $3.68 — not drainable by this path (not a market vault; `InvalidChestMarket`) |
| **Extractable total (this path)** | — | **≈ $867** (CASH + FIDA ≈ $867.4; plus nominal soETH/soBTC) |

Cost to the attacker: only transaction fee (≈ 5,000–10,000 lamports per instruction; ~0.00003 SOL) and zero capital outlay because the contract tokens are already held by the unprivileged holder accounts (burn amounts are repaid via payout). Net profit ≈ **+$867** for the holder of the existing FRgVZW tokens (burn amounts 387,211,457,188 + 2,316,543,788 are negligible against the 3,644,440,223,917 balance).

**Gate/precondition:** the caller must control a resolved chest's contract-token account (here `9g4Wk...` owned by `2HCaf...`, or `DynNoi...` owned by `7b48D8...`; the tokens are freely transferable SPL tokens). This is not an admin/governance/manager role; both holders acquired contracts through the permissionless `fund_chest` instruction (2HCaf funded 6euP in `41cgSxVV...` for 4,670 lamports; 7b48D8 in `w934mq...` for 400 lamports; CMM99 in `2rHEp...` for 1,448 lamports). A fresh actor cannot currently mint new contracts because the only Funding-state chest (`EXJEr...`, market 1) is fully funded (`ExceededMaxContracts`) and `resolve_chest` on a non-Active chest reverts (`InvalidChestState`, 307); however any holder/buyer/transferee of existing resolved-chest contracts can execute the drain, and the Sep 23 exploit demonstrates the full path.

## Risks / notes

- Read-only PoC: `simulateTransaction` only; no mainnet transaction was broadcast, no private key was used, no state was modified.
- The simulation uses `sigVerify=false` because we do not hold `2HCaf`'s private key; the runtime executes the real program at current mainnet state with authority `2HCaf...` marked as signer. Any party that controls `2HCaf` (or receives the transferable FRgVZW tokens) can submit the identical transaction with a real signature.
- Root cause is an accounting/authorization gap in the deployed legacy program; fixing requires binding `chest` to the market owning `vault` (and checking the chest is in that market's chain) in `exercise_chest`, or deprecating/upgrading the program.
- 63 of the 71 `3SGP`-owned token accounts are spam/airdrop token accounts (nonzero but not valued); 64 nonzero token accounts total. They are not part of the 7 market vaults. The extra USDC account `A5d3G...` (3.68 USDC) is excluded by the market-vault check.
- Program upgrade authority `HrKUX...` is a single system account; an upgrade could also patch the issue, but that is a privileged admin path and not the finding.
