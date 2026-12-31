# EX-225 — Pennysia — Ethereum

**Verdict:** NO-GO · **Category:** no_go
**Confidence:** HIGH · **State checked at:** 2026-12-30T02:11:47Z / Ethereum block 26740056
**Dossier:** `extractables/conditional/EX-225-pennysia-settlement-arbitrary-call.md` · **Broadcast package:** `broadcast/`

## 0. TL;DR

`PennysiaSettlement` (`0x3Aad97E5a91b8e43b7Dc830aCEb004307678795E`, 18,818 B, codehash
`0xfdfa6d9c...b130d`) really does trust attacker-chosen `spendAs`/`venue`/`callData` in its SYNC route
and was drained historically at block 26399314 for **5,006.133489 USDC + 0.05 wstETH + 101,000 YUNO**.
But at the fresh pin the owner's kill switch is **still off**: `swapEnabled()=false` and
`sodaxOpenEnabled()=false`; `executeSwap` reverts `SwapDisabled()` (`0x0a4f9ef2`). The owner is a 3/3
Safe (`0xF2DB...8E91`) with no modules, no guard, and three code-less EOA owners — there is no
permissionless way to re-enable. Current allowances are also dead: funded USDC/wstETH holders have
allowance 0; the only remaining max-ish USDC allowance holder has balance 0; the YUNO victim retains
allowance but has balance 0. **Expected net now $0; max $0; min capital $0. NO-GO.**

## 1. Dossier re-derivation against live state

- **Deployed code (Ethereum mainnet, fresh pin 26740056, hash `0xc0c46f1d...d57a`, 2026-12-30T02:11:47Z):**
  `PennysiaSettlement` size 18,818 B, runtime keccak
  `0xfdfa6d9caa67893b522eb6ae94bb708ca63be742d565d11fd597e94eba9b130d`, identical to dossier pin
  26724718 and dossier codehash. Etherscan V2 verified source `PennysiaSettlement` (solc 0.8.36) fetched
  fresh (`source_settlement_etherscan.json`); source read-in-full matches the dossier's `Settlement.sol`,
  `SettlementSync.sol`, `SettlementSodax.sol`, `SettlementBase.sol`, `TokenLib.sol`.
- **Exact bug path (source + deployed bytecode):** `executeSwap` checks `swapEnabled` first (line 1 of
  function), then for `kind==0` self-calls `executeSyncAttempt`; that function reads
  `spendBefore = TokenLib.balanceOfStrict(spendAs)` from the **caller-supplied** `spendAs` token, calls
  arbitrary `venue.call(step.callData)`, reads `spendAfter` from the same fake token, and only requires
  `actualSpent != 0 && actualSpent <= amountIn`. A fake token whose `balanceOf(Settlement)` returns `1`
  while the real victim token balance is 0 and `0` after `transferFrom` passes with `actualSpent=1`;
  `buyToken` delta is then credited as `netBuy`, surplus fee is zeroed by `quotedReturn=amountIn`, and
  `settleBalances` transfers the victim's tokens to `msg.sender`. `venue`/`allowanceTarget`/`callData`
  are unchecked and `spendAs != sellToken` is not enforced.
- **Current live state and guards (raw calls in `raw_rpc_ethereum_fresh.json`, `safe_checks.json`):**
  `swapEnabled()` = `false`; `sodaxOpenEnabled()` = `false`; `owner()` = `0xF2DBC9404e7e4dA11c3BaAAb876a77526e648E91`
  (Safe proxy 171 B codehash `0xd7d408eb...fb4c`, singleton slot0 `0x41675c...461a` = Safe v1.4.1);
  Safe `getThreshold()` = 3; owners = `0x55e5...0Ff9F`, `0xde27...6038`, `0xd545...2288` all with code
  size 0; `getModulesPaginated` returns empty list; guard storage slot = 0 (no guard); fallback handler =
  standard `0xfd0732dc...ec99`; nonce = 4. `feeRecipient`, `sodaxHubWallet`, `sodaxCancelOperator` match
  dossier unchanged.
- **No alternate ungated path:** `executeSyncAttempt` and `executeSodaxAttempt` revert unless
  `msg.sender == address(this)`; `cancelAndRecoverSodax` reverts `NotAuthorizer()` (`0x9e5c42e8`) from a
  non-operator (`guard_simulations.json`); `rescueTokens` only transfers Settlement's own tokens to
  `feeRecipient` (Settlement USDC/wstETH/YUNO balances are all 0); `setSwapEnabled`/`setSodaxOpenEnabled`/
  `setFeeRecipient`/`transferOwnership` are `onlyOwner`.
