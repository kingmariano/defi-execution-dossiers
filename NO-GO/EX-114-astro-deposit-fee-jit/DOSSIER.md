# Astro — JIT LP capture of the 2% depositor dilution fee in BankrollVault (plus same-block `lastDepositBlock` transfer bypass)

- Campaign target: `astro` (queue rank 955, wave 20, agent 3)
- Track/category: `nft-gaming` / `Luck Games` (Robinhood Chain)
- Chain: Robinhood Chain (chain id **4663**), pinned block **144,923,656** (hash `0x23114d65016aed8b9c3736923dcf267765a27713f378286a53344265ab672c47`, timestamp `1798034850`, base fee `20,038,000` wei)
- Verdict: **EXTRACTABLE** — confidence **MEDIUM** (conditional on a subsequent victim deposit; no victim action was present at the pin, and the vault/game had been dormant for ~62 days)
- Dossier path: `extractables/astro-deposit-fee-jit.md` (no EX number assigned; parent assigns)
- PoC: `research/campaigns/remaining-defi-categories/waves/wave_20/work/astro/fuzz/test/AstroPoC.t.sol`; supporting harness `AstroCore.t.sol`
- Logs/evidence: `.../work/astro/evidence/astro_poc_final.log`, `astro_core_tests.log`, `deployment.json`, `summary.json`
- Address map and full lineage: `research/campaigns/remaining-defi-categories/addresses/astro.json`

## 1. Protocol, addresses and authority

Astro is a provably fair crash game settling in USDG with an ERC-4626 house bankroll vault (`ASTROLP`); players can also deposit USDG to take the house side. The DefiLlama adapter (`astro-fun/index.js`) and the Astro frontend/JS bundle were the discovery leads; full Blockscout lineage found **20 contracts across 5 generations** (4 current + 4 legacy sets × 4 contracts), all on Robinhood Chain. Current core set (all created at block **33,573,320**, 2026-08-11, by deployer `0x89CD80dc1dCE754d4358bacB9740933447450b92`):

| Role | Address | Code size / keccak-256 | Source |
|---|---|---|---|
| `BankrollVault` (`ASTROLP`) | **`0x58D2f2D46af20C357885d540A9c02fDD791Ee1CF`** | 15,780 B / `0x62b19ef5f5fdeafc5a1704e24e13d72d791882bedea2d8f7f1d2d3e1087e9369` | unverified bytecode; ABI extracted from frontend; fork-tested |
| `CrashGame` | `0xcC679b67eE1AbC40C06CFE20ce4479EFFaD9A407` | 21,499 B / `0x65d381f544c64dec734be3ed029a5e6755cdced140ad810b3405bef6e6f93ca6` | unverified bytecode; ABI extracted; verified predecessor source reconstructed |
| `ProvablyFair` | `0x9e07AdC6EEa2eE5c781417f277634104210bA43f` | 1,343 B / `0xc53d11f61e9635f0be1f96ff8a3c8c2022f540985262f12accedcb037317c5e0` | Blockscout verified |
| `AccessController` | `0x77b12cAA89F78be0702e4bC9613FAeaac66e70FB` | 2,485 B / `0xde56a53b101656c68b3d682006c42e5b9b76eff26cff0f2495d6383fb393a442` | Blockscout verified |
| USDG (asset) | `0x5fc5360D0400a0Fd4f2f552ADD042D716F1d168` | ERC-20, 6 decimals | DefiLlama/frontend |
| Vault owner / AC owner | `0x514157DB23c173D6693168c0505728AdB34a774F` | EOA | `vault.owner()`, `AccessController.isOwner` |
| AC operator | `0x36D75c31Aa1F44e26303462FBE84dE7529B713ea` | EOA | `AccessController.isOperator`, `game` settlement authority |

