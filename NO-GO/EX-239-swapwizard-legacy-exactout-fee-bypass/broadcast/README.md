# EX-239 broadcast package — SwapWizard legacy v3 core exactOut zero-fee affiliate bypass (BSC / Polygon)

> **VERDICT: NO-GO (category `no_go`). Do not broadcast.**
> Live fork proof at BSC block **142278764** and Polygon block **99925746** shows the old v3
> core still lets any caller pass fee-exempt affiliate `0x1EF0573871C5E074C7b17cB562A40576987A867F`
> to `swapExactOut` and avoid the 10 bps treasury fee on the caller's **own** swap (BSC 1000 USDT:
> honest 2.192072635595706486 WBNB vs bypass 2.189880562960110779 WBNB, fee saved
> 0.002192072635595707 WBNB ≈ $0.9990; Polygon 1000 USDC: 18.766221139587693688 WPOL ≈ $1.0145;
> new cores revert `R2`). **This is not extraction:** no victim/protocol balance moves; the caller
> still pays AMM fee/spread and holds the swapped asset. At the **$500 budget max fee saving is
> ~$0.50 (< $5)**; $5 fee saving needs **$5,000 notional (> $500 budget)** and still gives **$0
> net profit** (round-trip loses AMM fees/spread; flashloan cannot repay). Package is supplied
> for audit/reproduction; broadcast is double-gated and discouraged.

## Chains / addresses

| Chain | Role | Address |
|---|---|---|
| BSC (56) | Old core (vulnerable, 19,070 B) | `0x22E51c8090086502227a66D2A2E1335D7A5B1aEC` (keccak `0x4ebae7144ccddd2a37efdd8bb6fa8e0d956af1577e0d80b8366391170d2b9046`) |
| BSC (56) | New core (control, reverts R2) | `0xf877372F3FA2a8D150F72C389347c5A76B7d2aE9` |
| BSC (56) | Token in / out | WBNB `0xbb4CdB9CBd36B01bD1cBaEBF2De08d9173bc095c` / USDT `0x55d398326f99059fF775485246999027B3197955` |
| Polygon (137) | Old core (vulnerable, 19,070 B) | `0xc1409502815C4274e2e4F0c5EE3a32d0ce76f2c9` (keccak `0x9d91958b9de2d8f9c4350df00d2b1673995bde80f4d4d4ec0a303b293cfea0b4`) |
| Polygon (137) | New core (control, reverts R2) | `0xCfd2d5F8A01A30cfc63A8F9Bf71f48e11a88Ebc3` |
| Polygon (137) | Token in / out | WPOL `0x0d500B1d8E8eF31E21C99d1Db9A6444d3ADf1270` / USDC `0x3c499c542cEF5E3811e1192ce70d8cC03d5c3359` |
| Both | Fee-exempt affiliate | `0x1EF0573871C5E074C7b17cB562A40576987A867F` (old cores `(0,0,true)`); BSC old also `0x4BcB390B3306d31B8a7820b65D130c94e6E09A91` (`(0,0,true)`), not registered on Polygon old |
| Both | Treasury | `0x573f6bE97A306E8C2DE51890Bfc25Ad239703995`, `treasuryFeeBps=10` |

Explorer: https://bscscan.com/address/0x22E51c8090086502227a66D2A2E1335D7A5B1aEC · https://polygonscan.com/address/0xc1409502815C4274e2e4F0c5EE3a32d0ce76f2c9 · https://bscscan.com/address/0xf877372F3FA2a8D150F72C389347c5A76B7d2aE9 · https://polygonscan.com/address/0xCfd2d5F8A01A30cfc63A8F9Bf71f48e11a88Ebc3

## Files

