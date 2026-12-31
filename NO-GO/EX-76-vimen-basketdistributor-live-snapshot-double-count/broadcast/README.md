# EX-76 — Vimen `BasketDistributor` paginated-snapshot double count (Robinhood Chain, chainId 4663)

**Verdict: NO-GO NOW (`no_go`)** — the deployed V2 `BasketDistributor` bug is **real and fork-reproven**
at pinned block **143752595** (2026-12-22T01:29:58Z), but the VMAG distributor's USDG balance is only
**145,571 raw = $0.145571**, far below the fee-only break-even **$1.4478** (and ~**$3+** all-in with
constituent swap costs). The model that flips positive is a **future agent-only `BasketToken2.rebalance`
sweep** into the distributor: at a modeled pot of $2.00 the identical deployed-code attack pays
**890,372 raw USDG ($0.890372)** against a 30 bps mint fee worth **$0.644537** → **+$0.245952 before gas**
and **+$0.0979 after ~5.0M gas (~$0.148)**. The trigger is **not permissionless** (`rebalance()` reverts
`NotAgent` from non-agent; `setExcluded` reverts `NotAdmin`; fork-proven). Default mode is dry-run; the
script aborts unless pot ≥ `MIN_POT_USDG` (default $3.00) and the sender holds all 7 constituents.
Confirmation string: `YES_I_UNDERSTAND_EX76`.

## Bug path in deployed code (source verified; bytecode unchanged)

`BasketDistributor` at `0x6B67aa113f9668F926FFE1AcD63E25F32B80Ee93` (5,376 B;
runtime keccak `0xbc1b86c0e7666cbf86f519a1eef2f1f9e8c5ce5ed6dde4b4652e74ffa91d314d`, identical at
blocks 143000000, 143614000 and 143752595) snapshots paginated holders:

```solidity
for (uint256 i = cursor; i < end; i++) {
    address holder = basket.holderAt(i);
    if (excluded[holder] || _seen[cycleId][holder]) continue;
    _seen[cycleId][holder] = true;
    uint256 balance = basket.balanceOf(holder);   // LIVE balance, not a checkpoint
    if (balance == 0) continue;
    _holders.push(holder); _bals.push(balance); elig += balance;
}
```

`_seen` deduplicates only the **address**, not the economic balance. `BasketToken2` tracks holders
≥ `minShareBalance = 1e18` in a swap-remove/write-append registry (`_refreshHolder`). Attack sequence
(all permissionless calls packed atomically in `VimenAttack.attack`):

1. Mint `gross = 3.009027081243731194` VMAG → `net = 3.000000000000000001` to attacker A (30 bps fee
   0.009027081243731193 VMAG to feeRecipient). Transfer 1 VMAG to fresh L (L appended last: `[H, A, L]`).
2. `dist.startCycle()` fixes `pot = USDG.balanceOf(dist)`.
3. `snapshotBatch(1)` snapshots H; `snapshotBatch(1)` snapshots A (~2.000000000000000001 VMAG).
4. A transfers full balance to fresh B: A removed, last holder L is swap-moved behind cursor, B appended
   last (`[H, L, B]`, cursor=2); `snapshotBatch(1)` snapshots B with A's old balance; L is missed.
5. `distributeBatch(10)` pays H, A and B from inflated eligible `8.985000000000000002` (true `7.985...`).
   Attacker receives `4/8.985` of pot (44.52%) instead of fair `3/7.985` (37.58%).
6. Redeem B+L back to the 7 constituents and return USDG; only fee + gas + constituent acquisition friction is lost.

Fork proof at pin 143752595 (`test/ForkProof.t.sol`, 8 tests PASS):
- `test_deployedAttack_currentPot_negative`: pot 145,571 → payout **64,806 raw**, fee value
  **$0.644537439**, net before gas **-$0.579731**; after ~5.0M gas (~$0.14805) **≈ -$0.72777**.
- `test_deployedAttack_futureTrigger_pot2USD`: modeled pot 2,000,000 → payout **890,372 raw**,
  net before gas **+$0.245952**, after gas **+$0.097905**.
