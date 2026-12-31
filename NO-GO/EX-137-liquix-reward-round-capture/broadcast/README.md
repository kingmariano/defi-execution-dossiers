# EX-137 LiquiX RewardTracker — broadcast package (NO-GO)

**Verdict:** NO-GO / `no_go` — live bug is real and fork-proven, but all-in net is
**~$1.90** (own capital or zero-fee Balancer flashloan) or **~$1.73** with Aave 5 bps
flashloan, below the $5 GO floor. Kept complete for audit/reproduction.

## Addresses (Arbitrum One, chain id 42161)

| Role | Address |
|---|---|
| RewardTracker proxy | `0x8d6Fd7e2806D6FEb1B18394705b7CC28DcdB51f0` |
| Current implementation (live `getCurrentRewardTracker()`) | `0x3b149Ccc1d5c21a6B0922D8c21998cc5e0fC0B94` |
| WETH | `0x82aF49447D8a07e3bd95BD0d56f35241523fBab1` |
| Owner / privileged EOA | `0x03E443DD5932B559A994A20FB89DC68063A5b3CE` |

## Setup and dry-run (default, no key)

```bash
cd broadcast
export RPC_URL=https://arb1.arbitrum.io/rpc   # or your private/archive RPC
./run.sh --dry-run
```

Expected output: `dry_run_round=93`, `dry_run_topup_wei=222500208185796913`,
`dry_run_net_weth_wei=1278579369099529`, exit status 0. The script checks chain id 42161,
implementation unchanged, `currentInfoIndex==93`, round stale by `calculateInterval`, and
that pool > RT balance; it aborts on any mismatch.

## Guarded broadcast (NOT recommended; NO-GO)

Requires `PRIVATE_KEY` and `CONFIRM_BROADCAST=YES` in the environment (never write keys to
files). The sender must hold ~`0.222500208185796917 ETH` + gas on Arbitrum; the script
wraps WETH, pays the 4 wei minimum fee, tops up, and claims. On Arbitrum there is no
public Flashbots-style private mempool: transactions go to the sequencer via
`https://arb1.arbitrum.io/rpc` (or `https://arb1-sequencer.arbitrum.io/rpc`); atomicity
mitigates copycats but ordering risk remains. Submit only if you accept the NO-GO economics.

```bash
export PRIVATE_KEY=...            # env only
export CONFIRM_BROADCAST=YES
export RPC_URL=https://arb1.arbitrum.io/rpc
./submit.sh
```

`submit.sh` defaults to dry-run unless `CONFIRM_BROADCAST=YES`; it never prints the key.
`unsigned_txs.json` documents the exact 5-call sequence and calldata.

## Abort conditions

- chain id != 42161; `getCurrentRewardTracker() != 0x3b149...` (upgrade)
- `currentInfoIndex() != 93` or round not stale (`block.timestamp < lastCalculateTime + 259200`)
- `poolWeth <= WETH.balanceOf(RT)` (already drained/solvent change)
- insufficient ETH/WETH balance; tx simulation/revert
- owner upgrade (`upgradeLogicContract`) or RPC failure

## Gas, economics, exit

- Arbitrum base fee at pin `20,016,000–20,082,000 wei`; 600k gas ≈ `$0.019`.
- Exit: Uniswap V3 WETH/USDC fee 100 pool `0x6f38e884725a116C9C7fBF208e79FE8828a2595F`
  (quoter `0x61fFE014bA17989e743c5F6cB21bF9697530B21e`) quotes `1,970,907` USDC units
  (`$1.970907`) for the gross profit at live read; fee 500 pool similarly `$1.969567`.
- ETH treasury funding: Ethereum Delayed Inbox `0x4Dbd4fc535Ac27206064B68FfCf827b0A60BAB3f`
  `depositEth()`; repatriation: WETH.withdraw -> ArbSys `0x...0064.withdrawEth()` -> wait
  ~6.4 days -> Ethereum Outbox `0x0B9857ae2D4A3DBe74ffE1d7DF045bb7F96E4840`
  `executeTransaction()`. Estimated round-trip bridge/gas ~$0.04–0.07 (L1 data fee buffer
  included); fast bridge quotes were unavailable (Relay 429/Across 404). Net all-in ≈ $1.90.

## Rollback / failure handling

All five calls are sequential. If `payTradingFee` lands but `transfer`/`claimReward` fails,
the round is already advanced to 94 and the opportunity is lost; the 4 wei fee is sunk and
no principal beyond the wrapped WETH is at risk (the topup has not been sent if step 4
reverts; if step 4 lands and claim fails, WETH sent to RT becomes unrecoverable — avoid by
re-running preflight and estimating gas; no rescue function for non-owner). Do not retry
after round 93 advances.

## Evidence

See `../REPORT.md` and `../evidence/` (`live_state.json`, `archive_pin_reads.json`,
`fork_test.log`, `LiquiXFork.t.sol`, `calculations.json`, `bridge_routes.json`,
`decompiled_summary.md`, `siblings_dupes.json`, `unverified.md`).

## Explorer links
- RewardTracker proxy: https://arbiscan.io/address/0x8d6Fd7e2806D6FEb1B18394705b7CC28DcdB51f0
- WETH: https://arbiscan.io/address/0x82aF49447D8a07e3bd95BD0d56f35241523fBab1
