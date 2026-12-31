# Roketo legacy — cross-token FT deposit inflates stream balance and drains pooled FT reserves

**Protocol:** Roketo (Payments / payment streaming)
**Chain:** NEAR mainnet
**Affected contract:** `roketodapp.near` (legacy Roketo streaming contract, still live and used; linked from `roke-to/roketo-ui/.env.mainnet` and legacy API)
**Queue rank:** 721 (wave 15 agent 11)
**Verdict:** EXTRACTABLE / HIGH — `executable_now` (capital-only gate: a small amount of any listed, cheap FT)

## Addresses and code

- `roketodapp.near` — legacy core; NEAR RPC `view_account/view_code` at block 230301466-ish (hash `7t8eg…`): code hash base58 `B5py5CH9c25f6rEXC2CmRtnunkN9BMXjtXbbuSoqcEFn` = SHA-256 `95d16dbed1813397473483c97cfd06d3765ea5aae8da90c5ca72339fdf8a7ba5`, 346,199 bytes; created 2021-10-14 by implicit deployer `dd0804902d40acd8d6200a3cd3c3c10a7cb1912fe5f383c03f7add2ba4c49fb4` tx `3dcXAGk5piKEvdCiyZg4TaxUpdqPWZPFrHyzh4rhuA7y`; governed/DAO `roketo.sputnik-dao.near`; 4 full-access keys; recent `update_account` activity at NEAR block 214,202,914.
- Legacy pooled balances (pinned snapshot, `work/roketo/recon/token_balances.json`):
  - native: **941.010422953138777140184859 NEAR**
  - `6b175…bridge.near` DAI: **6.459178920365234113** (raw `6459178920365234113`)
  - `aaaaaa…bridge.near` AURORA: 0.071614190523838201
  - `dbio.near` DBIO: 2,665,627.351058614378307638
  - `f5cfbc…bridge.near` OCT: 3.900023982812595141
  - `myriadcore.near` MYRIA: 55,068,150.706150006315716137
  - `token.paras.near` PARAS: 1,016,066.522640617652245184
  - `token.shrm.near` SHRM: 32.174604605628640408
  - `token.skyward.near` SKYWARD: 0.02018
  - `token.v2.ref-finance.near` REF: 42.578924547182931560
  - All 10 listed FTs are 18 decimals (`ft_metadata` queried for all non-zero); legacy `get_status()` lists NEAR plus 10 FTs with `is_active: true`, `commission_on_create: 0` for FTs and `commission_percentage: 0.1`; legacy status `dao_id = roketo.sputnik-dao.near`.
- Other discovered Roketo deployments (lineage, all in `addresses/roketo.json`): `streaming.r-v2.near` (code hash `HvDNK…` = sha256 of repo `roke-to/roketo-contract` commit `7d6fcb8d` `res/streaming.wasm`, 586,817 B), `finance.r-v2.near` (code hash `GTLZY…` = repo commit `63440032` `res/finance.wasm`, 127,255 B), `vault-roketo.near` (code hash `ChesX…` = `roke-to/near-nft-benefits-vault` commit `c04ba90` `dist/nft_benefits_vault.wasm`, 221,224 B), `r-v2.near` / `token.r-v2.near` (no code), `roketo.sputnik-dao.near` (Sputnik DAO, 469 KB).

## Bug

Legacy `ft_on_transfer(sender_id, amount, msg)` handles `TransferCallRequest::Deposit { stream_id }` by extracting the target stream and adding `amount` (the raw units of the **calling token contract**, `env::predecessor_account_id()`) to `stream.balance` **without verifying that the calling FT contract equals `stream.token_account_id`**. Only a token-listing check (`token ... is not registered` for unlisted tokens) and a NEAR-vs-FT check (`deposit_ft is used only for fts, not NEAR stream`) exist. The stream's `ticker`/token id remains the target token (e.g., DAI), so later `update_account`/`process_withdraw` pays out from the legacy contract's pooled balance of the **target** token.