- `test_manual_doubleCount_sequence_pot2`: eligible **8.985000000000000002** vs fair
  **7.985000000000000001**, attacker payout **890,372** vs fair **751,408** (extra **138,964**).
- `test_negative_control_noDoubleCount_fairOnly`: same 3 VMAG setup without A→B transfer; eligible
  **7.985000000000000001**, payout **751,408** (no extra over fair; net before gas +$0.106871, negative
  after gas) — proves the double count is the source of the extra ~$0.139.
- `test_negative_control_non_agent_rebalance_reverts`, `test_negative_control_non_admin_setExcluded_reverts`,
  `test_negative_control_snapshot_when_idle_reverts`: trigger/admin gating proven.
- `test_negative_control_trench_fixed_distributor_source_check`: live registry invariants.

## Addresses (Robinhood Chain, chainId 4663)

| Role | Address |
|---|---|
| Vulnerable distributor (VMAG) | `0x6B67aa113f9668F926FFE1AcD63E25F32B80Ee93` |
| VMAG basket (`BasketToken2`) | `0x39b3B771D6fAbF4eFD775Ae090AfDdf14f82520F` |
| Canonical USDG (6 decimals) | `0x5fc5360D0400a0Fd4f2af552ADD042D716F1d168` |
| Existing holder H (only holder ≥1 VMAG) | `0x0a130D1b00aeCb498ad85dA19f60943cA62d0437` (4.985 VMAG) |
| VMAG feeRecipient | `0x659d5A6aA4017f034FBee9778B3541A2dcc17653` (0.072 VMAG, below minShareBalance) |
| VMAG agent (rebalance trigger; not attacker) | `0x3a25fDAfe4F4c9C4A13F7565b0Db1D7A1f9074f4` |
| VMAG curator / guardian | `0x0dde48393EeF2aDDf71Aa39a5D44602d4589a2F8` / `0xc93B74B490D1bDD71045766C90F1F743D0c356Be` |
| Distributor admin (Safe) | `0xc7aBc67fBB12B69240A4C213c39547C8a345Ec02` |
| BasketFactory2 / deployer | `0x1A3e4B71c58f77a995c1a4C7D76A4296CFDDd489` / `0x42E65A72AF9FeB459C2ab5CDfd506EAD18014bd8` |
| 7 constituents | AAPL `0xaF3D76f1834A1d425780943C99Ea8A608f8a93f9`, AMZN `0x12f190a9F9d7D37a250758b26824B97CE941bF54`, MSFT `0xe93237C50D904957Cf27E7B1133b510C669c2e74`, NVDA `0xd0601CE157Db5bdC3162BbaC2a2C8aF5320D9EEC`, GOOGL `0x2e0847E8910a9732eB3fb1bb4b70a580ADAD4FE3`, TSLA `0x322F0929c4625eD5bAd873c95208D54E1c003b2d`, META `0xc0D6457C16Cc70d6790Dd43521C899C87ce02f35` |

Explorer: https://robinhoodchain.blockscout.com/address/0x6B67aa113f9668F926FFE1AcD63E25F32B80Ee93

## Environment variables (names only)

| Name | Required | Meaning |
|---|---|---|
| `RPC_URL` | yes | Robinhood Chain RPC, chain id 4663 |
| `PRIVATE_KEY` | yes | Broadcaster key (env only; never commit/echo) |
| `MIN_POT_USDG` | no (default `3000000`) | Minimum distributor USDG raw (6 decimals) guard; $3.00 |
| `MIN_PROFIT_USDG` | no (default `100000`) | Minimum attacker USDG payout raw; $0.10 |
| `MIN_ETH_WEI` | no (default `500000000000000`) | Sender gas ETH float guard |
| `PRIVATE_RPC_URL` | broadcast only | Optional submission RPC; defaults to `RPC_URL` (no private relay) |
| `CONFIRM_BROADCAST` | broadcast only | Must be exactly `YES_I_UNDERSTAND_EX76` with `--broadcast` |

## Exact commands