Legacy generations (all created by `0xeFF39Ce3f11DF6afCA26269dbF972af23631bc41` at blocks `9,673,225`, `9,819,755`, `12,420,424`, `13,775,231`; each set = CrashGame / BankrollVault / ProvablyFair / AccessController, all Blockscout-verified) are enumerated in `addresses/astro.json`. They are superseded and hold no extractable value: the newest legacy vault `0x74D2F9332d6C2a39B13A719e942EAbAD947fA555` has `totalAssets=0`, `totalSupply=0`, USDG balance `2,726,600` raw (=2.7266 USDG) exactly matching its `totalPlayerBalances` liability; the other 15 legacy contracts hold 0 USDG/ETH. Current code hashes match on both `https://rpc.mainnet.chain.robinhood.com` (latest) and archive `https://robinhood.drpc.org` at the pin.

### Pinned state (block 144,923,656)

- `vault.totalAssets()` = `442,899,658` raw (442.899658 USDG); `totalSupply()` = `948,112,279,097,824` shares (12 decimals); `getSharePrice()` = `467,138,000,000`; `highWaterMark` = `1,010,542,000,000`.
- `vault.feeConfig()` = `(dilutionFeeBP=200, withdrawalFeeBP=0, operatorFeeBP=5000, paused=false)`; `maxDepositAmount()` = `1,000,000e6`.
- `vault` USDG balance = `459,431,858` raw = `totalAssets` + `totalPlayerBalances` (`16,532,200`) + `fundsInPlay` (`0`); `reservedExposure` = `23,842,236`; vault is solvent at the pin.
- `CrashGame`: `currentRoundId=4497`, state `COMMITTED` (`1`), `createdAt=1792680923` (2026-10-22), `bettingDeadline=0`, `playerCount=0`, `totalBetsAmount=0`, `bankrollAtCommit=953,689,463`, `paused=false`; the game has been dormant since 2026-10-22.
- `AccessController.isOwner(0x5141…)=true`, `isOperator(0x36D7…)=true`, `isOwner(attacker)=false`, `isOperator(attacker)=false`.
- Total USDG liability/value at pin (`459.431858`) matches DefiLlama TVL `459.427`.

## 2. Bug

`BankrollVault` is an ERC-4626 vault with an 18-decimal share offset (`decimals()=12` for 6-decimal USDG) and a **2% deposit dilution fee**:

```solidity
// previewDeposit: minted shares are reduced by dilutionFeeBP=200
uint256 effectiveAssets = (assets * (BASIS_POINTS - feeConfig.dilutionFeeBP)) / BASIS_POINTS;
return _convertToShares(effectiveAssets, Math.Rounding.Floor);
// _deposit (verified predecessor logic; current behavior matches on fork)
SafeERC20.safeTransferFrom(asset(), caller, address(this), assets);
_mint(receiver, shares);
_poolAssets += assets;               // full assets, only (1-2%) shares minted
lastDepositBlock[receiver] = block.number;
```

The 2% fee is therefore not sent to a fee recipient; it remains in `_poolAssets` and increases the value of **all existing shares pro-rata**. `withdrawalFeeBP=0`, so a shares holder can redeem immediately at the higher share price (subject only to `lastDepositBlock`):

1. Any unprivileged actor can deposit `A` USDG and become a dominant shareholder: with only 442.9 USDG of existing NAV, depositing 10,000–100,000 USDG mints 20.98–209.8 million shares, i.e. **95.7%–99.6%** of the post-deposit supply (existing holders own 4.3%–0.4%).
2. A subsequent depositor `B` pays the 2% dilution fee by receiving fewer shares, but the full `B` is added to `_poolAssets`. Most of that fee immediately accrues to the attacker's dominant share position.
3. Attacker redeems `A` plus the captured fee. The attacker's own fee loss is bounded by ≈ `2% × 442.9 ≈ $8.9` (when `A` is large); any victim deposit above ≈ $450 makes the round trip profitable. With A=100k and B=10k the profit is **172.40 USDG**; with A=1M and B=100k it is **1,811.71 USDG**.
4. The one-block withdrawal lock is not propagated on share transfer: `maxRedeem(owner)` / `_withdraw` check `lastDepositBlock[owner] == block.number`, but `_withdraw` reads `lastDepositBlock` of the **share owner at redemption**, and ERC-20 `transfer` does not update the recipient's `lastDepositBlock`. An attacker can deposit to address X (lock set on X), transfer the shares to a fresh address F (`lastDepositBlock[F] == 0`), have the victim deposit, and have F redeem in the **same block**. The proof is `testPOC_sameBlock_depositTransferBypass` in `AstroPoC.t.sol` (all within one block; F redeems 100,172.403152 USDG).

