# BOT Oracle — permissionless operator registration + stale-request `fulfill()` lets anyone steal escrowed request fees and escape slashing

- **Campaign:** `remaining-defi-categories` (Phase 6, Wave 35, Agent 5)
- **Target:** BOT Oracle (`bot-oracle`, queue rank 1708, category Oracle, track `chain-infra`)
- **Chain:** BOT Chain mainnet, chain ID **677** (native BOT, 18 decimals)
- **Verdict:** **EXTRACTABLE — HIGH**
- **Pinned block:** BOT Chain `35244394` (timestamp `1798417888`, 2026-12-28 00:31:28 UTC)
- **Primary value-holding contracts:** Coordinator proxy `0x9A39fc7A9385F820CC9820E291519762DA0720a3`; OperatorRegistry proxy `0xfC059C84744843B1651bfa414D5500c0dF8Ca9D1`
- **PoC:** `research/campaigns/remaining-defi-categories/waves/wave_35/work/bot-oracle/fuzz/test/BotOracleExploit.t.sol`
- **CI evidence:** GitHub Actions run `52199175170` (job `poc`, conclusion `success`); artifacts `research/campaigns/remaining-defi-categories/waves/wave_35/work/bot-oracle/ci-artifacts/run-52199175170/`; log `.../audit-ci-w35-bot-oracle-poc/ci-run-poc.log`

## 1. Deployment / discovery summary

DefiLlama lists BOT Oracle on **BOT Chain** only, `module: bot-oracle/index.js`, TVL $0.90–$3. Full discovery used the DefiLlama protocol/adapter, the protocol dashboard (`bot-oracle-app.netlify.app`), the official repo `DruxAMB/bot-oracle` (contracts, SPEC.md, frontend), BOTScan (Blockscout), and BOT Chain RPC `https://rpc.botchain.ai`. All core implementations are source-verified and the Blockscout runtime source is byte-identical to the repo `contracts/src/*.sol` files.

**Current v3 UUPS proxies (mainnet 677):**

| Role | Proxy | Implementation | Impl runtime | Runtime sha256 |
|---|---|---|---:|---|
| OracleCoordinator v3 | `0x9A39fc7A9385F820CC9820E291519762DA0720a3` | `0x3B088943AD69B6fCf518F2159e274564B77aE879` | 8,964 B | `60c7700c579ffbbb36f250f37c2d0ed68d6d491229dd2ada2572af4c7a59adad` |
| OperatorRegistry v3 | `0xfC059C84744843B1651bfa414D5500c0dF8Ca9D1` | `0x8301DDD175ABfEaD18a3a3755debFB5D52Cc05d2` | 5,702 B | `361a8add99d2e0a515cd0c2eb4da0e0f539fc1877895840436c081dd899dd34f` |
| ModelRegistry v3 | `0x2e0b0D45DF4a9867e8E5F1e07d04076a5815CfCd` | `0xAC55E0DC898b479f2a127028f0D7661db4729c9A` | 3,905 B | `49eb3e4f9f5fab7bb844bae0f469593268892a719c9433ca1dd07d9d0089125b` |
| Sentinel v3 | `0xBBDB7DE59E7eB67AFAF76FCcc32575A54166213E` | `0xDB837140Ee8f4F37A665A0FB049eF65674aBcfE1` | 6,399 B | `af0a93edc37a69b5286de2cfeff5f21838412fa1cb6d970dddcb96dfab5dcc58` |

**Superseded v1 mainnet contracts (same deployer, all zero balance at pin):** ModelRegistry `0x1C8695E71faB85fFdd4C0c5ac588Ef6a3EFF5B62`, OperatorRegistry `0x6bbf22FD91d8869C2B446a5E9CD9592c61Ab64D8`, OracleCoordinator `0x8f487264E1B183F588CAc678D000754D3bd9B07E`, Sentinel `0x2ca8743230F189e72A137AB5EfF3341Be3f35023`. v1 coordinator `nextRequestId = 9`, `accruedProtocolFees = 0`, ETH balance 0; inert.