```bash
cd execution-campaign/reports/EX-76-vimen-basketdistributor-live-snapshot-double-count/broadcast
export RPC_URL="https://rpc.mainnet.chain.robinhood.com"   # or any chain-id-4663 RPC
export PRIVATE_KEY="<your key>"                             # env only; never on CLI/files
./run.sh                                                    # DRY-RUN / preflight (currently ABORTS: pot $0.145571 < $3)
# For academic reproduction of the current negative-pot case only:
MIN_POT_USDG=145571 MIN_PROFIT_USDG=0 ./run.sh              # dry-run simulation
CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX76 ./run.sh --broadcast  # only when preflight passes (pot >= guard)
```

`submit.sh` is a guarded wrapper delegating to `run.sh` with identical gates.
The sender must hold the 7 constituent tokens for `getRequiredUnits(3009027081243731194)`; run.sh prints
`REQ token=... required=... senderBalance=...` and aborts if any are short. Acquire them before running.
Dry-run default: preflight checks chain id, distributor/basket/usdg wiring, phase Idle, `canStart()`,
holderCount==1/holderAt(0)==H, H not excluded, fee 30 bps, minShare 1e18, pot ≥ MIN_POT_USDG, sender ETH,
and all 7 constituent balances; then `forge script` simulates deploy + 7 approvals + atomic `attack()`.

## Expected output (at pin 143752595)

Preflight at current state should abort with:
```
ABORT: pot 145571 raw ($0.145571) < MIN_POT_USDG 3000000 raw. NO-GO: fee-only break-even ~$1.45; all-in ~$3+.
```
Fork reproduction (`test/ForkProof.t.sol`): current pot payout 64,806 raw / net -$0.579731 before gas;
modeled pot $2.00 payout 890,372 raw / net +$0.245952 before gas, +$0.097905 after ~5M gas; fair-only
control payout 751,408 raw. The historical real trigger was `Rebalanced` block 58,690,985 (2026-09-09
16:30:58Z) sweeping 616.325078 USDG, followed 16s later by cycle 1 (start 58,691,148; snapshots
58,691,171; paid 58,691,190) paying 616.333605 USDG to 2 holders with eligible 23.883 VMAG. Current
`pot()` storage is still stale 616,333,606 raw from that paid cycle; live USDG balance is 145,571 raw.

## Abort conditions (enforced by run.sh / VimenAttack)

- Chain id ≠ 4663; wrong distributor basket/usdg wiring; `VMAG.distributor != VDIST`.
- `phase != Idle(0)` or `canStart() == false` (timestamp < nextDistribution or zero balance).
- `holderCount != 1`, `holderAt(0) != H`, or H excluded (registry ordering changed; exploit sequence stale).
- `mintFeeBps != 30`, `minShareBalance != 1e18`.
- `USDG.balanceOf(VDIST) < MIN_POT_USDG` (default $3.00; NO-GO guard).
- Sender lacks any required constituent amount or < `MIN_ETH_WEI` gas float.
- `attack()` reverts atomically if pot < minPot, `profitUsdg < minProfit`, net minted ≤ 2e18, or any
  transfer/pull fails. Missing `--broadcast` or `CONFIRM_BROADCAST != YES_I_UNDERSTAND_EX76`.

## Cross-chain funding and repatriation (ETH treasury)

- **ETH → Robinhood Chain:** canonical Arbitrum Nitro Delayed Inbox `0x1A07cc4BD17E0118BdB54D70990D2158AbAD7a2D`
  `depositEth()` selector `0x439370b1`, ~10 min, L1 gas only (live estimate 92,957 gas ≈ $0.0081 at
  59.25M wei); bridge `0xDf8755334ce7A73cCF6b581C02eA649AE3E864b3`; fallback Across Ethereum ETH→Robinhood
  ETH: 0.001 ETH → 0.000995327693 ETH, fee 0.000004672307 ETH (~$0.0069, 2s, min 0.000338272 ETH).
