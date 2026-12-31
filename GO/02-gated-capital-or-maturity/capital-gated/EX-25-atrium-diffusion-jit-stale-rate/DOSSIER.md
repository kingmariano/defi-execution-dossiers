# Atrium — Diffusion staking basket: stale exchange-rate JIT reward capture (unprivileged deposit before lock, withdraw after UpdateExRate)

- **Protocol / target:** Atrium, basket **Diffusion** (`atrium`, queue rank **349**, wave 7 agent 25; DefiLlama category `Farm`, primary track `farm-leverage`)
- **Chain:** Cardano mainnet (Plutus V2; one live basket)
- **Pinned state:** tip block **14357452** (epoch **675**); BasketState UTxO last written in block **14355438** (tx `bd60cb669b772fd1332718b9d837c4d601353a5613d184bc0d0e1a77887c793c#0`)
- **Verdict:** **EXTRACTABLE**, confidence **MEDIUM** (mechanism and positive net are proven from pinned on-chain state and validator rules; absolute profit is modest, capital/timing gate applies)
- **Dossier path:** `extractables/atrium-diffusion-jit-stale-rate.md` (no EX number assigned; parent assigns campaign EX IDs)

## 1. Deployments and evidence

All identifiers were resolved from the DefiLlama adapter (`projects/atrium/index.js`: `assetsAddresses(f91c…7374616b65506f6f6c)`), the Atrium API (`/api/atrium-proxy?url=%2Fchain%2Fget_all_baskets` returned exactly **one** basket, Diffusion), GitHub source (`atma-community/staking-baskets`, audit report by Anastasia Labs), and Cardano chain data via Koios. Full set: `addresses/atrium.json`.

| Role | Identifier | Evidence |
|---|---|---|
| Basket validator (payment script) | `6d50ac9bbaa793fa5192a58ff40a5e2899b0cdc184618d0a1f024bd6` | PlutusV2, 14,008 runtime bytes (CBOR 14,011). Koios `script_info`; params decoded from script tail: voters 4 pubkey hashes, locking `[86400000,86400000,600000]`, pledge `Nothing`, basketStateCS `829737…ed83`, basketTokenCS `5ff54d…5ef`, stakingPoolCS `f91c…518`, basketTokenTN `Diffusion`; deployed traces show audited `src/Atrium/*` paths. First script tx `e6b619…0ef5` block 12058987. |
| BasketState one-shot policy | `829737f206c685c4387985124d4c16c6598764ac459dc4b1c350ed83` | PlutusV2 1,454 bytes; one-shot locks UTxO `45cc2a85bab6e9916ded81a5d4194f95b142ab8a68021433df77abb4ad138623#0`; minted exactly 1 asset `4261736b65745374617465` (“BasketState”), supply 1. |
| Basket token policy (DIFFUSION) | `5ff54dd03373636ecc9930a87dfe100edbba4d5a81b789aad54315ef` | PlutusV2 396 bytes; asset `446966667573696f6e` (“Diffusion”), 6 dp; total supply **1,485,194,850,871** base units (1,485,194.850871 DIFFUSION), 250 holders; policy only requires a StakePool-token input (validator enforces amount). |
| StakePool token policy | `f91c399aa9d544edc8059d4856acdbd8331f462cdcbd56733d6a8518` | PlutusV2 4,051 bytes; asset `5374616b65506f6f6c` (“StakePool”), supply 50; exactly one per stake-pool UTxO. |
| Stake-pool UTxO family | 50 UTxOs at 50 addresses sharing payment credential `6d50…bd6`, 1 StakePool each | Total **1,517,073.346066 ADA**; inline datums `[poolPkh: Maybe, basketTokenCounter: Integer]`; counters sum **1,485,294,850,871** = DIFFUSION supply + 100,000,000 initial 100-ADA seed virtual counters (50×2 ADA seed). Full list `waves/wave_7/work/atrium/evidence/stakepool_utxos.json`. |
| BasketState UTxO (state) | `addr1w9k4ptymh2ne87j3j2jclaq2tc5fnvxdcxzxrrg2rupyh4s28yzay`, tx `bd60cb…793c#0` (2 ADA + 1 BasketState) | datum hash `d77fd0295630b6c625b6a648f69d94db0904b6b78f802884b07f9bc404a21d2b`; datum in Koios `datum_info`: `exRate [1517073346066, 1485294850871]`, `numOfStakePoolUTxOs 50`, `lock = Unlocked(1797806662000)`, `pledgeLock = Unlocked(0)`, `adminPkh = c976180206fc99c2a92c68d20b88dde8092d5f23fa611977d051889e`. |
| Admin wallet | `addr1q8yhvxqzqm7fns4f935dyzugmh5qjt2ly0axzxth6pgc385vknueszphjg4xlf4s5hh7h0dsd4arq9jq3d9ykllm0guqcl6h0n` | Admin pkh above; pays creation/update/unlock txs. |
| Reference-script storage | `f818ba9e3070c8d02e635f38c5aa9bc16e404f1f377a6897b94e7d65` (`addr1w8up3w57xpcv35pwvd0n33d2n0qkusz0rumh56yhh9886egyksecc`) | Unspendable validator UTxO `e6b619…#1` holds 61.4606 ADA + reference script `6d50…bd6`; not in adapter TVL. |
| 50 stake validator scripts | unique stake credential hashes of the 50 stake-pool UTxOs | Each is the parameterized `StakeValidator(basketStateCS, poolPkh, adminPkh)`; `list: waves/wave_7/work/atrium/evidence/stake_validator_hashes.json`; requires admin signature for reward withdrawals and only allows delegation to its `poolPkh`. |

