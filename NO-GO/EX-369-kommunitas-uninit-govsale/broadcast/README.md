# EX-369 — Kommunitas uninitialized implementation drain — guarded broadcast package

**Verdict: NO-GO (`no_go`) — do not broadcast blindly.** The drain is live and fork-proven at
Polygon block **99,932,000** (`PublicGovSaleEmergency3` implementation
`0x3cD886be588685484528cbF6494729922E4e89c6` holds 30,458.6656438 KOM and is uninitialized), but the
drained Polygon KOM has only **~$0.38 gross / ~$0.36 net** permissionless on-chain exit liquidity
(QuickSwap KOM/WPOL 7.01 WPOL), far below the $5 GO threshold and below fixed bridge/funding cost at
size. The package remains complete and guarded so the path is auditable/reproducible.

## What the attack does (one atomic deployment tx)

`KommunitasDrain` constructor deploys `FakeGovFactory`, calls
`PublicGovSaleEmergency3.init(0,1,1,1,[0,0,0,0],KOM,["K","1","kommunitas"],[0,0])`, then calls
`forceMoveFund()`. `init` sets `factory = FakeGovFactory` and `owner = FakeGovFactory.owner()`;
`forceMoveFund` passes `_isEligible()` (caller is savior) and transfers
`payment.balanceOf(this)` = `3,045,866,564,380` raw KOM (8 decimals) to `factory.operational()` =
deployer (`msg.sender`). Constructor atomicity prevents interleaving inside the tx, but a copycat can
still land a separate tx first if your submission leaks to a public mempool.

## Addresses / constants (Polygon PoS, chain id 137)

| Role | Address |
|---|---|
| Vulnerable implementation (verified exact match) | `0x3cD886be588685484528cbF6494729922E4e89c6` |
| Code hash (runtime) | `0x8b50ebca9af29cd824bb494fb782ee265d3a7960ce29efecb3616bef4d6fdcce` |
| KOM payment token (8 decimals) | `0xC004e2318722EA2b15499D6375905d75Ee5390B8` |
| Permissionless KOM/WPOL QuickSwap pair | `0xe0a1fD98E9d151BABce27FA169Ae5D0fF180F1a4` |
| KOM/QUICK pair | `0x082b58350a04D8D38b4BCaE003BB1191b9aae565` |
| KOM/USDC pair | `0xC4EAe214875eD6d23b482FDF85B1b1c5eCA6DdB5` |
| Sushi KOM/WPOL pair | `0xcE955D4e7AA7228a12DFF628Ad620820F3b405C8` |
| KommunitasBridge proxy (manual BSC bridge) | `0xf58489b6D88ABAfdEdFDbDd0a2cB843De679d5d8` |
| Bridge implementation (exact match) | `0x70cc499e0e16cef53419f9441ccd5caaa0fa911b` |

Explorer: https://polygonscan.com/address/0x3cD886be588685484528cbF6494729922E4e89c6

## Env vars (names only — never commit values or paste keys into files/commands)

| Env | Purpose |
|---|---|
| `PRIVATE_KEY` | 0x-prefixed 32-byte key, read only by Forge `vm.envUint`; never printed |
| `POLYGON_RPC_URL` or `RPC_URL` | Polygon PoS read/simulation RPC (chain id must be 137) |
| `PRIVATE_RPC_URL` | Broadcast-only private submission RPC (Polygon Private Mempool or bloXroute); public RPC not accepted by `submit.sh --broadcast` |
| `CONFIRM_BROADCAST` | Must be exactly `YES` for live broadcast |
| `ACKNOWLEDGE_NO_GO` | Must be exactly `YES_ILLIQUID_EXIT` (verdict is NO-GO: ~$0.36 net exit) |

## Exact commands

```bash
cd execution-campaign/reports/EX-369-kommunitas-uninit-govsale/broadcast
set -a; . ../../../../.env; set +a          # never echo key values
export RPC_URL="${POLYGON_RPC_URL:?set a Polygon PoS RPC (chain id 137)}"
export PRIVATE_KEY="${PRIVATE_KEY:?set the key in env only}"

# 1) DRY-RUN (default): pinned fork tests + script simulation, no tx/signature
./run.sh --dry-run          # or: ./submit.sh --dry-run

# 2) ONLY WITH EXPLICIT CONFIRMATION — NO-GO economics warning applies:
export PRIVATE_RPC_URL="<private Polygon submission endpoint>"
export CONFIRM_BROADCAST=YES
export ACKNOWLEDGE_NO_GO=YES_ILLIQUID_EXIT
./submit.sh --broadcast
```