This is a JIT-share / deposit-fee capture design bug, in the same class as the campaign’s accepted JIT fee-capture findings (`arrowfarm` EX-42, `flock-manager` EX-47) and `inovaults-sandwich` (EX-46-family): the attacker provides no net liquidity over a full block, no risk capital except a recoverable deposit, and captures a fee intended for pre-existing LPs. It is not a standalone deposit/redeem profit: without a victim deposit the attacker only loses the portion of its own fee leaked to existing LPs (control: **−8.998103 USDG** on A=100k; victim alone loses **−8.647936 USDG** on B=10k).

## 3. Exploit path (unprivileged EOA, no role, no capital beyond USDG)

**Variant A — wait for a victim deposit (no front-running needed):**
1. Attacker obtains `A` USDG (own capital; flash loan is not needed and may not be usable on Robinhood Chain, but no external protocol interaction is required).
2. Block N: `vault.deposit(A, attacker)` — mints `sa` shares; sets `lastDepositBlock[attacker]=N`.
3. Any later block (victim trigger): victim calls `vault.deposit(B, victim)` (or `mint`), paying the 2% dilution fee. The fee is added to `_poolAssets` and raises the share price for the attacker's shares.
4. In the same block after the victim deposit (allowed because `lastDepositBlock[attacker]=N < current block`, or later): `vault.redeem(sa, attacker, attacker)` — attacker receives `A + captured fee`.
5. Victim is blocked from same-block redeem by its own `lastDepositBlock`, and redeems at a loss in a later block.

**Variant B — same-block JIT (order around a pending victim deposit):**
1. `deposit(A, attacker)` then `transfer(fresh, sa)` within the same block; `lastDepositBlock[fresh]` remains 0 and `maxRedeem(fresh) == sa`.
2. Victim deposits `B` in the same block.
3. `fresh` calls `redeem(sa, fresh, fresh)` in the same block — succeeds and receives `A + profit`. This bypasses the intended one-block lock and removes block-boundary price exposure.

No owner/operator/keeper role is involved; the attacker only calls public ERC-4626 functions. The vault is unpaused.

## 4. Before / after state and economics (deployed-code fork PoCs)

Fork: `forge test --fork-url https://robinhood.drpc.org --fork-block-number 144923656 --match-contract AstroPoCTest -vv` (all arithmetic against deployed bytecode; no source reimplementation). Results (USDG 6dp raw):

| Test | Attacker deposit A | Victim deposit B | Attacker net profit | Victim net delta | Attacker balance after |
|---|---:|---:|---:|---:|---:|
| `testPOC_crossBlock_A10k_B10k` | 10,000 USDG | 10,000 USDG | **+90,066,697 raw = +90.066697 USDG** | −103,175,926 raw = −103.175926 USDG | 10,092.066697 USDG |
| `testPOC_crossBlock_A100k_B10k` | 100,000 USDG | 10,000 USDG | **+172,403,152 raw = +172.403152 USDG** | −182,221,077 raw = −182.221077 USDG | 100,174.403152 USDG |
| `testPOC_crossBlock_A1M_B10k` | 1,000,000 USDG | 10,000 USDG | **+188,935,716 raw = +188.935716 USDG** | −198,059,872 raw = −198.059872 USDG | 1,000,190.935716 USDG |
| `testPOC_crossBlock_A1M_B100k` | 1,000,000 USDG | 100,000 USDG | **+1,811,708,050 raw = +1,811.70805 USDG** | −1,821,565,600 raw = −1,821.5656 USDG | 1,001,811.90805 USDG |
| `testPOC_sameBlock_depositTransferBypass` | 100,000 USDG | 10,000 USDG | **+172.403152 USDG** (ATT+FRESH combined, all in one block) | −182.221077 USDG | FRESH receives 100,172.403152 USDG |
| Control `testControl_attackerAloneLoss` (A=100k, no victim) | 100,000 USDG | — | **−8.998103 USDG** | — | 99,991.001897 USDG |
| Control `testControl_victimAlone` (B=10k, no attacker) | — | 10,000 USDG | — | **−8.647936 USDG** | — |

