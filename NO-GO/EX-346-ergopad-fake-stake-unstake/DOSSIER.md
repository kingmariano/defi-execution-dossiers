# ErgoPad — forged stake-box unstake lets an unprivileged caller rewrite `totalStaked` and drain all remaining emission / stake-pool ERGOPAD

## Protocol / chain / status
- **Protocol:** ErgoPad (DefiLlama category: Launchpad / staking; `deadFrom: 2026-03-01`, `deadUrl: true`; API DNS dead, but Ergo UTXO contracts remain live and hold remaining ERGOPAD emission).
- **Chain:** Ergo mainnet (non-EVM, eUTXO / ErgoScript). Pinned box snapshot at Ergo height 1,948,227 / explorer snapshot 2026-12-28.
- **Contract source / deployment evidence:** `ergopad/ergopad-api` commit `97886c2358c68e280e82882714a99b1ab514a72a` (`app/contracts/stakeState.es`, `stake.es`, `emission.es`, `stakePool.es`). The Ergo Explorer decompiled `ergoTreeScript` for the live boxes matches these scripts; the stake contract hash embedded in the live `stakeState` box (`25b7486b1a78647ad7d50a287e5e958b4e452a4bc86938c94218d706bc377ff0`) equals blake2b256 of the live stake contract decoded from `stakeAddress`.

## Deployed contracts / state (Ergo mainnet)
| Role | Identifier / box id | Holder / state |
|---|---|---|
| Stake State (`stakeState.es`) | box `fd1a5bcebdae25b307e372b820b216fab517bf5989fe4ff06663e672c40201cc`; address in `addresses/ergopad.json` | `stakeStateNFT` 1, `stakeToken` 999,998,226; R4 `[24514691332, 1095, 1774, 1740595860900, 86400000]` |
| Stake Pool (`stakePool.es`) | box `6ee441934310eb07d9123619bfda18607f6a4b75aeba010a965cb94a9136adab` | `stakePoolNFT` 1, ERGOPAD 18,084,994 (= 180,849.94 ERGOPAD); R4 `[29300000]` |
| Emission (`emission.es`) | box `fe57dcbb79faff6d83e2093c5dabc0b555ae6a460a9cfdf27cec8f8efce57993` | `emissionNFT` 1, ERGOPAD 1,076 (= 10.76 ERGOPAD); R4 `[26204054477, 1094, 0, 29300000]` |
| Stake contract (`stake.es`) | P2S address `3eiC8ca...` in `stakingConfigsV1.ergopad.stakeAddress` | 428-byte ErgoTree; hash `25b7486b...77ff0` |
| Tokens | `stakeStateNFT 05cde134...f3125`; `stakePoolNFT 0d01f2f0...b212`; `emissionNFT 0549ea33...ed59`; `stakeTokenID 1028de73...82ee`; `stakedTokenID (ERGOPAD) d71693c4...e413` | total supply ERGOPAD launch mint 400,000,000 (2 decimals) |

