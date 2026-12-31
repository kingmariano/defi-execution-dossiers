# EX-133 broadcast package — Doppi Finance LP oracle-basis (BSC, chain id 56)

> **VERDICT: NO-GO (category `no_go`). Do not broadcast.**
> At fresh pin block **141,275,895** (2026-12-24T19:52:53Z) the LP holds 0.009937168857874832 BTCB
> (oracle $48,331.13/BTC; Pancake V3 effective $48,339.32/BTC => theoretical gross ceiling
> **$0.0814**). Fork simulation: D=1,000 USDT gross $0.03877, gas $0.03062, net **$0.00815**;
> D=500 USDT (wallet budget) net **−$0.00154**; D=1,000,000 USDT max observed net **$0.03145**.
> Aave V3 flashloan fee 5 bps ($0.50 per 1,000 USDT) exceeds gross; Balancer V2 has ~0 USDT
> liquidity. deBridge roundtrip fixed fees (0.001 ETH + 0.005 BNB + ~8 bps) exceed $4.2, so
> all-in ETH-treasury net is negative at every size. This package is supplied so the path is
> auditable/reproducible; broadcast is double-gated and explicitly discouraged.

## Addresses (BSC mainnet, chain ID 56)

| Role | Address |
|---|---|
| DoppiLiquidity LP share token | `0x9CaA7f14aafC28Ab6e3e2b47362211c1862D30C6` |
| DoppiLiquidityRouter | `0xE3aA45a906e19Ca2cE501eb6932f45832d30fc81` |
| USDT (18 dec) | `0x55d398326f99059fF775485246999027B3197955` |
| BTCB (18 dec) | `0x7130d2A12B9BCbFAe4f2634d864A1Ee1Ce3Ead9c` |
| Chainlink BTC/USD feed | `0x264990fbd0A4796A3E3d8E37C4d5F87a3aCa5Ebf` |
| Chainlink BNB/USD feed | `0x0567F2323251f0Aab15c8dFb1967E4e8A7D42aeE` |
| Pancake V3 SwapRouter | `0x13f4EA83D0bd40E75C8222255bc855a974568Dd4` |
| Pancake V3 USDT/BTCB 0.05% pool | `0x46Cf1cF8c69595804ba91dFdd8d6b960c9B0a7C4` |
| Pancake V3 QuoterV2 | `0xB048Bbc1Ee6b733FFfCFb9e9CeF7375518e25997` |
| Aave V3 Pool (flashloan 5 bps) | `0x6807dc923806fE8Fd134338EABCA509979a7e0cB` |
| Aave V3 aUSDT (26.44M USDT liq) | `0xa9251ca9DE909CB71783723713B21E4233fbf1B1` |
| Balancer V2 Vault (0 USDT liq) | `0xBA12222222228d8Ba445958a75a0704d566BF2C8` |
| deBridge DlnSource (ETH↔BSC) | `0xeF4fB24aD0916217251F553c0596F8Edc630EB66` |
| Stargate V2 BSC USDT pool (fallback) | `0x138EB30f73BC423c6455C53df6D89CB01d9eBc63` |

Explorer links:
- LP: https://bscscan.com/address/0x9CaA7f14aafC28Ab6e3e2b47362211c1862D30C6
- Router: https://bscscan.com/address/0xE3aA45a906e19Ca2cE501eb6932f45832d30fc81
- Pancake pool: https://bscscan.com/address/0x46Cf1cF8c69595804ba91dFdd8d6b960c9B0a7C4

## Files

- `script/EX133DoppiBasis.s.sol` — no-dependency Foundry script (no forge-std):
  - `DRY_RUN=1` (default): pranks USDT from Pancake V3 pool only for local fork funding,
    calls deposit → getWithdrawableAmount/redeem loop → Pancake exactInputSingle, emits
    `BasisRun` profit; no key required and no transaction persists.
  - `DRY_RUN=0`: `vm.startBroadcast(PRIVATE_KEY)`; signer must already hold
    `DEPOSIT_USDT` USDT and BNB gas. Sends sequential EOA transactions (approve, deposit,
    redeem, swap) — **not atomic across transactions** (rollback plan below).
- `run.sh` — preflight + dry-run default + chain-id/codehash/pause checks + broadcast gates.
- `submit.sh` — wrapper for `run.sh --broadcast` with identical gates.
- `tx.json` — unsigned example calldata (approve/deposit/redeem/swap) for BSC chain id 56.
- `foundry.toml` — solc 0.8.26, cancun, optimizer 200.

## Environment variables (names only)

```
RPC_URL               # required BSC mainnet read RPC (chain id 56)
DEPOSIT_USDT          # optional raw USDT amount, default 1000000000000000000000 (1000 USDT)
PRIVATE_KEY           # broadcast only; never set for dry-run; never commit/paste
CONFIRM_BROADCAST     # must equal YES_I_UNDERSTAND for --broadcast
ACKNOWLEDGE_NO_GO     # must equal YES_I_UNDERSTAND_MAX_BASIS_0_08_USD for --broadcast
```

No key, mnemonic or key-bearing URL is stored in this package. Load secrets locally with
`set -a; . ./.env; set +a` and export `RPC_URL` in your shell; never paste key values into
commands/files.

