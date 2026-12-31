# EX-430 — UnusDao (BSC) broadcast package

**Status: GO / `maturity_gated`. Default mode is DRY-RUN (no key needed).**
Never place a private key in any file or shell history; this package reads `PRIVATE_KEY` from
environment only and never prints it. The author did not sign, broadcast, approve or transfer
anything.

## Chain / target

- Chain: BSC mainnet, chain id **56**, live fresh pin block **142,463,071**
  (hash `0xede4c646c020d2914673bf00865745a8b54c44df9609df49455fa0e496430f81`,
  `2026-12-31T00:24:00Z`), gas price 50,000,000 wei (0.05 gwei), block gasLimit 80,000,000.
- UDO `0xB91Ec4F9D7D12A1aC145A7Ae3b78AFb45856C9c8` (9 decimals);
  sUDO `0x76D91700CE49968DC314a23287343Ed9A0571eD0`;
  Staking proxy `0xC34AF465Aac5928afec7e3642BD8Ca7873a7F2b2`;
  Distributor proxy `0x9788E7Cbd9Ae8138D0EEE170ecBb67B09dcb0573`;
  Treasury proxy `0x01CDdb5C0986B8521F93A9A5C6d84D6994a82742`
  (EIP-1967 impl `0x55A615bc01Cf6BE93db8879fcC1d77953EdF5b35`, missing `excessReserves` check);
  BUSD `0xe9e7CEA3DedcA5984780Bafc599bD69ADd087D56`.
- Flash-swap pairs: Biswap UDO/BUSD `0x1f9e3432a89E53dA95AC85c76CCb129841166e69`
  (124,435.928772493 UDO / 12.891673414670088427 BUSD; fee 0.2%, `swapFee()=2`);
  Pancake V2 UDO/BUSD `0x364952dC20b5720b7fd3e73141cF6A85d9af8643`
  (4,632.107743516 UDO / 0.536739577744353379 BUSD; fee 0.25%).
- BSCScan: https://bscscan.com/address/0x01CDdb5C0986B8521F93A9A5C6d84D6994a82742 ;
  https://bscscan.com/address/0x9788E7Cbd9Ae8138D0EEE170ecBb67B09dcb0573 ;
  https://bscscan.com/address/0x1f9e3432a89E53dA95AC85c76CCb129841166e69

## What the package does

1. Preflight (in `ExploitScript`): chain id 56; Treasury EIP-1967 impl == 0x55A6…;
   `isRewardManager(Distributor)==true`; parallel pair liquidity >0; `epochLength==9600`.
   In `--broadcast` requires `backlog_mints >= MIN_BACKLOG` (default **3186**), sender BNB >=0.0025,
   and `CONFIRM_BROADCAST=YES`.
2. Deploys `UnusDaoExploit` and calls `run()` from the signer EOA. One atomic exploit tx:
   - nested flash-swaps borrow `reserve-1 wei` UDO from both pairs = **129,068.036516007 UDO**;
   - stakes all UDO in `Staking.stake` → sUDO;
   - calls `Distributor.distribute()` until false, clearing the stale epoch backlog (N mints);
   - calls `Staking.rebase()` twice to distribute all minted UDO to sUDO holders (attacker holds
     ~2.7304% share); unstakes all sUDO to UDO;
   - repays Pair2 `ceil(q2*10000/9975)` then Pair1 `ceil(q1*1000/998)` in UDO (total fee
     260.979891334 UDO);
   - optimally splits leftover UDO between both pairs (ternary search) to sell for BUSD and
     transfers all BUSD to `msg.sender`.
3. Maturity: pin backlog is 155 mints; each 9,600 blocks (~1.203 h at 0.451 s/block) adds 1 mint.
   First all-in net >= $5 at **N=3,186 mints = block 171,551,789**, projected
   **2027-05-31T20:34Z** (151.84 days). Fork-verified at N=3186: gross
   **6.577168448707980067 BUSD**, gas 43,320,414, gas $1.0098, entry overhead $0.4016,
   exit $0.1652, **net $5.00055**. Max fork-verified at N=5500 (block 193,766,189, ~2027-09-24):
   gross 9.180584159403349148 BUSD, gas 72,764,454, **net $6.8886**.
   If someone calls `distribute()/rebase()` before you, the backlog resets and `run.sh --broadcast`
   aborts (`backlog < MIN_BACKLOG`); re-check and wait for a new maturity date.

