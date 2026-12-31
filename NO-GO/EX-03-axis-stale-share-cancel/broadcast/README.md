# EX-03 Axis — StakedUSDx stale-share `cancelRedeemRequest` (NO-GO package)

**Verdict:** **NO-GO** (`no_go`) — conditional dilution bug confirmed live on deployed Ethereum bytecode at block **26682367** (`2026-12-22T00:31:47Z`), but **not executable now** and **below the $5 floor** even under maximum live-state exploitation.

**Fatal live blockers (details in ../REPORT.md):**
1. Requires a **third-party USDx deposit** while the attacker's redeem request is `PENDING`. `StakedUSDx.deposit(assets,receiver)` pulls USDx from `msg.sender`; no permissionless protocol function can manufacture a third-party deposit. No victim deposit is present at pin.
2. Only **6,044,289.267385138808067674 USDx** exists outside the vault at pin (totalSupply 45,586,357.45 - vault balance 39,542,068.18). Fork sweep with attacker+victim ≤ that live circulating cap peaks at **+3.396076 USDx gross** (attacker 4.0M, victim 2.044M), net ≈ **$3.30** after gas — below $5.
3. Under the **$500** wallet budget the gain at a hypothetical 12M victim is **3.03e-7 USDx** (~$0.0000003), while gas is ~$0.09; break-even capital is ~**$352k**.
4. Reward vesting ends at `periodFinish = 1797947411` (**2026-12-22T13:50:11Z**); unvested at pin is **6,104.945382323734049312 USDx**. After that, distortion goes to zero unless REWARD_MANAGER Safe funds new rewards.
5. A multi-million sUSDx position cannot exit through the Curve sUSDx/USDx pool (3M sUSDx -> 466,805 USDx, pool drained); vault exit requires 7-day cooldown **and** `REDEMPTION_SERVICER_ROLE` Safe servicing, then claim.

## Addresses (Ethereum mainnet, chain id 1)
- USDx proxy: `0xa1fA7777974312f7d801A8880714a218F76233f8` (impl `0x7c4Ba7477F180b0370338F722C3717B3fbFDA1C6`)
- StakedUSDx proxy (sUSDx): `0xEB892628D1E58BC475A6dCB7F5dBC4F591632AA4` (impl `0x1D8191c20c06c5628f1a977bc6D6aFe7dD541cf2`, codehash `0x16a19f75...00766b3`)
- USDxMarket proxy: `0x5aE365Ac83638418c4c30555d32F9A91ccAEf58C`; MarketConfig: `0xce2cF8B00FCb5946F495ebD15ff9F0001E024D46`
- Roles Safe: `0xdeB538917b1C1AE6B81550a6C42A66d818cc6d6D` (3/5); Timelock/ProxyAdmins: `0xd6BB04711E41aa41b9130Ad41eE6884755914c0b` etc.
- Curve sUSDx/USDx pool: `0x1C9A0b9bFF066756c4586CB6711483Cfa9f281eE` (fee 0.01%)
- Curve USDx/USDT pool: `0xE521BA88837B2726E5343ccA91adA6f19F356C45` (fee 0.01%)
- Curve USDT/WBTC/WETH pool: `0x80466c64868E1ab14a1Ddf27A676C3fcBE638Fe5`
- Explorer: https://etherscan.io/address/0xEB892628D1E58BC475A6dCB7F5dBC4F591632AA4

## Files
- `foundry.toml` — solc 0.8.24, via_ir, forge-std remapping.
- `test/AxisForkVerification.t.sol` — 12 fork tests at pinned block 26682367 (live state, exploit, timing, size sweeps, negative controls).
- `src/AxisStaleShareAttack.s.sol` — guarded Foundry script, `MODE=open` (approve+deposit+requestRedeem) or `MODE=cancel` (guarded cancel with `MIN_PROFIT_USDX`), reads `PRIVATE_KEY`, `RPC_URL` via CLI, env vars only.
- `run.sh` — default `--dry-run` preflight + fork tests; `--broadcast` requires `MODE_ENV`, `CONFIRM_BROADCAST=YES`, `CONFIRM_NO_GO_OVERRIDE=YES` + interactive BROADCAST.
- `submit.sh` — private-mempool wrapper (Flashbots Protect default / MEV Blocker), guarded; same override gates.
- `unsigned_tx.json` — unsigned example calldata sequence (approve, deposit, requestRedeem, cancelRedeemRequest) using a placeholder EOA; no keys/signatures.
- `lib/forge-std/` — vendored forge-std (not listed as authored file).

## Env (names only; never commit values)
```
RPC_URL=<standard/archive Ethereum RPC with eth_call for reads and dry-run>
PRIVATE_KEY=<EOA key, only for --broadcast/submit.sh; never in file/command line>
MODE_ENV=open|cancel            # for broadcast
ATTACK_USDX=<uint256 wei>       # MODE=open, e.g. 500000000000000000000 for 500 USDx (dust result)
REQUEST_ID=<uint256>            # MODE=cancel
MIN_PROFIT_USDX=<uint256 wei>   # optional guard for MODE=cancel (default 0)
PRIVATE_RPC_URL=REDACTED   # submit.sh only
CONFIRM_BROADCAST=YES
CONFIRM_NO_GO_OVERRIDE=YES
PIN_BLOCK=26682367              # dry-run fork pin
```

