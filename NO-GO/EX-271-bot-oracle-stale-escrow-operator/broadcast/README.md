# EX-271 broadcast package — BOT Oracle permissionless operator + stale `fulfill()` escrow sweep

**Verdict: NO-GO** (`no_go`). Five stale Pending requests 101–105 hold **0.09 BOT** escrow; an
unprivileged EOA can register as an operator with 0.1 BOT stake, fulfill all five with forged output
and receive 90% = **0.081 BOT**, then recover the stake after 3600s unbonding. At pin `35483527`,
BOT ≈ $3.38283 (BOTScan) this is **$0.2740 gross** and **~$0.199 local net** after all-in gas
(1,106,250 gas × 20 gwei = 0.022125 BOT = $0.0748); local BDEX exit nets ~$0.207. Official BOT
Chain bridge requires outbound > **10 USDT** with min **1 USDT** fee (live reads), so ETH-treasury
realizable value is **$0.00**. Finite one-shot escrow (`nextRequestId` unchanged 147 for 2.08 days;
no recurring requests), far below $5. **Do not broadcast.**

## Contents

| File | Purpose |
|---|---|
| `foundry.toml` | Solidity 0.8.30, Cancun, no external libs (minimal Vm interface). |
| `test/Ex271Fork.t.sol` | 4 fork tests at pin `35483527`: pinned state/request/invariants, full exploit + stake recovery, negative control non-operator/revert + permissionless refund race, challenge-escape after unbonding. |
| `script/Ex271Exploit.s.sol` | Guarded Forge script: `PHASE=phase1` registers 0.1 BOT, fulfills 101–105 with forged output, requests unbonding; `PHASE=withdraw` withdraws stake after 3600s. Requires `CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX271`. |
| `unsigned_txs.json` | Unsigned calldata templates for register / 5× fulfill / requestUnstake / withdrawStake. |
| `run.sh` | Guarded launcher. Default dry-run preflight + fork test; broadcast requires `--broadcast`, `CONFIRM_BROADCAST`, `PRIVATE_KEY`, `RPC_URL`, `PHASE`. |
| `submit.sh` | Wrapper: `--send` → `run.sh --broadcast`. Default dry-run. |

## Addresses (BOT Chain mainnet, chain id 677)

- RPC (public): `https://rpc.botchain.ai` — env `RPC_URL`; never embed key-bearing URLs.
- `OracleCoordinator` proxy `0x9A39fc7A9385F820CC9820E291519762DA0720a3` (impl
  `0x3B088943AD69B6fCf518F2159e274564B77aE879`, 8,964 B, sha256 `60c7700c…adad`)
- `OperatorRegistry` proxy `0xfC059C84744843B1651bfa414D5500c0dF8Ca9D1` (impl
  `0x8301DDD175ABfEaD18a3a3755debFB5D52Cc05d2`, 5,702 B, sha256 `361a8add…4f`)
- Owner/deployer EOA `0xb8a5B87fbE0130717cE57d8C0fD7cD479227Dd03` (nonce 423, inactive)
- Treasury `0xaf59B12ea11914A0373ffbb13FF8b03F8537C599`
- Stale Pending requests ids `101..105`, fee `0.018 BOT` each, created `1791666992..1791667697`
- Explorer: `https://scan.botchain.ai/address/0x9A39fc7A9385F820CC9820E291519762DA0720a3`

## Environment variables (names only)

| Variable | Required | Purpose |
|---|---|---|
| `RPC_URL` | all modes (default public BOT RPC) | BOT Chain RPC, chain id 677 |
| `PRIVATE_KEY` | broadcast only (dry-run optional for sender preflight) | funded EOA key; read inside script via `vm.envUint`; never printed |
| `CONFIRM_BROADCAST` | broadcast only | must equal `YES_I_UNDERSTAND_EX271` |
| `PHASE` | broadcast (`phase1` default / `withdraw`) | Phase 1 now; `withdraw` only after 3600s unbonding |

## Exact commands

