# EX-63 broadcast package — Quantum Pools Base Aero/Slipstream keeper sandwich

> **Verdict: NO-GO (category `no_go`).** The spot-based range-placement bug is still
> present in deployed bytecode (keccak `0x03851f6b...`, 24,416 bytes), and the historical
> fork at Base block 71273410 reproduces the sandwich (`+18,647` raw cbBTC = `0.00018647`
> cbBTC ≈ **$8.37 gross** at BTC $44,878.75; control without keeper `-14,504` raw).
> **At live pinned block 73555606** (2026-12-22T01:04:56Z) the only active position
> `8476370` is **IN RANGE**: tick `-60382` vs range `[-60900, -59900)`,
> `outOfRangeSince == 0`. `executeKeeperAction(..., 1, ...)` from an authorized keeper
> reverts `NotOutOfRange()` (`0x1342aee9`), action 2 reverts `NotTracking()`
> (`0xc8509791`), and an attacker call reverts `NotKeeper()` (`0xf512b278`). Live
> executable profit now is **$0**. Even if a future trigger occurs, flash-loan net is
> only ~$4.60 and an own-capital route needs ~$7,405 (> $500 budget). **Do not broadcast.**

## Addresses (Base mainnet, chain ID 8453)

| Role | Address |
|---|---|
| Target vault (QuantumVaultV2 + GaugeModule, Aero/Slipstream) | `0xeBdfa133432bC0321ed1073Fe776F4701956E0e7` |
| Slipstream pool (EURC / cbBTC) | `0xCc8C6092fB6Aeddad8D55B95655A91c6c4CDC90C` |
| EURC (token0, 6dp) | `0x60a3E35Cc302bFA44Cb288Bc5a4F316Fdb1adb42` |
| cbBTC (token1, 8dp) | `0xcbB7C0000aB88B473b1f5aFd9ef808440eed33Bf` |
| NonfungiblePositionManager (Slipstream) | `0x4857DB576eE0e45F10525eC59527BfD10beeC60b` |
| Authorized keepers | `0x9606c0315c55bF94Df0fd48419323c2FC45bd24F`, `0xe57422bD9f16354D59d27270635a6C775D14C7e4` |
| Gauge (AERO rewards) | `0x8808ACeF598Dd44905B5Cc34f068804b2FA7660d` |
| Owner Timelock / Treasury Safe | `0xE0db1d799dB2FF5aC539B95C3299c8AF060B4088` / `0x00B3DCd95dDb5D1454dcbbfA6805e17f82244Ac1` |
| Active tokenId at pin | `8476370` (range `[-60900, -59900)`, liquidity `360,886,618`, strategy width `1000`, delay `18000`, `autoSnuggle=true`, `autoCompound=true`, feeMode `2/SPLIT`, compoundBps `5000`, `armed=false`, `outOfRangeSince=0`) |
| Historical PoC tokenId / keeper tx | `8410768` / tx `0xe3a9dd59e87f26a19349955f70ef535b29ef496b9b9bd23eabefc714dcc07125` block `71273411` |

Explorer: https://basescan.org/address/0xeBdfa133432bC0321ed1073Fe776F4701956E0e7
Pool: https://basescan.org/address/0xCc8C6092fB6Aeddad8D55B95655A91c6c4CDC90C

## Files

- `src/AeroSandwich.sol` — helper: `frontRunWithFunding(cbIn,minEurcOut)`,
  `backRun(minCbOut)`, `sweep(token)`; owner-only; uses Slipstream swap callback.
- `script/EX63Sandwich.s.sol` — Foundry script reading `PRIVATE_KEY`, `RPC_URL`,
  `STEP_CODE` (`1` deploy, `2` front, `3` back, `4` sweep), `HELPER_ADDRESS`,
  `CBBTC_IN`, `MIN_OUT`, `DRY_RUN` (default `1`); `vm.startBroadcast(pk)` only when
  `DRY_RUN=0`.
- `test/EX63LiveState.t.sol` — pinned live fork test: verifies code hash, in-range
  position, keeper action 1/2 reverts, attacker revert.
- `run.sh` — preflight (chain 8453, codehash, position/tick/strategy, live keeper
  action-2 eth_call gate), dry-run default, broadcast double gate + eligibility abort.
- `submit.sh` — wrapper delegating to `run.sh --broadcast`.
- `calldata.txt`, `foundry.toml` — helper calldata and compiler config.

## Environment variables (names only)