All 13 oracle-family contracts were created by deployer EOA `0xb8a5B87fbE0130717cE57d8C0fD7cD479227Dd03` (nonce 423) between blocks 25,647,072 and 25,665,025; implementation initializers have `_initialized = type(uint64).max` (`_disableInitializers`), and proxy initializable version is 2. The deployer also created 8 unrelated app contracts later (blocks 28,047,832–28,047,992: AgentID, ProofOfAI, CreatorTips, BOT Badge proxies/implementations); none is an oracle-family code cluster. Lineage is in `addresses/bot-oracle.json`.

**Live state at block 35244394:**

- Coordinator proxy: `owner = 0xb8a5…Dd03`, `models = 0x2e0b…CfCd`, `operators = 0xfC05…a9D1`, `treasury = 0xaf59B12ea11914A0373ffbb13FF8b03F8537C599`, `protocolFeeBps = 1000` (10%), `requestTimeout = 3600`, `challengeWindow = 86400` (24h), `challengeBond = 0.01 BOT`, `minCallbackGas = 50000`, `maxCallbackGas = 1000000`, `nextRequestId = 147`.
- Coordinator ETH balance: **0.160600000000000000 BOT**; `accruedProtocolFees = 0.070600000000000000 BOT`; the remaining **0.090000000000000000 BOT** is escrow for **5 stale Pending requests (IDs 101–105, 0.018 BOT each)**: exact reconciliation `0.1606 = 0.0706 + 5 × 0.018`.
- Requests 101–105: `status = Pending (0)`, `fee = 18,000,000,000,000,000 wei`, `callbackContract = 0`, `requester` = five distinct historical EOAs, `createdAt` = `1791666992, 1791667417, 1791667610, 1791667661, 1791667697` — at pin (`1798417888`) they have been timed out for ~78 days (`block.timestamp > createdAt + requestTimeout`).
- OperatorRegistry: `minStake = 0.1 BOT`, `unbondingPeriod = 3600` (1h), `slasher = Coordinator`, `operatorCount = 1`, `operatorList(0) = owner` with 0.1 BOT stake. `requestUnstake` / `withdrawStake` / `register` are public.
- ModelRegistry has three active models from the deploy config; prices are 0.01/0.02/0.05 BOT; no special value.
- Sentinel balance 0; last tick / report in October 2026; not relevant to the live escrow.

## 2. Root cause (three coupled permission/state bugs)

1. **Permissionless operator registration.** `OperatorRegistry.register(string)` (verified source `OperatorRegistry.sol:64-76`) only requires `msg.value >= minStake` and `op.stake == 0`. `isActiveOperator` (`OperatorRegistry.sol:78-80`) is simply `stake >= minStake && unstakeRequestedAt == 0`. There is no allowlist, no single-operator restriction, no node endpoint validation, and no admission role, even though the v1 design (SPEC / comments) describes one staked operator. The role is therefore **permissionlessly obtainable** for 0.1 BOT of recoverable stake.
2. **`fulfill()` accepts timed-out requests forever.** `OracleCoordinator.fulfill(requestId, output)` (`OracleCoordinator.sol:164-185`) checks only `operators.isActiveOperator(msg.sender)` and `r.status == Pending`. It does **not** check `block.timestamp <= r.createdAt + requestTimeout` and does not verify `output` in any way (the operator is trusted to run inference). It marks the request `Fulfilled`, credits `cut = fee * protocolFeeBps / 10_000` to `accruedProtocolFees`, and `_pay(msg.sender, fee - cut)` (90% of fee) to the caller. `refundIfTimedOut` makes the same requests refundable to the requester, but a registered operator can race it and claim 90% of the fee with fabricated output.
3. **Operator stake can be withdrawn before the challenge window closes / while disputed.** `OperatorRegistry.withdrawStake()` (`OperatorRegistry.sol:91-101`) only requires `unbondingPeriod = 3600` seconds (1 hour) elapsed; it never checks pending requests, unresolved disputes, or that `challengeWindow = 86400` has elapsed. `resolveChallenge` is `onlyOwner` and slashes `r.operator` stake up to `r.fee` + `challengeBond`; once stake is withdrawn, `slash()` caps at `op.stake = 0` and becomes a no-op. An attacker can fulfill, immediately `requestUnstake()`, wait 1 hour, call `withdrawStake()` to recover the full 0.1 BOT, and then any challenge is unbacked. Only a challenge **and** arbitrator resolution inside the first hour can slash the attacker.