```bash
cd execution-campaign/reports/EX-271-bot-oracle-stale-escrow-operator/broadcast

# 1) Dry-run (default): preflight + fork test at pin 35483527; no signing/broadcast
RPC_URL=https://rpc.botchain.ai ./run.sh
forge test --match-path test/Ex271Fork.t.sol -vv

# 2) Guarded broadcast (NO-GO; do not run unless auditing)
RPC_URL=https://rpc.botchain.ai PRIVATE_KEY="$PRIVATE_KEY" \
  CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX271 PHASE=phase1 ./submit.sh --send

# 3) Phase 2 after the logged withdraw_available_at (+3600s)
RPC_URL=https://rpc.botchain.ai PRIVATE_KEY="$PRIVATE_KEY" \
  CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX271 PHASE=withdraw ./submit.sh --send
```

## Expected output (pin 35483527, 2026-12-30T02:20:42Z)

- Fork test `test_pinned_state_and_stale_requests`: `nextRequestId=147`, `protocolFeeBps=1000`,
  `requestTimeout=3600`, `challengeWindow=86400`, `challengeBond=0.01 BOT`,
  `accruedProtocolFees=0.0706 BOT`, coordinator balance `0.1606 BOT`, registry balance `0.1 BOT`,
  operatorCount `1` (owner active), requests 101–105 Pending at 0.018 BOT each = `0.09 BOT` escrow.
- Exploit test: register 0.1 BOT → operatorCount 2; fulfill all five →
  `stolen_fees_wei=81000000000000000`; coordinator balance `0.0796 BOT`; `accruedProtocolFees=0.0796 BOT`;
  requestUnstake + warp 3600 + withdrawStake restores 0.1 BOT; logs `exec_gas_used: 918250`,
  `gas_cost_wei_at_20gwei: 18365000000000000`, `net_profit_wei_before_usd: 62635000000000000`
  (fork internal gas only; all-in EOA 8-tx estimate 1,106,250 gas → net 0.058875 BOT = $0.199).
- Challenge-escape test: operator withdraws 0.1 BOT while Disputed inside 24h window; owner
  `resolveChallenge(id,true)` returns `requester_refund_wei=0`.
- Negative control: direct fulfill by non-operator reverts; `refundIfTimedOut(101)` succeeds for anyone.

## Preflight / abort conditions

`run.sh` aborts on: chain id ≠ 677; `nextRequestId` ≠ 147; `minStake` ≠ 0.1 BOT; `unbondingPeriod`
≠ 3600; `accruedProtocolFees` ≠ 0.0706 BOT; coordinator balance < 0.1606 BOT; registry balance
< 0.1 BOT; implementation slots changed; any of requests 101–105 not Pending; broadcast without
`CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX271` or missing `PRIVATE_KEY`; script aborts if attacker
already staked/active, sender < 0.13 BOT, or unbonding not elapsed on withdraw. If any request is
refunded/fulfilled or coordinator balance changes, abort and re-derive.

## Private mempool / ordering / copycats

BOT Chain is an EVM L1 chain 677 with public Geth-compatible mempool and ~0.75s blocks (base fee 0);
no official Flashbots Protect / MEV Blocker / bloXroute / Merkle / Titan private relay documented.
Mitigation: submit phase 1 via a dedicated/own RPC or direct-to-validator endpoint if available;
state unchanged ~80 days; copycats can see `register`/`fulfill` and race `fulfill` or
`refundIfTimedOut` once public. Worst-case loss if front-run is gas only (~0.008–0.012 BOT ~$0.03–0.04),
not principal: 0.1 BOT stake recoverable after 1h via `withdrawStake`. Each refunded/fulfilled
request reduces gross by 0.0162 BOT.

## Rollback / exit plan

- If phase 1 reverts before register, no state change (gas only).
- If register lands but a fulfill reverts, continue remaining Pending ids or call `requestUnstake`
  then `withdrawStake` after 1h to recover 0.1 BOT stake; unfulfilled requests remain refundable.
- Stake locked exactly `unbondingPeriod=3600s`; withdraw at/after logged `withdraw_available_at`.
  If challenger posts 0.01 BOT after the 1h withdrawal, `slash` is capped at zero stake (no-op);
  requester refund is 0. After 24h challenge window no challenge is possible.
- Profit asset is native BOT; local exit WBOT/USDT V2 pair `0xdc7547…b98d` (465.584639 USDT /
  133.223155 WBOT, ~$931 TVL) quotes 0.081 BOT → 0.282056 USDT; BOT Chain bridge requires >10 USDT
  outbound with min 1 USDT fee; do not bridge dust. ETH-treasury net = $0.