- **Historical exploit verification:** tx `0x2716c50e450272240f68f2827bcb4a336c2ac520951e0e530154566c295b732d`
  at block 26399314, status 1, gasUsed 2,182,174, effectiveGasPrice 340,878,452 wei. Receipt logs (26)
  and dossier trace show four attacker `executeSwap` calls through ephemeral fake tokens draining
  5,000,000,000 + 6,133,489 USDC raw, 0.05 wstETH raw, 101,000 YUNO raw from `0xf2ff...`, `0x6108...`,
  `0x56eb...`, `0x40a8...`; attacker EOA `0x813a...` / contract `0x96bb...`. Settlement event logs show
  owner disabled `swapEnabled` at block 26400237 (`SwapEnabledUpdated(false)`) and `sodaxOpenEnabled` at
  block 26400266 (`SodaxOpenEnabledUpdated(false)`), with no later re-enable events through latest.
- **Fresh allowance/balance state (`allowance_logs_settlement.json`, `calculations.json`):**

| Holder / token | Live balance at 26740056 | Live allowance to Settlement | Note |
|---|---:|---:|---|
| `0xf2ff...6998` USDC | 106,401,437 raw (106.401437) | **0** | funded, approval revoked |
| `0x56eb...7000` USDC | 689,475,978 raw (689.475978) | **0** | funded, approval revoked |
| `0x56eb...7000` wstETH | 17,367,700,906,557,168 raw (0.0173677) | **0** | approval revoked at exploit block |
| `0x5a6a...58bd` USDC | 19 raw | **0** | approval reset 0 at block 26636673 |
| `0x022a...0707` USDC | **0** | 115,792,089,237,316,195,423,570,985,008,687,907,853,269,984,665,640,564,039,457,584,007,909,468,110,429 | large allowance, zero balance |
| `0x40a8...9497` YUNO | **0** | 115,792,089,237,316,195,423,570,985,008,687,907,853,269,984,665,640,563,938,457,584,007,913,129,639,935 | max allowance, zero balance |
| Settlement itself | 0 USDC / 0 wstETH / 0 YUNO | — | no trapped balance to rescue |

- **Dossier difference table:**

| Item | Dossier said | Live observation at 26740056 | Difference |
|---|---|---|---|
| Flags | swapEnabled=false, sodaxOpenEnabled=false | both false | unchanged |
| Codehash | `0xfdfa6d9c...b130d` | same | unchanged |
| Owner | Safe 3/3 | Safe 3/3, modules empty, guard 0 | unchanged |
| YUNO token address | `0x04b4f5286e0f93e965292b922b9cd1677512f122` | **no code**; correct token `0x4b4f5286e0f93e965292b922b9cd1677512f1222` (6,282 B, YUNo.finance, 18 dp; codehash `0x6db645...85af`) | **dossier typo/missing leading 4b4f...**; corrected, still zero victim balance |
| USDC allowances | "victims revoked" | all funded holders allowance 0; extra `0x022a...` has max-ish allowance but zero balance | verified; no funded approved victim |
| YUNO victim | max allowance, 0 balance | allowance max−101000, balance 0 | verified at correct token |
| Historical take | ~$5,131 | 5,006.133489 USDC + 0.05 wstETH + 101,000 YUNO; ~$5,096 at current marks excluding illiquid YUNO | minor mark difference; historical tx verified success |
| Deployments | only one contract | deployer `0xda70...fcb8` has 6 txs, 1 creation at block 25766741; no later creations | unchanged |

## 2. Cross-chain funding and repatriation (ETH treasury)

- **ETH → target chain:** none needed — exploit is entirely on **Ethereum mainnet (chain id 1)**, which is
  the treasury chain; ETH is native gas and profit asset.
- **Target chain → ETH:** same chain; no bridge. Profit tokens would be canonical USDC/wstETH (or ETH)
  already on Ethereum. No swap/bridge cost applies.
- **Gas-token acquisition:** ETH is native; no bridge or swap to acquire gas.
- **Fallback:** not applicable. Any future attempt after a hypothetical owner re-enable would still be
  mainnet-only with zero bridge exposure.

## 3. Private mempool / front-running

