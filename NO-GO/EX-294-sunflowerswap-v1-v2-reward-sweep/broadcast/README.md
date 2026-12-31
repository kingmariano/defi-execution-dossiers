# EX-294 SunflowerSwap V1→V2 reward sweep — guarded broadcast package (Ethereum mainnet)

**Verdict: NO-GO (`no_go`).** The V1→V2 reward-debt bypass is live and fork-proven at
block `26739863`, but the stream is already being harvested by at least two live automatic
sweepers (`0xf3939465534656AddDdC0332B7AC9cA3A166527f` and
`0xd3cbdc13da47743f9f262da9deb4dfac82ec20e5`). At the pin the V2 MasterChef SFR
balance is **0**; only **0.015199 SFR (~$0.016)** has accrued since the last update 18
blocks earlier, while a full-cycle sweep costs **~$0.042** in gas — net **−$0.027** now.
Do not broadcast blindly. This package exists so the path is reproducible and auditable.

## Pinned state

- Chain: **Ethereum mainnet**, chain ID **1**
- Pinned block: **26739863** (`0xe2198a0b161e90cfb7c7d309ae4c2041a377bc1b1001481106ca9fd2e5618b21`, 2026-12-30T01:32:59Z)
- Live code hashes: V2 `SunflowerMainV2` 8322 B `0xff8843fb…6edeb7`; V1 `SunflowerMain` 8432 B `0x9cada23f…d6de0a`; SFR 6887 B `0xbc259955…61dac`; PCC 7476 B `0x091ee041…ec922c` (all unchanged vs dossier).
- State: `SFR.balanceOf(V2)=0`; `poolInfo(3).lastRewardBlock=26739845`; `poolInfo(3).accSunflowerPerShare=1399947779`; `poolInfo(3).allocPoint=2000`, `lock=true`; `SFR.totalSupply=36374364290907579575122`; `halfPeriod=10000e18`; `getBlockRewardNow()=1953000000000000` (0.001953 SFR/block); active alloc 12,250 / 25,500.
- Live bot evidence (3000 blocks / 10.09 h): 28 sweeps by 2 recipients, 2.68828 SFR swept ($2.845 gross) vs $2.690 measured gas → combined net **$0.155**; gaps 41–513 blocks (median 88, last 10 gaps 41–108).

## Addresses (Ethereum mainnet, chain ID 1)

| Role | Address |
|---|---|
| V2 MasterChef (`SunflowerMainV2`) | `0x8E678b655A6b6e7f31747557a6a90A529B67A990` |
| V1 MasterChef (`SunflowerMain`) | `0x85FfB40D73759E7268C1ddE27E02AdC53BeE6873` |
| V2 reward token SFR | `0x8ab98C28295Ea3BD2DB6aC8b3CA57A625C054BD1` |
| V1 reward token SFR_V1 (no liquidity) | `0xe05eA68a9F757c72aCDCBAf061a2206ba9A63F0b` |
| PCC token (`0xed6b…`) | `0xed6b0dC3AA8dE5908aB857a70Cb2Ff657d9b6C5d` |
| V2 router | `0xB9Ae860bAf9D2708F616c226A13303C5abA5c513` |
| SFR/WETH pair | `0x28f72434D130029254Fd04d772077d3bF08C032A` (28,845.19 SFR / 19.8309 WETH) |
| PCC/WETH pair | `0xB8c8a742D62f0A8b39F3F0c9E61C6C1f6b9A552B` (2,299,942.48 PCC / 4.8827 WETH) |

## Env vars (names only — never commit values)

| Env | Purpose |
|---|---|
| `PRIVATE_KEY` | 0x-prefixed hex key of sender (read by Forge `vm.envUint`; never printed by scripts) |
| `RPC_URL` | Ethereum mainnet RPC for reads/simulation (`cast chain-id` must be 1) |
| `PRIVATE_RPC_URL` | Private-mempool RPC used only for `--broadcast` (Flashbots Protect `REDACTED` or MEV Blocker `https://rpc.mevblocker.io`) |
| `SWEEP_ETH` | ETH passed to the atomic sweep, default `250000000000000` wei (0.00025 ETH); guarded range (0, 0.01 ETH] |
| `MIN_ETH_BACK` | Slippage floor for ETH returned by swap exits, default 99% of `SWEEP_ETH` (`247500000000000`) |
| `CONFIRM_BROADCAST` | Must be exactly `YES` for `./submit.sh --broadcast` |

## Exact commands

```bash
cd execution-campaign/reports/EX-294-sunflowerswap-v1-v2-reward-sweep/broadcast
set -a; . ../../../../.env; set +a
export RPC_URL="${RPC_URL:?set mainnet RPC URL}"   # must be chain id 1
export PRIVATE_KEY="${PRIVATE_KEY:?set sender key in env only}"
export SWEEP_ETH=250000000000000
export MIN_ETH_BACK=247500000000000

# 1) Dry-run / simulation (default; no transaction broadcast):
./submit.sh --dry-run
# or: ./run.sh

# 2) Live broadcast only after reviewing the NO-GO evidence:
export PRIVATE_RPC_URL=REDACTED     # or https://rpc.mevblocker.io
export CONFIRM_BROADCAST=YES
./submit.sh --broadcast
```