There is no factory: the basket validator is parameterized, the state NFT is one-shot, and the 50 StakePool tokens were minted by the stake-pool policy in six txs beginning `4c2c578e…` (block 12058993). Lineage/deployer = admin wallet; 59 deployment rows in `addresses/atrium.json`.

## 2. Bug (root cause)

`UpdateExRate` (`MkPUpdateExRate` branch of the deployed basket validator) sets the exchange rate only when the admin bot calls it:

```
expectedExRate = totalDepositedLovelace / totalBasketTokens   -- over the 50 StakePool reference inputs
require prevExRate < currentExRate
```

`Deposit`/`Withdraw` (`MkPDeposit` / `MkPWithdraw`) mint/burn DIFFUSION at the **stored** `exRate` of the BasketState UTxO:

```
deposit:  minted = truncate(lovelace / exRate);  counter += minted; utxo lovelace += lovelace
withdraw: paid   = truncate(tokens * exRate);    counter -= tokens; utxo lovelace -= paid
```

The validator has no time-weighting, deposit cooldown, or epoch-snapshot accounting of balances. Cardano staking rewards are credited to the pool reward accounts at the epoch start and only enter the basket’s UTxOs when the admin calls `Donate` (rewards withdrawal + ADA donation) later in the reward period. The bot **locks** the basket before doing the reward collection/rebalance/`UpdateExRate` so users cannot transact *during* the update, but it cannot prevent a user from depositing **before the lock**. That depositor holds DIFFUSION tokens at the stale old rate while the pending epoch rewards are donated, and the subsequent `UpdateExRate` socializes the whole epoch’s rewards across all tokens, including the freshly minted ones. The depositor withdraws after the unlock, capturing a pro-rata share of rewards earned before they staked. This is the `FARM-01` / `STK-01` stale-rate/JIT-reward pattern (`INV-FARM-01`, `INV-FARM-02`, `INV-FARM-10`).

## 3. On-chain trigger and observed epoch-675 schedule

From `credential_txs` and `tx_info` for basket payment credential `6d50…bd6`:

