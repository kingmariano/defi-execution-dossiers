# EX-236 — SuperBoring TOREX permissionless `moveLiquidity` stranded ETHx sweep (Base)

> **Verdict: GO (`executable_within_budget`) — live at Base block 77013600; net ~$23.51**
> Capture the TOREX's pre-existing **15,387,500,000,000,000 wei ETHx** (0.0153875 Super ETH,
> ~$23.59) by creating a 1 wei/sec SUP flow (1e11 pool units), calling `moveLiquidity("")`
> with a zero-outToken callback, claiming, closing the flow, and redeeming ETHx 1:1 to ETH.
> All-in costs ~$0.08; minimum cross-chain ticket ~$0.50; one-shot (not loopable).

## Target at fresh pin

| Role | Value |
|---|---|
| Chain | Base mainnet, chain id `8453` |
| Pin used for evidence | block `77013600` (`0x0ae07d61d3b60ee33b3d5981996dbbe1bb4857696892f39c63ebd644d7773fc9`, ts `1798593095` = 2026-12-30T01:11:35Z) |
| TOREX (SUP/ETHx market) | `0xfDF3e44Ca7fE2006C3b5c20CF8fcf5C556dC19be` |
| TOREX runtime codehash | `0xdf4d509babc2ea73f92e15636c87dad024a50fa5dd3cf350ad0b58e5c93397df` |
| Out-token (Super ETH, ETHx) | `0x46fd5cfB4c12D87acD3a13e92BAa53240C661D93` (18 decimals; `downgradeToETH` redeems 1:1 via Aave V3 liquidity) |
| Out-token distribution pool | `0x818fFED19191CB7d0514601E8293E7839B165B61` (`getTotalUnits() = 0`) |
| In-token (SUP) | `0xa69f80524381275A7fFdb3AE01c54150644c8792` |
| SUP/WETH Uniswap V3 pool | `0xc4838FbEef72Ba0719A4C4F1eFEec68991b74A20` (fee 3000 = 0.30%; token0 WETH, token1 SUP) |
| Superfluid CFA forwarder | `0xcfA132E353cB4E398080B9700609bb008eceB125` |
| TOREX status at pin | ETHx balance `15387547075034900` wei; `getLiquidityEstimations() = (0,0,500531,0)`; `estimateApprovalRequired(1) = 500531`; pool units `0` |
| Explorer | https://basescan.org/address/0xfDF3e44Ca7fE2006C3b5c20CF8fcf5C556dC19be |

Post-sweep expected state: TOREX ETHx balance `47075034900` wei (GDA rounding dust below
one 1e11-unit unit, permanently stuck), pool totalUnits back to `0` after `deleteFlow`,
beneficiary ETH balance increases by `15387499000000000` wei (0.015387499 ETH) minus gas.

## Files

- `src/SuperBoringSweeper.sol` — helper contract implementing `moveLiquidityCallback` and
  the Uniswap V3 swap callback. Bought SUP dust is returned to beneficiary; all ETH proceeds
  are sent to `beneficiary`.
- `script/EX236Sweep.s.sol` — Foundry script. Reads `PRIVATE_KEY` / `RPC_URL` from env.
  `DRY_RUN` defaults `true` (local prank simulation, dummy signer, `vm.deal`); broadcast
  requires `CONFIRM_BROADCAST=YES_SWEEP_EX236` and wraps the deploy+call in
  `vm.startBroadcast(pk)` / `vm.stopBroadcast()`.
- `test/EX236FreshPin.t.sol` — fork test at block 77013600 proving the full sweep.
- `run.sh` — preflighted launcher; default dry-run, broadcast requires explicit env confirmation.
- `submit.sh` — publishes an already-signed raw tx supplied via env; never signs.
- `unsigned_tx.json` — unsigned deployment + `sweep()` tx templates (placeholder beneficiary
  `0x...bEEF`, replace with your EOA; never contains a key).
- `foundry.toml` — local build config; `lib/forge-std/` is vendored and unlisted.

## Environment variables (names only)

```
RPC_URL                 # Base mainnet RPC (dry-run defaults to https://mainnet.base.org)
PRIVATE_KEY             # required for broadcast; never stored/logged/committed
CONFIRM_BROADCAST       # must equal YES_SWEEP_EX236 for --broadcast
BROADCAST_RPC_URL       # optional private Base RPC; defaults to RPC_URL
SWEEP_VALUE_WEI         # optional; default 1000000000 wei (0.000000001 ETH) buys ~0.00115 SUP
SWEEPER_ADDRESS         # optional; reuse an already-deployed sweeper
PIN_BLOCK               # optional dry-run fork block; default 77013600
```

## Exact commands (run from this `broadcast/` directory)