Selected before/after state for **A=100k / B=10k** (`testPOC_crossBlock_A100k_B10k`):

| State at pinned block | Before deposits | After victim deposit / attacker redeem | After victim redeem (block+2) |
|---|---:|---:|---:|
| `vault.totalAssets()` raw | 442,899,658 | — | 452,717,583 |
| `vault.totalSupply()` raw | 948,112,279,097,824 | 948,112,279,097,824 | 948,112,279,097,824 |
| `vault.getSharePrice()` | 467,138,000,000 | 477,493,000,000 | 477,493,000,000 |
| `vault` USDG balance raw | 459,431,858 | 469,249,783 | 469,249,783 |
| `totalPlayerBalances` / `fundsInPlay` / `reservedExposure` | 16,532,200 / 0 / 23,842,236 | unchanged | unchanged |
| Attacker USDG balance raw (funded 100,002e6) | 100,002,000,000 | 100,174,403,152 | 100,174,403,152 |
| Victim USDG balance raw (funded 10,002e6) | 10,002,000,000 | — | 9,819,778,923 |
| Attacker shares minted / victim shares minted | 0 / 0 | 209,787,931,784,311,335 / 20,561,067,420,818,532 | 0 / 0 after victim redeem |

For the same-block bypass test: attacker deposit to ATT (`lastDepositBlock[ATT]=block.number`), transfer all shares to FRESH (`lastDepositBlock[FRESH]=0`, `maxRedeem(FRESH)=sa`), victim deposit, FRESH redeem in the same block gets `100,172,403,152` raw USDG; attacker+FRESH net +172.403152 USDG.

**Fuzz:** `testFuzz_sandwichProfitable` (1,000 runs) bounds victim `B ∈ [1,000, 100,000] USDG`, attacker `A ∈ [10B, min(50B, 1,000,000)]`; every run produced strictly positive attacker profit. Additional `AstroCoreTest` fuzz (3 properties × 1,000 runs: deposit→redeem ≤ input, mint→withdraw ≤ input, stale-round bet/refund net zero) passed. No 50,000-call stateful invariant campaign was run; this is a positive EXTRACTABLE target and the deterministic deployed-code PoCs plus 4,000 fuzz runs establish it. No invariant claim is made.

**Gas:** Robinhood Chain base fee at the pin is `20,038,000` wei (0.020038 gwei); the attacker deposit + redeem sequence is ~0.5M gas (~0.00001 ETH, ≈$0.02 at ETH ≈$1,493), negligible relative to the $90–$1,811 profit. Even a 10× gas increase leaves the strategy positive.

**Capital lockup / scaling:** Attacker capital is fully recoverable on exit; only the attacker's own fee leakage (~$8.6–$9.0) is at risk if no victim ever deposits. The optimal profit approaches the victim's 2% fee (e.g., for B=10k max ~$190 with A≫B; tested A=1M gives +$188.94). `maxDepositAmount=1,000,000 USDG` caps one deposit; multiple deposits/addresses could increase A but not needed.

## 5. PoC files and reproduction

Harness (Foundry 1.10.1, solc 0.8.24, fork, read-only; no broadcasts/private keys):
- `research/campaigns/remaining-defi-categories/waves/wave_20/work/astro/fuzz/test/AstroPoC.t.sol`
  - `testPOC_crossBlock_A10k_B10k`, `testPOC_crossBlock_A100k_B10k`, `testPOC_crossBlock_A1M_B10k`, `testPOC_crossBlock_A1M_B100k`, `testPOC_sameBlock_depositTransferBypass`, `testControl_attackerAloneLoss`, `testControl_victimAlone`, `testFuzz_sandwichProfitable` — **8 passed** (fuzz 1,000 runs).