## Files

- `run.sh` — guarded runner: `status` read-only; `dry-run` default simulation (no key);
  `--broadcast` requires `CONFIRM_BROADCAST=YES`, `PRIVATE_KEY`, `PRIVATE_RPC_URL`, and backlog >=
  MIN_BACKLOG (3186); chain-id checks; preflight impl/rewardManager/reserves.
- `submit.sh` — thin wrapper to `run.sh`.
- `foundry.toml` — standalone Foundry config (`via_ir=true`, no vendored libs).
- `script/Exploit.s.sol` — `UnusDaoExploit` + guarded `ExploitScript` (reads env only).
- `unsigned_txs.json` — unsigned templates: deploy helper + call `run()` (`0xc0406226`).

## Env (names only)

| Var | Required | Meaning |
|---|---|---|
| `RPC_URL` | yes | BSC JSON-RPC (chain id 56), read-only/status/dry-run |
| `FORK_BLOCK` | optional dry-run | pin block, e.g. 142463071 |
| `CONFIRM_BROADCAST` | only `--broadcast` | must be `YES` |
| `PRIVATE_KEY` | only `--broadcast` | 0x-prefixed signer key; read by Forge cheatcode, never printed |
| `PRIVATE_RPC_URL` | only `--broadcast` | private/low-latency BSC RPC (chain id 56) |
| `MIN_BACKLOG` | optional | default 3186; override only after re-running economics |

## Exact commands

```sh
cd execution-campaign/reports/EX-430-unusdao-treasury-mint-rebase-inflation/broadcast
export RPC_URL=<BSC_RPC_URL>                       # env name only, no key in files
./run.sh status                                    # read-only live preflight + backlog
FORK_BLOCK=142463071 ./run.sh dry-run              # local simulation from 0xBEEF; no key; reproduces 0.417435 BUSD at N=155
# At/after block 171,551,789 with backlog >= 3186 and funded signer BNB:
export PRIVATE_KEY=<YOUR_0x_KEY>                   # env only; never write/echo
export PRIVATE_RPC_URL=<PRIVATE_BSC_RPC_ENV_VALUE> # bloXroute BSC / 48Club / NodeReal private / own node
export CONFIRM_BROADCAST=YES
./run.sh --broadcast                               # deploy UnusDaoExploit + run()
```

No command accepts a key as an argument or URL parameter. Forge reads `PRIVATE_KEY` from the
environment via `vm.envUint` and `vm.startBroadcast(pk)`.

## Expected output

- `status`: `chain=56 block=<head> nextEpochBlock=140975789 epochLength=9600 backlog_mints=<n>`,
  `treasury_impl=0x55a615…5b35 isRewardManager=true`, pair reserves lines.
- `dry-run` at fork block 142,463,071 (current N=155): `backlog_mints=155`, `exploit_calls=154`,
  `busd_out=417435415323632309`, `sender_busd_delta=417435415323632309`, `udo_left_in_exploit=0`.
- At maturity N=3186 fork simulation: `busd_out=6577168448707980067` (6.577168448707980067 BUSD),
  `exploit_calls=3185`, `gas≈43,320,414`.
- On-chain real broadcast: two BSC txs (deploy helper, then `run()`), total gas ≈43.32m at N=3186
  (0.00217 BNB @0.05 gwei); BUSD arrives in signer wallet; then swap BUSD→USDT and bridge (see below).

## Abort conditions

- Wrong chain id (RPC or private RPC != 56); missing `RPC_URL`; `--broadcast` without
  `CONFIRM_BROADCAST=YES` / `PRIVATE_KEY` / `PRIVATE_RPC_URL`.
- Treasury impl != `0x55a615bc01cf6be93db8879fcc1d77953edf5b35` (owner upgraded), `isRewardManager`
  false, `epochLength != 9600`, pair liquidity missing/too low, `backlog_mints < MIN_BACKLOG`
  (default 3186; gate not yet mature, or someone reset it), sender BNB <0.0025.
- Forge simulation revert / `udo_left != 0` / `busd_out ==0` / gas estimate would exceed 80m block
  limit (N >~5700). Re-run `status` before broadcast; do not lower MIN_BACKLOG without recomputing.