The three bugs compose: register (0.1 BOT) → fulfill the five 78-day-old Pending requests with forged output → receive **0.081 BOT** (90% of 0.09 BOT escrow) → requestUnstake → after 3600s withdraw the 0.1 BOT stake → keep the fees even if later challenged.

## 3. Path and before/after state (fork at block 35244394)

1. Attacker EOA `0xA11CE` calls `OperatorRegistry.register("attacker-node")` with `0.1 BOT`. `operatorCount: 1 → 2`, `operatorList(1) = attacker`, `isActiveOperator(attacker) = true`.
2. For `id = 101..105`: attacker calls `OracleCoordinator.fulfill(id, "attacker-forged-unverified-output")`. Each call sets `status Pending → Fulfilled`, `fulfilledAt`, `outputHash = keccak256("attacker-forged-unverified-output")`, `operator = attacker`, and pays `0.0162 BOT` (`90%`) to attacker. Total fee stolen: `5 × 0.0162 = 0.081 BOT`; protocol cut accrues `5 × 0.0018 = 0.009 BOT`; requesters receive nothing.
3. Attacker calls `OperatorRegistry.requestUnstake()`, warps 3,600s, calls `withdrawStake()`, recovering the 0.1 BOT stake. Net wallet change (excluding gas): **+0.081 BOT**.
4. If a challenger disputes one of the fulfilled requests after the attacker unstaked (still inside the 24h challenge window), `owner` calling `resolveChallenge(id, true)` calls `operators.slash(operator, fee, requester)` and `operators.slash(operator, bond, challenger)`. With `op.stake = 0`, both slashes are no-ops; the requester's `0.018 BOT` is not refunded. The fork test asserts this exact state.

**Pinned before/after:**

| Quantity | Before (block 35244394) | After exploit (unprivileged attacker) |
|---|---:|---:|
| Coordinator ETH balance | 160,600,000,000,000,000 wei (0.1606 BOT) | 160,600,000,000,000,000 − 81,000,000,000,000,000 = 79,600,000,000,000,000 wei (0.0796 BOT) |
| `accruedProtocolFees` | 70,600,000,000,000,000 wei | 79,600,000,000,000,000 wei (+0.009 BOT cut) |
| Pending request escrow | 90,000,000,000,000,000 wei (IDs 101–105) | 0 wei (all marked Fulfilled) |
| `requests[101..105].status` | 0 (Pending), `operator = 0` | 1 (Fulfilled), `operator = attacker`, forged `outputHash` stored |
| OperatorRegistry `operatorCount` | 1 | 2 (attacker added; stake later withdrawn to 0, `listed = true`) |
| OperatorRegistry ETH | 100,000,000,000,000,000 wei | 100,000,000,000,000,000 wei before unstake; back to 0 stake for attacker after withdrawal |
| Attacker balance (funded 1.0 BOT, excluding gas) | 1.000000000000000000 BOT | 1.081000000000000000 BOT after stake recovery (**+0.081 BOT**) |

The CI PoC logs:
```
stolen_fees_wei: 81000000000000000
attack_gas_used: 921212
gas_cost_wei_at_20gwei: 18424240000000000
net_profit_wei_before_usd: 62575760000000000
```
It also passed the pinned-state test and the challenge-escape test (`requester_refund_wei: 0`, `unstaked_while_disputed_wei: 100000000000000000`).

## 4. Economics / extractability

