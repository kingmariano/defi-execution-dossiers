# EX-280 EmitZap stranded-balance sweep — guarded broadcast package (GO)

**Verdict: GO · Category: `executable_within_budget`** — live fork-verified full sweep at PulseChain block 28435178.

## What this does
`EmitZap.zap(poolId)` at `0x61BAc6bad7c863A4C10f85950fAc7Dc2A7C51eEF` passes its entire stranded `token0`/`token1` balances into PulseX `addLiquidity` and credits the resulting LP to `msg.sender` via `EMISSIONS.depositOnBehalfOf`. `EmitSweeper` calls `zap` for every reachable pool, withdraws/removes the LP, sells the captured tokens to WPLS on PulseX V2 (router `0x165C3410fC91EF562C50559f7d2289fEbed552d9`), sweeps the residual WPLS with the zero-fee RHINO/WPLS pool, then unwraps WPLS and refunds all native PLS to its owner.

## Live state / addresses (pin: PulseChain block 28435178, hash `0xa8ffaaef…571f5`, ts 2026-12-30T01:37:45Z)
- EmitZap `0x61BAc6bad7c863A4C10f85950fAc7Dc2A7C51eEF` (code 4,623 B, keccak `0x5497295c…0b3a`)
- EMISSIONS `0x7Cc0a0ca2f9346AceAdd5110cfa15C4FA12f9251` (95 pools, 27 EMIT-paired + 4 WPLS-paired reachable)
- EMIT `0x32fB5663619A657839A80133994E45c5e5cDf427` (5% transfer fee: 1% burn + 4% stake)
- WPLS `0xA1077a294dDE1B09bB078844df40758a5D0f9a27`; router `0x165C3410fC91EF562C50559f7d2289fEbed552d9`
- Scanner/tools: Blockscout `scan.pulsechain.com`; PulseX pairs via router factory `0x29eA7545DEf87022BAdc76323F373EA1e707C523`
- Current stranded WETH at Zap: `14,647,856,750,286,778` wei (0.014647857 WETH); all 32 reachable asset balances live and re-computed dynamically at execution.
- Expected net: **$54.25** after target gas + bridge/funding/repatriation costs (fork pre-bridge net 11,044,245 WPLS ≈ $54.78; broadcast dry-run net 11,043,966.59 PLS ≈ $54.78 before gas/bridge).
- Minimum all-in capital: **≈$27.85** (working capital 5.05M WPLS ≈ $25.05 + 2,000 PLS msg.value + ~33.6k PLS gas ≈ $0.18; official bridge minimum 0.018 ETH ≈ $27.77). Well under the $500 budget.

## Environment variables (names only; never commit values)
- `RPC_URL` — PulseChain (chainId 369) HTTP RPC. For actual broadcast use a private route (see below), never a public mempool RPC.
- `PRIVATE_KEY` — only read when `CONFIRM_BROADCAST=YES`; uses `vm.envUint("PRIVATE_KEY")`; never print/store it.
- `CONFIRM_BROADCAST=YES` — explicit broadcast gate. Without it the script uses dummy key `1`, funds it with `vm.deal`, and only simulates locally.

## Commands
Dry-run (default; no tx sent, no key needed):
```bash
cd execution-campaign/reports/EX-280-emit-emitzap-sweep/broadcast
export RPC_URL="<PulseChain RPC>"
./run.sh
# 8-step local plan + unsigned txs are written to a temp broadcast/ folder; no --broadcast
```
Broadcast (only after confirming live state and funding the sender with >=5.1M PLS + gas):
```bash
export RPC_URL="<private PulseChain RPC / BlockFerret>"
export PRIVATE_KEY="<your key from env/secret manager>"
CONFIRM_BROADCAST=YES ./submit.sh --broadcast
# or CONFIRM_BROADCAST=YES ./run.sh --broadcast
```
Preflight checks in `submit.sh` / script: chainId must be 369; EmitZap code present; Zap WETH balance must be >= 99.5% of pinned 0.014647857 WETH (`14,647,856,750,286,778`); `start()` requires msg.value >= 5.06M PLS and buys >270 EMIT; each capture requires stranded balance >0 and LP >0. Abort and re-verify if any check fails or if owner/config/codehash changed.

Expected dry-run logs (block 28435178):
```
mode: DRY-RUN local script execution; no broadcast
chainid: 369
Zap WETH balance: 14647856750286778
net PLS delta (excl gas): 11043966591127934231731737
```
Dry-run log saved at `../evidence/broadcast_dryrun.log`. Full fork-sequence evidence: `../evidence/emit_fork_sequence.log`.