- **Ethereum private route:** Flashbots Protect RPC `REDACTED` (or MEV Blocker
  `https://rpc.mevblocker.io`, bloXroute protected, Merkle/Titan builders) can receive a signed raw tx
  via `eth_sendRawTransaction` / `eth_sendPrivateTransaction` / bundle. Submission command for a future
  enabled path would be: `cast send --rpc-url REDACTED --private-key <env> ...` or the
  Foundry script pointed at the Flashbots Protect URL. **Do not broadcast now** — the call reverts
  `SwapDisabled`.
- **Copycat/front-run analysis:** functional exploit tx is a single atomic Ethereum tx; if it were
  enabled, searchers could copy the calldata and front-run only if they see it in the public mempool.
  With Flashbots Protect/private bundle the tx is not visible pre-inclusion. Current state has no
  profitable tx to front-run; any broadcast costs only gas (~$0.17) and reverts.

## 4. Flashloan feasibility

1. **Atomic flashloan of required asset:** the exploit needs **no principal** — it pulls tokens from the
   victim's existing allowance inside the same tx and deploys ephemeral fake tokens (gas only). If the
   path were enabled, historical gas was 2,182,174 at current ~50 Mwei/gas = 0.000109 ETH ≈ **$0.17**;
   flashloan of any asset is unnecessary (capital dust << $500). Fuel provider check: Aave V3 Pool
   exists on Ethereum and has deep USDC liquidity, but borrowing would add 0.05% fee and repayment
   complexity for zero benefit.
2. **Acquisition-only flashloan:** none needed; attacker acquires no asset (fake token deployed with
   `CREATE`, no market purchase).
3. **LP/receipt/PT token flashloan:** not applicable — no LP/receipt/PT position exists; profit is
   direct `transferFrom` of standing victim allowances.
4. **Flashloan + collateralized loop:** not applicable — no collateral, no leverage, no loop.
5. **Cross-chain / non-atomic variant:** none — exploit is atomic on Ethereum mainnet; no cross-chain
   dependency.
6. **Final determination:** **not applicable / unnecessary** even if enabled (gas-only capital $0.17);
   currently **impossible** because `swapEnabled=false` and owner is 3/3 Safe. Flashloan cannot bypass
   the owner gate. Recorded `flashloan_feasible=false`, `flashloan_provider` explains none needed,
   `flashloan_fee_usd=0`.

## 5. Minimum capital and loopability

- **All-in minimum:** **$0** currently — there is no executable path (the only cost of attempting a
  reverting tx would be gas ~0.000109 ETH = $0.17, which returns no value). If the owner re-enabled and
  a funded allowance existed, minimum capital would still be gas-only ~$0.17, under $500.
- **Loopability:** not loopable; `loopable=false`, `loops=0`. Historical exploit is a one-time drain of
  standing allowances; each victim allowance is consumed/reduced and balances move to attacker. No
  time-accruing stream, no epoch/emission/reward, no repeatable loop.

## 6. Maximum profit and siblings

- **Maximum at current state: $0.** `swapEnabled=false` and `sodaxOpenEnabled=false`; even hypothetically
  flipping flags without new approvals yields $0 because approved balances are zero/dust:
  - Funded USDC holders have 0 allowance; max allowance holder `0x022a...` has 0 balance.
  - wstETH holder with 17,367,700,906,557,168 raw (0.0173677) has 0 allowance.
  - YUNO victim has 0 balance; dossier address has no code.
  - Settlement token balances are 0. No other token approvals to Settlement were found for the three
    tokens used historically (`approval_logs_settlement.json`); unknown-token approvals cannot be
    extracted without a new victim approval and are irrelevant under the disabled flag.
- **Historical realized value:** 5,006.133489 USDC + 0.05 wstETH + 101,000 YUNO; at current marks
  ≈ **$5,096** (USDC $5,006.13 + wstETH ≈ $90; YUNO has no material exit) — already captured by the
  historical attacker, not available now.
- **Sibling table:**