- **Gross value available at pin:** `0.090 BOT` escrow for requests 101–105; attacker as a 90%-paid operator captures `0.081 BOT`.
- **Gas:** BOT Chain gas price at pin/CI `20 gwei` (`20,000,000,000 wei`). Historical on-chain receipts: `register` gas used ≈ 144,962; no-callback `fulfill` ≈ 119,011 each; fork/test measurement for the full sequence (register + 5 fulfills + requestUnstake + withdrawStake, including cheatcode overhead) = 921,212 gas → `0.01842424 BOT`. The on-chain-only cost is even lower (~0.015–0.017 BOT).
- **Net:** `0.081 − 0.01842424 = 0.06257576 BOT` net positive. At the BOT price implied by DefiLlama TVL (`$0.90 / 0.2606 BOT ≈ $3.45/BOT`, BOTScan ~$3.38) the net is ≈ **$0.21**. Even fulfilling only one request yields `0.0162 BOT − ~0.007 BOT gas ≈ +0.009 BOT` positive.
- **Capital lockup:** 0.1 BOT (~$0.34) for exactly `unbondingPeriod = 3600s`, fully recoverable.
- **Gate / risk:** The only way to stop the attacker is (a) someone calls `refundIfTimedOut` on all 101–105 before the attacker's `fulfill` (already pending ~78 days without refund), or (b) within **1 hour** of fulfillments: a challenger posts the 0.01 BOT bond **and** the owner EOA actively calls `resolveChallenge(id, true)` before the attacker's `withdrawStake`. The owner EOA (`0xb8a5…Dd03`) has been inactive for ~15–16 days before the pin (last coordinator tx block ~31,451,604 vs pin 35,244,394), and the requests have been stale for ~78 days. If a challenge is filed after the attacker withdraws stake (still within the 24h challenge window) or the owner does not resolve within the first hour, slashing returns 0 and the attack succeeds. Confidence **HIGH**.
- **Fix direction:** allowlist operators (or single-operator ownership), reject `fulfill` after `requestTimeout` (timed-out requests only refundable), and make `unbondingPeriod >= challengeWindow` plus block `withdrawStake`/`requestUnstake` while any request/dispute is open; snapshot `challengeBond` per request.

## 5. Reproduction

```bash
cd research/campaigns/remaining-defi-categories/waves/wave_35/work/bot-oracle/fuzz
forge test --match-path test/BotOracleExploit.t.sol -vv
```

Expected: 3 tests pass — `test_pinned_state_and_stale_requests`, `test_exploit_permissionless_operator_steals_stale_escrow`, `test_exploit_stake_can_escape_challenge_via_unbonding`. The test pins BOT Chain block `35244394` through `https://rpc.botchain.ai`, uses `vm.prank` for the unprivileged attacker, and only models attacker funding via `vm.deal`; no admin/owner role is used except the challenge-escape test's documented post-attack owner resolution, which fails to recover funds because the stake is gone.

CI reproduction: `bash ci/ci_heavy.sh --wave 35 --slug bot-oracle --job poc --timeout 30 --command 'cd fuzz && forge test --match-path test/BotOracleExploit.t.sol -vv'` (run `52199175170`, success).

## 6. Skills contributions

- **nemesis-auditor (Feynman ↔ State loop):** Feynman pass asked why `fulfill` has no timeout check while `refundIfTimedOut` does, and why `register` has no allowlist despite the single-operator design; State pass mapped coupled pairs `requests[id].status ↔ coordinator balance/accruedProtocolFees`, `operators[msg.sender].stake ↔ isActiveOperator` and `operator stake ↔ pending dispute/challengeWindow`, exposing the missing `requestTimeout` guard in `fulfill` and the 1h `unbondingPeriod` vs 24h `challengeWindow` gap. Back-and-forth loop converged on the composed attack.
- **state-inconsistency-auditor:** Enumerated mutations of `requests` (request/fulfill/refund/challenge/resolve) and `OperatorRegistry.operators` (register/requestUnstake/withdrawStake/slash). Found `fulfill` accepts Pending requests after timeout (state `Pending` persists indefinitely), `status=Disputed` does not block `requestUnstake/withdrawStake`, and `resolveChallenge` reads live `challengeBond` instead of per-request snapshot (admin-only, noted as secondary).
- **feynman-auditor:** Verified no hidden guard in `operators.isActiveOperator`, `OperatorRegistry.register`, or proxy/implementation upgrade paths; checked that `nonReentrant`/CEI and callback failure handling do not mitigate the operator-fee path; independently confirmed the PoC assertions and economic net via fork execution.
