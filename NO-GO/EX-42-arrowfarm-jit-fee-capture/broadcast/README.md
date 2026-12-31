# EX-42 broadcast package — Arrowfarm (spcx-usdg) JIT fee capture (Robinhood Chain)

**Verdict: NO-GO (`no_go`). Do not broadcast for profit.** The JIT fee-capture math is real
and fork-reproduces at fresh Robinhood Chain pin **143741906** (hash
`0x192beb05dfbb2c339dd623a71e27be82093398b349c05cd9c1268be094d2b11c`, timestamp
1797901768 = 2026-12-22T01:09:28Z): a 350 USDG deposit immediately before a keeper harvest
would receive 14.46% of the 1h-locked fee stream, netting **+$54.5209 USDG** gross /
**~$54.41** after attacker gas / **~$54.26** after Relay bridge back to Ethereum. **But the
trigger `strategy.harvest(uint256)` is restricted to `StrategyFactory.rebalancers` (keeper
`0xa7B4877C8cD7B90382EE56796d9a588D3c998cb9`); a random caller reverts `NotAuthorized`
(`0xea8e4eb5`), vault deposit does not harvest, and `lastHarvest` is stale ~18.07 days at
pin. No permissionless trigger was found. Entering now and exiting before a harvest loses
$1.029535 + gas; waiting holds ~$350 of SPCX/USDG exposure indefinitely.** The guarded
package below is complete for verification/fork simulation and for the case a keeper harvest
is observed; never broadcast without the explicit double acknowledgement.

## Addresses (Robinhood Chain, chain id 4663, native gas ETH, gas ~0.020 gwei)

| Role | Address |
|---|---|
| Vault `spcx-usdg` (ArrowVaultConcLiq) | `0x71B146Ab3824683e0e928d114CCe9CF95BF6CD5f` |
| Strategy BeaconProxy | `0x0D86129112Bc7F6193240b668B527Fa520119530` |
| Strategy implementation | `0x0B9e902336E3636307879B66Fd5E5F4AEeB50028` |
| Uniswap V3 SPCX/USDG pool (fee 500) | `0xc61284332117c3FB23A2A56cceFFD07F7aF60029` |
| SPCX (18 decimals) | `0x4a0E65A3EcceC6dBe60AE065F2e7bb85Fae35eEa` |
| USDG (6 decimals) | `0x5fc5360D0400a0Fd4f2af552ADD042D716F1d168` |
| Uniswap V3 SwapRouter02 | `0xCaf681a66D020601342297493863E78C959E5cb2` |
| StrategyFactory | `0xd626504db63FBe10Ea98a99f52717c5315e9eD46` |
| Factory owner Safe | `0xfa1A467D00d6763d3441f18A4abC6A0E1fb10ff2` |
| Keeper / rebalancer EOA | `0xa7B4877C8cD7B90382EE56796d9a588D3c998cb9` |
| USDG whale used for dry-run cheat funding only | `0xBeEff033F34C046626B8D0A041844C5d1A5409dd` |

Explorer links:
- https://robinhoodchain.blockscout.com/address/0x71B146Ab3824683e0e928d114CCe9CF95BF6CD5f
- https://robinhoodchain.blockscout.com/address/0x0D86129112Bc7F6193240b668B527Fa520119530
- https://robinhoodchain.blockscout.com/address/0xc61284332117c3FB23A2A56cceFFD07F7aF60029
- https://robinhoodchain.blockscout.com/address/0xCaf681a66D020601342297493863E78C959E5cb2

## Files

- `script/ArrowfarmJit.s.sol` — Forge script with `STAGE=deposit` (default) and `STAGE=exit`.
  - Deposit: approves USDG to SwapRouter02, swaps 350e6 USDG -> SPCX (fee 500), approves SPCX,
    calls `previewDeposit(spcxBalance,0)` and `vault.deposit(a0,a1,0)`.
  - Exit: reads `lockedProfit` and share balance, calls `vault.withdrawAll(0,0)`, approves
    SPCX, swaps all SPCX -> USDG (fee 500). **Does not and cannot call keeper harvest.**
  - Dry-run (`PRIVATE_KEY` unset, `SENDER` set) uses local-only cheatcodes (`vm.deal`,
    whale USDG transfer, `vm.startPrank`) to simulate; broadcast (`PRIVATE_KEY` set) uses
    `vm.startBroadcast(pk)` with no cheat funding.