```
RPC_URL              # required Base mainnet read RPC (chain id 8453)
PRIVATE_KEY          # broadcast only; never dry-run; never commit/paste
BROADCAST_RPC_URL    # optional; defaults to RPC_URL; private Base RPC preferred
STEP_CODE            # 1 deploy | 2 front | 3 back | 4 sweep (broadcast only)
HELPER_ADDRESS       # deployed AeroSandwich address for steps 2-4
CBBTC_IN             # default 16500000 raw (0.165 cbBTC) for front leg
MIN_OUT              # slippage floor (raw EURC for front, raw cbBTC for back)
CONFIRM_BROADCAST    # must equal YES_I_UNDERSTAND_EX63
ACKNOWLEDGE_NO_GO    # must equal YES_I_UNDERSTAND_CONDITIONAL_KEEPER_TRIGGER
DRY_RUN              # script default 1; run.sh sets 0 for broadcast
```

No key or key-bearing URL is stored here. Use `set -a; . ./.env; set +a` locally.

## Exact commands

From this `broadcast/` directory:

```bash
# 1. Dry-run (default; no key, no broadcast)
export RPC_URL="https://mainnet.base.org"      # or a private Base RPC
./run.sh --dry-run

# 2. Broadcast is ABORTED by design while the live trigger is ineligible.
#    If a future state makes keeper action 2 eth_call succeed and you still accept
#    the external keeper/ordering risk (NOT RECOMMENDED):
export PRIVATE_KEY="<owner-key-in-env>"
export CONFIRM_BROADCAST="YES_I_UNDERSTAND_EX63"
export ACKNOWLEDGE_NO_GO="YES_I_UNDERSTAND_CONDITIONAL_KEEPER_TRIGGER"
STEP_CODE=1 ./run.sh --broadcast     # deploy helper
STEP_CODE=2 HELPER_ADDRESS=0x... CBBTC_IN=16500000 MIN_OUT=0 ./run.sh --broadcast
# ... keeper action 2 must land between front and back in the same/adjacent block ...
STEP_CODE=3 HELPER_ADDRESS=0x... MIN_OUT=0 ./run.sh --broadcast
```

Expected dry-run output (pinned fork at 73555606; latest preflight tick may move):
```
EX-63 preflight
  chain_id=8453 latest_block=<N> pinned_check_block=73555606
  vault=0xeBdfa... codehash=0x03851f6b... paused=false active_positions=1
  position_8476370_tick=-60382 range=[-60900,-59900) strategy_width=1000 delay=18000 outOfRangeSince=0
  gate: keeper action 2 eth_call REVERTS: Error: execution reverted: NotTracking
  NO-GO: live position is in range; no permissionless keeper action; re-check before any future attempt.
Ran 4 tests ... 4 passed; 0 failed
DRY-RUN complete. No transaction broadcast; broadcast aborts while gate is ineligible.
```

## Preflight checks and abort conditions

1. `RPC_URL` missing or chain id ≠ 8453.
2. Vault runtime keccak ≠ `0x03851f6b526438d055ca62fbddfb4b772d3af40800fec14fe795635b5d038a9c`
   or size ≠ 24,416 bytes; vault paused; active position count ≠ 1 or token list ≠
   `[8476370]`.
3. Position 8476370 not in `[-60900, -59900)`; `outOfRangeSince != 0`; pool tick moved
   or strategy changed.
4. Broadcast: `CONFIRM_BROADCAST`/`ACKNOWLEDGE_NO_GO` missing, or keeper action-2
   `eth_call` from `0x9606...` does not succeed (current live state fails this gate).
5. Any revert or unexpected tick/balance in dry-run.

## Private mempool / MEV route (Base)

- Base is an OP Stack L2 with a centralized sequencer and **no public pending-tx
  mempool** (sequencer-private queue). Ethereum Flashbots Protect / MEV Blocker do not
  provide a documented Base endpoint. Use a private Base RPC/own node forwarding
  directly to the sequencer (e.g. `https://base.merkle.io`; verify before use) or a
  builder/sequencer bundle if available. Do not submit to a public shared RPC.
- Ordering requirement: the front swap must be ordered immediately before an
  authorized keeper's `executeKeeperAction(tokenId, 2, rp)` and the back swap immediately
  after (same or adjacent block). Because the keeper transaction is not under attacker
  control and currently cannot execute (`outOfRangeSince=0`, in-range), the trigger
  cannot be manufactured. If keeper orderflow is private/out-of-band, the practical
  attack window may not exist.
