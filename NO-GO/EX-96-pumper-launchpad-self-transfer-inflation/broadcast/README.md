# EX-96 broadcast package — Pumper Launchpad legacy token self-transfer inflation

**Verdict: NO-GO** (economics: live gross custody `4.382870827282748332 WgUSDT` = **$4.38**, below the $5 GO floor **before** the 1.5942 USDT0 LayerZero outbound quote and gas). This package is complete, auditable and reproducible; **do not broadcast on mainnet**.

## Contents

| File | Purpose |
|---|---|
| `src/PumperDrainer.sol` | Contract holder for the pool drain: dust buy, self-transfer inflation, chunked `sell()` through the launchpad, native proceeds swept to operator. Ineligible contract avoids `eligibleSupply` decrement. |
| `src/PumperTargets.sol` | 47 live legacy pools + 3 reward pots from Stable block `51825229` (authored from evidence/live state). |
| `script/PumperDrain.s.sol` | Guarded Forge script for the pool path (`run.sh` default). Reads `PRIVATE_KEY`; `TARGET_LIMIT` default 2, full list 47. |
| `script/PumperRewardDrain.s.sol` | Guarded Forge script for the EOA reward-pot path (`run.sh --reward`). EOA is reward-eligible; buys dust, doubles balance, deposits dust WgUSDT, claims pot. |
| `test/PumperSim.t.sol` | Fork tests: pool drain, V8 reward drain, fixed-token negative control. |
| `unsigned_tx.json` | Unsigned `PumperDrainer` deployment template (placeholder sender; never reuse unchanged). |
| `submit.sh`, `run.sh` | Guarded launcher. Default dry-run; broadcast requires `--broadcast` + `CONFIRM_BROADCAST=YES` + `PRIVATE_RPC_URL`. |

## Addresses (Stable mainnet, chain id 988)

- RPC (public): `https://rpc.stable.xyz` — set via env `RPC_URL`; never embed key-bearing URLs in files.
- `WgUSDT` (wrapped native gas token, 18 decimals): `0x817997Ca8394E26CCE3dE3A076a4889b27DbF9dE`
- Native gas token: USDT0 (18-decimal native interface, 6-decimal ERC-20 at `0x779Ded0c9e1022225f8E0630b35a9b54bE713736`)
- Legacy token example TATER: `0x9e21A53669A779dDC674C52569798aCB8E8feFE1`
- Legacy launchpad example: `0xf5d5142608925DDe5659eEaDDcEd63Ab7D1a62e0`
- TATER Uniswap V3 pool: `0xa0364141418527E606e2C4DCD3405B2044A73C84` (fee `10000` = 1%, token0 WgUSDT, token1 TATER)
- V8 reward token: `0x665594A054f702332AF7BD8f4243b75199A7e115` (pot `0.119 WgUSDT`; buys via launchpad `0xf5d5...`)
- Other reward pots: `0x4158...0c8c` (0.0963 WgUSDT, launchpad `0x3d9E...B7EF`), `0x38cb...7Ab` (0.07684 WgUSDT, launchpad `0x8916...1808`)
- LayerZero USDT0 OApp on Stable: `0xedaba024be4d87974d5aB11C6Dd586963CcCB027`
- Explorer: `https://stablescan.xyz/`

## Environment variables (names only)

| Variable | Required | Purpose |
|---|---|---|
| `PRIVATE_KEY` | yes (all modes) | EOA private key; read inside Foundry from env, never written or printed. Use a dedicated low-balance key. |
| `RPC_URL` | yes | Stable mainnet RPC URL (chain id must be 988). |
| `CONFIRM_BROADCAST` | broadcast only | Must equal `YES`; otherwise `submit.sh` aborts. |
| `PRIVATE_RPC_URL` | broadcast only | Private/dedicated route with chain id 988 (no public Flashbots relay exists on Stable). |
| `TARGET_LIMIT` | optional | Pool targets to run (`2` default for dry-run, `47` full). |
| `REWARD_TARGET_LIMIT` | optional | Reward targets for `--reward` (`1` default, max 3). |
| `BUY_VALUE_WEI` | optional | Dust buy per target, default `10000000000000` (1e13 wei = 0.00001 WgUSDT). |
| `INFLATE_ROUNDS` / `DOUBLINGS` | optional | Default 34 pool, 50 reward. |

## Exact commands