## Exact commands
```bash
cd execution-campaign/reports/EX-03-axis-stale-share-cancel/broadcast
export RPC_URL="<your Ethereum archive/standard RPC URL>"   # env only, never write key-bearing URL to files
./run.sh --dry-run
# expected: preflight prints chain_id=1, codehash OK, vault state, rewardState, controls,
# then 12/12 test pass log; fork numbers: 3M/12M = +9.468765672183389069 USDx;
# 500 USDx/12M = +3.031348e-7 USDx; circulating-cap best (4M/2.044M) = +3.396076106412463442 USDx.

# NO-GO: do NOT broadcast. If you deliberately override.
export PRIVATE_KEY="<your EOA private key, env only>"
MODE_ENV=open ATTACK_USDX=500000000000000000000 CONFIRM_BROADCAST=YES CONFIRM_NO_GO_OVERRIDE=YES ./run.sh --broadcast
MODE_ENV=cancel REQUEST_ID=435 MIN_PROFIT_USDX=5000000000000000000 CONFIRM_BROADCAST=YES CONFIRM_NO_GO_OVERRIDE=YES ./submit.sh
```

## Preflight / abort conditions
- chain id == 1; head timestamp age ≤ 600 s (stale RPC abort)
- StakedUSDx implementation codehash == `0x16a19f7582c45b67e1f16271cff626ba183e4c14c8f21ccb8698d649e00766b3`
- `depositPaused == false`, `USDx.paused == false`, `REDEMPTION_SERVICER`/admin roles unchanged
- script aborts on wrong chain, non-open request, wrong controller/owner, `assetsReserved`/shares zero, or `convertToAssets(shares) < assetsReserved + MIN_PROFIT_USDX`
- `--dry-run` also checks pinned fork state (exact supply 33,481,305.018939659982118937, rate 1.063809244518837902, unvested 6,104.945382323734049312)
- live preflight warns once `periodFinish <= head timestamp` (no active vesting -> exploit distortion 0)

## Expected output (pin 26682367)
- `run.sh --dry-run` exits 0 with 12 tests passed (see `../evidence/fork_verify.log`).
- Live preflight at capture: `totalSupply=33481305018939659982118937`, `totalAssets=35617721797702975429620217`, `pendingRedeemAssets=2490701421066271195649904`, `claimableRedeemAssets=1427540018442203407306355`, `exchangeRate=1063809244518837902`, `unvestedRewards=6104945382323734049312`, `periodFinish=1797947411`.

## Funding / repatriation (ETH treasury)
- **ETH → Ethereum:** no bridge; Ethereum mainnet is treasury chain. Gas token is ETH already held; no token acquisition or bridge. Minimum capital for a positive-net attempt at pin is ~**$352k** (break-even vs ~$0.085 gas), far above the $500 budget; under $500 the conditional gain is ~1.5e-7 USDx and net is negative after gas.
- **Ethereum → ETH:** no bridge. For small size, swap sUSDx → USDx via Curve `0x1C9A...` (0.01% fee, balances 430,388 sUSDx / 466,964 USDx), then USDx → USDT via Curve `0xE521...` (0.01% fee), then USDT → WETH/ETH via Curve `0x80466...` (fee ~0.138%, 500 USDT -> 0.333899 WETH at pin). For large size (millions), Curve sUSDx pool drains: 1,000,000 sUSDx -> 466,350.8 USDx; 3,000,000 sUSDx -> 466,805.3 USDx; instead requestRedeem -> wait 7 days (`cooldown=604800`) -> `REDEMPTION_SERVICER` Safe services -> `claim`/`redeem` for USDx at 1:1, then Curve USDx→USDT→WETH; this is role/liveness-dependent and >24h.
- **Fallback:** hold sUSDx/Pendle PT if not redeeming; no permissionless instant exit at size. Worst-case small loss is gas (~$0.09) if request is cancelled; large capital locked 7 days and servicer timing risk.

## Private mempool / front-running
- **Route:** Ethereum mainnet supports Flashbots Protect (`REDACTED`), MEV Blocker (`https://rpc.mevblocker.io`), bloXroute, Merkle, Titan. Use `submit.sh` (default Flashbots Protect) or `forge script ... --rpc-url "$PRIVATE_RPC_URL" --broadcast --skip-simulation -vvvv`. Submit open/request and cancel via private RPC to avoid public-mempool copycats; for a sandwich of a victim deposit, bundle request + cancel around the victim tx only if you can identify it in mempool (not possible without victim flow).
- **Copycat:** any searcher seeing the attacker's pending request could replicate with their own USDx, and can copy the cancel; because profit is dust/below $5 and capital huge, copycat incentive is low but private submission is still required. Atomicity: open and cancel are separate txs; if cancel is front-run by servicing after 7 days, attacker can only claim via serviced request instead of stale cancel (no profit).

## Exit / rollback plan
- After `MODE=open`, if no victim deposit appears before `periodFinish` (or within the 7-day pending window before service), call `MODE=cancel` immediately to return shares; you keep sUSDx and can exit small size via Curve or wait 7d+service for USDx. There is no loss of principal besides gas, but rewards accrue to shares.
- If `cancel` lands but you need USDx: `requestRedeem(all shares)` then wait cooldown 604800s; service is performed by Safe `0xdeB538...` (`serviceRedemptions`/`serviceRedeemRequest`; only role), then `redeem(maxRedeem(controller),receiver,controller)` or `withdraw(maxWithdraw,receiver,controller)`.