- Do not broadcast if `nextEpochBlock` advanced since your preflight or if Treasury proxy impl
  changed; re-run dry-run at current block.

## Cross-chain funding and repatriation (ETH treasury)

Live quotes 2026-12-31 saved in `evidence/lifi_quotes_eth_bnb_usdt.json` and
`evidence/lifi_quotes_usdt_busd.json`; full detail `evidence/bridge_routes.md`.

- **ETH→BSC gas token:** LiFi→Relay native ETH→BNB: `0.001 ETH` ($1.6149) → `0.003378079587 BNB`
  ($1.5791), est. 1 s, total fees $0.0305 + source L1 gas $0.2838 = $0.3196 overhead. Needed
  0.0021 BNB at N=3186; residual BNB swept back via Relay/LiFi (~$0.082 fixed). Fallback:
  LiFi LayerSwap `0.005 ETH`→0.017237 BNB (20 s); CEX Binance ETH→BNB (KYC/min UNVERIFIED).
- **BSC→ETH exit:** swap BUSD→USDT on Pancake V2 `0x7efaef62fddcca950418312c6c91aef321375a00`
  (0.25%, ~$1.356M depth; 6 BUSD→5.993146 USDT), then LiFi→Relay **USDT BSC→USDT Ethereum**
  (6 USDT→5.869819 USDT, est. 5 s, fee $0.1303 + ~$0.011 BSC gas; 8 USDT→7.862824 USDT).
  Fallback direct LayerSwap BUSD→USDT (5 BUSD→4.833085 USDT, 26 s, ~3.18% fee, worse) or CEX
  Binance BSC USDT deposit→ETH withdrawal (KYC/min UNVERIFIED).
- Net: $5.00055 to ETH treasury at N=3186 (entry overhead $0.4016 + gas $1.0098 + exit $0.1652
  already deducted); $6.8886 at N=5500 max.

## Private mempool / ordering route (BSC)

BSC has no canonical Ethereum-style Flashbots Protect; use a private/low-latency submission route:
**bloXroute BSC Protect/BDN** (subscription/API key), **48Club validator RPC/private route**,
**NodeReal MegaNode private mempool**, or your own BSC full node. Set `PRIVATE_RPC_URL` in env;
`run.sh --broadcast` checks chain id 56 and submits with `forge script --broadcast`. No endpoint/key
is hardcoded. If no private route is available, use a direct low-latency validator node and execute
at low congestion; do not paste/screenshot the signed tx.
- Copycat analysis: any watcher who sees the tx can try to front-run the same `run()` call.
  Since the tx is atomic, the first copy clears the backlog and gets the BUSD; your tx would then
  either revert (backlog now tiny, likely insufficient reward to repay flash swaps) or get little;
  loss is gas (~$1) plus failed tx gas, no principal. More importantly, any third party can call
  `Distributor.distribute()`/`Staking.rebase()` permissionlessly during the 151-day wait, clearing
  the backlog. `run.sh status`/broadcast preflight aborts if backlog < MIN_BACKLOG, so you avoid
  paying gas on a reset. Worst-case loss is gas + bridge fees (~$1–2), no locked principal.

## Rollback / exit plan

- Exploit is one atomic contract call: if any step fails, the whole tx reverts and only gas is lost;
  no UDO/BUSD is stuck in the helper.
- If deploy tx succeeds but `run()` fails, the helper holds 0 assets; retry `run()` later (same or
  new helper) after checking backlog/gas.
- If BUSD arrives but BUSD→USDT swap or bridge fails, BUSD remains in signer's BSC wallet; retry
  swap/bridge or hold BUSD; if bridge deposit succeeds, Relay/LayerSwap refunds/retries per their
  flow. Leftover BNB remains in signer wallet; sweep via Relay if desired.
- If `nextEpochBlock` is advanced by someone else before execution, wait until backlog again reaches
  >=3186 (recompute `economics_calc.py` for new supply/reserves/date); maturity date shifts later.
- There is no on-chain admin pause/upgrade by the attacker; owner can upgrade Treasury/remove the
  Distributor recipient, which blocks the path — preflight aborts on impl change/rewardManager false.