- Basket locked in tx `a9692d0ae847cccac2761e3beba39bafe919e7ec87a86bff8e7486adf0959f29` (block 14354947; `SwitchBasketLock` sets `lock = Locked(1797797324000)`). Epoch 675 started at ~`1797803091` → lock **1h36m before** epoch start.
- Two `Donate` redeemer txs (reward withdrawal + ADA into a StakePool UTxO, counter datum unchanged):
  - `dee9efafcd8c37711fa07dfed0c42148fe7993630c0854e7ad853360e2f32565` (block 14355373): SP UTxO `04b26f…` increases by **240,113,295 lovelace**; 10 stake validators withdrew 282.486229 ADA total (42.372934 ADA 15% fee).
  - `eb5435b7b4b403b2503694a89cdbf0bffb5dece8cb4923dd63259f85abf74e2b` (block 14355380): SP UTxO increases by **160,175,727 lovelace**; 10 stake validators withdrew 188.442031 ADA (28.266304 ADA fee).
  - **Total donated R = 400,289,022 lovelace = 400.289022 ADA** (15% of 470.928260 ADA rewards kept by operator).
- `UpdateExRate` tx `7c240deddc708a16d38368052756afc195e71c7ec873a06493322d084cba3496` (block 14355395) sets state datum `47e7822b…` = `exRate 1517073346066 / 1485294850871`, lock still `Locked`.
- `SwitchBasketLock` unlock tx `bd60cb…` (block 14355438, timestamp 1797806192) sets `Unlocked(1797806662000)` — **~59m after** epoch start. Observed lock duration `1797806662000 - 1797797324000 = 9,338 s` (**2h35m38s**).

Previous state datum `253fe6ec0c4eb655f4208d72213757f2c140a57ededf7f1da79da9183b6bec55` (tx `e558d113…`):
`exRate = 1519470149011 / 1488034074252`. At the pre-donation state, total ADA was `1,517,073.346066 - 400.289022 = 1,516,673.057044` ADA and the old rate equals `(pre-donation V)/N` to 1e-12; the exact on-chain values therefore line up with the reward-injection model below.

## 4. Unprivileged exploit path

1. **Choose an epoch and prepare L ADA** (free capital; no role/allowance/signature needed). Observe the bot’s recurring schedule: each epoch it locks about 1–2h before the Cardano epoch boundary and unlocks ~0.5–1h after boundary (block/epoch schedule and prior lock txs are public; Diffusion docs also state the rebalance pause is at the end of each epoch). Land a normal **Deposit** transaction before the admin lock tx is included. Deposit consumes one StakePool UTxO (e.g. a placeholder 2-ADA pool UTxO or any pool), uses the BasketState UTxO as reference input, and mints `T = floor(L * N / V)` DIFFUSION base units at the stale `exRate = V/N`.
2. **Wait** while the admin performs its normal epoch workflow: Lock → rebalances → Donate staking rewards (`+R`) → `UpdateExRate` (new rate `(V+L+R)/(N+T)`) → Unlock. The attacker’s tokens now claim a share of the epoch’s pre-existing rewards.
3. **Withdraw after unlock** by burning all `T` DIFFUSION at the new `exRate`: receive `floor(T * (V+L+R)/(N+T))` lovelace from the same StakePool UTxO (the deposit made that pool large enough to cover the withdrawal; the validator permits any withdrawal size up to the pool UTxO’s ADA and requires one stake-pool input per tx). Repeat each epoch.

No admin/voter/keeper role is used; only the public `MkPDeposit` (constructor 0) and `MkPWithdraw` (constructor 1) redeemers. The attacker needs a Cardano wallet and L ADA; capital/timing is the only gate.

## 5. Before / after state (counterfactual applied to actual epoch-675 state and donation)

Pin: epoch-675 pre-donation state `V0 = 1,516,673.057044 ADA`, `N = 1,485,294,850,871` counters, stale `oldExRate = 1519470149011/1488034074252 = 1.0211259105573924`; actual donation `R = 400,289,022 lovelace`.

Example attacker `L = 1,500,000 ADA = 1.5e12 lovelace`:
- Minted: `T = floor(L*oldN/oldV) = 1,468,966,740,038` base units = **1,468,966.740038 DIFFUSION**.
- New state numerator = `V0 + L + R = 3,017,073,346,066`; denominator = `N + T = 2,954,261,590,909`; new rate `= 1.021261406014` (script exact: `3,017,073,346,066 / 2,954,261,590,909`).
- Withdrawal: `floor(1,468,966,740,038 * 3,017,073,346,066 / 2,954,261,590,909) = 1,500,199,038,319 lovelace` = **1,500,199.038319 ADA**.
- **Net before fees: +199,038,319 lovelace = +199.038319 ADA** (~$25.97 at ADA $0.1305).

