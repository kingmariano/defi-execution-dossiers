# EX-274 — Axia Protocol (Polygon PoS) — Broadcast package

**Verdict: GO — category `triggerable_conditional`** · confidence MEDIUM · pinned block **99926000** (2026-12-30T01:35:36Z).

This package drains the remaining **46,736.47258660692 AXIA** in `LonePool` by staking the optimal amount at T0, waiting for the daily emission at `nextDayTime = 1,798,673,098` (2026-12-30T23:24:58Z), triggering the emission, unstaking the principal plus the unfunded dividend, and selling all AXIA to WETH. The claim phase is a single atomic transaction (`AxiaResidualExecutor.claimAndSell()`), so trigger + unstake + sell cannot be interleaved by a competitor.

> Never broadcast keys from files or the command line. The scripts read `RPC_URL` and `PRIVATE_KEY` from the environment only. Broadcast is refused unless `CONFIRM_BROADCAST=YES` is explicitly exported.

## Addresses (Polygon PoS, chainId 137)

| Role | Address |
|---|---|
| AXIA token | `0x49690541E3f6E933A9aa3cFFEe6010a7BB5B72d7` |
| LonePool (target) | `0x6c43CD84F2199eeF1e7FcF169357b6c7948EfE03` |
| Distributor (token.lonePool) | `0x30128d4955993E8CEf80577F4210D5ccf3556A94` |
| QuickSwap AXIA/WETH pair (exit) | `0xFa447eeC17206c4948cba28a229346AF925C2B07` |
| Polygon WETH (MaticWETH, no deposit()) | `0x7ceB23fD6bC0adD59E62ac25578270cFf1b9f619` |
| QuickSwap WMATIC/WETH pair (POL for gas) | `0xadbF1854e5883eB8aa7BAf50705338739e558E5b` |
| Across Ethereum SpokePool | `0x5c7BCd6E7De5423a257D81B442095A1a6ced35C5` |
| Across Polygon SpokePool | `0x9295ee1d8C5b022Be115A2AD3c30C72E34e7F096` |

## Economics at pin 99926000 (ETH/USD $1,541.7464)

- Optimal stake `X = 66,578.831294624415880363 AXIA` (0.999 cap safety; theoretical cap 66,645.47677139581 AXIA). Buying costs `0.012281944051756159 WETH`; the `LonePool` dividend is `46,701.285501222461116522 AXIA`; trigger reward if you trigger is `6,884.675510097656 AXIA`.
- Sale to the pair returns `0.0210788236918915 WETH`; gross WETH profit `0.008796879640135342 WETH` = **$13.56** before bridge/gas.
- All-in plan from Ethereum treasury: bridge `0.01235 ETH` via Across -> `0.012346151251249314 WETH` (fee 0.000003848748750686 ETH, ~2s), trade, bridge `~0.02114 WETH` back via Across -> `~0.02113 ETH` (fee ~0.063%), minus L1 deposit gas (~$0.020) and Polygon gas (~0.168 POL ~ $0.0091) => **~$13.51 net**, **min capital ~$18.97**.
- Full arithmetic: `../evidence/calculations.json`. Bridge quotes: `../evidence/bridge_quotes.json`.

## Prerequisites

1. Fund the treasury EOA with ~**0.0124 ETH on Ethereum mainnet** (`TREASURY`), then bridge ETH mainnet -> WETH Polygon with Across (minimum deposit 0.000325 ETH, instant fill ~2s):
   - Use the Across app/API or `depositV3` on Ethereum SpokePool `0x5c7BCd6E7De5423a257D81B442095A1a6ced35C5` with inputToken native ETH, outputToken `0x7ceB...` on chain 137, recipient = treasury, input 0.01235 ETH. Save the tx hash.
2. Acquire ~0.3 POL for gas: on Polygon, swap ~0.00002 WETH -> POL on QuickSwap `0xadbF1854e5883eB8aa7BAf50705338739e558E5b` (or bridge a tiny POL amount). Five transactions need ~0.6–1.5M gas at 250–350 gwei (~0.17–0.5 POL; $0.01–0.03).
3. Export env names only: `RPC_URL` (Polygon mainnet archive/RPC), later `PRIVATE_KEY` only when broadcasting. Do not paste keys into commands/logs.

## Exact commands

Dry-run (default; forked against the pinned block, no transactions sent):

```bash
cd broadcast
RPC_URL="<polygon-rpc-url>" FORK_BLOCK=99926000 PHASE=simulate ./run.sh --dry-run
# Expected tail:
# Result: sim_initial_weth 20000000000000000
# Result: sim_final_weth   28796879640135342
# Result: sim_profit_weth  8796879640135342  (0.0087968794 WETH)
```

Broadcast PHASE 1 (stake now; sends 3 transactions: deploy executor, transfer WETH, stage):

```bash
cd broadcast
export RPC_URL="<polygon-rpc-url>"
export PRIVATE_KEY="<treasury-0x-key>"       # read only from env; never echo
CONFIRM_BROADCAST=YES PHASE=stake ./run.sh --broadcast
# Record the emitted Result(executor) address and set EXECUTOR for phase 2.
```

Wait until **2026-12-30T23:24:58Z** (or later) and until at least 18 h after the stake tx. Check state:

