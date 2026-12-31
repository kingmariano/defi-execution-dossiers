# EX-284 Marlin Protocol — guarded broadcast package (GO, maturity_gated)

**Verdict:** GO · **Category:** maturity_gated · **Confidence:** MEDIUM · **Pinned Arbitrum block:** 537908700 (2026-12-30T01:31:26Z)
**Expected net (48h plan, $480 all-in):** $10.19 · **Min capital to clear $5 in 48h:** $137.42 · **Recommended maturity:** 2027-01-08T01:31:26Z (48h farming + ~7d canonical bridge/assertion cadence; challenge floor 45,818 L1 blocks ≈ 6.36d).

This is a **multi-stage, cross-chain, time-gated** execution path. Default mode is read-only. Never run any command with `--broadcast` or `submit.sh` until the dry-run and your own review pass. All keys are read from env inside Foundry; never put keys or key-bearing RPC URLs in files.

## Addresses (verified at block 537908700; codehashes unchanged vs dossier)
| Role | Arbitrum One (42161) |
|---|---|
| POND (L2) | `0xdA0a57B710768ae17941a9Fa33f8B720c8bD9ddD` |
| RewardDelegators proxy / impl | `0xfb1f3ffa0d9819da45d4e91967d46faf025aa1c3` / `0xe3c63433be3b079f3c570959cfc974b08e2bcf0a` |
| ReceiverStaking proxy / impl | `0x298222e9f54396e70ee1eb2fb58aad4e7da1f878` / `0xd6a3b3e52aee27189bfadc001207bad5065c6999` |
| ClusterRewards proxy / impl | `0xc2033b3ea8c226461ac7408ba948806f09148788` / `0x7819f1b4252967875fb5b01c73eadae801529df7` |
| StakeManager proxy / impl | `0xf90490186f370f324def2871f077668455f65253` / `0xa940201948a40c5bda3d74b335e1fc8c3a7e240e` |
| ClusterRegistry / ClusterSelector | `0x1f3fe1e2a752cf6732c8be849a424482639effc9` / `0xf1e4c2d4b2996c7c34b5a6136861d7385cb0e843` |
| L2GatewayRouter / L2 Custom Gateway | `0x5288c571Fd7aD117beA99bF60FE0846C4E84F933` / `0x096760F208390250649E3e8763348E783AEF5562` |
| Zero-POND 10%-commission targets | `0x1Ae5bB4447fB609faeFcbe73ec9345d40445643E`, `0x98dE2a163628CF30402956499F98D8DB4bFf6530`, `0xbA21C226a076f1Edd85c8FD40AdDb66E9705f612` |

| Role | Ethereum mainnet (1) |
|---|---|
| POND (L1, canonical L2 mapping) | `0x57B946008913B82E4dF85f501cbAeD910e58D26C` |
| L1GatewayRouter / L1 Custom Gateway | `0x72Ce9c846789fdB6fC1f34aC4AD25Dd9ef7031ef` / `0xcEe284F754E854890e311e3280b767F80797180d` |
| L1 Delayed Inbox / Outbox / Rollup | `0x4Dbd4fc535Ac27206064B68FfCf827b0A60BAB3f` / `0x0B9857ae2D4A3DBe74ffE1d7DF045bb7F96E4840` / `0x4DCeB440657f21083db8aDd07665f8ddBe1DCfc0` |
| POND/USDC UniV2 pair / WETH/USDC UniV3 0.05% | `0xd18748B9839b0081a867A1a871D5B562B2eC9884` / `0x88e6A0c2dDD26FEEb64F039a2c41296FcB3f5640` |
| UniV2 Router / UniV3 SwapRouter / WETH | `0x7a250d5630B4cF539739dF2C5dAcb4c659F2488D` / `0xE592427A0AEce92De3Edee1F18E0157C05861564` / `0xC02aaA39b223FE8D0A0e5C4F27eAD9083C756Cc2` |

Explorer: `https://arbiscan.io/address/<addr>` and `https://etherscan.io/address/<addr>`; tx: `https://arbiscan.io/tx/<hash>` / `https://etherscan.io/tx/<hash>`.

