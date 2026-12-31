# EX-67 — YFDAI legacy `YfDAIstaking` reward-pool drain — guarded broadcast package

**Verdict context: NO-GO (`no_go`).** The legacy `YfDAIstaking` pool at
`0xbeB955A0Af41C6553221DAeC9c9BeB9B7Ec216D9` still holds `3.606510658501163750` YFDAI
and still pays 72% APR rewards from its principal balance, but at live Ethereum block
**26,682,540** (2026-12-22T01:06:35Z, ETH/USD `$1,479.4314`) the entire legacy balance is
worth only **$4.4483 gross** before fees/gas — below the $5 campaign bar. A 61 YFDAI
30-day cycle nets only **$2.4245 gross / $2.313 after gas**, and the route locks capital
for **30.43 days** (or 5.09 years at the ~$4.30 optimum). This package is complete and
guarded for reproducibility; **default mode is DRY-RUN and never broadcasts.**

## What the path does

Ethereum mainnet (chain id 1). Legacy `YfDAIstaking` credits a new stake at 98.5%
(`stakingFeeRate=150`), accrues `pending = staked * 7200 * dt / (365 days * 1e4)` and pays
`claimDivs()` from the contract's unsegregated YFDAI balance. A new depositor therefore
becomes entitled to the legacy 3.6065 YFDAI principal after enough time; `withdraw()`
enforces only a 72-hour cliff and charges 0.5%. No owner/admin call is used. The owner's
`transferAnyERC20Tokens` cannot sweep YFDAI because `getStakingAndDaoAmount()==0`
(`totalClaimedRewards` already exceeds the 7,350 YFDAI cap).

- Stage `enter` (T0): buy exact `EX67_STAKE_YFDAI` (default 61 YFDAI) via Uniswap V2
  Router `swapETHForExactTokens` (WETH→YFDAI), approve, call `deposit(amount)`.
- Stage `exit` (after >72h cliff; ~30.43 days at 61 YFDAI to accrue the full legacy
  balance): `claimDivs()`, `withdraw(depositedTokens(sender))`, approve Router, sell all
  YFDAI via `swapExactTokensForETH` (YFDAI→WETH→ETH).

## Files

- `script/Ex67Yfdai.s.sol` — no-dependency Foundry script with `vm.startBroadcast()`;
  reads `PRIVATE_KEY` only for `--broadcast`; dry-run uses `ATTACKER_ADDRESS` + local
  `vm.deal` (no signing). Stages via `EX67_STAGE=enter|exit`.
- `test/Ex67YfdaiFork.t.sol` — local fork test at block **26,682,540**: live 30-day
  cycle, wait-for-legacy grid, and independent negative controls.
- `run.sh` — preflight + chain-id/codehash checks + dry-run default + confirmation gate.
- `submit.sh` — explicit broadcast wrapper (requires `CONFIRM_BROADCAST=YES_BROADCAST_EX67`).
- `unsigned_tx.json` / `calldata.txt` — unsigned template calldata (placeholder recipient
  `0x000000000000000000000000000000000000bEEF`; dynamic amounts noted).
- `foundry.toml` — solc 0.8.20, no external libs.

## Addresses (Ethereum mainnet, chain ID 1)

| Role | Address | Explorer |
|---|---|---|
| Vulnerable legacy `YfDAIstaking` | `0xbeB955A0Af41C6553221DAeC9c9BeB9B7Ec216D9` | https://etherscan.io/address/0xbeB955A0Af41C6553221DAeC9c9BeB9B7Ec216D9 |
| YFDAI token (18 dec) | `0xf4CD3d3Fda8d7Fd6C5a500203e38640A70Bf9577` | https://etherscan.io/address/0xf4CD3d3Fda8d7Fd6C5a500203e38640A70Bf9577 |
| YFDAI/WETH Uniswap V2 pair | `0x84E34df6F8F85f15D24Ec8e347D32F1184089a14` | https://etherscan.io/address/0x84E34df6F8F85f15D24Ec8e347D32F1184089a14 |
| Uniswap V2 Router | `0x7a250d5630B4cF539739dF2C5dAcb4c659F2488D` | https://etherscan.io/address/0x7a250d5630B4cF539739dF2C5dAcb4c659F2488D |
| WETH | `0xC02aaA39b223FE8D0A0e5C4F27eAD9083C756Cc2` | https://etherscan.io/address/0xC02aaA39b223FE8D0A0e5C4F27eAD9083C756Cc2 |
| Chainlink ETH/USD feed | `0x5f4eC3Df9cbd43714FE2740f5E3616155c5b8419` | https://etherscan.io/address/0x5f4eC3Df9cbd43714FE2740f5E3616155c5b8419 |