| Quantity | Before deposit (pre-donation) | After deposit | After Donate + UpdateExRate | After attacker withdraw |
|---|---:|---:|---:|---:|
| Attacker ADA | 1,500,000.000000 | 0 | 0 | **1,500,199.038319** |
| DIFFUSION total supply (base) | 1,485,194,850,871 | 2,954,161,590,909 | 2,954,161,590,909 | 1,485,194,850,871 |
| Pool ADA (lovelace) | 1,516,673,057,044 | 3,016,673,057,044 | 3,017,073,346,066 | 1,516,874,307,747 |
| Counter sum (base) | 1,485,294,850,871 | 2,954,261,590,909 | 2,954,261,590,909 | 1,485,294,850,871 |
| State exRate | 1.021125910557 (stale) | 1.021125910557 | 1.021261406014 (new) | 1.021261406014 (until next update) |

Remaining pool ADA after attacker exits = `1,516,874.307747 ADA` vs `1,516,673.057044 + 400.289022 = 1,517,073.346066` if no attack → pre-existing holders lose **199.038 ADA** of the epoch’s reward to the attacker (their tokens unchanged, fair backings lower). Exact script output is in `work/atrium/evidence/jit_simulation.json`.

Other L values (same actual epoch data, `work/atrium/evidence/jit_model.py`):

| Attacker deposit L | DIFFUSION minted | Withdrawn ADA | Profit ADA | USD @ $0.1305 |
|---:|---:|---:|---:|---:|
| 100,000 | 97,931.116002 | 100,024.760047 | **+24.760047** | +$3.23 |
| 500,000 | 489,655.580012 | 500,099.244897 | **+99.244897** | +$12.95 |
| 1,000,000 | 979,311.160025 | 1,000,159.054837 | **+159.054837** | +$20.76 |
| 1,500,000 | 1,468,966.740038 | 1,500,199.038319 | **+199.038319** | +$25.97 |
| 3,000,000 | 2,937,933.480076 | 3,000,265.874252 | **+265.874252** | +$34.70 |
| 5,000,000 | 4,896,555.800127 | 5,000,307.126827 | **+307.126827** | +$40.08 |

Profit approaches `R = 400.289022 ADA` as L → ∞; formula `≈ R·L/(V+L)`. A Python model over 1,000 random positive state/rate/donation scenarios showed zero non-positive-profit cases (1000/1000 scenarios strictly positive; min profit 972 lovelace in small random case), consistent with rounding favoring the protocol but the rate increase dominating.

## 6. Economics / gate

- **Gross:** 199.038319 ADA for `L = 1.5M ADA`; ~307 ADA at L=5M ADA; cap ~400.29 ADA/epoch with very large capital.
- **Fees:** two Cardano txs (deposit + withdrawal); observed comparable script txs paid 0.81–0.86 ADA fee each in epoch 675, so budget ~1.5–2 ADA. Net still **~197+ ADA** at L=1.5M.
- **Capital/lockup:** `L = 1.5M ADA ≈ $195,700` at $0.1305/ADA; observed epoch lock window 9,338 s = 2.594 h. Opportunity cost at 5% APY ≈ `$195,700 × 0.05 × 2.594 / 8760 = $2.90`; net after fees + opportunity cost ≈ **+$23–24** per epoch. Lock can be extended to 24h max (`maxLockDuration = 86,400,000 ms`; any user can unlock after it); at 24h the $26 profit is roughly erased by 5% opportunity cost, so normal bot timing matters.
- **Net positive:** yes for realistic lock window (2–3h) and fees; ADA price risk is nil because deposit/withdraw are ADA-denominated (no swap); protocol/operator does not charge the user a deposit/withdraw fee (only 15% of staking rewards).
- **Capital/timing gate:** deposit must be included before the admin lock transaction (lock observed 1h36m before epoch start; attempt after lock reverts and costs only the failed tx fee), and withdrawal after unlock (~59m after boundary). Repeat each epoch. The attacker can use idle/borrowed ADA; no flash loan required.
- **Scale:** with 250 DIFFUSION holders (largest 497,934.48 DIFFUSION), the stolen reward is a transfer from existing holders, not from the admin. Epoch 675 donated 400.289022 ADA; attacker share is `L/(V+L)` of that (approximately).

