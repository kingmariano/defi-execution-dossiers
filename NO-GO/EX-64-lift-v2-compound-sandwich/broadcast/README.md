# EX-64 broadcast package — LIFT V2 LaunchHook.compound sandwich (Arc)

> **Verdict: NO-GO (category `no_go`).** The bug is real and still live at pinned Arc
> block 37616682 (2026-12-22T01:04:56Z): `LaunchHook 0xca55...` runtime 22,832 bytes /
> keccak `0x4ab6ea22...` unchanged; BIRDIE pending low/high remain `56,958,626` raw each;
> permissionless `compound` `eth_call` succeeds. Fork reproduction with optimized
> parameters `F=100e6, L=3.72e16, B=2.8239e25, maxQuote=1e12` yields **1,273,341 raw
> USDC = 1.273341 USDC gross**. Net on Arc after first-use helper deployment/gas is
> ~1.216 USDC; net from an ETH treasury after bridge/swap is **~1.05 USDC** — below the
> campaign's $5 threshold, and one-shot (pending effectively drained; 240-block cooldown;
> immediate repeat reverts selector `0x11d1c18c`). **Do not broadcast.**

## Addresses (Arc mainnet, chain ID 5042)

| Role | Address |
|---|---|
| LaunchHook (target, unverified source) | `0xca55CDde6578F6f8113dd339520E13418Abc2acC` |
| LaunchpadFactoryV4 | `0x1ca37B3C40e89aaD48b5ad3352269c2293CFD3DA` |
| Uniswap V4 PoolManager | `0x8366a39CC670B4001A1121B8F6A443A643e40951` |
| Uniswap V4 StateView | `0xF3334192D15450CdD385c8B70e03f9A6bD9E673b` |
| USDC native ERC20 interface (6dp) | `0x3600000000000000000000000000000000000000` |
| BIRDIE token (18dp) | `0x5EEAc08de1E49a049281DA67Eae4b90AeB9D0087` |
| BIRDIE poolId | `0xe27e6335685d6751b6b1819b66b35032e9ae58599136c4bbaa5a226ab16e662b` |
| BIRDIE fee distributor clone | `0x86551549D9B88675551d56DFF171AfEDab36ce75` |
| BIRDIE creator | `0x909bf9a18b8020194d5b4e327e6388b15f1d4a06` |
| LpVaultV4 | `0x4af0b733f722bf0369bfd17f1936163a4ce0f020` |
| FeeDistributor implementation | `0xbe2c9ea1c527cecb066d230dff7d6fc1b28ef24e` |

Explorer: https://explorer.arc.io/address/0xca55CDde6578F6f8113dd339520E13418Abc2acC
Pool token: https://explorer.arc.io/address/0x5EEAc08de1E49a049281DA67Eae4b90AeB9D0087

## Files

- `src/LiftSandwich.sol` — helper `attack(token,frontQuoteIn,liquidityDelta,burnTokenAmount,maxQuote)`,
  `attackWithFunding(...)`, `sweep(token)`; executes front swap, permissionless
  `compound`, back swap atomically.
- `src/MockUSDC.sol` — fork-test-only stand-in for Arc's 0x3600 native-USDC precompile
  (never used for broadcast).
- `test/EX64Fork.t.sol` — pinned live fork simulation + independent negative controls
  (no-compound round trip loses 9.749999 USDC; compound-only gives caller 0).
- `script/EX64Attack.s.sol` — guarded Foundry script reading `PRIVATE_KEY` and
  `RPC_URL`; `DRY_RUN=1` default emits plan only; broadcast deploys helper, approves
  USDC, calls `attackWithFunding`.
- `run.sh` — preflight (chain 5042, hook/factory codehash, exact pending, hook balance,
  compound eth_call eligibility), dry-run default, double confirmation + `ACKNOWLEDGE_NO_GO`
  gates, sender USDC balance check.
- `submit.sh` — wrapper delegating to `run.sh --broadcast`.
- `calldata.txt`, `foundry.toml`.

## Environment variables (names only)