The live stake state says 1,774 stake boxes / 245,146,913.32 ERGOPAD are staked by users. The remaining un-emitted protocol balance is the pool + emission ERGOPAD (18,086,070 base units = **180,860.70 ERGOPAD**). The exploit below drains that remaining balance (not other users' staked principal).

## Bug
Two missing bindings in `stakeState.es` (and the emission accounting that trusts its `totalStaked` register), combined:

1. **Unstake branch never authenticates `INPUTS(1)` as a real stake box and never authenticates `INPUTS(2)` as the genuine stake-key box.** In `stakeState.es` unstake branch:
   - `INPUTS(1)` is only required to have `R4[0] == SELF.R4[1]` (checkpoint) and `R4[1]` arbitrary; its `propositionBytes` / stake-token asset are not checked, and `INPUTS(2)` only needs `tokens.exists(t._1 == INPUTS(1).R5)`.
   - `tokensInInputs` / `tokensInOutputs` count only ERGOPAD (`stakedTokenID`), so a fake box whose `tokens(1)` is any self-minted/other token bypasses all ERGOPAD accounting as long as the difference of ERGOPAD across inputs/outputs equals the penalty (choose `R4[1] = 0` so `timeInWeeks >= 8` and penalty is 0).
   - The partial-unstake branch checks output token IDs/amounts/R4 but never checks `OUTPUTS(2).propositionBytes == stakeContract`, so the fake output box can be a plain attacker box.
   - `unstaked = SELF.R4[0] - OUTPUTS(0).R4[0]` is attacker-chosen: the check `OUTPUTS(0).R4[0] == SELF.R4[0] - unstaked` is tautological. A single fake input therefore rewrites the state's total staked register from 24,514,691,332 to any attacker-selected value (e.g. 1,000).
2. **Emission compound trusts `emission.R4[0]` as the total-staked denominator and only filters stake boxes by `tokens(0) == stakeTokenID` and `R4[0] == emission.R4[1]`.** After the state total is rewritten to 1,000, `emit` copies that value into the new emission box's `R4[0]` while moving all pool ERGOPAD into the emission box (because `pool.R4[0] = 29,300,000 > remainingAndDust = 18,086,070`, the pool output drops its ERGOPAD balance). The attacker's legitimate stake box (1,000 base units, checkpoint 1095) then compounds with reward `1000 * 18,086,070 / 1000 = 18,086,070`, receiving virtually the entire emission balance.

Known-positive control: the fake `INPUTS(1)` / `INPUTS(2)` path fails if `stakeState` validates `INPUTS(1)` against `stakeContract` and requires the genuine key box; the current scripts do not.

## Exploit path (all permissionless, 5 chained txs)
PoC validates each transaction using `ergo-lib 0.28` `TransactionContext::validate` against the **actual on-chain ErgoTrees** (not a re-implementation): state/pool/emission trees loaded from the live box JSON, stake tree decoded from the configured `stakeAddress`. `cargo run` output is in `work/ergopad/poc-data/` (re-run is deterministic at the same box state):

1. **Stake 1,000 base units (10 ERGOPAD)** via the normal `stakeState` stake branch. Attacker receives a legitimate stake box (`[stakeTokenID 1, ERGOPAD 1000]`, R4 `[1095, stakeTime]`, R5 = old state box id) plus the matching key box containing a 1-unit key token whose id equals the old state box id. State total 24,514,691,332 → 24,514,692,332; checkpoint remains 1095; state token balance 999,998,226 → 999,998,225.
2. **Forged partial unstake** with inputs `[state, fakeBox, attackerWallet]`:
   - `fakeBox`: plain P2PK/trivial script; tokens `[fake0:1, fake1:30,000,000,000]` (fake tokens; attacker-mintable on Ergo, or any held token); R4 `[1095, 0]`; R5 = ERGOPAD token id (present in attackerWallet).
   - `attackerWallet`: trivial-script box holding 1 base unit ERGOPAD.
   - Outputs: state (total rewritten to **1,000**, stakers still 1,775, checkpoint 1095), attackerOutput (fake1 amount `unstaked=24,514,691,332` + 1 ERGOPAD), fakePartial (fake0 1 + fake1 `remaining=5,485,308,668`, R4 `[1095,0]`).
   - State script accepts because: `tokensInInputs=1` ERGOPAD, `tokensInOutputs=1` ERGOPAD, penalty 0 (`R4[1]=0` ⇒ `timeInWeeks` huge), key check matches attacker-supplied ERGOPAD, `INPUTS(1)`/`OUTPUTS(2)` scripts unconstrained. `state.totalStaked` is now **1,000**.
3. **Public emit tx** with inputs `[state, stakePool, emission]`: emission gets `min(29,300,000, 18,084,994 + 1,076) = 18,086,070` ERGOPAD; pool loses all ERGOPAD (tokens size 1); emission R4 `[1000, 1095, 1775, 18086070]`; state R4 total `29,299,924`, checkpoint **1096**, stakers 1,775, timestamp + 86,400,000.
4. **Public compound tx** with inputs `[emission, attackerStakeBox, dummy]`: `stakeBoxes` filter includes only attackerStakeBox (stakeTokenID + R4[0]=1095). Reward `= 1000 * 18,086,070 / 1000 = 18,086,070`. Emission output keeps only emissionNFT (no ERGOPAD); attacker stake box becomes `[stakeTokenID 1, ERGOPAD 18,087,070]` (R4 checkpoint 1096).
5. **Unstake** attacker stake box with its genuine key box: state total 29,299,924 → 11,212,854; stakers 1,775 → 1,774; state `stakeToken` balance 999,998,225 → 999,998,226; output user receives `18,087,070 - 25%` = **13,565,303 base units (135,653.03 ERGOPAD)** immediately, with **4,521,767 base units (45,217.67 ERGOPAD)** burned as early-withdraw penalty. If the attacker waits 8 weeks from `stakeTime` (`timeInWeeks >= 8`), penalty is 0 and the attacker receives the full **18,087,070 base units (180,870.70 ERGOPAD)**.

## Before / after summary
| State | Before | After step 2 | After emit | After compound | After unstake (immediate) |
|---|---:|---:|---:|---:|---:|
| State total staked (base units) | 24,514,691,332 (+1000 after stake) | 1,000 | 29,299,924 | 29,299,924 | 11,212,854 |
| State checkpoint | 1095 | 1095 | 1096 | 1096 | 1096 |
| Pool ERGOPAD | 18,084,994 | 18,084,994 | 0 | 0 | 0 |
| Emission ERGOPAD | 1,076 | 1,076 | 18,086,070 | 0 | 0 |
| Attacker stake-box ERGOPAD | 0 (after stake 1,000) | 1,000 | 1,000 | 18,087,070 | 0 |
| Attacker wallet ERGOPAD | 0 | 0 | 0 | 0 | **13,565,303** (or 18,087,070 after 8 weeks) |

## Economics (net positive)
- **Extractable asset:** all remaining distribution ERGOPAD = 18,086,070 base units = **180,870.70 ERGOPAD** (drains emission box 10.76 + pool 180,849.94; the emitted/compounded cycle moves the full 180,860.70 emission balance plus attacker's 10 ERGOPAD stake, so attacker withdraws 180,870.70 total, of which 10 was its own stake; net stolen protocol tokens = **180,860.70 ERGOPAD**).
- **Market:** deepest ERGOPAD/ERG pool box `3dcccfdb0f8bd770ebe2fc6100ba13b47f0badb38e86101bb1b37e4639dad667` holds 272.872579254 ERG and 8,690,765.94 ERGOPAD; spot ≈ `272.8726 / 8,690,765.94 = 3.1398e-5 ERG/ERGOPAD`. ERG ≈ $0.1525 (DefiLlama/CoinGecko 2026-12-28), so spot ≈ $4.79e-6/ERGOPAD. Selling 180,870.70 ERGOPAD with 0.3% fee into that pool yields ≈ **5.6 ERG ≈ $0.85** (constant-product estimate; ignoring price impact/existing orders); cost is ~5 Ergo tx fees (~0.005 ERG) + 10 ERGOPAD stake (~0.0003 ERG) → **net ≈ 5.5 ERG (~$0.84) positive**. A second shallow pool `0742ec88...` has 0.1611 ERG/484,052 ERGOPAD.
- The value is small because the protocol is dead and the remaining emission is only 0.045% of supply, but it is real, permissionless, and positive after gas; the same bug can also corrupt state accounting for any live ErgoPad-like deployment of these templates.

## PoC / reproduction
- Harness: `research/campaigns/remaining-defi-categories/waves/wave_47/work/ergopad/poc-rs/` (`Cargo.toml`, `src/main.rs`), data snapshots in `work/ergopad/poc-data/{stakeState,stakePool,emission}.json`, `headers_node.json`, `info_node.json`, `stakeTree.hex`, `contracts/*.es`.
- Run:
  ```bash
  cd research/campaigns/remaining-defi-categories/waves/wave_47/work/ergopad/poc-rs
  cargo run
  ```
  Expected tail:
  ```
  STEP 0_stake: VALID tx_id=...
  STEP 1_fake_unstake_lower_total: VALID tx_id=...
  STEP 2_emit_drain_pool: VALID tx_id=...
  STEP 3_compound_drain_emission: VALID tx_id=...
  STEP 4_unstake_withdraw: VALID tx_id=...
  EXPLOIT COMPLETE: attacker withdrawn=13565303 units (135653.03 ERGOPAD) penalty_burned=4521767 units; global state total=11212854
  ```
- All five transactions passed `TransactionContext::validate` against the live ErgoTree scripts with a state context built from the pinned Ergo headers (height 1,948,227, timestamp 2026-12-28); no broadcast was made.
- If the live boxes advance (someone calls `emit`/`compound`), re-fetch current `stakeState`, `stakePool`, `emission` boxes and re-run; the missing checks are in the immutable scripts, so the forged `INPUTS(1)` path remains valid at any checkpoint.

## Risks / caveats
- Only remaining emission/pool ERGOPAD is recoverable; the bug does not let the attacker spend other users' stake boxes (their scripts/keys still bound honestly).
- ERGOPAD liquidity is extremely thin; realized ERG is much lower than notional, and selling all at once moves the pool. The 25% early-unstake penalty is burned; waiting 8 weeks avoids it.
- ErgoPad API (`api.ergopad.io`) and website are offline; the source repository and on-chain boxes are the source of truth (`ergopad/ergopad-api` commit `97886c2...`). No admin or privileged role is required; all calls are public cranks/script paths.