Consequence: create (or use) a stream whose token is a valuable listed FT, e.g. DAI, with `is_auto_start_enabled=false` and any tiny initial balance; call `ft_transfer_call` from a **different** listed, cheap FT (e.g., MYRIA, 18 decimals) with `msg = {"Deposit":"<stream_id>"}` and `amount` equal to the target token's pooled raw balance. The target stream's `balance` is inflated by that raw amount although the legacy contract's target-token balance does not change. The owner starts the stream; the attacker-controlled receiver calls `update_account`; the contract pays the inflated target-token balance minus the 10% legacy withdrawal commission from its pooled target balance to the receiver. The 10% commission remains in the legacy contract, so attacker profit is 90% of inflated target withdrawal minus source tokens spent.

## Proof against exact deployed WASM (near-sandbox via near-workspaces)

Script: `research/campaigns/remaining-defi-categories/waves/wave_15/work/roketo/harness/poc_legacy_cross_token.js`
Log: `.../waves/wave_15/work/roketo/evidence/poc_legacy_cross_token.log`

- `LEGACY_WASM_BYTES 346199 SHA256 95d16dbed1813397473483c97cfd06d3765ea5aae8da90c5ca72339fdf8a7ba5 EXPECTED 95d16d…` (exact on-chain WASM; deployed in sandbox and initialized with `new({dao_id})`).
- DAO lists mock DAI (`Dai Stablecoin`, 18 dec, commission_num=1/denom=10, commission_on_create=0) and mock MYRIA (`Myria`, 18 dec, same config), matching mainnet legacy token config; legacy seeded with the exact mainnet DAI balance raw `6459178920365234113`.
- Deterministic exploit:
  - `DETERMINISTIC_CREATE` stream DAI from attackerA -> attackerB, `balance=1`, status `INITIALIZED`.
  - AttackerA sends `6459178920365234113` raw MYRIA via `ft_transfer_call` with `{"Deposit":"<stream_id>"}` → `STREAM_POST_DEPOSIT.balance = "6459178920365234114"` (target DAI balance inflated by 6.459e18 raw; legacy DAI balance unchanged; legacy MYRIA +6.459e18 raw).
  - Owner `start_stream`; receiver `update_account` (attached 0.001 NEAR operational commission).
  - `DETERMINISTIC_RESULT`: attackerB DAI gain **`5813261028328710703` raw = 5.813261028328710703 DAI**; legacy DAI delta `-5813261028328710702` raw; attackerA spent `6459178920365234113` raw MYRIA = **6.459178920365234113 MYRIA**.
  - Economics at DefiLlama prices snapshot (2026-12-23, `coins.llama.fi`): DAI $0.999998, MYRIA $0.000013015303 → source cost **$0.000084**; gross gain **$5.8133 DAI**; net ≈ **+$5.813** for the single DAI drain.
- Negative controls:
  - `NEG_UNLISTED_DEPOSIT`: an unlisted FT calling `ft_transfer_call` with Deposit is rejected (`token "unlisted.test.near" is not registered`), stream balance stayed `1`, status INITIALIZED.
  - Separate test (`recon/harness/probe_legacy_nearstream.js`, log not required): `deposit_ft is used only for fts, not NEAR stream` — an FT cannot inflate a NEAR (native) stream, so the 941 NEAR native balance is not drained by this bug.
- Randomized scenarios (same exact WASM): 8 scenarios with pseudo-random DAI pool top-up 1.07–1.61e18 raw and MYRIA source equal to target raw amount: all 8 passed; e.g. scenario 0 target `1325431077887975636` raw, gross `…700` (with initial 1 raw), receiver gain `1192887970099178000`, legacy loss `1192887970099178000` (~90% of gross); `FUZZ_SUMMARY {"scenarios":8,"passed":8,"failed":0,...}`.

## Economics on mainnet state

All listed FTs are 18 decimals. Source token can be any **listed** FT; the cheapest priced listed token is MYRIA ($0.0000130153; DBIO $0.0000775, OCT $0.0000986, PARAS $0.000272, SKYWARD $0.00127, AURORA $0.0268, REF $0.05745, DAI $1; SHRM unpriced/illiquid). Source cost for a target pool raw `B_T` is `B_T / 1e18` source tokens × source price (both 18 decimals). Target payout = 90% of `(B_T + initial_raw)` × target price (commission_num=1/denom=10 applied by legacy `process_withdraw`/`apply_commission`). Calculated at DefiLlama prices (`coins.llama.fi`, same snapshot):