## Files
- `script/MarlinExecute.s.sol` — Foundry script with `runL1BuyBridge()`, `runL2Setup()`, `runL2Claim()`, `runL2WithdrawBridge()`, `runL1Sell()`. Reads `PRIVATE_KEY` from env; chain-id and gateway/code checks.
- `test/DryRun.t.sol` — local fork reproduction (no key, no broadcast): exact 573,824.94 POND stake earns 702.187248484134479364 POND on one profitable epoch (target bA21, epoch 134130 local fork); negative control shows 0 reward without delegation; snapshot timing proof.
- `run.sh` — default dry-run; also `--broadcast` guarded path. Uses `/tmp/ex284_*` for build artifacts.
- `submit.sh` — explicit-confirmation wrapper (`CONFIRM_BROADCAST=YES_EX284_ARB`).
- `unsigned_tx.json` — unsigned call intents/calldata examples at the pinned plan.
- `foundry.toml`, `lib/forge-std/` (vendored, not listed in verdict.files).

## Exact commands
```bash
cd execution-campaign/reports/EX-284-marlin-protocol-unweighted-reward-split/broadcast

# 1. DRY-RUN (no key, no broadcast): read-only preflight + fork tests at pin 537908700
RPC_URL=https://arbitrum-one.public.blastapi.io ./run.sh dry-run
# expected: "Preflight L2 OK ...", 5 tests PASS, "DRY-RUN complete. No transaction was signed or broadcast."

# 2. ETHEREUM L1 — buy POND + bridge to Arbitrum (chain 1 RPC). Set ETH_TO_SPEND to ETH amount (e.g. ~0.31 ETH ≈ $480 at pin).
export RPC_URL=<ethereum-mainnet-or-private-rpc>
export PRIVATE_KEY=<funded EOA key from env only>       # never write to a file
export ETH_TO_SPEND=<wei> MIN_USDC_OUT=<min> MIN_POND_OUT=<min>
CONFIRM_BROADCAST=YES_EX284_ARB ./submit.sh l1-buy-bridge
# or simulate without broadcasting: forge script script/MarlinExecute.s.sol:MarlinExecute --rpc-url "$RPC_URL" --sig "runL1BuyBridge()" -vvvv
# wait ~10-15 min for the L1->L2 retryable ticket to mint POND on Arbitrum; verify balance:
cast call 0xdA0a57B710768ae17941a9Fa33f8B720c8bD9ddD "balanceOf(address)(uint256)" <your_eoa> --rpc-url "$RPC_URL_L2"

# 3. ARBITRUM L2 — stake POND + delegate 1 wei POND to the three zero-POND 10%-commission clusters
export RPC_URL=<arbitrum-one-rpc-or-private-rpc>
export POND_STAKE=<wei or omit to use full balance minus 3 wei>
CONFIRM_BROADCAST=YES_EX284_ARB ./submit.sh l2-setup
# NOTE: deposit in epoch E becomes usable for epoch E+1 (snapshot). Wait at least one epoch boundary (900s).

# 4. ARBITRUM L2 — claim completed profitable epochs (repeat after each 24-48h; FROM/TO must be completed epochs)
export FROM_EPOCH=<completed_epoch_start> TO_EPOCH=<completed_epoch_end> MAX_EPOCHS=192
CONFIRM_BROADCAST=YES_EX284_ARB ./submit.sh l2-claim
# target selection is permissionless: ClusterSelector.selectClusters() can be called by anyone during epoch E to select epoch E+1 if needed.
# expected: only epochs whose selected clusters include one of our 3 targets with total POND delegation==1 wei and commission<100 are claimed.

# 5. ARBITRUM L2 — withdraw ReceiverStaking principal and start canonical withdrawal to Ethereum
CONFIRM_BROADCAST=YES_EX284_ARB ./submit.sh l2-withdraw-bridge
# record the L2->L1 exit / transaction; then wait challenge period (confirmPeriodBlocks=45818 L1 blocks ~6.4d; typical ~7d incl assertion/batch cadence).
# Generate Outbox proof with Arbitrum SDK/Arbitrum bridge UI, execute Outbox 0x0B9857ae2D4A3DBe74ffE1d7DF045bb7F96E4840 executeTransaction; L1 Custom Gateway releases L1 POND to your EOA.

# 6. ETHEREUM L1 — sell final POND -> USDC -> WETH -> native ETH
export RPC_URL=<ethereum-mainnet-or-private-rpc>
export PRIVATE_KEY=<funded EOA key from env only>
export MIN_USDC_OUT=<min> MIN_WETH_OUT=<min>
CONFIRM_BROADCAST=YES_EX284_ARB ./submit.sh l1-sell
```