```bash
cast call 0x49690541E3f6E933A9aa3cFFEe6010a7BB5B72d7 "nextDayTime()(uint256)" --rpc-url "$RPC_URL"
cast call 0x6c43CD84F2199eeF1e7FcF169357b6c7948EfE03 "dividendsOf(address)(uint256)" "<EXECUTOR>" --rpc-url "$RPC_URL"
```

Broadcast PHASE 2 (single atomic claim+unstake+sell). `PHASE=claim` is broadcast-only; to rehearse the full flow use `PHASE=simulate ./run.sh --dry-run` before phase 1, and verify `dividendsOf(EXECUTOR)`/`nextDayTime` live before sending:

```bash
cd broadcast
export RPC_URL="<polygon-rpc-url>"
export PRIVATE_KEY="<treasury-0x-key>"
export EXECUTOR="<executor address emitted by phase 1>"
CONFIRM_BROADCAST=YES PHASE=claim ./run.sh --broadcast
```

`submit.sh` is an equivalent guarded wrapper: `PHASE=stake|claim CONFIRM_BROADCAST=YES PRIVATE_KEY=... RPC_URL=... ./submit.sh` (env only).

Repatriate after phase 2: bridge the treasury's WETH (`~0.02114 WETH`) Polygon -> Ethereum via Across SpokePool `0x9295ee1d8C5b022Be115A2AD3c30C72E34e7F096` (output native ETH on chain 1; quote input 0.0211476 WETH -> 0.0211343 ETH, fee ~0.0000133 WETH, ~6s). Fallbacks: swap WETH->USDC on QuickSwap then bridge via Across/CEX, or canonical Polygon PoS bridge (checkpoint wait ~1–3 h).

## Preflight / abort conditions

- `LONE.stakingEnabled()` must be true; token/LonePool code must exist; chainId must be 137 in broadcast mode.
- `LonePool` AXIA balance must be > 0 and strictly `< 188,984.3427521806640625 AXIA` (`LONE_EMISSION_SHARE`) so the optimal-X formula is valid. If another staker has pushed the pool balance above that, **stop and re-size** (`AxiaResidualExecutor.optimalStake()` reverts with `poolBal >= emission share`). Do not stake blindly.
- Sender must hold at least `wethIn + 0.00005 WETH` (the runner checks and aborts otherwise).
- In `claimAndSell`, `dividendsOf(executor) > 0` is required (this enforces the 18 h `MIN_DIVIDENDS_DUR` maturity and that an emission was credited). If the emission has not happened and `block.timestamp < nextDayTime`, the call does not trigger and reverts `not matured or emission not credited`; wait for `nextDayTime`.
- Do not call `claimAndSell` before maturity; if anyone else drains the pool first or an old staker claims the 46.7k AXIA, the dividend transfer reverts and the stake stays in the executor (principal recoverable only after the pool is funded again / another emission path). The rehearsal at pin proves the expected path.
- The executor owner is the deploying EOA; only owner can call `stage()`/`claimAndSell()`.

## Private mempool / ordering

Polygon PoS has a **public mempool** and no canonical Flashbots Protect endpoint. Do **not** send the claim to the public mempool if avoidable. Use a private/priority submission path that supports Polygon if available (e.g. bloXroute Polygon Protect / Merkle / Blockradar RPC, or your own validator/relay relationship), or at minimum:
- keep the entire claim atomic in one `claimAndSell()` transaction (already enforced);
- pay a competitive priority fee at `nextDayTime` so you are first to trigger/claim;
- do not pre-announce the executor address or calldata; the stake is visible on-chain once `stage()` lands, so an active competitor can react, but the claim cannot be sandwiched once emitted.
- If no private route is available, broadcast directly at/after `nextDayTime` with elevated priority; the only loss if a competitor triggers first is the 6,884.675 AXIA TrigReward (~$1.83), not the principal/dividend (provided you unstake before another staker claims).

## Rollback / exit plan

- If `stage()` fails before staking: WETH stays in the executor (owner can ignore or redeploy; no protocol position). If WETH was transferred to the executor and the pool size changed, re-deploy a fresh executor with the new optimal X and recover the old WETH only if you add a sweep (not included; keep buffer small).
- If the claim tx reverts because the emission is not yet triggered/matured: wait until `nextDayTime` and try again; capital remains staked in the executor.
- If another actor triggers the emission and you claim second successfully, you still receive the dividend but not the trigger reward.
- If a competitor's stake dilutes the dividend, `claimAndSell` still returns principal + diluted dividend; simulation `test_PackageSim_CompetitorRestake` gives 13,433.85586 AXIA dividend and 0.0033862 WETH profit (~$5.22) at pinned state.
- Worst case: if a competitor claims the pool first, the dividend transfer in `UnstakeTokens` reverts and the staked AXIA (~$19 principal) remains locked in `LonePool` until future pool inflows; do not stake more than the $19.5 budget.

## Files

- `script/AxiaResidualDrain.s.sol` — phased Forge runner (`PHASE=simulate|stake|claim`).
- `src/AxiaResidualExecutor.sol` — on-chain executor; `stage()` buys+stakes, `claimAndSell()` is atomic.
- `test/PackageSim.t.sol` — fork tests: base case, oversize revert negative control, competitor restake dilution.
- `foundry.toml`, `run.sh`, `submit.sh`, `unsigned_tx.json`.
- Evidence: `../evidence/` (raw state, logs, source, calculations, bridge quotes, fork logs, broadcast simulation, UNVERIFIED.md).