```
RPC_URL                # required Arc mainnet read RPC (chain id 5042)
PRIVATE_KEY            # broadcast only; never dry-run; never commit/paste
BROADCAST_RPC_URL      # optional; defaults to RPC_URL; private/own node preferred
FRONT_QUOTE_IN         # default 100000000 (100 USDC)
LIQUIDITY_DELTA        # default 37200000000000000
BURN_TOKEN_AMOUNT      # default 28239000000000000000000000
MAX_QUOTE              # default 1000000000000
CONFIRM_BROADCAST      # must equal YES_I_UNDERSTAND_EX64
ACKNOWLEDGE_NO_GO      # must equal YES_I_UNDERSTAND_SUB5_USD_ONE_SHOT
SKIP_SIMULATION        # optional 1 -> forge --skip-simulation if local revm rejects 0x3600
DRY_RUN                # script default 1; run.sh sets 0 only on --broadcast
```

No key or key-bearing URL is stored here. Use `set -a; . ./.env; set +a` locally.

## Exact commands

From this `broadcast/` directory:

```bash
# 1. Dry-run (default; no key, no broadcast). Uses pinned fork block 37616682 and
#    MockUSDC model for Arc's 0x3600 precompile.
export RPC_URL="https://rpc.blockdaemon.mainnet.arc.io"   # or your Arc RPC
./run.sh --dry-run

# 2. Broadcast — NOT RECOMMENDED / NO-GO. Requires explicit acknowledgements:
export PRIVATE_KEY="<owner-key-in-env>"
export CONFIRM_BROADCAST="YES_I_UNDERSTAND_EX64"
export ACKNOWLEDGE_NO_GO="YES_I_UNDERSTAND_SUB5_USD_ONE_SHOT"
./run.sh --broadcast
# If local revm rejects Arc's USDC precompile during forge simulation, retry with:
SKIP_SIMULATION=1 ./run.sh --broadcast
```

Expected dry-run output (pinned block 37616682; preflight reads current latest block):
```
EX-64 preflight
  chain_id=5042 latest_block=<N> pinned_check_block=37616682
  hook=0xca55... hash=0x4ab6ea22... factory_hash=0xea66f55...
  BIRDIE_pool=0xe27e... tick=409199 liquidity=1302504264530229671
  pending_low=56958626 pending_high=56958626 hook_usdc=385075048 pm_usdc=<latest>
  gate: compound eth_call SUCCEEDS; cooldown inactive and pending sufficient
  NO-GO: max gross ~1.273 USDC, net from ETH treasury ~1.05 USD (<5 USD), one-shot ...
  mode=DRY_RUN ... Running pinned live-state fork test (MockUSDC model for 0x3600)...
  pinned_tick 409199
  live_optimal_profit_raw 1273341
  negative_roundtrip_profit_raw -9749999
  negative_compound_only_caller_usdc_before 0 / after 0
Ran 4 tests ... 4 passed; 0 failed
DRY-RUN complete. No transaction broadcast.
```

## Preflight checks and abort conditions

1. `RPC_URL` missing or chain id ≠ 5042.
2. Hook keccak ≠ `0x4ab6ea2220eabb882838be7c877e0e9cf53791295c43f68e5c24c8e96fac7ac7`
   (22,832 bytes) or factory keccak ≠
   `0xea66f55fcf33d914e8512a7743b55d37157bf5c90fae6df9b4c18e3890fbddf6`.
3. BIRDIE `pendingOf` low/high no longer exactly `56,958,626` each (re-optimize first),
   or hook USDC balance < `385,075,048`.
4. `compound` eth_call reverts (cooldown active / state changed).
5. Broadcast: `CONFIRM_BROADCAST`/`ACKNOWLEDGE_NO_GO` missing, sender USDC < 101 USDC,
   or `BROADCAST_RPC_URL` chain id wrong.

## Private mempool / MEV route (Arc)

- Arc mainnet is a permissioned Malachite-BFT L1 (~0.5 s blocks) with USDC gas and a
  sequencer/mempool that public nodes do **not** gossip to outsiders; transactions are
  ordered by priority fee. There is no Flashbots Protect/MEV Blocker equivalent; submit
  directly through your own node or a private Arc RPC (`https://rpc.mainnet.arc.io` or
  provider endpoint) with an adequate priority fee. Do not use public shared RPC
  without accepting visibility risk.