`submit.sh` never echoes `PRIVATE_KEY` and aborts unless chain id is 1 and the live V2/V1
preflight passes.

## What the script does

1. Deploys `src/SunflowerSweeper.sol` (self-contained, atomic, no token custody after the call).
2. Calls `run(minEthBack)` with `SWEEP_ETH`: swaps ETH→PCC on the V2 router, deposits PCC into V1 pool 3 (`getAmountV1` becomes non-zero), calls `V2.massUpdatePools()`, `V2.emergencyWithdraw(3)` (resets V2 `rewardDebt` to 0), `V2.deposit(3, 0)` (sweeps the entire V2 SFR balance), withdraws V1 PCC, sells PCC→ETH and SFR→ETH, requires returned ETH ≥ `MIN_ETH_BACK`, and returns all ETH to sender.
3. `unsigned_txs.json` contains the unsigned CREATE bytecode + call calldata template for auditability. No signature is stored.

## Preflight checks and abort conditions

- `cast chain-id` == `1` for `RPC_URL` (and for `PRIVATE_RPC_URL` in broadcast mode).
- `V2.code` and `V1.code` exist; `V2.poolLength()==9`.
- In `SunflowerSweeper.run`: V2 pool 3 `lpToken==PCC`, `allocPoint==2000`, `lock==true`; sweeper has zero prior V1 stake; `getAmountV1(sweeper)==pccAmt`; `sfrSwept>0`; `ethBack>=minEthBack`.
- Script also requires `PRIVATE_KEY`, `RPC_URL`, `SWEEP_ETH` in guarded range, and `MIN_ETH_BACK` set as intended.
- If another bot sweeps between simulation and inclusion, `V2.deposit(3,0)` transfers 0 SFR and the helper reverts on `"no SFR swept"`; no partial funds are left in the helper because the whole deployment+call reverts (or caller can ignore deployed empty helper).

## Expected output / fork evidence

At pin `26739863` (fresh fork test `evidence/fork_test_eth_26739863.log`, 5/5 PASS):
- `mc_minted_this_tx = 15198935294117643` wei SFR (0.0151989 SFR)
- `sfr_swept = 15198935294117643`
- `eth_spent = 0.00025 ETH`; `pcc_bought = 117.4001 PCC`; `eth_from_pcc=0.0002485023 ETH`; `eth_from_sfr=0.0000104178 ETH`; `gross_eth_delta = +0.0000089202 ETH` (~+$0.0137 before gas)
- Real all-in net at pin: **−$0.0266** after full-cycle gas ~$0.0424 (525,331 gas at 0.04747 gwei base + 0.005 gwei tip = 0.05247 gwei; ETH $1539.58).
- 60-block elapsed costs gross 0.065862 SFR ≈ $0.0695 → net ~$0.0261; 100-block elapsed gross 0.099637 SFR ≈ $0.1051 → net ~$0.0613. Live bots reset `lastRewardBlock` every 41–125 blocks, so these intervals are normally captured by them.

## Explorer links

- V2 MasterChef: https://etherscan.io/address/0x8E678b655A6b6e7f31747557a6a90A529B67A990
- V1 MasterChef: https://etherscan.io/address/0x85FfB40D73759E7268C1ddE27E02AdC53BeE6873
- SFR token: https://etherscan.io/address/0x8ab98C28295Ea3BD2DB6aC8b3CA57A625C054BD1
- PCC token: https://etherscan.io/address/0xed6b0dC3AA8dE5908aB857a70Cb2Ff657d9b6C5d

## Private mempool / ordering / copycats

- **Route:** Flashbots Protect RPC `REDACTED` (`forge script ... --rpc-url "$PRIVATE_RPC_URL" --broadcast`) or MEV Blocker `https://rpc.mevblocker.io`.
- **Copycat/front-run risk is severe:** the exact same sweep is already automated by two bots that call `massUpdatePools → emergencyWithdraw(3) → deposit(3,0)` every ~41–125 blocks (average 525k gas, zero priority fee, paying base fee only). Any public-mempool tx would be seen and front-run; even private bundles can be beaten in the next block because the bots monitor state continuously.
- `emergencyWithdraw(3)` leaves positions untouched (V2 user.amount=0, V1 stake recovered) and reverts if a competitor resets `lastRewardBlock` first and MC balance becomes zero; no funds are transferred to the helper before the sweep succeeds.

## Rollback / exit plan

- The helper holds no funds between transactions. If the call reverts, the deployment tx only cost gas and the wallet keeps its ETH; no approvals beyond the helper call are needed.
- If the sweep succeeds but you want out of residual dust SFR/PCC, the helper already sells 100% of swept SFR and recovered PCC in the same call and returns all ETH to the sender. No residual token position remains.
- Do not retry in a loop: at live bot cadence each attempt costs ~$0.04 gas for ≤$0.09 gross and the expected value is negative.