- `run.sh` / `submit.sh` — default **dry-run**; chain-id check 4663; codehash and live state
  preflight; broadcast requires `CONFIRM_BROADCAST=YES`,
  `ACKNOWLEDGE_NO_GO=YES_I_UNDERSTAND_KEEPER_GATE`, and `PRIVATE_KEY` in env.
- `test/ArrowfarmForkVerification.t.sol` + `src/TickMath.sol` — pinned fork proof and negative
  controls (random harvest reverts `0xea8e4eb5`; deposit does not harvest and early exit net
  -$1.029535; keeper harvest + 3601s wait then exit net +$54.5209).
- `unsigned_tx.json` / `calldata.json` — unsigned EOA transaction templates for both stages
  (no keys/signatures; amounts placeholders where runtime balance dependent).
- `foundry.toml`, vendored `lib/forge-std/` (not listed as authored).

## Environment variables (names only; never commit values)

```
RPC_URL              # Robinhood Chain (chain id 4663) read RPC for preflight/simulation
SENDER               # your EOA for read-only dry-run simulation (PRIVATE_KEY ignored)
STAGE                # deposit (default) or exit
USDG_AMOUNT          # default 350000000 raw (350 USDG) for STAGE=deposit
MIN_SPCX_OUT         # optional min SPCX out for swap (raw wei); default 0
MIN_USDG_OUT         # optional min USDG out for exit swap (raw); default 0
PRIVATE_KEY          # broadcast only; read from env by the script; never echo/store
BROADCAST_RPC_URL    # optional broadcast RPC override (must be chain id 4663)
CONFIRM_BROADCAST    # must be YES to broadcast
ACKNOWLEDGE_NO_GO    # must be YES_I_UNDERSTAND_KEEPER_GATE to broadcast
```

No `PRIVATE_KEY` or key-bearing RPC URL is stored in this package. Load secrets locally only
(`set -a; . ./.env; set +a`).

## Exact commands (from this `broadcast/` directory)

```bash
# 1) Default dry-run: STAGE=deposit, local cheat-funded SENDER (no key, no broadcast)
export RPC_URL="https://rpc.mainnet.chain.robinhood.com"   # or your Robinhood RPC
export SENDER="0x000000000000000000000000000000000000c0de"
./run.sh --dry-run

# 2) Full pinned fork proof + negative controls (requires an archive RPC for the old pin;
#    with public RPC use a recent block or archive provider)
export RPC_URL="https://<robinhood-archive-or-recent-rpc>"
export PIN_BLOCK=143741906
forge test --match-contract ArrowfarmForkVerificationTest -vv

# 3) Broadcast — NOT RECOMMENDED (NO-GO: keeper-only gate). Only with double override:
export PRIVATE_KEY="<key-in-env-only>"
export BROADCAST_RPC_URL="https://rpc.mainnet.chain.robinhood.com"
# STAGE=deposit (default) buys SPCX and deposits; attacker can then only hold and wait.
CONFIRM_BROADCAST=YES ACKNOWLEDGE_NO_GO=YES_I_UNDERSTAND_KEEPER_GATE ./submit.sh --broadcast
# Later, ONLY after observing keeper harvest + >1 hour (lockedProfit()==(0,0)):
STAGE=exit CONFIRM_BROADCAST=YES ACKNOWLEDGE_NO_GO=YES_I_UNDERSTAND_KEEPER_GATE ./submit.sh --broadcast
```