- Copycat: any observer who sees the front swap/keeper tx could race the back-run or
  front-run earlier, splitting/bidding away profit; on Base without public mempool the
  main risk is sequencer/builder visibility. Profit is tiny (~$8.37 gross) and capital
  conversion cost on $7.4k dominates.

## Cross-chain funding / repatriation routing (ETH treasury)

- **ETH → Base:** Across v3 SpokePool Ethereum `0x5c7BCd6E7De5423a257D81B442095A1a6ced35C5`
  → Base `0x09aea4b2242abC8bb4BB78D537A67a245A7bEC64`. Live 0.01 ETH quote: fee
  `2,864,538,737,573 wei` (`0.02865%`), output `0.009997135461262427 ETH`, fill ~2 s,
  min deposit `0.000337730585557289 ETH` (~$0.50). Fallback: canonical Base
  `L1StandardBridge 0x3154Cf16ccdb4C6d922629664174b904d80F2C35` →
  `L2StandardBridge 0x4200000000000000000000000000000000000010` (~minutes, L1 gas);
  withdrawal is a 7-day challenge via `OptimismPortal 0x49048044D57e1C92A77f79988d21Fa8fAF74E97e`.
- **Base → ETH (profit):** sell cbBTC→USDC on Base Uniswap V3 0.05% pool
  `0xfBB6Eed8e7aa03B138556eeDaF5D271A5E1e43ef` (QuoterV2 `0x3d4e44Eb1374240CE5F1B871ab261CD16335B76a`:
  18,647 raw cbBTC → `8,351,792` raw USDC = 8.351792 USDC); Across Base→Ethereum USDC
  quote 8.37 USDC → `8,354,849` raw USDC, fee 0.015151 USDC, fill ~7 s, min 0.500109
  USDC; then Uniswap V3 mainnet USDC→ETH 0.05% `0x88e6A0c2dDD26FEEb64F039a2c41296FcB3f5640`.
  Fallback: CCTP / canonical bridge 7-day / CEX.
- **Gas token:** Base gas is ETH; funded via the same bridge. Base base fee at pin =
  5,000,000 wei (0.005 gwei), gas price read 6,000,000 wei (0.006 gwei); ~3.23M gas ≈
  $0.029 at ETH $1,480.36.
- **Capital acquisition of cbBTC:** Uniswap V3 cbBTC/USDC 0.05% pool has 70.96 cbBTC /
  $1.36M USDC; 0.165 cbBTC sells for 7,388.59 USDC (fee+impact). Round-tripping ~$7.4k
  principal through cbBTC loses ~$11.1+ (0.165 cbBTC sells for 7,388.59 USDC; 7,470 USDC buys 0.1665669 cbBTC), exceeding the $8.37 gross profit; flash loan
  is the only capital-light route (Aave V3 Base cbBTC reserve 3,351.32 cbBTC, 5 bps
  premium = $3.70; Uniswap V3 pool flash 0.05%; Slipstream pool has no flash; Balancer
  Vault 0.017 cbBTC insufficient). Net flash after fee/gas/exit ≈ $4.60 (conditional).

## Simulation / fork evidence

- `evidence/historical_fork_reproduction.log` — rerun of wave_13
  `SandwichAero.t.sol` at Base block `71273410` (all 5 tests pass; 0.165 cbBTC profit
  18,647 raw; no-keeper control -14,504 raw).
- `evidence/live_state_fork_test.log` / `calldata` — pinned block `73555606` live state
  test (4 pass: codehash/in-range/action-2 NotTracking/action-1 NotOutOfRange/attacker
  NotKeeper).
- `evidence/base_live_reads_pinned.json`, `pinned_block_73555606.json`,
  `siblings_live_quantum_pools.json`, `bridge_quotes.json`, `calculations.json`.

## Rollback / failure plan

- This package has **no atomic keeper transaction**. If the front leg lands but the
  keeper does not rebalance (or the delay/ordering fails), the helper holds EURC;
  call `sweep(EURC)` or sell via `backRun` after the keeper, accepting the control
  round-trip loss (~$6.4 on 0.16 cbBTC). Worst-case loss if front leg executes and no
  keeper action: ~0.16 cbBTC (~$7,180) exposed to EURC price/slippage, plus gas/bridge;
  with flash loan, the atomic flash requires all calls within one tx—impossible across
  a separate keeper tx, so flash cannot be used for non-atomic ordering unless bundled.
- Broadcast is blocked now (position in range; action 2 reverts `NotTracking`).