## 7. PoC / reproduction (read-only, no mainnet transactions)

- Evidence directory: `waves/wave_7/work/atrium/evidence/`.
- Reproduce arithmetic: `python3 waves/wave_7/work/atrium/evidence/jit_model.py` (uses exact pinned integers, prints table above).
- Raw chain evidence already saved under `work/atrium/sources/`: `basket_state_datum_raw.json` (state datum d77fd029…), `basket_state_history` / `state_datum_history.json` (old/new state datums, lock timestamps), `recent_tx_infos.json` (Donate/UpdateExRate/Unlock txs and outputs), `cred_utxos.json` (53 UTxOs; 50 StakePool counters sum 1,485,294,850,871), `q_asset_info.json` / `q_asset_history.json` (DIFFUSION supply 1,485,194,850,871), `script_info_basket.json`, `all_baskets` JSON.
- Verification commands: `curl -sS -X POST https://api.koios.rest/api/v1/datum_info -H 'Content-Type: application/json' -d '{"_datum_hashes":["d77fd0295630b6c625b6a648f69d94db0904b6b78f802884b07f9bc404a21d2b"]}'`; `credential_utxos` for `6d50…bd6`; `tx_info` for `dee9ef…`, `eb5435…`, `7c240d…`, `bd60cb…`.
- No executable Cardano transaction was broadcast and no local Plutus VM harness was run (read-only rule; Cardano PlutusV2 toolchain not installed on the box). Proof is from the deployed UPLC script bytes/parameters, the source/audit matching the deployed trace strings, and pinned on-chain state/history; `fuzzing` in the result JSON records the honest model-only status.

## 8. Risks and limits

- **Timing risk:** the attacker must land the deposit before the admin lock tx. If the deposit is included after lock, the validator aborts (`Basket must be unlocked for deposit/withdrawal`) and the attacker loses only the tx fee. The bot’s lock schedule has been regular (~1.6h before epoch boundary, unlock ~1h after) but is admin-controlled/off-chain and can change; a higher required lock frequency or earlier lock still leaves a pre-lock window unless the admin locks before pending rewards are claimable and includes a cooldown/snapshot in a future validator (not possible in the deployed immutable validator).
- **Lock duration risk:** if the admin does not unlock promptly, non-admin unlock is only allowed after `maxLockDuration = 24h`; profit ~199 ADA equals ~5% opportunity cost on 1.5M ADA at 24h, so an extended lock can erase the edge. Under observed normal timing the edge is positive.
- **Profit cap:** R ≈ 400 ADA/epoch (~$52); larger L approaches this cap and requires proportionally more capital; no protocol drain.
- **Market/price risk:** none for the ADA-denominated round-trip; ADA/USD conversion only affects USD value.
- **Competition:** other depositors can also capture the same reward; JIT profit splits across all deposits made before the update.
- **Admin trust/other paths:** admin can change `adminPkh` only via voter majority (4 voters, 3-of-4), can lock/unlock, donate, rebalance, and update rates; none of those are needed by the attacker.

## 9. Falsifier

An unprivileged deposit included immediately before the observed `SwitchBasketLock` lock tx at an epoch boundary, followed by a withdrawal after `UpdateExRate` and unlock, that returns **≤ the deposited ADA minus fees**; equivalently, on-chain code/state showing that `UpdateExRate` excludes pre-lock deposits or that a deposit before the lock cannot share in the donated epoch rewards (e.g., a time-weighted/snapshot balance or deposit cooldown in the deployed validator `6d50…bd6`). The deployed UPLC script contains no such rule: `MkPDeposit` accepts any unlocked state and mints `floor(lovelace * denom / num)` from the stale state datum, and `MkPUpdateExRate` recomputes `exRate = totalLovelace / sumCounters` over all 50 StakePool UTxOs, including the attacker-increased one.