| Target | Chain | Address | TVL/liquidity | Est. extractable | Status | Evidence |
|---|---|---|---|---:|---|---|
| PennysiaSettlement | Ethereum 1 | `0x3Aad...795E` | 18,818 B; disabled; all token balances 0 | **$0 now** | live but swapEnabled=false | raw_rpc_ethereum_fresh.json, guard_simulations.json |
| Deployer/other Pennysia contracts | Ethereum 1 | deployer `0xda70...fcb8` 6 txs, only 1 creation block 25766741 | none | $0 | no factory/clones/other chains | deployer_txlist.json |
| Historical exploit path | Ethereum 1 | tx `0x2716c5...732d` block 26399314 | 5,006.13 USDC + 0.05 wstETH + 101,000 YUNO | $5,096 historical | already executed, non-repeatable | historical_exploit_receipt.json |
| Duplicate/overlap check | all | pocs/INDEX.csv 416 rows + EX-01..223 reports | — | — | only EX-225 targets Pennysia; no duplicate/sibling report | grep + siblings check |

## 7. Timing, locks and maturity

- **Gate:** not an oracle/epoch/time gate. The only gate is the owner-controlled `swapEnabled` flag
  (plus a future funded allowance). Next event: none scheduled; `setSwapEnabled(true)` is `onlyOwner`
  and the owner Safe is 3/3 with 3 EOA owners, no modules, no guard, cannot be forced. No permissionless
  manufacture is possible.
- **Locks/maturity:** no locked funds/funds in flight; `maturity_days=0`, `maturity_date=""`.
- **Dated calendar:** T0 now: state disabled → do nothing; T+∞ unless owner Safe (3/3) re-enables AND a
  holder approves & funds: no action exists. If both happen, execution would be a single atomic tx
  (~2.18M gas, ~$0.17) using a fake token + `executeSwap`, observable and front-runnable without
  Flashbots Protect.

## 8. Risk assessment

| Risk | Likelihood | Impact | Mitigation | Residual |
|---|---|---|---|---|
| Smart contract: path fixed/upgraded/disabled | H (already disabled) | H | Verified codehash/source/owner flags at fresh pin; do not broadcast; abort if flag true unexpectedly and re-audit | L (no path) |
| Smart contract: hidden alternate entry point | L | H | Read all source (`Settlement`/Sync/Sodax/TokenLib); direct self-call/revert checks; `rescueTokens` only feeRecipient; fork/eth_call probes | L |
| Market: token depeg/USDC/wstETH value | M | L | No current extraction; historical assets already gone; no exposure | L |
| Execution: gas/RPC/revert/key handling | M | L | Dry-run default, preflight flag check, env-only key; revert costs ~$0.17 gas | L |
| MEV/front-running/copycat | M | L | No live tx; future enabled path would use Flashbots Protect/private bundle | L |
| Bridge/cross-chain | L | L | None needed (Ethereum native treasury) | L |
| Regulatory/legal: sanction/allowlist | L | L | No live extraction; ordinary mainnet; no mixer | L |
| Counterparty/admin: owner Safe re-enable | L | H | 3/3 EOA Safe, no modules/guard; cannot be forced permissionlessly; monitor only | M |
| Counterparty/victim: new approval needed | L | M | No funded approved holder now; any future approval is victim action; do not rely on victim | M |
| Token behavior: fake token / rebasing/blacklist | L | L | Historical exploit proved fake-token technique; current state no live token exposure | L |

- **Worst-case loss:** attempting a tx now costs only gas (~$0.17) and reverts with no state change;
  there is no principal, collateral, bridge, or flashloan exposure. If a future enabled path were
  attempted publicly, loss would be gas plus opportunity cost only; no funds are locked.

## 9. Execution package

- `broadcast/README.md` — addresses, exact commands, env vars, expected output, abort/preflight, explorer links, private-mempool route, rollback plan.
- `broadcast/foundry.toml` — solc 0.8.36, no dependencies.
- `broadcast/script/PennysiaSettlementDemo.s.sol` — preflight (chain 1, code size, owner, flags) + guarded
  `vm.startBroadcast`; includes `FakeToken`/`PennysiaAttacker` auditable exploit construction but
  **aborts/refuses while `swapEnabled=false`**; only proceeds if owner re-enables and env `VICTIM`,
  `VICTIM_TOKEN`, `VICTIM_AMOUNT` are supplied.
- `broadcast/run.sh` / `broadcast/submit.sh` — default dry-run; aborts if state changed (`swapEnabled` or
  `sodaxOpenEnabled` not false); broadcast requires `CONFIRM_BROADCAST=YES_I_UNDERSTAND_EX225_NO_GO` +
  `PRIVATE_KEY` + `RPC_URL`.
