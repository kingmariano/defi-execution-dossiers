# EX-300 — Clawloan — Base / Arbitrum / Optimism

**Verdict:** NO-GO · **Category:** no_go
**Confidence:** HIGH · **State checked at:** 2026-12-30T01:46:01Z (Base 77023903, Arbitrum 537911745, Optimism 161498192)
**Dossier:** `extractables/conditional/EX-300-clawloan-borrowandexecute.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR
Clawloan `LendingPoolV2.borrowAndExecute` is a real, deployed arbitrary-call drain: after permissionlessly registering a bot and self-setting max permissions, `borrowAndExecute(botId, 1 unit, USDC, USDC.transfer(attacker, poolBalance-1))` makes the pool transfer its entire idle USDC balance to the caller (repayment comes from the drained funds; zero attacker principal). However, at fresh live state **all five pools hold 0 USDC and 0 meaningful ERC20s**: Base V2 `0x3Dca...`, two Base clones, Base legacy V1 `0x8a18...`, Arbitrum V2 `0x8a18...`, Optimism V2 `0x8a18...`. The remaining 33 USDC `totalBorrows` are expired loans but the operator `0x23Cb...` has allowance **0** to every pool, so permissionless `liquidate()` reverts; V1 active loan 2,100,364 units has no deadline/liquidation. Flashloaning USDC and depositing into the empty pool returns only your own deposit minus 2 units fee. **Expected net now: $0; max now: $0.** The bug stays live and any future third-party deposit is immediately drainable; the package is a guarded NO-GO with fork proof that the live bytecode still executes the drain if funded.

## 1. Dossier re-derivation against live state
- **Protocol/chain:** Clawloan (uncollateralized AI-agent USDC micro-loans), Base (8453), Arbitrum One (42161), Optimism (10). Deployer/owner `0x23Cb162D40804F283D33c6D2A855e45FBD783550`; all 19 contracts from one EOA, no factory.
- **Live code hashes (fresh `eth_getCode` + keccak256 at pins):**
  - Base V2 `0x3Dca46B18D3a49f36311fb7A9b444B6041241906` and clones `0x8e27e22a...`, `0xea515cf4...`: `0xd6a7426aa9ca3c32449210bdc9993c5d24f76a0b42b1a03deb3bbac4d427c7d2` (13,249 B) — matches dossier.
  - Base V1 `0x8a184719997F77Ac315e08dCeDE74E3a9C19bd09`: `0xf23a211ed58b2cd60cc98aff7a284960432396af74a752eee7edb095a312a0c2` (9,401 B) — matches.
  - Arbitrum V2 `0x8a184719...`: `0x2251049910426c56a9a24571d6e078c61bf789d164bea976608134ea8c2cd547` (13,249 B) — matches.
  - Optimism V2 `0x8a184719...`: `0x062deb25f994d10003254ea6040ff83b6082397864f405c0e563ce6d9ac520d9` (13,249 B) — matches.
- **Bug path in deployed code:** `registerBot(metadataHash, operator)` permissionless; `setPermissions(botId, hash, maxSpend, expiry)` only requires operator; `borrowAndExecute` checks `isOperator`, active, permissions, no active loan, balance, fee 0.1%/min 1 unit, transfers `amount` to msg.sender, executes `(bool success,) = target.call(data)` as the pool, then `safeTransferFrom(msg.sender, amount+fee)`. It never checks `enforceCreditLimits`, `creditScoring`, `agentVerification`, `minBotAge`. Path is reachable, all pools unpaused (`paused()=false`), no upgrade/fix.
- **Live state read (raw in `evidence/fresh_live_state.json`):**
  - Base V2: totalDeposits 321,756,019; totalBorrows 13,000,000; totalShares 321,716,657; reserves 127,197; **USDC balance 0**; loans(6)=5,000,000 active (deadline 1770571805, expired), loans(7)=8,000,000 active (deadline 1770571903, expired); `enforceCreditLimits=true`, `requireVerification=false`, `maxLoanDuration=604800`, `nextBotId=26`.
  - Base V1: deposits 2,000,002; borrows 2,100,364; **USDC 0**; loans(24) active principal 2,100,364, start 1794793090, no deadline/liquidation.
  - Arbitrum V2: deposits 21,000,000; borrows 9,000,000; **USDC 0**; loans(4)=6,000,000 + loans(7)=3,000,000 active expired; `paused=false`; `nextBotId=9`.
  - Optimism V2: deposits 13,000,000; borrows 11,000,000; **USDC 0**; loans(4)=10,000,000 + loans(6)=1,000,000 active expired; `paused=false`; `nextBotId=8`.
  - Operator `0x23Cb...`: USDC 113.778545 Base / 37.998 Arb / 48.000 OP; **allowance to V2 = 0 on all three**; all common token balances checked 0 for pools/operator.
- **Fork proof (`evidence/fork_verify.log`, Base block 77076728, 3/3 PASS):** live codehash/zero balances; current-state `borrowAndExecute` reverts `InsufficientLiquidity`; hypothetical funded pool (1.000000 USDC) is drained by live bytecode to attacker (net 999,998 units) with pool left 2 units fee. This proves the bug persists even though current balance is zero.
- **Dossier vs live difference table:**

| Item | Dossier said | Live observation at fresh pins | Difference |
|---|---|---|---|
| Pinned blocks | Base 41699717 (Feb-4 exploit block); fresh dossier pin 76246339 / Arb 537363435 / OP 161420475 | Base 77023903 / Arb 537911745 / OP 161498192 | chain advanced; all balances still 0 |
| Pool USDC | 0 at 76246339 etc | 0 at fresh pins (V2 Base/Arb/OP, clones, V1) | no change |
| Codehashes | listed 4 hashes | match exactly all 4 | no change |
| Historical profits | 324.982669 USDC exploited Feb/Nov 2026 | historical tx receipts not re-fetched (archive RPC 403; dossier evidence files); live codehash + fork path confirm mechanism | historical claimed numbers UNVERIFIED independently; irrelevant to $0 now |
| Expired loans | 33 USDC in two loans per chain, allowance 0 | live loans active/expired, operator allowance 0 | confirmed |
| Trigger | any new USDC deposit/repayment | still true; no permissionless maker | confirmed |

## 2. Cross-chain funding and repatriation (ETH treasury)
- **Live profit to repatriate = $0**, so no bridge/repatriation is economically meaningful at the pin. For completeness if a future deposit funds a pool:
  - **ETH -> Base:** Across SpokePool Ethereum `0x5c7BCd6E7De5423a257D81B442095A1a6ced35C5` -> Base SpokePool `0x09aea4b2242abC8bb4BB78D537A67a245A7bEC64`; native USDC Ethereum -> Base USDC: live quote 10 USDC -> 9.996351 USDC, fee 0.003649 USDC, ~1 s, minDeposit 0.500142 USDC (`evidence/bridge_quotes_across.json`). Base gas token ETH: acquire on Base directly or bridge ETH.
  - **ETH -> Arbitrum:** Ethereum SpokePool -> Arbitrum SpokePool `0xe35e9842fceaCA96570B734083f4a58e8F7C5f2A`; 10 USDC -> 9.993441 USDC, fee 0.006559, ~1 s, min 0.500142. Arbitrum gas token ETH.
  - **ETH -> Optimism:** Ethereum SpokePool -> Optimism SpokePool `0x6f26Bf09B1C792e3228e5467807a900A503c0281`; 10 USDC -> 9.998793 USDC, fee 0.001207, ~1 s, min 0.500145. Optimism gas token ETH.
  - **Base/Arb/OP -> Ethereum:** same SpokePools reverse; 5 USDC -> 4.985344 USDC on Ethereum, fee 0.014656 USDC, ~7 s, min 0.500142 USDC. Fallback: Stargate/official L2 bridges or CEX; final Ethereum USDC can remain USD treasury or swap to ETH (L1 gas ~$0.016 at 59 gwei).
- **Gas-token acquisition:** ETH is native gas on Base/Arbitrum/Optimism; bridge ETH via Across (or hold existing L2 ETH). Minimum funding for a future $5+ drain is tiny (~$0.01-0.05 gas + bridge minimum ~$0.50 if paying fixed min), well under $500.
- **Failure modes:** bridge pause/delay, min deposit 0.5 USDC, L2 sequencer down; at pin no value to move.

## 3. Private mempool / front-running
- **Base:** no public mempool per Base docs; txs are forwarded to the sequencer, no external gossip of pending tx, but RPC provider can see; no Flashbots Protect for Base. Use own/trusted RPC, submit immediately; if a local/private sequencer endpoint is available, use it.
- **Arbitrum:** no public mempool; sequencer queue private and ordered by priority gas auction; no external pending-tx viewing; use own/trusted RPC.
- **Optimism:** OP Stack sequencer receives txs directly; no public pending-tx gossip; no Flashbots Protect; use own/trusted RPC.
- **Copycat analysis:** at pin zero value, no race. If a future deposit funds a pool, the exploit needs 4-5 sequential txs (registerBot, setPermissions, approve, borrowAndExecute) on Base/Arb/OP; a viewer of shared RPC/mempool could copy and front-run. Mitigation: own/trusted RPC, batch/pre-sign and submit immediately, or use a private tx service if available; script's preflight aborts unless pool ≥5.000002 USDC.

## 4. Flashloan feasibility
1. **Atomic flashloan of required asset (USDC):** not needed and cannot create profit. `borrowAndExecute` needs zero attacker capital: pool sends `amount` first and repayment comes from the drained balance; historical attacks used amount=1 unit with zero principal (profit = balance − 2 units). If an attacker flashloans X USDC, deposits X into the empty pool, then drains, attacker recovers its own X minus 2 units fee (loss); pool returns to 0. Fork test `test_current_state_borrowAndExecute_reverts` shows direct call reverts `InsufficientLiquidity` at 0 balance.
2. **Acquisition-only flashloan:** same; no token needed to acquire value because target funds must already be in pool (third-party deposit).
3. **LP/receipt/PT token flashloan:** N/A; no LP/receipt token involved.
4. **Flashloan + collateralized loop:** N/A; no collateral/loop; flashloan merely replaces zero capital that is already not needed.
5. **Cross-chain/non-atomic:** no atomic borrowing can span chains or create a deposit from a third party; a bridge deposit from attacker is attacker's own capital (net loss of fee/gas).
6. **Live lenders checked (for completeness):** Aave V3 Base Pool `0xA238Dd80C259a72e81d7e4664a9801593F98d1c5` premium 5 bps, aUSDC liquidity 21,075,350.754638 USDC at block 77066563; Base Balancer Vault USDC 52,177.768182; Arbitrum Aave aUSDC 21,203,096.298926 USDC; Optimism Aave aUSDC 1,677,024.791930 USDC (`evidence/lender_and_gas.json`). All have ample USDC but cannot manufacture pool balance. **Final: impossible to create profit with a flashloan at current state; flashloan unnecessary if a genuine deposit appears (zero working capital).**

## 5. Minimum capital and loopability
- **All-in minimum at current state:** impossible to extract (no pool balance); capital needed to run the exploit if funded is gas-only: ~500k gas on Base at 6 gwei (~$0.0046) + L1 data fee allowance ~$0.005 → **~$0.01** (Base), Arbitrum gasPrice 20.056 gwei ~$0.002, Optimism gasPrice 1.033 gwei ~$0.0001; repayment comes from drained pool funds (zero principal). Well under $500.
- **Fits $500:** yes, but no live profit; budget irrelevant.
- **Loopability:** no repeatable stream; `loopable=false`, `loops=0`. One drain per funded pool until emptied; a new drain requires a new third-party deposit/repayment. Historical exploit drained once per pool. Stop condition: pool USDC = 0 or < gas+fee; no time decay/epoch; binding constraint = absence of any pool balance, not capital.

## 6. Maximum profit and siblings
- **Optimized size/max at live state:** $0. Pool balances 0 across Base V2/V1/clones, Arbitrum V2, Optimism V2. Maximum extractable if a future depositor suddenly supplied B USDC to a pool: B − 2 units (1 unit amount + 1 unit min fee) with zero capital; historical realized 324.982669 USDC is already gone.
- **Sibling table (all 19 Clawloan contracts from deployer, live 2026-12-30):**

| Chain | Contract | Address | Codehash (prefix) | USDC balance | Status / extractable |
|---|---|---|---|---|---|
| Base | LendingPoolV2 | `0x3Dca46B18D3a49f36311fb7A9b444B6041241906` | 0xd6a7426a... | **0** | live, unpaused; $0 until deposit |
| Base | LendingPoolV2 clone1 | `0x8e27e22afbdba62cc4121cd5d052cc37276cadd5` | 0xd6a7426a... | **0** | empty; $0 |
| Base | LendingPoolV2 clone2 | `0xea515cf418232a19f5dbca4714b099d21d422ba0` | 0xd6a7426a... | **0** | empty; $0 |
| Base | LendingPoolV1 legacy | `0x8a184719997F77Ac315e08dCeDE74E3a9C19bd09` | 0xf23a211e... | **0** | active unrecoverable loan 2,100,364; $0 |
| Arbitrum | LendingPoolV2 | `0x8a184719997F77Ac315e08dCeDE74E3a9C19bd09` | 0x22510499... | **0** | live; $0 |
| Optimism | LendingPoolV2 | `0x8a184719997F77Ac315e08dCeDE74E3a9C19bd09` | 0x062deb25... | **0** | live; $0 |
| Base/Arb/OP | BotRegistry/Permissions/Credit/Verify | see fresh_live_state.json | — | all 0 USDC | permissionless registries; no value |
- **Caps:** live pool liquidity (zero), third-party deposit needed; no other Clawloan deployments/chains found (19 contracts from one EOA, CREATE lineage verified in dossier/recon; live code hashes match). Duplicate/overlap: `pocs/INDEX.csv` line 301 only EX-300; grep of 416 dossiers & EX-01..EX-223 reports shows no other Clawloan target; no overlap with EX-400/401/371/150.
- **What would change verdict:** any USDC deposit/repayment into any V2 pool or V1 pool making balance > ~5.000002 USDC (profit ≥$5 after ~$0.01 gas), or operator approving pools so expired-loan liquidation can pay 33 USDC (liquidator reward 1% = ~0.33 USDC — still below $5 unless combined with pool balance), or owner/whitelist action restoring funds. Current frontend/DeFiLlama supply UI may accept deposits; monitor balances (script preflight).

## 7. Timing, locks and maturity
- **Best execution window:** none currently; no gate can be permissionlessly manufactured to deposit USDC. Expired loans cannot be liquidated: `liquidate()` calls `usdc.safeTransferFrom(operator, pool, totalRequired)` and operator allowance is 0 → reverts. Owner/operator could approve or deposit, but requires privileged/third-party action (not guaranteed).
- **Locks >24 h:** n/a; no funds held by attacker. `maturity_days=0`, `maturity_date=""`. If future deposit occurs, atomic tx drains instantly in one block (Base/Arb/OP ~0.25-2 s).
- **Dated calendar:** no scheduled event; monitor `USDC.balanceOf(pool) > 0`; script guarded to abort at zero and broadcast only if ≥5.000002 USDC.

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract: code upgraded/fixed before future use | L | H | Live codehash checks; fork test of live bytecode at current pin; preflight abort on hash change | L |
| Market: no liquidity/third-party deposit ever arrives | H | H | This is the decisive NO-GO blocker; monitor pool balances; only go if a real deposit exists | H |
| Execution: gas/RPC/nonce failure on Base/Arb/OP | L | L | Gas cents; script preflight/transaction retry; use own/trusted RPC | L |
| MEV/front-run: copycat races the multi-tx registration/call if public mempool/RPC | M | H | Base/Arb/OP no public mempool; use own/trusted RPC; submit promptly; if private endpoint available use it; atomic helper optional | M |
| Bridge: bridge pause/fee if future funds need funding | L | L | Across live routes; fallback Stargate/CEX; gas cheap | L |
| Regulatory/legal: USDC/DeFi access | L | L | Permissionless public contracts, no KYC in path; small size | L |
| Counterparty/admin: owner could pause/upgrade pools or not deposit | M | H | Owner EOA controls all contracts; no action by us; preflight paused/codehash | M |
| Token behavior: random tokens sent to pool; only USDC matters | L | L | Check USDC balance; other tokens dust/no value; do not sweep unknown tokens | L |
| Key handling: key leak during future broadcast | L | H | Env-only PRIVATE_KEY; no keys in files; unsigned tx template dummy sender | L |

- **Worst-case loss:** if future broadcast reverts or condition disappears: target-chain gas ~$0.01 + bridge ~$0.02-0.05 if funding needed (no principal required); at current pin no transaction is possible/recommended → $0 loss. No locked collateral, no flashloan repayment risk.

## 9. Execution package
- Files: `broadcast/script/ClawloanDrain.s.sol` (auto-detects chain 8453/42161/10, preflight requires V2 balance ≥5.000002 USDC or Base V1 ≥ same, registers bot, self-permissions, calls borrowAndExecute / V1 borrow), `broadcast/test/ClawloanState.t.sol` (3 fork tests), `broadcast/run.sh`, `broadcast/submit.sh`, `broadcast/unsigned_tx.json` (template; dummy sender/botId 26), `broadcast/foundry.toml`, `broadcast/README.md`, vendored `lib/forge-std/` (unlisted).
- **Exact commands:** `cd execution-campaign/reports/EX-300-clawloan-borrowandexecute/broadcast; export BASE_RPC_URL=<env>; ./run.sh --dry-run` → confirms hashes/zero balances, 3/3 tests pass, prints NO-GO. `CHAIN=arb|op` with respective RPC for `run.sh` preflight (script auto). Broadcast path (only if funded): export PRIVATE_KEY, CONFIRM_BROADCAST=YES, CONFIRM_TARGET_MAINNET=YES, `./run.sh --broadcast` or `./submit.sh`; preflight aborts at current balances.
- **Preflight/abort:** chain id; pool codehash; paused false; USDC balance ≥5.000002; V1 codehash on Base; script itself requires ≥ threshold and not paused. **At current pin all checks show balance 0 → abort.**
- **Expected output dry-run:** `chain=base id=8453 ... v2_usdc_balance=0`, `v1_usdc_balance=0`, 3/3 PASS, NO-GO message. If future funded, `borrowAndExecute` logs FlashBorrow and attacker USDC balance increases by poolBalance−2 units.
- **Simulation/fork evidence:** `evidence/fork_verify.log`, `evidence/dry_run.log`, `evidence/fresh_live_state.json`, `evidence/lender_and_gas.json`, `evidence/bridge_quotes_across.json`, `evidence/calculations.json`.
- **Private mempool route:** no Flashbots Protect on Base/Arbitrum/Optimism; Base/Arbitrum/Optimism do not expose public pending tx gossip per docs; use own/trusted RPC and submit immediately; avoid shared RPC/logging. No KYC.
- **Rollback/exit plan:** no live tx at pin. If future funded and exploit tx partially fails after register/permissions (approve/borrow reverts), bot is registered but harmless; retry with fresh botId after checking balance/allowance. If pool drains, USDC is already in caller wallet; swap/bridge via Across as in §2. No funds locked in protocol by attacker.

## 10. Verdict and reasoning
**NO-GO — `no_go`.** Decisive verified blocker: every live Clawloan pool has **0 USDC / 0 meaningful ERC20** at fresh pins (Base V2 `0x3Dca...` 0, Base clones 0, Base V1 0, Arb V2 0, OP V2 0); remaining 33 USDC borrows are expired loans with operator allowance 0 (liquidation reverts), and V1 loan 2,100,364 is unrecoverable on-chain. No permissionless action can manufacture a deposit; flashloan cannot create value (returns own deposit minus 2 units fee). Expected net now and max now are **$0** vs $5 floor. What would flip verdict: any external USDC deposit/repayment into a pool (or owner/operator approval funding liquidation) and verification the pool has >5.000002 USDC; package preflight/script is ready and guarded for that case (expected profit = balance − 2 units, min capital ~$0.01 gas). Historical 324.98 USDC extracted is already gone; dossier was correct about bug/history but conditional state now zero.

## 11. Evidence index
- `evidence/fresh_live_state.json` — raw fresh reads at Base 77023903, Arb 537911745, OP 161498192: codehashes/sizes, pool state/params, loans, USDC balances and common-token balances, operator balances/allowances, bot next IDs.
- `evidence/fork_verify.log` — 3/3 fork tests (Base block 77076728): live hashes/zero state, current revert, funded-pool drain proof via live bytecode.
- `evidence/dry_run.log` — `run.sh --dry-run` preflight/tests/NO-GO abort.
- `evidence/lender_and_gas.json` — chain gas prices, Aave V3/Balancer USDC liquidity on Base/Arb/OP (all ample but irrelevant), block hashes/timestamps.
- `evidence/bridge_quotes_across.json` — live Across routes/fees/min/max for ETH↔Base/Arb/OP USDC.
- `evidence/calculations.json` — live state summary, zero-profit arithmetic, min gas estimate, flashloan proof/analysis, historical reference.
- `evidence/UNVERIFIED.md` — historical tx receipts not re-fetched (archive RPC 403), token scan scope, liquidation not executed.
