# EX-435 — xApp `StakingRewardsNative` receipt-transfer reward theft — CrossFi chain id 4158

**Guarded broadcast package for a NO-GO finding (read `../REPORT.md` first).**
Default mode is a read-only/offline dry-run against the exact pinned CrossFi runtimes and
storage from Tendermint height **10,748,935**. **No transaction is sent, signed or broadcast**
unless the operator explicitly passes `--broadcast` with `CONFIRM_BROADCAST=YES` and provides
`PRIVATE_KEY` from their own secret store. Keys are never printed, echoed, logged or stored.

> **Chain liveness blocker:** CrossFi mainnet is halted at height **10,748,935**
> (2026-09-15T22:00:11.471677161Z). The canonical EVM RPC `https://rpc.mainnet.ms` returns
> HTTP 525 and `xfiscan.com` returns 403/521. No transaction can be included until CrossFi
> resumes block production. Even after resume, the best USDC exit is ~$4.03 (below the $5
> execution floor). This package is kept complete and auditable for that reason.

## Target / chain

- Chain: **CrossFi Mainnet**, chain id **4158**, Cosmos chain id `crossfi-mainnet-1`, native gas `XFI` (18 decimals).
- Vulnerable contract: `StakingRewardsNative` (lpUSD pool / receipt `slpUSD`)
  **`0xBA9826C84304118bd444EFC6980753aA8083b4A4`**
  - runtime 7,927 bytes; keccak256 `0xec77897a141bc0972765705e9b5c0141a1f89cfc052c2f977dd321cfbed50a10`
- Stake token: xSwap lpUSD pair **`0xae5BcC1Ef83CC3d3a8f69E9eB5380458eDbC1788`** (USDC/XUSD).
- Pair tokens: USDC (deBridge) `0x7bBcE15166bBc008EC1aDF9b3D6bbA0602FCE7Ba` (6 decimals);
  XUSD `0x8BD5Fe9286B039cc38d9B63865a8E87736382CCF` (18 decimals).
- Owner/deployer EOA: `0x840ac87F01256245bCD56be53a49445bc4b64eaA`; paused slot=0, periodFinish=1,753,784,611.
- Pinned state: native XFI in contract `145,502,950,933,785,081,638` wei; `rewardPerTokenStored=61,729,294,993,406,982,647,924,909`;
  `max T = 2,357,113,441,022` LP raw; payout `145,502,950,933,771,649,672` wei XFI; residual `13,431,966` wei.

## Files

- `script/XAppExploit.s.sol` — `XAppExploit` atomic executor + `FreshClaimer` + Foundry
  `XAppExploitScript` (`vm.startBroadcast(pk)` reading `PRIVATE_KEY`/`MAX_USDC_RAW` from env).
  It swaps USDC→XUSD, mints exactly T lpUSD LP, stakes T, transfers the slpUSD receipt to a
  newly deployed fresh address (`userRewardPerTokenPaid=0`), calls `getReward()` and
  `withdraw(T)`, burns the LP, swaps XUSD back to USDC and forwards USDC/XFI to the owner.
- `test/PinnedStatePoc.t.sol` — offline Foundry proof using the exact deployed runtimes
  (`runtime/staking_lpusd.hex`, `runtime/pair_lpusd.hex`) etched at the pinned storage:
  exploit test, 1,000-run fuzz, and negative controls (patched paid sync; no receipt; no allowance).
- `foundry.toml` — solc 0.8.24, no external dependencies.
- `run.sh` — default **dry-run** offline `forge test`; `--simulate-rpc` runs `forge script`
  without broadcast; `--broadcast` requires explicit confirmation gates.
- `submit.sh` — guarded broadcast wrapper (`CONFIRM_BROADCAST=YES`, `PRIVATE_KEY`, `RPC_URL`).
- `runtime/staking_lpusd.hex`, `runtime/pair_lpusd.hex` — exact ABCI-fetched runtime bytes.
- `unsigned_txs.json` — unsigned reference transaction envelopes / calldata for the atomic path.

## Commands (copy-pasteable)

```bash
cd execution-campaign/reports/EX-435-xapp-receipt-transfer-reward-theft/broadcast

# 1) DEFAULT DRY-RUN (offline, no RPC, no key; runs exact pinned-state proof)
./run.sh
# Expected: 6 passed; 0 failed; stolen_xfi_wei: 145502950933771649672;
#           staking_residual_wei: 13431966; lp_recovered: 2357113441022

# 2) OPTIONAL RPC SIMULATION (requires a healthy CrossFi EVM RPC; read-only, no broadcast)
#    export RPC_URL=<healthy CrossFi EVM RPC>   # never a key-bearing URL in files
#    export PRIVATE_KEY=<from your secret store>
./run.sh --simulate-rpc

# 3) BROADCAST ONLY AFTER EXPLICIT DECISION — CURRENTLY NO-GO AND CHAIN HALTED
#    export RPC_URL=<healthy CrossFi EVM RPC>
#    export PRIVATE_KEY=<from your secret store>
#    export MAX_USDC_RAW=8000000   # optional; 8 USDC covers ~$6.86 requirement
export CONFIRM_BROADCAST=YES
./run.sh --broadcast
# or:
# ./submit.sh
```