- `.../fuzz/test/AstroCore.t.sol`
  - `testPinnedStateReconciliation`, `testDepositPreviewAndFees`, `testDepositRedeemRoundTrip`, `testKnownPositive_FirstDepositorInflation`, `testKnownPositive_PublicFinalizeDrain`, `testPrivilegedPathsRevert`, `testStaleRoundBetRefundNetZero`, `testBetLimitsAndInvalidAutoCashout`, `testFuzz_depositRedeem`, `testFuzz_mintWithdraw`, `testFuzz_staleBetRefund` — **12 passed** (3 fuzz properties ×1,000 runs).
- Logs: `.../work/astro/evidence/astro_poc_final.log`, `.../work/astro/evidence/astro_core_tests.log`; state/hash evidence `.../work/astro/evidence/deployment.json`, `.../work/astro/evidence/summary.json`.

Reproduce (archive RPC needed; public Robinhood RPC prunes historical state):
```
cd research/campaigns/remaining-defi-categories/waves/wave_20/work/astro/fuzz
forge test --fork-url https://robinhood.drpc.org --fork-block-number 144923656 \
  --match-contract AstroPoCTest -vv
forge test --fork-url https://robinhood.drpc.org --fork-block-number 144923656 \
  --match-contract AstroCoreTest -vv
```
Note: `robinhood.drpc.org` rate-limits bursts (HTTP 429); retry if needed. Current contract bytecode is unverified on Blockscout, so the PoC executes the actual deployed bytecode at the pinned block; verified predecessor sources (`0x74D2…` vault, legacy CrashGame v1) confirm the fee/accounting logic, and the fork tests assert `previewDeposit` matches actual minted shares.

## 6. Risks, conditions and suggested fix

- **Victim-deposit timing gate (why MEDIUM, not HIGH / why conditional):** the exploiter cannot create the profit alone; it needs a later depositor of >~$450 USDG. At the pin the vault has only `$459.43` of TVL, the CrashGame round 4497 has been stuck in `COMMITTED` with zero players since 2026-10-22, and the last vault transaction was 2026-10-22 — so no victim is currently pending and frequency is uncertain. If the game/vault resumes and any deposit >~$450 occurs, the attack is deterministic and can be executed by holding shares in advance (no mempool front-running required), or same-block via the share-transfer bypass if ordering is available.
- **Game P&L while holding shares:** between the attacker deposit and victim deposit, the vault's NAV can move if a CrashGame round settles (LP is the house). The current round is dormant; if play resumes, a max collective win (2.5% of bankroll) can reduce LP NAV during the hold. Same-block bypass avoids cross-block risk; otherwise the attacker can monitor/size or exit if a round starts.
- **Capital:** A=10k–1M USDG; recoverable after redemption. No flash loan needed; no external protocol dependency. The vault's `maxDepositAmount=1,000,000 USDG` bounds a single deposit.
- **Rounding / `lastDepositBlock`:** `lastDepositBlock` is set on the deposit receiver and checked only on the share owner at redemption; ERC-20 transfer to a fresh address removes the lock. Fix both the fee allocation and the lock propagation; do not rely on the one-block lock to prevent JIT capture.
- **Unverified current vault code:** bytecode-level fork tests are the ground truth; verified legacy source and `previewDeposit` exact-match assertion reduce risk. No admin/owner path is used or needed.
- **Suggested mitigation:** allocate the dilution fee to shares existing **before** the deposit (e.g., snapshot `totalSupply`/fee index, or route the fee to a treasury/operator rather than `_poolAssets`), or enforce a withdrawal lock/cooldown exceeding the JIT window and propagate it across share transfers (per-account `lastTransferBlock`/lock), or size deposit fees so temporary LPs cannot recapture another depositor's fee; add a min holding period or cap share growth relative to NAV.