## Transaction sequence (8 txs; unsigned templates in `unsigned_txs.json`)
1. `CREATE` EmitSweeper (owner = sender; approves router for WPLS/EMIT, Zap for WPLS/EMIT).
2. `start{value: 5,100,000e18}()` — wraps 5.05M PLS to WPLS and buys initial EMIT; rest stays as PLS for zap msg.value.
3. `processWplsPools()` — pools 10 (vPLS/WPLS), 27 (ISLAND/WPLS), 52 (RHINO/WPLS), 81 (IMPLS/WPLS).
4. `processEmitBatch` — 10 pools: 86 WETH, 71 WBTC(from ETH), 31 GEL, 82 PRVX, 49 PCOCK, 40 ACTR, 1 INC, 2 PLSX, 76 HEX, 15 PLSB.
5. `processEmitBatch` — 10 pools: 79 TruFarm, 73 TETRAp, 89 PULSERA, 32 YEP, 46 pTGC, 22 VOX, 53 WBTC(0x2260), 12 DAI, 93 INDIKIN, 30 VETS.
6. `processEmitBatch` — 7 pools: 33 SOLIDX, 29 SURF, 59 VOUCH, 47 UFO(0x4565), 20 DE-DY, 43 YIELD, 64 FARM.
7. `sweepResidualWpls(150,000e18)` — buys RHINO and captures residual Zap WPLS via fee-0 pool 52 (RHINO has ~2% transfer tax; buffer 2.5%).
8. `finalize([])` — sells remaining EMIT to WPLS, unwraps all WPLS to PLS, refunds all PLS to owner.

Each tx is below the 45,000,000 PulseChain gas limit; total measured ~53M gas including deployment. The Solidity source is `src/EmitSweeper.sol`, script `script/Sweep.s.sol`.

## Private mempool / ordering route
- PulseChain has no Flashbots Protect relay (Flashbots supports Ethereum mainnet/testnets only). A MEV-Boost v1.9 fork exists and **BlockFerret** provides a private PulseChain RPC (`https://rpc.blockferret.win`, chainId 369, no API key) that forwards signed txs privately through the Vouch Orderflow Hub to participating builders; reads/simulations normally use public RPCs. Use BlockFerret or your own direct validator/full-node RPC for broadcast; do not submit to the public mempool.
- Fallback: direct submission via a private full node; atomic owner-only `EmitSweeper` batches minimize claim/front-run surface. Copycat risk: anyone can call `zap(poolId)` permissionlessly once the calldata is public; a copycat could drain pools before inclusion. Worst-case if front-run before `start()/batches`: transaction reverts or captures 0; unrecovered balance remains in `EmitSweeper` and owner calls `finalize([])` to recover residual PLS/EMIT (~$3–4 EMIT round-trip spread + gas), not the full 5.1M PLS. If front-run mid-sequence, the failing batch reverts and owner calls `finalize([])` to recover remaining WPLS/EMIT/PLS. Prefer private RPC and execute promptly.

## Rollback / exit plan
- All entry points are `onlyOwner`. There is no admin/upgrade/withdraw backdoor for third parties; owner is the deploying EOA.
- If any batch reverts, state changes in that tx revert; prior captured WPLS/tokens remain in `EmitSweeper`. Call `finalize([])` from owner to sell remaining EMIT, unwrap WPLS, and return all PLS + stray tokens.
- If Zap is front-run/swept before your tx, `start()`/batch still works or reverts on `no stranded token`/`no LP`; call `finalize([])` to recover capital minus EMIT buy/sell spread (~15% of 5.05M PLS ≈ $3.8 worst case) and gas (~$0.17).
- Cross-chain repatriation: swap final PLS/WPLS to bridged WETH `0x02DcdD...` on PulseX, send WETH to PulseChain token mediator `0x4fD0aaa7506f3d9cB8274bdB946Ec42A1b8751Ef`, pay 0.3% + 65 PulseChain-block wait (~11–15 min), claim WETH on Ethereum via `0x1715a3E4A142d8b698131108995174F37aEBA10D`, unwrap to ETH. Funding: send ETH on Ethereum to token mediator `0x1715...` (0% fee, min 0.018 ETH ≈ $27.77, ~65 ETH blocks ≈ 13 min; or PLS mediator `0xe20E...` with WPLS min 50,000 WPLS) and swap bridged WETH to WPLS/PLS on PulseX. Fallback route: PulseSwap/Hyperlane USDC bridge or CEX.
- Explorer links: https://scan.pulsechain.com/address/0x61BAc6bad7c863A4C10f85950fAc7Dc2A7C51eEF ; https://scan.pulsechain.com/address/0x7Cc0a0ca2f9346AceAdd5110cfa15C4FA12f9251 ; https://scan.pulsechain.com/address/0x32fB5663619A657839A80133994E45c5e5cDf427

No keys/secrets are stored in this package. This package is read-only/simulation by default; no broadcast/sign/transfer was performed in preparing it.