## Env vars (names only)

- `RPC_URL` — healthy CrossFi EVM JSON-RPC endpoint (only needed for RPC simulation/broadcast;
  the current public endpoint `rpc.mainnet.ms` returns HTTP 525 and the chain is halted).
- `PRIVATE_KEY` — attacker EOA private key, read only from process env in broadcast/simulation mode.
- `CONFIRM_BROADCAST=YES` — mandatory gate for `--broadcast` and `submit.sh`.
- `MAX_USDC_RAW` — optional max USDC raw units pulled from owner (default `8000000` = 8 USDC).
- `RPC_MAX_BLOCK_AGE` — optional broadcast freshness check seconds (default 120).

## Preflight / abort conditions (enforced by script + wrappers)

- `block.chainid == 4158`; `RPC_URL` required for anything other than offline dry-run.
- Wrapper aborts if the latest CrossFi block height is still `10748935` or block age exceeds
  `RPC_MAX_BLOCK_AGE` (chain still halted).
- Target and pair have code; target not paused; `periodFinish() < block.timestamp`;
  `rewardPerToken() == rewardPerTokenStored()` (zero live accrual).
- `T = floor(contract_balance * 1e18 / rewardPerTokenStored)`; `T * RPT / 1e18 <= balance`.
- Pair orientation USDC token0 / XUSD token1; `need1 < reserve1`; total USDC pulled <= `MAX_USDC_RAW`.
- FreshClaimer is freshly deployed by the helper so `userRewardPerTokenPaid[claimer] == 0` at claim time.
- Any revert rolls back the whole atomic transaction; worst case loss is gas only.

## Expected output (default dry-run)

```
Compiling 2 files with Solc 0.8.24 (via_ir=true)
Ran 6 tests for test/PinnedStatePoc.t.sol:XAppRewardTheftFreshTest
[PASS] test_exploit_transferReceiptToFreshAddress() ... stolen_xfi_wei: 145502950933771649672
  staking_residual_wei: 13431966
  lp_recovered: 2357113441022
[PASS] test_negative_control_patchedPaidSync() ... patched_earned: 0
[PASS] testFuzz_receiptTransferRetroactiveReward(uint64) (runs: 1000)
Suite result: ok. 6 passed; 0 failed; 0 skipped
```

## Private mempool / ordering / front-running

- **CrossFi EVM has no Flashbots/MEV-Blocker/bloXroute/Merkle/Titan private relay or builder
  marketplace.** The only submission path is an EVM JSON-RPC node in the Tendermint validator set.
- Mitigation: the helper executes every step (LP acquisition → stake → receipt transfer to the
  fresh claimer → `getReward` → `withdraw` → LP burn → USDC swap) **in one atomic transaction**,
  so no intermediate state is observable; submit directly to a trusted/own node with low latency
  and fresh preflight. Do not split into multiple public transactions.
- Copycat analysis: a searcher seeing the tx in gossip can replay the sequence with its own fresh
  claimer and drain the 145.5 XFI first. Our atomic tx then reverts at `getReward`/transfer; loss
  is only gas (~$0.0035 at 1.5M gas, 500 gwei). Prize is <$5 gross and chain is halted, so rational
  MEV incentive is minimal, but the race exists and cannot be eliminated without a private relay.
- Worst-case loss: gas for one reverted atomic tx (~0.75 XFI ≈ $0.0035) + any bridge/CEX funding
  fixed fee; no principal is lost because a failed transaction reverts the USDC pull/LP mint.

## Explorer links (canonical; currently 403/525 due chain halt)

- StakingRewardsNative: https://xfiscan.com/address/0xBA9826C84304118bd444EFC6980753aA8083b4A4
- lpUSD pair: https://xfiscan.com/address/0xae5BcC1Ef83CC3d3a8f69E9eB5380458eDbC1788
- USDC: https://xfiscan.com/address/0x7bBcE15166bBc008EC1aDF9b3D6bbA0602FCE7Ba
- XUSD: https://xfiscan.com/address/0x8BD5Fe9286B039cc38d9B63865a8E87736382CCF

## Rollback / exit plan

- All steps are one transaction: if any step reverts, the whole tx reverts; USDC is not pulled and
  no receipt/reward state persists. Loss = gas only.
- If the chain cannot include transactions (current halt), abort at the wrapper freshness check;
  do not submit. The state remains readable through Tendermint ABCI/LCD but is frozen.
- If the exploit lands but an LP burn/swap sub-step fails, the whole atomic call reverts. If the
  owner wants a manual fallback, the helper holds no funds between txs and any LP/reward is sent
  to the EOA owner during the same call.
- Exit proceeds: any USDC from LP unwind + XFI sale stay in the owner EOA. The XFI reward should
  be wrapped to WXFI and sold through the deepest USDC/WXFI pair `0x8d1afcee...` only if the
  verified exit is economic; at pinned reserves max USDC exit is ~$4.03 < $5 (NO-GO), and
  repatriation via bridge/CEX is unverified while CrossFi is halted.