## Expected output (at pin state)
- Dry-run fork log: `reward: 702187248484134479364` wei POND for the 573,824.9403648212 POND plan stake on one profitable epoch; gas measured: deposit `261152`, delegate `348456`, issueTickets `147223`, withdrawRewards `202811`, withdraw `254819`.
- 48h expected portfolio (q=28/221 capture rate): 24.33 profitable epochs × 702.187 POND = 17,081.26 POND reward; net after roundtrip DEX fee/impact, ETH swap 5 bps each way, and gas/bridge reserve = **$10.19** on $480 all-in; 97.2% binomial chance net≥$5 if capture rate holds.
- Min all-in capital to clear $5 in 48h = **$137.42**; break-even $5 at $480 costs ~1.26 days farming + 6.36d challenge.
- Maturity date recommended: **2027-01-08T01:31:26Z** (T0 pin 2026-12-30T01:31:26Z + 48h farming + 7d typical withdrawal). Earliest expected net≥$5 with $480 at 1.26d farming + 6.36d challenge: **2027-01-06T16:32:42Z** (no extra assertion/batch buffer).

## Abort conditions / preflight
- `run.sh` aborts if chain id != required (42161 for L2/dry-run, 1 for L1), any key proxy/implementation codehash changed, L1/L2 gateway mapping changed, RewardDelegators POND balance = 0, ReceiverStaking totalSupply = 0, ClusterRewards totalRewardsPerEpoch = 0, old `ReceiverStaking.balanceOfAt(msg.sender,currentEpoch)!=0` in setup, insufficient POND/ETH, or `POND_STAKE` below 1. In `runL2Claim` non-profitable epochs are skipped; if no target cluster has total POND delegation==1 wei and commission<100, no transaction is sent.
- Do not run `l2-withdraw-bridge` before you have completed your final claim (withdrawing ReceiverStaking ends further snapshot share).
- Verify allowances/balances and use `MIN_USDC_OUT`/`MIN_POND_OUT`/`MIN_WETH_OUT` slippage guards on live swaps; approve only exact needed amounts where possible (script uses max only for StakeManager; you may pre-approve exact).

## Private mempool / ordering
- **Ethereum L1 legs** (`l1-buy-bridge`, `l1-sell`): use Flashbots Protect `REDACTED` or MEV Blocker `https://rpc.mevblocker.io` as `RPC_URL`/`PRIVATE_RPC_URL`; command: `forge script ... --rpc-url "$PRIVATE_RPC_URL" --broadcast` (wrapped by `submit.sh` with env confirmation). Avoid public mempool for swaps/bridge.
- **Arbitrum One** has no public pending-tx mempool (centralized FIFO sequencer; no canonical Flashbots Protect/MEV Blocker Arbitrum relay confirmed). Submit via your own/private Arbitrum RPC (`RPC_URL`/`PRIVATE_RPC_URL`) or direct sequencer `https://arb1-sequencer.arbitrum.io/rpc`; do not rely on a public pending pool. `runL2Claim` transactions can be front-run only by someone who pre-delegates POND to the target cluster; use private RPC and submit promptly. Copycat analysis: target clusters are known; a copycat could delegate POND to a target before `issueTickets` to dilute the 1-wei POND bucket (needs large POND capital and tx ordering); private submission + checking `getClusterDelegation(target,POND_ID)==1` minimises this. Worst-case loss on failed/sandwiched steps is gas + slippage; principal stays in POND until withdrawal.

## Rollback / exit plan
- If L1 approve/swap fails: no POND moved; retry with fresh nonce/allowance.
- If L1 bridge `outboundTransfer` fails: POND remains in your wallet; retry; if ticket succeeds tokens are escrowed at L1 Custom Gateway and L2 POND is minted after retryable execution.
- If L2 setup fails before `depositAndSetSigner`: no stake; if deposit succeeds but a 1-wei delegation fails, ReceiverStaking stake is withdrawable via `ReceiverStaking.withdraw(amount)` after snapshot/any time; total 1-wei dust at most.
- If L2 claim tx fails: rewards remain claimable later (`issueTickets` can be called for completed epochs at any time; `withdrawRewards` can be retried).
- Once `l2-withdraw-bridge` lands, POND is burned on L2 and released only after the 45,818-block challenge via Outbox; it cannot be cancelled. Keep the L2 tx/exit proof and monitor assertion confirmation; if the retryable ticket/L2 bridge stalls, tokens remain in escrow and can be finalized when proof is available.
- In the worst case (owner upgrades/pauses protocol or L2 bridge failure) POND stake remains withdrawable from ReceiverStaking (no pause in source), but converting POND to ETH may remain stuck in bridge/exit until resolved; principal price exposure is unhedged.
