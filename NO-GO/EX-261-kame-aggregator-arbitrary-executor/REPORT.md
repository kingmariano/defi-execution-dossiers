# EX-261 — Kame Aggregator — Sei (chain 1329)

**Verdict:** NO-GO · **Category:** no_go
**Confidence:** MEDIUM · **State checked at:** 2026-12-30T02:15Z (Sei pin block 251600573, block hash `0x4d7db77e0a37ce4c997d928fa10a8dcd31cfea25a15eb2c1c39f03654e7fcf3e`)
**Dossier:** `extractables/executable_now/EX-261-kame-aggregator-arbitrary-executor.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

The Kame `AggregationRouter` v1/v2 arbitrary-`executor` bug is still present in the deployed, unchanged bytecode and is re-proven on a fresh-pin fork: a synthetic victim with a standing approval is drained with zero principal via `swap` (`executor=token`, `executeParams=transferFrom(victim,attacker,amount)`). **However, at fresh Sei pin 251600573 all six residual victims from the dossier (WETH, YAKA, two WSEI, two MILLI) have balance 0**: they were swept together in single tx `0x6e847c89…a35b` at block **251419354** (Multicall3 `0xca11…ca11`, recipient `0xa0b97e…bf53`). An Approval-log scan from dossier pin 251195029 to fresh pin found **0 new approvals** to v1/v2. Historical pre-drain maximum was only ≈ **$0.0579 gross / $0.0573 net** (< $5), and **current expected net is $0**; min capital is gas-only ≈ $0.00058. NO-GO: all residual value is already drained (and even before drain it was far below $5).

## 1. Dossier re-derivation against live state

- **Deployment/code at fresh pin 251600573:** chain 1329; router v1 `0x1415E8eeC45DAE07E7bBdf57A88ea0a309233617` size 2,111 B keccak `0x228d5175…93d514d`; router v2 `0x14bb98581Ac1F1a43fD148db7d7D793308Dc4d80` size 2,097 B keccak `0x39f39338…90900a`; alt v2 `0x9B3Efd04E573cC674AaDb32679d6cCeE24502917` size 2,097 B keccak `0xa55b11e2…3f0c2590`; executor v3 `0xC9c26E80051392A2BFfa4bD7AF01Bb2525a605e3` size 15,214 B keccak `0x64b696c8…b6655dc` (clone `0xe8bf…dfa` same). All hashes equal dossier and source; owner of all routers is Arachnid CREATE2 deployer `0x4e59b44847b379578588920cA78FbF26c0B4956C` (locked). Router v2 native balance `12,395,875,736,223,585,727` wei (12.3958757 SEI) unchanged and not movable by `swap` (forwards only `msg.value`; `rescueFunds` onlyOwner = dead Arachnid).
- **Bug path:** verified source `AggregationRouter.swap(SwapParams)` does `params.executor.call{value: msg.value}(params.executeParams)` with caller-supplied `executor`/`executeParams`, no allowlist. Passing `srcToken=address(0)` skips `safeTransferFrom` (ETH sentinel `isETH()` with amount=0, msg.value=0), then calls `token.transferFrom(victim, attacker, amount)` as router; token sees router as `msg.sender`, spending the victim's standing allowance. V1 `minReturnAmount=1` is satisfied by token's `bool true` decoded as uint256 1; v2 has no min check. Fresh fork test `evidence/fork_test_fresh.log` (3 PASS) proves: known dossier victims drained/0; synthetic WETH/WSEI victim still drainable via both v1 and v2; locked router v2 balance unchanged; zero-allowance negative control reverts.
- **Fresh live state (raw `evidence/live_state_fresh.json`, `historical_transition.json`):**

| Victim/token | Balance @ dossier pin 251195029 | Balance @ 251419353 | Balance @ 251419354 | Balance @ fresh pin 251600573 |
|---|---:|---:|---:|---:|
| WETH `0x160345…42d8` / `0x8C18A9…d2Be` | 30,913,128,401,775 | 30,913,128,401,775 | 0 | **0** |
| YAKA `0x51121B…444b` / `0x8e4379…51E0` | 1,111,958,745,784,902 | 1,111,958,745,784,902 | 0 | **0** |
| WSEI `0xE30feD…e8C7` / `0x54df41…06a9` | 1,416,377,925 | 1,416,377,925 | 0 | **0** |
| WSEI `0xE30feD…e8C7` / `0xf15d03…5ea1` | 355,495,486,219,025,542 | 355,495,486,219,025,542 | 0 | **0** |
| MILLI `0x95597E…dBE1` / `0x5daBC0…5F0d1` | 38,195,261 | 38,195,261 | 0 | **0** |
| MILLI `0x95597E…dBE1` / `0x6A250f…2739` | 8,244,215,043 | 8,244,215,043 | 0 | **0** |

  - **Drain event (`evidence/drain_tx_analysis.json`, `drain_block_251419354.json`, `historical_transition.json`):** block `251419354` (`2026-12-29T01:45:16Z`, hash `0xadd42b5d…5029f9`) contains one tx `0x6e847c89a096e10191c05b81f215dc91c9b7e1d46d34baa21ef05ac05f39a35b` from `0xa0b97e96b2bf1aa1829c1dda949714a01de3bf53` to Multicall3 `0xca11bde05977b3631167028862be2a173976ca11`, gasUsed 2,797,591, status 1; receipt has 51 ERC20 Transfer events (44 senders, 14 tokens, all to `0xa0b97e…bf53`), including exact transfers of all six dossier victim balances above; 6 router v1 `Swapped` events + WETH/YAKA/WSEI/MILLI transfers from the victims. `eth_call` simulations of `swap(transferFrom(victim, attacker, balance))` at fresh pin return empty/revert because victim balances are 0.
  - **Approval scan (`evidence/approval_events_recent.json`):** `eth_getLogs` for `Approval(address,address,uint256)` with spender = router v1 or v2 from block 251195029 to 251600573 (2,000-block chunks, all 203 ranges × 2 routers) returned **0 events** and 0 errors. No new victim approved in that window.
  - **MILLI precompile:** local Foundry EVM reverts on MILLI `balanceOf` because token calls Sei precompile `0x1004`; live node `eth_call` returned 0 for both MILLI victims and receipt logs prove both were drained in block 251419354.
- **Difference table / dossier errors:**

| Item | Dossier at pin 251195029 | Live at pin 251600573 | Reconciliation |
|---|---|---|---|
| Victim balances (4 + 2) | nonzero, total 0.3554969 WSEI + 0.0000309 WETH + YAKA + MILLI | all **0** | **Drained at block 251419354** by tx `0x6e847c…a35b` (dossier stale; third party already executed) |
| Gross residual value | ≈$0.0596 (WETH $1582.45, WSEI $0.03005) | **$0 now**; pre-drain revalued at live prices ≈$0.05792 | dossier overstated by ≈$0.0017; both < $5 |
| Gas / net | 241,880 gas, net ≈+$0.0592 | gas cost ≈$0.00039 (4 victims) / $0.00058 (6 incl MILLI); net now $0 | gas price 55 gwei unchanged; value gone |
| Code/owner/state | code hashes 228d/39f3/a55b, owner Arachnid, v2 balance 12.3958757 SEI | identical | unchanged |
| MILLI | unverified in fork due precompile 0x1004 | live balances 0; drained in same tx; folder event | resolved via live `eth_call` + receipt logs |
| Sei price | WSEI ~$0.03005 | SEI $0.0290179 (WSEI ~$0.0290) | −3.4%; historical value lower |

## 2. Cross-chain funding and repatriation (ETH treasury)

- **ETH → Sei:** documented route Stargate v2 (LayerZero) ETH/WETH to Sei (`1:ETH-stargateV2-1329:WETH` seen in LI.FI filtered route) or Circle **CCTP v2** native USDC to Sei native USDC `0xe15fC38F6D8c56aF07bbCBe3BAf5708A2Bf42392`, then DragonSwap USDC→SEI for gas. Live exact quote **UNVERIFIED**: Relay quote returns `400 Destination chain 1329 not supported`; LI.FI returned `429 rate limit exceeded` (earlier response filtered candidate paths but required wallet link). Gas token SEI acquired by swapping bridged USDC/WETH on DragonSwap or CEX withdrawal; fallback CEX (Binance SEI/USDT) with KYC. Fixed bridge/CEX cost > $0.06 historical leg and > current $0.
- **Sei → ETH:** swap WETH/WSEI/YAKA to native USDC on DragonSwap (live pools: WSEI/USDC native `0xcca2352200a63ebA0aba2D40BA69b1d32174F285` TVL $4.05M, WETH/USDC `0x1E7ADE…BF2a` $39.7k, YAKA/WSEI $32.87; see `evidence/prices_and_exit.json`), then CCTP v2 native USDC to Ethereum or Stargate v2; fallback CEX or retain on Sei. Ethereum L1 claim gas + bridge fee exceed the historical $0.058 leg. Net repatriated value now $0; even pre-drain max $0.058 cannot cover fixed bridge costs.
- **Gas funding:** 0.01 ETH ≈ $15.41 via Relay/bridge quotes (Relay direct chain 1329 unsupported; use documented Stargate/CCTP or CEX) – >250× historical gross. Do not fund.

## 3. Private mempool / front-running

- Sei is an EVM L1 with ~400 ms blocks/single-block finality; no documented Flashbots Protect / MEV Blocker / bloXroute private endpoint for chain 1329. Mitigation: use an own/private RPC or direct validator endpoint, pre-simulate locally (fork test), submit one atomic tx, avoid publicizing calldata.
- Copycat analysis: victim balances and unlimited allowances are public; any observer can copy the exact `swap` calldata with its own recipient and race the tx. The transaction is atomic and profitable to steal; worst-case loss is gas only (~$0.0002–$0.0006 at 55 gwei) because no principal is posted. At fresh state there is no victim balance to copy.

## 4. Flashloan feasibility

| Hypothesis | Provider / asset / amount / fee / repayment | Verdict / math |
|---|---|---|
| 1. Atomic flashloan of required asset | Required token principal = **0**; exploit only needs gas (0.006–0.020 SEI ≈ $0.0002–$0.0006). No token acquisition or leverage. If one insisted: Sei EVM has no verified Aave V3/Balancer lender path needed here; a $0 borrow has $0 fee/repayment. | **Unnecessary (capital is dust)**: gas-only ≈$0.00039–$0.00058 << $500; no flashloan needed. |
| 2. Acquisition-only flashloan | The asset already sits in victim wallets under standing allowance; nothing is purchased. | **Not applicable**. |
| 3. LP/receipt/PT token flashloan | None held/required; drain transfers victim's ERC20 directly. | **Not applicable**. |
| 4. Flashloan + collateralized loop | No lending loop creates victim approvals/balances; responsible disclosure/revocation not attacker loop. | **Impossible/not applicable**; loops=0. |
| 5. Cross-chain / non-atomic variant | Each drain is a single same-chain atomic call; no lock/epoch/victim signature needed. Only funding gas is cross-chain (Stargate/CCTP/CEX) and non-atomic, costing >> profit. | **Atomic drain feasible but worthless now**; bridge funding impossible economically. |
| 6. Final determination | **Unnecessary**: zero token principal, gas-only $0.00058; all known residual balances 0. | `flashloan_feasible=false`, `flashloan_provider="unnecessary: zero token principal (gas-only ~$0.00058); residual balances now 0"`, `flashloan_fee_usd=0`. |

## 5. Minimum capital and loopability

- **All-in minimum:** gas-only. Six router calls historically used ~362,820 gas (4 victims 241,880 + 2 MILLI ~120k) × 55 gwei = 0.0199551 SEI ≈ **$0.000579** at SEI $0.0290179. If only four non-MILLI victims: 241,880 gas = 0.0133034 SEI ≈ $0.000386. Fits $500 easily; no token principal or flashloan fee. Funding from ETH treasury costs ≥ ~$1–$15 (bridge/CEX minimum) > any historical gross. Current minimum capital to attempt = gas-only, but profit is 0 (loss = gas).
- **Loopability:** **not loopable** (`loopable=false`, `loops=0`). Binding constraint: victim balances/allowances are one-shot and currently 0; a new approval requires an external victim action, not permissionless. No time-accruing/farm/epoch/referral stream. Stop condition: after one sweep per victim or when all approved balances are 0. No cumulative profit curve exists (one-shot residual, already swept).

## 6. Maximum profit and siblings

- **Live maximum:** **$0** at fresh pin 251600573 (all known victims 0; no new approvals since dossier pin). Historical pre-drain optimum at dossier pin (before block 251419354): WETH `0.000030913128401775 × $1540.045 = $0.047607`; WSEI `0.355496902596817467 × $0.0290179 = $0.010316`; YAKA `0.001111958745784902 × $0.0000009327 = $0.000000001`; MILLI `0x95597…` no DEX pair/exit = $0; **gross ≈ $0.057923**; gas 362,820 × 55 gwei = $0.000579; **net ≈ $0.057344** (< $5). Even dossier's optimistic $0.0596 was <$5.
- **Exit liquidity:** live DexScreener pools (`evidence/prices_and_exit.json`): WETH/USDC native `$39,707` TVL (WETH $1,540.045), WETH/WSEI `$13,083`, WSEI/USDC native `$4,050,985` (SEI ~$0.0290), YAKA/WSEI only `$32.87` (YAKA ~$0.0000009327; YAKA leg effectively $0). A $0.058 exit causes negligible slippage on deep pools, but liquidity is currently moot.
- **Sibling table:**

| Target | Chain | Address / code hash | TVL / live liquidity | Estimated extractable | Status / evidence |
|---|---|---|---:|---:|---|
| Kame AggregationRouter v1 | Sei 1329 | `0x1415E8…3617`, 2,111 B, `0x228d…514d` | same victims / 0 now; 0 native | $0 now (hist $0.058) | vulnerable, fresh fork PASS; all known victims drained |
| Kame AggregationRouter v2 | Sei 1329 | `0x14bb98…4d80`, 2,097 B, `0x39f3…900a` | 12.3958757 SEI locked | $0 | vulnerable path proven on synthetic; locked native unreachable; no live victim |
| Kame AggregationRouter v2 alt | Sei 1329 | `0x9B3Efd…2917`, 2,097 B, `0xa55b…2590` | 0 native; same logic | $0 | byte-diff only metadata; same owners/code path |
| Kame executors/other chains | Sei only | 8 executors, deployer EOA | n/a | $0 | DefiLlama lists Sei only; executors not needed for exploit |
| Other arbitrary-executor aggregators | multi | EX-219 GlueX, EX-266/267/268 etc. | different protocols | n/a | same bug class but distinct targets, not siblings/dupes |

- Caps: fixed victim balances (one-shot, now 0), gas, no scalable TVL. **Duplicates/overlap:** `pocs/INDEX.csv` contains only EX-261 for Kame; no other EX report mentions Kame Aggregator; no overlap with other keys/approval findings.

## 7. Timing, locks and maturity

- **Gate:** none. `swap` is permissionless; no role, signature, oracle, epoch, keeper or victim consent. Executable immediately for any wallet holding a token balance and allowance to v1/v2. The only gate is existence of a funded victim, which cannot be manufactured permissionlessly.
- **Locks/maturity:** none (`maturity_days=0`, no maturity date). **Dated calendar:** T0 preflight (chain 1329, router codehash, owner Arachnid, victim balance/allowance) → currently balance=0, **abort** (no tx, $0); if a new victim appears later: T0 exact block simulate fork/`eth_call` → submit single atomic `swap(v1/v2)` via private/own-node RPC → verify victim balance 0 and recipient token balance → swap to USDC/WETH on DragonSwap → bridge/CEX or keep. No way to shorten because no lock; no reason to wait because no live victim.

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract: router upgrade/change/revert, locked native | L | H | Code hash sizes/owner/Arachnid checks in run.sh and script; fresh fork test; revert loses gas only | Code immutable; owner dead; v2 12.3959 SEI unreachable |
| Smart contract: wrong selector/tuple encoding or zero balance | M | L | Fresh fork test + `eth_call` + unsigned calldata generated from verified ABI; script aborts if balance 0 | Gas loss only; no principal |
| Market: WETH/WSEI/YAKA/MILLI price or exit slippage; YAKA pool only $32.87; MILLI no pair | M | M | Deep DragonSwap pools for WETH/WSEI; treat MILLI/YAKA as $0 exit; historical max only $0.058 | Realizable value lower; verdict unchanged NO-GO |
| Execution: gas spike, RPC failure, wrong chain/nonce/key handling | M | L | chain-id 1329 check, dry-run default, env key only, private RPC, gas cap; worst case gas ~$0.0006 | Gas loss only |
| MEV/front-running: copycat copies public `swap` to steal victim tokens | H | H | Own/private RPC, pre-simulate, single atomic tx, do not publicize calldata; currently no victim | Copycat could win future residual; worst loss gas only |
| Bridge/repatriation: bridge fee/minimum, failed bridge, L1 mint gas, Sei quote unverified | H | M | Live `prices_and_exit.json`; quote APIs unsupported/rate-limited; fallback CEX or retain on Sei; do not fund for dust | Fixed bridge cost > historical $0.058; do not bridge |
| Regulatory/legal: token classification, sanctions/KYC on CEX exit | L | M | Permissionless on-chain self-custody; user confirms jurisdiction; small notional | CEX fallback may KYC/freeze; not legal advice |
| Counterparty/admin: Arachnid owner locked, third-party drainer already swept victims; admin keys | L | M | Live state confirms owner Arachnid; drain tx/recipient recorded; no reliance on third party | Historical value already taken by 0xa0b97e…; cannot recover |
| Token behavior: fee-on-transfer/blacklist/paused token; MILLI precompile dependency | M | M | Standard WETH/WSEI tested; MILLI checked via live eth_call/receipt; no new approvals scan | Some unknown token behavior could differ; no current victim |
| Worst-case loss (incl. gas/bridge): gas ~$0.0006 per tx if attempting; if user bridges 0.01 ETH (~$15.4) to fund Sei gas and fails/locks, up to ~$15.4 at risk vs $0 expected current profit; no principal posted | M | M | Do not broadcast/fund for zero residual; dry-run aborts; use pre-held gas only | Funding loss up to ~$15 if bridge used; otherwise gas dust |

## 9. Execution package

- Files: `broadcast/README.md`, `broadcast/foundry.toml`, `broadcast/run.sh`, `broadcast/submit.sh`, `broadcast/script/EX261Drain.s.sol`, `broadcast/test/EX261FreshFork.t.sol`, `broadcast/unsigned_tx.json`, `broadcast/calldata.txt`.
- Exact commands:
  - Dry-run preflight (no key): `cd execution-campaign/reports/EX-261-kame-aggregator-arbitrary-executor/broadcast && RPC_URL="${RPC_URL}" ./run.sh --dry-run` → checks chain id 1329, owner, victim balance/allowance, prints `ABORT: NO LIVE VICTIM BALANCE — … NO-GO, expected net $0` (exit 1 expected at current state; log `evidence/broadcast_dryrun.log`).
  - Fresh fork proof: `SEI_RPC="${RPC_URL}" forge test -vv` → 3 passed (`evidence/fork_test_fresh.log`), including synthetic victim drain on v1/v2 and negative control.
  - Broadcast (not advised; only for independently verified new victim): requires `PRIVATE_KEY`, `CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX261`, `ACKNOWLEDGE_NO_GO=YES_I_ACCEPT_ZERO_RESIDUAL`, optional `ROUTER_VERSION=v1|v2|v2_alt`, `TOKEN`, `VICTIM`, `AMOUNT`, `RECIPIENT` (must equal key address); `./submit.sh`. Script checks codehash, owner, balance, allowance; aborts otherwise, forces recipient=vm.addr(pk).
- Preflight expected/abort conditions: current victim balance 0 → abort before simulation/broadcast; wrong chain, codehash, owner, allowance, amount > balance, or missing flags abort. Private-mempool route: own/direct Sei node or private RPC, no public mempool submission; one atomic call.
- Rollback/exit: tx reverts atomically if token transfer fails (gas only); after success swap tokens on DragonSwap to native USDC, then CCTP v2/Stargate or CEX; no multi-step partial state risk.

## 10. Verdict and reasoning

**NO-GO (`no_go`)**, confidence MEDIUM. Decisive verified blockers: (1) all six dossier residual victims have **balance 0** at fresh pin 251600573; they were drained in transaction `0x6e847c89…a35b` at block **251419354** (all six exact transfers to `0xa0b97e…bf53`); (2) no Approval events to router v1/v2 occurred between dossier pin 251195029 and fresh pin; (3) current extractable value = **$0**, and even the historical pre-drain maximum was only **$0.0579 gross / $0.0573 net**, far below the $5 GO threshold; (4) router v2's 12.3959 SEI is owner-locked (Arachnid) and not reachable via `swap`. **What would flip:** a new Sei wallet with standing v1/v2 allowance and a token balance whose net exit value after gas/bridge is ≥$5 (discoverable via indexed Approval logs + live balances); the script would then be executable atomically, but current state shows none. Confidence MEDIUM because a full historical Approval-log scan from router deployment block 153007439 was not possible under the 2,000-block `eth_getLogs` cap (49k chunks); known victims are drained and the drainer's sweep covered 44 senders/51 transfers/14 tokens including all six, but an undiscovered older approval with residual balance is not strictly excluded. Residual caveats: MILLI precompile checked via live `eth_call`/receipt rather than local fork; exact Sei bridge quote UNVERIFIED (Relay unsupported, LI.FI rate-limited).

## 11. Evidence index

- `evidence/live_state_fresh.json`, `raw_block_and_params.json` — fresh pin 251600573 header/hash/time/gas/chain id, code sizes/keccak, owner/balances, token metadata, victim balances/allowances, `eth_call` drain attempts (all balances 0).
- `evidence/historical_transition.json` — raw balanceOf calls and code hashes at dossier pin 251195029, pre-drain 251419353, drain 251419354, fresh 251600573.
- `evidence/drain_tx_analysis.json`, `drain_block_251419354.json` — tx `0x6e847c…a35b` receipt, 51 transfers/44 senders/14 tokens, all six victim transfers to `0xa0b97e…bf53`.
- `evidence/approval_events_recent.json` — 0 Approval events for v1/v2 from 251195029→251600573 across 406 chunks.
- `evidence/fork_test_fresh.log` — 3/3 Forge fresh-pin tests (drained state, synthetic victim v1/v2 drain + locked native unchanged, negative control).
- `evidence/broadcast_dryrun.log` — `run.sh --dry-run` expected abort at zero balance.
- `evidence/calculations.json`, `prices_and_exit.json`, `bridge_and_inj_config.json` — arithmetic, live prices/DEX pools, bridge/quote failures and Injective config.
- `evidence/UNVERIFIED.md` — exhaustive historical scan limit, MILLI fork precompile blocker, exact bridge quote blocker.