- **Capital USDG acquisition (USDG6):** Across Ethereum USDC→Robinhood USDG6 live: 215 USDC → 214.843685
  USDG (fee 0.156315 USDC = 0.0727%, ~1s, min 0.500120 USDC); 1,000 USDC → 999.294231 USDG (fee
  0.705769 = 0.0706%); fallback Relay (~100 USDC→99.92 USDG in ~2s) or canonical bridge + Uniswap V3
  USDG/WETH 0.01% pool `0x52e65b17fb6e5ba00ed806f37afcd2daa50271ca` (~$8.04M reserve). Gas token ETH.
- **Robinhood Chain → ETH treasury:** Across USDG6→Ethereum USDC live: 1 USDG → 0.986051 USDC (fee
  0.013949 = 1.395% at tiny size, ~8s, minDeposit 0.500120 USDG); 890,372 raw ($0.890372) → 876,500 raw
  (fee 13,872 = 1.558%). Current payout 64,806 raw is rejected (`AMOUNT_TOO_LOW`; below minDeposit).
  Then mainnet Uniswap V3 USDC/WETH 0.05% pool `0x88e6A0c2dDD26FEEb64F039a2c41296FcB3f5640` (L1 gas ~$0.01).
  Fallback canonical 7-day withdrawal via Outbox `0xf0ce991ea4A0d2400A4AB49b20ae333f6Dce3DE9` + L1 claim
  gas, or Relay/LiFi/0x. At future pot $2.00: on-chain net after gas +$0.0979; after Across+swap
  (~$0.024) ≈ **+$0.074**, before constituent swap costs (~0.1-2%, which can erase it) → require pot ≥$3.

## Private mempool / front-running

Robinhood Chain is an Arbitrum Nitro L2 with a centralized sequencer and **no public pending-tx mempool
or known Flashbots/MEV-Blocker private relay**. Submit via official sequencer RPC
`https://rpc.mainnet.chain.robinhood.com/` or trusted private RPC (`PRIVATE_RPC_URL`); sequencing is FIFO.
`VimenAttack.attack` executes the whole mint→snapshot→transfer→distribute→redeem sequence in **one atomic
transaction**, so there is no mid-sequence insert/sandwich. Once a pot exists, a competing searcher could
submit an identical atomic attack first if they see/guess it; reduction: private/trusted RPC, pre-sign and
submit promptly after observing the trigger, or use a sequencer private orderflow endpoint if offered
(UNVERIFIED). Do not submit to a public mempool once pot is live.

## Rollback / partial-failure plan

- Preflight abort before `--broadcast`: no state change.
- `VimenAttack.attack` is atomic: any revert (pot below min, profit below min, registry changed, pull
  failure) rolls back mint/snapshots/transfers/redeems and leaves only gas spent; owner's constituent
  approvals remain (can revoke).
- If deploy succeeds but approvals/attack fail: ownership of deployed `VimenAttack` is sender; safe to
  reuse or abandon; no funds held by attack contract (it pulls constituents only inside `attack` and
  returns them in same tx).
- If attack lands with pot above min: constituents return to owner (minus floor rounding dust) and USDG
  profit is sent to owner; cycle phase returns Idle and nextDistribution updates to block.timestamp + 604800s
  (7 days), so a repeat requires another future pot accumulation.
- Worst-case loss: gas for deploy/approvals/attack ≈ $0.15 plus constituent round-trip swap fees/slippage
  (~$1-2 on ~$215) if owner exits stock positions; principal ~$214.85 is returned in-kind same tx.

## Files

- `README.md` — this file.
- `run.sh` — guarded preflight + dry-run/broadcast runner; chain-id check; confirmation gate.
- `submit.sh` — guarded wrapper delegating to `run.sh`.
- `foundry.toml` — solc 0.8.24, via_ir.
- `src/VimenAttack.sol` — atomic attack + L/B holder contracts, minPot/minProfit guards.
- `script/Exploit.s.sol` — Foundry script using `vm.startBroadcast(PRIVATE_KEY)`; preflight reads, deploy, approvals, attack.
- `test/ForkProof.t.sol` — 8 fork tests: current negative, pot-$2 positive, manual double-count/fair controls, trigger/admin revert controls.
- `unsigned_txs.json` — unsigned calldata templates (no keys).