```bash
# 1) Unit / fork simulation test (from a temp copy to avoid out/cache in reports)
#    forge test --fork-url "$RPC_URL" -vv

# 2) Dry-run pool path (default; synchronous local fork simulation, no broadcast)
PRIVATE_KEY=<your-key> RPC_URL=https://rpc.stable.xyz TARGET_LIMIT=2 ./run.sh

# 3) Dry-run EOA reward path
PRIVATE_KEY=<your-key> RPC_URL=https://rpc.stable.xyz REWARD_TARGET_LIMIT=1 ./run.sh --reward

# 4) Live broadcast (NOT RECOMMENDED; NO-GO)
PRIVATE_KEY=<key> RPC_URL=https://rpc.stable.xyz PRIVATE_RPC_URL=<private-988-rpc> \
  CONFIRM_BROADCAST=YES ./submit.sh --broadcast
```

Dry-run mode sets `SIMULATE_FUND=1` (fork-only cheatcode balance deal) and passes `--skip-simulation` so a zero-balance placeholder key can still be used to inspect execution. Do **not** set `SIMULATE_FUND` for broadcast; `submit.sh` unsets it.

## Expected output (pin 51825229)

- Dry-run pool path (TARGET_LIMIT=2): `pool_WgUSDT_before 1023331365563160609` → `pool_WgUSDT_after 100000000004` for TATER (`1.023331... WgUSDT` moved), second pool 0x706a... `397422307616461402` → `200000100000000003` (~`0.197422...`).
- Fork test: `test_poolDrain_contract` proceeds ~1.023331e18; `test_rewardDrain_eoa` pot 119000000000000002 → claim 118219490218475520; `test_control_newToken` unchanged 999994156297159047283944550.
- Full aggregate live custody: `4.382870827282748332 WgUSDT` ($1.00/WgUSDT; 47 pools `4.090726753466746389`, 3 material reward pots `0.29214014578408415`, dust `<0.000004`).
- Max net after costs (evidence/calculations.json): **~$2.09** (gross 4.3829 − Stable gas ≤0.09 − LayerZero quote 1.5942 − Ethereum funding gas/swap ~0.62). Shortfall vs $5 GO floor: **~$2.91**.

## Preflight / abort conditions

`submit.sh` aborts on: missing `PRIVATE_KEY` or `RPC_URL`; chain id ≠ 988; broadcast without `CONFIRM_BROADCAST=YES`; broadcast without `PRIVATE_RPC_URL` (or private RPC chain id ≠ 988). Script reverts on wrong chain, owner with code, or no balance inflation (`require(inflated > tok0)`). Before signing, verify target pool WgUSDT balance in `evidence/live_state_51825229.json` or via `cast call <WgUSDT> "balanceOf(address)(uint256)" <pool>`; abort if pools are already drained (state changed since pin) or if total live custody < $5. Also check `owner.balance` covers `TARGET_LIMIT * BUY_VALUE_WEI + gas` and total outbound bridge quote (`quoteSend`).

## Private mempool / ordering / copycats

Stable uses a public mempool and deterministic single-slot finality; per Stable docs gas pricing is base-fee-only and priority tips are ignored (`eth_maxPriorityFeePerGas` returned `0x7735940`; order not tip-based). No public Flashbots-style private relay is documented for Stable. Mitigation: bundle the drain into a single contract transaction (deploy + drain in script; copycat replay after inclusion fails because pool state is already drained, and copycat before inclusion needs to beat you in the ~0.7 s block). Use a dedicated/own RPC node or Stable Enterprise Guaranteed Blockspace if available; do not submit through a shared public RPC. Worst case on a front-run: only gas (~0.002 USDT0) is lost; principal is dust.

## Rollback / exit plan

- Pool path: `PumperDrainer` receives native USDT0 directly from `sell()` and sweeps to owner at end; if one target reverts, the script stops and prior drained proceeds remain in the contract, recoverable with `sweep(owner)`. No token custody remains after `sweep`.
- Reward path: if buy succeeds but self-transfer/claim fails mid-sequence, bought token remains in owner EOA and can be sold back via launchpad (tiny dust); WgUSDT approval is exact to deposit amount; deposit is dust. No contract holds user funds.
- Repatriation (not economically viable at $4.38): unwrap/hold native USDT0; LayerZero USDT0 OApp `0xedaba...` burn/mint to Ethereum EID 30101 quoted `1.594217324596406049 USDT0` (block 51825312, `evidence/layerzero_bridge_quote.json`), destination USDT unlocked to Ethereum address; fallback: bridge through Stable Hub / CEX deposit of USDT0; source gas paid in USDT0. Outbound fee alone exceeds the ~$2.9 margin to $5.