Dry-run expected output (fresh block 143748077, 2026-12-22 ~01:15Z; exact pin logs in
`evidence/broadcast_dryrun.log`):
```
preflight: chain_id=4663 fees0=1424516335406607818 fees1=188586344 lastHarvest=1796340899
isCalm=true depositFee_bps=20 keeper=0xa7B4... isRebalancer=true
USDG_in 350000000
SPCX_out 2280196942118836552
preview_shares 351687096; preview_amount0 2280196942118836552; preview_amount1 0
shares_after_deposit 351687096
NO-GO: keeper must call harvest before profit exists; attacker cannot trigger it.
```
Pinned fork at block **143741906** (`evidence/fork_poc_and_controls.log`):
```
test_fresh_jit_spcx PASS gas 3,617,205
fees0 before 1424516335406607818; fees1 before 188586344; lastHarvest 1796340899
buy 350e6 USDG -> 2.286846446387294368 SPCX; shares 351,692,215; share fraction 1446 bps
keeper harvest: lockedProfit 1.343345649539072142 SPCX + 178.643718 USDG
after +3601s lockedProfit 0,0; withdrawAll -> 0.538421256262537968 SPCX + 24,972.197115 USDG
sell SPCX -> +82.326185 USDG; final USDG 25,054.520900 vs 25,000 => net +$54.520900
test_control_random_harvest_reverts PASS (custom error 0xea8e4eb5; rebalancer keeper=true random=false)
test_control_deposit_does_not_harvest_and_early_exit_negative PASS: lastHarvest unchanged,
lockedProfit 0,0 after deposit; early exit net -1,029,535 raw (-$1.029535)
```

## Preflight checks / abort conditions

`run.sh` aborts if:
1. `RPC_URL` missing or chain id ≠ 4663.
2. Vault runtime codehash ≠
   `0x490705fe2af134526d2a08f804c534e11eff8ac2ea4f48aa0e7defb339e462fd`, or strategy proxy
   codehash ≠ `0x9e139ba5d2ce32d103b190f3ae2dc5645f7dd5e0f547e96a41b95a6a693dad82`.
3. `fees0 == 0` or `fees1 == 0` (no pending fees left).
4. Dry-run without `SENDER`.
5. Broadcast without `CONFIRM_BROADCAST=YES`, without
   `ACKNOWLEDGE_NO_GO=YES_I_UNDERSTAND_KEEPER_GATE`, without `PRIVATE_KEY`, or with
   `BROADCAST_RPC_URL` chain id ≠ 4663.

Script also checks vault codehash, `strategy()==STRAT`, `depositFee()==20`, SwapRouter02 has
code, `STAGE` is deposit/exit, sender has USDG (deposit) or vault shares >0 (exit), preview
shares >0. Script reverts if swap output 0/received SPCX 0.

## Private mempool / MEV route (Robinhood Chain)

- Robinhood Chain is an Arbitrum Orbit L2 with a sequencer feed and **no public pending
  transaction mempool** like Ethereum L1; transactions are submitted directly to the
  sequencer RPC `https://rpc.mainnet.chain.robinhood.com` (or another provider/own node) and
  ordered by the sequencer (optional **Priority Gas Auction** tips exist, per Robinhood/Arbitrum
  docs; not needed for this flow). No Flashbots/MEV Blocker/private bundle endpoint is
  documented for Robinhood Chain; default `BROADCAST_RPC_URL` is the direct sequencer.
- **Copycat/front-run analysis:** for the deposit stage, there is nothing to steal from a
  pending swap/deposit: the attacker is simply buying SPCX and depositing into the public
  vault; other JIT bots could also deposit before the same keeper harvest and dilute the
  attacker's share (unpermissioned public vault). For the exit stage, `withdrawAll` burns the
  attacker's own shares to the attacker; a searcher cannot redirect payout (vault pays
  `msg.sender`). The only race is **who is holding shares when the keeper harvests**; since
  attacker cannot predict/trigger the keeper, a competing JIT bot can deposit later and steal
  a slice. This is one more reason the gate is not actionable; no private-mempool protection
  for the keeper ordering exists to the attacker.
- Mitigation for any real interaction: direct sequencer/private RPC provider, single
  transaction per stage, set `MIN_SPCX_OUT`/`MIN_USDG_OUT` slippage floors (script defaults 0
  only for simulation; set nonzero in broadcast).

## Cross-chain funding / repatriation (Ethereum treasury ↔ Robinhood Chain)

- **ETH → Robinhood gas ETH:** Relay quote 0.01 ETH → **0.009979762436672441 ETH** on
  Robinhood (requestId `0x179790144721d6aa42799abdfcc04753ea1a69833eb311ed10a6ac544f32f758`),
  fill ~1 s, total impact -$0.029929 (-0.20%), L1 gas 0.000005098631581248 ETH (~$0.008).
  Robinhood native gas is ETH, so same asset; canonical Arbitrum bridge deposit via the
  Delayed Inbox is trustless (~10 min) and a fallback.