Direct Forge equivalents (submit.sh adds the guard checks):

```bash
DRY_RUN=1 forge script script/Drain.s.sol:DrainScript --rpc-url "$RPC_URL" -vv
DRY_RUN=0 CONFIRM_BROADCAST=YES forge script script/Drain.s.sol:DrainScript \
  --rpc-url "$PRIVATE_RPC_URL" --broadcast -vvvv
```

## Expected output (dry-run)

- Fork tests at block 99,932,000: **5/5 PASS** (`fork_drain_test.log`): live state matches owner=0,
  factory=0, KOM balance `3045866564380`; `test_atomic_drain_at_pin` moves full balance to attacker and
  a second init reverts; QuickSwap exits return `7011808269094596286` WPOL, `248704` raw USDC,
  `4046885127132407087` WPOL (Sushi).
- Script logs: `chain_id: 137`, `sale_impl_codehash_ok: true`,
  `sale_impl_KOM_balance_raw: 3045866564380`, `dry_run_caller_KOM_received_raw: 3045866564380`.

## Preflight checks / abort conditions

1. `chain-id` must be 137 (script and `submit.sh` both abort otherwise).
2. Implementation runtime codehash must equal `0x8b50ebca...`; any change aborts.
3. `owner()` and `factory()` must both be `0x0`; if someone has initialized first, **abort** (opportunity closed).
4. KOM balance of implementation must be `>= 3,000,000,000,000` raw (≥30,000 KOM); otherwise abort.
5. Live broadcast additionally requires `CONFIRM_BROADCAST=YES`, `ACKNOWLEDGE_NO_GO=YES_ILLIQUID_EXIT`,
   and a `PRIVATE_RPC_URL` with chain id 137.
6. Atomic constructor reverts the whole tx if any check fails; only gas is at risk.

## Private mempool / ordering / copycats

- **Do not use a public RPC/mempool.** Anyone can call `init()` permissionlessly; a searcher who sees
  calldata/deployment bytecode can submit their own fake-factory attack first and take the KOM.
- **Polygon Private Mempool** (Polygon Labs, 2026): paid tiers/request access; routes tx directly to
  elected producers (https://polygon.technology/blog/polygon-launches-private-mempool-mev-protection-is-now-a-one-line-integration).
- **bloXroute private tx on Polygon:** `method: polygon_private_tx`, endpoint `api.blxrbdn.com`, auth header
  from env (never hardcode; paid prepaid balance). Example (replace placeholders from env):

```bash
# Sign locally via forge/cast, then submit the raw signed tx privately:
curl -X POST https://api.blxrbdn.com/ \
  -H "Authorization: ${BLOXR_AUTH}" -H "Content-Type: application/json" \
  -d "{\"jsonrpc\":\"2.0\",\"id\":1,\"method\":\"polygon_private_tx\",\"params\":{\"transaction\":\"${RAW_TX_NO_0X}\"}}"
```

- The exploit tx is one atomic deployment; once included, copycats cannot interleave. A copycat with a
  faster/earlier inclusion can take the funds, in which case our tx reverts (`already initialized`) and
  loses only gas (~921,190 gas ≈ 0.253 POL ≈ **$0.014** at pin gas price 275 gwei, POL ≈ $0.05387).

## Rollback / exit plan

- If the deployment reverts: no state change, only gas lost (~$0.014).
- After success: 30,458.6656438 KOM sits in the deployer EOA. Permissionless exit is thin:
  QuickSwap KOM→WPOL yields `7.011808269` WPOL (~$0.378 gross; net ≈ **$0.36** after gas). Selling into
  KOM/USDC yields `0.248704` USDC; Sushi yields `4.046885` WPOL (~$0.218). There is **no** permissionless
  route to the $11–17 nominal price.
- Non-permissionless / conditional exits: call `KommunitasBridge(0xf584...).bridge()` to burn Polygon KOM
  and wait for Kommunitas executors to manually `releaseKom` new BSC KOM in 3–4 days (self-service swap
  disabled; onlyExecutor; counterparty risk; even then the only BSC new-KOM pool `0xa8e9...` yields only
  ~$2.37 for this size). CEX (TokoCrypto/MEXC) shows ~$0.00055/KOM nominal (~$16.8) but requires KYC and
  verified deposit support, not permissionless. This is why the verdict is **NO-GO**.