Sibling pools (same template, dust): `0x44d771D0C998f524ff39aB6Df64B72bce1d09566`
(0.006695851241187226 YFDAI) and `0x4599cDa238Fb71573fd5A0076C199320e09BCfF0`
(0.032436247557516194 YFDAI). Legacy owner `0xf29b6cfD7019df58267fBcBa3c0915F66bACa08e`
cannot sweep YFDAI (`getStakingAndDaoAmount()=0`).

## Environment variables (names only)

```
RPC_URL              # required full Ethereum mainnet read/preflight RPC (chain id 1)
PRIVATE_KEY          # required ONLY for --broadcast; never store in a file or paste into logs
ATTACKER_ADDRESS     # staker/recipient; required for dry-run; derived from key in broadcast
EX67_STAGE           # enter (default) | exit
EX67_STAKE_YFDAI     # wei; default 61000000000000000000 (61 YFDAI); guard (0, 200e18]
EX67_MIN_ETH_OUT     # wei; default 1
BROADCAST_RPC_URL    # optional; default REDACTED (Flashbots Protect)
CONFIRM_BROADCAST    # must equal YES_BROADCAST_EX67 for --broadcast
FORK_URL             # test-only; run.sh sets it to RPC_URL for --fork-sim (archive required)
```

Secrets: load locally with `set -a; . ./.env; set +a`, then set `RPC_URL` to a full
archive/read RPC (the repo's default `RPC_URL` is method-restricted). No key or
key-bearing URL is stored in this package.

## Exact commands (from this `broadcast/` directory)

```bash
# 1) READ-ONLY PREFLIGHT + DRY-RUN (default; no key needed)
export RPC_URL="<full-ethereum-mainnet-rpc>"
export ATTACKER_ADDRESS="<your-staker-address>"
./run.sh --dry-run --stage enter

# 2) FULL LOCAL FORK SIMULATION at block 26682540 (no signing/broadcast; archive RPC needed)
./run.sh --fork-sim

# 3) STAGE EXIT DRY-RUN after the real enter tx and >72h/lock wait
export ATTACKER_ADDRESS="<your-staker-address>"
./run.sh --dry-run --stage exit

# 4) PRIVATE-MEMPOOL BROADCAST — ENTER (only if you knowingly accept NO-GO economics)
export PRIVATE_KEY="<your-key-in-env>"
export CONFIRM_BROADCAST="YES_BROADCAST_EX67"
export BROADCAST_RPC_URL="REDACTED"   # or https://rpc.mevblocker.io
./run.sh --broadcast --stage enter
# ALT: ./submit.sh --stage enter   (requires CONFIRM_BROADCAST=YES_BROADCAST_EX67)

# 5) PRIVATE-MEMPOOL BROADCAST — EXIT (after >72h cliff; ~30.43d at 61 YFDAI)
./run.sh --broadcast --stage exit
```

### Private mempool / MEV route (mandatory on Ethereum)

- Primary: **Flashbots Protect** RPC `REDACTED` (default
  `BROADCAST_RPC_URL`). Transactions are posted privately to builders and are not
  exposed to the public mempool.
- Alternatives: **MEV Blocker** `https://rpc.mevblocker.io`, **bloXroute** protected
  endpoint, or builder bundles (`eth_sendBundle` to `https://relay.flashbots.net`) for
  atomic enter/exit. Entry and exit are separated by the lock and cannot share a bundle.
- Do **not** submit to a public mempool: the YFDAI/WETH pair is thin and the enter leg
  buys 61 YFDAI; a public pending tx can be sandwiched or copied, and another depositor
  who stakes a larger amount can dilute/claim the 3.6065 YFDAI legacy balance first.
  Existing holders can also claim/withdraw at any time during the lock.

## Expected output (measured)

`./run.sh --dry-run --stage enter` at block ~26,682,650 printed:
```
EX-67 preflight
  chain_id=1 block=...
  old_staking=0xbeB955... balance_YFDAI_wei=3606510658501163750 holders=24 dao_sweep_amount=0
  cliff=259200 stakingFee=150 unstakingFee=50 rewardRate=7200
  pair=0x84E34d... reserves_WETH_wei=3416418866354742324 reserves_YFDAI_wei=4097920695941869335874 eth_usd=147943141913e-8
  live YFDAI marginal price = 0.000833695701 ETH = $1.2334
  legacy ceiling = 3.606511 YFDAI = $4.4483 gross (before fees/gas) -- BELOW $5 at current ETH/USD
  dossier-style 30d cycle (S=61.0000 YFDAI): pending=3.555715 YFDAI, net~0.00163878 ETH = $2.4245 before gas
  days to accrue legacy L at this size = 30.43 days (>24h lock); all-in buy+gas capital ~$76.75
  WARNING: verdict is NO-GO ...
```
Forge simulation then plans 3 transactions (Router swap value `51779227907062900` wei,
YFDAI approve, deposit 61e18) and stops before broadcast.

`./run.sh --fork-sim` (block 26,682,540) PASS output:
- 30-day 61 YFDAI cycle: `pending=3555715068493150684`, `YFDAI_after_withdraw=63340290068493150684`,
  `old_balance_after=50795590008013066`, `profit_wei=1638784890219102` (**0.001638784890219102 ETH**;
  at live ETH $1,479.43 = **$2.4245 gross**, minus conservative 912,106 gas × 0.0823 gwei =
  0.0000751 ETH = $0.1111 → **$2.313 net**).
- Wait-for-legacy grid net ETH before gas (USD at live ETH): 1 YFDAI (1856.1d) 0.0029735 ETH ($4.399);
  5 YFDAI (371.2d) 0.0028874 ($4.272); 10 (185.6d) 0.0027797 ($4.112);
  20 (92.8d) 0.0025643 ($3.794); 30 (61.9d) 0.0023489 ($3.475);
  50 (37.1d) 0.0019180 ($2.838); 61 (30.4d) 0.0016810 ($2.487);
  80 (23.2d) 0.0012715 ($1.881); 100 (18.6d) 0.0008403 ($1.243).
- Negative controls: no-stake roundtrip `-305605350009799` wei; early withdraw (1h) reverts;
  owner sweep reverts (`getStakingAndDaoAmount=0`); 3-day cycle at cliff+1s loses
  `-1020555226258367` wei.

## Preflight checks and abort conditions (`run.sh` / script)

1. `RPC_URL` missing or `cast chain-id != 1`.
2. Runtime codehash mismatch vs pinned values: old staking
   `0x72bbf4bf92ebb4f8a0fab3c0b044a360bbfd457a09a9da72a353461622374c91`, YFDAI
   `0x3148de6a19ab427aca04d337721003c6d1a0f0c4cf68f71f4c932cbcf656a97e`, pair
   `0x5b83bdbcc56b2e630f2807bbadd2b0c21619108066b92a58de081261089e9ce5`.
3. `cliffTime != 259200`, `rewardRate != 7200`, `stakingFeeRate != 150`, or
   `unstakingFeeRate != 50`.
4. `getStakingAndDaoAmount() != 0` (owner could sweep YFDAI).
5. Legacy YFDAI balance == 0 (already drained).
6. Stage `enter`: `EX67_STAKE_YFDAI` outside `(0, 200e18]`, existing stake for
   `ATTACKER_ADDRESS`, or router `getAmountsIn` reverts.
7. Stage `exit`: no `depositedTokens`, `block.timestamp <= stakingTime + 259200`,
   zero pending, or pool balance `< pending + credited`.
8. Broadcast only: `CONFIRM_BROADCAST != YES_BROADCAST_EX67`, missing `PRIVATE_KEY`,
   `ATTACKER_ADDRESS != derived sender`, `BROADCAST_RPC_URL` chain-id != 1, or sender ETH
   balance <= buy cost + 0.01 ETH gas buffer.

## Cross-chain funding / repatriation

Target chain is Ethereum mainnet = treasury chain (chain id 1). **ETH → chain route: none**
(native ETH; 0 bridge fee, instant, no minimum; gas token ETH already treasury). **Chain →
ETH route: none** — proceeds are native ETH after Router `swapExactTokensForETH`; WETH
fallback can be unwrapped via `WETH.withdraw`. If capital starts on another chain, the
fallback is a native rollup bridge or Across/Stargate to Ethereum (not needed and not
priced here; adds fee/time/bridge risk). No CEX/KYC route is required or verified.

## Rollback / failure plan

- `enter` uses 3 sequential txs: if buy lands but approve/deposit fails, you hold 61 YFDAI
  and can approve/deposit later or sell back (loss ≈ 0.6% + slippage, ~`-305605350009799`
  wei for a same-block roundtrip). If deposit lands, do not re-enter with the same
  address unless you accept the old cliff (`stakingTime` is only set on first deposit).
- `exit` is 4 sequential txs: if `claimDivs` lands but `withdraw` fails, pending is
  credited and `lastClaimedTime` resets; retry withdraw/sell. If `withdraw` lands but the
  sell fails, hold YFDAI and sell later with `EX67_MIN_ETH_OUT=1`. If the sell minOut
  reverts, only gas is lost.
- Worst-case loss: principal §61 YFDAI bought for ~$76.6 at live ETH; worst case if YFDAI
  price collapses or pool is drained before sale, up to ~$76.7 + gas. No bridge/funding
  loss; no flashloan fee.