| Target token | Legacy pool raw | Pool value USD | Source MYRIA needed (tokens) | Source cost USD | 90% payout USD | Net USD |
|---|---:|---:|---:|---:|---:|---:|
| DAI | 6,459,178,920,365,234,113 | $6.459 | 6.459 | $0.000084 | $5.813 | **+5.813** |
| PARAS | 1,016,066,522,640,617,652,245,184 | $276.82 | 1,016,066.52 | $13.224 | $249.141 | **+235.917** |
| DBIO | 2,665,627,351,058,614,378,307,638 | $206.66 | 2,665,627.35 | $34.694 | $185.995 | **+151.301** |
| REF | 42,578,924,547,182,931,560 | $2.446 | 42.579 | $0.000554 | $2.201 | **+2.201** |
| AURORA | 71,614,190,523,838,201 | $0.00192 | 0.0716 | $0.00000093 | $0.001727 | +0.001727 |
| SKYWARD | 20,180,000,000,000,000 | $0.0000257 | 0.02018 | $0.000000263 | $0.0000231 | +0.0000231 |
| OCT | 3,900,023,982,812,595,141 | $0.000385 | 3.900 | $0.0000508 | $0.000346 | +0.000295 |
| MYRIA | 55,068,150,706,150,006,315,716,137 | $716.73 | 55,068,150.71 | $716.73 | $645.06 | negative (don't use) |
| SHRM | 32,174,604,605,628,640,408 | unpriced | 32.17 | — | — | illiquid/unknown |

Minimum guaranteed easy extractable: DAI + REF + AURORA + SKYWARD + OCT (~$8.02 gross net) for <$0.001 of MYRIA; including PARAS and DBIO, ~$395 net using ~3.68M MYRIA (~$48 source cost) before DEX slippage/gas. Gas on NEAR is fractions of a cent; no flash loan or victim action is needed; two attacker-controlled NEAR accounts suffice (sender/owner vs receiver; using the same account as sender and receiver triggered a legacy account-insertion panic in the sandbox, so use two accounts). Native NEAR (941 NEAR) is not reachable via this bug; only listed FTs at their legacy pooled balances are.

## Reproduction

```bash
cd [local-workspace]/research/campaigns/remaining-defi-categories/waves/wave_15/work/roketo/harness
node poc_legacy_cross_token.js   # requires /tmp/opencode/near/node_modules/near-workspaces + near-sandbox
```
The script verifies the exact 346,199-byte on-chain WASM hash, runs the deterministic DAI drain, unlisted-token negative control, and 8 randomized scenarios; expected tail lines match `evidence/poc_legacy_cross_token.log`.

## Risks / caveats

- The legacy source is not in the public `roke-to/roketo-contract` repository (repo history only contains v1 source without the DAO/commission methods deployed on `roketodapp.near`; hashes do not match); the proof therefore executes the **exact on-chain WASM bytecode** in near-sandbox, not a model. The code hash `B5py5CH9…` is on-chain and the sandbox script verifies SHA-256.
- `roketodapp.near` is labelled legacy by the UI but still active (recent `update_account` tx block 214,202,914; pooled 941 NEAR + FTs). If the team migrates/pauses it, existing balances remain exposed until moved. DefiLlama TVL does not count this legacy contract, but it is a Roketo deployment family discovered via UI/config lineage and holds user funds.
- V2 `streaming.r-v2.near` / `finance.r-v2.near` are not affected: `deposit_op` checks `stream.token_account_id == token_account_id` (`InvalidToken`) and source matches repo commits `7d6fcb8d`/`63440032`; vault-roketo.near deployed v0.2.0 (exact `c04ba90` artifact) calls replenishers with 0 deposit, so the later repo commit's deposit-drain bug is not on-chain. Native NEAR streams reject FT deposits and `deposit()` accepts only native NEAR; no cross-token path to the 941 NEAR balance found.