- `foundry.toml` — standalone Foundry config (solc 0.8.24, via_ir, no vendored libs).
- `script/Exec239.s.sol` — no-dependency Foundry script; selects BSC/Polygon by `block.chainid`; `DRY_RUN=1` forks `RPC_URL`, funds a prank actor locally, calls `quoteExactOut`, builds `execData=abi.encode(rate,routeData)`, executes honest and bypass swaps on identical snapshot, asserts exact `amountOut` and treasury-fee bypass, emits `FeeBypassRun`; `DRY_RUN=0` uses `vm.startBroadcast(PRIVATE_KEY)` and sends approve + one bypass `swapExactOut`.
- `run.sh` — guarded runner; default `--dry-run` (no key); `status` checks chain id, old-core codehash, treasury fee 10, exempt affiliate `(0,0,true)`; `--broadcast` requires double ack + `PRIVATE_KEY` + `PRIVATE_RPC_URL` same chain.
- `submit.sh` — wrapper for `run.sh --broadcast` with identical gates.
- `unsigned_tx.json` — unsigned quote/approve/swap template for both chains with live values, selectors, no key/signature/nonce/gas.

## Environment variables (names only)

| Variable | Required | Meaning |
|---|---|---|
| `RPC_URL` | status/dry-run | BSC (56) or Polygon (137) RPC; env only; no key-bearing URL in files |
| `AMOUNT_OUT` | optional | Raw output units; default `1000000000000000000000` (1000 USDT 18 dec) BSC / `1000000000` (1000 USDC 6 dec) Polygon |
| `PRIVATE_KEY` | `--broadcast` only | Signer key from env; must be unset for `--dry-run` |
| `PRIVATE_RPC_URL` | `--broadcast` only | Private/sequencer/own-node RPC on same chain |
| `CONFIRM_BROADCAST` | `--broadcast` only | Must equal `YES_I_UNDERSTAND` |
| `ACKNOWLEDGE_NO_GO` | `--broadcast` only | Must equal `YES_I_UNDERSTAND_FEE_ONLY_0_USD_PROFIT` |

No key, mnemonic, or key-bearing RPC URL is stored in this package.

## Exact commands

```sh
cd execution-campaign/reports/EX-239-swapwizard-legacy-exactout-fee-bypass/broadcast
export RPC_URL="<bsc-or-polygon-rpc>"        # env name only; chain id 56 or 137
./run.sh status                              # read-only preflight, no key
./run.sh --dry-run                           # local fork simulation, no key, no broadcast
export AMOUNT_OUT="<raw-units>"              # optional

# NOT RECOMMENDED (NO-GO; double-gated):
export PRIVATE_KEY="<signer-key-in-env>"
export PRIVATE_RPC_URL="<private-rpc-in-env>"
export CONFIRM_BROADCAST="YES_I_UNDERSTAND"
export ACKNOWLEDGE_NO_GO="YES_I_UNDERSTAND_FEE_ONLY_0_USD_PROFIT"
./run.sh --broadcast
```

## Expected output (validation runs)

BSC (block 142286131):
```
EX-239 preflight (NO-GO): chain=56 block=142286131 old_core=0x22E51c8090086502227a66D2A2E1335D7A5B1aEC new_core=0xf877372F3FA2a8D150F72C389347c5A76B7d2aE9
  codehash=0x4ebae7144ccddd2a37efdd8bb6fa8e0d956af1577e0d80b8366391170d2b9046 treasuryFeeBps=10 treasury=0x573f6bE97A306E8C2DE51890Bfc25Ad239703995 fee_exempt=0x1EF0573871C5E074C7b17cB562A40576987A867F affiliates=(0,0,true)
...
emit FeeBypassRun(actor: 0x...bEEF, chainId: 56, oldCore: 0x22E5..., tokenIn: WBNB, tokenOut: USDT, amountOut: 1000000000000000000000, quotedIn: 2190202547844007745, honestSpent: 2190202547844007745, bypassSpent: 2188012345296163737, feeSaved: 2190202547844008, receivedOut: 1000000000000000000000, dryRun: true)
Script ran successfully.
```
Polygon (block 99927619):
```
EX-239 preflight (NO-GO): chain=137 block=99927619 old_core=0xc1409502815C4274e2e4F0c5EE3a32d0ce76f2c9 new_core=0xCfd2d5F8A01A30cfc63A8F9Bf71f48e11a88Ebc3
  codehash=0x9d91958b9de2d8f9c4350df00d2b1673995bde80f4d4d4ec0a303b293cfea0b4 treasuryFeeBps=10 ... affiliates=(0,0,true)
...
emit FeeBypassRun(... chainId: 137, amountOut: 1000000000, quotedIn: 18921734525313839582699, honestSpent: 18921734525313839582699, bypassSpent: 18902812790788525743116, feeSaved: 18921734525313839583, receivedOut: 1000000000, dryRun: true)
Script ran successfully.
```
(Pinned-fork proof values at 142278764/99925746: BSC feeSaved 2192072635595707 wei; Polygon feeSaved 18766221139587693688 wei; see `evidence/fork_poc_fresh.log`.)