- Copycat / front-running analysis: `compound` is permissionless and atomic. The first
  successful transaction drains BIRDIE pending from `113.9` USDC to `<0.33` USDC, so a
  copycat's identical tx either reverts on cooldown (`0x11d1c18c`) or earns near-zero.
  The race is only to be first: a competitor who sees the tx in the private mempool /
  builder stream could replay with a higher priority fee in the same block. Mitigation:
  single atomic tx, direct sequencer submission, modest priority fee, no public gossip;
  residual copycat risk M if any third party/keeper observes pending fee balances.
- Timing: cooldown is per-pool 240 blocks (decompilation); BIRDIE compound eth_call is
  currently eligible. No victim/keeper transaction is required for EX-64.

## Cross-chain funding / repatriation routing (ETH treasury)

- **ETH → Arc USDC:** Across v3 SpokePool Ethereum
  `0x5c7BCd6E7De5423a257D81B442095A1a6ced35C5` → Arc
  `0x9b4A302A548c7e313c2b74C461db7b84d3074A84`. Live 100 USDC quote: fee `0.0142`
  USDC (`0.0142%`), output `99.9858` USDC, fill ~2 s, min deposit `0.500133` USDC, max
  instant `27,292.31` USDC. Fallback: Circle CCTP USDC (Arc domain 26; burn-and-mint
  native USDC, standard no protocol fee ~15 min; fast transfer lower fee/seconds).
  There is no wrapped USDC on Arc.
- **Arc → ETH:** Across Arc→Ethereum 1.2635 USDC quote: fee `0.01444` USDC, output
  `1.24906` USDC, fill ~8 s, min `0.500133` USDC; 100 USDC quote fee `0.024315` USDC,
  output `99.975685`. Then Uniswap V3 mainnet USDC→ETH 0.05% pool
  `0x88e6A0c2dDD26FEEb64F039a2c41296FcB3f5640` (L1 base fee at check ~0.0648 gwei;
  ~156k gas incl. approval ≈ $0.015). Fallback: CCTP Arc domain 26 → Ethereum domain 0
  (standard no fee ~15 min, fast lower fee/seconds) or CEX.
- **Gas token:** Arc native gas token is **USDC** (18 decimals native; ERC20 interface
  `0x3600...0000` 6 decimals, 1 USDC = 1e18 native wei). No separate gas-token
  acquisition; keep ~0.05 USDC on Arc. Gas price read 25 gwei = 0.000000025 USDC/gas;
  helper deployment (1,896,198) + approval (~46k) + attack (362,647) ≈ 2,304,845 gas ≈
  $0.0576; attack alone 362,647 gas ≈ $0.0091. All-in ETH-treasury net ≈ **$1.05**.

## Simulation / fork evidence

- `evidence/live_fork_test.log` — 4 tests pass on Arc fork at block `37616682` with
  MockUSDC model: pinned state; optimized attack 1,273,341 raw; immediate repeat reverts;
  negative no-compound round trip `-9,749,999` raw; compound-only caller gains 0.
- `evidence/optimizer_grids.log` — BIRDIE parameter optimization and CATTAX sibling
  negative grid.
- `evidence/arc_live_reads_pinned.json`, `pinned_block_37616682.json`,
  `siblings_live_pending_275.json`, `bridge_quotes.json`, `calculations.json`.

## Rollback / failure plan

- All three attack legs run inside one `attack` transaction: any revert rolls back
  everything (USDC, BIRDIE, pending unchanged). If the helper deploys and the approval
  succeeds but attack reverts, call `sweep(BIRDIE)` or revoke the approval; 100 USDC
  stays in the sender wallet. Worst-case loss = deployment/approval/attack gas
  (~$0.06) plus bridge fees (~$0.04); 100 USDC working capital is returned or remains
  in the owner-controlled helper and recoverable by `sweep`.
- There is no second loop now: pending is drained to 0.000054 USDC low / 0.320268 USDC
  high, cooldown 240 blocks, and any repeat attempt reverts.