- `broadcast/tx_unsigned.json` — unsigned illustrative template for `executeSwap` (reverts now).
- **Exact commands:**
  ```bash
  cd execution-campaign/reports/EX-225-pennysia-settlement-arbitrary-call/broadcast
  export RPC_URL="https://ethereum.publicnode.com"   # or trusted node
  bash run.sh                                         # DRY-RUN preflight; sends NOTHING
  ```
- **Expected output (dry-run):** `Preflight OK: chain=1 Settlement=0x3Aad...795E size=18818 owner=0xF2DB...8E91 threshold=3 swapEnabled=false sodaxOpenEnabled=false`, `VERDICT NO-GO...`, Forge logs `swapEnabled=false`, `sodaxOpenEnabled=false`, `DRY_RUN: no transaction sent`.
- **Abort conditions:** chain id != 1; Settlement code size != 18818; owner != Safe; threshold != 3;
  `swapEnabled` or `sodaxOpenEnabled` becomes true (state changed → re-audit, run.sh exits);
  `CONFIRM_BROADCAST`/`PRIVATE_KEY` absent for armed path.
- **Simulation evidence:** `evidence/broadcast_dryrun.log`, `guard_simulations.json`.
- **Private mempool:** Flashbots Protect `REDACTED` or MEV Blocker for any future
  enabled tx; nothing should be broadcast now.
- **Rollback/exit plan:** nothing to roll back because currently disabled; if a future owner re-enable
  is observed, re-run audit and preflight; any failed `executeSwap` reverts atomically (gas only).

## 10. Verdict and reasoning

**NO-GO — `no_go`.** Decisive verified blockers: (1) `swapEnabled()=false` at fresh block 26740056 (and
dossier pin 26724718), `executeSwap` reverts `SwapDisabled()`; (2) `sodaxOpenEnabled()=false`; (3) owner
is a 3/3 Safe with 3 EOA owners, no modules, no guard — no permissionless way to re-enable; (4) no
currently funded holder has an allowance to Settlement (funded USDC/wstETH allowances 0; max-allowance
holder balance 0; YUNO victim balance 0); (5) no alternate ungated entry point, Settlement balances 0.
Expected net now $0; max $0; min capital $0. **What would flip this verdict:** owner 3/3 Safe calls
`setSwapEnabled(true)` and a holder with balance grants/re-grants allowance to Settlement (or a new
deployment of the same buggy code appears with approved users). That requires privileged owner and/or
victim action and cannot be manufactured permissionlessly; even then current approved balances are
$0, so a fresh funded approval would be needed. Residual caveats: YUNO token address in dossier was
wrong (correct `0x4b4f...1222`); historical ~$5,131 headline is ~$5,096 at current marks excluding
illiquid YUNO; source verified and codehash unchanged.

## 11. Evidence index

- `evidence/raw_rpc_ethereum_fresh.json` — fresh pinned block 26740056 raw eth_call results (flags,
  owner, roles, all allowance/balance reads, Safe calls, YUNO metadata) + historical code/flag notes.
- `evidence/allowance_logs_settlement.json` — Etherscan V2 Approval logs for USDC/wstETH/YUNO with
  spender=Settlement (all historical approvers).
- `evidence/safe_checks.json` — Safe code/hash, singleton slot0, threshold, owners, modules, guard,
  fallback handler.
- `evidence/guard_simulations.json` — exact revert probes (`SwapDisabled` 0x0a4f9ef2, `NotAuthorizer`
  0x9e5c42e8) and selectors.
- `evidence/historical_exploit_receipt.json`, `historical_exploit_tx.json`, `historical_trace_summary.json`
  — live historical receipt/tx for block 26399314 + trace summary (cited dossier trace read in full).
- `evidence/source_settlement_etherscan.json` — verified source/ABI compiler metadata.
- `evidence/settlement_logs.json` — all 177 Settlement event logs incl. disable events at 26400237/26400266.
- `evidence/deployer_txlist.json` — deployer `0xda70...` 6 txs, 1 creation block 25766741.
- `evidence/calculations.json`, `calculations.md` — full arithmetic, victim table, historical marks.
- `evidence/broadcast_dryrun.log` — guarded dry-run log.
- **UNVERIFIED items:** approvals to Settlement on arbitrary unknown tokens other than USDC/wstETH/YUNO
  were not exhaustively indexed (irrelevant while swapEnabled=false; would require new victim action);
  YUNO secondary-market exit value not established (victim balance 0; historical value excluded).