- **ETH/USDG → Robinhood USDG (principal):** Relay quote 350 USDG (Ethereum
  `0xe343167631d89B6Ffc58B88d6b7fB0228795491D`) → **349.907243 USDG** on Robinhood
  (requestId `0x17979014511f4073eed78d8579093acab1adf49dd8d2aaea1d69c7c1e69fac38`), fill
  ~1 s, total impact **-$0.114095 (-0.03%)**, L1 gas 0.000012632526684992 ETH (~$0.019),
  relayer fee 0.092757 USDG. This is the capital acquisition route; 350 USDG is needed to
  buy 2.2868 SPCX. Fallback: bridge ETH/USDG via canonical Arbitrum bridge (~10 min) then
  swap on Robinhood Uniswap V3 pool, or use LayerZero OFT/Stargate/CCIP partners documented
  at docs.robinhood.com/chain/bridging (USDG is an OFT per docs).
- **Robinhood USDG → Ethereum ETH (profit):** Relay quote 54.589477 USDG →
  **0.036798017800546175 ETH** on Ethereum (requestId
  `0x17979014152366de6a0d995d9ac9275dfba802905661146b507ba5e98435ffd4`), fill ~4 s, total
  impact **-$0.152238 (-0.28%)**, origin gas 0.0000022603240296 ETH (~$0.003), relayer fee
  0.079807 USDG. Scaling 54.5209 USDG gives ~$54.37 before execution gas, ~$54.26 net.
  Fallback: canonical Arbitrum/Robinhood withdrawal is **7-day challenge + L1 claim**
  (docs.robinhood.com/chain/bridging; trustless but slow and L1 gas); Relay/Across/CCIP/
  Stargate are faster partner routes. Hold USDG on Robinhood if all routes fail.
- **Net repatriated value if keeper harvests:** ~$54.26 after execution gas and Relay
  bridge. **At current state (no keeper trigger): expected now $0; early exit -$1.03.**
- **Minimum capital:** 350 USDG principal + ~$0.13 acquisition bridge impact/L1 gas + ~$0.11
  Robinhood execution gas ≈ **$350.25**; optional 0.01 ETH gas buffer ($14.88 quote, mostly
  unspent) keeps peak working balance ~$365, still under the $500 budget.

## Rollback / failure plan

- `STAGE=deposit` mints vault shares to the attacker; if keeper never harvests, call
  `STAGE=exit` immediately: `withdrawAll` + sell SPCX returns ~$348.97 (loss -$1.03) plus
  gas; no lock prevents exit, but exit before harvest captures no fees. If SPCX price falls
  while holding, loss scales with exposure (~$350 notional); hedge or use smaller size only
  if you accept the keeper-risk.
- If deposit tx reverts: only gas lost (~$0.02-0.1); approvals remain but can be reset;
  USDG remains in sender wallet.
- If keeper harvest occurs during your hold but you miss the +1h window, lockedProfit remains
  in vault; a second harvest could relock new fees; wait until `lockedProfit()==(0,0)` before
  `STAGE=exit` to withdraw full unlocked value. If another JIT depositor arrives before
  harvest, your pro-rata share falls; there is no way to prevent dilution.
- After `withdrawAll`, if the USDG swap fails/price moves, SPCX stays in wallet; sell later
  or use another pool; never use a public-mempool swap on a thin pool without slippage floor.
- If you mistake the keeper address or call `harvest` yourself as a non-rebalancer, tx
  reverts; loss gas only. Do not include a keeper-key action in your broadcast package.

## Verdict reminder

**NO-GO.** Conditional max on a keeper harvest is **+$54.26 net** on ~$350.25 capital, but
the trigger is privileged keeper-only (`StrategyFactory.rebalancers`), stale for 18.07 days at
pin, not permissionlessly manufacturable; early exit loses $1.03 + gas and holding exposes
~$350 to price/IL. Expected net now = **$0**. Do not broadcast unless you explicitly accept
indefinite keeper timing risk and the possible full principal price exposure.