```bash
# 1. Fresh-pin fork proof (public RPC, no key, no broadcast)
forge test --match-path test/EX236FreshPin.t.sol -vv

# 2. Default dry-run (no key required; simulation only)
RPC_URL="https://mainnet.base.org" ./run.sh --dry-run

# 3. Broadcast (requires your own key in env and explicit confirmation)
export PRIVATE_KEY="<your-key>"
export RPC_URL="https://mainnet.base.org"          # or private Base RPC
export CONFIRM_BROADCAST="YES_SWEEP_EX236"
./run.sh --broadcast

# Alternative: sign the two txs from unsigned_tx.json with your own signer, then submit
# each signed raw tx one at a time:
CONFIRM_SUBMIT=YES_SUBMIT_EX236 RPC_URL="$RPC_URL" SIGNED_TX="<raw-signed-hex>" ./submit.sh --confirm
```

Expected dry-run output includes:
`TOREX_ETHx_balance_wei=15387547075034900 pool_totalUnits=0 durationSinceLastLME=500531`,
`TOREX ETHx balance after 47075034900`, `sender ETH balance after 1015387499000000000`
(1 ETH deal + 0.015387499 ETH profit − 0.000000001 ETH dust swap), and
`DRY-RUN complete; no transaction broadcast.`

## Preflight / abort conditions

1. Chain id != `8453` -> abort.
2. TOREX codehash != `0xdf4d509babc2ea73f92e15636c87dad024a50fa5dd3cf350ad0b58e5c93397df` -> abort.
3. TOREX ETHx balance < `15_000_000_000_000_000` wei -> abort (already swept).
4. `outTokenDistributionPool.getTotalUnits() != 0` -> abort (another flow already owns units; attack share would be diluted).
5. `durationSinceLastLME == 0` -> abort (same-block guard); retry next block.
6. Broadcast mode: missing `PRIVATE_KEY`, wrong `CONFIRM_BROADCAST`, or wrong RPC chain -> abort.
7. Sweep is atomic: on any revert, only gas is lost; no approval to TOREX beyond SUP dust; no user funds.

## Private mempool / ordering

Base is an OP Stack L2 with a centralized sequencer and **no public pending-transaction
mempool**; there is no canonical Flashbots Protect / MEV Blocker endpoint for Base.
Flashbots Protect supports Ethereum mainnet only; bloXroute Protect/BackRunMe supports Base
on a paid account (`RPC_URL`/`BROADCAST_RPC_URL` + auth) if available. Default is direct
sequencer RPC `https://mainnet.base.org` (or your own/private Base RPC).
Mitigation: deploy the sweeper and submit the atomic `sweep()` tx back-to-back over a
trusted/private Base RPC; the helper's `sweep()` is restricted to `beneficiary` so nobody
else can call it, but a copycat who sees the deployed bytecode can deploy their own helper
and call TOREX first. Worst-case loss on a race is deployment + gas (~$0.05), because no
principal is at risk. The sweep is one atomic call: SUP buy -> flow -> `moveLiquidity` ->
claim -> deleteFlow -> ETHx redeem -> ETH payout.

## Cross-chain funding / repatriation (Ethereum treasury)

- **ETH -> Base:** Across V3 SpokePool `deposit` (Ethereum SpokePool
  `0x5c7BCd6E7De5423a257D81B442095A1a6ced35C5` -> Base SpokePool
  `0x09aea4b2242abC8bb4BB78D537A67a245A7bEC64`). Live quote for 0.0005 ETH: fee
  `1,916,906,263,257` wei (~$0.00294), output `0.000498083093736743` ETH, ~2 s; min deposit
  `324,393,060,583,647` wei (~$0.497). Fallback: official Base L1StandardBridge
  `0x3154Cf16ccdb4C6D922629664174b904d80F2C35` `bridgeETHTo` (L1 gas only ~$0.007 at
  0.045 gwei mainnet base fee, ~1-3 min; no minimum; requires manual claim on Base if needed).
- **Base -> Ethereum:** Across V3 SpokePool (Base `0x09aea4b2...` -> Ethereum
  `0x5c7BCd6E...`). Live quote for `15387499000000000` wei: total fee
  `15,042,880,154,223` wei (~$0.02306), output `15,372,456,119,845,777` wei, ~6 s; min deposit
  `324,393,060,583,647` wei. Fallback: official Base L2StandardBridge
  `0x4200000000000000000000000000000000000010` + OptimismPortal
  `0x49048044D57e1C92A77f79988d21Fa8fAF74E97e` (7-day challenge; uneconomic for speed but
  safe for $23), or hold native ETH on Base.
- **Gas token:** Base native gas token is ETH; the same inbound bridge delivers ETH for gas
  and the `msg.value` dust. No separate gas-token acquisition needed.

## Rollback / exit plan

- If deployment lands but `sweep()` fails: sweeper holds no funds; retry `sweep()` with
  correct state (check TOREX balance/units/duration). Only gas spent.
- If copycat sweeps TOREX first: `sweep()` preflight/require fails or claim yields 0; abort,
  only deployment/gas lost.
- After success: balance changes are final; no approvals from victim. Leftover SUP dust
  (`~0.001154 SUP`, ~$0.0000015) is sent to beneficiary; TOREX dust
  `47,075,034,900` wei ETHx is below one GDA unit and not claimable.
- Repatriate ETH via Across (above) or keep on Base; bridge quote can be refreshed at execution.