## Exact commands (from this `broadcast/` directory)

```bash
export RPC_URL="<bsc-mainnet-rpc>"     # not stored; any BSC RPC chain id 56

# 1. Dry-run (default; no key; no broadcast)
./run.sh --dry-run

# 2. Broadcast — NOT RECOMMENDED (NO-GO). Requires explicit double acknowledgement:
export PRIVATE_KEY="<signer-key-in-env>"
export CONFIRM_BROADCAST="YES_I_UNDERSTAND"
export ACKNOWLEDGE_NO_GO="YES_I_UNDERSTAND_MAX_BASIS_0_08_USD"
./run.sh --broadcast
```

Expected dry-run output (live state at block 141,275,895):
```
EX-133 preflight (NO-GO)
  chain_id=56 block=...
  LP=0x9CaA7f14... router=0xE3aA45a9...
  codehash LP=0x46377a81... router=0x120dba36... (match pinned dossier code)
  paused=false entryPointsLocked=true
  oracle_BTC_USD_8dec=4833113000000 LP_USDT=260450758769828071863 LP_BTCB=9937168857874832
  PCS_pool_USDT=2268212883819688623530280 quote_LP_BTCB_USDT_out=480356033382994558789
  ... BasisRun(... profitUSDT=38769931681319762 for DEPOSIT_USDT=1000e18 at fork pin)
DRY-RUN complete. No transaction broadcast.
```

## Preflight checks and abort conditions

1. `RPC_URL` missing or chain id ≠ 56.
2. Runtime codehash mismatch: LP `0x46377a81...` or Router `0x120dba36...` (abort on upgrade).
3. LP `paused()` true (abort).
4. In `--broadcast`: missing `PRIVATE_KEY`, missing `CONFIRM_BROADCAST=YES_I_UNDERSTAND`, or
   missing `ACKNOWLEDGE_NO_GO=YES_I_UNDERSTAND_MAX_BASIS_0_08_USD` → abort.
5. Signer USDT balance < `DEPOSIT_USDT` → abort; signer needs BNB for ~1.4M gas
   (~0.00007 BNB ≈ $0.03 at pin).
6. On-chain quote/oracle basis closes (or `DEPOSIT_USDT` > LP capacity) → simulation profit
   ≤ 0; do not broadcast.

## Private mempool / ordering (BSC)

- **No canonical private mempool on BSC.** Flashbots Protect and MEV Blocker are Ethereum-
  mainnet services and do not serve BSC. Public BSC RPCs expose pending transactions to
  validators/searchers; BSC block builders/validators can reorder.
- Route: submit through a credentialed private endpoint if available — **bloXroute BSC
  protected tx (`blxr_tx`)**, or a trusted validator/own full node; otherwise a single
  atomic executor contract (calling deposit→redeem→swap in one tx) submitted by direct RPC
  with low priority fee. The supplied EOA script is multi-tx, which increases copycat/
  sandbag risk: a searcher seeing the `deposit(USDT,1000e18)` pending tx can copy the round
  trip with higher gas and capture the remaining LP basis (max ~$0.08). That copycat cannot
  cause loss beyond gas/slippage if our tx reverts; if our deposit lands and later tx fails,
  we hold LP shares redeemable back to assets (see rollback).
- Copycat bound: remaining gross basis on the LP is at most **$0.0814**, so rational MEV
  theft is bounded by ~$0.08; worst case for us is gas (~$0.03) plus tiny rounding.

## Rollback / exit plan

- If `deposit` lands but later tx fails: LP shares are held by the signer. Call
  `router.getWithdrawableAmount(signer)` and `router.redeem(maxSh)` in up to 6 iterations
  (no approval needed to burn own shares? `redeem` pulls shares via `safeTransferFrom(msg.sender, ...)`;
  approve the LP token to the router first). This returns pro-rata USDT + BTCB; swap BTCB
  to USDT on Pancake V3 fee 500 or keep assets. Cost: gas only; principal remains in LP
  assets (no lock).
- There is no lock/maturity: LP is not paused and entry points locked/approved.

## Expected economics (why NO-GO)

| Deposit D | Gross USDT | Gas USD @0.05 gwei | Net on-chain | Notes |
|---:|---:|---:|---:|---|
| 500 (budget) | 0.028070 | 0.029606 | **−0.001536** | negative at $500 budget |
| 1,000 | 0.038770 | 0.030623 | +0.008147 | trivial, <$5 |
| 10,000 | 0.058636 | 0.030623 | +0.028013 | still trivial |
| 100,000 | 0.061743 | 0.030623 | +0.031120 | |
| 1,000,000 | 0.062071 | 0.030620 | **+0.031451** | max observed; Aave fee $500 |

Theoretical ceiling = LP BTCB 0.009937168857874832 × (48,339.3248 − 48,331.13) = **$0.08143**
(before gas/slippage). Cross-chain funding/repatriation via deBridge costs ≥ $4.25 round trip
(flat 0.001 ETH=$1.537 + flat 0.005 BNB=$2.286 + 4 bps + solver margin ~4 bps), and the
Stargate V2 fallback pool holds 2,466,771.996 USDT but its fee + LayerZero gas still exceeds
any profit. Therefore **all-in net at the ETH treasury is negative; expected net now = $0**.