## Preflight checks and abort conditions

1. `RPC_URL` unset or chain id not 56/137.
2. Old core codehash mismatch (`0x4ebae7…9046` BSC / `0x9d9195…a0b4` Polygon) — upgraded/fixed.
3. `treasuryFeeBps != 10`, or `affiliates(0x1EF0…)` not `(0,0,true)` — admin removed exempt affiliate or changed fee.
4. `PRIVATE_KEY` set during `--dry-run`.
5. `--broadcast` without `CONFIRM_BROADCAST`, `ACKNOWLEDGE_NO_GO`, `PRIVATE_KEY`, or `PRIVATE_RPC_URL`; private RPC chain id mismatch; signer token balance ≤ quoted input; forge revert.
6. `AMOUNT_OUT == 0` or quote failure.

## Economics / cross-chain

- Live fee saved at 1000-unit output: BSC 0.002192072635595707 WBNB = $0.9990 at $455.7487/BNB; Polygon 18.766221139587693688 WPOL = $1.0145 at $0.05406/WPOL. Fee = 10 bps of swap input; **$0 net profit** (not a transfer from victim/protocol).
- Budget $500 → max fee saving $0.50 (<$5); $5 saving requires $5,000 notional (> budget) and still net $0. Gas: BSC ~150k × 0.05 gwei = 0.0000075 BNB ≈ $0.0034; Polygon ~150k × 275 gwei = 0.04125 POL ≈ $0.0022 plus small L1 data fee.
- **ETH → BSC/Polygon:** Relay (`relay.link`, Ethereum deposit `0x4cd00e387622c35bddb9b4c962c136462338bc31`; prior live sample 0.15 ETH → 0.4991 BNB, ~1 s) or deBridge DLN `0xeF4fB24aD0916217251F553c0596F8Edc630EB66` (flat 0.001 ETH + ~4 bps, prior quote); fallback Stargate/CEX. **Back:** sell output to USDT/USDC on Pancake V2 `0x16b9…0daE` / QuickSwap V2 `0x6D9e…C9D2`, then Relay/deBridge (prior BSC→ETH flat 0.005 BNB + ~4 bps); fallback Stargate BSC USDT pool `0x138EB30f73BC423c6455C53df6D89CB01d9eBc63`/CEX. Bridge fixed fees > any saving; fresh quotes UNVERIFIED (Relay API 429 on 2026-12-30).
- Flashloan: ample liquidity (Aave V3 BSC WBNB aToken `0x9B00…4Df9` 124,924.075 WBNB; Polygon WPOL aToken `0x6d80113e…a97` 28,369,289.7 WPOL; 5 bps fee; Balancer V2 Vault 0.000435 WBNB / 877,599.5 WPOL, 0% fee) but round-trip cannot repay principal+fee after AMM fees/spread; not economically feasible.

## Private mempool / ordering

- **BSC:** bloXroute BSC Protect/BDN, 48Club validator private RPC, NodeReal private mempool, or own BSC node via `PRIVATE_RPC_URL`; no canonical Flashbots Protect default.
- **Polygon:** Bor/Heimdall sequencer has no public mempool; use direct sequencer/own node or private RPC (bloXroute Polygon) via `PRIVATE_RPC_URL`. No Ethereum-style Flashbots Protect.
- Command: `CONFIRM_BROADCAST=YES_I_UNDERSTAND ACKNOWLEDGE_NO_GO=YES_I_UNDERSTAND_FEE_ONLY_0_USD_PROFIT PRIVATE_RPC_URL=<private-rpc> ./run.sh --broadcast`. Copycats only see an ordinary swap; no secret/victim; worst case normal sandwich/slippage/gas.

## Rollback / exit plan

If approve lands but swap reverts: gas lost, allowance remains; reset allowance to 0 if desired. If swap lands: caller holds tokenOut (USDT/USDC); sell on DEX/bridge accepting normal costs. No locked/pooled contract state and no third-party funds.
